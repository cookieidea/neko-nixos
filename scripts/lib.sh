# shellcheck shell=bash
# install.sh、bootstrap.sh、update.sh 共用函数。

REPO="cookieidea/neko-nixos"
BRANCH="${BRANCH:-main}"

# 引导阶段显式追加缓存，避免 live environment 尚未应用系统 nix.nix 时退回纯本地构建。
# 正式系统的缓存仍由 configuration/system/nix.nix 管理。
BOOTSTRAP_NIX_CONFIG='accept-flake-config = true
extra-experimental-features = nix-command flakes
extra-substituters = https://mirrors.cernet.edu.cn/nix-channels/store https://mirror.nju.edu.cn/nix-channels/store https://mirror.sjtu.edu.cn/nix-channels/store https://mirrors.ustc.edu.cn/nix-channels/store https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store https://cache.lantian.pub/lantian https://axlmc.cachix.org https://noctalia.cachix.org https://nekobox.cachix.org https://cache.numtide.com https://cook-nixvim.cachix.org https://nix-community.cachix.org https://fenix.cachix.org
extra-trusted-public-keys = lantian:EeAUQ+W+6r7EtwnmYjeVwx5kOGEBpjlBfPlzGlTNvHc= lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ= cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY= noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4= nekobox.cachix.org-1:bRpp0vZK2Uq/vnydXC+uuOmFJW3W6fN4PI5PDy4iD+s= niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g= cook-nixvim.cachix.org-1:LjCZ3VSYrcwTQxHpd834EIswdkfHoSd/EsKUYLRruF4= nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs= axlmc.cachix.org-1:dmsRJqFQqLMfvRveerHV3DxDCW1wq1N+TX1+dryYWZU= fenix.cachix.org-1:ecJhr+RdYEdcVgUkjruiYhjbBloIEGov7bos90cZi0Q='
export NIX_CONFIG="${NIX_CONFIG:+$NIX_CONFIG$'\n'}$BOOTSTRAP_NIX_CONFIG"
LUKS_PASSWORD="${LUKS_PASSWORD:-}"
USER_PASSWORD="${USER_PASSWORD:-}"
export LUKS_PASSWORD USER_PASSWORD

# 将终端输出同时保存到日志；失败时给出明确状态、错误位置和日志路径。
setup_logging() {
    local name="${1:-run}"
    LOG_FILE="${TMPDIR:-/tmp}/neko-nixos-${name}-$(date +%Y%m%d-%H%M%S)-${BASHPID}.log"
    export LOG_FILE
    exec > >(tee -a "$LOG_FILE") 2>&1
    echo "============================================================"
    echo "Neko NixOS ${name} started: $(date '+%F %T %Z')"
    echo "Log file: $LOG_FILE"
    echo "============================================================"
    trap 'on_script_error "$?" "$LINENO" "$BASH_COMMAND"' ERR
    trap 'on_script_exit "$?"' EXIT
}

on_script_error() {
    local status="$1" line="$2" command="$3"
    trap - ERR
    echo "" >&2
    echo "[FAIL] 命令执行失败（退出码：$status）" >&2
    echo "       行号：$line" >&2
    echo "       命令：$command" >&2
    echo "       日志：${LOG_FILE:-未生成}" >&2
    return "$status"
}

on_script_exit() {
    local status="$1"
    if (( status != 0 )); then
        echo "" >&2
        echo "============================================================" >&2
        echo "[FAILED] Neko NixOS 脚本失败，退出码：$status" >&2
        echo "请将以下日志提供给维护者：" >&2
        echo "  ${LOG_FILE:-未生成}" >&2
        echo "============================================================" >&2
    else
        echo ""
        echo "============================================================"
        echo "[SUCCESS] Neko NixOS 脚本执行完成。"
        echo "完整日志：${LOG_FILE:-未生成}"
        echo "============================================================"
    fi
}

