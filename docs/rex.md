# Rex and tmux workspaces

`tw` (`tmux-workspace`) prepares the tmux sessions. On a Mac with Rex enabled,
`rw` (`rex-workspace`) prepares the equivalent native Rex sessions. Both aliases
are available in zsh, bash, and fish. Run `rw` inside a **local Rex terminal**;
it uses that terminal's existing Unix-socket server and never starts one.

Sessions are defined once, by the wrapper, in `dotfiles.tmuxWorkspace` (see
[Tmux workspaces](reference.md#tmux-workspaces-tw)). `tw` generates its tmux
sessions from that option directly. With Rex enabled, Home Manager also renders
the same sessions to `$XDG_CONFIG_HOME/dotfiles/workspaces.json` (defaulting to
`~/.config/dotfiles/workspaces.json`) for `rw`, listing `defaultSession` first.
Each Rex session starts in its first pane directory; a second pane directory
becomes a right-hand split. Enabling Rex therefore requires
`dotfiles.tmuxWorkspace.enable`, and every session must have at most two panes
with the default `horizontal` split direction.

`rw` checks all directories before creating anything. Both commands create only
missing sessions, keeping existing panes, tabs, focus, and running programs
intact. Neither starts automatically when a shell opens.

After setup, `rw` prints a **Cmd-K → <default session>** instruction; select
the session manually in Rex. It does not use app Remote Control, so Remote
Control need not be enabled. Duplicate existing labels matching a workspace
stop setup before creation. A creation failure returns an error and preserves
any sessions already created; inspect partial setup manually before retrying.
Existing layouts are not repaired automatically.

## Enable on a Mac

Install Rex manually. In the wrapper's Home Manager user settings, configure
the tmux workspace sessions and enable Rex:

```nix
dotfiles.tmuxWorkspace = { enable = true; defaultSession = "dotfiles"; sessions = { /* ... */ }; };
dotfiles.rex.enable = true;
```

For a nix-darwin wrapper this can be placed in:

```nix
home-manager.users.<username>.dotfiles.rex.enable = true;
```

The option defaults to false and enabling it on Linux fails evaluation. It
manages `~/.config/rex/init.lua` and the workspace launcher. It installs no Rex
package, global `rex` command, background service, or application preferences.
Rex provides its CLI inside Rex terminals; late interactive shell setup puts a
nonempty `REX_BIN_DIR` first in PATH and removes duplicate copies of that entry.

Build and activate the wrapper separately when ready. Building this change does
not activate it. Once the managed file is active, reload it manually from Rex's
Reload Config action or with `rex --autostart=false config reload` inside Rex.
There is no activation-time reload. Existing app shortcut overrides can take
precedence over file bindings.

If Ctrl-a does not act as the prefix after the first Nix activation, reload the
configuration in Rex. The running server may still have the configuration it
loaded before the managed file existed.

## Keys

Rex uses its own panes and tabs. These bindings preserve common tmux habits:

| Keys | Rex action |
| --- | --- |
| Ctrl-a, then h/j/k/l; or Alt-h/j/k/l | Focus left/down/up/right |
| Ctrl-a, then H/J/K/L | Resize once, native amount 5 |
| Ctrl-a, then Ctrl-h / Ctrl-l | Previous / next tab |
| Ctrl-a, then c / n / p | New / next / previous tab |
| Ctrl-a, then % / " | Split right / down |
| Ctrl-a, then z / x | Zoom / close pane |
| Ctrl-a, then s | Session picker |
| Ctrl-a, then Ctrl-a | Send literal Ctrl-a |

Resizing uses Rex's native amount, whose units may differ from tmux's five-cell
step. Each resize needs a fresh prefix sequence; there is no tmux repeat timer.
Keep native Command shortcuts, including Cmd-K for sessions, Cmd-C for copying,
and Cmd-F for find. There is no emulation of tmux's vi copy mode. `tw` still uses
tmux's original bindings and behavior.

## Appearance (manual)

In Rex settings choose **Iosevka Term**, size **14**, and follow the configured
system appearance. Import the existing Ghostty theme files separately as the
light and dark choices:

- `~/.config/ghostty/themes/Dotfiles Flexoki Light`
- `~/.config/ghostty/themes/Dotfiles Flexoki Dark`

Enable extended palette overrides for both themes. Rex imports a snapshot;
after future shared palette changes, reimport both files. Nix does not modify
these app preferences. Keep the current `xterm-256color` terminfo fallback;
this setup does not install terminfo or alter SSH configuration.

## Validation

`checks.<system>.workspaces` evaluates enabled/disabled configuration, the
generated manifest, and the Rex session constraints, and runs isolated Rex CLI
fixture and shell PATH checks. `checks.<system>.tmux-workspace` covers the tmux
launcher. The fixture covers Rex's
documented JSON shapes, session bootstrap without GUI calls, idempotence,
preflight rejection, and partial failure handling. It does not prove live macOS
key dispatch.

With the manually installed Rex CLI available, validate the candidate file
offline without changing the active configuration:

```sh
rex --autostart=false config check /path/to/dotfiles/rex/init.lua --json
```

For upstream behavior see [Rex keyboard shortcuts](https://www.superlogical.com/rex/docs/customize/keyboard-shortcuts)
and [Mac actions](https://www.superlogical.com/rex/docs/reference/mac-actions).
