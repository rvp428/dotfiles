{
  home-manager,
  pkgs,
}: let
  inherit (pkgs) lib;
  homeDirectory = "/home/agent-allowlist-test";

  mkHome = modules:
    home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules =
        [
          ../home-manager/agent-allowlist.nix
          {
            home = {
              username = "agent-allowlist-test";
              inherit homeDirectory;
              stateVersion = "25.05";
            };

            programs.codex = {
              enable = true;
              package = null;
            };

            programs.claude-code = {
              enable = true;
              package = null;
            };
          }
        ]
        ++ modules;
    };

  extended = mkHome [
    {
      dotfiles.agentAllowlist = {
        enable = true;
        extraCommands = [
          {
            prefix = [
              "git"
              "status"
            ];
            description = "Inspect repository status.";
          }
        ];
      };

      programs.claude-code.settings = {
        theme = "dark";
        permissions = {
          allow = ["Edit"];
          ask = ["Bash(git push *)"];
          deny = ["Bash(rm *)"];
        };
      };
    }
  ];

  replaced = mkHome [
    {
      dotfiles.agentAllowlist = {
        enable = true;
        commands = [
          {
            prefix = [
              "custom-tool"
              "inspect"
            ];
            description = "Inspect custom state.";
          }
        ];
      };
    }
  ];

  mkInvalid = agentAllowlist: mkHome [{dotfiles.agentAllowlist = agentAllowlist;}];
  duplicate = mkInvalid {
    enable = true;
    commands = [
      {prefix = ["git"];}
      {prefix = ["git"];}
    ];
  };
  unsafe = mkInvalid {
    enable = true;
    commands = [{prefix = ["git*"];}];
  };
  codexDisabled = home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      ../home-manager/agent-allowlist.nix
      {
        home = {
          username = "agent-allowlist-test";
          inherit homeDirectory;
          stateVersion = "25.05";
        };
        dotfiles.agentAllowlist.enable = true;
        programs.claude-code = {
          enable = true;
          package = null;
        };
      }
    ];
  };
  claudeDisabled = home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      ../home-manager/agent-allowlist.nix
      {
        home = {
          username = "agent-allowlist-test";
          inherit homeDirectory;
          stateVersion = "25.05";
        };
        dotfiles.agentAllowlist.enable = true;
        programs.codex = {
          enable = true;
          package = null;
        };
      }
    ];
  };

  failsEvaluation = home: !(builtins.tryEval home.activationPackage.drvPath).success;

  extendedRules = extended.config.programs.codex.rules.dotfiles;
  replacedRules = replaced.config.programs.codex.rules.dotfiles;
  extendedPermissions = extended.config.programs.claude-code.settings.permissions;
  extendedRulesFile = pkgs.writeText "agent-allowlist.rules" extendedRules;
  claudeSettingsFile = extended.config.home.file."${homeDirectory}/.claude/settings.json".source;

  profile = home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      (import ../home-manager/profile.nix)
      ../home-manager/agent-allowlist.nix
      ../home-manager/git.nix
      ../home-manager/pytools.nix
      {
        home = {
          username = "agent-allowlist-test";
          inherit homeDirectory;
          stateVersion = "25.05";
        };
        dotfiles.profile = {
          enable = true;
          identity = {
            name = "Agent Allowlist Test";
            email = "agent-allowlist@example.invalid";
          };
          dotfilesDir = "/tmp/dotfiles";
          wrapperDir = "/tmp/dotfiles-wrapper";
        };
      }
    ];
  };
  profilePackagePaths = map (package: package.outPath) profile.config.home.packages;
  profilePackageNames = map lib.getName profile.config.home.packages;
