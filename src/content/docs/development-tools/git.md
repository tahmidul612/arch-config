---
title: "Git Setup"
description: "git and gh, SSH commit signing, and the global config"
sidebar:
  label: Git
---

## Install [git](https://git-scm.com/downloads) and [github cli](https://github.com/cli/cli)

```shell
sudo pacman -S git
sudo pacman -S github-cli
```

> Restart terminal after installation

## Login to github and config git

```shell
gh auth login
gh auth setup-git
```

## Setup vscode as default editor for git

```shell
git config --global core.editor "code --wait"
```

## Git config

```shell
git config --global --edit
```

> Paste at the end (replace signing key with github ssh signing public key path)
>
> Also sets default branch to `main`

```ini
[user]
 name = <username>
 email = <email>
 signingkey = <public_signing_key_path>
[gpg]
 format = ssh
[commit]
 gpgSign = true
[init]
 defaultBranch = main
```

## Enable openssh authentication agent

Install keychain if not installed already

```shell
sudo pacman -S keychain
```

## Add ssh signing private key to ssh-agent

Add keychain to fish shell configuration to load keys on shell start. (Lookup alternative setup for your shell)

```shell
mkdir -p ~/.config/fish/conf.d && micro ~/.config/fish/conf.d/keychain.fish
```

Copy-paste this configuration in keychain.fish

```fish
if status is-interactive
    # To add a key, set -Ua SSH_KEYS_TO_AUTOLOAD keypath
    # To remove a key, set -U --erase SSH_KEYS_TO_AUTOLOAD[index_of_key]
    keychain --eval $SSH_KEYS_TO_AUTOLOAD | source
end
```

Now, you can add your github keys to the SSH_KEYS_TO_AUTOLOAD environment variable.

```shell
set -Ua SSH_KEYS_TO_AUTOLOAD keypath
```

## Install [git-chglog](https://github.com/git-chglog/git-chglog)

> Git changelog generator (generate changelog from git *commits*)

```shell
paru git-chglog
```

> `git-chglog --init` in a git repository to generate a config file

## Install [git-crypt](https://github.com/AGWA/git-crypt)

> Encrypt files in git

```shell
paru git-crypt
```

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

:::note[Which email the output shows]
If several emails share one key, git prints the first matching line of `allowed_signers`, not necessarily the commit's own email. The signature is still checked against the key, so `Good` is accurate.
:::
