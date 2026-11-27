{
  config,
  lib,
  pkgs,
  ...
}: let
  githubSsh = config.dotfiles.ssh.github;
  customSshHosts = config.dotfiles.ssh.hosts;
  desktop = config.dotfiles.profile.desktop.enable;
  iosevkaTerm = pkgs.iosevka-bin.override {variant = "SGr-IosevkaTerm";};
  # pre-commit bakes its versioned /nix/store path into every git hook it installs,
  # so hooks break after store GC or an upgrade. Repoint the hook shebang/exec at
  # the stable profile dir instead (needs `bash` in home.packages, below).
  # Overriding changes the hash, so there's no binary cache hit and the package
  # is built locally. Skip its test suite, which needs a source-built dotnet SDK
  # and several other toolchains; also drop the env vars that reference dotnet
  # unconditionally, or the SDK would still be built. (The Python builder runs
  # pytest from installCheckPhase, so doInstallCheck is the flag that matters.)
  stablePreCommit = pkgs.pre-commit.overrideAttrs (old: {
    doInstallCheck = false;
    env = builtins.removeAttrs (old.env or {}) ["DOTNET_ROOT" "NuGetAudit"];
    postInstall =
      (old.postInstall or "")
      + ''
        for hookTemplate in "$out"/lib/python*/site-packages/pre_commit/resources/hook-tmpl; do
          substituteInPlace "$hookTemplate" \
            --replace-fail "#!${pkgs.runtimeShell}" "#!${config.home.profileDirectory}/bin/bash" \
            --replace-fail "exec $out/bin/pre-commit" "exec ${config.home.profileDirectory}/bin/pre-commit"
        done
      '';
  });
  preCommitPython313 = pkgs.runCommand "pre-commit-python3.13" {} ''
    mkdir -p "$out/bin"
    ln -s ${lib.getExe' pkgs.python313 "python3.13"} "$out/bin/python3.13"
  '';
  customSshSettings = lib.mapAttrs (_: host:
    {
      HostName = host.hostName;
      User = host.user;
    }
    // lib.optionalAttrs host.forwardAgent {
      ForwardAgent = true;
    }
    // lib.optionalAttrs (host.identityFiles != []) {
      IdentitiesOnly = true;
      IdentityFile = host.identityFiles;
    })
  customSshHosts;
  githubSshSettings = lib.optionalAttrs (githubSsh.identityFile != null) {
    "github.com" =
      {
        AddKeysToAgent = "yes";
        IdentitiesOnly = "yes";
        IdentityFile = [githubSsh.identityFile];
        User = "git";
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
        UseKeychain = "yes";
      };
  };
in {
  options.dotfiles.ssh = {
    hosts = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          hostName = lib.mkOption {
            type = lib.types.str;
            description = "HostName value for this SSH host alias.";
            example = "192.168.1.10";
          };
          user = lib.mkOption {
            type = lib.types.str;
            description = "User value for this SSH host alias.";
            example = "raoul";
          };
          forwardAgent = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Whether to enable SSH agent forwarding for this host alias.";
          };
          identityFiles = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [];
            example = ["~/.ssh/id_ed25519_lab"];
            description = "Private SSH key paths to use for this host alias. The keys must be restored outside Nix.";
          };
        };
      });
      default = {};
      example = {
        mini01 = {
          hostName = "192.168.7.128";
          user = "raoul";
          forwardAgent = true;
          identityFiles = ["~/.ssh/id_ed25519_lab"];
        };
      };
      description = "Additional SSH host aliases to add to the generated SSH config.";
    };

    github = {
      identityFile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "~/.ssh/id_rsa";
        description = "Path to the private SSH key to use for GitHub. The key must be restored outside Nix.";
      };
    };
  };

  config = {
    # Home Manager needs a bit of information about you and the paths it should
    # manage.
    home = {
      # Username/homeDirectory are intentionally wrapper-owned so shared modules
      # stay portable across work/personal hosts.

      # This value determines the Home Manager release that your configuration is
      # compatible with. This helps avoid breakage when a new Home Manager release
      # introduces backwards incompatible changes.
      #
      # You should not change this value, even if you update Home Manager. If you do
      # want to update the value, then make sure to first check the Home Manager
      # release notes.
      stateVersion = "26.05"; # Please read the comment before changing.

      # The home.packages option allows you to install Nix packages into your
      # environment.
      packages = with pkgs;
        [
          # General use
          asciidoctor
          atuin
          eza
          fd # find replacement
          haskellPackages.pandoc-cli
          htop
          ripgrep
          viddy
          xh

          # shell
          nushell

          # dev
          awscli2
          direnv
          docker
          docker-compose
          gh
          git-spice
          just
          jq
          jqp
          kubectl
          nix-direnv
          bash # backs stablePreCommit's rewritten hook shebang
          stablePreCommit
          preCommitPython313
          yq-go

          # Nix logistics -- should these just be devshells also?
          alejandra
          deadnix
          nixfmt-tree
          (statix.overrideAttrs {
            doCheck = false;
          })
        ]
        ++ lib.optionals desktop [
          alacritty
          iosevkaTerm
          obsidian
        ];

      file."Library/Fonts/Nix/IosevkaTerm" = lib.mkIf (desktop && pkgs.stdenv.hostPlatform.isDarwin) {
        source = "${iosevkaTerm}/share/fonts/truetype";
      };
    };

    xdg.dataFile."fonts/Nix/IosevkaTerm" = lib.mkIf (desktop && pkgs.stdenv.hostPlatform.isLinux) {
      source = "${iosevkaTerm}/share/fonts/truetype";
    };

    targets = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
      darwin = {
        copyApps.enable = true;
        linkApps.enable = false;
      };
    };

    programs = {
      home-manager.enable = true;

      bat.enable = true;

      fzf = {
        enable = true;
        enableBashIntegration = false;
        enableFishIntegration = false;
        enableNushellIntegration = false;
        enableZshIntegration = false;
      };

      tmux = {
        enable = true;
        prefix = "C-a";
        # Remote hosts need the tmux-256color terminfo entry too.
        terminal = "tmux-256color";
        baseIndex = 1;
        keyMode = "vi";
        focusEvents = true;
        historyLimit = 200000;
        extraConfig = builtins.readFile ../tmux/tmux.conf;
      };

      ssh = {
        enable = true;
        enableDefaultConfig = false;
        settings =
          {
            "*" = {
              ForwardAgent = false;
              AddKeysToAgent = "no";
              Compression = false;
              ServerAliveInterval = 0;
              ServerAliveCountMax = 3;
              HashKnownHosts = false;
              UserKnownHostsFile = "~/.ssh/known_hosts";
              ControlMaster = "no";
              ControlPath = "~/.ssh/master-%r@%n:%p";
              ControlPersist = "no";
            };
          }
          // customSshSettings
          // githubSshSettings;
      };

      nix-index-database.comma.enable = true;

      man = {
        package = null;
        generateCaches = false;
      };

      pay-respects = {
        enable = true;
        enableFishIntegration = true;
        enableZshIntegration = true;
        options = [
          "--alias"
          "pls"
        ];
      };

      zoxide = {
        enable = true;
        enableFishIntegration = true;
        enableZshIntegration = true;
      };
    };

    xdg = {
      enable = true;
      userDirs.setSessionVariables = false;
      configFile."ghostty/config" = lib.mkIf desktop {
        text = ''
          command = ${pkgs.zsh}/bin/zsh
          font-family = Iosevka Term
          font-size = 14
          config-file = theme
        '';
      };
    };
  };
}
