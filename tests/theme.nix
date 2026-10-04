{
  home-manager,
  pkgs,
}: let
  inherit (pkgs) lib;
  flexoki = import ../themes/flexoki.nix;
  homeDirectory = "/home/theme-test";
  roles = [
    "background"
    "surface"
    "foreground"
    "muted"
    "accent"
    "error"
    "success"
    "warning"
    "added"
    "removed"
  ];
  isHex = value: builtins.match "^#[0-9A-F]{6}$" value != null;
  validVariant = variant:
    builtins.all (role: isHex variant.semantic.${role}) roles
    && builtins.all isHex (builtins.attrValues variant.semantic.diff)
    && isHex variant.semantic.selection.background
    && isHex variant.semantic.selection.foreground
    && isHex variant.cursor.background
    && isHex variant.cursor.foreground
    && builtins.length variant.ansi == 16
    && builtins.all isHex variant.ansi;

  mkHome = appearance:
    home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        ../home-manager/theme.nix
        {
          home = {
            username = "theme-test";
            inherit homeDirectory;
            stateVersion = "25.05";
          };
          xdg.enable = true;
          dotfiles.theme = {inherit appearance;};
          programs.bat.enable = true;
          programs.fzf.enable = true;
          programs.git.enable = true;
        }
      ];
    };

  dark = mkHome "dark";
  light = mkHome "light";
  system = mkHome "system";
  themeConfig = home: home.config.xdg.configFile."ghostty/theme".text;
  tmuxTheme = home: home.config.programs.tmux.extraConfig;
  fzfColors = home: home.config.programs.fzf.colors;
  batTheme = home: home.config.programs.bat.config.theme;
  claudeTheme = home:
    builtins.fromJSON home.config.home.file.".claude/themes/flexoki.json".text;
  deltaTheme = home: home.config.programs.git.settings.delta;
  deltaPager = home: home.config.programs.git.settings.core.pager;
  glowPackage = home: lib.findFirst (package: lib.getName package == "glow") null home.config.home.packages;
  glowExe = home: lib.getExe (glowPackage home);
  glowConfig = home: home.config.xdg.configFile."glow/glow.yml".text;
  glowLightStyle = home: home.config.xdg.configFile."glow/styles/flexoki-light.json".source;
  glowDarkStyle = home: home.config.xdg.configFile."glow/styles/flexoki-dark.json".source;
  gitConfig = system.config.xdg.configFile."git/config".source;
  lightTheme = system.config.xdg.configFile."ghostty/themes/Dotfiles Flexoki Light".source;
  darkTheme = system.config.xdg.configFile."ghostty/themes/Dotfiles Flexoki Dark".source;
  tmuxThemeFile = pkgs.writeText "tmux-theme.conf" (tmuxTheme system);
  fzfDefaultOptions = system.config.home.sessionVariables.FZF_DEFAULT_OPTS;
  delta = deltaTheme system;
