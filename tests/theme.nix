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
        }
      ];
    };

  dark = mkHome "dark";
  light = mkHome "light";
  system = mkHome "system";
  themeConfig = home: home.config.xdg.configFile."ghostty/theme".text;
  lightTheme = system.config.xdg.configFile."ghostty/themes/Dotfiles Flexoki Light".source;
  darkTheme = system.config.xdg.configFile."ghostty/themes/Dotfiles Flexoki Dark".source;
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
    pkgs.runCommand "theme-check" {nativeBuildInputs = [pkgs.python3];} ''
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

      touch "$out"
    ''
