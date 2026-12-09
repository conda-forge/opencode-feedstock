#!/usr/bin/env bash
set -euxo pipefail

export OPENCODE_VERSION="${PKG_VERSION}"
export OPENCODE_CHANNEL=latest

if [[ "${target_platform}" == win-64 ]]; then
  # Vite cannot follow the public asset symlinks from the Windows source extraction.
  bun -e '
    import { copyFileSync, readdirSync, rmSync } from "node:fs";
    import { basename, join } from "node:path";

    const assetDir = "packages/ui/src/assets";
    const faviconDir = join(assetDir, "favicon");
    const assets = [
      ...readdirSync(faviconDir).map((name) => join(faviconDir, name)),
      join(assetDir, "images", "social-share.png"),
      join(assetDir, "images", "social-share-zen.png"),
    ];

    for (const source of assets) {
      const destination = join("packages/app/public", basename(source));
      rmSync(destination, { force: true });
      copyFileSync(source, destination);
    }
  '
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
  bun -e '
    import { copyFileSync, mkdirSync } from "node:fs";
    import { dirname } from "node:path";

    const [source, destination] = Bun.argv.slice(-2);
    mkdirSync(dirname(destination), { recursive: true });
    copyFileSync(source, destination);
  ' "dist/${DIST}/bin/opencode.exe" "${LIBRARY_PREFIX}/bin/opencode.exe"
else
  install -Dm755 "dist/${DIST}/bin/opencode" "${PREFIX}/bin/opencode"
fi
popd
