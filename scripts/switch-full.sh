#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/.." && pwd)"
source "$HERE/lib.sh"
setup_logging "switch-full"

TARGET_USER="${1:-cookie}"
SRC="${2:-$REPO_ROOT}"

require_root

if [[ ! -f "$SRC/flake.nix" || ! -f "$SRC/configuration/minimal.nix" ]]; then
    echo "错误：$SRC 不是 neko-nixos 仓库。" >&2
    exit 1
fi

SRC="$(cd "$SRC" && pwd)"
if ! id "$TARGET_USER" >/dev/null 2>&1; then
    echo "错误：系统里不存在用户 '$TARGET_USER'。" >&2
    exit 1
fi

FLAKE_HOST=""
resolve_host

REPO_USER="$(sed -n 's/^ *username = "\([^"]*\)";.*/\1/p' "$SRC/flake-module.nix" 2>/dev/null | head -1)"
if [[ -n "$REPO_USER" && "$TARGET_USER" != "$REPO_USER" ]]; then
    echo "错误：用户名 '$TARGET_USER' 与 flake-module.nix 的 username = \"$REPO_USER\" 不一致。" >&2
    exit 1
fi

echo "==> 生成当前机器的 hardware-config ..."
if [[ -f /etc/nixos/hardware-configuration.nix ]]; then
    cp -a /etc/nixos/hardware-configuration.nix "$SRC/configuration/device/hardware-config.nix"
else
    nixos-generate-config --no-filesystems --show-hardware-config > "$SRC/configuration/device/hardware-config.nix"
fi

echo "==> 切换到完整配置 nixosConfigurations.$FLAKE_HOST ..."
nixos-rebuild switch --flake "$SRC#$FLAKE_HOST"

if [[ "$SRC" != "/etc/nixos" ]]; then
    echo "==> 部署仓库到 /etc/nixos ..."
    TMP_NEW="/etc/.nixos-full.$$"
    rm -rf "$TMP_NEW"
    cp -a "$SRC" "$TMP_NEW"
    rm -rf "$TMP_NEW/.git"
    if [[ -e /etc/nixos ]]; then
        rm -rf /etc/nixos.prev
        mv /etc/nixos /etc/nixos.prev
    fi
    mv "$TMP_NEW" /etc/nixos
    rm -rf /etc/nixos.prev
fi

echo ""
echo "==> 完整配置切换完成，重启后进入 niri + Noctalia："
echo "    sudo reboot"
echo "    首次启动输入 LUKS 口令；进入系统后注册 TPM2："
echo "    sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=0+7 /dev/disk/by-partlabel/disk-main-root"
