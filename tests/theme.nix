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
          programs.fzf.enable = true;
        }
      ];
    };

  dark = mkHome "dark";
  light = mkHome "light";
  system = mkHome "system";
  themeConfig = home: home.config.xdg.configFile."ghostty/theme".text;
  tmuxTheme = home: home.config.programs.tmux.extraConfig;
  fzfColors = home: home.config.programs.fzf.colors;
  lightTheme = system.config.xdg.configFile."ghostty/themes/Dotfiles Flexoki Light".source;
  darkTheme = system.config.xdg.configFile."ghostty/themes/Dotfiles Flexoki Dark".source;
  tmuxThemeFile = pkgs.writeText "tmux-theme.conf" (tmuxTheme system);
  fzfDefaultOptions = system.config.home.sessionVariables.FZF_DEFAULT_OPTS;
in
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
  (tmuxTheme dark == tmuxTheme light && tmuxTheme light == tmuxTheme system)
  "theme check: tmux adapter unexpectedly depends on a fixed appearance";
  assert lib.assertMsg
  (!(lib.hasInfix "#" (tmuxTheme system)))
  "theme check: tmux adapter contains a fixed RGB color";
  assert lib.assertMsg
  (lib.hasInfix ''set -g status-style "bg=colour8,fg=default"'' (tmuxTheme system))
  "theme check: tmux status surface is not distinct from the terminal background";
  assert lib.assertMsg
  (fzfColors dark == fzfColors light && fzfColors light == fzfColors system)
  "theme check: fzf adapter unexpectedly depends on a fixed appearance";
  assert lib.assertMsg
  (builtins.all (color: builtins.elem color ["-1" "red" "green" "yellow" "blue" "magenta" "cyan" "white"]) (builtins.attrValues (fzfColors system)))
  "theme check: fzf adapter contains a non-ANSI color";
    pkgs.runCommand "theme-check" {
      nativeBuildInputs = [
        pkgs.fzf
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
          assert set(theme["palette"]) == set(range(16)), f"{path}: incomplete ANSI palette"
          assert all(re.fullmatch(r"#[0-9A-F]{6}", color) for color in theme["palette"].values())
          for index in range(1, 8):
              ratio = contrast(theme["palette"][index], theme["background"])
              assert ratio >= 4.5, f"{path}: ANSI {index} contrast is {ratio:.2f}:1"
          assert contrast(theme["cursor-color"], theme["background"]) >= 4.5
          assert contrast(theme["selection-foreground"], theme["selection-background"]) >= 4.5
      PY

      tmux -S "$TMPDIR/tmux-theme-check.sock" -f ${tmuxThemeFile} new-session -d
      tmux -S "$TMPDIR/tmux-theme-check.sock" kill-server

      export FZF_DEFAULT_OPTS=${lib.escapeShellArg fzfDefaultOptions}
      test "$(printf 'match\n' | fzf --filter match)" = match

      touch "$out"
    ''
