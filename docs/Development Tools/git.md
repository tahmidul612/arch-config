# Git Setup

{%
  include-markdown "https://gist.githubusercontent.com/tahmidul612/c5d4773aaa1cfe8f078dd75a7e562cbf/raw/26d9300aa842d0486709234f5f228c9d7492e469/Git%2520Setup%2520(Linux).md"
  
  heading-offset=1
  rewrite-relative-urls=false
  start='<!--start-->'
  end='<!--end-->'
%}

## Verify signed commits

The config above signs every commit and tag with an SSH key, but git can't check those signatures until it knows which key belongs to which email. Without that, `git log --show-signature` fails with `gpg.ssh.allowedSignersFile needs to be configured` and every signature shows as unchecked (`%G?` prints `N`).

[`dotfiles/install-git-signers.sh`](https://github.com/tahmidul612/arch-config/blob/main/dotfiles/install-git-signers.sh) fixes this. It reads the public key from `user.signingkey` (the inline key or the `.pub` path), writes one line per email to `~/.config/git/allowed_signers` in the form `<email> namespaces="git" <public key>`, and points `gpg.ssh.allowedSignersFile` at that file. It covers the global `user.email` plus any extra emails you pass, such as the GitHub noreply address a repo commits under. Re-running it leaves existing lines alone, so you can add an email later.

```shell
./dotfiles/install-git-signers.sh --dry-run <EXTRA_EMAIL>   # preview
./dotfiles/install-git-signers.sh <EXTRA_EMAIL>             # e.g. <ID>+<USER>@users.noreply.github.com
```

Check it on a recent commit:

```shell
git log --show-signature -1     # Good "git" signature for <email> with ED25519 key SHA256:...
git log --format='%h %G? %GS' -5    # G = good signature
```

!!! note "Which email the output shows"
    If several emails share one key, git prints the first matching line of `allowed_signers`, not necessarily the commit's own email. The signature is still checked against the key, so `Good` is accurate.
