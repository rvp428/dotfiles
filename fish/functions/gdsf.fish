function gdsf
    set -l query ""
    if test (count $argv) -gt 0
        set query (string join " " -- $argv)
    end

    set -l files (command git diff --staged --name-only | fzf --multi --query "$query")
    if test (count $files) -eq 0
        return
    end

    command git diff --staged -- $files
end
