# Btrfs + disko 安装

本文针对本仓库的单机配置：UEFI + GPT、LUKS + Btrfs、无 swap（zram）、systemd-boot。
分区由 disko 声明：`configuration/device/disk-config.nix`。

## 适用范围

当前 flake 提供：

```text
nixosConfigurations.ATRI
system: x86_64-linux
default user: cookie
```

这是个人配置，不是通用硬件模板。换机器时必须重新生成 hardware configuration。

## 分区

`configuration/device/disk-config.nix`（disko）声明的布局：

| 分区 | 大小 | 文件系统 | 挂载/用途 |
|---|---|---|---|
| ESP | 1G | vfat | `/boot` |
| 根分区 | 剩余 | LUKS → Btrfs | `/` |

Btrfs 子卷：

```text
@               → /
@home           → /home
@home-snapshots → /home/.snapshots
@nix            → /nix
@snapshots      → /.snapshots
```

`@`、`@home`、`@nix` 使用 `compress=zstd,noatime`；`@snapshots`、`@home-snapshots` 只用 `noatime`。
（`@home-snapshots` 是 snapper 的 `home` 配置要求的 `/home/.snapshots` 子卷。）

根分区是 LUKS（映射名 `cryptroot`）里套 Btrfs：`allowDiscards = true`、`crypttabExtraOpts = [ "tpm2-device=auto" ]`，
配 `boot.initrd.systemd.tpm2.enable` + `security.tpm2.enable`。

安装脚本运行时会要求设置 LUKS 口令（输入两次、不回显）；第一次启动 initrd 仍要输这个密码，
进系统后把 TPM2 注册进 LUKS keyslot，之后开机自动解锁：

```bash
sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=0+7 /dev/disk/by-partlabel/disk-main-root
```

PCR 可改：`--tpm2-pcrs=7` 只绑 Secure Boot 状态，`0` 是固件。

没有 swap 分区：内存压力由 zram 兜底（`configuration/system/nix.nix` 的 `zramSwap`，按 `memoryPercent = 50` 分配）。

## 1. 启动安装介质

检查网络和磁盘：

```bash
ping -c 3 nixos.org
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS
```

Wi-Fi 可使用：

```bash
nmtui
```

## 2. 克隆仓库

```bash
cd /tmp
git clone https://github.com/cookieidea/neko-nixos.git
cd neko-nixos
```

## 3. 安装（一条命令）

```bash
cd /tmp/neko-nixos
sudo bash install.sh cookie /mnt
```

LUKS 口令与 `cookie` 的登录密码在安装脚本运行时交互设置（输入两次、不回显）；也可以在运行时通过环境变量预先传入以跳过询问（写在 `sudo` 后）：

```bash
sudo LUKS_PASSWORD='...' USER_PASSWORD='...' bash install.sh cookie /mnt
```

`install.sh` 会在 `$MNT` 未挂载时**自动**用 disko 分区、格式化并挂载（会先确认；**会清掉整块盘**，`--mode destroy,format,mount` + `configuration/device/disk-config.nix`），然后再：

- 找不到 `hardware-configuration.nix` 时自动运行 `nixos-generate-config --no-filesystems --root /mnt`
  （`--no-filesystems`：fileSystems 由 disko 的 disk-config 提供，不要重复生成）；
- 把目标机生成的 hardware-config 部署为 `configuration/device/hardware-config.nix`；
- 预构建 → `nixos-install` → 设用户密码。

也可以在仓库根目录先手动跑 disko（已挂载时 `install.sh` 不会再跑）：

```bash
sudo nix --experimental-features "nix-command flakes" run --accept-flake-config .#disko -- \
  --mode destroy,format,mount ./configuration/device/disk-config.nix
```

安装阶段通过 `NIX_CONFIG` 临时追加仓库配置的 Nix mirror / Cachix，因此 live environment 尚未应用系统 Nix 配置时也可以使用这些缓存。

新装流程：

```text
检查参数
  ↓
准备源码与 hostname
  ↓
设置 username
  ↓
$MNT 未挂载 → disko 分区挂载
  ↓
自动生成/保留目标 hardware-config
  ↓
复制仓库到 /mnt/etc/nixos
  ↓
预构建 system.build.toplevel
  ↓
nixos-install
  ↓
设置用户密码
```

### 内存较小的机器：最小系统两阶段安装

`install.sh` 会先在 live environment 的 `/nix/.rw-store` 里预构建完整系统闭包，而该目录是 tmpfs（默认容量约为物理内存的 50%，inode 上限也约为内存页数的一半）。16G 内存机器上 tmpfs 只有约 8G，桌面配置的闭包远大于这个值，会在 `prebuild_packages` 阶段报 `No space left on device`。

这种情况改为先装最小系统，重启后在已落盘的 `/nix` 上再切换到完整配置：

阶段 1（live ISO）：

```bash
cd /tmp
git clone https://github.com/cookieidea/neko-nixos.git
cd neko-nixos
sudo bash scripts/minimal-install.sh cookie /mnt
```

