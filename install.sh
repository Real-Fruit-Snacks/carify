#!/bin/sh
# Installs carify to ~/.local/bin.
#   curl -fsSL https://raw.githubusercontent.com/Real-Fruit-Snacks/carify/main/install.sh | sh
# Offline, in the folder unzipped from a release's carify-<version>-offline.zip:
#   sh ./install.sh    (run as a file next to carify, it installs that copy instead of downloading)
# CARIFY_BIN=<dir>   install somewhere else
# CARIFY_REF=v1.4.0  install a tagged version instead of main
# CARIFY_URL=<url>   download the script from a mirror
set -eu

ref="${CARIFY_REF:-main}"
bin="${CARIFY_BIN:-$HOME/.local/bin}"
url="${CARIFY_URL:-https://raw.githubusercontent.com/Real-Fruit-Snacks/carify/$ref/carify}"
# The folder this script is in when it runs as a file; empty when it is piped to sh.
# CARIFY_URL or CARIFY_REF still mean download.
here=
case "$0" in
    *install.sh) [ -n "${CARIFY_URL:-}${CARIFY_REF:-}" ] || here=$(cd -- "$(dirname -- "$0")" && pwd) ;;
esac

mkdir -p "$bin"
[ ! -d "$bin/carify" ] || { echo "[x] A folder already exists at $bin/carify" >&2; exit 1; }
tmp=$(mktemp "$bin/.carify-XXXXXXXX")
trap 'rm -f "$tmp"' EXIT

if [ -n "$here" ] && [ -f "$here/carify" ]; then
    from="$here/carify"
    echo "[i] Installing the local script from $from"
    cp "$from" "$tmp"
elif command -v curl >/dev/null 2>&1; then
    from=$url
    echo "[i] Downloading Carify ($ref)"
    curl -fsSL "$url" -o "$tmp"
elif command -v wget >/dev/null 2>&1; then
    from=$url
    echo "[i] Downloading Carify ($ref)"
    wget -qO "$tmp" "$url"
else
    echo "[x] Install curl or wget, or unpack the offline ZIP." >&2; exit 1
fi
if ! grep -q '^CARIFY_VERSION=' "$tmp"; then
    echo "[x] Could not identify Carify in $from" >&2; exit 1
fi
chmod u+x "$tmp"
mv -f "$tmp" "$bin/carify"
echo "[ok] Installed $bin/carify"

case ":$PATH:" in
    *":$bin:"*) ;;
    *) echo "[i] To use carify from any folder, add this to your shell profile"
       echo "      export PATH=\"$bin:\$PATH\"" ;;
esac
if ! command -v ffmpeg >/dev/null 2>&1 || ! command -v ffprobe >/dev/null 2>&1; then
    echo "[!] Install FFmpeg with ffprobe before converting a video."
    echo "    Debian or Ubuntu    sudo apt install ffmpeg"
    echo "    macOS               brew install ffmpeg"
fi
echo "[i] Preview a file with carify --dry-run movie.mkv"
