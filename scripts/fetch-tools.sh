#!/usr/bin/env bash
# Downloads, and checks, the helper programs that go inside a package.
# Usage: fetch-tools.sh <linux-amd64|linux-arm64|windows-x64> <payload folder>
set -euo pipefail

target="$1"
out="$2"

FFMPEG_VERSION=8.1.3-2
FFMPEG_SHA256=b65dd5011a80b5abec08bd559489cf188217238c8e38b5bf553504c974f5694d
WINSW_VERSION=v2.12.0
WINSW_SHA256=05b82d46ad331cc16bdc00de5c6332c1ef818df8ceefcd49c726553209b3a0da
# Piper reads the talks of the DJ when there is no other voice (MIT), with a Mexican voice (Apache-2.0)
PIPER_VERSION=2023.11.14-2
PIPER_VOICE=es_MX-claude-high
PIPER_VOICE_SHA256=3ef40a71ea63852cd8ab7e6fa7d2ecdcfa67a0b47c9c48e3f10e02ee02083ea0
PIPER_VOICE_JSON_SHA256=1afc81f703c0e4cb3b4d7c0dca096b8b54a98806807f0170cf5eb5557723c12d

case "$target" in
    linux-amd64) ytdlp=yt-dlp_linux; ytdlp_out=yt-dlp; deno=deno-x86_64-unknown-linux-gnu.zip
        piper=piper_linux_x86_64.tar.gz; piper_sha=a50cb45f355b7af1f6d758c1b360717877ba0a398cc8cbe6d2a7a3a26e225992 ;;
    linux-arm64) ytdlp=yt-dlp_linux_aarch64; ytdlp_out=yt-dlp; deno=deno-aarch64-unknown-linux-gnu.zip
        piper=piper_linux_aarch64.tar.gz; piper_sha=fea0fd2d87c54dbc7078d0f878289f404bd4d6eea6e7444a77835d1537ab88eb ;;
    windows-x64) ytdlp=yt-dlp.exe; ytdlp_out=yt-dlp.exe; deno=deno-x86_64-pc-windows-msvc.zip
        piper=piper_windows_amd64.zip; piper_sha=f3c58906402b24f3a96d92145f58acba6d86c9b5db896d207f78dc80811efcea ;;
    *) echo "Destino desconocido: $target" >&2; exit 1 ;;
esac

get() { curl -fsSL --retry 3 -o "$2" "$1"; }
check() { printf '%s  %s\n' "$1" "$2" | sha256sum -c --quiet -; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$out/tools"

ytdlp_base=https://github.com/yt-dlp/yt-dlp/releases/latest/download
get "$ytdlp_base/$ytdlp" "$work/$ytdlp"
get "$ytdlp_base/SHA2-256SUMS" "$work/ytdlp.sums"
check "$(awk -v f="$ytdlp" '$2 == f { print $1 }' "$work/ytdlp.sums")" "$work/$ytdlp"
install -m 755 "$work/$ytdlp" "$out/tools/$ytdlp_out"

deno_base=https://github.com/denoland/deno/releases/latest/download
get "$deno_base/$deno" "$work/$deno"
get "$deno_base/$deno.sha256sum" "$work/deno.sum"
check "$(grep -Eoi '[a-f0-9]{64}' "$work/deno.sum" | head -n 1 | tr '[:upper:]' '[:lower:]')" "$work/$deno"
unzip -q -o "$work/$deno" -d "$out/tools"
chmod 755 "$out/tools"/deno*

# The voice of the DJ that comes with Cosmiral: tools/piper (the server finds it next to its folder)
get "https://github.com/rhasspy/piper/releases/download/$PIPER_VERSION/$piper" "$work/$piper"
check "$piper_sha" "$work/$piper"
case "$piper" in
    *.zip) unzip -q -o "$work/$piper" -d "$out/tools" ;;
    *) tar -xzf "$work/$piper" -C "$out/tools" ;;
esac
mkdir -p "$out/tools/piper/voces"
voice_base="https://huggingface.co/rhasspy/piper-voices/resolve/main/es/es_MX/claude/high"
get "$voice_base/$PIPER_VOICE.onnx" "$out/tools/piper/voces/$PIPER_VOICE.onnx"
check "$PIPER_VOICE_SHA256" "$out/tools/piper/voces/$PIPER_VOICE.onnx"
get "$voice_base/$PIPER_VOICE.onnx.json" "$out/tools/piper/voces/$PIPER_VOICE.onnx.json"
check "$PIPER_VOICE_JSON_SHA256" "$out/tools/piper/voces/$PIPER_VOICE.onnx.json"

if [ "$target" = windows-x64 ]; then
    ffmpeg=jellyfin-ffmpeg_${FFMPEG_VERSION}_portable_win64-clang-gpl.zip
    get "https://github.com/jellyfin/jellyfin-ffmpeg/releases/download/v$FFMPEG_VERSION/$ffmpeg" "$work/ffmpeg.zip"
    check "$FFMPEG_SHA256" "$work/ffmpeg.zip"
    mkdir -p "$out/ffmpeg"
    unzip -q -o "$work/ffmpeg.zip" -d "$out/ffmpeg"

    mkdir -p "$out/winsw"
    get "https://github.com/winsw/winsw/releases/download/$WINSW_VERSION/WinSW-x64.exe" "$work/winsw.exe"
    check "$WINSW_SHA256" "$work/winsw.exe"
    install -m 755 "$work/winsw.exe" "$out/winsw/CosmiralService.exe"
fi
