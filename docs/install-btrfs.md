# Btrfs + disko 安装

本文针对本仓库的单机配置：UEFI + GPT、Btrfs、无 swap（zram）、systemd-boot。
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
| 根分区 | 剩余 | Btrfs | `/` |

Btrfs 子卷：

```text
@           → /
@home       → /home
@nix        → /nix
@snapshots  → /.snapshots
```

挂载选项 `compress=zstd,noatime`。

没有 swap 分区：内存 16 GiB + zram（`configuration/system/nix.nix` 的 `zramSwap`，7.7G）够用。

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

## 3. 分区并挂载（disko）

**会清掉整块盘**（`--mode destroy,format,mount`）。

```bash
sudo nix --experimental-features "nix-command flakes" run github:nix-community/disko/latest -- \
  --mode destroy,format,mount ./configuration/device/disk-config.nix
```

检查：

```bash
mount | grep /mnt
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS
```

## 4. 硬件配置

`install.sh` 找不到 `hardware-configuration.nix` 时会**自动**运行：

```bash
nixos-generate-config --no-filesystems --root /mnt
```

`--no-filesystems`：fileSystems 由 disko 的 disk-config 提供，不要重复生成。也可手动先跑。

生成：

```text
/mnt/etc/nixos/hardware-configuration.nix
```

该文件记录目标机的硬件模块（不再有 fileSystems / swapDevices）。

**不要复制其他机器的 hardware configuration。**

本仓库安装脚本会把目标机生成的文件部署为：

```text
/mnt/etc/nixos/configuration/device/hardware-config.nix
```

## 5. 安装仓库

```bash
cd /tmp/neko-nixos
sudo bash install.sh cookie /mnt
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
保留目标 hardware-config
  ↓
复制仓库到 /mnt/etc/nixos
  ↓
预构建 system.build.toplevel
  ↓
nixos-install
  ↓
设置用户密码
```

## 6. 首次启动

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

## 7. 密码与 SSH

安装脚本会在 `nixos-install` 后交互执行：

```bash
passwd <用户名>
```

用户密码不会写入 Nix 配置。

SSH 只允许 public key authentication，并禁止 root 直接登录。

## 8. 休眠

没有 swap 分区 → 不支持休眠；EAC 内核也没开 `CONFIG_HIBERNATION`（`/sys/power/state` 只有 `freeze mem`）。

只支持挂起：

```bash
systemctl suspend
```

内存压力由 zram 兜底（`configuration/system/nix.nix` 的 `zramSwap`）。

## 9. Snapper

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

## 10. 常见问题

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

```bash
sudo nix --experimental-features "nix-command flakes" run github:nix-community/disko/latest -- \
  --mode destroy,format,mount ./configuration/device/disk-config.nix
```

会清掉整块盘（`destroy`）。

### 休眠失败

不支持休眠：没有 swap 分区，且 EAC 内核 `CONFIG_HIBERNATION` 未开启。用 `systemctl suspend` 挂起即可。

## 11. 安装后的结构

```text
/etc/nixos/
├── flake.nix
├── flake.lock
├── install.sh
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
