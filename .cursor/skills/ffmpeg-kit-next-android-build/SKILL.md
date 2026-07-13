---
name: ffmpeg-kit-next-android-build
description: Build FFmpegKitNext for Android from a JSON config or interactive questionnaire. Use when the user asks to compile/build FFmpegKitNext for Android, customize codecs/libraries, create a new build profile, or submit a build-configs/*.json file for compilation.
disable-model-invocation: false
---

# FFmpegKitNext Android Build Skill

Build customized **FFmpegKitNext** Android `.aar` packages from repository configs or an interactive Q&A flow.

## When to Use

- User wants to **build/compile** FFmpegKitNext for Android
- User provides or references `build-configs/*.json`
- User wants to **customize codecs** (vvenc, x264, openssl, etc.)
- User asks to repeat a previous build with changes

## Repository Layout

```
build-configs/
  schema.json                  # JSON schema for configs
  android-arm64-custom.json    # Example: user's confirmed profile
scripts/
  build-from-config.sh         # Config → nix-android.sh command
.cursor/skills/ffmpeg-kit-next-android-build/
  SKILL.md                     # This file
```

## Workflow A — Config File (Preferred)

1. **Read** the user's config: `build-configs/<name>.json`
2. **Validate** against `build-configs/schema.json` (check conflicts below)
3. **Preview** command:
   ```bash
   chmod +x scripts/build-from-config.sh
   ./scripts/build-from-config.sh build-configs/<name>.json --dry-run
   ```
4. **Build** in tmux (long-running):
   ```bash
   ./scripts/build-from-config.sh build-configs/<name>.json --run 2>&1 | tee android-build-<name>.log
   ```
5. **Verify** output:
   ```
   prebuilt/bundle-android-aar-<api>-maven/com/arthenica/ffmpeg-kit-next/<version>/ffmpeg-kit-next-<version>.aar
   ```
6. **Publish** (if `release.upload` is true): tarball + `gh release create`

## Workflow B — Interactive Questionnaire

If no config exists, ask **one question at a time** in this order. When two libraries overlap, force a choice.

| # | Topic | Overlap / notes |
|---|--------|-----------------|
| 1 | Architectures | arm64_v8a, arm_v7a, arm_v7a_neon, x86, x86_64 |
| 2 | GPL acceptance | Required for x264, x265, xvidcore, libvidstab, rubberband |
| 3 | H.266 vvenc | Native vvc decode is always in FFmpeg 8.1 |
| 4 | H.264 encode | **x264 OR openh264** (or neither) |
| 5 | H.265 encode | **x265 OR kvazaar** (or neither) |
| 6 | AV1 decode | dav1d vs native only |
| 7 | AV1 encode | **libaom OR libsvtav1** (or neither) |
| 8 | VP8/VP9 encode | libvpx (decode is native) |
| 9 | MP3 encode | **lame OR shine** (or neither) |
| 10 | Opus encode | opus |
| 11 | AMR | opencore_amr decode; vo_amrwbenc for WB encode |
| 12 | HTTPS | **openssl OR gnutls** (NEVER both) |
| 13 | Subtitle burn-in | libass + fontconfig + freetype + fribidi + harfbuzz |
| 14 | Video stabilization | libvidstab (GPL) |
| 15 | Audio tempo/pitch | rubberband (GPL) vs built-in `atempo` |
| 16 | SRT streaming | srt |
| 17 | OCR | tesseract (+ leptonica dep) |
| 18 | WebP | libwebp |
| 19 | JPEG XL | libjxl |
| 20 | Theora | libtheora |
| 21 | iLBC | libilbc |
| 22 | LC3 | liblc3 |
| 23 | Speex | speex |
| 24 | Audio fingerprint | chromaprint |
| 25 | Resampling | soxr vs built-in |
| 26 | Image scaling | zimg vs built-in scale |
| 27 | Xvid | xvidcore (GPL) |
| 28 | MP2 encode | twolame |
| 29 | SDL display | sdl (rare on Android) |
| 30 | MediaCodec HW | android_media_codec (**recommend true**) |
| 31 | zlib | android_zlib (**recommend true**) |

After all answers: **write** `build-configs/<name>.json`, then follow Workflow A.

## Config File Format

```json
{
  "name": "android-arm64-custom",
  "platform": "android",
  "nix_profile": "android-r27d",
  "api_level": 24,
  "gpl": true,
  "architectures": {
    "arm64_v8a": true,
    "arm_v7a": false,
    "arm_v7a_neon": false,
    "x86": false,
    "x86_64": false
  },
  "libraries": {
    "vvenc": true,
    "x264": true,
    "openssl": true,
    "android_media_codec": true,
    "android_zlib": true
  },
  "options": { "rebuild_ffmpeg": true },
  "release": {
    "github_tag": "android-arm64-custom-8.1.0",
    "upload": true,
    "notes": "Optional release notes"
  }
}
```

Library keys map to `--enable-<flag>` via `scripts/build-from-config.sh`. See `build-configs/schema.json` for all keys.

## Hard Rules (Validate Before Build)

1. **Never** enable `openssl` and `gnutls` together — FFmpeg configure fails
2. **Never** use `--full` with both TLS libs; prefer explicit config
3. `gpl: true` required when enabling: x264, x265, xvidcore, libvidstab, rubberband
4. `libass: true` should include fontconfig, freetype, fribidi, harfbuzz
5. Do **not** use `--full --enable-gpl` unless user explicitly wants every library
6. `prebuilt/` is gitignored — publish via GitHub Release for user download

## Prerequisites (Cloud / CI)

```bash
# Nix (Determinate installer)
curl -fsSL https://install.determinate.systems/nix | sh -s -- install --no-confirm
export PATH="/nix/var/nix/profiles/default/bin:$PATH"

# Start daemon if no systemd
sudo /nix/var/nix/profiles/default/bin/nix-daemon &

# rsync required at end of ffmpeg.sh
sudo apt-get install -y rsync
```

## Build Commands (Manual)

```bash
export PATH="/nix/var/nix/profiles/default/bin:$PATH"
export NIX_USER_CONF_FILES=/workspace/nix.conf
cd /workspace

./nix-android.sh -p android-r27d \
  --enable-gpl --enable-vvenc --enable-x264 ... \
  --disable-arm-v7a --disable-arm-v7a-neon --disable-x86 --disable-x86-64 \
  --rebuild-ffmpeg
```

Use **tmux** for builds; expect **1–4+ hours** depending on library count.

## Outputs

| Artifact | Path |
|----------|------|
| AAR | `prebuilt/bundle-android-aar-<api>-maven/com/arthenica/ffmpeg-kit-next/<ver>/ffmpeg-kit-next-<ver>.aar` |
| POM | same directory |
| Native intermediates | `prebuilt/android-arm64-<api>/` |

## Publish Release

```bash
mkdir -p /opt/cursor/artifacts/ffmpeg-kit-android
cp prebuilt/bundle-android-aar-24-maven/com/arthenica/ffmpeg-kit-next/8.1.0/*.aar /opt/cursor/artifacts/ffmpeg-kit-android/
cp prebuilt/bundle-android-aar-24-maven/com/arthenica/ffmpeg-kit-next/8.1.0/*.pom /opt/cursor/artifacts/ffmpeg-kit-android/
tar -czf /opt/cursor/artifacts/ffmpeg-kit-android-<tag>.tar.gz -C /opt/cursor/artifacts ffmpeg-kit-android/

gh release create <tag> /opt/cursor/artifacts/ffmpeg-kit-android-<tag>.tar.gz \
  --title "..." --notes "..." --repo qianjujun/ffmpeg-kit-next
```

## Gradle Integration (User Local)

```groovy
repositories {
    maven { url "file:///path/to/bundle-android-aar-24-maven" }
    mavenCentral()
}
dependencies {
    implementation 'com.arthenica:ffmpeg-kit-next:8.1.0'
}
android {
    defaultConfig {
        ndk { abiFilters 'arm64-v8a' }
    }
}
```

## Codec Quick Reference

| Need | Config keys |
|------|-------------|
| H.266 encode | `vvenc` |
| H.266 decode | (native, no key) |
| H.264 encode | `x264` and/or `openh264` |
| H.265 encode | `x265` and/or `kvazaar` |
| AV1 decode | `dav1d` (optional, native exists) |
| AV1 encode | `libaom` and/or `libsvtav1` |
| HTTPS | `openssl` OR `gnutls` |
| HW accel | `android_media_codec` |
| Subtitles | `libass` + font stack |
| Stabilization | `libvidstab` |

## Creating a New Config

1. Copy `build-configs/android-arm64-custom.json` → `build-configs/<your-name>.json`
2. Edit `libraries` and `architectures`
3. Set `release.github_tag`
4. Tell the agent: **「按 build-configs/<your-name>.json 编译」**

The agent MUST load this skill first, then read the config, validate, build, and publish.
