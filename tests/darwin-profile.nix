{
  nix-darwin,
  home-manager,
  baseModule,
}: let
  profile = nix-darwin.lib.darwinSystem {
    system = "aarch64-darwin";
    modules = [
      home-manager.darwinModules.home-manager
      baseModule
      ({lib, ...}: {
        networking.hostName = "dotfiles-test";
        home-manager = {
          useGlobalPkgs = true;
          useUserPackages = true;
        };
        nixpkgs.config.allowUnfreePredicate = pkg:
          lib.getName pkg == "obsidian";
        dotfiles = {
          enable = true;
          user = "dotfiles-test";
          identity = {
            name = "Dotfiles Test";
            email = "dotfiles@example.invalid";
          };
          wrapperDir = "/tmp/dotfiles-wrapper";
          homebrew.enable = false;
        };
      })
    ];
  };
in
  profile.system
