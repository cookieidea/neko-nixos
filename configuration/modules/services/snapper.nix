# Snapper Btrfs 快照。
{ ... }:

let
  # 两个配置共用的清理策略。
  #
  # NUMBER_CLEANUP / TIMELINE_CLEANUP 必须显式打开：NixOS 的 snapper 模块
  # 只把 TIMELINE_CLEANUP 暴露成选项且默认 false，NUMBER_CLEANUP 根本
  # 没有对应的选项。两者缺失时 snapper 当成 "no"，systemd-helper --cleanup
  # 只跑 empty-pre-post，NUMBER_LIMIT / TIMELINE_LIMIT_* 全都不生效 ——
  # 实测 root 子卷因此攒到 176 个快照，把 GC 掉的几十 GB 钉住不释放。
  commonConfig = {
    TIMELINE_CREATE = true;

    # 清理算法开关。
    TIMELINE_CLEANUP = true;
    NUMBER_CLEANUP = true;
    EMPTY_PRE_POST_CLEANUP = true;

    TIMELINE_LIMIT_HOURLY = 6;
    TIMELINE_LIMIT_DAILY = 3;
    TIMELINE_LIMIT_WEEKLY = 0;
    TIMELINE_LIMIT_MONTHLY = 0;
    TIMELINE_LIMIT_YEARLY = 0;

    # 快照总量上限（含 timeline 与 boot）。
    NUMBER_LIMIT = 20;
    # 置 0 才能让 NUMBER_LIMIT 真正生效：非零时会在该时长内跳过清理，
    # 集中 rebuild 产生的快照落在同一天，于是越过上限不断累积。
    NUMBER_MIN_AGE = 0;
  };
in
{
  services.snapper = {
    # 每次启动创建 boot 快照。
    snapshotRootOnBoot = true;

    configs."root" = commonConfig // {
      SUBVOLUME = "/";
    };

    # /home 是独立子卷（@home），root 配置只覆盖 @，故需单独建一个配置，
    # 否则个人数据（flatpak 应用数据 ~/.var、游戏存档、配置）不受保护 ——
    # 迁移时 flatpak 应用数据丢失且无法从快照找回，即因此缺口。
    configs."home" = commonConfig // {
      SUBVOLUME = "/home";
    };
  };
}
