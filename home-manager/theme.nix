{
  config,
  lib,
  ...
}: let
  cfg = config.dotfiles.theme;
  flexoki = import ../themes/flexoki.nix;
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

  config.xdg.configFile = {
    "ghostty/theme".text = ''
      theme = ${themeSelection}
      minimum-contrast = 4.5
    '';
    "ghostty/themes/${lightThemeName}".text = renderGhosttyTheme flexoki.variants.light;
    "ghostty/themes/${darkThemeName}".text = renderGhosttyTheme flexoki.variants.dark;
  };
}
