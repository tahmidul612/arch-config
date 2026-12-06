function fish_user_key_bindings
  fzf --fish | source
  bind \x7f backward-delete-char  # Normal Backspace deletes characters
  bind \b backward-kill-word      # Ctrl+Backspace deletes words

  bind \e\[3\;5~ kill-word  # Bind Ctrl+Delete to delete the next word
end
