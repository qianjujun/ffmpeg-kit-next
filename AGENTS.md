# AGENTS.md

## Cursor Cloud specific instructions

`FFmpegKitNext` is a **build-system / native-library monorepo**, not a runnable service. It has
no server, database, ports, or web UI. The "products" are the FFmpegKit wrapper libraries built
from source (FFmpeg + wrapper) for Android, Apple, Linux, Flutter and React Native. "Running the
app" means building a native library and executing an FFmpeg/FFprobe command through its API.
See `README.md`, `linux/README.md`, and `react-native/BUILD.md` for the standard documented flow.

### Toolchain already provisioned in the VM snapshot
These are installed once (not by the update script) and persist in the snapshot:
- **Nix** (single-user, `~/.nix-profile`). It is auto-sourced from `~/.bashrc`, so `nix` works in
  fresh shells. If it ever isn't, run `. "$HOME/.nix-profile/etc/profile.d/nix.sh"`.
- **`rapidjson-dev`** (apt) — required headers for the Linux build.

### Building the Linux library (verified working on this Linux x86_64 VM)
```bash
export NIX_USER_CONF_FILES=/workspace/nix.conf   # already set by the nix-*.sh wrappers
./nix-linux.sh -p default        # builds FFmpeg + ffmpegkit; output in prebuilt/bundle-linux
```
- The Nix **profile is `default`** on Linux (equivalently `linux-x86_64-glibc-2_40`). The
  README's `linux-full` name does **not** exist in `flake.nix` and will fail.
- The build **downloads FFmpeg sources on first run (network required)** and logs to
  `build.log` (git-ignored). Harmless `libncursesw.so.6 ... no version information` warnings
  appear throughout — ignore them.
- Default build enables **no external libraries** (minimal). Add `--enable-<lib>` / `--enable-gpl`
  for more; run `./nix-linux.sh --help` for options.

### Linking / running a Linux app against the built library (non-obvious gotchas)
- `prebuilt/bundle-linux/ffmpeg-kit-next/pkgconfig/ffmpeg-kit-next.pc` **omits `libavdevice`**,
  but `libffmpegkit.so` needs it. Link explicitly, e.g.:
  ```bash
  BUNDLE=/workspace/prebuilt/bundle-linux/ffmpeg-kit-next
  g++ -std=c++11 app.cpp -o app -I"$BUNDLE/include" -L"$BUNDLE/lib" \
      -lffmpegkit -lavdevice -lavfilter -lavformat -lavcodec -lswscale -lswresample -lavutil -lstdc++
  ```
- At runtime set `LD_LIBRARY_PATH="$BUNDLE/lib"` (executable RUNPATH does not propagate to the
  transitive libavdevice dependency).
- **Gotcha:** FFmpegKit installs its own signal handlers, which can make the binary appear to
  "abort" when launched under a wrapping process manager. Run FFmpegKit binaries from a real
  interactive shell / `tmux` session, not a one-shot spawn, when you need reliable exit handling.

### Other platforms
- **Android:** `./nix-android.sh -p android-r27d` — the Nix profile supplies SDK/NDK/CMake/JDK17.
  Heavy build; feasible here but not part of the quick smoke test.
- **Apple (iOS/iPadOS/macOS/tvOS):** require macOS + Xcode ≥ 26 — **not buildable on this Linux VM.**
- **Flutter / React Native:** wrappers that consume the native Android/Apple binaries; copy them
  in with `react-native/copy_local_binaries.sh` / `flutter/flutter/copy_local_binaries.sh`.

### React Native JS package
- `cd react-native && npm install` installs the JS deps. There are **no jest tests** (`npm test`
  exits non-zero with "No tests found").
- `npm run lint` is **broken out-of-the-box** due to pre-existing dependency version conflicts:
  `@react-native-community/eslint-config@2` pulls `@typescript-eslint@3`, incompatible with the
  `eslint@8` the root `package.json` requires (and its plugins end up nested/unhoisted). This is a
  repo dependency issue, not an environment one.
