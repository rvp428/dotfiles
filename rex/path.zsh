# Run after Nix and shell integrations have established PATH.
if [[ -n "${REX_BIN_DIR:-}" ]]; then
  path=("$REX_BIN_DIR" "${(@)path:#${(b)REX_BIN_DIR}}")
  export PATH
fi
