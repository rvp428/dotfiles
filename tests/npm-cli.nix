{pkgs}: let
  mkNpmCli = import ../lib/mk-npm-cli.nix;
  source = pkgs.runCommand "npm-cli-fixture" {} ''
    mkdir -p "$out"
    cat > "$out/package.json" <<'EOF'
    {"name":"@test/cli","version":"1.0.0","bin":{"probe":"probe.js","hidden":"probe.js"}}
    EOF
    cat > "$out/package-lock.json" <<'EOF'
    {"name":"@test/cli","version":"1.0.0","lockfileVersion":3,"packages":{"":{"name":"@test/cli","version":"1.0.0","bin":{"probe":"probe.js","hidden":"probe.js"}}}}
    EOF
    cat > "$out/probe.js" <<'EOF'
    #!/usr/bin/env node
    const assert = require('node:assert/strict');
    const {spawnSync} = require('node:child_process');
    assert.equal(process.env.PATH, '/missing-project-tools');
    assert.equal(spawnSync('node', ['--version']).error.code, 'ENOENT');
    assert.equal(process.env.TEST_VALUE, "spaces ' quotes $ and `ticks`");
    assert.deepEqual(process.argv.slice(2), ["one argument", ""]);
    EOF
  '';
  cli = mkNpmCli {
    inherit pkgs;
    pname = "npm-cli-fixture";
    version = "1.0.0";
    src = source;
    npmDepsHash = pkgs.lib.fakeHash;
    # This fixture has no dependencies; avoid a network-backed fetcher.
    npmDeps = pkgs.runCommand "empty-npm-cache" {} ''
      mkdir -p "$out/_cacache/index-v5"
      cp ${source}/package-lock.json "$out/package-lock.json"
    '';
    dontNpmBuild = true;
    preInstall = ''
      mkdir -p node_modules
      touch node_modules/.keep
    '';
    executables = ["probe"];
    environment.TEST_VALUE = "spaces ' quotes $ and `ticks`";
  };
in
  pkgs.runCommand "npm-cli-check" {} ''
    test -x ${cli}/bin/probe
    test ! -e ${cli}/bin/hidden
    test ! -e ${cli}/bin/node
    test ! -e ${cli}/bin/npm
    PATH=/missing-project-tools ${cli}/bin/probe 'one argument' ""
    touch "$out"
  ''
