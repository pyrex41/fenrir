"""Run from the Apple Silicon checkout. Builds real workers, exercises OTP and
checks surviving SQLite records from an independent, read-only connection."""
import hashlib
import json
import os
from pathlib import Path
import platform
import sqlite3
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
SERVICE = ROOT/'host/service'
BASE = os.getenv('FENRIR_SOLO5_IMAGE','fenrir-track1-solo5:38e0c348be23-arm64')
SCRIPT = 'host/service/test/cancellation.escript'
WORKER = 'benchmarks/durable/native'
ENV = dict(os.environ,FENRIR_NATIVE_BACKEND='shen',FENRIR_REQUIRE_SHEN_TYPING='1')
LIMIT = 4*1024*1024


def require(value, reason):
    if not value:
        raise ValueError(reason)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def command(*args, env=ENV, stdin=subprocess.DEVNULL, timeout=240, negative=None, expected=0):
    with tempfile.TemporaryFile() as f:
        p = subprocess.run(args,cwd=ROOT,stdin=stdin,stdout=f,stderr=subprocess.STDOUT,
                           timeout=timeout,env=env)
        require(f.tell() < LIMIT, 'output limit')
        f.seek(0)
        output = f.read().decode()
    if negative is not None:
        require(p.returncode and negative in output,'mutant survived or failed for a different reason')
    elif p.returncode != expected:
        raise RuntimeError(f'{args[0]} failed ({p.returncode})\n{output[-1200:]}')
    return output.strip()


def guest(image, *args, env=None, **kwargs):
    variables = [y for k,v in (env or {}).items() for y in ('-e',k+'='+v)]
    return command('docker','run','--rm','--platform','linux/arm64','--network','none',
                   '--user',f'{os.getuid()}:{os.getgid()}',*variables,
                   '-v',f'{ROOT}:/src','-w','/src','--entrypoint','sh',image,'-ec',*args,**kwargs)


def prepare(out):
    image = ENV.get('FENRIR_RECOVERY_IMAGE')
    if not image:
        with (SERVICE/'Dockerfile.recovery').open('rb') as f:
            command('docker','build','--platform','linux/arm64','--iidfile',out/'container.id',
                    '--build-arg','SOLO5_IMAGE='+BASE,'-',stdin=f,timeout=480)
        image = (out/'container.id').read_text().strip()
    image = command('docker','image','inspect','--format','{{.Id}}',image,timeout=30)
    artifact = out/'accepted-job.json'
    command('sh','frontend/fenrir.sh','emit','examples/service/accepted-job.fen',artifact)
    require(artifact.read_bytes()==(SERVICE/'artifacts/accepted-job.json').read_bytes(),'artifact drift')
    # Mutate only the isolated test module. No selectable leak mode in the service.
    bad = out/'mutant'
    bad.mkdir()
    text = (SERVICE/'src/fenrir_wait.erl').read_text()
    site = '{reply,cancelled,remove(Ref,State)}'
    require(text.count(site)==1,'cleanup control site changed')
    (bad/'fenrir_wait.erl').write_text(text.replace(site,'{reply,cancelled,State}'))
    guest(image,'''mkdir "$OUT/ebin"
        node host/service/tools/build-image.mjs "$OUT/accepted-job.json" "$OUT/guest" 2 2 2 2
        erlc -Wall -Werror -o "$OUT/ebin" host/service/src/*.erl benchmarks/durable/*.erl
        erlc -Wall -Werror -o "$OUT/mutant" "$OUT/mutant/fenrir_wait.erl"
        cc -O2 -Wall -Wextra -Werror host/service/c_src/fenrir_sqlite_port.c -lsqlite3 -o "$OUT/linux-sqlite"
        cp "$FENRIR_SOLO5/bin/solo5-spt" "$OUT/tender"
        ''',env={'OUT':'/src/'+str(out.relative_to(ROOT))})
    desc = json.loads((out/'guest/image.json').read_bytes())
    for k in ('image','batch_dir'):
        desc[k] = str(ROOT/Path(desc[k]).relative_to('/src'))
    desc['tender'] = str(out/'tender')
    (out/'image.json').write_text(json.dumps(desc))
    prefix = ENV.get('FENRIR_SQLITE_PREFIX') or ENV.get('SQLITE_PREFIX')
    flags = ['-I'+prefix+'/include','-L'+prefix+'/lib'] if prefix else []
    command('cc','-O2','-Wall','-Wextra','-Werror',*flags,'host/service/c_src/fenrir_sqlite_port.c',
            '-lsqlite3','-o',out/'mac-sqlite')
    return image


