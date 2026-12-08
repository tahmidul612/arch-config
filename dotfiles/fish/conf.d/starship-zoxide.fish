# starship prompt and zoxide (`z`) for interactive shells, if installed.
# install-fish.sh skips this file where config.fish already initialises them (the laptop).
status is-interactive; or return
command -q starship; and starship init fish | source
command -q zoxide; and zoxide init fish | source