- 同样使用 `configuration/device/disk-config.nix` 分区挂载（会清掉整块 `/dev/nvme0n1`，先备份）
- 用 `configuration/minimal.nix` 生成最小 `configuration.nix`，再执行 `nixos-install --root /mnt`
- 用户名需与 `flake-module.nix` 的 `username` 一致；LUKS 口令与登录密码在脚本运行时交互设置（输入两次、不回显），也可用 `LUKS_PASSWORD` / `USER_PASSWORD` 预先传入（写在 `sudo` 后）
- 重启进入最小 NixOS 时输入刚设置的 LUKS 口令

阶段 2：

```bash
git clone https://github.com/cookieidea/neko-nixos.git ~/neko-nixos
cd ~/neko-nixos
sudo bash scripts/switch-full.sh cookie
```

- `switch-full.sh` 会用本机 `/etc/nixos/hardware-configuration.nix` 覆盖 `configuration/device/hardware-config.nix`，然后执行 `nixos-rebuild switch --flake .#ATRI`
- 完整闭包下载到目标盘的 `/nix`，不再受 live tmpfs 容量和 inode 限制
- 切换成功后仓库会部署到 `/etc/nixos`
- 重启进入完整配置；首次启动仍输入 LUKS 口令，进系统后按 [首次启动](#4-首次启动) 注册 TPM2

## 4. 首次启动

```bash
reboot
```

检查：

```bash
uname -r
findmnt /
findmnt /home
findmnt /nix
swapon --show    # 应该只有 /dev/zram0
```

检查 generation：

```bash
sudo nix-env --list-generations --profile /nix/var/nix/profiles/system
```

检查 Snapper：

```bash
sudo snapper -c root list
sudo snapper -c home list
```

## 5. 密码与 SSH

LUKS 口令与用户登录密码在安装脚本运行时交互设置（输入两次、不回显），也可通过 `LUKS_PASSWORD` / `USER_PASSWORD` 预先传入（写在 `sudo` 后）。密码不会写入仓库的 Nix 配置；最小系统阶段会替换进目标机 `/etc/nixos/configuration.nix` 的 `initialPassword`。

SSH 只允许 public key authentication，并禁止 root 直接登录。

### agenix 私钥（`/etc/age/key`）

仓库里只有加密后的 `secrets/*.age`，解密身份是目标机的 `/etc/age/key`（root:root 0600，不入 git，重装前需自行备份）。全新安装时要从备份恢复，否则 agenix 无法解密 `mark-shot-sensitive`，mark-shot 的密钥注入会被跳过（Home Manager activation 会输出警告）：

```bash
sudo install -d -m 0755 /etc/age
sudo install -m 0600 -o root -g root /path/to/backup/age.key /etc/age/key
```

恢复后重启，或重新执行 `nixos-rebuild switch` 让 agenix 的 activation 重新解密（本配置未启用 sysusers，agenix 走 NixOS activation script，而不是常驻 systemd 服务）。检查 secret 已生成：

```bash
sudo ls -l /run/agenix/mark-shot-sensitive   # 属主应为 cookie，权限 0400
```

对应公钥记录在 `secrets/secrets.nix`。

## 6. 休眠

没有 swap 分区 → 不支持休眠；EAC 内核也没开 `CONFIG_HIBERNATION`（`/sys/power/state` 只有 `freeze mem`）。

只支持挂起：

```bash
systemctl suspend
```

内存压力由 zram 兜底（`configuration/system/nix.nix` 的 `zramSwap`）。

## 7. Snapper

查看快照：

```bash
sudo snapper -c root list
sudo snapper -c home list
```

手动创建：

```bash
sudo snapper -c root create -d "before-change"
sudo snapper -c home create -d "before-change"
```

NixOS generation 和 Btrfs snapshot 是两套不同的回滚机制。

## 8. 常见问题

### hardware-config 不正确

重新生成：

```bash
nixos-generate-config --no-filesystems --root /mnt
```

然后重新运行安装脚本。

### 安装时内存不足

可在 live environment 中启用临时 zram，再运行安装脚本。

### 找不到根分区

检查：

```bash
findmnt /mnt
findmnt /mnt/home
findmnt /mnt/nix
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS
```

disko 生成的标签是 `disk-main-root` 和 `disk-main-ESP`。

### 重新分区

在仓库根目录执行：

```bash
sudo nix --experimental-features "nix-command flakes" run --accept-flake-config .#disko -- \
  --mode destroy,format,mount ./configuration/device/disk-config.nix
```

会清掉整块盘（`destroy`）。

### 休眠失败

不支持休眠：没有 swap 分区，且 EAC 内核 `CONFIG_HIBERNATION` 未开启。用 `systemctl suspend` 挂起即可。

## 9. 安装后的结构

```text
/etc/nixos/
├── flake.nix
├── flake.lock
├── flake-file.nix
├── flake-module.nix
├── install.sh
├── scripts/
├── configuration/
│   ├── system.nix
│   ├── home.nix
│   ├── modules.nix
│   ├── device.nix
│   └── device/
│       ├── disk-config.nix
│       └── hardware-config.nix
├── docs/
└── secrets/
```

### 参考

- https://wiki.nixos.org/wiki/NixOS_Installation_Guide
- https://wiki.nixos.org/wiki/Nixos-generate-config
- https://wiki.nixos.org/wiki/Power_Management
- https://wiki.nixos.org/wiki/SSH
- https://github.com/nix-community/disko
