{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.dotfiles.theme;
  flexoki = import ../themes/flexoki.nix;
  ansi = flexoki.ansiRoles;
  ansiIndex = role: builtins.getAttr (builtins.getAttr role ansi) flexoki.ansiIndices;
  tmuxColor = color:
    if color == "default"
    then "default"
    else "colour${toString (builtins.getAttr color flexoki.ansiIndices)}";
  tmuxAnsi = builtins.mapAttrs (_role: color: tmuxColor color) ansi;
  lightThemeName = "Dotfiles Flexoki Light";
  darkThemeName = "Dotfiles Flexoki Dark";
  glowSyntax = {
    light = {
      secondary = flexoki.accents.purple."600";
      info = flexoki.accents.cyan."700";
    };
    dark = {
      secondary = flexoki.accents.purple."400";
      info = flexoki.accents.cyan."400";
    };
  };
  glowAnsi = {
    muted = toString (ansiIndex "muted");
    accent = toString (ansiIndex "accent");
    secondary = toString (ansiIndex "secondary");
    info = toString (ansiIndex "info");
    inverseForeground = toString flexoki.extendedAnsiRoles.inverseForeground;
    subtleSurface = toString flexoki.extendedAnsiRoles.subtleSurface;
  };
  glowStyle = variant: syntax:
    builtins.toJSON {
      document = {
        block_prefix = "\n";
        block_suffix = "\n";
        margin = 2;
      };
      block_quote = {
        indent = 1;
        indent_token = "│ ";
        color = glowAnsi.muted;
      };
      paragraph = {};
      list.level_indent = 2;
      heading = {
        block_suffix = "\n";
        color = glowAnsi.accent;
        bold = true;
      };
      h1 = {
        prefix = " ";
        suffix = " ";
        color = glowAnsi.inverseForeground;
        background_color = glowAnsi.accent;
        bold = true;
      };
      h2.prefix = "## ";
      h3.prefix = "### ";
      h4.prefix = "#### ";
      h5.prefix = "##### ";
      h6 = {
        prefix = "###### ";
        bold = false;
      };
      text = {};
      strikethrough.crossed_out = true;
      emph.italic = true;
      strong.bold = true;
      hr = {
        color = glowAnsi.muted;
        format = "\n--------\n";
      };
      item.block_prefix = "• ";
      enumeration.block_prefix = ". ";
      task = {
        ticked = "[✓] ";
        unticked = "[ ] ";
      };
      link = {
        color = glowAnsi.info;
        underline = true;
      };
      link_text = {
        color = glowAnsi.accent;
        bold = true;
      };
      image = {
        color = glowAnsi.secondary;
        underline = true;
      };
      image_text = {
        color = glowAnsi.muted;
        format = "Image: {{.text}} →";
      };
      code = {
        prefix = " ";
        suffix = " ";
        color = glowAnsi.secondary;
        background_color = glowAnsi.subtleSurface;
      };
      code_block = {
        margin = 2;
        chroma = {
          text.color = variant.semantic.foreground;
          error = {
            color = variant.cursor.foreground;
            background_color = variant.semantic.error;
          };
          comment.color = variant.semantic.muted;
          comment_preproc.color = variant.semantic.warning;
          keyword.color = variant.semantic.accent;
          keyword_reserved.color = syntax.secondary;
          keyword_namespace.color = syntax.secondary;
          keyword_type.color = syntax.secondary;
          operator.color = variant.semantic.error;
          punctuation.color = variant.semantic.muted;
          name = {};
          name_builtin.color = syntax.info;
          name_tag.color = syntax.secondary;
          name_attribute.color = syntax.secondary;
          name_class = {
            color = variant.semantic.foreground;
            underline = true;
            bold = true;
          };
          name_constant.color = syntax.secondary;
          name_decorator.color = variant.semantic.warning;
          name_exception.color = variant.semantic.error;
          name_function.color = variant.semantic.success;
          name_other = {};
          literal = {};
          literal_number.color = syntax.info;
          literal_date = {};
          literal_string.color = variant.semantic.warning;
          literal_string_escape.color = syntax.info;
          generic_deleted.color = variant.semantic.removed;
          generic_emph.italic = true;
          generic_inserted.color = variant.semantic.added;
          generic_strong.bold = true;
          generic_subheading.color = variant.semantic.muted;
          background.background_color = variant.semantic.surface;
        };
      };
      table = {
        border_row = true;
        row_separator = "─";
        column_separator = "│";
        center_separator = "┼";
      };
      definition_list = {};
      definition_term = {};
      definition_description.block_prefix = "\n🠶 ";
      html_block = {};
      html_span = {};
    };
  glowLightStyle = pkgs.writeText "glow-flexoki-light.json" (glowStyle flexoki.variants.light glowSyntax.light);
  glowDarkStyle = pkgs.writeText "glow-flexoki-dark.json" (glowStyle flexoki.variants.dark glowSyntax.dark);
  claudeTheme = builtins.toJSON {
    name = "Flexoki";
    base = "dark-ansi";
    overrides = {
      diffAdded = "ansi256(${toString flexoki.extendedAnsiRoles.diffAdded})";
      diffAddedDimmed = "ansi256(${toString flexoki.extendedAnsiRoles.diffAdded})";
      diffAddedWord = "ansi256(${toString flexoki.extendedAnsiRoles.diffAddedEmphasis})";
      diffRemoved = "ansi256(${toString flexoki.extendedAnsiRoles.diffRemoved})";
      diffRemovedDimmed = "ansi256(${toString flexoki.extendedAnsiRoles.diffRemoved})";
      diffRemovedWord = "ansi256(${toString flexoki.extendedAnsiRoles.diffRemovedEmphasis})";
    };
  };
  glowPackage = import ../packages/glow.nix {inherit pkgs;};
  glowWrapper = pkgs.writeShellApplication {
    name = "glow";
    text = ''
      appearance=${lib.escapeShellArg cfg.appearance}
      if [[ "$appearance" == system ]]; then
        case "''${DOTFILES_GLOW_APPEARANCE:-}" in
          light|dark)
            appearance="$DOTFILES_GLOW_APPEARANCE"
            ;;
          *)
            if [[ "$(/usr/bin/defaults read -g AppleInterfaceStyle 2>/dev/null || true)" == Dark ]]; then
              appearance=dark
            else
              appearance=light
            fi
            ;;
        esac
      fi

      if [[ "$appearance" == dark ]]; then
        style=${lib.escapeShellArg glowDarkStyle}
      else
        style=${lib.escapeShellArg glowLightStyle}
      fi

      exec ${lib.getExe glowPackage} --style "$style" "$@"
    '';
  };
  deltaFeature = appearance: "flexoki-${appearance}";
  deltaStyle = variant: {
    minus-style = ''syntax "${variant.semantic.diff.removedBackground}"'';
    minus-emph-style = ''syntax bold "${variant.semantic.diff.removedEmphasisBackground}"'';
    minus-empty-line-marker-style = ''red reverse "${variant.semantic.diff.removedBackground}"'';
    plus-style = ''syntax "${variant.semantic.diff.addedBackground}"'';
    plus-emph-style = ''syntax bold "${variant.semantic.diff.addedEmphasisBackground}"'';
    plus-empty-line-marker-style = ''green reverse "${variant.semantic.diff.addedBackground}"'';
  };
  deltaWrapper = pkgs.writeShellApplication {
    name = "delta-flexoki";
    text = ''
      appearance=${lib.escapeShellArg cfg.appearance}
      if [[ "$appearance" == system ]]; then
        case "''${DOTFILES_DELTA_APPEARANCE:-}" in
          light|dark)
            appearance="$DOTFILES_DELTA_APPEARANCE"
            ;;
          *)
            if [[ "$(/usr/bin/defaults read -g AppleInterfaceStyle 2>/dev/null || true)" == Dark ]]; then
              appearance=dark
            else
              appearance=light
            fi
            ;;
        esac
      fi

      exec ${lib.getExe pkgs.delta} --features "${deltaFeature "$appearance"}" "$@"
    '';
  };
  deltaExe = lib.getExe deltaWrapper;
  extendedAnsiColor = variant: role:
    builtins.getAttr role {
      diffAdded = variant.semantic.diff.addedBackground;
      diffAddedEmphasis = variant.semantic.diff.addedEmphasisBackground;
      diffRemoved = variant.semantic.diff.removedBackground;
      diffRemovedEmphasis = variant.semantic.diff.removedEmphasisBackground;
      inverseForeground = variant.cursor.foreground;
      subtleSurface = variant.semantic.surface;
      selectionBackground = variant.semantic.selection.background;
    };
  themeSelection =
    if cfg.appearance == "system"
    then "light:${lightThemeName},dark:${darkThemeName}"
    else if cfg.appearance == "light"
    then lightThemeName
    else darkThemeName;
  renderGhosttyTheme = variant:
    lib.concatStringsSep "\n" (
      (lib.imap0 (index: color: "palette = ${toString index}=${color}") variant.ansi)
      ++ (lib.mapAttrsToList (role: index: "palette = ${toString index}=${extendedAnsiColor variant role}")
        flexoki.extendedAnsiRoles)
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
    home.packages = [glowWrapper];

    home.file = {
      ".claude/themes/flexoki.json".text = claudeTheme;
    };

    xdg.configFile = {
      "glow/glow.yml".text = ''
        pager: true
        width: 0
      '';
      "glow/styles/flexoki-light.json".source = glowLightStyle;
      "glow/styles/flexoki-dark.json".source = glowDarkStyle;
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
      set -g status-style "bg=${tmuxAnsi.surface},fg=${tmuxAnsi.foreground}"
      set -g window-status-style "bg=${tmuxAnsi.surface},fg=${tmuxAnsi.foreground}"
      set -g window-status-current-style "bg=${tmuxAnsi.surface},fg=${tmuxAnsi.accent},bold"
      set -g window-status-activity-style "bg=${tmuxAnsi.surface},fg=${tmuxAnsi.warning},bold"
      set -g window-status-bell-style "bg=${tmuxAnsi.surface},fg=${tmuxAnsi.error},bold"
      set -g message-style "bg=${tmuxAnsi.background},fg=${tmuxAnsi.warning},bold"
      set -g message-command-style "bg=${tmuxAnsi.background},fg=${tmuxAnsi.info}"
      setw -g pane-border-style "fg=${tmuxAnsi.muted}"
      setw -g pane-active-border-style "fg=${tmuxAnsi.accent}"
      setw -g mode-style "bg=colour${toString flexoki.extendedAnsiRoles.selectionBackground},fg=default"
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
    # palette. Delta adds subtle appearance-specific semantic backgrounds; its
    # wrapper selects the matching feature once at the start of each command.
    programs.bat.config.theme = "ansi";

    programs.git.settings.delta = {
      syntax-theme = "ansi";
      true-color = "always";
      detect-dark-light = "never";
      keep-plus-minus-markers = true;
      line-numbers-minus-style = "red";
      line-numbers-zero-style = "white";
      line-numbers-plus-style = "green";
      line-numbers-left-style = "blue";
      line-numbers-right-style = "blue";
      "${deltaFeature "light"}" =
        {
          light = true;
        }
        // deltaStyle flexoki.variants.light;
      "${deltaFeature "dark"}" =
        {
          dark = true;
        }
        // deltaStyle flexoki.variants.dark;
    };

    programs.git.settings = {
      core.pager = deltaExe;
      interactive.diffFilter = "${deltaExe} --color-only";
    };

    programs.jujutsu.settings.ui.pager.command = [deltaExe];
  };
}
