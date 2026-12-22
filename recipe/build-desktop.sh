set -euxo pipefail

cd packages/desktop

export OPENCODE_RUNE_BUILD_CHANNEL=local
export OPENCODE_CONDA_BUILD=1
export OPENCODE_RUNE_VERSION="${PKG_VERSION}"
export OPENCODE_RUNE_WINDOW_TITLE="OpenCode"
export CARGO_BUILD_JOBS="${CARGO_BUILD_JOBS:-2}"

case "${target_platform}" in
  linux-64)
    export CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER="${CC}"
    ;;
  linux-aarch64)
    export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER="${CC}"
    ;;
  osx-64|osx-arm64)
    export MACOSX_DEPLOYMENT_TARGET=13.0
    ;;
  win-64)
    export CARGO_NET_GIT_FETCH_WITH_CLI=false
    ;;
esac

if [[ "${target_platform}" == win-64 ]]; then
    export GHOSTTY_VT_LIB="${LIBRARY_PREFIX//\\//}/lib/ghostty-vt-static.lib"
    bin_dir="${LIBRARY_PREFIX//\\//}/bin"
    exe=opencode-desktop.exe
else
    export GHOSTTY_VT_LIB="${PREFIX}/lib/libghostty-vt.a"
    bin_dir="${PREFIX}/bin"
    exe=opencode-desktop
fi
test -f "${GHOSTTY_VT_LIB}"

cargo build --locked --profile release-quick -p opencode-desktop --bin opencode-desktop
cargo-bundle-licenses --format yaml --output THIRDPARTY-rust.yaml

mkdir -p "${bin_dir}"
if [[ "${target_platform}" == win-64 ]]; then
    cp "target/release-quick/${exe}" "${bin_dir}/${exe}"
else
    install -m755 "target/release-quick/${exe}" "${bin_dir}/${exe}"
fi

# Reuse upstream's production icons for menuinst (conda and pixi).
menu_dir="${PREFIX//\\//}/Menu"
case "${target_platform}" in
    linux-*) icon_ext=png ;;
    osx-*) icon_ext=icns ;;
    win-*) icon_ext=ico ;;
esac
mkdir -p "${menu_dir}"
cp "${RECIPE_DIR//\\//}/opencode-desktop.json" "${menu_dir}/opencode-desktop.json"
cp "apps/desktop/assets/icon-prod/icon.${icon_ext}" "${menu_dir}/opencode-desktop.${icon_ext}"
