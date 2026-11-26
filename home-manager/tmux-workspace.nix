{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.dotfiles.tmuxWorkspace;
  launcher = pkgs.writeShellApplication {
    name = "tmux-workspace";
    runtimeInputs = [pkgs.tmux];
    text =
      builtins.readFile ../lib/tmux-workspace.sh
      + "\n"
      + lib.concatStringsSep "\n" (lib.mapAttrsToList (name: session:
        "ensure_session " + lib.escapeShellArgs ([name session.splitDirection] ++ session.paneDirectories))
      cfg.sessions)
      + "\nattach_workspace ${lib.escapeShellArg cfg.defaultSession}\n";
  };
in {
  options.dotfiles.tmuxWorkspace = {
    enable = lib.mkEnableOption "declarative tmux workspace initialization";
    defaultSession = lib.mkOption {
      type = lib.types.str;
      description = "Configured session to attach to after initialization.";
    };
    sessions = lib.mkOption {
      default = {};
      description = "Wrapper-owned sessions, each containing one window with ordered panes.";
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          paneDirectories = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            description = "Nonempty list of absolute directory strings. The first pane is selected initially.";
          };
          splitDirection = lib.mkOption {
            type = lib.types.enum ["horizontal" "vertical"];
            default = "horizontal";
            description = "Arrange panes side by side (horizontal) or stacked (vertical).";
          };
        };
      });
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = builtins.hasAttr cfg.defaultSession cfg.sessions;
        message = "dotfiles.tmuxWorkspace.defaultSession must name a configured session.";
      }
      {
        assertion = lib.all (name: builtins.match "[A-Za-z0-9_][A-Za-z0-9_-]*" name != null) (builtins.attrNames cfg.sessions);
        message = "dotfiles.tmuxWorkspace session names must start with a letter, digit, or underscore and contain only letters, digits, underscores, and hyphens.";
      }
      {
        assertion = lib.all (session: session.paneDirectories != [] && lib.all (lib.hasPrefix "/") session.paneDirectories) (builtins.attrValues cfg.sessions);
        message = "dotfiles.tmuxWorkspace sessions require a nonempty list of absolute paneDirectories.";
      }
    ];
    home.packages = [launcher];
    programs = {
      zsh.shellAliases.tw = "tmux-workspace";
      bash.shellAliases.tw = "tmux-workspace";
      fish.shellAliases.tw = "tmux-workspace";
    };
  };
}
