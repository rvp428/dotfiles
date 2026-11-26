{
  config,
  lib,
  pkgs,
  ...
}: let
  workspace = config.dotfiles.tmuxWorkspace;
  # rex-workspace reads the tmux workspace sessions as JSON, default session
  # first, so both launchers share one wrapper-owned definition.
  sessionNames =
    [workspace.defaultSession]
    ++ lib.filter (name: name != workspace.defaultSession) (builtins.attrNames workspace.sessions);
  toEntry = name: let
    panes = workspace.sessions.${name}.paneDirectories;
  in
    {
      inherit name;
      cwd = builtins.head panes;
    }
    // lib.optionalAttrs (builtins.length panes > 1) {rightCwd = builtins.elemAt panes 1;};
in {
  options.dotfiles.rex.enable = lib.mkEnableOption "Rex shortcuts and local workspace launcher (macOS)";

  config = lib.mkIf config.dotfiles.rex.enable {
    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.isDarwin;
        message = "dotfiles.rex.enable is supported only on macOS.";
      }
      {
        assertion = workspace.enable;
        message = "dotfiles.rex.enable requires dotfiles.tmuxWorkspace.enable; rw uses its sessions.";
      }
      {
        assertion = lib.all (session:
          builtins.length session.paneDirectories
          <= 2
          && (builtins.length session.paneDirectories < 2 || session.splitDirection == "horizontal"))
        (builtins.attrValues workspace.sessions);
        message = "dotfiles.rex.enable supports tmux workspace sessions with at most two side-by-side (horizontal) panes.";
      }
    ];

    xdg.configFile."dotfiles/workspaces.json".text =
      if workspace.enable
      then builtins.toJSON (map toEntry sessionNames)
      else "[]";
    xdg.configFile."rex/init.lua".source = ../rex/init.lua;
    home.file.".local/bin/rex-workspace" = {
      source = ../scripts/rex-workspace;
      executable = true;
    };

    # Rex is manually installed and exposes rex only inside its terminals.
    # Late interactive initialization preserves that inherited installation.
    programs.zsh = {
      shellAliases.rw = "rex-workspace";
      initContent = lib.mkOrder 2000 (builtins.readFile ../rex/path.zsh);
    };
    programs.bash = {
      shellAliases.rw = "rex-workspace";
      initExtra = lib.mkOrder 2000 (builtins.readFile ../rex/path.bash);
    };
    programs.fish = {
      shellAliases.rw = "rex-workspace";
      interactiveShellInit = lib.mkOrder 2000 (builtins.readFile ../rex/path.fish);
    };
  };
}
