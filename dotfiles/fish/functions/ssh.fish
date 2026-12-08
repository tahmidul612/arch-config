function ssh --wraps ssh --description 'ssh, through kitten ssh for the hosts in $kitten_ssh_hosts'
    # kitten ssh copies kitty's terminfo and shell integration to the host. Used only for an
    # interactive login (no remote command) to a listed host, from a kitty window, so scripts,
    # pipes and `ssh host cmd` keep plain ssh. scp, rsync and git call the ssh binary, not this.
    # Hosts are per machine:  set -U kitten_ssh_hosts <HOST> ...
    if set -q kitten_ssh_hosts[1]; and set -q KITTY_WINDOW_ID; and isatty stdin; and isatty stdout; and command -q kitten
        set -l n (count $argv)
        set -l i 1
        set -l dest
        while test $i -le $n
            set -l a $argv[$i]
            if test "$a" = --
                set i (math $i + 1)
                test $i -le $n; and set dest $argv[$i]
                break
            else if string match -qr -- '^-[BbcDEeFIiJLlmOoPpQRSWw]$' $a # takes the next word as its value
                set i (math $i + 2)
            else if string match -q -- '-*' $a
                set i (math $i + 1)
            else
                set dest $a
                break
            end
        end
        # The destination must be the last word: anything after it is a remote command.
        if test -n "$dest"; and test $i -eq $n
            set -l host (string replace -r '^ssh://' '' -- $dest | string replace -r '^.*@' '' | string replace -r ':\d+$' '')
            if contains -- $host $kitten_ssh_hosts
                kitten ssh $argv
                return
            end
        end
    end
    command ssh $argv
end
