# SSH commit signing

SSH signing is optional. If a wrapper sets `dotfiles.identity.signingKey`, make
a distinct passphrase-protected Ed25519 signing key on each host. Keep the
private key outside Nix and out of both repositories.

1. Create the host’s keypair at a conventional private location:

   ```sh
   ssh-keygen -t ed25519 \
     -f ~/.ssh/id_ed25519_signing \
     -C "user@example.test"
   ```

2. Load it into the SSH agent:

   ```sh
   # macOS
   ssh-add --apple-use-keychain ~/.ssh/id_ed25519_signing

   # Linux
   ssh-add ~/.ssh/id_ed25519_signing
   ```

   If no Linux agent is available, start one with `eval "$(ssh-agent -s)"`.

3. Set the public key in the wrapper’s identity configuration:

   ```nix
   identity = {
     name = "USER NAME";
     email = "user@example.test";
     signingKey = "~/.ssh/id_ed25519_signing.pub";
   };
   ```

   Leave `signingKey` unset or set it to `null` to keep Git and Jujutsu
   unsigned.

4. Register the public key with the appropriate Git hosting account as a
   signing key, not an authentication key:

   ```sh
   gh ssh-key add ~/.ssh/id_ed25519_signing.pub \
     --type signing \
     --title "HOST commit signing"
   ```

5. From the private wrapper, run `just bootstrap-check HOST` and
   `just switch HOST`. The check validates the public key and proves its
   private counterpart is available through the agent. Activation writes the
   allowed-signers file used by Git and Jujutsu for local verification.

6. Verify the active configuration and a signed commit:

   ```sh
   git config --global --get gpg.format
   git config --global --get user.signingkey
   git config --global --get commit.gpgsign
   git log -1 --show-signature
   git verify-commit HEAD
   ```

Git signs commits automatically. Jujutsu signs commits it authors during
creation and rewrites, but does not sign foreign-authored commits. Ordinary Git
tags remain unsigned unless explicitly signed.
