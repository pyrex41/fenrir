#!/bin/sh
# Remote-effect regressions (spec/tc1/EFFECTS.md §12). TESTS ONLY.
#
# Stub peer: supervisor/test/fenrir_member.erl is compiled as fenrir_member.
# Solo5 guests are not built. fenrir_relay, fenrir_journal and fenrir_wire are
# the real sources. The signature digest is tools/solo5/remote-build.mjs
# signatureDigest of the operation signature, which does not include the function.
#
# Default mode requires the stronger properties. --boundaries also exercises
# both probes, checking the exact known counterexamples as well as the
# same-key replay and signature refusal that are in the current contract.
set -eu
case "$*" in
    "") mode=strict ;;
    --boundaries) mode=boundaries ;;
    *) echo "usage: $0 [--boundaries]" >&2; exit 2 ;;
esac
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
src="$root/supervisor/src"
test="$root/supervisor/test"
mkdir -p "$root/build"
out=$(mktemp -d "$root/build/remote-effect-regress.XXXXXXXX")
echo "Remote-effect logs in $out"
ebin="$out/ebin"
mkdir -p "$ebin" "$out/vm" "$out/upgrade" "$out/replay" "$out/signature"
erlc -Werror -o "$ebin" \
  "$src/fenrir_journal.erl" "$src/fenrir_relay.erl" "$src/fenrir_run.erl" \
  "$src/fenrir_sup.erl" "$src/fenrir_member_sup.erl" "$src/fenrir_supervisor_app.erl" \
  "$src/fenrir_wire.erl" \
  "$test/fenrir_member.erl" "$test/fenrir_regress.erl"
cp "$src/fenrir_supervisor.app.src" "$ebin/fenrir_supervisor.app"
# Real digest of the Ledger.add signature. The function body is not an input.
digest=$(node --input-type=module -e '
import {signatureDigest} from "./tools/solo5/remote-build.mjs";
process.stdout.write(signatureDigest({class:"remote", name:"Ledger", operations:[
  {name:"add", argument_type:"I64", read_only:false, result_type:["Tuple","I64","I64"]}
]}));
')
echo "signature digest $digest"
export FENRIR_SIGNATURE_DIGEST="$digest"
mkdir "$out/journal"
ERL_CRASH_DUMP="$out/journal/erl_crash.dump" RUN_DIR="$out/journal" FENRIR_PEER_VERSION=1 FENRIR_STUB_SCRIPT=vm1 \
    erl -noshell -pa "$ebin" -run fenrir_regress journal

fail=0
echo "---- vm loss ----"
export RUN_DIR="$out/vm"
export FENRIR_PEER_VERSION=1
export FENRIR_STUB_SCRIPT=vm1
cd "$out/vm"
erl -noshell -pa "$ebin" -run fenrir_regress vm_phase1 >"$out/vm1.stdout" 2>&1 &
shell_pid=$!
i=0
while [ ! -f "$out/vm/READY" ]; do
  i=$((i + 1))
  if [ "$i" -gt 100 ]; then
    echo "phase 1 did not become ready" >&2
    cat "$out/vm1.stdout" >&2 || true
    kill -9 "$shell_pid" 2>/dev/null || true
    exit 2
  fi
  sleep 0.1
done
# Limit the crash to the just-started test VM. Erlang may exec beam.smp
# directly or start it as a child of the launcher on Linux.
beam=$shell_pid
comm=$(ps -p "$beam" -o comm=)
if [ "${comm##*/}" != beam.smp ] && [ -d /proc ]; then
    beam=$(ps -o pid=,comm= --ppid "$shell_pid" | awk '$2=="beam.smp" {print $1; exit}')
    comm=$(ps -p "$beam" -o comm=)
fi
[ "${comm##*/}" = beam.smp ] || { echo "unexpected test VM: $comm" >&2; exit 2; }
kill -9 "$beam"
wait "$shell_pid" || true
if kill -0 "$beam" 2>/dev/null; then echo 'test VM is still running' >&2; exit 2; fi

# Run controls on separate directories to leave the strict traces intact.
cp "$out/vm/peer.store" "$out/replay/peer.store"
for check in replay_key bad_signature; do
    case "$check" in replay_key) dir=replay ;; bad_signature) dir=signature ;; esac
    (cd "$out/$dir" && RUN_DIR="$out/$dir" erl -noshell -pa "$ebin" -run fenrir_regress "$check") \
        >"$out/$check.stdout" 2>&1 || { cat "$out/$check.stdout" >&2; exit 2; }
    echo "PASS $check"
done
export FENRIR_STUB_SCRIPT=vm2
set +e
erl -noshell -pa "$ebin" -run fenrir_regress vm_phase2 >"$out/vm2.stdout" 2>&1
vm=$?
set -e
echo "vm_phase2 exit $vm"
cat "$out/vm1.stdout" "$out/vm2.stdout"
if [ "$vm" -ne 1 ] && [ "$vm" -ne 0 ]; then exit "$vm"; fi
if [ "$vm" -ne 0 ]; then fail=1; fi

echo "---- upgrade ----"
export RUN_DIR="$out/upgrade"
export FENRIR_PEER_VERSION=2
export FENRIR_STUB_SCRIPT=upgrade
set +e
erl -noshell -pa "$ebin" -run fenrir_regress upgrade >"$out/upgrade.stdout" 2>&1
up=$?
set -e
echo "upgrade exit $up"
cat "$out/upgrade.stdout"
if [ "$up" -ne 1 ] && [ "$up" -ne 0 ]; then exit "$up"; fi
if [ "$up" -ne 0 ]; then fail=1; fi

if [ "$mode" = boundaries ]; then
    # A crash, a different diagnostic or an unexpected result requires review.
    # Never infer a known counterexample merely from a nonzero exit code.
    [ "$vm" -eq 1 ] && [ "$up" -eq 1 ] || { echo "probe outcomes changed" >&2; exit 2; }
    grep -q '^FAIL vm_loss_not_delivered: not_delivered offered for key 7,' "$out/vm2.stdout"
    grep -q '^FAIL vm_loss_double_apply: cell 0 is 10 ' "$out/vm2.stdout"
    grep -q '^FAIL upgrade_version_safe: reply 21, expected 11 ' "$out/upgrade.stdout"
    printf '%s\n' 'apply key=7 arg=5 value=5' 'apply key=9 arg=5 value=10' | cmp - "$out/vm/peer.acts"
    printf '%s\n' 'not_delivered status=0 value=0' 'reply status=0 value=10' | cmp - "$out/vm/caller.outcomes"
    printf '%s\n' 'apply key=1 arg=1 value=21' | cmp - "$out/upgrade/peer.acts"
    printf '%s\n' 'reply status=0 value=21' | cmp - "$out/upgrade/caller.outcomes"
    echo "::warning::Reproduced both counterexamples. Whole-VM recovery and peer version compatibility remain open."
    exit 0
fi
if [ "$fail" -ne 0 ]; then
  echo "remote-effect regressions: FAIL (whole-VM loss or version compatibility)"
  exit 1
fi
echo "remote-effect regressions: pass"
exit 0
