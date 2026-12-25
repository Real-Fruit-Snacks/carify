#!/bin/sh
# Installs carify to ~/.local/bin from the latest release, after checking its SHA-256.
#   curl -fsSL https://github.com/Real-Fruit-Snacks/carify/releases/latest/download/install.sh | sh
# Offline, in the folder unzipped from a release's carify-<version>-offline.zip:
#   sh ./install.sh    (run as a file next to carify, it installs that copy instead of downloading)
# To remove carify again:
#   sh ./install.sh --uninstall
# CARIFY_BIN=<dir>   install somewhere else
# CARIFY_REF=v1.4.0  install that release instead of the latest (v1.2.0 or newer)
# CARIFY_REF=main    install unreleased code, which has no checksum to check
# CARIFY_URL=<url>   download the script from a mirror you trust, without a checksum
set -eu

releases=https://github.com/Real-Fruit-Snacks/carify/releases
ref="${CARIFY_REF:-}"
bin="${CARIFY_BIN:-$HOME/.local/bin}"
fail() { echo "[x] $1" >&2; exit 1; }

case "${1:-}" in
    '') ;;
    --uninstall)
        [ -e "$bin/carify" ] || { echo "[i] Carify is not installed in $bin"; exit 0; }
        if ! grep -qs '^CARIFY_VERSION=' "$bin/carify"; then fail "$bin/carify is not Carify. Left it alone."; fi
        rm -f "$bin/carify"
        echo "[ok] Removed $bin/carify"
        echo "[i] If your shell profile adds $bin to PATH and nothing else uses it, remove that line."
        exit 0 ;;
    *) echo "[x] Unknown option: $1 (only --uninstall is supported)" >&2; exit 2 ;;
esac

# The folder this script is in when it runs as a file; empty when it is piped to sh.
# CARIFY_URL or CARIFY_REF still mean download.
here=
case "$0" in
    *install.sh) [ -n "${CARIFY_URL:-}$ref" ] || here=$(cd -- "$(dirname -- "$0")" && pwd) ;;
esac

# Where the script comes from, and the release's checksum list where there is one.
sums=
if [ -n "${CARIFY_URL:-}" ]; then
    url=$CARIFY_URL
else
    case "$ref" in
        '') url="$releases/latest/download/carify"; sums="$releases/latest/download/SHA256SUMS.txt" ;;
        v[0-9]*) url="$releases/download/$ref/carify"; sums="$releases/download/$ref/SHA256SUMS.txt" ;;
        *) url="https://raw.githubusercontent.com/Real-Fruit-Snacks/carify/$ref/carify" ;;
    esac
fi

download() {  # download <url> <file>
    if command -v curl >/dev/null 2>&1; then curl -fsSL "$1" -o "$2"
    elif command -v wget >/dev/null 2>&1; then wget -qO "$2" "$1"
    else fail "Install curl or wget, or unpack the offline ZIP."
    fi
}
sha256() {  # sha256 <file>
    if command -v sha256sum >/dev/null 2>&1; then sha256sum < "$1"
    elif command -v shasum >/dev/null 2>&1; then shasum -a 256 < "$1"
    elif command -v openssl >/dev/null 2>&1; then openssl dgst -sha256 -r < "$1"
    else fail "Install sha256sum, shasum or openssl to check the download."
    fi
}

mkdir -p "$bin"
[ ! -d "$bin/carify" ] || fail "A folder already exists at $bin/carify"
tmp=$(mktemp "$bin/.carify-XXXXXXXX")
list=
trap 'rm -f "$tmp" ${list:+"$list"}' EXIT

if [ -n "$here" ] && [ -f "$here/carify" ]; then
    from="$here/carify"
    echo "[i] Installing the local script from $from"
    cp "$from" "$tmp"
else
    from=$url
    echo "[i] Downloading Carify (${ref:-latest release})"
    download "$url" "$tmp" || fail "Could not download $url"
    if [ -n "$sums" ]; then
        list=$(mktemp "$bin/.carify-XXXXXXXX")
        download "$sums" "$list" || fail "Could not download the checksums from $sums. Nothing was installed."
        want=$(tr -d '\r' < "$list" | awk '$2 == "carify" || $2 == "*carify" { print $1 }')
        got=$(sha256 "$tmp"); got=${got%% *}
        if [ -z "$got" ] || [ "$want" != "$got" ]; then
            fail "The download does not match its SHA-256 in $sums. Nothing was installed."
        fi
        echo "[ok] SHA-256 matches the release"
    else
        echo "[!] This download has no checksum to check: $url" >&2
    fi
fi
if ! grep -q '^CARIFY_VERSION=' "$tmp"; then
    fail "Could not identify Carify in $from"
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
