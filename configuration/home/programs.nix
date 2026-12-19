# Home Manager 程序配置。
{
  pkgs,
  username,
  nix-vscode-extensions,
  ...
}:

{
  programs = {
    axolotl-launcher = {
      enable = true;
      # waylandcraft 等模组 dlopen libxkbcommon（zulu java wrapper 的 LD_LIBRARY_PATH 没带）。
      launchEnv.LD_LIBRARY_PATH = "${pkgs.libxkbcommon}/lib:${pkgs.pipewire.jack}/lib";
    };

    git = {
      enable = true;
      settings = {
        user.name = "cookieidea";
        user.email = "jhbhyvv@outlook.com";
        # /etc/nixos 通常由 root 管理，需要声明 safe.directory。
        safe.directory = "/etc/nixos";
        # git config 由 Home Manager 生成（只读），不能跑 `gh auth setup-git`。
        # 让 git 通过 gh 的 credential helper 从 keyring 取 GitHub token。
        credential."https://github.com".helper = "!gh auth git-credential";
        credential."https://gist.github.com".helper = "!gh auth git-credential";
      };
    };
    starship.enable = true;
    zoxide.enable = true;
    eza.enable = true;
    bat.enable = true;
    fzf.enable = true;
    # Fish 及其插件。
    fish = {
      enable = true;
      plugins = [
        {
          name = "autopair";
          src = pkgs.fishPlugins.autopair.src;
        }
        {
          name = "fzf-fish";
          src = pkgs.fishPlugins.fzf-fish.src;
        }
      ];
    };

    # Noctalia V5；按 username 替换配置中的家目录。
    noctalia = {
      enable = true;
      systemd.enable = false;
      settings = builtins.replaceStrings [ "__NEKO_HOME__" ] [ "/home/${username}" ] (
        builtins.readFile ./dotfiles/config/noctalia/config.toml
      );
    };

    # Discord（Vencord/Equicord）的声明式封装。
    # 取代此前的 flatpak Discord，使其进入 generation 管理。
    # user / homeDirectory / xdgConfigHome 由模块以 mkDefault 取自 HM 配置。
    nixcord = {
      enable = true;
      discord = {
        enable = true;
        # 必须显式启用 Vencord，否则装出来的只是原版 Discord
        # （两者都关时 nixcord 会给出 warning）。
        vencord.enable = true;
        # 原生 Phoenix 客户端 + Sunbird 插件运行时。Electron 版保留，
        # 菜单里会多一个 Phoenix。
        phoenix = {
          enable = true;
          sunbird.enable = true;
        };
      };
    };

    # VSCodium 与其声明式扩展，用 fork 专用模块以匹配 .vscode-oss 路径。
    vscodium = {
      enable = true;
      profiles.default.extensions =
        with nix-vscode-extensions.extensions.${pkgs.stdenv.hostPlatform.system}.vscode-marketplace; [
          # 简体中文语言包。
          ms-ceintl.vscode-language-pack-zh-hans
        ];
    };

    # niri 配置由 xdg.configFile 部署。
  };

  # nixcord 给 Phoenix 的 desktop 入口写的是 Icon=internet-chat（任何主题里
  # 都没有这个名字），包里自带的图标也没链进 profile，菜单里会没图标。
  # 这里覆盖同名的 desktop 文件，图标从仓库里的 dotfiles 取。
  home.file.".local/share/applications/com.discord.libdiscord.desktop" = {
    force = true;
    text = ''
      [Desktop Entry]
      Categories=Network;InstantMessaging
      Exec=discord-phoenix %u
      GenericName=Instant Messenger
      Icon=${./dotfiles/discord-phoenix.png}
      MimeType=x-scheme-handler/discord
      Name=Discord Phoenix
      StartupWMClass=com.discord.libdiscord
      Type=Application
      Version=1.5
    '';
  };
}