def stored(path):
    db = sqlite3.connect(path.as_uri()+'?mode=ro',uri=True,timeout=5)
    try:
        require(db.execute('pragma integrity_check').fetchall()==[('ok',)],'database integrity')
        require(not db.execute('pragma foreign_key_check').fetchall(),'dangling rows')
        return {name:[list(r) for r in db.execute('select '+cols+' from '+name+' order by 1,2')]
                for name,cols in [('reports','tenant,id,digest,hex(payload)'),('jobs','tenant,id,report,status'),
                    ('request_keys','tenant,key,digest,r_tenant,r_key,r_digest,r_report,r_job'),('tenants','tenant,next')]}
    finally:
        db.close()


def validate(folder,graph):
    data = json.loads((folder/'results.json').read_bytes())
    require(data['contract']==graph['contract'],'contract')
    expected = {'before_dispatch','cancel_first','commit_first','overlap','owner_exit','reply_first',
                'worker_kill','restart','changed','foreign','no_dedup','respond_before_commit'}
    require(len(data['cases'])==len(expected) and {r['name'] for r in data['cases']}==expected,'missing case')
    for row in data['cases']:
        name = row['name']
        if name=='respond_before_commit':
            require(row['detected']=='reply_without_records','early reply not detected')
            continue
        disk = stored(folder/(name+'.db'))
        row['sqlite'] = disk
        if name=='no_dedup':
            require(row['detected']=='duplicate_job' and len(disk['jobs'])==2,'missing duplicate')
            continue
        kind = name if name in ('changed','foreign') else 'same'
        key = {'overlap':'commit_first','owner_exit':'cancel_first'}.get(name,name)
        g = graph['graphs'][kind]
        case = g[key] if key in g else g['history']
        end = case['states'][-1]
        require(row['response']==end[3] and row['waiters']==0,'wrong reply or live route')
        tenant = int(name=='foreign')
        receipt = ['conflict',0,0] if name=='changed' else ['accepted',[tenant,0,0,0,0]]
        require(row['retry']==receipt,'wrong receipt or conflict identity')
        slots = [i for i,x in enumerate(end[4:]) if x=='original']
        require(disk==dict(reports=[[t,0,0,'00'] for t in slots],jobs=[[t,0,0,'pending'] for t in slots],
            request_keys=[[t,0,0,t,0,0,0,0] for t in slots],tenants=[[0,1],[1,int(1 in slots)]]),
            'durable projection differs from wait model')
        before = 0 if name in ('before_dispatch','cancel_first','owner_exit') else 1
        require(row['at_boundary']==[before]*3,'atomicity at rendezvous')
        require(row['recovered'][0][3]==int(name!='before_dispatch') and row['recovered'][1][3]==0,
                'wrong post-restart counter')
    return data


