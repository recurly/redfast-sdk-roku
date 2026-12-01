#!/usr/bin/env bash
# Runs the BrightScript unit tests headlessly with the brs-node emulator (needs Node >= 22).
# Usage: scripts/test.sh
set -euo pipefail
cd "$(dirname "$0")/.."

major=$(node -p 'process.versions.node.split(".")[0]')
if [ "$major" -lt 22 ]; then
  echo "brs-node needs Node 22 or newer (found $(node -v))" >&2
  exit 2
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for f in consts LocalStorage PromotionManager; do
  cp "components/redfast/$f.brs" "$work/$f.brs"
done
# The emulator rejects `continue` as an identifier (it is a keyword in newer BrightScript).
# Rename it in the temp copy only; the shipped file is untouched.
perl -pi -e 's/\bcontinue\b/keepGoing/g' "$work/consts.brs"
cp tests/*.brs "$work/"

out="$work/output.txt"
set +e
(cd "$work" && npx --yes -p brs-node@2.7.3 brs-cli \
  consts.brs LocalStorage.brs PromotionManager.brs framework.brs \
  suite_consts.brs suite_localstorage.brs suite_matching.brs suite_pathselection.brs \
  suite_prompts.brs suite_ping.brs runner.brs) 2>&1 | tee "$out"
set -e
grep -q '^RESULT: PASS' "$out"
