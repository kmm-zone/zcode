#!/usr/bin/env bash
# Everything that must pass before a package is published.
#   scripts/test-packages.sh
#   scripts/test-packages.sh --fix        first sync the package changelogs from the root CHANGELOG.md
#   ZCODE_CORE_PATH=../zcode-core/packages/flutter scripts/test-packages.sh    # before zcode_core is on pub.dev
set -uo pipefail
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FAIL=0; step() { echo; echo "== $1"; }; run() { "$@" || { echo "   -> FAILED"; FAIL=1; }; }
[ "${1:-}" = "--fix" ] && { step "sync package changelogs from the root CHANGELOG.md"; run ./scripts/test-version.sh --sync; }
step "versions";  run ./scripts/test-version.sh
step "packages";  run python3 scripts/check_packages.py
echo; if [ $FAIL -eq 0 ]; then echo "ALL CHECKS PASSED - publishable."; else echo "NOT PUBLISHABLE - see failures above."; fi; exit $FAIL