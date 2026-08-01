{
  home-manager,
  pkgs,
}: let
  inherit (pkgs) lib;
  homeDirectory = "/home/git-signing-test";
  allowedSignersFile = "${homeDirectory}/.config/git/dotfiles_allowed_signers";

  mkHome = signingKey:
    home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        ../home-manager/git.nix
        {
          home = {
            username = "git-signing-test";
            inherit homeDirectory;
            stateVersion = "25.05";
          };
          dotfiles.identity = {
            name = "Signing Test";
            email = "signing@example.invalid";
            inherit signingKey;
          };
        }
      ];
    };

  enabled = mkHome "~/.ssh/id_ed25519_signing.pub";
  disabled = mkHome null;
  enabledGit = enabled.config.programs.git.settings;
  disabledGit = disabled.config.programs.git.settings;
  enabledJujutsu = enabled.config.programs.jujutsu.settings;
  disabledJujutsu = disabled.config.programs.jujutsu.settings;
in
  assert lib.assertMsg
  (enabledGit.user
    == {
      name = "Signing Test";
      email = "signing@example.invalid";
      signingKey = "~/.ssh/id_ed25519_signing.pub";
    })
  "git signing check: Git user settings do not select the configured public key";
  assert lib.assertMsg
  (enabledGit.gpg
    == {
      format = "ssh";
      ssh.allowedSignersFile = allowedSignersFile;
    })
  "git signing check: Git SSH verification settings are incorrect";
  assert lib.assertMsg
  (enabledGit.commit.gpgSign == true)
  "git signing check: Git commit signing was not enabled";
  assert lib.assertMsg
  (!(enabledGit ? tag) || !(enabledGit.tag ? gpgSign))
  "git signing check: ordinary Git tags were configured for automatic signing";
  assert lib.assertMsg
  (enabledJujutsu.user
    == {
      name = "Signing Test";
      email = "signing@example.invalid";
    })
  "git signing check: the expanded identity was forwarded to Jujutsu's user table";
  assert lib.assertMsg
  (enabledJujutsu.signing
    == {
      backend = "ssh";
      behavior = "own";
      key = "~/.ssh/id_ed25519_signing.pub";
      backends.ssh.allowed-signers = allowedSignersFile;
    })
  "git signing check: Jujutsu SSH signing settings are incorrect";
  assert lib.assertMsg
  (!(enabledJujutsu.git ? sign-on-push))
  "git signing check: Jujutsu sign-on-push was unexpectedly enabled";
  assert lib.assertMsg
  (!(enabledJujutsu.ui ? show-cryptographic-signatures))
  "git signing check: routine Jujutsu signature display was unexpectedly enabled";
  assert lib.assertMsg
  (disabledGit.user
    == {
      name = "Signing Test";
      email = "signing@example.invalid";
    })
  "git signing check: disabled Git identity settings changed";
  assert lib.assertMsg
  (!(disabledGit ? gpg) && !(disabledGit ? commit))
  "git signing check: disabled Git signing settings were emitted";
  assert lib.assertMsg
  (!(disabledJujutsu ? signing))
  "git signing check: disabled Jujutsu signing settings were emitted";
    pkgs.runCommand "git-signing-check" {
      nativeBuildInputs = [
        pkgs.gawk
        pkgs.git
        pkgs.jujutsu
        pkgs.openssh
      ];
    } ''
      export HOME="$PWD/home"
      export GIT_CONFIG_GLOBAL="$HOME/.gitconfig"
      export JJ_CONFIG="$HOME/jj-config.toml"
      mkdir -p "$HOME/.ssh" "$HOME/.config/git"

      signingKey="$HOME/.ssh/id_ed25519_signing"
      signingKeyStored="$HOME/.ssh/id_ed25519_signing.stored"
      signingPublicKey="$signingKey.pub"
      signingEmail=signing@example.invalid
      allowedSigners="$HOME/.config/git/dotfiles_allowed_signers"

      ssh-keygen -q -t ed25519 -N "" -C "$signingEmail" -f "$signingKey"
      ssh-keygen -q -t rsa -b 3072 -N "" -C rsa@example.invalid -f "$HOME/.ssh/id_rsa_signing"

      bash ${../scripts/manage-git-signing} "$signingPublicKey" "$signingEmail" "$allowedSigners"
      printf '%s ' "$signingEmail" > expected-allowed-signers
      cat "$signingPublicKey" >> expected-allowed-signers
      cmp expected-allowed-signers "$allowedSigners"

      cp "$allowedSigners" saved-allowed-signers
      bash ${../scripts/manage-git-signing} "" "$signingEmail" "$allowedSigners"
      test ! -e "$allowedSigners"
      bash ${../scripts/manage-git-signing} "$signingPublicKey" "$signingEmail" "$allowedSigners"
      cmp saved-allowed-signers "$allowedSigners"

      if bash ${../scripts/manage-git-signing} "$HOME/.ssh/missing.pub" "$signingEmail" "$allowedSigners"; then
        echo "missing signing key unexpectedly passed activation validation" >&2
        exit 1
      fi
      printf 'ssh-ed25519 malformed\n' > "$HOME/.ssh/malformed.pub"
      if bash ${../scripts/manage-git-signing} "$HOME/.ssh/malformed.pub" "$signingEmail" "$allowedSigners"; then
        echo "malformed signing key unexpectedly passed activation validation" >&2
        exit 1
      fi
      if bash ${../scripts/manage-git-signing} "$HOME/.ssh/id_rsa_signing.pub" "$signingEmail" "$allowedSigners"; then
        echo "non-Ed25519 signing key unexpectedly passed activation validation" >&2
        exit 1
      fi
      {
        cat "$signingPublicKey"
        cat "$signingPublicKey"
      } > "$HOME/.ssh/multiple.pub"
      if bash ${../scripts/manage-git-signing} "$HOME/.ssh/multiple.pub" "$signingEmail" "$allowedSigners"; then
        echo "multiple signing keys unexpectedly passed activation validation" >&2
        exit 1
      fi
      cmp saved-allowed-signers "$allowedSigners"

      eval "$(ssh-agent -s)" >/dev/null
      trap 'ssh-agent -k >/dev/null 2>&1 || true' EXIT
      ssh-add "$signingKey" >/dev/null
      mv "$signingKey" "$signingKeyStored"
      bash ${../scripts/check-ssh-signing-key} "~/.ssh/id_ed25519_signing.pub" "$signingEmail"

      git config --global user.name "Signing Test"
      git config --global user.email "$signingEmail"
      git config --global user.signingKey "~/.ssh/id_ed25519_signing.pub"
      git config --global gpg.format ssh
      git config --global gpg.ssh.allowedSignersFile "$allowedSigners"
      git config --global commit.gpgSign true
      git config --global init.defaultBranch main

      mkdir git-repository
      cd git-repository
      git init -q
      printf 'signed\n' > content
      git add content
      git commit -q -m signed
      git cat-file commit HEAD | grep -q '^gpgsig -----BEGIN SSH SIGNATURE-----$'
      git verify-commit HEAD
      git tag ordinary
      test "$(git cat-file -t ordinary)" = commit

      ssh-add -D >/dev/null
      printf 'must fail\n' >> content
      git add content
      if git commit -m unsigned-agent >/dev/null 2>&1; then
        echo "Git commit unexpectedly succeeded without the signing key loaded" >&2
        exit 1
      fi
      if bash ${../scripts/check-ssh-signing-key} "$signingPublicKey" "$signingEmail" >/dev/null 2>&1; then
        echo "bootstrap signing probe unexpectedly succeeded without the signing key loaded" >&2
        exit 1
      fi
      ssh-add "$signingKeyStored" >/dev/null
      cd ..

      cat > "$JJ_CONFIG" <<EOF
      [user]
      name = "Signing Test"
      email = "$signingEmail"

      [signing]
      backend = "ssh"
      behavior = "own"
      key = "~/.ssh/id_ed25519_signing.pub"

      [signing.backends.ssh]
      allowed-signers = "$allowedSigners"
      EOF

      mkdir jj-own
      cd jj-own
      jj git init . >/dev/null
      printf 'own\n' > content
      jj describe -m own >/dev/null
      test "$(jj log --no-graph -r @ -T 'if(self.signature(), "signed", "unsigned")')" = signed
      ssh-add -D >/dev/null
      if jj metaedit --force-rewrite >/dev/null 2>&1; then
        echo "Jujutsu rewrite unexpectedly succeeded without the signing key loaded" >&2
        exit 1
      fi
      ssh-add "$signingKeyStored" >/dev/null
      cd ..

      mkdir jj-foreign
      cd jj-foreign
      jj git init . >/dev/null
      printf 'foreign\n' > content
      jj describe -m foreign >/dev/null
      jj metaedit --author "Foreign Author <foreign@example.invalid>" >/dev/null
      test "$(jj log --no-graph -r @ -T 'if(self.signature(), "signed", "unsigned")')" = unsigned
      jj metaedit --force-rewrite >/dev/null
      test "$(jj log --no-graph -r @ -T 'if(self.signature(), "signed", "unsigned")')" = unsigned
      cd ..

      ssh-agent -k >/dev/null
      trap - EXIT
      touch "$out"
    ''
