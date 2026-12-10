#!/usr/bin/env fish
# Point ~/Dropbox at ~/Tomlin Dropbox, then link every file and directory
# directly inside ~/Tomlin Dropbox/Bryan Tomlin/HomeSync into ~ under the same name.
#
# Dotfiles are included. "." and ".." are not.
# A destination that is already that symlink is left alone.
# Any other file, directory, or symlink already at that path in ~ is removed
# and replaced. A real directory is deleted, not moved aside.

function ds_die
    echo "dropbox-symlinks.fish: $argv" >&2
    exit 1
end

function ds_inside -a path root
    set -l n (string length -- $root)
    test (string sub --length $n -- $path) = "$root"
    and test (string sub --start (math $n + 1) --length 1 -- $path) = /
end

# Remove whatever is at dest, then symlink it to target.
function ds_place -a dest target
    set -l home (path normalize -- $HOME)
    set -l dest (path normalize -- $dest)
    set -l target (path normalize -- $target)
    set -l name (path basename -- $dest)

    if test "$name" = .; or test "$name" = ..; or test -z "$name"
        ds_die "refusing to replace $dest"
    end
    if test (path dirname -- $dest) != "$home"
        ds_die "refusing to replace $dest"
    end
    if test "$target" = "$dest"; or ds_inside $target $dest
        ds_die "$target would point inside $dest"
    end

    if test -L $dest
        set -l current (readlink -- $dest)
        if test "$current" = "$target"
            return 0
        end
        rm -f -- $dest
        or ds_die "could not remove $dest"
    else if test -d $dest
        rm -rf -- $dest
        or ds_die "could not remove $dest"
    else if test -e $dest
        rm -f -- $dest
        or ds_die "could not remove $dest"
    end

    ln -s -- $target $dest
    or ds_die "could not link $dest"
    echo "$dest -> $target"
end

set -l dropbox_src (path normalize -- "$HOME/Tomlin Dropbox")
if not test -d $dropbox_src
    ds_die "$dropbox_src does not exist"
end

ds_place $HOME/Dropbox $dropbox_src

set -l homesync (path normalize -- "$HOME/Tomlin Dropbox/Bryan Tomlin/HomeSync")
if not test -d $homesync
    ds_die "$homesync does not exist"
end

for entry in $homesync/{*,.*}
    if not test -e $entry; and not test -L $entry
        continue
    end
    set -l name (path basename -- $entry)
    if test "$name" = .; or test "$name" = ..
        continue
    end
    ds_place $HOME/$name $homesync/$name
end
