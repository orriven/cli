#!/bin/sh
# Installs the latest orriven CLI from https://github.com/orriven/cli/releases.
#   curl -fsSL https://raw.githubusercontent.com/orriven/cli/main/install.sh | sh
# Options (environment): ORRIVEN_INSTALL_DIR (default /usr/local/bin, falling back to ~/.local/bin),
#                        ORRIVEN_VERSION (default: latest).
set -eu

REPO="orriven/cli"
os=$(uname -s | tr '[:upper:]' '[:lower:]')
arch=$(uname -m)
case "$os" in
  darwin|linux) ;;
  *) echo "orriven: unsupported OS '$os' — download a build from https://github.com/$REPO/releases" >&2; exit 1 ;;
esac
case "$arch" in
  x86_64|amd64) arch=amd64 ;;
  arm64|aarch64) arch=arm64 ;;
  *) echo "orriven: unsupported architecture '$arch'" >&2; exit 1 ;;
esac

if [ -n "${ORRIVEN_VERSION:-}" ]; then
  version="${ORRIVEN_VERSION#v}"
else
  version=$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" | sed -n 's/.*"tag_name": *"v\([^"]*\)".*/\1/p' | head -1)
  [ -n "$version" ] || { echo "orriven: could not determine the latest version" >&2; exit 1; }
fi

base="https://github.com/$REPO/releases/download/v$version"
archive="orriven_${version}_${os}_${arch}.tar.gz"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

echo "Downloading orriven v$version ($os/$arch)…"
curl -fsSL -o "$tmp/$archive" "$base/$archive"
curl -fsSL -o "$tmp/checksums.txt" "$base/checksums.txt"

expected=$(grep " $archive\$" "$tmp/checksums.txt" | awk '{print $1}')
if command -v sha256sum >/dev/null 2>&1; then actual=$(sha256sum "$tmp/$archive" | awk '{print $1}');
else actual=$(shasum -a 256 "$tmp/$archive" | awk '{print $1}'); fi
[ "$expected" = "$actual" ] || { echo "orriven: checksum mismatch for $archive" >&2; exit 1; }

tar -xzf "$tmp/$archive" -C "$tmp" orriven

dir="${ORRIVEN_INSTALL_DIR:-/usr/local/bin}"
if [ ! -w "$dir" ]; then
  if [ -z "${ORRIVEN_INSTALL_DIR:-}" ]; then dir="$HOME/.local/bin"; mkdir -p "$dir"; fi
fi
if [ -w "$dir" ]; then
  install -m 0755 "$tmp/orriven" "$dir/orriven"
else
  echo "Installing to $dir needs sudo."
  sudo install -m 0755 "$tmp/orriven" "$dir/orriven"
fi
echo "Installed $dir/orriven ($("$dir/orriven" --version))"
case ":$PATH:" in *":$dir:"*) ;; *) echo "Add $dir to your PATH." ;; esac