require_root() {
    if [[ $EUID -ne 0 ]]; then
        echo "错误：请使用 root 运行（例如 sudo -E bash install.sh ...）。" >&2
        exit 1
    fi
}

check_nix() {
    if ! command -v nix >/dev/null 2>&1; then
        echo "错误：未检测到 nix 命令。" >&2
        exit 1
    fi
    if ! grep -q "flakes" /etc/nix/nix.conf 2>/dev/null; then
        echo "提示：/etc/nix/nix.conf 未检测到 'flakes'。若重建报错，请先加入："
        echo "      experimental-features = nix-command flakes"
    fi
}

# 仓库目录优先复用当前目录，否则 clone 到临时目录。
prepare_source() {
    echo "==> 获取仓库代码 ..."
    SRC=""
    if [[ -f flake.nix && -d configuration ]]; then
        SRC="$PWD"
    else
        SRC="$(mktemp -d)"
        git clone --depth 1 --branch "$BRANCH" "https://github.com/$REPO" "$SRC"
    fi
    cd "$SRC" || { echo "错误：无法进入 $SRC。" >&2; exit 1; }
}

# 从 flake 配置读取 hostname（flake-file 生成后 hostname 在 flake-module.nix）。
resolve_host() {
    if [[ -z "${FLAKE_HOST:-}" ]]; then
        FLAKE_HOST="$(sed -n 's/^ *hostname *= *"\([^"]*\)".*/\1/p' "$SRC/flake-module.nix" 2>/dev/null | head -1)"
        [[ -n "$FLAKE_HOST" ]] || FLAKE_HOST="$(sed -n 's/^ *hostname *= *"\([^"]*\)".*/\1/p' "$SRC/flake.nix" 2>/dev/null | head -1)"
        if [[ -z "$FLAKE_HOST" ]]; then
            echo "错误：无法从 $SRC/flake.nix 读取 hostname。" >&2
            exit 1
        fi
        echo "==> 使用 Host: $FLAKE_HOST"
    fi
}

# 只修改 flake 配置的 username（flake-file 生成后在 flake-module.nix）。
set_username() {
    local target="$1"
    local file current new
    file="$SRC/flake-module.nix"
    [[ -f "$file" ]] || file="$SRC/flake.nix"
    current="$(sed -n 's/^ *username = "\([^"]*\)";.*/\1/p' "$file" | head -1)"
    if [[ -z "$current" ]]; then
        echo "错误：在 $file 中找不到 username 定义，无法设置用户名。" >&2
        exit 1
    fi
    if [[ "$target" == "$current" ]]; then
        echo "==> 用户名已是 $target，跳过替换。"
        return 0
    fi
    echo "==> 设置用户名：$current → $target ..."
    sed -i -E "s|^( *username = )\"$current\";|\1\"$target\";|" "$file"
    new="$(sed -n 's/^ *username = "\([^"]*\)";.*/\1/p' "$file" | head -1)"
    if [[ "$new" != "$target" ]]; then
        echo "错误：用户名替换失败（$file 中仍为 $new），请手工检查。" >&2
        exit 1
    fi
}

# 构建目标系统闭包；失败后单独构建 public packages 定位问题。
prebuild_packages() {
    local target="${1:-$SRC}"
    local log_dir failed=() p
    log_dir="$(mktemp -d "${TMPDIR:-/tmp}/neko-nixos-build.XXXXXX")"

    echo "==> 预构建系统闭包（$target 的 nixosConfigurations.${FLAKE_HOST}）..."
    if nix build --accept-flake-config "$target#nixosConfigurations.${FLAKE_HOST}.config.system.build.toplevel" \
         --no-link 2>"$log_dir/toplevel.log"; then
        echo "      ✓ 系统闭包构建完成"
        rm -rf "$log_dir"
        return 0
    fi

    echo "" >&2
    echo "错误：系统闭包构建失败（完整日志：$log_dir/toplevel.log）。" >&2
    echo "      正在逐个尝试自定义包以定位问题 ..." >&2

    local system pkgs=()
    if system="$(nix eval --accept-flake-config --raw --impure --expr \
          "(builtins.getFlake \"$target\").nixosConfigurations.\"$FLAKE_HOST\".pkgs.stdenv.hostPlatform.system" \
          2>/dev/null)" && [[ -n "$system" ]]; then
        mapfile -t pkgs < <(nix eval --accept-flake-config --raw --impure --expr \
              "builtins.concatStringsSep \"\\n\" (builtins.attrNames (builtins.getFlake \"$target\").packages.\"$system\")" \
              2>/dev/null) || true
    fi

    for p in "${pkgs[@]}"; do
        nix build --accept-flake-config "$target#$p" --no-link 2>"$log_dir/build-$p.log" || failed+=("$p")
    done

    if (( ${#failed[@]} > 0 )); then
        echo "      以下自定义包构建失败：" >&2
        for p in "${failed[@]}"; do
            echo "        · $p    （$log_dir/build-$p.log）" >&2
        done
    else
        echo "      自定义包均可单独构建；问题可能位于系统模块或其它依赖。" >&2
    fi
    echo "      请查阅 $log_dir/toplevel.log。" >&2
    exit 1
}

print_astral_hint() {
    echo "    Astral：core 仍由 GUI 管理（无常驻服务/自启）。"
    echo "    TUN 的 cap_net_admin 由 astral-core-capability.path 自动监听并设置。"
    echo "    如首次安装后尚未生效：sudo systemctl restart astral-core-capability.service"
}

read_secret_twice() {
    local label="$1"
    local var_name="$2"
    local first second
    while true; do
        printf '%s: ' "$label" >&2
        if ! IFS= read -r -s first; then
            printf '\n' >&2
            return 1
        fi
        printf '\n' >&2
        if [[ -z "$first" ]]; then
            echo "密码不能为空。" >&2
            continue
        fi
        printf '再次输入%s: ' "$label" >&2
        if ! IFS= read -r -s second; then
            printf '\n' >&2
            return 1
        fi
        printf '\n' >&2
        if [[ "$first" == "$second" ]]; then
            printf -v "$var_name" '%s' "$first"
            export "$var_name"
            return 0
        fi
        echo "两次输入不一致，请重试。" >&2
    done
}

prompt_luks_password() {
    if [[ -n "${LUKS_PASSWORD:-}" ]]; then
        return 0
    fi
    if [[ ! -t 0 ]]; then
        echo "错误：无法交互读取 LUKS 口令，请通过环境变量 LUKS_PASSWORD 传入。" >&2
        return 1
    fi
    read_secret_twice "设置 LUKS 口令" LUKS_PASSWORD
}

prompt_user_password() {
    if [[ -n "${USER_PASSWORD:-}" ]]; then
        return 0
    fi
    if [[ ! -t 0 ]]; then
        echo "错误：无法交互读取登录密码，请通过环境变量 USER_PASSWORD 传入。" >&2
        return 1
    fi
    read_secret_twice "设置 ${TARGET_USER:-用户} 登录密码" USER_PASSWORD
}

run_disko_destroy_format_mount() {
    local src="$1"
    local key_file cfg rc
    if [[ -z "${LUKS_PASSWORD:-}" ]]; then
        echo "错误：未设置 LUKS 口令。" >&2
        return 1
    fi
    key_file="$(mktemp)"
    cfg="$(mktemp --suffix=.nix)"
    chmod 600 "$key_file"
    printf '%s' "$LUKS_PASSWORD" > "$key_file"
    sed "s|name = \"cryptroot\";|name = \"cryptroot\";\n            passwordFile = \"$key_file\";|" \
        "$src/configuration/device/disk-config.nix" > "$cfg"
    rc=0
    nix --experimental-features "nix-command flakes" run --accept-flake-config "$src#disko" -- \
        --mode destroy,format,mount "$cfg" || rc=$?
    rm -f "$cfg" "$key_file"
    return "$rc"
}
