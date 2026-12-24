# Home Manager 程序配置。
{
  pkgs,
  username,
  nix-vscode-extensions,
  noctalia-plugins,
  noctalia-community-plugins,
  ...
}:

let
  noctaliaPluginSources = import ./lib/noctalia-plugin-sources.nix {
    inherit pkgs noctalia-plugins noctalia-community-plugins;
  };
in
{
  programs = {
    axolotl-launcher = {
      enable = true;
      # waylandcraft 等模组 dlopen libxkbcommon；LWJGL 的 GLFW 还会 dlopen X11/Wayland 库。
      launchEnv.LD_LIBRARY_PATH = pkgs.lib.concatStringsSep ":" (
        [
          "${pkgs.libxkbcommon}/lib"
          "${pkgs.pipewire.jack}/lib"
        ]
        ++ map (p: "${p}/lib") [
          pkgs.libx11
          pkgs.libxext
          pkgs.libxrender
          pkgs.libxrandr
          pkgs.libxcursor
          pkgs.libxi
          pkgs.libxxf86vm
          pkgs.libxtst
          pkgs.libxfixes
          pkgs.wayland
          pkgs.libglvnd
          pkgs.pipewire
          pkgs.libpulseaudio
          pkgs.alsa-lib
          pkgs.libxinerama
          pkgs.libdecor
          pkgs.libxcb
          pkgs.vulkan-loader
          pkgs.stdenv.cc.cc.lib
          pkgs.dbus.lib
          pkgs.portaudio
        ]
      );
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

    # Noctalia V5；替换配置中的家目录与插件源路径。
    noctalia = {
      enable = true;
      systemd.enable = false;
      settings =
        builtins.replaceStrings
          [ "__NEKO_HOME__" "__NOCTALIA_PLUGINS__" "__NOCTALIA_COMMUNITY_PLUGINS__" ]
          [ "/home/${username}" "${noctaliaPluginSources.official}" "${noctaliaPluginSources.community}" ]
          (builtins.readFile ./dotfiles/config/noctalia/config.toml);
    };

    # Discord（Vencord/Equicord）的声明式封装。
    # 取代此前的 flatpak Discord，使其进入 generation 管理。
    # user / homeDirectory / xdgConfigHome 由模块以 mkDefault 取自 HM 配置。
    nixcord = {
      enable = true;
      discord = {
        # Electron 版继续用 Vencord。
        electron = {
          enable = true;
          clientMod = "vencord";
        };
        # 原生 Phoenix 客户端 + Sunbird 插件运行时。
        phoenix = {
          enable = true;
          clientMod = "sunbird";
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
