#!/usr/bin/env bash
## neko-nixos 安装与更新入口。
# 用法：install.sh <用户名> [挂载点]
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/scripts/lib.sh"
setup_logging "install"

require_root

TARGET_USER="${1:-}"
MNT="${2:-}"

if [[ -z "$TARGET_USER" ]]; then
    read -r -p "请输入要部署配置的用户名: " TARGET_USER
fi
if [[ -z "$TARGET_USER" || "$TARGET_USER" == "root" ]]; then
    echo "错误：用户名不能为空或 root。" >&2
    exit 1
fi
if [[ ! "$TARGET_USER" =~ ^[a-z_][a-z0-9_-]*$ ]]; then
    echo "错误：非法 Linux 用户名 '$TARGET_USER'。" >&2
    echo "      要求：小写字母或下划线开头，仅含小写字母、数字、下划线、连字符。" >&2
    exit 1
fi

if [[ -n "$MNT" ]]; then
    mkdir -p "$MNT"
fi

check_nix

# 只有“用户本来就在一个已有的 git 工作区里运行”才需要保护源码不被改动；
# prepare_source 可能临时 clone 到 /tmp，那种情况允许直接写 flake-module.nix。
IN_GIT_WORKTREE=0
if [[ -f "$PWD/flake.nix" && -d "$PWD/configuration" && -e "$PWD/.git" ]]; then
    IN_GIT_WORKTREE=1
fi

prepare_source
resolve_host

USER_FILE="$SRC/flake-module.nix"
[[ -f "$USER_FILE" ]] || USER_FILE="$SRC/flake.nix"
CURRENT_USER_IN_SRC="$(sed -n 's/^ *username = "\([^"]*\)".*/\1/p' "$USER_FILE" 2>/dev/null | head -1)"

if [[ "$IN_GIT_WORKTREE" == "1" ]] && [[ "$TARGET_USER" != "$CURRENT_USER_IN_SRC" ]]; then
    if [[ "${ALLOW_INPLACE_USERNAME_CHANGE:-0}" == "1" ]]; then
        echo "警告：ALLOW_INPLACE_USERNAME_CHANGE=1，将直接修改 $USER_FILE" >&2
    else
        echo "错误：拒绝在 git 工作区内修改用户名。" >&2
        echo "      当前 $USER_FILE 的 username = \"$CURRENT_USER_IN_SRC\"。" >&2
        echo "      而你要求部署为 \"$TARGET_USER\" —— 这会改动工作区源码。" >&2
        echo "" >&2
        echo "      可从仓库外运行（会使用临时 clone，不改工作区），或设置 ALLOW_INPLACE_USERNAME_CHANGE=1。" >&2
        exit 1
    fi
fi

set_username "$TARGET_USER"

if [[ -n "$MNT" ]]; then
    # 全新安装：$MNT 未挂载 → 用 disko 分区、格式化、挂载（会清盘，先确认）。
    if ! mountpoint -q "$MNT"; then
        echo "==> $MNT 未挂载，将用 disko 分区、格式化并挂载（会清空 disk-config 里的整块盘；LUKS 会要你设 passphrase）..."
        read -r -p "继续？[y/N] " ans
        if [[ "$ans" != [yY] ]]; then
            echo "已取消。" >&2
            exit 1
        fi
        # 用 flake 自身暴露的 disko app（复用 flake.lock 的锁定版本），
        # 不再解析 github:nix-community/disko/latest —— 后者走 GitHub API，
        # 共享出口 IP 被匿名限流时会直接 HTTP 403 失败。
        nix --experimental-features "nix-command flakes" run --accept-flake-config "$SRC#disko" -- \
            --mode destroy,format,mount "$SRC/configuration/device/disk-config.nix"
    fi
    bash "$HERE/scripts/bootstrap.sh" "$TARGET_USER" "$MNT" "$SRC" "$FLAKE_HOST"
else
    bash "$HERE/scripts/update.sh" "$TARGET_USER" "$SRC" "$FLAKE_HOST"
fi
