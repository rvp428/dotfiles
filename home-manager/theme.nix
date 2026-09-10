{
  config,
  lib,
  ...
}: let
  cfg = config.dotfiles.theme;
  flexoki = import ../themes/flexoki.nix;
  ansi = flexoki.ansiRoles;
  tmuxAnsi = {
    ${ansi.foreground} = "default";
    ${ansi.surface} = "colour8";
    ${ansi.muted} = "colour7";
    ${ansi.error} = "colour1";
    ${ansi.success} = "colour2";
    ${ansi.warning} = "colour3";
    ${ansi.accent} = "colour4";
    ${ansi.secondary} = "colour5";
    ${ansi.info} = "colour6";
  };
  lightThemeName = "Dotfiles Flexoki Light";
  darkThemeName = "Dotfiles Flexoki Dark";
  themeSelection =
    if cfg.appearance == "system"
    then "light:${lightThemeName},dark:${darkThemeName}"
    else if cfg.appearance == "light"
    then lightThemeName
    else darkThemeName;
  renderGhosttyTheme = variant:
    lib.concatStringsSep "\n" (
      (lib.imap0 (index: color: "palette = ${toString index}=${color}") variant.ansi)
      ++ [
        "background = ${variant.semantic.background}"
        "foreground = ${variant.semantic.foreground}"
        "cursor-color = ${variant.cursor.background}"
        "cursor-text = ${variant.cursor.foreground}"
        "selection-background = ${variant.semantic.selection.background}"
        "selection-foreground = ${variant.semantic.selection.foreground}"
        ""
      ]
    );
in {
  options.dotfiles.theme.appearance = lib.mkOption {
    type = lib.types.enum ["dark" "light" "system"];
    default = "dark";
    description = "Terminal appearance to use, or system to follow the desktop light/dark appearance.";
  };

  config = {
    xdg.configFile = {
      "ghostty/theme".text = ''
        theme = ${themeSelection}
        minimum-contrast = 4.5
      '';
      "ghostty/themes/${lightThemeName}".text = renderGhosttyTheme flexoki.variants.light;
      "ghostty/themes/${darkThemeName}".text = renderGhosttyTheme flexoki.variants.dark;
    };

    # Keep these adapters on terminal defaults and ANSI indexes. Ghostty owns
    # the actual colors, so its live system-appearance switch remains the only
    # light/dark switching mechanism.
    programs.tmux.extraConfig = lib.mkAfter ''
      set -g status-style "bg=${tmuxAnsi.${ansi.surface}},fg=${tmuxAnsi.${ansi.foreground}}"
      set -g window-status-style "bg=${tmuxAnsi.${ansi.surface}},fg=${tmuxAnsi.${ansi.foreground}}"
      set -g window-status-current-style "bg=${tmuxAnsi.${ansi.surface}},fg=${tmuxAnsi.${ansi.accent}},bold"
      set -g window-status-activity-style "bg=${tmuxAnsi.${ansi.surface}},fg=${tmuxAnsi.${ansi.warning}},bold"
      set -g window-status-bell-style "bg=${tmuxAnsi.${ansi.surface}},fg=${tmuxAnsi.${ansi.error}},bold"
      set -g message-style "bg=${tmuxAnsi.${ansi.background}},fg=${tmuxAnsi.${ansi.warning}},bold"
      set -g message-command-style "bg=${tmuxAnsi.${ansi.background}},fg=${tmuxAnsi.${ansi.info}}"
      setw -g pane-border-style "fg=${tmuxAnsi.${ansi.muted}}"
      setw -g pane-active-border-style "fg=${tmuxAnsi.${ansi.accent}}"
      setw -g mode-style "reverse"
    '';

    programs.fzf.colors = {
      bg = "-1";
      "bg+" = ansi.surface;
      fg = "-1";
      "fg+" = "-1";
      hl = ansi.warning;
      "hl+" = ansi.warning;
      info = ansi.info;
      prompt = ansi.info;
      pointer = ansi.accent;
      marker = ansi.success;
      spinner = ansi.secondary;
      header = ansi.info;
      border = ansi.muted;
      label = ansi.accent;
      query = "-1";
      gutter = "-1";
      separator = ansi.muted;
      scrollbar = ansi.muted;
    };

    # bat's built-in ANSI theme keeps syntax highlighting tied to the terminal
    # palette. Delta shares that theme and avoids its otherwise fixed 256-color
    # added/removed backgrounds, so both follow Ghostty's live palette swap.
    programs.bat.config.theme = "ansi";

    programs.git.settings.delta = {
      syntax-theme = "ansi";
      true-color = "never";
      detect-dark-light = "never";
      # ANSI-relative syntax styling has no added/removed line background, so
      # retain Git's semantic markers to keep those lines easy to scan.
      keep-plus-minus-markers = true;
      minus-style = "syntax";
      minus-emph-style = "syntax bold";
      minus-empty-line-marker-style = "red reverse";
      plus-style = "syntax";
      plus-emph-style = "syntax bold";
      plus-empty-line-marker-style = "green reverse";
      line-numbers-minus-style = "red";
      line-numbers-zero-style = "white";
      line-numbers-plus-style = "green";
      line-numbers-left-style = "blue";
      line-numbers-right-style = "blue";
    };
  };
}
