# When the working directory is the target of a symlink that lives directly
# in $HOME, keep $PWD on that symlink. The deepest target wins, so ~/Work is
# used inside Work even though ~/Dropbox covers that tree too. prompt_pwd
# then shows the symlink.
if status is-interactive
    function __pwd_via_home_symlink --on-variable PWD --description 'Prefer symlinks in $HOME for the working directory'
        if set -q __pwd_via_home_symlink_guard
            return
        end

        set -l physical (builtin realpath -- $PWD 2>/dev/null)
        or return
        set physical (string trim --right --chars=/ -- $physical)
        if test "$physical" = /
            return
        end

        set -l best_dest ""
        set -l best_len 0
        set -l best_dlen 0

        for entry in $HOME/* $HOME/.*
            if not test -L "$entry"
                continue
            end
            set -l target (builtin realpath -- $entry 2>/dev/null)
            or continue
            set target (string trim --right --chars=/ -- $target)
            if test -z "$target"; or test "$target" = /; or not test -d "$target"
                continue
            end

            set -l tlen (string length -- $target)
            set -l plen (string length -- $physical)
            if test $plen -lt $tlen
                continue
            end
            if test (string sub --length $tlen -- $physical) != "$target"
                continue
            end
            if test $plen -gt $tlen
                if test (string sub --start (math $tlen + 1) --length 1 -- $physical) != /
                    continue
                end
            end

            set -l extra (string sub --start (math $tlen + 1) -- $physical)
            set -l dest "$entry$extra"
            set -l dlen (string length -- $dest)
            if test $tlen -gt $best_len
                set best_len $tlen
                set best_dlen $dlen
                set best_dest $dest
            else if test $tlen -eq $best_len; and test $dlen -lt $best_dlen
                set best_len $tlen
                set best_dlen $dlen
                set best_dest $dest
            end
        end

        if test -z "$best_dest"; or test "$best_dest" = "$PWD"
            return
        end

        set -g __pwd_via_home_symlink_guard 1
        builtin cd -- $best_dest
        set -e __pwd_via_home_symlink_guard
    end

    __pwd_via_home_symlink
end
