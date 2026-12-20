#!/usr/bin/env bash
# Runs hooks/pre-commit in a throwaway repo: a clean commit must pass, a commit
# with a planted token must be blocked, and a failing gate must block too.
# The token is generated at run time so this repo never contains one.
set -euo pipefail
hook="$(cd "$(dirname "$0")/.." && pwd)/hooks/pre-commit"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"
git init -q -b main
git config user.name hook-test
git config user.email hook-test@example.invalid
mkdir -p .githooks && cp "$hook" .githooks/pre-commit && chmod +x .githooks/pre-commit
git config core.hooksPath .githooks
git config hooks.gate none

fail() { echo "FAIL: $*" >&2; exit 1; }

echo "hello" > clean.txt
git add clean.txt
git commit -q -m "clean" || fail "a clean commit was blocked"
echo "ok: clean commit passes"

token="ghp_$(openssl rand -hex 18)"
printf 'GITHUB_TOKEN=%s\n' "$token" > leak.env
git add leak.env
if git commit -q -m "leak" 2>/dev/null; then fail "a commit with a planted token went through"; fi
git rm -q --cached leak.env && rm leak.env
echo "ok: planted token is blocked"

git config hooks.gate false
echo "more" >> clean.txt
git add clean.txt
if git commit -q -m "gate" 2>/dev/null; then fail "a failing gate did not block the commit"; fi
echo "ok: failing gate blocks the commit"
echo "PASS"
