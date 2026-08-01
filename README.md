# Dotfiles Maintainability Plan

This repository contains the implementation plan produced from the maintainability review on 2026-07-13.

- [Detailed plan](maintainability-plan.md): phased changes, design choices, validation, and rollout order.

## Scope

The plan improves maintainability and removes duplicated configuration without changing the intended workstation behavior. It deliberately does not include unrelated changes already present in the working tree, including the SSH-host enhancements in `home-manager/common.nix`.

## SSH commit signing

SSH signing is optional. To enable it, provision a separate keypair on every
host; the keypair is intentionally kept outside Nix and must never be committed
to either dotfiles repository.

1. Generate a passphrase-protected Ed25519 signing key. Use the same
   conventional path on each host, but create a distinct keypair per host:

   ```sh
   ssh-keygen -t ed25519 \
     -f ~/.ssh/id_ed25519_signing \
     -C "user@example.com"
   ```

2. Load the private key into the platform SSH agent:

   ```sh
   # macOS: store the passphrase in Keychain
   ssh-add --apple-use-keychain ~/.ssh/id_ed25519_signing

   # Linux: use the SSH agent provided by the desktop or login session
   ssh-add ~/.ssh/id_ed25519_signing
   ```

   If the Linux session does not already provide an agent, start one first with
   `eval "$(ssh-agent -s)"`. Confirm that the agent has a key loaded with
   `ssh-add -l`.

3. Set the public-key path in the host's identity configuration. The path may
   start with `~/` and must point to the `.pub` file:

   ```nix
   dotfiles.identity = {
     name = "Example User";
     email = "user@example.com";
     signingKey = "~/.ssh/id_ed25519_signing.pub";
   };
   ```

   Leaving `signingKey` unset, or setting it to `null`, preserves unsigned Git
   and Jujutsu behavior.

4. Register the public key with GitHub as a dedicated **signing** key. This does
   not replace the host's SSH authentication key:

   ```sh
   gh ssh-key add ~/.ssh/id_ed25519_signing.pub \
     --type signing \
     --title "HOST commit signing"
   ```

5. From the personal wrapper repository, validate the key and activate the
   configuration. Replace `HOST` with the configuration name, or omit it if a
   default host has already been selected:

   ```sh
   just bootstrap-check HOST
   just switch HOST
   ```

   `bootstrap-check` validates the public key and proves that its matching
   private key is available through the agent. Home Manager repeats the
   public-key validation during activation and writes
   `~/.config/git/dotfiles_allowed_signers`, which Git and Jujutsu use for local
   verification. Missing, malformed, or non-Ed25519 keys fail closed.

6. Verify the active Git configuration and the next signed commit:

   ```sh
   git config --global --get gpg.format       # ssh
   git config --global --get user.signingkey  # ~/.ssh/id_ed25519_signing.pub
   git config --global --get commit.gpgsign   # true

   git log -1 --show-signature
   git verify-commit HEAD
   ```

Git commits are signed automatically. Jujutsu signs commits authored by the
configured identity during creation and rewrites, but does not sign
foreign-authored commits. Ordinary Git tags remain unsigned unless explicitly
signed.

## Recommended sequence

1. Establish the devshell contract and consolidate Poetry shells.
2. Extract common wrapper behavior from Just recipes.
3. Make Home Manager feature modules discoverable and composable.
4. Remove remaining shell/AWS/package duplication.

Each phase is independently reviewable and should leave the repository passing its applicable checks before the next phase starts.
