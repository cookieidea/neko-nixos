#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/.." && pwd)"
source "$HERE/lib.sh"
setup_logging "minimal"

TARGET_USER="${1:-cookie}"
MNT="${2:-/mnt}"

if [[ -z "$TARGET_USER" || "$TARGET_USER" == "root" || ! "$TARGET_USER" =~ ^[a-z_][a-z0-9_-]*$ ]]; then
    echo "错误：非法用户名 '$TARGET_USER'。" >&2
    exit 1
fi

PASSWORD="${MINIMAL_PASSWORD:-neko1234}"

require_root
mkdir -p "$MNT"

SRC="$REPO_ROOT"
resolve_host

REPO_USER="$(sed -n 's/^ *username = "\([^"]*\)";.*/\1/p' "$SRC/flake-module.nix" 2>/dev/null | head -1)"
if [[ -n "$REPO_USER" && "$TARGET_USER" != "$REPO_USER" ]]; then
    echo "错误：用户名 '$TARGET_USER' 与 flake-module.nix 的 username = \"$REPO_USER\" 不一致。" >&2
    exit 1
fi

if ! mountpoint -q "$MNT"; then
    echo "==> 使用 disko 分区、格式化并挂载 $MNT ..."
    nix --experimental-features "nix-command flakes" run --accept-flake-config "$SRC#disko" -- \
        --mode destroy,format,mount "$SRC/configuration/device/disk-config.nix"
fi

echo "==> 生成 $MNT 的 hardware-configuration.nix ..."
nixos-generate-config --no-filesystems --root "$MNT"

MINIMAL_CONF="$(<"$SRC/configuration/minimal.nix")"
MINIMAL_CONF="${MINIMAL_CONF//__USERNAME__/$TARGET_USER}"
MINIMAL_CONF="${MINIMAL_CONF//__HOSTNAME__/$FLAKE_HOST}"
MINIMAL_CONF="${MINIMAL_CONF//__PASSWORD__/$PASSWORD}"
printf '%s\n' "$MINIMAL_CONF" > "$MNT/etc/nixos/configuration.nix"

echo "==> 安装最小 NixOS 到 $MNT ..."
nixos-install --root "$MNT"

echo ""
echo "==> 最小系统安装完成。重启进入最小 NixOS 后执行："
echo "    git clone https://github.com/cookieidea/neko-nixos ~/neko-nixos"
echo "    cd ~/neko-nixos"
echo "    sudo bash scripts/switch-full.sh $TARGET_USER"
