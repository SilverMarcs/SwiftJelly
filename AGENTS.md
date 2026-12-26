# FinStream

Jellyfin client for iOS, iPadOS, tvOS and macOS (all 26+). One multiplatform app target `FinStream` plus the tvOS-only `TopShelf` extension, which builds with the tvOS destination. There are no test targets.

## Releases

- Every push to `main` releases to App Review on every platform (`.github/workflows/app-store-release.yml`). Changes that only touch `*.md`, `Screenshots/`, `LICENSE` or `.github/` don't release; `[skip ci]` in the commit message skips one.
- CI picks and commits the version bump. Don't edit `MARKETING_VERSION` or `CURRENT_PROJECT_VERSION` yourself.

## Build

- Scheme `FinStream`, project `FinStream.xcodeproj`. Don't run `xcodebuild -list` to find them.
- Compile check, one platform at a time (pick the one you changed):

  ```bash
  xcslot xcodebuild -project FinStream.xcodeproj -scheme FinStream -destination 'generic/platform=iOS Simulator' ARCHS=arm64 build -quiet
  xcslot xcodebuild -project FinStream.xcodeproj -scheme FinStream -destination 'generic/platform=tvOS Simulator' ARCHS=arm64 build -quiet
  xcslot xcodebuild -project FinStream.xcodeproj -scheme FinStream -destination 'platform=macOS' build -quiet
  ```

  `ARCHS=arm64` stops the generic simulator destination from also compiling x86_64. Build all three once before finishing when you touched shared code; while iterating, build only the platform you're working on.
- To launch or install what you built, take the products out of the slot. `--products-to <dir>` is an xcslot option: put it right after `xcodebuild`, before the xcodebuild arguments, or xcslot exits 64:

  ```bash
  xcslot xcodebuild --products-to build/Products -project FinStream.xcodeproj -scheme FinStream -destination 'platform=macOS' build -quiet
  ```
- Code under `#if os(tvOS)`, the `tvOS/` folders and `TopShelf/` only compile in the tvOS build; `macOS/` folders only in the macOS build.

## Run

- `./run.sh ios|ipad|tvos|macos` builds through xcslot and launches. Add `--device` for a connected device.
- iPhone and iPad simulators come from `agent-sim acquire [--ipad]`; release them with `agent-sim release <udid>`. `agent-sim` has no Apple TV simulators: `./run.sh tvos` boots the newest existing one. Don't create or delete simulators.

## Agent workflow

- Work in your own worktree and run Git there without `-C` to the main checkout.
- Move scratch files to the Trash with `trash` instead of `rm -rf`.
