# Shared Codex and Claude Code Configuration Plan

## Purpose

This document is a phased implementation plan for expanding the existing shared
Codex and Claude Code command allowlist into a broader, declarative coding-agent
configuration. The goal is to share policy and workflow data where the two
agents have equivalent concepts while retaining small provider-specific
adapters where their formats or security semantics differ.

The plan is based on the repository state and pinned Home Manager revision on
2026-07-17.

## Goals

- Give shared coding-agent behavior one clear owner in the Home Manager
  configuration.
- Keep Codex and Claude Code aligned on stable personal instructions, MCP
  servers, reusable skills, approved commands, and mechanical workflow hooks.
- Reuse Home Manager's native cross-client MCP abstraction rather than creating
  a second one in this repository.
- Preserve provider-specific controls where translating them would weaken or
  obscure their meaning.
- Keep the module composable for external wrapper flakes and machines that
  install either CLI outside Home Manager.
- Add each capability independently, with tests for both generated outputs.
- Avoid storing credentials, mutable runtime state, or machine-local agent
  memory in the dotfiles repository or Nix store.

## Non-goals

- Making Codex and Claude Code behave identically.
- Sharing model names, reasoning or effort settings, context compaction, fast
  modes, provider authentication, or experimental flags.
- Treating prompt instructions or command-pattern matching as a security
  boundary.
- Managing repository-specific `AGENTS.md`, `CLAUDE.md`, or `.mcp.json` files
  globally. Those remain owned by each repository when needed.
- Installing Claude Code through Home Manager. The current profile intentionally
  enables its configuration while leaving `package = null`.
- Introducing plugins, custom agents, or marketplaces merely because both
  providers support them. Add these later only for a concrete workflow.

## Current baseline

The current implementation has a narrow but sound shared abstraction:

- `home-manager/agent-allowlist.nix` owns a typed list of command prefixes.
- It renders Codex `prefix_rule()` entries into
  `programs.codex.rules.dotfiles`.
- It appends Claude Code `Bash(...)` entries to
  `programs.claude-code.settings.permissions.allow`.
- It rejects duplicate prefixes and quoting-sensitive tokens that cannot be
  translated safely.
- `tests/agent-allowlist.nix` checks evaluation failures, output merging, the
  generated Claude JSON, and actual Codex exec-policy decisions.
- `home-manager/profile.nix` enables both configuration modules and the shared
  allowlist. Codex is installed separately through `home.packages`; Claude Code
  is not installed by the profile.

The pinned Home Manager revision already exposes useful common interfaces:

- `programs.codex.context` and `programs.claude-code.context` both accept inline
  text or a source path and generate the provider's global instruction file.
- `programs.codex.skills` and `programs.claude-code.skills` both accept a
  directory containing one `SKILL.md`-based directory per skill.
- `programs.mcp.servers` is a typed, client-neutral MCP registry with support for
  local and remote servers, headers, enablement, and file-backed environment
  values.
- `programs.codex.enableMcpIntegration` and
  `programs.claude-code.enableMcpIntegration` translate that registry to each
  client's native format.
- Both Home Manager modules support hooks, but hook declarations, payloads, and
  runtime behavior remain client-specific.

These upstream interfaces should be preferred over repository-local renderers.

## Design principles

### Share intent, not necessarily syntax

Common data should describe the desired behavior. Thin adapters may render that
data differently for Codex and Claude Code. If two controls do not have the same
meaning, keep them provider-specific and document the difference.

### Use the lowest appropriate layer

- Home Manager owns personal configuration used across repositories.
- A repository owns its build instructions, local constraints, and checked-in
  agent files.
- Shell and package modules own the executable environment shared by agents and
  humans.
- Skills own reusable multi-step workflows.
- Hooks own deterministic lifecycle actions.
- Permission and sandbox controls own enforcement; instruction Markdown does
  not.

### Prefer upstream abstractions

Use `programs.mcp.servers` for MCP and the matching Home Manager options for
context and skills. Only add a local abstraction when the repository has policy
or validation that the upstream option does not express.

### Keep provider escape hatches

The shared module must merge with, not replace:

- `programs.codex.settings`, profiles, rules, hooks, plugins, and skills;
- `programs.claude-code.settings`, agents, commands, rules, hooks, plugins, and
  skills.

External configurations must remain able to add provider-specific behavior.

## Proposed layout

Use a general module name and a separate directory for content that both agents
consume:

