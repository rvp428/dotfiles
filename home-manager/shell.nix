{
  config,
  pkgs,
  ...
}: let
  nixFishPlugin = {
    name = "nix.fish";

    src = pkgs.fetchFromGitHub {
      owner = "kidonng";
      repo = "nix.fish";
      rev = "ad57d970841ae4a24521b5b1a68121cf385ba71e";
      sha256 = "13x3bfif906nszf4mgsqxfshnjcn6qm4qw1gv7nw89wi4cdp9i8q";
    };
  };
in {
  home.file = {
    ".config/fish" = {
      source = ../fish;
      recursive = true;
    };

    ".local/bin/tmux-workspace" = {
      source = ../scripts/tmux-workspace;
      executable = true;
    };

    ".local/bin/theme-reload" = {
      source = ../scripts/theme-reload;
      executable = true;
    };
  };

  programs = {
    fish = {
      enable = true;

      plugins = [
        nixFishPlugin
      ];
    };

    bash.enable = true;

    zsh = {
      enable = true;
      dotDir = "${config.xdg.configHome}/zsh";
      autosuggestion = {
        enable = true;
        highlight = "fg=blue,underline";
      };
      shellAliases = {
        ".." = "cd ..";
        "..." = "cd ../..";
        "...." = "cd ../../..";
        l = "eza";
        ll = "eza -l";
        la = "eza -la";
        lt = "eza --tree --level=2";
        k = "kubectl";
        tw = "tmux-workspace";

        ga = "git add";
        gaa = "git add --all";
        gc = "git commit";
        gca = "git commit --amend";
        gcm = "git commit -m";
        gcn = "git commit -n";
        gcp = "git cherry-pick";
        gb = "git branch";
        gbd = "git branch -d";
        gbr = "git branch -r";
        gd = "git diff";
        gds = "git diff --staged";
        gf = "git fetch";
        gl = "git log -n 10";
        glo = "git log --oneline --graph --decorate";
        gp = "git push";
        gpf = "git push --force-with-lease";
        gpu = "git push -u origin HEAD";
        gpr = "git pull --rebase";
        gra = "git rebase --abort";
        grc = "git rebase --continue";
        grom = "git rebase origin/main";
        gromi = "git rebase origin/main -i";
        gsh = "git show";
        gst = "git status";
        gsw = "git switch";
        gswc = "git switch -c";

        j = "jj";
        js = "jj status";
        jl = "jj log";
        jd = "jj diff";
        jsh = "jj show";
        jf = "jj git fetch";
        jp = "jj git push";
        jn = "jj new";
        je = "jj edit";
        jsq = "jj squash";

        d = "docker";
        db = "docker build .";
        dr = "docker run -it --rm";
        dps = "docker ps";
        dpsa = "docker ps -a";
        dimg = "docker images";
        drm = "docker rm";
        drmi = "docker rmi";
        dex = "docker exec -it";
        dlogs = "docker logs -f";
        dstop = "docker stop";
        dprune = "docker system prune -af";

        dc = "docker compose";
        dcu = "docker compose up -d";
        dcb = "docker compose build";
        dcd = "docker compose down";
        dcr = "docker compose run";
        dcl = "docker compose logs -f";
      };
      initContent = builtins.readFile ../zsh/init.zsh;
    };
  };

  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
  };

  programs.atuin = {
    enable = true;
    enableFishIntegration = true;
    enableZshIntegration = true;
  };

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;

    # nix-direnv 3.2.0 refreshes GC roots with a `flake-profile-*` glob while
    # also watching the generated `flake-profile-*.rc`. The glob touches the
    # .rc cache, so concurrent shells can repeatedly invalidate one another.
    # Keep refreshing the actual symlink roots without touching the watched
    # cache file. Re-check upstream releases and remove this once fixed there.
    stdlib = ''
      _nix_refresh_gcroots() {
        local layout_dir root
        layout_dir="$(direnv_layout_dir)"

        for root in \
          "$layout_dir"/flake-profile-* \
          "$layout_dir"/flake-inputs/* \
          "$layout_dir"/nix-profile-*; do
          if [[ -L "$root" ]]; then
            ${pkgs.coreutils}/bin/touch -h "$root"
          fi
        done
      }
    '';
  };
}
