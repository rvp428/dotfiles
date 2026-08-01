# Configuration and command reference

This is the supported boundary between a private wrapper and the shared
configuration. Private wrappers may compose additional modules, but should not
depend on implementation paths inside this repository.

## Flake outputs

| Output | Use |
| --- | --- |
| `homeModules.base` / `homeModules.default` | Shared Home Manager module set. |
| `darwinModules.base` | Shared nix-darwin module with Home Manager wiring. |
| `formatter` | Alejandra formatter for a consumer flake. |

## Home Manager settings

Enable `dotfiles.profile` in a `homeModules.base` consumer. Its wrapper-owned
inputs are `identity` (`name`, `email`, optional `signingKey`), `dotfilesDir`,
`extraPackages`, and `desktop.enable`.

The shared module also exposes `dotfiles.ssh.github.identityFile` and
`dotfiles.ssh.hosts`. Each host alias accepts `hostName`, `user`, optional
`forwardAgent`, and `identityFiles`. These describe private infrastructure and
belong in the wrapper; referenced keys must already exist on the host.

## nix-darwin settings

Enable `dotfiles` in a `darwinModules.base` consumer. Required wrapper inputs
are `user` and `identity`; `dotfilesDir` defaults to that user’s conventional
checkout. `extraPackages`, `hosts`, `linuxBuilder`, and `homebrew` customize
the reusable Darwin behavior. `hosts` manages `/etc/hosts` entries, so use it
only for aliases that require system-wide resolution; use `dotfiles.ssh.hosts`
for SSH-only aliases.

`homebrew` accepts `enable`, `prefix`, `exposedCommands`, `taps`, base/extra
brew and cask lists, Mac App Store apps, `cleanupMode`, and `globalBrewfile`.
The wrapper owns the actual application and policy choices.

## Shared Just recipes

The importing wrapper supplies `DOTFILES_WRAPPER`, `DOTFILES_DEV`, an optional
`DOTFILES_HOST`, and an optional `DOTFILES_TARGET` (`darwin` or `home`). When
the target is unset, recipes derive it from the named configuration.

| Recipe | Behavior |
| --- | --- |
| `doctor` | Checks the basic wrapper and local-shared-checkout prerequisites. |
| `build [HOST]` | Builds the local shared-checkout configuration. |
| `switch [HOST]` | Activates the local shared-checkout configuration. |
| `bootstrap-check [HOST]` | Checks required tools, the configured GitHub SSH key, SSH authentication, and optional signing key. |
| `bootstrap-switch [HOST]` | Runs `bootstrap-check` then `switch`. |
| `build-github [HOST]`, `switch-github [HOST]` | Build or activate against the wrapper lockfile’s shared input. |
| `check` | Runs `nix flake check` against the local shared checkout. |
| `update-dotfiles` | Updates the wrapper’s locked shared input. |

`build`, `switch`, and `bootstrap-check` require `nix`, `git`, `just`, and SSH
tools. Darwin operations also require `darwin-rebuild`; standalone Home Manager
operations use `nix build` and do not require `home-manager`.
