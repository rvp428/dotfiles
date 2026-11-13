{
  config,
  lib,
  pkgs,
  ...
}: {
  options.dotfiles.rex.enable = lib.mkEnableOption "Rex shortcuts and local workspace launcher (macOS)";

  config = lib.mkIf config.dotfiles.rex.enable {
    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.isDarwin;
        message = "dotfiles.rex.enable is supported only on macOS.";
      }
    ];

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
