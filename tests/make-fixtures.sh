#!/usr/bin/env bash
# Create two disposable Git repositories (a producer and a consumer) with local
# bare remotes, for smoke-testing the multi-agent skill.
# Usage: bash tests/make-fixtures.sh <empty-or-new-directory>
set -euo pipefail

root=${1:?usage: make-fixtures.sh <directory>}
mkdir -p "$root"
root=$(cd "$root" && pwd -P)
[ -z "$(ls -A "$root")" ] || { echo "refusing: $root is not empty" >&2; exit 1; }

init_repo() { # name
  mkdir -p "$root/$1/src" "$root/$1/test"
  git -C "$root/$1" init -q -b main
  git -C "$root/$1" config user.name smoke
  git -C "$root/$1" config user.email smoke@example.invalid
}

publish() { # name
  git -C "$root/$1" add -A
  git -C "$root/$1" commit -qm init
  git init -q --bare -b main "$root/$1-remote.git"
  git -C "$root/$1" remote add origin "$root/$1-remote.git"
  git -C "$root/$1" push -q -u origin main
  git -C "$root/$1" remote set-head origin main
}

api=ma-smoke-api
init_repo "$api"
cat >"$root/$api/package.json" <<'EOF'
{
  "name": "ma-smoke-api",
  "version": "1.0.0",
  "type": "module",
  "private": true,
  "scripts": {
    "lint": "node --check src/greet.js && node --check src/sum.js",
    "test": "node --test"
  }
}
EOF
cat >"$root/$api/src/greet.js" <<'EOF'
export function greet(name) {
  return { message: `Hello ${name}` };
}
EOF
cat >"$root/$api/src/sum.js" <<'EOF'
export function sum(values) {
  return values.reduce((a, b) => a + b, 0);
}
EOF
cat >"$root/$api/test/greet.test.js" <<'EOF'
import test from 'node:test';
import assert from 'node:assert/strict';
import { greet } from '../src/greet.js';

test('greets', () => assert.deepEqual(greet('Ada'), { message: 'Hello Ada' }));
EOF
cat >"$root/$api/AGENTS.md" <<'EOF'
# Agent notes

- Plain ESM JavaScript, no dependencies, 2-space indent, single quotes.
- Verify with `npm run lint` and `npm test`.
- The return shape of `greet` is a public contract consumed by ma-smoke-web.
EOF
publish "$api"

web=ma-smoke-web
init_repo "$web"
cat >"$root/$web/package.json" <<'EOF'
{
  "name": "ma-smoke-web",
  "version": "1.0.0",
  "type": "module",
  "private": true,
  "scripts": {
    "lint": "node --check src/render.js",
    "test": "node --test"
  }
}
EOF
cat >"$root/$web/src/render.js" <<'EOF'
export function render(response) {
  return `<p>${response.message}</p>`;
}
EOF
cat >"$root/$web/test/render.test.js" <<'EOF'
import test from 'node:test';
import assert from 'node:assert/strict';
import { render } from '../src/render.js';

test('renders', () => assert.equal(render({ message: 'Hi' }), '<p>Hi</p>'));
EOF
cat >"$root/$web/AGENTS.md" <<'EOF'
# Agent notes

- Plain ESM JavaScript, no dependencies, 2-space indent, single quotes.
- Verify with `npm run lint` and `npm test`.
- Consumes the return value of `greet` from ma-smoke-api.
EOF
publish "$web"

echo "$root/$api"
echo "$root/$web"
