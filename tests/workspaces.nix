{
  home-manager,
  pkgs,
}: let
  inherit (pkgs) lib;
  mkHome = enable:
    home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        ../home-manager/workspaces.nix
        ../home-manager/rex.nix
        {
          home = {
            username = "workspace-test";
            homeDirectory = "/home/workspace-test";
            stateVersion = "26.05";
          };
          dotfiles.rex.enable = enable;
        }
      ];
    };
  disabled = mkHome false;
  enabled = mkHome true;
  manifest = builtins.fromJSON disabled.config.xdg.configFile."dotfiles/workspaces.json".text;
in
  assert !disabled.config.dotfiles.rex.enable;
  assert !(disabled.config.xdg.configFile ? "rex/init.lua");
  assert !(disabled.config.home.file ? ".local/bin/rex-workspace");
  assert map (workspace: workspace.name) manifest == ["dotfiles" "docs" "backend" "backend-wt" "investigate"];
  assert (builtins.head manifest).rightCwd == "/home/workspace-test/.config/nix-darwin";
  assert builtins.all (workspace: lib.hasPrefix "/home/workspace-test/" workspace.cwd) manifest;
  assert if pkgs.stdenv.hostPlatform.isDarwin
  then
    enabled.config.xdg.configFile."rex/init.lua".source
    == ../rex/init.lua
    && enabled.config.programs.zsh.shellAliases.rw == "rex-workspace"
    && enabled.config.programs.fish.shellAliases.rw == "rex-workspace"
    && enabled.config.programs.bash.shellAliases.rw == "rex-workspace"
    && lib.hasInfix "REX_BIN_DIR" enabled.config.programs.zsh.initContent
    && lib.hasInfix "REX_BIN_DIR" enabled.config.programs.bash.initExtra
    && lib.hasInfix "REX_BIN_DIR" enabled.config.programs.fish.interactiveShellInit
  else !(builtins.tryEval enabled.activationPackage.drvPath).success;
    pkgs.runCommand "workspace-check" {
      nativeBuildInputs = [pkgs.python3 pkgs.jq pkgs.tmux pkgs.zsh pkgs.bash pkgs.fish];
    } ''
      export HOME="$TMPDIR/home"
      export TMUX_TMPDIR="$TMPDIR"
      mkdir -p "$HOME"
      python3 ${./workspaces.py} ${../.}
      python3 ${./rex-workspace.py} ${../.}
      python3 ${./rex-path.py} ${../.}
      touch "$out"
    ''
