{
  home-manager,
  pkgs,
}: let
  inherit (pkgs) lib;
  directories = pkgs.runCommand "tmux-workspace-directories" {} ''
    mkdir -p "$out/first" "$out/space ' quote \$ literal" "$out/third"
  '';
  first = "${directories}/first";
  second = "${directories}/space ' quote $ literal";
  third = "${directories}/third";
  missing = "${directories}/not-created";
  settings = {
    enable = true;
    defaultSession = "dotfiles";
    sessions = {
      dotfiles.paneDirectories = [first second];
      stacked = {
        paneDirectories = [first second third];
        splitDirection = "vertical";
      };
      z-existing.paneDirectories = [missing];
    };
  };
  mkHome = workspace:
    home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        ../home-manager/tmux-workspace.nix
        {
          home = {
            username = "workspace-test";
            homeDirectory = "/home/workspace-test";
            stateVersion = "26.05";
          };
          dotfiles.tmuxWorkspace = workspace;
        }
      ];
    };
  home = mkHome settings;
  launcher = lib.findFirst (p: lib.getName p == "tmux-workspace") (throw "missing workspace launcher") home.config.home.packages;
  fails = workspace: !(builtins.tryEval (mkHome workspace).activationPackage.drvPath).success;
in
  assert lib.assertMsg (fails (settings // {defaultSession = "unknown";})) "unknown default session accepted";
  assert lib.assertMsg (fails (settings
    // {
      defaultSession = "bad:name";
      sessions."bad:name".paneDirectories = [first];
    })) "invalid session name accepted";
  assert lib.assertMsg (fails (settings // {sessions.dotfiles.paneDirectories = [];})) "empty panes accepted";
  assert lib.assertMsg (fails (settings // {sessions.dotfiles.paneDirectories = ["relative"];})) "relative directory accepted";
  assert lib.assertMsg (!(lib.any (p: lib.getName p == "tmux-workspace") (mkHome {enable = false;}).config.home.packages)) "disabled workspace installs a launcher";
    pkgs.runCommand "tmux-workspace-check" {
      nativeBuildInputs = [pkgs.tmux pkgs.bash launcher];
    } ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
      export TMUX_TMPDIR="$TMPDIR"
      export TMUX_WORKSPACE_SOCKET=workspace-check
      export TMUX_WORKSPACE_NO_ATTACH=1
      unset TMUX
      tmux -L "$TMUX_WORKSPACE_SOCKET" -f /dev/null new-session -d -s bootstrap ${pkgs.bash}/bin/bash
      trap 'tmux -L "$TMUX_WORKSPACE_SOCKET" kill-server || true' EXIT
      tmux -L "$TMUX_WORKSPACE_SOCKET" set-option -g default-shell ${pkgs.bash}/bin/bash

      # Missing directories fail with a useful diagnostic before creating that session.
      if tmux-workspace >output 2>error; then
        echo "missing directory unexpectedly accepted" >&2
        exit 1
      fi
      grep -F 'session z-existing: directory does not exist:' error
      if tmux -L "$TMUX_WORKSPACE_SOCKET" has-session -t '=z-existing'; then exit 1; fi

      # An existing session does not depend on its original directory still existing.
      tmux -L "$TMUX_WORKSPACE_SOCKET" new-session -d -s z-existing -c ${lib.escapeShellArg first}
      tmux-workspace
      tmux -L "$TMUX_WORKSPACE_SOCKET" list-panes -t '=dotfiles' -F '#{pane_current_path}' > paths
      printf '%s\n' ${lib.escapeShellArgs [first second]} > expected
      diff -u expected paths
      test "$(tmux -L "$TMUX_WORKSPACE_SOCKET" list-panes -t '=stacked' -F '#{pane_id}' | wc -l | tr -d ' ')" = 3
      test "$(tmux -L "$TMUX_WORKSPACE_SOCKET" list-panes -t '=dotfiles' -F '#{pane_top}' | sort -u | wc -l | tr -d ' ')" = 1
      test "$(tmux -L "$TMUX_WORKSPACE_SOCKET" list-panes -t '=stacked' -F '#{pane_left}' | sort -u | wc -l | tr -d ' ')" = 1
      test "$(tmux -L "$TMUX_WORKSPACE_SOCKET" display-message -p -t 'dotfiles:dotfiles' '#{pane_current_path}')" = ${lib.escapeShellArg first}

      # Rerunning preserves panes, processes, and the user's selected pane.
      tmux -L "$TMUX_WORKSPACE_SOCKET" list-panes -a -F '#{pane_id}:#{pane_pid}' > before
      last=$(tmux -L "$TMUX_WORKSPACE_SOCKET" list-panes -t '=dotfiles' -F '#{pane_id}' | tail -1)
      tmux -L "$TMUX_WORKSPACE_SOCKET" select-pane -t "$last"
      tmux-workspace
      tmux -L "$TMUX_WORKSPACE_SOCKET" list-panes -a -F '#{pane_id}:#{pane_pid}' > after
      diff -u before after
      test "$(tmux -L "$TMUX_WORKSPACE_SOCKET" display-message -p -t 'dotfiles:dotfiles' '#{pane_id}')" = "$last"

      # Exercise attachment routing without requiring an interactive terminal.
      source ${../lib/tmux-workspace.sh}
      tmux_command() { printf '%s\n' "$*"; }
      test -z "$(attach_workspace dotfiles)"
      unset TMUX_WORKSPACE_NO_ATTACH
      test "$(attach_workspace dotfiles)" = 'attach-session -t =dotfiles'
      export TMUX=existing-client
      test "$(attach_workspace dotfiles)" = 'switch-client -t =dotfiles'
      touch "$out"
    ''
