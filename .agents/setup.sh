#!/usr/bin/env bash
set -euo pipefail

BLENDER_VERSION="5.3.1"
BLENDER_MINOR="5.3"
BLENDER_ARCHIVE="blender-${BLENDER_VERSION}-linux-x64.tar.xz"
BLENDER_URL="https://download.blender.org/release/Blender${BLENDER_MINOR}/${BLENDER_ARCHIVE}"
BLENDER_DIR="${HOME}/.local/opt/blender-${BLENDER_VERSION}-linux-x64"

VRM_ADDON_TAG="v4.10.8"
VRM_ADDON_ZIP="VRM_Addon_for_Blender-Extension-4_10_8.zip"
VRM_ADDON_URL="https://github.com/saturday06/VRM-Addon-for-Blender/releases/download/${VRM_ADDON_TAG}/${VRM_ADDON_ZIP}"

TMP_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

# Ensure ~/.local/bin is on PATH for non-interactive shells too.
sed -i '/case \$- in/,/esac/d' "${HOME}/.bashrc" 2>/dev/null || true
grep -qxF 'export PATH="$HOME/.local/bin:$PATH"' "${HOME}/.bashrc" 2>/dev/null || \
  echo 'export PATH="$HOME/.local/bin:$PATH"' >> "${HOME}/.bashrc"
export PATH="${HOME}/.local/bin:${PATH}"

# Install ffmpeg and Linux runtime libraries required by headless Blender.
APT_PACKAGES=(
  curl
  ffmpeg
  xz-utils
  libxi6
  libxxf86vm1
  libxfixes3
  libxrender1
  libxkbcommon0
  libsm6
  libgl1
  libegl1
  libgomp1
)
MISSING_PKGS=()
for pkg in "${APT_PACKAGES[@]}"; do
  if ! dpkg -s "${pkg}" >/dev/null 2>&1; then
    MISSING_PKGS+=("${pkg}")
  fi
done
if [ "${#MISSING_PKGS[@]}" -gt 0 ]; then
  sudo DEBIAN_FRONTEND=noninteractive apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${MISSING_PKGS[@]}" >/dev/null
fi

# Install Blender 5.3.1 into ~/.local/opt and symlink into ~/.local/bin.
mkdir -p "${HOME}/.local/bin" "${HOME}/.local/opt"
if [ ! -x "${BLENDER_DIR}/blender" ]; then
  curl -fSL --retry 3 -o "${TMP_DIR}/${BLENDER_ARCHIVE}" "${BLENDER_URL}"
  tar -xf "${TMP_DIR}/${BLENDER_ARCHIVE}" -C "${HOME}/.local/opt"
fi
ln -sfn "${BLENDER_DIR}/blender" "${HOME}/.local/bin/blender"

# Install and enable the VRM Add-on for Blender extension if not already active.
if ! blender -b --python-exit-code 1 --python-expr "import bpy; assert 'vrm' in dir(bpy.ops.import_scene)" >/dev/null 2>&1; then
  curl -fSL --retry 3 -o "${TMP_DIR}/${VRM_ADDON_ZIP}" "${VRM_ADDON_URL}"
  blender --command extension install-file -r user_default -e "${TMP_DIR}/${VRM_ADDON_ZIP}"
  blender -b --python-exit-code 1 --python-expr "import bpy; assert 'vrm' in dir(bpy.ops.import_scene)" >/dev/null
fi

blender --version | head -n 1
ffmpeg -version | head -n 1
