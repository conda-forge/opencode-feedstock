#!/usr/bin/env bash
set -euxo pipefail

export OPENCODE_VERSION="${PKG_VERSION}"
export OPENCODE_CHANNEL=latest

if [[ "${target_platform}" == win-64 ]]; then
  # Vite cannot follow the public asset symlinks from the Windows source extraction.
  for asset in packages/ui/src/assets/favicon/* \
    packages/ui/src/assets/images/social-share.png \
    packages/ui/src/assets/images/social-share-zen.png; do
    cp --remove-destination -- "${asset}" "packages/app/public/${asset##*/}"
  done
fi

bun install --frozen-lockfile --ignore-scripts

pushd packages/opencode
bunx --bun license-checker-rseidelsohn --production --plainVertical --out "${SRC_DIR}/third-party-licenses.txt"
# upstream runs the compiled binary as a smoke test before it is installed,
# so point it at the libraries bun was linked against
case "${target_platform}" in
  linux-*) export LD_LIBRARY_PATH="${BUILD_PREFIX}/lib" ;;
  osx-*)   export DYLD_FALLBACK_LIBRARY_PATH="${BUILD_PREFIX}/lib" ;;
esac
bun run script/build.ts --single --skip-install
unset LD_LIBRARY_PATH DYLD_FALLBACK_LIBRARY_PATH

case "${target_platform}" in
  linux-64)      DIST=opencode-linux-x64 ;;
  linux-aarch64) DIST=opencode-linux-arm64 ;;
  osx-64)        DIST=opencode-darwin-x64 ;;
  osx-arm64)     DIST=opencode-darwin-arm64 ;;
  win-64)        DIST=opencode-windows-x64 ;;
esac

if [[ "${target_platform}" == win-64 ]]; then
  bin_dir="${LIBRARY_PREFIX//\\//}/bin"
  mkdir -p -- "${bin_dir}"
  cp -- "dist/${DIST}/bin/opencode.exe" "${bin_dir}/opencode.exe"
else
  install -Dm755 "dist/${DIST}/bin/opencode" "${PREFIX}/bin/opencode"
fi
popd
