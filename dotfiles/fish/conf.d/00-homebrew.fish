# macOS: put Homebrew on PATH. fish reads /etc/paths itself, but Homebrew isn't listed there,
# so without this nothing installed with brew (starship, eza, tmux...) is found.
# Named 00- so it runs before the other conf.d files that check for those commands.
test (uname) = Darwin; or return
for __brew in /opt/homebrew/bin/brew /usr/local/bin/brew
    if test -x $__brew
        $__brew shellenv fish | source
        break
    end
end
set -e __brew
