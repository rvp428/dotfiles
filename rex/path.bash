# Keep Rex's inherited helper directory ahead of the Nix profile.
if [[ -n "${REX_BIN_DIR:-}" ]]; then
  _dotfiles_rex_path() {
    local remainder="$PATH" entry
    PATH="$REX_BIN_DIR"
    while [[ "$remainder" == *:* ]]; do
      entry="${remainder%%:*}"
      remainder="${remainder#*:}"
      [[ "$entry" == "$REX_BIN_DIR" ]] || PATH+=":$entry"
    done
    [[ "$remainder" == "$REX_BIN_DIR" ]] || PATH+=":$remainder"
    export PATH
  }
  _dotfiles_rex_path
  unset -f _dotfiles_rex_path
fi
