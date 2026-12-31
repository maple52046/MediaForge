# MediaForge

MediaForge is a focused macOS desktop application for probing, previewing,
trimming, and converting one media file at a time. Rust calls FFmpeg libraries
directly, while Flutter owns the desktop presentation and native preview.

![MediaForge window: native preview, trim timeline, and export pane](docs/images/mediaforge-screenshot.png)

*Rendered mockup of the dark-theme window at its default size; layout, labels,
and colours match the Flutter application.*

## Development

Requirements:

- Apple Silicon Mac running macOS 13 or later
- Rust 1.88.0 with `rustfmt` and `clippy`
- Flutter 3.47.0 with Dart 3.13.0
- `flutter_rust_bridge_codegen` 2.12.0
- Clang, `make`, `pkg-config`, `curl`, `tar`, and Xcode command-line tools

Initialize the pinned FFmpeg source after cloning:

```bash
git submodule update --init third_parties/FFmpeg
```

Build the repository media dependencies and run the desktop application:

```bash
bash scripts/build-media-deps-macos.sh
cd app
flutter pub get --enforce-lockfile
flutter run -d macos
```

Run the complete source, integration, and release-package verification suite:

```bash
bash scripts/verify.sh
```

The ignored FFmpeg integration test creates synthetic fixtures with a
developer-only `ffmpeg` CLI, then exercises the application's direct library
backend:

```bash
cargo test -p mediaforge-ffmpeg --test transcode -- --ignored
```

## Application icon

The icon master is `packaging/icon/mediaforge-icon.svg`. The macOS asset
catalog PNGs and the Windows `app_icon.ico` are generated from it and
committed, so builds need no rasterizer. After editing the master, regenerate
them with librsvg and ImageMagick 7 installed:

```bash
bash scripts/generate-app-icons.sh
```

The README screenshot is rendered the same way from
`docs/images/mediaforge-screenshot.svg` with the Inter font installed:

```bash
bash scripts/render-readme-screenshot.sh
```

## Reproducible media dependencies

Build FFmpeg 9.0.1 from the pinned submodule and install the LGPL shared
libraries into ignored repository-local output under
`vendor/ffmpeg/macos-arm64`:

```bash
bash scripts/build-media-deps-macos.sh
```

The dependency script refuses a missing, dirty, or incorrectly tagged FFmpeg
checkout. It separately verifies the LAME 3.100 source archive checksum,
disables GPL and nonfree FFmpeg components and CLI programs, enables
VideoToolbox and native AAC, and links LAME for MP3. Stable bundled library
names and `@rpath` install names keep build-machine and FFmpeg ABI paths out of
the application bundle.

Create unsigned Apple Silicon app and DMG artifacts and verify their linkage:

```bash
bash scripts/bundle-flutter-macos.sh
bash scripts/verify-flutter-macos-bundle.sh
```

The artifacts are written to
`target/release/bundle/macos/MediaForge.app` and
`target/release/bundle/dmg/MediaForge_0.2.2_aarch64.dmg`.

## Windows build

Windows builds run on a Windows x64 host. Requirements:

- Visual Studio 2022 with the "Desktop development with C++" workload
- Flutter 3.47.0 with Dart 3.13.0
- Rust 1.88.0 (`x86_64-pc-windows-msvc`) with `rustfmt` and `clippy` via rustup
- LLVM (`winget install LLVM.LLVM`) for the FFmpeg binding generator
- MSYS2 with the UCRT64 toolchain:
  `pacman -S --needed make diffutils pkg-config mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-nasm mingw-w64-ucrt-x86_64-binutils`

Build the media dependencies from an MSYS2 UCRT64 shell, then the application
from PowerShell:

```bash
bash scripts/build-media-deps-windows.sh
```

```powershell
powershell -ExecutionPolicy Bypass -File scripts/build-flutter-windows.ps1
```

The dependency script installs LGPL FFmpeg 9.0.1 and LAME DLLs into
`vendor/ffmpeg/windows-x64`, enables Media Foundation for H.264 encoding, and
refuses any DLL that imports a MinGW runtime library. The build script sets
`FFMPEG_DIR` and `LIBCLANG_PATH`, runs `flutter build windows --release`, checks
that every media DLL sits beside `mediaforge.exe`, stages the bundle with the
third-party notices and license texts under
`target/release/bundle/windows/MediaForge`, and writes
`target/release/bundle/windows/MediaForge_0.2.2_x64.zip`.

Run the Rust gates on Windows with the same environment the build script sets:

```powershell
$env:FFMPEG_DIR = "$PWD\vendor\ffmpeg\windows-x64"
$env:LIBCLANG_PATH = "$env:ProgramFiles\LLVM\bin"
$env:PATH = "$env:FFMPEG_DIR\bin;$env:PATH"
cargo fmt --check
cargo clippy --all-targets --all-features -- -D warnings
cargo test
```

See [Third-party notices](THIRD_PARTY_NOTICES.md) and
[macOS distribution](docs/distribution/macos.md) for licensing, clean-machine
verification, signing, and notarization guidance.
