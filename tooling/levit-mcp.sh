#!/bin/sh
# The client owns this process and its stdio. Keep stdout for MCP only.
set -eu
cd "$(dirname "$0")/.."
if [ ! -f .dart_tool/package_config.json ]; then
  echo 'Run flutter pub get in edaya_mobile before starting Levit MCP.' >&2
  exit 1
fi

# Publish the same local credential to Flutter and the server. Concurrent
# starts must never overwrite a running server's credential.
if ! command -v dart >/dev/null; then
  # GUI clients often start without the user's FVM path.
  sdk=$(sed -n 's@.*"rootUri": "file://\(.*\)/packages/flutter".*@\1@p' .dart_tool/package_config.json)
  PATH="$sdk/bin/cache/dart-sdk/bin:$PATH"
  export PATH
fi
umask 077
file=.dart_tool/edaya-levit.json
if [ ! -e "$file" ]; then
  tmp=$(mktemp .dart_tool/levit.XXXXXX)
  trap 'rm -f "$tmp"' EXIT
  secret=$(openssl rand -hex 32)
  printf '{"EDAYA_LEVIT_TOKEN":"%s"}\n' "$secret" > "$tmp"
  ln "$tmp" "$file" 2>/dev/null || test -f "$file"
  rm -f "$tmp"
  trap - EXIT
fi
LEVIT_MCP_TOKEN=$(sed -n 's/^{"EDAYA_LEVIT_TOKEN":"\([0-9a-f]\{64\}\)"}$/\1/p' "$file")
if [ "${#LEVIT_MCP_TOKEN}" -ne 64 ]; then
  echo 'Invalid .dart_tool/edaya-levit.json. Stop inspection and remove it to rotate the token.' >&2
  exit 1
fi
export LEVIT_MCP_TOKEN
exec dart run levit_mcp:levit_mcp --port 19210 \
  --allow-web-origin http://127.0.0.1:14176 \
  --allow-web-origin http://127.0.0.1:14177
