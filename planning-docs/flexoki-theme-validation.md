# Flexoki terminal theme validation

This log separates automated configuration checks from manual visual acceptance. Manual results are monitor- and appearance-specific; a passing build does not imply visual acceptance.

## Status key

- **Accepted**: manually observed and considered usable.
- **Issue**: manually observed problem requiring adjustment or follow-up.
- **Observed**: behavior was visible, but has not been explicitly accepted.
- **Pending**: not manually verified in this appearance.
- **Automated**: covered by a reproducible configuration or executable check.

## Appearance switching

- **Observed**: Ghostty followed macOS from light mode into dark mode without regenerating the configuration.
- **Pending**: repeat dark-to-light switching and confirm already-open Ghostty windows, tmux, fzf, bat previews, and Delta output all update as expected.

## Light mode

### Ghostty and shell

- **Accepted**: general terminal use was reported as usable on the glare-heavy monitor.
- **Accepted**: Flexoki paper background and strengthened normal ANSI colors were usable during normal work.
- **Accepted in a live preview, pending activation**: Zsh history autosuggestions were indistinguishable from typed input with the plugin's default ANSI color 8. ANSI cyan plus italics (`fg=cyan,italic`) was reported clearer and is now configured through Home Manager's native autosuggestion highlight option.
- **Pending**: explicitly recheck muted text, cursor visibility, terminal selection, long command output, and error/success/warning prompt states.

### tmux

- **Issue, resolved in configuration**: the initial status bar used the terminal background and was visually indistinguishable from the pane.
- **Accepted**: after moving the status surface to ANSI bright black (`colour8`), the tmux colors were reported satisfactory.
- **Pending**: recheck active/inactive pane borders, activity and bell states, messages, and copy-mode selection in light mode.

### fzf

- **Observed**: border, prompt, result count, blue current pointer, and green multi-select markers were visible.
- **Accepted**: green markers distinguished three persistent multi-selections from the blue current-row cue.
- **Issue, adjusted but not reverified**: arrow-key movement was too subtle because the current row had no distinct background. The configuration now uses ANSI bright black for `bg+` and terminal-default foreground for `fg+`.
- **Issue, source unconfirmed**: repeated terminal resizing with inline `fzf --height=50% --border` left stale horizontal and vertical border fragments across the terminal. This is redraw/geometry corruption rather than a palette collision. It has not yet been isolated to fzf inline mode, borders, Ghostty, or an intermediate tmux layer.
- **Pending**: isolate resize corruption by comparing fullscreen fzf, inline fzf without a border, inline fzf with a border, execution outside tmux, and another terminal emulator.
- **Pending**: recheck the revised current-row surface, yellow match highlighting on that surface, file preview, scrolling, and multi-select in light mode. Narrow-layout acceptance remains blocked on the resize issue.

### bat and Delta

- **Automated**: both use the built-in `ansi` syntax theme and tests reject truecolor and 256-color escape sequences.
- **Adjusted, pending activation**: Delta retains `+` and `-` markers so added and removed lines remain scannable when ANSI-relative syntax styling supplies no full-line background.
- **Pending**: no manual light-mode acceptance yet. Check representative source files, line numbers, comments, strings, keywords, added/removed gutters, bold changed spans, empty-line markers, and long diffs.

## Dark mode

### Ghostty and shell

- **Observed**: the dark palette activated after macOS switched appearance.
- **Issue**: the plain terminal was reported as harsh compared with the Codex app. The current dark canvas is Flexoki black (`#100F0F`) with base-200 foreground (`#CECDC3`).
- **Candidate adjustment**: first test Flexoki base-950 (`#1C1B1A`) as the dark background while retaining the current foreground and accents. This lifts the canvas toward the Codex app's softer dark surface without changing syntax or semantic colors simultaneously.
- **Alternative if still harsh**: retain the lifted background and reduce the default foreground from base-200 to base-300 (`#B7B5AC`). Test this separately because it lowers contrast and affects all unstyled terminal text.
- **Pending**: decide whether the harshness comes primarily from the black canvas, foreground contrast, font rendering, or the bright tmux surface before changing the palette.
- **Pending**: cursor, selection, muted output, prompt states, and sustained reading during normal work.

### tmux

- **Observed**: the bright-black status surface is visibly distinct from the dark terminal background.
- **Pending**: explicit acceptance of status-bar intensity, current window, borders, messages, copy mode, activity, and bell states in dark mode.

### fzf

- **Pending**: activate and verify the new bright-black current-row surface in dark mode.
- **Pending**: verify pointer, multi-select markers, match highlighting, borders, scrolling, preview, and narrow layouts. Repeat the resize-corruption isolation in dark mode only after identifying whether appearance is relevant.

### bat and Delta

- **Adjusted, pending activation**: Delta retains `+` and `-` markers so added and removed lines remain scannable without appearance-specific background fills.
- **Pending**: manual dark-mode acceptance. Use representative source and diff samples and confirm that ANSI-only highlighting provides enough token and added/removed distinction.

## Automated validation completed

- All semantic colors and terminal palette values resolve to valid hex colors.
- Normal ANSI prompt colors meet the configured 4.5:1 contrast target.
- Ghostty light, dark, and system theme selection evaluates successfully.
- Generated tmux configuration parses with tmux and contains no fixed RGB colors.
- Generated fzf options parse with fzf and remain ANSI-relative.
- bat and Delta emit styled output without truecolor or 256-color escape sequences.
- All-system flake evaluation passes.
- A non-activating nix-darwin build with the dotfiles path override passes.

## Next manual session

1. Continue dark-mode verification, starting with the revised fzf current row.
2. Isolate fzf resize corruption using the fullscreen/inline/border/terminal matrix.
3. Compare the current Flexoki-black canvas with a temporary base-950 background before changing the committed palette.
4. Verify bat and Delta using representative source files and real diffs.
5. When macOS returns to light mode, complete the pending light checks rather than assuming dark-mode acceptance transfers.
