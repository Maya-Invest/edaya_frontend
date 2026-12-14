#!/bin/sh
# Use a separate loopback relay and a throwaway credential, independent of Codex.
set -eu
cd "$(dirname "$0")/.."
umask 077
mkdir -p build
dir=$(mktemp -d build/levit-audit.XXXXXXXX)
trap 'rm -rf "$dir"' EXIT
printf '{"EDAYA_LEVIT_TOKEN":"%s"}\n' "$(openssl rand -hex 32)" > "$dir/defines.json"
flutter build web --debug --no-pub --no-web-resources-cdn --no-wasm-dry-run \
  -t lib/main_inspect.dart --output "$dir/web" --dart-define=ADMIN_INSPECT=true \
  --dart-define=API_URL=http://127.0.0.1:14987 --dart-define=EDAYA_LEVIT_PORT=19211 \
  --dart-define-from-file="$dir/defines.json"
bun tool/levit-audit.ts "$dir/web" "$dir/defines.json"
