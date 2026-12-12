"""Run from a verified synthesis directory. Rebuild and replay every listed input."""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
CLI = ROOT / 'bin/fenrir'


def digest(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()


def run(folder, target, output):
    def invoke(*args):
        p = subprocess.run([CLI, *args], cwd=folder, capture_output=True, text=True, env=env,
                           stdin=subprocess.DEVNULL, timeout=240)
        if p.returncode:
            raise RuntimeError(f'{args} exited {p.returncode}\n{p.stdout[-600:]}\n{p.stderr[-600:]}')
        return p.stdout

    output.mkdir(parents=True)
    sketch = ROOT / 'examples/synthesis' / (folder.name + '.json')
    env = {**os.environ, 'FENRIR_REQUIRE_SHEN_TYPING': '1', 'FENRIR_NATIVE_BACKEND': 'shen'}
    invoke('synthesize', sketch, '--replay', folder)
    record = json.loads((folder / 'synthesis.json').read_bytes())
    if record['verdict'] != 'BOUNDED_MINIMUM':
        raise ValueError('unresolved minimum')
    winner, = [row for row in record['rows'] if row['env'] == record['best'][1]]
    if winner['verdict'] != 'SAT' or winner['source_sha256'] != digest(folder / 'solution.fen'):
        raise ValueError('wrong synthesized program')
    for mode in ('rc', 'gc'):
        env.update(FENRIR_MEMORY=mode, FENRIR_RC_CHECK='1' if mode == 'rc' else '0')
        image = output / (mode + '.image')
        built = invoke('build', '--target', target, 'solution.fen', '-o', image)
        if not image.is_file() or image.stat().st_size == 0:
            raise ValueError(f'build did not publish {image}')
        if 'artifact sha256 ' + winner['claim']['artifact_sha256'] not in built:
            raise ValueError('different artifact')
        for check in winner['checks']:
            value = check['input']
            exploration = check['exploration']
            receipt = output / f'{mode}.{value}.json'
            cmd = 'record-schedule' if exploration['policy'] == 'production' else 'record'
            invoke(cmd, target, image, value, receipt)
            data = json.loads(receipt.read_bytes())
            obs, = exploration['witnesses']
            lines = obs['observation']['lines']
            if (not exploration['complete'] or data['image_sha256'] != digest(image)
                    or data['target'] != target or data['input'] != value or data['exit_status'] != 0
                    or base64.b64decode(data['observations']) != ('\n'.join(lines)+'\n').encode()):
                raise ValueError(f'observation or image mismatch in {receipt}')
            invoke('replay', image, receipt)
            print('MATCH', folder.name, target, mode, value, lines, flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('target', choices=['macos-arm64', 'solo5-arm64-spt'])
    parser.add_argument('solutions', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    for name in ['breakfast', 'cancel', 'temperature']:
        run(args.solutions.resolve() / name, args.target, args.output.resolve() / name)
