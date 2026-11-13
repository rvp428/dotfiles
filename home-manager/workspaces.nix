{config, ...}: let
  home = config.home.homeDirectory;
  # Internal shared session plan. Launchers consume the rendered JSON rather
  # than carrying their own copies of these directories and labels.
  workspaces = [
    {
      name = "dotfiles";
      cwd = "${home}/dotfiles";
      rightCwd = "${home}/.config/nix-darwin";
    }
    {
      name = "docs";
      cwd = "${home}/docs";
    }
    {
      name = "backend";
      cwd = "${home}/src/backend";
    }
    {
      name = "backend-wt";
      cwd = "${home}/src/backend-wt";
    }
    {
      name = "investigate";
      cwd = "${home}/src/backend";
    }
  ];
in {
  xdg.configFile."dotfiles/workspaces.json".text = builtins.toJSON workspaces;
}
