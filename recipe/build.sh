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