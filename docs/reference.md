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
inputs are `identity` (`name`, `email`, optional `signingKey`), `wrapperDir`,
`dotfilesDir`, `extraPackages`, and `desktop.enable`.

`wrapperDir` is a required absolute path string with no default. It identifies
the local personal or work wrapper checkout; `dotfilesDir` identifies the shared
checkout. Declare the target-machine path explicitly, rather than using a Nix
path literal or the flake source location. Evaluation does not require the
directory to exist, allowing bootstrap before checkout creation. Commands that
use the directory should check existence at runtime. This option does not export
a shell environment variable.

The shared module also exposes `dotfiles.ssh.github.identityFile` and
`dotfiles.ssh.hosts`. Each host alias accepts `hostName`, `user`, optional
`forwardAgent`, and `identityFiles`. These describe private infrastructure and
belong in the wrapper; referenced keys must already exist on the host.

`dotfiles.rex.enable` defaults to false and enables the native Rex shortcuts and
`rw` workspace launcher on macOS. Rex remains manually installed. `rw` uses the
sessions configured in `dotfiles.tmuxWorkspace` (below), which must be enabled. See
[Rex and tmux workspaces](rex.md) for setup, keys, and manual appearance import.

## nix-darwin settings

Enable `dotfiles` in a `darwinModules.base` consumer. Required wrapper inputs
are `user`, `identity`, and `wrapperDir`; `dotfilesDir` defaults to that user’s conventional
checkout. `extraPackages`, `hosts`, `linuxBuilder`, and `homebrew` customize
the reusable Darwin behavior. `hosts` manages `/etc/hosts` entries, so use it
only for aliases that require system-wide resolution; use `dotfiles.ssh.hosts`
for SSH-only aliases. `dotfiles.wrapperDir` is forwarded to the user's
`dotfiles.profile.wrapperDir` in Home Manager, so macOS wrappers normally set
only the system-level option. Standalone Home Manager wrappers set the profile
option directly. Existing wrappers must supply this value when adopting this
version of the shared modules.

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

## Tmux workspaces (`tw`)

`homeModules.base` includes `dotfiles.tmuxWorkspace`. Wrappers opt in with
`enable = true`, declare `sessions`, and set `defaultSession` to a configured
session name. This installs `tmux-workspace` and the `tw` alias for zsh, bash, and fish.

Each session creates one window with the same name. `paneDirectories` is a
nonempty ordered list of absolute path strings; the first pane is initially
selected. `splitDirection` defaults to `"horizontal"` (side by side), or can be
`"vertical"` (stacked). Panes are evenly sized. Session names start with a letter,
digit, or underscore and contain only letters, digits, underscores, and hyphens.

For either a standalone Home Manager module or a Darwin wrapper's
`home-manager.users.<user>` module:

```nix
{ config, ... }: {
  dotfiles.tmuxWorkspace = {
    enable = true;
    defaultSession = "dotfiles";
    sessions.dotfiles.paneDirectories = [
      config.dotfiles.profile.dotfilesDir
      config.dotfiles.profile.wrapperDir
    ];
  };
}
```

Work wrappers can add their own sessions, for example
`sessions.backend.paneDirectories = [ "${config.home.homeDirectory}/src/backend" ];`.
There are no shared default sessions or project paths. Consumers of the old
unconditional `tw` command must explicitly enable and configure this feature.

`tw` creates missing sessions, then attaches to `defaultSession`, or switches
clients when invoked inside tmux. Existing sessions, panes, processes, and
selected panes are preserved: configuration changes apply when a session is
next created. Removing a session from configuration does not kill it.
Directory existence is checked only when creating a session. A missing directory
aborts with the session name and path; sessions created earlier in that invocation
remain available. No directories are created automatically.

`TMUX_WORKSPACE_SOCKET` selects a named tmux server (`tmux -L`);
`TMUX_WORKSPACE_NO_ATTACH=1` initializes sessions without attaching. Update the
shared input and activate the wrapper to receive launcher changes, using the
same Just workflow as other shared modules.
