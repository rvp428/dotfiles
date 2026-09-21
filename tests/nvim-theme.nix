{
  nixvim,
  system,
}: let
  nixvimPkgs = import (import "${nixvim.outPath}/nixpkgs.nix") {
    inherit system;
  };
  statixNoCheck = nixvimPkgs.statix.overrideAttrs {
    doCheck = false;
  };
  nvim = nixvim.legacyPackages.${system}.makeNixvimWithModule {
    extraSpecialArgs = {inherit statixNoCheck;};
    pkgs = nixvimPkgs;
    module = import ../home-manager/nixvim-config.nix;
  };
  testScript = nixvimPkgs.writeText "nvim-flexoki-check.lua" ''
    assert(not vim.o.termguicolors, "Flexoki requires the indexed cterm color path")
    assert(vim.g.colors_name == "flexoki", "Flexoki colorscheme was not loaded")

    local roles = vim.g.dotfiles_flexoki_roles
    assert(type(roles) == "table", "generated editor roles are missing")
    assert(roles.surface == 21, "editor surface does not reuse the subtle-surface slot")
    assert(roles.selection == 22, "editor selection does not reuse the selection slot")
    assert(roles.keyword == 4, "keywords do not follow ANSI blue")
    assert(roles.type == 5, "types do not follow ANSI magenta")
    assert(roles.functionName == 2, "functions do not follow ANSI green")

    local function assert_highlight(group, expected)
      local actual = vim.api.nvim_get_hl(0, { name = group, link = false })
      assert(actual.fg == nil and actual.bg == nil, group .. " contains a fixed RGB color")
      for key, value in pairs(expected) do
        assert(
          actual[key] == value,
          string.format("%s %s: expected %s, got %s", group, key, value, actual[key])
        )
      end
    end

    assert_highlight("NormalFloat", { ctermbg = roles.surface })
    assert_highlight("Visual", { ctermbg = roles.selection })
    assert_highlight("Comment", { ctermfg = roles.muted, italic = true })
    assert_highlight("Function", { ctermfg = roles.functionName })
    assert_highlight("DiffAdd", { ctermbg = roles.diffAdded })
    assert_highlight("DiagnosticError", { ctermfg = roles.error })
    assert_highlight("PmenuSel", { ctermbg = roles.selection, bold = true })
  '';
in
  nixvimPkgs.runCommand "nvim-theme-check" {
    nativeBuildInputs = [nvim];
  } ''
    export HOME="$TMPDIR/home"
    export XDG_CACHE_HOME="$TMPDIR/cache"
    export XDG_CONFIG_HOME="$TMPDIR/config"
    export XDG_DATA_HOME="$TMPDIR/data"
    export XDG_STATE_HOME="$TMPDIR/state"
    mkdir -p "$HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME"

    nvim --headless -c ${nixvimPkgs.lib.escapeShellArg "luafile ${testScript}"} +qall
    touch "$out"
  ''
