# Npm CLI packages

`dotfiles.lib.mkNpmCli` is a thin wrapper around nixpkgs `buildNpmPackage`.
It installs nothing by default. A consuming wrapper defines its packages and
adds the resulting derivations to `dotfiles.extraPackages`.

```nix
dotfiles.lib.mkNpmCli {
  inherit pkgs;
  pname = "example-cli";
  version = "1.2.3";
  src = pkgs.fetchurl { url = "..."; hash = "sha256-..."; };
  packageLock = ./package-lock.json; # omit if the source includes it
  npmDepsHash = "sha256-...";
  dontNpmBuild = true; # for packages already built by their publisher
  executables = ["example"];
  environment = {}; # package-specific settings, including updater controls
}
```

Other arguments are forwarded to `buildNpmPackage`, including build hooks,
metadata and an optional `nodejs` override (default: `pkgs.nodejs_24`).
Supply additional `makeWrapperArgs` as a list of arguments when needed.
`packageLock`, when supplied, is copied into the source before dependency setup.
Use a lockfile generated from the exact published package, running npm from its
directory with `npm install --package-lock-only --ignore-scripts`.

The helper uses nixpkgs' built-in npm launchers and filters them to the requested
commands from the package's `bin` metadata. Entry points must be JavaScript runnable with Node. Shell scripts,
native executables, and workspace packages need another packaging approach.
The resulting launchers execute an absolute Nix Node path without modifying
`PATH`; subprocesses retain the caller's project environment. Environment
values are shell-quoted, and overriding `PATH` is rejected. This does not
sandbox the application or prevent it from explicitly using its interpreter.

Updates are ordinary package changes: update version/source hash and the
lockfile, then update `npmDepsHash` and rebuild. Disable application self-update
in the consuming declaration when supported. Removing the package removes its
launcher on activation; ordinary Nix generations and garbage collection manage
the store files. Application settings and credentials are left alone.

The result is an ordinary `buildNpmPackage` derivation. The `npm-cli` flake check
verifies argument/environment quoting, command selection,
and absence of Node from the application's subprocess PATH.
