#!/usr/bin/env bash
set -euxo pipefail

export OPENCODE_VERSION="${PKG_VERSION}"
export OPENCODE_CHANNEL=latest

bun install --frozen-lockfile --ignore-scripts

pushd packages/cli
bunx --bun license-checker-rseidelsohn --production --plainVertical --out "${SRC_DIR}/third-party-licenses.txt"
# --single builds only this platform, --skip-install keeps the already installed
# native packages (the all-libc reinstall is only needed for the musl targets),
# and --skip-ripgrep leaves ripgrep to the system copy on PATH, which the run
# requirements provide.
# --skip-web-ui: since 2.6 the browser UI (Rune Web) is a Rust/wasm build driven
# by a PowerShell script (packages/desktop/scripts/web.ps1), which needs
# wasm-bindgen, binaryen and pwsh (no osx-64 build on conda-forge). Build
# headless for now; the TUI and server API are unaffected.
bun run script/build.ts --single --skip-install --skip-ripgrep --skip-web-ui

case "${target_platform}" in
  linux-64)      DIST=cli-linux-x64 ;;
  linux-aarch64) DIST=cli-linux-arm64 ;;
  osx-64)        DIST=cli-darwin-x64 ;;
  osx-arm64)     DIST=cli-darwin-arm64 ;;
  win-64)        DIST=cli-windows-x64 ;;
esac

if [[ "${target_platform}" == win-64 ]]; then
  bin_dir="${LIBRARY_PREFIX//\\//}/bin"
  mkdir -p -- "${bin_dir}"
  cp -- "dist/${DIST}/bin/opencode.exe" "${bin_dir}/opencode.exe"
else
  install -Dm755 "dist/${DIST}/bin/opencode" "${PREFIX}/bin/opencode"
fi
popd