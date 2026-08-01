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
- `just/wrapper.just` provides wrapper-facing `build`, `switch`,
  `bootstrap-check`, `check`, and `doctor` recipes.

## Documentation

- [Consumer guide](docs/consumer-guide.md): create or maintain a private
  wrapper for personal, work, or other machines.
- [Configuration and command reference](docs/reference.md): supported module
  options and the shared Just-recipe contract.
- [SSH commit signing](docs/ssh-commit-signing.md): optional per-host signing
  setup.

Private wrappers retain identities, secrets, host names and addresses, private
network mappings, organization-specific services, and machine-specific policy.
They should link to these guides rather than copying their generic procedures.

Historical implementation notes live in
[planning-docs](planning-docs/maintainability-plan.md).
