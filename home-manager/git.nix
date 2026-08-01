{
  config,
  lib,
  pkgs,
  ...
}: let
  meldBin = lib.getExe pkgs.meld;
  identity = config.dotfiles.identity;
  userIdentity = {
    inherit (identity) name email;
  };
  signingEnabled = identity.signingKey != null;
  allowedSignersFile = "${config.xdg.configHome}/git/dotfiles_allowed_signers";
  signingActivation = pkgs.writeShellApplication {
    name = "dotfiles-manage-git-signing";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gawk
      pkgs.openssh
    ];
    text = builtins.readFile ../scripts/manage-git-signing;
  };
in {
  options.dotfiles.identity = lib.mkOption {
    type = lib.types.submodule {
      options = {
        name = lib.mkOption {
          type = lib.types.str;
          description = "Commit author name shared by Git and Jujutsu.";
        };
        email = lib.mkOption {
          type = lib.types.str;
          description = "Commit author email shared by Git and Jujutsu.";
        };
        signingKey = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Path to an Ed25519 public SSH key used for commit signing.";
          example = "~/.ssh/id_ed25519_signing.pub";
        };
      };
    };
    description = "Commit identity shared by Git-compatible version control tools.";
  };

  config = {
    home.packages = with pkgs; [
      delta
      meld
    ];

    programs.jujutsu = {
      enable = true;

      settings =
        {
          user = userIdentity;

          ui = {
            pager.command = ["delta"];
            diff-formatter = ":git";
            diff-editor = "meld-3";
            merge-editor = "meld";
            conflict-marker-style = "diff";
          };

          git = {
            colocate = true;
            write-change-id-header = true;
            track-default-bookmark-on-clone = true;
          };

          merge-tools = {
            meld.program = meldBin;
            meld-3.program = meldBin;
          };

          aliases = {
            st = ["status"];
            l = ["log" "-n" "10"];
            ll = ["log"];
            d = ["diff"];
            ds = ["diff" "--stat"];
            sh = ["show"];
          };
        }
        // lib.optionalAttrs signingEnabled {
          signing = {
            backend = "ssh";
            behavior = "own";
            key = identity.signingKey;
            backends.ssh.allowed-signers = allowedSignersFile;
          };
        };
    };

    programs.git = {
      enable = lib.mkForce true;

      settings =
        {
          user =
            userIdentity
            // lib.optionalAttrs signingEnabled {
              signingKey = identity.signingKey;
            };

          alias = {
            cp = "cherry-pick";
            cpc = "cherry-pick --continue";
            cpa = "cherry-pick --abort";

            rb = "rebase";
            rbc = "rebase --continue";
            rba = "rebase --abort";
            meld = "difftool -t meld -y";
          };

          core.pager = "delta";
          interactive.diffFilter = "delta --color-only";
          pull.rebase = true;
          init.defaultBranch = "main";

          merge.tool = "meld";
          mergetool = {
            keepBackup = false;
            prompt = false;

            # Pin exact binary + command so PATH doesn't matter
            "meld" = {
              path = meldBin;
              useAutoMerge = true;
              trustExitCode = true;
              cmd = ''"${meldBin}" --auto-merge --output "$MERGED" "$LOCAL" "$BASE" "$REMOTE"'';
            };
          };

          diff.tool = "meld";
          diff.colorMoved = "default";

          difftool.prompt = false;
          difftool."meld".cmd = ''"${meldBin}" "$LOCAL" "$REMOTE"'';
          delta = {
            navigate = true;
            side-by-side = false;
            line-numbers = true;
            hyperlinks = true;
            keep-plus-minus-markers = false;

            syntax-theme = "Dracula";
            plus-style = "syntax auto";
            minus-style = "syntax auto";
            file-style = "bold yellow";
            hunk-header-style = "syntax bold";
            conflict-style = "diff3";
          };

          pager.pager = "less -FRSX";
        }
        // lib.optionalAttrs signingEnabled {
          gpg = {
            format = "ssh";
            ssh.allowedSignersFile = allowedSignersFile;
          };
          commit.gpgSign = true;
        };
    };

    home.activation.dotfilesGitSigning = lib.hm.dag.entryAfter ["writeBoundary"] ''
      ${lib.getExe signingActivation} \
        ${lib.escapeShellArg (
        if signingEnabled
        then identity.signingKey
        else ""
      )} \
        ${lib.escapeShellArg identity.email} \
        ${lib.escapeShellArg allowedSignersFile}
    '';

    assertions = [
      {
        assertion = !signingEnabled || builtins.match "^(/|~/).+" identity.signingKey != null;
        message = "dotfiles.identity.signingKey must be an absolute path or start with ~/.";
      }
      {
        assertion = !signingEnabled || builtins.match "^[^[:space:],]+$" identity.email != null;
        message = "dotfiles.identity.email cannot contain whitespace or commas when SSH signing is enabled.";
      }
    ];
  };
}
