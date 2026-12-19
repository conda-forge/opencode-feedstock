#!/usr/bin/env brush
set -euxo pipefail

export OPENCODE_VERSION="${PKG_VERSION}"
export OPENCODE_CHANNEL=latest

# Build the same Rune Web assets used by the upstream release.
export OPENCODE_WEB_DIR="${SRC_DIR}/packages/desktop/target/web"
export CARGO_HOME="${CARGO_HOME:-${SRC_DIR}/.cargo-home}"
export CC_wasm32_unknown_unknown=clang
export AR_wasm32_unknown_unknown=llvm-ar
# The external Git HTTPS helper aborts on the Windows CI runner.
if [[ "${target_platform}" == win-64 ]]; then
    export CARGO_NET_GIT_FETCH_WITH_CLI=false
fi
pwsh -NoLogo -NoProfile -File packages/desktop/scripts/web.ps1 -NoServe -FastRelease

bun install --frozen-lockfile --ignore-scripts

pushd packages/cli
bunx --bun license-checker-rseidelsohn --production --plainVertical --out "${SRC_DIR}/third-party-licenses.txt"
# --single builds only this platform, --skip-install keeps the already installed
# native packages (the all-libc reinstall is only needed for the musl targets),
# and --skip-ripgrep leaves ripgrep to the system copy on PATH, which the run
# requirements provide.
bun run script/build.ts --single --skip-install --skip-ripgrep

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

# Keep the caller's Conda environment when launched via pixi global.
pixi_dir="${PREFIX//\\//}/etc/pixi/opencode"
mkdir -p -- "${pixi_dir}"
touch -- "${pixi_dir}/global-ignore-conda-prefix"
