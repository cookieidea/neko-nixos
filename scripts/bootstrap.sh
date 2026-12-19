#!/usr/bin/env bash
# 全新安装：把配置部署到挂载点并执行 nixos-install。
# 由 install.sh 调用；也可单独用：bash scripts/bootstrap.sh <用户名> <挂载点> [源码目录] [host]
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/.." && pwd)"
# shellcheck source=lib.sh
source "$HERE/lib.sh"
setup_logging "bootstrap"

TARGET_USER="${1:-}"
MNT="${2:-}"
SRC="${3:-$REPO_ROOT}"    # 配置源码目录（由 install.sh 的 prepare_source 得到）
FLAKE_HOST="${4:-}"       # nixosConfigurations 的名字（由 resolve_host 得到）

if [[ -z "$TARGET_USER" || -z "$MNT" ]]; then
    echo "用法：bash scripts/bootstrap.sh <用户名> <挂载点> [源码目录] [host]" >&2
    exit 1
fi
if [[ -z "$FLAKE_HOST" ]]; then
    resolve_host
fi

require_root
set_username "$TARGET_USER"
DEST="$MNT/etc/nixos"

# 硬件配置检查通过后才创建目标目录 —— 避免留下半安装状态。
# 保留目标机生成的配置，不复用仓库里旧机器的分区 UUID。
GEN_HW="$MNT/etc/nixos/hardware-configuration.nix"
GEN_HW_ALT="$MNT/etc/nixos/configuration/device/hardware-config.nix"
KEEP_HW=""
if [[ -f "$GEN_HW" ]]; then
    KEEP_HW="$(mktemp)"
    cp -a "$GEN_HW" "$KEEP_HW"
    echo "      ✓ 保留目标机生成的 hardware-configuration.nix"
elif [[ -f "$GEN_HW_ALT" ]]; then
    # 兼容已部署仓库结构的目标机。
    KEEP_HW="$(mktemp)"
    cp -a "$GEN_HW_ALT" "$KEEP_HW"
    echo "      ✓ 保留目标机已有的 hardware-config.nix"
else
    echo "==> 未找到 hardware-configuration.nix，自动生成（nixos-generate-config --no-filesystems --root $MNT）..."
    if ! nixos-generate-config --no-filesystems --root "$MNT"; then
        echo "错误：nixos-generate-config 失败（$MNT 挂载好了吗？）。" >&2
        exit 1
    fi
    if [[ -f "$GEN_HW" ]]; then
        KEEP_HW="$(mktemp)"
        cp -a "$GEN_HW" "$KEEP_HW"
        echo "      ✓ 自动生成 hardware-configuration.nix"
    else
        echo "错误：nixos-generate-config 没有生成 $GEN_HW。" >&2
        exit 1
    fi
fi

# disko 的 disk-config 负责 fileSystems；生成的 hardware-config 里若还有 fileSystems 会冲突。
# 只匹配实际赋值（忽略注释里的说明文字），支持 `fileSystems = {` / `fileSystems."/" =`。
if grep -Eq '^[[:space:]]*fileSystems([[:space:].=]|\{)' "$KEEP_HW"; then
    echo "错误：hardware-configuration.nix 里含 fileSystems。" >&2
    echo "      fileSystems 由 disko 的 disk-config 提供，请用 --no-filesystems 重新生成：" >&2
    echo "        nixos-generate-config --no-filesystems --root $MNT" >&2
    exit 1
fi

mkdir -p "$DEST"
echo "==> 部署到 $DEST ..."
cp -r "$SRC/." "$DEST/"
rm -rf "$DEST/.git"

# 目标机硬件配置优先于仓库里的那份。
cp -a "$KEEP_HW" "$DEST/configuration/device/hardware-config.nix"
rm -f "$KEEP_HW"

# 此时 $DEST 已用目标机的 hardware-config 覆盖，故构建的是目标机真实配置。
# 必须在注入之后调用 —— 否则构建的是仓库里原机器的硬件配置。
prebuild_packages "$DEST"

echo "==> 执行 nixos-install --flake $DEST/#$FLAKE_HOST ..."
nixos-install --flake "$DEST/#$FLAKE_HOST"

echo ""
echo "==> 设置 $TARGET_USER 的登录密码 ..."
if [[ -z "${USER_PASSWORD:-}" ]]; then
    prompt_user_password
fi
if ! printf '%s:%s\n' "$TARGET_USER" "$USER_PASSWORD" | nixos-enter --root "$MNT" -c "chpasswd"; then
    echo "错误：用户密码设置失败。系统已安装，但请在重启前运行：" >&2
    echo "      nixos-enter --root $MNT -c 'passwd $TARGET_USER'" >&2
    exit 1
fi

echo ""
echo "==> 安装完成！重启即可进入 Noctalia Greeter → niri + Noctalia。"
echo "    首次启动会要求 LUKS 密码（cryptroot）；进系统后注册 TPM2 自动解锁："
echo "      sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=0+7 /dev/disk/by-partlabel/disk-main-root"
print_astral_hint
