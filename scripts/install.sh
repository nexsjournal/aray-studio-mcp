#!/bin/sh
set -eu

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
install_root="${ARAY_STUDIO_MCP_HOME:-$HOME/Library/Application Support/ARayStudioMCP}"
binary="$install_root/bin/dogsc-mcp"

if ! command -v swift >/dev/null 2>&1; then
  echo "Swift 6 is required. Install Xcode 16 or newer." >&2
  exit 1
fi

echo "Building dogsc-mcp..."
cd "$repo_root"
swift build -c release --product dogsc-mcp
build_binary="$(swift build -c release --show-bin-path)/dogsc-mcp"

install -d "$install_root/bin" "$install_root/Resources/Agent"
install -m 755 "$build_binary" "$binary"
cp "$repo_root"/Resources/Agent/*.md "$install_root/Resources/Agent/"

cat <<EOF

Installed: $binary

Use this absolute path as the MCP "command". Do not use "~" in JSON config:

$binary

ARay Studio must be open with a project before the server can edit it.
EOF