```text
home-manager/
  coding-agents.nix
agent-config/
  context.md
  skills/
    <skill-name>/
      SKILL.md
      scripts/...
  hooks/
    <shared executable scripts>
tests/
  coding-agents.nix
```

`agent-config` is deliberately provider-neutral. Provider-native files remain
under their own configuration or are generated by Home Manager.

A possible long-term option shape is:

```nix
dotfiles.codingAgents = {
  enable = true;
  context = ../agent-config/context.md;
  skills = ../agent-config/skills;

  permissions = {
    commands = [ ... ];
    extraCommands = [ ... ];
  };
};
```

Do not duplicate `programs.mcp.servers` inside this option namespace. It is
already the appropriate shared registry.

## Phase 0: Record contracts and test the existing baseline

### Why first

The current allowlist has behavior worth preserving, including append semantics
for Claude permissions and real validation through `codex execpolicy`. A broader
module should not silently change that behavior.

### Tasks

1. Run the current `agent-allowlist` flake check on the primary host system.
2. Record the intended ownership boundaries in this document or the main README:

   | Concern | Owner |
   | --- | --- |
   | Personal instructions shared across repos | `dotfiles.codingAgents` |
   | Repo build/test/review guidance | Repo `AGENTS.md` and `CLAUDE.md` |
   | Shared MCP server definitions | `programs.mcp.servers` |
   | Provider-specific MCP additions | Native Codex or Claude options |
   | Reusable common workflows | `agent-config/skills` |
   | Command approvals | Shared permissions catalog plus adapters |
   | Hard sandbox boundaries | Provider-native sandbox configuration |
   | Secrets | External secret files or runtime environment |
   | Auto-memory and session state | Each provider's unmanaged state |

3. Add representative fixtures before refactoring:

   - a default command;
   - an appended command with a description;
   - existing native Claude allow, ask, and deny entries;
   - existing native Codex settings or rules;
   - invalid duplicate and unsafe command prefixes.

4. Verify the working tree is clean or record unrelated changes before the
   implementation begins.

### Acceptance criteria

- The existing flake check passes without changing generated behavior.
- The boundary between shared configuration and provider-native configuration
  is explicit.
- Tests describe the current compatibility requirements before files or options
  are renamed.

## Phase 1: Generalize the module without changing behavior

### Design

Rename `home-manager/agent-allowlist.nix` to
`home-manager/coding-agents.nix` and make it the owner of shared configuration.
Move the existing allowlist options beneath
`dotfiles.codingAgents.permissions`.

Preserve the old public option paths with Home Manager rename modules during a
compatibility window:

```text
dotfiles.agentAllowlist.enable
  -> dotfiles.codingAgents.enable

dotfiles.agentAllowlist.commands
  -> dotfiles.codingAgents.permissions.commands

dotfiles.agentAllowlist.extraCommands
  -> dotfiles.codingAgents.permissions.extraCommands
```

If `mkRenamedOptionModule` cannot preserve the exact merge behavior, retain
deprecated forwarding options temporarily and add assertions preventing users
from setting both paths.

### Tasks

1. Rename the module and test file.
2. Update the flake import and check name only after the compatibility fixture
   passes.
3. Move the command type, defaults, renderers, and assertions unchanged.
4. Change `profile.nix` to enable `dotfiles.codingAgents`.
5. Keep the output filenames stable:

   - Codex remains `.codex/rules/dotfiles.rules`.
   - Claude permissions remain in `.claude/settings.json`.

6. Retain the existing assertion that both provider modules are enabled when
   the shared module is enabled.
7. Add a fixture using the deprecated option paths to verify migration behavior.

### Tests and validation

- Compare the pre- and post-refactor Codex rules text byte-for-byte.
- Compare resolved Claude allow, ask, and deny arrays.
- Keep the real `codex execpolicy check` assertions.
- Confirm the profile still installs Codex and does not install Claude Code.
- Run `nix fmt` and the renamed flake check.

### Acceptance criteria

- The new module name reflects its broader purpose.
- Existing consumers have a documented compatibility path.
- No generated runtime behavior changes in this phase.

## Phase 2: Add shared global instructions

### Design

Create `agent-config/context.md` as the single source for stable personal
guidance and assign the same path to both:

```nix
programs.codex.context = cfg.context;
programs.claude-code.context = cfg.context;
```

Home Manager will write the content to the native global locations:

- Codex: `AGENTS.md` under the active Codex home.
- Claude Code: `CLAUDE.md` under its configuration directory.

Keep this global file deliberately small. Appropriate initial content includes:

