"""Emit FKL from the locked driver and generate a Rocq byte equality obligation."""
from pathlib import Path
import argparse
import subprocess
import shutil

from native import HERE, ROOT, JIT, sha, read, require, write
from toolchain import container
from architecture import audit_ordered


def generate(base, out):
    out.mkdir()
    driver = read(HERE/"driver.json")
    script = out/"live.shen"
    # Parsing more definitions before readback affects generated binder names.
    script.write_bytes((HERE/"capture.shen").read_bytes() +
                       b'\n(load "verification/add-image/packet.shen")\n')
    kernel = base/"driver_check/ShenOSKernel-43.7/klambda"
    with (out/"capture.log").open("wb") as log:
        subprocess.run([JIT/"bin/shen-jit", "script", script, ROOT/"models/tc0/i64.shen",
                        base/"pair/artifact", out, JIT/"lib", str(kernel)+"/"],
                       cwd=ROOT, check=True, stdout=log, stderr=subprocess.STDOUT, timeout=60)
    for name in ("installed.json", "initial.json"):
        require(sha(out/name) == driver["inputFiles"][name], "changed readback "+name)
    payload = (out/"store.fkl").read_bytes()
    require(0 < len(payload) <= 131072, "unexpected capture size")
    with (out/"LivePacket.v").open("w") as f:
        print("Require Import Link CaptureWire.\nOpen Scope N_scope.", file=f)
        chunks = []
        for i in range(0, len(payload), 128):
            chunks.append("part"+str(i))
            octets = ";".join(map(str, payload[i:i+128]))
            print(f"Definition part{i} : packet := [{octets}].", file=f)
        print("Definition live : packet := List.concat ["+";".join(chunks)+"].", file=f)
        print("""Fixpoint same_bytes (a b:packet) :=
  match a,b with
  | [],[] => true
  | x::xs,y::ys => if N.eqb x y then same_bytes xs ys else false
  | _,_ => false end.
Lemma same_bytes_sound a b : same_bytes a b = true -> a = b.
Proof.
  revert b. induction a as [|x xs IH]; intros [|y ys]; simpl; try congruence.
  destruct (N.eqb x y) eqn:E; [apply N.eqb_eq in E|discriminate].
  intro H. now rewrite E,(IH _ H).
Qed.
Theorem live_exact : live = frozen.
Proof. apply same_bytes_sound. vm_compute. reflexivity. Qed.
Theorem live_restored : restore_capture live = Some linked.
Proof. apply restore_exact. apply exact_packet. exact live_exact. Qed.
Print Assumptions live_exact.
Print Assumptions live_restored.""", file=f)


def verify(base):
    out = base/"live_packet"
    generate(base, out)
    modules = {"CaptureWire": 5, "CapturedProgram": 1, "LivePacket": 2}
    for obj in (base/"first_save").glob("*.vo"):
        require(obj.stem not in modules, "unexpected old module")
        shutil.copyfile(obj, out/obj.name)
    for name in ("CapturedProgram.v", "CaptureWire.v"):
        shutil.copyfile(HERE/name, out/name)
    shutil.copyfile(HERE/"sail/join.sh", out/"join.sh")
    container(base, "cd /proof/live_packet; sh join.sh "+" ".join(modules),
              "live_packet/proof.log", timeout=1800)
    for name, count in modules.items():
        audit_ordered(out/(name+".audit"), [[]]*count)
    write(out/"evidence.json", dict(
        format="fenrir-live-capture/1", closed=modules,
        files={name:sha(out/name) for name in
               ["store.fkl", "live.shen", "join.sh"]+[m+".v" for m in modules]},
        tools={name:sha(HERE/name) for name in ["packet.shen","live_capture.py"]},
        driver=sha(HERE/"driver.json"), jit=sha(JIT/"bin/shen-jit")))
    print("Live packet and restored local program checked.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--from", dest="base", required=True, type=Path)
    args = parser.parse_args()
    root = args.base.resolve()
    verify(root)
