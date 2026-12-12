#!/bin/sh
# Run the actual Fenrir model. The script supplies the commentary.
set -eu
cd "$(dirname "$0")/../.."
case "$#" in 0|1) ;; *) echo 'usage: breakfast.sh [bandit|waffles|surprise]' >&2; exit 2 ;; esac
case "${1:-surprise}" in
  bandit) policy=highest ;;
  waffles) policy=lowest ;;
  surprise) policy="prandom:$$" ;;
  *) echo 'usage: breakfast.sh [bandit|waffles|surprise]' >&2; exit 2 ;;
esac
printf '%s\n' 'THE LAST DOUGHNUT' '6:01 AM. The bakery is closed. The bag is unattended.'
run=$(sh frontend/fenrir.sh run examples/raccoons/last-doughnut.fen "$policy")
case "$run" in
  *'outcome: Ok (tuple Doughnut Crumbs)'*)
    echo 'Bandit got the doughnut. Waffles is filing a class action.' ;;
  *'outcome: Ok (tuple Crumbs Doughnut)'*)
    echo 'Waffles got the doughnut. Bandit has requested a recount.' ;;
  *) printf 'Bakery incident. Preserve the crumbs.\n%s\n' "$run" >&2; exit 1 ;;
esac