- preferred version-control vocabulary and safe worktree behavior;
- the expectation to preserve unrelated changes;
- the preferred search and formatting tools when available;
- a concise verification philosophy;
- where repository-specific instructions take precedence.

Do not put dotfiles-repository build commands in the global file. Add those to
repo-level instruction files in a separate, repository-scoped change if they
are wanted.

### Tasks

1. Add a nullable `dotfiles.codingAgents.context` path-or-lines option with a
   conservative default pointing to `agent-config/context.md`.
2. Draft a short context file based only on stable, provider-neutral behavior.
3. Assign the source to both Home Manager context options with merge-safe
   semantics.
4. Document how external wrapper flakes can override or disable the common
   context.
5. Keep Codex `contextOverride` and Claude-specific rule files available as
   provider-native escape hatches.

### Tests and validation

1. Assert both generated global instruction files exist.
2. Compare their content with the common source.
3. Test a custom context supplied by an external module.
4. Test disabling common context without disabling the rest of the shared
   configuration.
5. Manually inspect each agent's configuration diagnostics to confirm the file
   is loaded.

### Acceptance criteria

- Stable personal guidance has one source.
- Both clients receive identical common content through their native filename.
- Repository-specific and provider-specific instructions remain independent.

## Phase 3: Enable the native shared MCP registry

### Design

Use the pinned Home Manager MCP support directly:

```nix
programs.mcp.enable = true;
programs.codex.enableMcpIntegration = true;
programs.claude-code.enableMcpIntegration = true;
```

Consumers define shared servers in `programs.mcp.servers`. Home Manager already
handles client-specific transformations such as transport fields, Codex HTTP
header names, disabled Claude servers, and file-backed environment values.

Do not create `dotfiles.codingAgents.mcpServers`; that would duplicate the
upstream schema and transformation code.

### Tasks

1. Enable the shared MCP registry and both integrations in the profile.
2. Add a test-only local stdio server and a test-only remote HTTP server.
3. Verify that native provider-specific MCP entries merge with shared entries
   and take precedence according to the Home Manager module contract.
4. Decide which real personal MCP servers, if any, belong in the profile.
   Plumbing can land with an empty production registry.
5. For each real server, classify:

   - user-global or repository-specific;
   - read-only or mutating;
   - local stdio or remote HTTP;
   - public configuration or secret-bearing;
   - enabled everywhere or host/profile-specific.

6. Use `env.<name>.file` for file-backed local-server credentials where
   supported. Never interpolate secret values into Nix source or generated
   store files.
7. Keep project MCP definitions in each repository when they are part of that
   repository's development contract rather than a personal global tool.

### Tests and validation

1. Assert the common MCP JSON is generated by `programs.mcp`.
2. Inspect the generated Codex TOML and Claude plugin `.mcp.json` with `jq` or
   TOML-aware tooling.
3. Verify local arguments, remote URLs, headers, disabled state, and merge
   precedence.
4. Add a fixture with a file-backed environment value and assert the secret
   content does not appear in any generated store file.
5. When real servers are configured, check both clients' MCP status commands
   and confirm tool discovery.

### Acceptance criteria

- A server can be declared once and appear in both clients.
- Provider-specific additions still work.
- No secret values are committed or copied into the Nix store.
- The repository contains no custom MCP format-conversion logic.

## Phase 4: Share reusable skills

### Design

Create a provider-neutral `agent-config/skills` directory and assign it to both
Home Manager skill options. Each skill owns one repeatable workflow and uses the
common `SKILL.md` directory layout.

Start with one small workflow that is genuinely common to both clients. A good
first candidate is a dotfiles verification skill that selects the appropriate
`just` or Nix check based on the changed files. Do not begin by converting every
instruction or custom command into a skill.

### Tasks

1. Create the skills directory and one pilot skill.
2. Keep the frontmatter limited to fields accepted by both clients.
3. Put substantial executable logic in checked-in scripts rather than duplicated
   Markdown code blocks.
4. Reference commands already installed by Home Manager and represented in the
   permissions catalog.
5. Assign the common directory to both `programs.codex.skills` and
   `programs.claude-code.skills`.
6. Define merge behavior for provider-native skills. If the upstream options do
   not merge directories conveniently, expose a shared attrset of individual
   skill paths and combine it with native additions.
7. Document a compatibility rule: a shared skill must be tested in both clients
   before it enters the common directory. Provider-specific skills stay native.

### Tests and validation