def campaign(out,mode,image,graph):
    env = dict(ENV,FENRIR_MEMORY=mode)
    work = out/mode
    work.mkdir()
    for target in ('macos-arm64','solo5-arm64-spt'):
        print(mode,target,flush=True)
        folder = work/target
        folder.mkdir()
        mac = target=='macos-arm64'
        worker = folder/'worker'
        command('sh',WORKER+('/build-mac.sh' if mac else '/build-spt.sh'),worker,env=env)
        port = out/('mac-sqlite' if mac else 'linux-sqlite')
        if mac:
            checks = command('python3',WORKER+'/check.py',worker)
            macenv = dict(env,FENRIR_SQLITE_PORT=str(port),FENRIR_REFERENCE_PORT=str(worker),
                          ERL_FLAGS=f'+S 2:2 +SDcpu 1 +SDio 1 -pa {out}/ebin')
            def execute(phase=None, mutant=False, **kwargs):
                e = dict(macenv)
                if mutant:
                    e['ERL_FLAGS'] += f' -pa {out}/mutant'
                command('escript',SCRIPT,out/'image.json',SERVICE/'priv/spt-launch',
                        folder/'no-cleanup' if mutant else folder,*([phase] if phase else []),env=e,**kwargs)
        else:
            top = '/src/'+str(out.relative_to(ROOT))
            here = '/src/'+str(folder.relative_to(ROOT))

            def execute(phase=None, mutant=False, **kwargs):
                flags = '+S 2:2 +SDcpu 1 +SDio 1 -pa '+top+'/ebin'
                if mutant:
                    flags += ' -pa '+top+'/mutant'
                guest(image,'exec escript '+SCRIPT+' "$TOP/guest/image.json" /src/host/service/priv/spt-launch "$HERE"'
                      +(' '+phase if phase else ''),
                      env={'TOP':top,'HERE':here+('/no-cleanup' if mutant else ''),'FENRIR_SQLITE_PORT':top+'/linux-sqlite',
                           'FENRIR_NATIVE_SERVICE_IMAGE':here+'/worker','FENRIR_REFERENCE_PORT':'/src/'+WORKER+'/launch-spt.sh',
                           'ERL_FLAGS':flags},**kwargs)
        execute()
        (folder/'no-cleanup').mkdir()
        execute(mutant=True,negative='cancellation_leaked_route')
        execute('halt',expected=86)
        point, action, pid = (folder/'halt.txt').read_text().split()
        require(point=='s4_after_commit' and action=='halt_node' and pid.isdigit(),'unexpected halt')
        # This connection observes the abandoned WAL before the next BEAM starts.
        post_crash = stored(folder/'abrupt.db')
        execute('recover')
        after_retry = stored(folder/'abrupt.db')
        result = validate(folder,graph)
        result.update(memory=mode,target=target,worker_sha256=sha(worker),adapter_sha256=sha(port))
        reference, = [c for c in result['cases'] if c['name']=='restart']
        require(post_crash==after_retry==reference['sqlite'],'wrong state after abrupt shutdown')
        require(json.loads((folder/'after-restart.json').read_bytes())==reference['final'],'restart replay')
        result.update(cleanup_control='cancellation_leaked_route',
                      halt=dict(point=point,action=action,exit=86,before_restart=post_crash,after_retry=after_retry))
        if mac:
            result.update(port_controls=checks.splitlines())
        yield result


def main():
    require(platform.system()=='Darwin' and platform.machine()=='arm64','Apple Silicon host required')
    out = Path(sys.argv[1]).resolve()
    require(out.is_relative_to(ROOT/'build'),'choose a fresh directory under build/')
    out.mkdir(parents=True)
    print('checking model',flush=True)
    checked = command('python3','verification/maude/check-wait.py',timeout=600)
    graph = json.loads(checked)
    golden = ROOT/'verification/extensions/wait.json'
    # Compare graph identities and witnesses. Permit a different installation
    # of the pinned tools, retaining the actual tool identities in this report.
    for k,v in json.loads(golden.read_bytes()).items():
        if k not in ('jit','maude'):
            require(graph[k]==v,'stale wait evidence '+k)
    require(graph['maude']=='3.5.1','use the pinned Maude')
    image = prepare(out)
    data = dict(contract=graph['contract'],model_sha256=sha(golden),maude=graph['maude'],jit=graph['jit'],
                recovery_image=image,solo5_image=command('docker','image','inspect','--format','{{.Id}}',BASE),
                artifact=sha(out/'accepted-job.json'),host=platform.platform(),
                sources={str(p.relative_to(ROOT)):sha(p) for p in [*sorted((SERVICE/'src').glob('*.erl')),
                         ROOT/SCRIPT, Path(__file__).resolve(),SERVICE/'c_src/fenrir_sqlite_port.c',
                         SERVICE/'Dockerfile.recovery',SERVICE/'tools/build-image.mjs',
                         ROOT/'examples/service/accepted-job.fen',ROOT/'benchmarks/durable/fenrir_port_reference.erl',
                         *[ROOT/WORKER/name for name in ('port.c','mac.c','spt.c','build.mjs','memory.sh',
                                                         'build-mac.sh','build-spt.sh','launch-spt.sh','check.py')],
                         *[ROOT/'runtime/native'/name for name in ('managed.c','heap.c')]]},
                beam={p.name:sha(p) for p in sorted((out/'ebin').glob('*.beam'))})
    data['runs'] = [row for mode in ('rc','gc') for row in campaign(out,mode,image,graph)]
    require(len(data['runs'])==4,'missing lane')
    (out/'report.json').write_text(json.dumps(data,indent=2,sort_keys=True)+'\n')
    print('checked four lanes and independently reopened their SQLite files',flush=True)


if __name__=='__main__':
    main()
