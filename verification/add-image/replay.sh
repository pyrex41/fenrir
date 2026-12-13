#!/bin/sh
# From the checkout root, under the repository toolchain, after prove-add.
set -eu
out=${1:?expected arithmetic proof directory}
kernel=${2:?expected kernel archive}
buri=${3:?expected Buri repository}
shift 3
base=verification/add-image
run() {
    stage=$1
    shift
    echo "Checking $stage"
    python3 -B "$base/$stage.py" --from "$out" --replay "$@"
}
run prove --kernel "$kernel"
run application
run driver --kernel "$kernel"
run program
run process
run frame
run sail --buri "$buri" "$@"
run branch --buri "$buri"
run architecture
run cycle "$@"
run normal
run join
run paths
run transfer
run reporter
run negative
run access
run transfer_requests
run request_controls
run word_memory
run translation_setup
run first_save
run save_parameters
run word_controls
python3 -B "$base/audit.py" --from "$out"
python3 -B "$base/controls.py" "$out"
echo "Local program and selected Arm results replayed. Full source-to-image proof remains open."
