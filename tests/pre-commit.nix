{
  home-manager,
  baseModule,
  pkgs,
}: let
  inherit (pkgs) lib;
  homeDirectory = "/home/pre-commit-test";
  # Build from the real profile module set (not stubbed options) so this check
  # tracks the actual configuration and cannot silently drift from it.
  profile = home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      baseModule
      {
        home = {
          username = "pre-commit-test";
          inherit homeDirectory;
          stateVersion = "26.05";
        };
        # The hook binaries are installed unconditionally; skip the desktop
        # closure (and its unfree packages) this check has no reason to build.
        dotfiles.profile.desktop.enable = false;
      }
    ];
  };
  preCommitPackage =
    lib.findFirst
    (package: lib.getName package == "pre-commit")
    (throw "pre-commit check: customized pre-commit package is missing")
    profile.config.home.packages;
  profileDirectory = profile.config.home.profileDirectory;
  profilePackagePaths = map (package: package.outPath) profile.config.home.packages;
in
  assert lib.assertMsg
  (builtins.elem pkgs.bash.outPath profilePackagePaths)
  "pre-commit check: pkgs.bash is missing from the profile; the rewritten hook shebang points at ${profileDirectory}/bin/bash";
    pkgs.runCommand "pre-commit-stable-hook-check" {
      nativeBuildInputs = [
        pkgs.git
        preCommitPackage
      ];
    } ''
      export HOME="$PWD/home"
      mkdir -p "$HOME/repository"
      cd "$HOME/repository"
      git init --quiet

      pre-commit install --overwrite
      hook=.git/hooks/pre-commit

      expectedShebang='#!${profileDirectory}/bin/bash'
      expectedExec='exec ${profileDirectory}/bin/pre-commit "''${ARGS[@]}"'

      test "$(head -n 1 "$hook")" = "$expectedShebang"
      grep -Fqx "$expectedExec" "$hook"
      if grep -Fq 'exec /nix/store/' "$hook"; then
        echo "pre-commit check: installed hook executes a versioned Nix store path" >&2
        exit 1
      fi

      touch "$out"
    ''