in
  assert lib.assertMsg
  (extended.config.home.file ? ".codex/rules/dotfiles.rules")
  "agent allowlist check: Codex rules were not generated through programs.codex.rules";
  assert lib.assertMsg
  (lib.hasInfix ''pattern = ["nix","build"]'' extendedRules)
  "agent allowlist check: extraCommands did not preserve default commands";
  assert lib.assertMsg
  (lib.hasInfix ''pattern = ["git","status"]'' extendedRules)
  "agent allowlist check: extraCommands were not appended";
  assert lib.assertMsg
  (lib.hasInfix ''justification = "Inspect repository status."'' extendedRules)
  "agent allowlist check: descriptions were not rendered as Codex justifications";
  assert lib.assertMsg
  (lib.hasInfix ''pattern = ["custom-tool","inspect"]'' replacedRules)
  "agent allowlist check: explicit commands were not rendered";
  assert lib.assertMsg
  (!(lib.hasInfix ''pattern = ["nix","build"]'' replacedRules))
  "agent allowlist check: explicit commands did not replace the defaults";
  assert lib.assertMsg
  (extendedPermissions.allow
    == [
      "Edit"
      "Bash(nix build *)"
      "Bash(nix eval *)"
      "Bash(nix flake check *)"
      "Bash(nix flake lock *)"
      "Bash(nix flake metadata *)"
      "Bash(nix flake show *)"
      "Bash(nix-store -q --references *)"
      "Bash(nix-store --gc --print-roots *)"
      "Bash(nix-store -l *)"
      "Bash(just check *)"
      "Bash(just build *)"
      "Bash(just bootstrap-check *)"
      "Bash(just vm-test *)"
      "Bash(just k3s-test *)"
      "Bash(darwin-rebuild build *)"
      "Bash(jj status *)"
      "Bash(jj log *)"
      "Bash(jj diff *)"
      "Bash(jj bookmark list *)"
      "Bash(jj git remote list *)"
      "Bash(git ls-remote *)"
      "Bash(ssh-add -l *)"
      "Bash(ps -axo pid,ppid,stat,etime,command *)"
      "Bash(alejandra *)"
      "Bash(git status *)"
    ])
  "agent allowlist check: generated Claude permissions did not append to native permissions";
  assert lib.assertMsg
  (extendedPermissions.ask == ["Bash(git push *)"] && extendedPermissions.deny == ["Bash(rm *)"])
  "agent allowlist check: generated Claude permissions changed native ask or deny rules";
  assert lib.assertMsg (failsEvaluation duplicate) "agent allowlist check: duplicate prefixes were accepted";
  assert lib.assertMsg (failsEvaluation unsafe) "agent allowlist check: an unsafe shared token was accepted";
  assert lib.assertMsg
  (failsEvaluation codexDisabled)
  "agent allowlist check: the adapter worked without programs.codex enabled";
  assert lib.assertMsg
  (failsEvaluation claudeDisabled)
  "agent allowlist check: the adapter worked without programs.claude-code enabled";
  assert lib.assertMsg
  (builtins.elem pkgs.codex.outPath profilePackagePaths)
  "agent allowlist check: the profile no longer exposes the nixpkgs-unstable Codex package";
  assert lib.assertMsg
  (!(builtins.elem "claude-code" profilePackageNames))
  "agent allowlist check: the profile unexpectedly installs Claude Code";
  assert lib.assertMsg
  (profile.config.programs.claude-code.settings.theme == "custom:flexoki")
  "agent allowlist check: the profile did not select the Flexoki Claude fallback theme";
    pkgs.runCommand "agent-allowlist-check" {nativeBuildInputs = [pkgs.codex pkgs.jq];} ''
      jq -e '
        ."$schema" == "https://json.schemastore.org/claude-code-settings.json"
        and .theme == "dark"
        and .permissions.allow[0] == "Edit"
        and (.permissions.allow | index("Bash(git status *)") != null)
        and .permissions.ask == ["Bash(git push *)"]
        and .permissions.deny == ["Bash(rm *)"]
      ' ${claudeSettingsFile} >/dev/null

      codex execpolicy check --rules ${extendedRulesFile} nix build \
        | jq -e '.decision == "allow"' >/dev/null
      codex execpolicy check --rules ${extendedRulesFile} definitely-not-allowed \
        | jq -e 'has("decision") | not' >/dev/null

      touch "$out"
    ''
