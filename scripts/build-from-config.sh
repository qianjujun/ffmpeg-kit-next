#!/usr/bin/env bash
# Generate and optionally run FFmpegKitNext Android build from a JSON config.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  scripts/build-from-config.sh <config.json> [--dry-run]
  scripts/build-from-config.sh <config.json> --run

Examples:
  scripts/build-from-config.sh build-configs/android-arm64-custom.json --dry-run
  scripts/build-from-config.sh build-configs/android-arm64-custom.json --run
EOF
}

if [[ $# -lt 1 ]]; then
  usage >&2
  exit 1
fi

CONFIG_FILE="$1"
MODE="${2:---dry-run}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ ! -f "${CONFIG_FILE}" ]]; then
  echo "error: config not found: ${CONFIG_FILE}" >&2
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "error: python3 is required" >&2
  exit 1
fi

read -r -d '' PY_SCRIPT <<'PY' || true
import json
import sys

config_path = sys.argv[1]
with open(config_path, "r", encoding="utf-8") as f:
    cfg = json.load(f)

LIBRARY_FLAGS = {
    "vvenc": "vvenc",
    "x264": "x264",
    "x265": "x265",
    "openh264": "openh264",
    "kvazaar": "kvazaar",
    "dav1d": "dav1d",
    "libaom": "libaom",
    "libsvtav1": "libsvtav1",
    "libvpx": "libvpx",
    "lame": "lame",
    "opus": "opus",
    "opencore_amr": "opencore-amr",
    "vo_amrwbenc": "vo-amrwbenc",
    "openssl": "openssl",
    "gnutls": "gnutls",
    "libass": "libass",
    "fontconfig": "fontconfig",
    "freetype": "freetype",
    "fribidi": "fribidi",
    "harfbuzz": "harfbuzz",
    "libvidstab": "libvidstab",
    "rubberband": "rubberband",
    "srt": "srt",
    "tesseract": "tesseract",
    "libwebp": "libwebp",
    "libjxl": "libjxl",
    "libtheora": "libtheora",
    "libilbc": "libilbc",
    "liblc3": "liblc3",
    "speex": "speex",
    "chromaprint": "chromaprint",
    "soxr": "soxr",
    "zimg": "zimg",
    "xvidcore": "xvidcore",
    "twolame": "twolame",
    "sdl": "sdl",
    "shine": "shine",
    "android_media_codec": "android-media-codec",
    "android_zlib": "android-zlib",
}

GPL_LIBS = {"x264", "x265", "xvidcore", "libvidstab", "rubberband"}

arch = cfg.get("architectures", {})
libs = cfg.get("libraries", {})
opts = cfg.get("options", {})

args = ["./nix-android.sh", "-p", cfg.get("nix_profile", "android-r27d")]

if cfg.get("gpl"):
    args.append("--enable-gpl")

enabled = [name for name, on in libs.items() if on]
for key in enabled:
    flag = LIBRARY_FLAGS.get(key)
    if not flag:
        raise SystemExit(f"unknown library key: {key}")
    args.append(f"--enable-{flag}")

if arch.get("arm_v7a") is False:
    args.append("--disable-arm-v7a")
if arch.get("arm_v7a_neon") is False:
    args.append("--disable-arm-v7a-neon")
if arch.get("arm64_v8a") is False:
    args.append("--disable-arm64-v8a")
if arch.get("x86") is False:
    args.append("--disable-x86")
if arch.get("x86_64") is False:
    args.append("--disable-x86-64")

if libs.get("openssl") and libs.get("gnutls"):
    raise SystemExit("openssl and gnutls cannot both be enabled")

if opts.get("rebuild_ffmpeg", True):
    args.append("--rebuild-ffmpeg")
if opts.get("no_archive"):
    args.append("--no-archive")
if opts.get("jobs"):
    args.append(f"--jobs={opts['jobs']}")

for gpl_lib in GPL_LIBS:
    if libs.get(gpl_lib) and not cfg.get("gpl"):
        raise SystemExit(f"{gpl_lib} requires gpl: true")

if libs.get("libass"):
    for dep in ("fontconfig", "freetype", "fribidi", "harfbuzz"):
        if not libs.get(dep):
            print(f"warning: libass enabled but {dep} is false; build may fail", file=sys.stderr)

print(" ".join(args))
PY

BUILD_CMD="$(python3 -c "${PY_SCRIPT}" "${CONFIG_FILE}")"

echo "Config: ${CONFIG_FILE}"
echo "Command: ${BUILD_CMD}"

if [[ "${MODE}" == "--dry-run" ]]; then
  exit 0
fi

if [[ "${MODE}" != "--run" ]]; then
  echo "error: unknown mode '${MODE}' (use --dry-run or --run)" >&2
  exit 1
fi

export PATH="/nix/var/nix/profiles/default/bin:${PATH:-}"
export NIX_USER_CONF_FILES="${ROOT_DIR}/nix.conf"
cd "${ROOT_DIR}"

if ! command -v rsync >/dev/null 2>&1; then
  echo "warning: rsync not found; installing..."
  sudo apt-get update -qq && sudo apt-get install -y -qq rsync
fi

if ! command -v nix >/dev/null 2>&1; then
  echo "error: nix is not installed. See SKILL.md prerequisites." >&2
  exit 1
fi

eval "${BUILD_CMD}"
