# Shared dotfiles modules

This repository provides reusable Home Manager and nix-darwin configuration.
It is meant to be consumed by a private wrapper flake: the wrapper owns the
machines and private configuration, while this repository owns portable
behavior.

## Public interface

- `homeModules.base` (also exported as `homeModules.default`) provides the
  shared Home Manager profile and feature modules.
- `darwinModules.base` provides macOS defaults plus its Home Manager wiring.
- `formatter` formats this repository and consumer wrappers with Alejandra.
- `checks.aarch64-darwin.profile-build` builds a representative complete macOS
  profile without activating it or requiring a private wrapper.
- `just/wrapper.just` provides wrapper-facing `build`, `switch`,
  `bootstrap-check`, `check`, and `doctor` recipes.

## Documentation

- [Consumer guide](docs/consumer-guide.md): create or maintain a private
  wrapper for personal, work, or other machines.
- [Configuration and command reference](docs/reference.md): supported module
  options and the shared Just-recipe contract.
- [SSH commit signing](docs/ssh-commit-signing.md): optional per-host signing
  setup.
- [Rex and tmux workspaces](docs/rex.md): wrapper-defined sessions, optional native
  Rex shortcuts, and manual appearance setup.

Private wrappers retain identities, secrets, host names and addresses, private
network mappings, organization-specific services, and machine-specific policy.
They should link to these guides rather than copying their generic procedures.

Historical implementation notes live in
[planning-docs](planning-docs/maintainability-plan.md).

## Validation

From this checkout on an Apple Silicon Mac:

```sh
nix flake check path:. --no-write-lock-file -L
nix build path:.#checks.aarch64-darwin.profile-build --no-link --no-write-lock-file -L
```

The first command builds all native checks, including the profile build. The
second builds only the profile. `path:.` includes new, untracked fixture files;
plain `nix flake check` also works once those files are tracked in Git.

The profile fixture imports the real shared nix-darwin and Home Manager modules
with a dummy identity, desktop packages enabled, and Homebrew disabled. It
builds the shared package closure and configuration, including package tests
when packages are built from source. Cached packages are reused; their tests
are not rerun. Host-dependent failures require a matching native build
environment, so a Linux check does not replace this Darwin check.

Continue building the real wrapper to cover private packages and machine
settings. Neither the fixture build nor the wrapper build validates activation
or live application behavior.