1. Assert each common skill directory is linked into both agent homes.
2. Validate that every skill contains `SKILL.md` with a name and description.
3. Reject duplicate skill names across common and provider-specific sets.
4. Run the pilot skill manually in both agents against a harmless change.
5. Confirm its required commands are installed and either read-only or covered
   by the intended approval policy.

### Acceptance criteria

- At least one useful workflow has one implementation shared by both clients.
- Shared skills remain portable and do not depend on provider-only features.
- Provider-specific workflows are not forced into the common format.

## Phase 5: Separate guidance, permissions, and enforcement

### Why this needs its own phase

The current shared allowlist translates convenient approval patterns, not hard
containment. Codex rules and Claude `Bash(...)` patterns do not have identical
matching semantics, and neither should be used to imply a stronger sandbox than
the client actually provides.

### Design

Classify every shared policy item into one of three layers:

1. **Guidance:** Preferred behavior in the common context or a skill.
2. **Approval policy:** Commands that may run without prompting, must prompt, or
   should be denied where the provider supports equivalent matching.
3. **Enforcement:** OS sandboxing or fail-closed hooks for boundaries that must
   hold independently of model behavior.

Keep the existing command allowlist as the first approval-policy adapter. Do not
add generic shared `ask` or `deny` fields until an equivalence table proves they
can be rendered without widening access.

### Tasks

1. Write a short threat model covering:

   - secret and credential files;
   - writes outside the repository;
   - network access;
   - Git pushes and remote mutations;
   - deployments and external messages;
   - destructive filesystem and VCS operations.

2. Build an equivalence table for each proposed shared control:

   | Intent | Codex mechanism | Claude mechanism | Safe to share? |
   | --- | --- | --- | --- |
   | Allow exact command prefix | Exec-policy prefix rule | Bash permission pattern | Yes, with current token restrictions |
   | Deny reading a glob | Sandbox/hook dependent | `Read(...)` deny | Not directly |
   | Restrict writable roots | Codex sandbox configuration | Claude sandbox/settings | Share intent only |
   | Restrict network domains | Codex network policy | Claude sandbox/web controls | Share intent only after validation |
   | Require approval for push | Rule/approval behavior | Bash ask pattern | Possibly, test exact semantics first |

3. Add descriptions to every default allowed command that lacks one so the
   reason for trust is reviewable.
4. Review broad prefixes and split them when a narrower stable command exists.
5. Keep sensitive path denies and sandbox roots in provider-native settings
   until tested enforcement adapters exist.
6. Document which settings are convenience controls and which are security
   boundaries.

### Tests and validation

- Test positive and negative cases for each command prefix against both clients
  where a non-interactive policy checker exists.
- Include shell variants such as absolute executable paths and wrapper commands
  in negative tests; do not claim coverage if they bypass string matching.
- Verify native deny/ask entries continue to merge unchanged.
- Require a manual security review before changing sandbox or network defaults.

### Acceptance criteria

- The documentation does not overstate allowlist security.
- Every shared permission has verified semantics in both clients.
- Non-equivalent controls remain explicitly provider-specific.

## Phase 6: Share hook executables through provider adapters

### Design

Share hook implementation scripts, not raw hook configuration. Generate or
install deterministic executables with `pkgs.writeShellApplication` or managed
files, then configure each client's native hook schema to call them.

The first hook should be low-risk and observable, such as validating a proposed
path or recording which instruction files were loaded. Introduce blocking hooks
only after payload normalization and failure behavior are tested.

Potential later hooks include:

- rejecting edits to known generated or credential paths;
- formatting a changed Nix file;
- checking Nix syntax after an edit;
- reporting completion or approval requests;
- recording configuration provenance for debugging.

Avoid hooks that run the full test suite after every edit or mutate unrelated
files implicitly.

### Tasks

1. Choose one lifecycle event available in both clients.
2. Capture representative payload fixtures from both clients without secrets.
3. Write a small adapter per provider that normalizes its payload into a stable
   interface for the shared executable.
4. Make exit-code and timeout behavior explicit:

   - what blocks the tool call;
   - what reports a warning;
   - what happens if the hook itself fails;
   - whether failure should be open or closed.

5. Install hook executables through Home Manager.
6. Configure Codex through `programs.codex.hooks` or one chosen hooks interface,
   and Claude through `programs.claude-code.settings.hooks`. Do not configure
   duplicate hook interfaces in the same layer.
7. Add blocking behavior one policy at a time after an audit-only rollout.

### Tests and validation

1. Unit-test the shared executable with normalized JSON fixtures.
2. Test both provider adapters with captured payloads.
3. Test allow, warn, block, malformed-input, and timeout paths.
4. Confirm hook output contains no command environment or secret values.
5. Manually verify active hooks using each client's diagnostics.

