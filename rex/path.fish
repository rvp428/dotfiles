# REX_BIN_DIR belongs to the enclosing Rex installation, not home.sessionPath.
if set -q REX_BIN_DIR; and test -n "$REX_BIN_DIR"
    set --local rex_path "$REX_BIN_DIR"
    for directory in $PATH
        if test "$directory" != "$REX_BIN_DIR"
            set --append rex_path "$directory"
        end
    end
    set --global --export PATH $rex_path
end
