{
  config,
  lib,
  ...
}: let
  cfg = config.dotfiles.agentAllowlist;

  mkCommand = prefix: {inherit prefix;};
  defaultCommands = map mkCommand [
    ["nix" "build"]
    ["nix" "eval"]
    ["nix" "flake" "check"]
    ["nix" "flake" "lock"]
    ["nix" "flake" "metadata"]
    ["nix" "flake" "show"]
    ["nix-store" "-q" "--references"]
    ["nix-store" "--gc" "--print-roots"]
    ["nix-store" "-l"]
    ["just" "check"]
    ["just" "build"]
    ["just" "bootstrap-check"]
    ["just" "vm-test"]
    ["just" "k3s-test"]
    ["darwin-rebuild" "build"]
    ["jj" "status"]
    ["jj" "log"]
    ["jj" "diff"]
    ["jj" "bookmark" "list"]
    ["jj" "git" "remote" "list"]
    ["git" "ls-remote"]
    ["ssh" "-T"]
    ["ssh-add" "-l"]
    ["ps" "-axo" "pid,ppid,stat,etime,command"]
    ["alejandra"]
  ];

  commandType = lib.types.submodule {
    options = {
      prefix = lib.mkOption {
        type = lib.types.nonEmptyListOf lib.types.str;
        description = "Command argument prefix to allow without agent escalation prompts.";
        example = ["nix" "flake" "check"];
      };

      description = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional human context for why this command prefix is allowed.";
      };
    };
  };

  commands = cfg.commands ++ cfg.extraCommands;
  prefixKeys = map (command: builtins.toJSON command.prefix) commands;
  unsafeTokens = lib.unique (
    lib.filter (token: builtins.match "^[A-Za-z0-9_./+,:=@%~-]+$" token == null) (
      lib.concatMap (command: command.prefix) commands
    )
  );

  codexRuleFor = command: ''
    prefix_rule(pattern = ${builtins.toJSON command.prefix}, decision = "allow"${
      lib.optionalString (command.description != null) ", justification = ${builtins.toJSON command.description}"
    })
  '';
  codexRules = lib.concatMapStrings codexRuleFor commands;

  claudeToolFor = command: "Bash(${lib.concatStringsSep " " command.prefix} *)";
  claudeTools = map claudeToolFor commands;
in {
  options.dotfiles.agentAllowlist = {
    enable = lib.mkEnableOption "shared Codex and Claude Code command allowlist";

    commands = lib.mkOption {
      type = lib.types.listOf commandType;
      default = defaultCommands;
      description = "Shared command prefixes rendered to Codex rules and Claude Code permissions. Assign this option to replace all defaults.";
    };

    extraCommands = lib.mkOption {
      type = lib.types.listOf commandType;
      default = [];
      description = "Additional shared command prefixes appended to the standard allowlist.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.programs.codex.enable;
        message = "dotfiles.agentAllowlist requires programs.codex.enable = true.";
      }
      {
        assertion = config.programs.claude-code.enable;
        message = "dotfiles.agentAllowlist requires programs.claude-code.enable = true.";
      }
      {
        assertion = builtins.length prefixKeys == builtins.length (lib.unique prefixKeys);
        message = "dotfiles.agentAllowlist commands and extraCommands must not contain duplicate command prefixes.";
      }
      {
        assertion = unsafeTokens == [];
        message = ''
          dotfiles.agentAllowlist command prefix tokens must match ^[A-Za-z0-9_./+,:=@%~-]+$; unsafe tokens: ${
            lib.concatMapStringsSep ", " builtins.toJSON unsafeTokens
          }. Define quoting-sensitive or wildcard rules directly in programs.codex.rules or programs.claude-code.settings.permissions.
        '';
      }
    ];

    programs.codex.rules.dotfiles = codexRules;

    programs.claude-code.settings.permissions.allow = lib.mkAfter claudeTools;
  };
}