### Acceptance criteria

- Shared behavior has one executable implementation.
- Provider schemas remain isolated in thin adapters.
- Failure behavior is known and covered before a hook can block work.

## Phase 7: Consolidate verification metadata only if duplication remains

### Decision gate

After context, permissions, and the pilot skill exist, inspect whether build and
verification commands are duplicated across Nix data and Markdown. Do not add a
task registry preemptively if the existing descriptions and skill remain clear.

If duplication is material, add a typed registry such as:

```nix
verification = {
  quick = {
    command = [ "just" "check" ];
    description = "Run the standard local checks.";
  };
  vm = {
    command = [ "just" "vm-test" ];
    description = "Run the VM integration test.";
  };
};
```

Use it to derive only data that is truly mechanical:

- allowed command prefixes;
- a compact generated reference used by the verification skill;
- assertions that documented commands exist in the allowlist.

Do not generate the entire human instruction document from Nix. Hand-written
Markdown is easier to review and gives better guidance than a configuration
dump.

### Acceptance criteria

- The registry is introduced only in response to demonstrated duplication.
- Generated documentation stays concise and readable.
- A command description and permission cannot drift silently.

## Phase 8: Documentation, rollout, and compatibility cleanup

### Tasks

1. Add a main README section describing:

   - where shared agent configuration lives;
   - how to add an allowed command;
   - how to add a shared MCP server without leaking credentials;
   - the criteria for a shared skill;
   - where provider-specific overrides belong;
   - how to diagnose the generated configuration.

2. Roll out in this order:

   1. module rename with identical behavior;
   2. shared context;
   3. empty MCP plumbing and test fixtures;
   4. selected real MCP servers;
   5. one pilot skill;
   6. audit-only hook;
   7. enforcing hooks or broader policy only after observation.

3. After at least one successful configuration generation and normal working
   period, remove deprecated `dotfiles.agentAllowlist` option aliases in a
   separately documented breaking change.
4. Keep generated configuration paths stable unless an upstream migration
   requires a change.
5. Review shared defaults periodically and remove permissions, servers, skills,
   or hooks that are no longer used.

### Acceptance criteria

- A new contributor can identify the owner of every shared and provider-native
  setting.
- Each capability can be disabled independently.
- The deprecated option path is removed only after its compatibility window.
- Both agents start cleanly and report the intended context, skills, MCP tools,
  permissions, and hooks.

## Provider-specific configuration to retain

The following should remain outside the common abstraction unless a future
concrete use case proves otherwise:

| Codex-specific | Claude-specific |
| --- | --- |
| Model provider and reasoning defaults | Model and effort defaults |
| Profiles and service tier | Fast mode and output styles |
| Sandbox and approval-policy details | Claude permission modes and sandbox details |
| `AGENTS.override.md` | Claude rules and auto-memory |
| Codex custom-agent files | Claude agents and commands |
| Codex plugins and marketplaces | Claude plugins and marketplaces |
| Codex feature flags | Claude environment and UI settings |

Authentication, OAuth state, caches, conversation history, trust decisions, and
machine-local memory should remain unmanaged mutable state for both providers.

## Recommended validation matrix

Every implementation phase should run the narrowest relevant checks first and
the complete shared-agent check before completion.

| Layer | Validation |
| --- | --- |
| Nix option schema | Successful and deliberately failing Home Manager fixtures |
| Codex rules | Text assertions plus `codex execpolicy check` |
| Claude permissions | `jq` assertions on generated settings JSON |
| Shared context | Exact content comparison for both generated files |
| MCP | JSON/TOML assertions, merge tests, and secret non-disclosure check |
| Skills | Directory/link checks and `SKILL.md` metadata validation |
| Hooks | Script unit tests plus provider payload fixtures |
| Profile contract | Codex installed; Claude Code configuration enabled but package absent |
| Repository | `nix fmt` and the applicable flake checks |

## Completion criteria

The initiative is complete when:

- the general `coding-agents` module owns common configuration;
- global instructions have one common source;
- shared MCP servers use Home Manager's native registry;
- at least one useful skill is verified in both agents;
- hook logic, if added, is shared through tested provider adapters;
- the command permission model is documented honestly and retains negative
  tests;
- provider-specific settings remain easy to add without modifying the shared
  abstraction;
- no credentials or mutable agent state are managed through the repository or
  copied into the Nix store;
- all generated-output and runtime policy checks pass.

