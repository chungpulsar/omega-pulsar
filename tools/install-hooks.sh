#!/bin/sh
# SPDX-License-Identifier: MIT
# Opt-in git pre-commit hook enforcing ./build test, ./build release-gate, and append-only evidence/.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
HOOK="$ROOT/.git/hooks/pre-commit"

cat > "$HOOK" <<'EOF'
#!/bin/sh
set -eu
ROOT=$(git rev-parse --show-toplevel)
cd "$ROOT"

# 1. Enforce clean whitespace (Drake-style git diff --check)
git diff --cached --check

# 2. Enforce append-only evidence/ (never modify, rename, or delete existing receipts)
if git diff --cached --name-status -- evidence/ | grep -qE '^[MDCR]'; then
  echo "PRE-COMMIT FAIL: existing file under evidence/ was modified, renamed, or deleted (append-only)." >&2
  exit 1
fi

# 3. Run release governance gate (with negative-control mutants)
sh tests/test_release_gate.sh

# 4. Run fast Pure-Omega host test suite
./build test
EOF
chmod 755 "$HOOK"
echo "Installed pre-commit hook at $HOOK"
