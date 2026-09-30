# Use nixpkgs' Node launchers; the runtime is not added to PATH.
{
  pkgs,
  executables,
  environment ? {},
  packageLock ? null,
  nodejs ? pkgs.nodejs_24,
  ...
} @ args: let
  inherit (pkgs) lib;
  buildArgs = builtins.removeAttrs args ["pkgs" "executables" "environment" "packageLock"];
  environmentArgs = lib.concatLists (lib.mapAttrsToList (name: value: ["--set" name value]) environment);
in
  assert lib.assertMsg (lib.all (name: builtins.match "[A-Za-z0-9][A-Za-z0-9._+-]*" name != null) executables) "mkNpmCli: invalid executable name";
  assert lib.assertMsg (lib.all (name: name != "PATH" && builtins.match "[A-Za-z_][A-Za-z0-9_]*" name != null) (builtins.attrNames environment)) "mkNpmCli: invalid environment key (PATH must be preserved)";
    pkgs.buildNpmPackage (buildArgs
      // {
        inherit nodejs;
        # The npm install hook parses this shell-quoted string into an array.
        makeWrapperArgs = lib.escapeShellArgs ((args.makeWrapperArgs or []) ++ environmentArgs);
        postPatch =
          (args.postPatch or "")
          + "\n"
          + lib.optionalString (packageLock != null) ''
            cp ${packageLock} package-lock.json
          '';
        postInstall =
          (args.postInstall or "")
          + "\n"
          + ''
            # Keep only explicitly selected commands; fail on misspelled names.
            for command in ${lib.escapeShellArgs executables}; do
              test -x "$out/bin/$command"
            done
            for launcher in "$out"/bin/*; do
              [ -e "$launcher" ] || continue
              case " $selectedCommands " in
                *" ''${launcher##*/} "*) ;;
                *) rm -- "$launcher" ;;
              esac
            done
          '';
        selectedCommands = lib.concatStringsSep " " executables;
      })
