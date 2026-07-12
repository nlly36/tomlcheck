#!/usr/bin/env bash
set -euo pipefail

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
pass=0
fail=0

check_ok() {
  local name=$1 file=$2
  if "$root/bin/tomlcheck" "$file" >"$tmp/out" 2>"$tmp/err"; then
    pass=$((pass + 1))
    printf 'ok - %s\n' "$name"
  else
    fail=$((fail + 1))
    printf 'not ok - %s\n' "$name"
    sed 's/^/  /' "$tmp/err"
  fi
}

check_fail() {
  local name=$1 file=$2 pattern=$3
  if "$root/bin/tomlcheck" "$file" >"$tmp/out" 2>"$tmp/err"; then
    fail=$((fail + 1))
    printf 'not ok - %s (expected failure)\n' "$name"
  elif ! grep -q "$pattern" "$tmp/err"; then
    fail=$((fail + 1))
    printf 'not ok - %s (missing: %s)\n' "$name" "$pattern"
    sed 's/^/  /' "$tmp/err"
  else
    pass=$((pass + 1))
    printf 'ok - %s\n' "$name"
  fi
}

check_ok valid-fixture "$root/tests/fixtures/valid.toml"

cat >"$tmp/duplicate.toml" <<'EOF'
title = "first"
title = "second"
EOF
check_fail duplicate-key "$tmp/duplicate.toml" 'duplicate key'

cat >"$tmp/bad-key.toml" <<'EOF'
bad key = true
EOF
check_fail invalid-key "$tmp/bad-key.toml" 'invalid key'

cat >"$tmp/bad-value.toml" <<'EOF'
enabled = maybe
EOF
check_fail invalid-value "$tmp/bad-value.toml" 'invalid value'

cat >"$tmp/array-table.toml" <<'EOF'
[[job]]
name = "one"
[[job]]
name = "two"
EOF
check_ok array-tables "$tmp/array-table.toml"

"$root/bin/tomlcheck" --quiet "$root/tests/fixtures/valid.toml" >"$tmp/quiet.out" 2>"$tmp/quiet.err"
if [[ -s $tmp/quiet.out ]]; then
  fail=$((fail + 1))
  printf 'not ok - quiet-mode (unexpected output)\n'
else
  pass=$((pass + 1))
  printf 'ok - quiet-mode\n'
fi

if "$root/bin/tomlcheck" "$tmp/missing.toml" >"$tmp/out" 2>"$tmp/err"; then
  fail=$((fail + 1))
  printf 'not ok - missing-file\n'
else
  pass=$((pass + 1))
  printf 'ok - missing-file\n'
fi

printf '%d passed, %d failed\n' "$pass" "$fail"
[[ $fail -eq 0 ]]
