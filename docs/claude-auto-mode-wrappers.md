# Claude Auto Mode in private wrappers

Keep Auto Mode environment context in the private wrapper for the trust
boundary it describes. The shared dotfiles modules should continue to own only
portable Claude Code behavior, such as the common permission adapter and UI
defaults.

## Wrapper-local layout

Store the context as data next to the wrapper configuration:

```text
private-wrapper/
├── claude/
│   └── auto-mode.json
└── flake.nix
```

Import it through the native Home Manager option:

```nix
programs.claude-code.settings.autoMode =
  builtins.fromJSON (builtins.readFile ./claude/auto-mode.json);
```

In a nix-darwin wrapper, make that assignment in the selected user's Home
Manager module. In a standalone Home Manager wrapper, make the same assignment
in the module used by the relevant `homeConfigurations` entry. Each wrapper
should have its own `auto-mode.json`; do not share work and personal trust
contexts.

## Capturing generated setup

If Claude Code's Auto Mode setup writes a temporary user settings file, copy
only its top-level `autoMode` object into the wrapper. Do not copy the complete
`~/.claude/settings.json`, because the rest of that file may be a stale rendered
snapshot of settings already owned by Home Manager.

Keep the literal `"$defaults"` entry in generated `allow`, `soft_deny`, or
`hard_deny` arrays when it is present. Omitting it replaces Claude Code's
built-in rules for that section. Environment entries describe a trust boundary
and should be reviewed for stale infrastructure, inferred claims, and sensitive
identifiers before committing them to a wrapper repository.

## Validation

Before activation:

1. Evaluate the Home Manager source for `~/.claude/settings.json` and compare
   its `autoMode` object structurally with the wrapper-local JSON.
2. Confirm the rendered settings still contain shared permissions, UI defaults,
   and any wrapper-local plugins; do not validate only `autoMode` in isolation.
3. Run `claude auto-mode config` to inspect the effective rules with defaults
   expanded.
4. Optionally run `claude auto-mode critique` to review custom allow and deny
   rules.
5. Build the wrapper without activating it. Switch only after reviewing the
   rendered configuration.

If Auto Mode setup left `~/.claude/settings.json` as a regular file, move that
temporary file aside immediately before the first switch so Home Manager can
restore its managed symlink. Keep the moved copy until the activated settings
have been verified.

See the [Claude Code Auto Mode configuration reference](https://code.claude.com/docs/en/auto-mode-config)
for scope and rule-merging behavior.
