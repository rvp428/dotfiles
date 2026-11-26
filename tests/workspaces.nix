{
  home-manager,
  pkgs,
}: let
  inherit (pkgs) lib;
  sessions = {
    dotfiles.paneDirectories = ["/home/workspace-test/dotfiles" "/home/workspace-test/wrapper"];
    alpha.paneDirectories = ["/home/workspace-test/alpha"];
  };
  tmuxWorkspace = {
    enable = true;
    defaultSession = "dotfiles";
    inherit sessions;
  };
  mkHome = settings:
    home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        ../home-manager/tmux-workspace.nix
        ../home-manager/rex.nix
        {
          home = {
            username = "workspace-test";
            homeDirectory = "/home/workspace-test";
            stateVersion = "26.05";
          };
          programs = {
            bash.enable = true;
            fish.enable = true;
          };
        }
        settings
      ];
    };
  builds = home: (builtins.tryEval home.activationPackage.drvPath).success;
  disabled = mkHome {dotfiles.tmuxWorkspace = tmuxWorkspace;};
  enabled = mkHome {
    dotfiles.tmuxWorkspace = tmuxWorkspace;
    dotfiles.rex.enable = true;
  };
  manifest = builtins.fromJSON enabled.config.xdg.configFile."dotfiles/workspaces.json".text;
in
  assert !disabled.config.dotfiles.rex.enable;
  assert !(disabled.config.xdg.configFile ? "rex/init.lua");
  assert !(disabled.config.xdg.configFile ? "dotfiles/workspaces.json");
  assert !(disabled.config.home.file ? ".local/bin/rex-workspace");
  assert lib.all (shell: disabled.config.programs.${shell}.shellAliases.tw == "tmux-workspace") ["zsh" "bash" "fish"];
  # The manifest mirrors the tmux sessions with the default session first.
  assert manifest
  == [
    {
      name = "dotfiles";
      cwd = "/home/workspace-test/dotfiles";
      rightCwd = "/home/workspace-test/wrapper";
    }
    {
      name = "alpha";
      cwd = "/home/workspace-test/alpha";
    }
  ];
  assert if pkgs.stdenv.hostPlatform.isDarwin
  then
    builds enabled
    && enabled.config.xdg.configFile."rex/init.lua".source == ../rex/init.lua
    && lib.all (shell: enabled.config.programs.${shell}.shellAliases.rw == "rex-workspace") ["zsh" "bash" "fish"]
    && lib.hasInfix "REX_BIN_DIR" enabled.config.programs.zsh.initContent
    && lib.hasInfix "REX_BIN_DIR" enabled.config.programs.bash.initExtra
    && lib.hasInfix "REX_BIN_DIR" enabled.config.programs.fish.interactiveShellInit
    # Rex needs the tmux sessions and supports only up to two side-by-side panes.
    && !(builds (mkHome {dotfiles.rex.enable = true;}))
    && !(builds (mkHome {
      dotfiles.rex.enable = true;
      dotfiles.tmuxWorkspace = tmuxWorkspace // {sessions = sessions // {alpha.paneDirectories = ["/a" "/b" "/c"];};};
    }))
    && !(builds (mkHome {
      dotfiles.rex.enable = true;
      dotfiles.tmuxWorkspace =
        tmuxWorkspace
        // {
          sessions =
            sessions
            // {
              alpha = {
                paneDirectories = ["/a" "/b"];
                splitDirection = "vertical";
              };
            };
        };
    }))
  else !(builds enabled);
    pkgs.runCommand "workspace-check" {
      nativeBuildInputs = [pkgs.python3 pkgs.jq pkgs.zsh pkgs.bash pkgs.fish];
    } ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
      python3 ${./rex-workspace.py} ${../.}
      python3 ${./rex-path.py} ${../.}
      touch "$out"
    ''
