#!/usr/bin/env sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"

echo "==> [1/5] Static preflight guardrails"
dart run tool/lint_guardrails.dart

echo "==> [2/5] Web renderer lint"
dart run tool/lint_web_renderer.dart

echo "==> [3/5] Flutter static analyzer"
flutter analyze

echo "==> [4/5] Flutter test suite"
flutter test

echo "==> [5/5] Sync server Node test suite"
(cd server && node --test ./*.test.mjs)

echo "ALL CHECKS PASSED."