in
  assert lib.assertMsg
  (builtins.sort builtins.lessThan (builtins.attrValues flexoki.ansiIndices) == lib.range 0 15)
  "theme check: standard ANSI name-to-index mapping is incomplete";
  assert lib.assertMsg
  (builtins.all (color: color == "default" || builtins.hasAttr color flexoki.ansiIndices) (builtins.attrValues flexoki.ansiRoles))
  "theme check: a semantic ANSI role does not resolve to a standard color";
  assert lib.assertMsg
  (builtins.all (index: index >= 0 && index <= 255) (builtins.attrValues flexoki.editorAnsiRoles))
  "theme check: an editor ANSI role does not resolve to a terminal palette index";
  assert lib.assertMsg (validVariant flexoki.variants.light) "theme check: light semantic roles or ANSI colors are invalid";
  assert lib.assertMsg (validVariant flexoki.variants.dark) "theme check: dark semantic roles or ANSI colors are invalid";
  assert lib.assertMsg
  (lib.hasInfix "theme = Dotfiles Flexoki Dark" (themeConfig dark))
  "theme check: dark appearance did not select the dark Ghostty theme";
  assert lib.assertMsg
  (lib.hasInfix "theme = Dotfiles Flexoki Light" (themeConfig light))
  "theme check: light appearance did not select the light Ghostty theme";
  assert lib.assertMsg
  (lib.hasInfix "theme = light:Dotfiles Flexoki Light,dark:Dotfiles Flexoki Dark" (themeConfig system))
  "theme check: system appearance did not select the paired Ghostty themes";
  assert lib.assertMsg
  (lib.hasInfix "minimum-contrast = 4.5" (themeConfig system))
  "theme check: Ghostty's minimum contrast floor changed";
  assert lib.assertMsg
  (lib.hasInfix "palette = ${toString flexoki.extendedAnsiRoles.diffAdded}=${flexoki.variants.light.semantic.diff.addedBackground}" (builtins.readFile lightTheme)
    && lib.hasInfix "palette = ${toString flexoki.extendedAnsiRoles.diffAddedEmphasis}=${flexoki.variants.dark.semantic.diff.addedEmphasisBackground}" (builtins.readFile darkTheme)
    && lib.hasInfix "palette = ${toString flexoki.extendedAnsiRoles.diffRemoved}=${flexoki.variants.light.semantic.diff.removedBackground}" (builtins.readFile lightTheme)
    && lib.hasInfix "palette = ${toString flexoki.extendedAnsiRoles.diffRemovedEmphasis}=${flexoki.variants.dark.semantic.diff.removedEmphasisBackground}" (builtins.readFile darkTheme)
    && lib.hasInfix "palette = ${toString flexoki.extendedAnsiRoles.selectionBackground}=${flexoki.variants.light.semantic.selection.background}" (builtins.readFile lightTheme)
    && lib.hasInfix "palette = ${toString flexoki.extendedAnsiRoles.selectionBackground}=${flexoki.variants.dark.semantic.selection.background}" (builtins.readFile darkTheme))
  "theme check: Ghostty themes do not populate the reserved Flexoki palette slots";
  assert lib.assertMsg
  (tmuxTheme dark == tmuxTheme light && tmuxTheme light == tmuxTheme system)
  "theme check: tmux adapter unexpectedly depends on a fixed appearance";
  assert lib.assertMsg
  (!(lib.hasInfix "#" (tmuxTheme system)))
  "theme check: tmux adapter contains a fixed RGB color";
  assert lib.assertMsg
  (lib.hasInfix ''set -g status-style "bg=colour8,fg=default"'' (tmuxTheme system))
  "theme check: tmux status surface is not distinct from the terminal background";
  assert lib.assertMsg
  (lib.hasInfix ''setw -g mode-style "bg=colour${toString flexoki.extendedAnsiRoles.selectionBackground},fg=default"'' (tmuxTheme system))
  "theme check: tmux copy-mode does not use the appearance-aware selection background";
  assert lib.assertMsg
  (fzfColors dark == fzfColors light && fzfColors light == fzfColors system)
  "theme check: fzf adapter unexpectedly depends on a fixed appearance";
  assert lib.assertMsg
  (builtins.all (color: builtins.elem color ["-1" "red" "green" "yellow" "blue" "magenta" "cyan" "white" "bright-black"]) (builtins.attrValues (fzfColors system)))
  "theme check: fzf adapter contains a non-ANSI color";
  assert lib.assertMsg
  (batTheme dark == "ansi" && batTheme light == "ansi" && batTheme system == "ansi")
  "theme check: bat is not using its terminal-relative ANSI syntax theme";
  assert lib.assertMsg
  ((claudeTheme system).base == "dark-ansi")
  "theme check: Claude does not inherit a terminal-relative ANSI preset";
  assert lib.assertMsg
  ((claudeTheme system).overrides.diffAdded
    == "ansi256(${toString flexoki.extendedAnsiRoles.diffAdded})"
    && (claudeTheme system).overrides.diffAddedWord == "ansi256(${toString flexoki.extendedAnsiRoles.diffAddedEmphasis})"
    && (claudeTheme system).overrides.diffRemoved == "ansi256(${toString flexoki.extendedAnsiRoles.diffRemoved})"
    && (claudeTheme system).overrides.diffRemovedWord == "ansi256(${toString flexoki.extendedAnsiRoles.diffRemovedEmphasis})")
  "theme check: Claude does not use the reserved Flexoki diff palette slots";
  assert lib.assertMsg
  (deltaTheme dark == deltaTheme light && deltaTheme light == deltaTheme system)
  "theme check: Delta feature definitions unexpectedly depend on configured appearance";
  assert lib.assertMsg
  (delta.syntax-theme == "ansi" && delta.true-color == "always" && delta.detect-dark-light == "never")
  "theme check: Delta syntax or appearance selection changed";
  assert lib.assertMsg
  delta.keep-plus-minus-markers
  "theme check: Delta does not retain added/removed line markers";
  assert lib.assertMsg
  (lib.hasInfix flexoki.variants.light.semantic.diff.addedBackground delta.flexoki-light.plus-style
    && lib.hasInfix flexoki.variants.light.semantic.diff.removedBackground delta.flexoki-light.minus-style
    && lib.hasInfix flexoki.variants.dark.semantic.diff.addedBackground delta.flexoki-dark.plus-style
    && lib.hasInfix flexoki.variants.dark.semantic.diff.removedBackground delta.flexoki-dark.minus-style)
  "theme check: Delta features do not use the Flexoki diff backgrounds";
  assert lib.assertMsg
  (glowPackage system
    != null
    && glowConfig system
    == ''
      pager: true
      width: 0
    '')
  "theme check: Glow wrapper or base configuration is missing";
    pkgs.runCommand "theme-check" {
      nativeBuildInputs = [
        pkgs.bat
        pkgs.delta
        pkgs.fzf
        pkgs.less
        pkgs.python3
        pkgs.tmux
      ];
    } ''
      python3 - ${lightTheme} ${darkTheme} <<'PY'
      import re
      import sys
      from pathlib import Path

      def parse(path):
          values = {}
          palette = {}
          for line in Path(path).read_text().splitlines():
              key, value = (part.strip() for part in line.split("=", 1))
              if key == "palette":
                  index, color = value.split("=", 1)
                  palette[int(index)] = color
              else:
                  values[key] = value
          values["palette"] = palette
          return values

      def luminance(color):
          channels = [int(color[index:index + 2], 16) / 255 for index in (1, 3, 5)]
          linear = [channel / 12.92 if channel <= 0.04045 else ((channel + 0.055) / 1.055) ** 2.4 for channel in channels]
          return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]

      def contrast(left, right):
          lighter, darker = sorted((luminance(left), luminance(right)), reverse=True)
          return (lighter + 0.05) / (darker + 0.05)

      for path in sys.argv[1:]:
          theme = parse(path)
          assert set(theme["palette"]) == set(range(23)), f"{path}: incomplete base or extended ANSI palette"
          assert all(re.fullmatch(r"#[0-9A-F]{6}", color) for color in theme["palette"].values())
          for index in range(1, 8):
              ratio = contrast(theme["palette"][index], theme["background"])
              assert ratio >= 4.5, f"{path}: ANSI {index} contrast is {ratio:.2f}:1"
          assert theme["cursor-color"] == "cell-foreground"
          assert theme["cursor-text"] == "cell-background"
          # Inverting a cell preserves its text/background contrast.
          assert contrast(theme["foreground"], theme["background"]) >= 4.5
          for index in (${toString flexoki.editorAnsiRoles.searchBackground}, ${toString flexoki.editorAnsiRoles.incrementalSearchBackground}):
              assert contrast(theme["palette"][${toString flexoki.editorAnsiRoles.inverseForeground}], theme["palette"][index]) >= 4.5
          assert contrast(theme["selection-foreground"], theme["selection-background"]) >= 4.5
      PY

      python3 - ${glowLightStyle system} ${glowDarkStyle system} <<'PY'
      import json
      import sys

      light, dark = (json.load(open(path)) for path in sys.argv[1:])
      non_chroma = lambda style: {key: value for key, value in style.items() if key != "code_block"} | {
          "code_block": {key: value for key, value in style["code_block"].items() if key != "chroma"}
      }
      assert non_chroma(light) == non_chroma(dark)
      assert "color" not in light["document"] and "color" not in dark["document"]
      assert light["h1"]["background_color"] == dark["h1"]["background_color"] == "4"
      assert light["h1"]["color"] == dark["h1"]["color"] == "${toString flexoki.extendedAnsiRoles.inverseForeground}"
      assert light["code"]["background_color"] == dark["code"]["background_color"] == "${toString flexoki.extendedAnsiRoles.subtleSurface}"
      assert light["code_block"]["chroma"]["keyword"]["color"] == "${flexoki.variants.light.semantic.accent}"
      assert dark["code_block"]["chroma"]["keyword"]["color"] == "${flexoki.variants.dark.semantic.accent}"
      assert light["code_block"]["chroma"]["background"]["background_color"] == "${flexoki.variants.light.semantic.surface}"
      assert dark["code_block"]["chroma"]["background"]["background_color"] == "${flexoki.variants.dark.semantic.surface}"
      assert light["emph"]["italic"] and dark["emph"]["italic"]
      PY

      tmux -S "$TMPDIR/tmux-theme-check.sock" -f ${tmuxThemeFile} new-session -d
      tmux -S "$TMPDIR/tmux-theme-check.sock" kill-server

      export FZF_DEFAULT_OPTS=${lib.escapeShellArg fzfDefaultOptions}
      test "$(printf 'match\n' | fzf --filter match)" = match

      cat > sample.py <<'PY'
      def greet(name: str) -> str:
          # ANSI syntax theme probe
          return f"hello, {name}"
      PY
      bat --color=always --style=plain --theme=${batTheme system} sample.py > bat.out

      cat > sample.md <<'MARKDOWN'
      # Flexoki Glow

      Text with *emphasis* and `inline code`.
      MARKDOWN
      HOME="$TMPDIR" XDG_CONFIG_HOME="$TMPDIR" TERM=tmux-256color COLORTERM=truecolor DOTFILES_GLOW_APPEARANCE=light ${glowExe system} --config /dev/null --pager=false < sample.md > glow-light.out
      HOME="$TMPDIR" XDG_CONFIG_HOME="$TMPDIR" TERM=tmux-256color COLORTERM=truecolor DOTFILES_GLOW_APPEARANCE=dark ${glowExe system} --config /dev/null --pager=false < sample.md > glow-dark.out

      python3 ${./glow-table-borders.py} \
        ${lib.getExe (import ../packages/glow.nix {inherit pkgs;})} \
        ${lib.getExe pkgs.glow} \
        ${glowLightStyle system} ${glowDarkStyle system}

      cat > sample.diff <<'DIFF'
      diff --git a/sample.py b/sample.py
      --- a/sample.py
      +++ b/sample.py
      @@ -1 +1 @@
      -print("old")
      +print("new")
      DIFF
      DOTFILES_DELTA_APPEARANCE=light ${deltaPager system} --config ${gitConfig} --color-only < sample.diff > delta-light.out
      DOTFILES_DELTA_APPEARANCE=dark ${deltaPager system} --config ${gitConfig} --color-only < sample.diff > delta-dark.out

      python3 - bat.out delta-light.out delta-dark.out glow-light.out glow-dark.out <<'PY'
      import pathlib
      import re
      import sys

      extended_color = re.compile(rb"\x1b\[(?:38|48);(?:2|5);")
      bat_output = pathlib.Path(sys.argv[1]).read_bytes()
      assert b"\x1b[" in bat_output, "bat.out did not emit styled output"
      assert not extended_color.search(bat_output), "bat.out emitted a fixed truecolor or 256-color escape"

      expected_backgrounds = {
          "delta-light.out": ("${flexoki.variants.light.semantic.diff.addedBackground}", "${flexoki.variants.light.semantic.diff.removedBackground}"),
          "delta-dark.out": ("${flexoki.variants.dark.semantic.diff.addedBackground}", "${flexoki.variants.dark.semantic.diff.removedBackground}"),
      }

      def background_escape(color):
          red, green, blue = (int(color[index:index + 2], 16) for index in (1, 3, 5))
          return f"\x1b[48;2;{red};{green};{blue}m".encode()

      def background_params(color):
          red, green, blue = (int(color[index:index + 2], 16) for index in (1, 3, 5))
          return f"48;2;{red};{green};{blue}".encode()

      for output in sys.argv[2:]:
          if output.startswith("glow-"):
              continue
          data = pathlib.Path(output).read_bytes()
          for color in expected_backgrounds[output]:
              assert background_escape(color) in data, f"{output} omitted background {color}"
          plain = re.sub(r"\x1b\[[0-9;]*m", "", data.decode())
          assert "-print" in plain, f"{output} omitted the removed-line marker"
          assert "+print" in plain, f"{output} omitted the added-line marker"

      for output in sys.argv[4:]:
          data = pathlib.Path(output).read_bytes()
          sgr = re.findall(rb"\x1b\[([0-9;]*)m", data)
          assert any(b"44" in params.split(b";") for params in sgr), f"{output} omitted ANSI blue background"
          index = ${toString flexoki.extendedAnsiRoles.subtleSurface}
          assert f"48;5;{index}".encode() in data, f"{output} omitted ANSI background {index}"
          assert any(params.split(b";")[-1] == b"3" for params in sgr), f"{output} omitted italic emphasis"
          assert not any(params.split(b";")[-1] == b"7" for params in sgr), f"{output} used reverse video for emphasis"
      PY

      touch "$out"
    ''
