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

# 2. Enforce write-once evidence/gpu-gate-*.tsv receipts and strictly append-only FAILURE_LEDGER.tsv
if git diff --cached --name-status -- 'evidence/gpu-gate-*.tsv' | grep -qE '^[MDCR]'; then
  echo "PRE-COMMIT FAIL: existing receipt under evidence/ was modified, renamed, or deleted (write-once)." >&2
  exit 1
fi
if git diff --cached --name-status -- evidence/FAILURE_LEDGER.tsv | grep -qE '^[DR]'; then
  echo "PRE-COMMIT FAIL: evidence/FAILURE_LEDGER.tsv cannot be deleted or renamed." >&2
  exit 1
fi
if git diff --cached --unified=0 -- evidence/FAILURE_LEDGER.tsv | grep -qE '^-[^-]'; then
  echo "PRE-COMMIT FAIL: evidence/FAILURE_LEDGER.tsv is append-only (prior rows cannot be modified or deleted)." >&2
  exit 1
fi

# 3. Run Pure-Omega release governance gate (17 checks + 16 negative-control mutants)
./build release-gate

# 4. Run fast Pure-Omega host test suite
./build test
EOF
chmod 755 "$HOOK"
echo "Installed pre-commit hook at $HOOK"
