# Consuming the shared dotfiles

Use a private wrapper flake for each trust boundary, such as a personal
environment and an employer environment. The wrapper selects machines and
supplies private values; this repository supplies reusable modules and commands.

## Ownership boundary

Keep the following in a private wrapper: user identity, SSH key paths and
backup procedures, host names and addresses, private DNS or network mappings,
organization integrations, unfree-package policy, and per-machine package
choices. Do not commit private keys or credentials to either repository.

Keep portable Home Manager/nix-darwin behavior and generic operating guidance
in this repository. Use neutral examples when documenting wrappers.

For Claude Code trust-boundary context, see
[Claude Auto Mode in private wrappers](claude-auto-mode-wrappers.md).

## Minimal wrapper

Pin this repository as an input and make the related inputs follow it:

```nix
inputs = {
  dotfiles.url = "github:OWNER/dotfiles";
  nixpkgs.follows = "dotfiles/nixpkgs";
  nix-darwin.follows = "dotfiles/nix-darwin";
  home-manager.follows = "dotfiles/home-manager";
  nixvim.follows = "dotfiles/nixvim";
};
```

For a standalone Linux user profile, import `dotfiles.homeModules.base` into
`home-manager.lib.homeManagerConfiguration`, set `home.username` and
`home.homeDirectory`, then enable `dotfiles.profile`:

```nix
modules = [
  dotfiles.homeModules.base
  {
    home = {
      username = "USER";
      homeDirectory = "/home/USER";
    };
    dotfiles.profile = {
      enable = true;
      identity = {
        name = "USER NAME";
        email = "user@example.test";
      };
      dotfilesDir = "/home/USER/dotfiles";
      wrapperDir = "/home/USER/dotfiles-personal";
    };
  }
];
```

For macOS, use `dotfiles.darwinModules.base` with
`home-manager.darwinModules.home-manager`, enable `dotfiles`, and provide its
`user`, `identity`, `wrapperDir`, and optional `dotfilesDir` settings. Export the resulting
configurations under `darwinConfigurations`; export Linux profiles under
`homeConfigurations`. See the [reference](reference.md) for all supported
settings.

## Bootstrap prerequisites

Install Nix from the [official installer](https://nixos.org/download/) and
open a fresh shell before using flakes. On macOS, install the Xcode Command
Line Tools when available with `xcode-select --install`; an SSH session may
cause this command to open a dialog on the machine’s desktop.

Before cloning private repositories, restore the wrapper’s Git-hosting SSH key
from its private backup, apply restrictive permissions, load it into the local
agent, and verify authentication with the hosting provider. These key names,
backup locations, and account instructions belong in the private runbook.

Clone the shared repository and the selected private wrapper at the paths the
wrapper configures (normally `~/dotfiles` and a sibling wrapper checkout). If
`just` or `darwin-rebuild` is not installed during first macOS activation, run
the commands from a temporary shell:

```sh
nix shell nixpkgs#just github:nix-darwin/nix-darwin#darwin-rebuild
```

On Linux, a temporary `nix shell nixpkgs#just` is sufficient. The standalone
Home Manager recipes use `nix build` directly and do not need the Home Manager
CLI.

## Wrapper commands

The shared recipes expect a wrapper-local `justfile` to define the wrapper
directory and shared checkout, then import the recipes:

```just
set dotenv-load

DOTFILES_HOST := env_var_or_default("DOTFILES_HOST", "")
DOTFILES_WRAPPER := justfile_directory()
DOTFILES_DEV := env_var_or_default("DOTFILES_DEV", env_var("HOME") + "/dotfiles")
DOTFILES_TARGET := env_var_or_default("DOTFILES_TARGET", "")

import? "~/dotfiles/just/wrapper.just"
```

Add a wrapper-local `use-host HOST` recipe that records `DOTFILES_HOST` and
`DOTFILES_TARGET` in the ignored `.env` file. The target is `darwin` for a
`darwinConfigurations` entry and `home` for a `homeConfigurations` entry.

From the wrapper checkout, the normal local-development sequence is:

```sh
just doctor
just bootstrap-check HOST
just build HOST
just switch HOST
```

`build`, `switch`, and `bootstrap-check` use the local shared checkout through
`DOTFILES_DEV`. Their `*-github` variants use the revision locked in the
wrapper’s `flake.lock`; use them only after the intended shared revision is
published and locked. `just check` evaluates the wrapper against the local
shared checkout.

On Linux, the shared switch recipe builds the activation package and invokes
`./result/activate`; it does not require the Home Manager CLI. On macOS,
`darwin-rebuild` is required to build or switch a nix-darwin configuration.

## Adopting this guide in another private wrapper

1. Create the flake and Just skeleton above.
2. Define only that wrapper’s host defaults and exported configurations.
3. Restore credentials and SSH keys through the private runbook, outside Nix.
4. Set the local default with `just use-host HOST`.
5. Run `just doctor`, `just bootstrap-check`, `just build`, and `just switch`.

Use the [SSH signing guide](ssh-commit-signing.md) when the wrapper enables a
`signingKey`.
