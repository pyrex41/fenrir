#!/bin/sh
# Independent HOL Light replay for the Boolean cut or the signed overflow relation.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=$(mkdir -p "$1" && cd "$1" && pwd)
case ${2:-cover} in
  cover)
    python3 -B "$here/hol_cover.py" > "$out/cover.ml"
    script=cover.ml
    marker=FENRIR_HOL_PASS
    log=check.log ;;
  add)
    cp "$here/hol_add.ml" "$out/hol_add.ml"
    script=hol_add.ml
    marker=FENRIR_HOL_ADD_PASS
    log=add.log ;;
  *) echo "expected cover or add" >&2; exit 2 ;;
esac
image=debian@sha256:e67eeead736ff7bbe258ef088bff683635c561b1fcfefad0806c1df4ab49ce0e
if [ ! -f "$out/packages.sha256" ]; then
  docker run --rm --platform linux/arm64 --cpus=2 --memory=3g -v "$out:/save" "$image" sh -ec '
    apt-get -o Acquire::Retries=1 -o Acquire::http::Timeout=15 update -qq
    apt-get -y --no-install-recommends -o Dir::Cache::archives=/save --download-only install hol-light=20230128-1+b1 libnum-ocaml-dev'
fi
(cd "$out" && shasum -a 256 ./*.deb > packages.sha256)
cmp "$here/hol_packages.sha256" "$out/packages.sha256"
docker run --rm --platform linux/arm64 --network none --cpus=2 --memory=3g \
  -v "$out:/pkgs:ro" "$image" sh -ec '
  export DEBIAN_FRONTEND=noninteractive
  dpkg -i /pkgs/*.deb
  timeout 300 hol-light < "/pkgs/$1"' sh "$script" > "$out/$log" 2>&1
if grep -E 'Error:|Exception:|Error in included file' "$out/$log"; then exit 1; fi
grep -x "$marker" "$out/$log"
