// Native Linux ARM64 only. Run directly on physical hardware for publishable results.
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {mkdirSync, mkdtempSync, readFileSync, writeFileSync} from 'node:fs';
import {availableParallelism, cpus, release} from 'node:os';
import {resolve} from 'node:path';
import {encode} from '../tc0/canonical.mjs';
import {PureCallMachine} from '../../runtime/tc0/pure-call-machine.mjs';
import {compileCallArtifact} from './call.mjs';
import {callCases} from './call-fixtures.mjs';

assert(process.platform === 'linux' && process.arch === 'arm64', 'requires Linux ARM64; do not use QEMU for timing');
const hostClass = process.env.FENRIR_BENCH_HOST;
assert(['physical', 'vm'].includes(hostClass), 'declare FENRIR_BENCH_HOST=physical or vm');
const repeats = Number(process.argv[2] ?? '1000000');
assert(Number.isSafeInteger(repeats) && repeats >= 1 && repeats <= 10000000, 'invalid iteration count');
const root = resolve(import.meta.dirname, '../..');
const results = resolve(root, 'build/aarch64-bench');
mkdirSync(results, {recursive: true});
const out = mkdtempSync(resolve(results, 'run-'));
const cc = process.env.CC || 'cc';
const kernels = [
  {name: 'callee-overflow', c: 'int64_t y; if (__builtin_mul_overflow(x,x,&y) || __builtin_add_overflow(y,1,&y)) return (pair){0,1}; return (pair){y,0};'},
  {name: 'chain', c: 'int64_t a,b,c,y; if (__builtin_add_overflow(x,7,&a) || __builtin_add_overflow(a,7,&b) || __builtin_mul_overflow(b,2,&c) || __builtin_sub_overflow(a,c,&y)) return (pair){0,1}; return (pair){y,0};'},
  {name: 'collatz-tail', c: 'if(x<1) x=1; while(x>1) { if(x%2==0) x/=2; else if (__builtin_mul_overflow(x,3,&x) || __builtin_add_overflow(x,1,&x)) return (pair){0,1}; } return (pair){x,0};'},
];
const inputs = [-9223372036854775808n, 9223372036854775807n, -7n, 0n, 1n, 27n, 99n, 3037000499n, 3037000500n];
const probeInputs = [...new Set([...inputs, ...Array.from({length: 256}, (_, i) => BigInt(i - 32))])];
const run = (exe, args, cwd = out) => execFileSync(exe, args, {cwd, encoding: 'utf8', timeout: 120000}).trim();
const median = xs => [...xs].sort((a, b) => a - b)[Math.floor(xs.length / 2)];
const boundary = (artifact, i) => {
  const result = new PureCallMachine(artifact, ['int', String(i)]).run(100000);
  assert.equal(result.execution, 'Completed');
  if (result.outcome[0] === 'Trap') {
    assert.equal(result.outcome[1], 'Overflow');
    return '1';
  }
  return `0:${result.outcome[1][1]}`;
};

const report = {
  schema: 'fenrir.aarch64-performance/1', host_class: hostClass, os: release(),
  cpu: cpus()[0]?.model, cpus_available: availableParallelism(),
  node: process.version, compiler: run(cc, ['--version']).split('\n')[0],
  head: run('git', ['rev-parse', 'HEAD'], root), tree: run('git', ['rev-parse', 'HEAD^{tree}'], root),
  tracked_dirty: Boolean(run('git', ['status', '--porcelain', '--untracked-files=no'], root)),
  compiler_flags: ['-O3', '-std=c11', '-Wall', '-Wextra', '-Werror'], repeats, cases: [],
};
for (const {name, c} of kernels) {
  const dir = resolve(out, name);
  mkdirSync(dir);
  const fixture = callCases().find(x => x.name === name);
  const image = compileCallArtifact(encode(fixture.artifact));
  writeFileSync(resolve(dir, 'code.bin'), image.binary);
  // One C-compatible pair of 64-bit return values. Branch rather than call so
  // that neither side pays an extra wrapper return.
  writeFileSync(resolve(dir, 'native.S'), `.text\n.balign 4\n.global fenrir_fn\n.type fenrir_fn,%function\nfenrir_fn:\n b code+${image.manifest.entry_offset}\ncode:\n.incbin "code.bin"\n.section .note.GNU-stack,"",%progbits\n`);
  writeFileSync(resolve(dir, 'baseline.c'), `#include <stdint.h>\ntypedef struct { int64_t value; uint64_t status; } pair;\npair c_fn(int64_t x) { ${c} }\n`);
  run(cc, [...report.compiler_flags, '-o', 'bench', resolve(import.meta.dirname, 'bench-driver.c'), 'baseline.c', 'native.S'], dir);
  const probe = run('./bench', ['probe', ...probeInputs.map(String)], dir).split('\n');
  assert.deepEqual(probe, probeInputs.map(x => boundary(fixture.artifact, x)), `${name} differs from reference`);
  const samples = {fenrir: [], c: []};
  const sample = mode => {
    const [ns, checksum] = run('./bench', [mode, String(repeats)], dir).split(' ');
    assert(/^\d+$/.test(ns) && Number(ns) > 0 && /^\d+$/.test(checksum));
    return {ns: Number(ns), checksum};
  };
  for (let round = 0; round < 8; round++) {
    const order = round % 2 ? ['c', 'fenrir'] : ['fenrir', 'c'];
    const a = sample(order[0]), b = sample(order[1]);
    assert.equal(a.checksum, b.checksum, `${name} timed checksum differs`);
    if (round) { samples[order[0]].push(a.ns); samples[order[1]].push(b.ns); }
  }
  report.cases.push({name, image: image.manifest, boundary_inputs: inputs.map(String), probe_count: probeInputs.length, samples,
    fenrir_ns_per_call: median(samples.fenrir) / repeats, c_ns_per_call: median(samples.c) / repeats,
    median_ratio: median(samples.fenrir) / median(samples.c)});
}
report.geometric_mean_ratio = Math.exp(report.cases.reduce((s, c) => s + Math.log(c.median_ratio), 0) / report.cases.length);
writeFileSync(resolve(out, 'report.json'), JSON.stringify(report, null, 2) + '\n');
console.log(JSON.stringify({report: resolve(out, 'report.json'), host_class: hostClass,
  ratios: Object.fromEntries(report.cases.map(c => [c.name, c.median_ratio])),
  geometric_mean_ratio: report.geometric_mean_ratio}, null, 2));
