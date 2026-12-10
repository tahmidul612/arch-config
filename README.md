# Arch Linux (CachyOS) Setup

This repo holds the source of my Arch Linux setup guide, published at <https://archconfig.tahmidul612.com>. The site is built with [Astro Starlight](https://starlight.astro.build); pages live in `src/content/docs/`.

## Site setup

Needs Node 22.12 or newer (`.node-version` pins the version Cloudflare Pages uses).

- Install the dependencies from `package-lock.json`

    ```shell
    npm ci
    ```

- Serve the site locally at <http://localhost:4321>, reloading on save

    ```shell
    npm run dev
    ```

- Build the static site into `dist/` (also checks every internal link and anchor)

    ```shell
    npm run build
    ```

## Dotfiles

`dotfiles/` holds config shared between machines that the site documents, installed with a script per tool:

- `dotfiles/install-tmux.sh` installs the tmux setup ([docs](src/content/docs/utilities/tmux.md)). The canonical copy lives in shitblade-rice, the private dotfiles repo for my old laptop shitblade; copy changes here so other hosts get them. Per-machine settings go in an untracked `~/.config/tmux/local.conf`.
- `dotfiles/install-git-signers.sh` sets up git's SSH allowed-signers file so signed commits verify ([docs](src/content/docs/development-tools/git.md#verify-signed-commits)).
