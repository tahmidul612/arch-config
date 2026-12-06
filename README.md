# Arch Linux (CachyOS) Setup

This repo hosts the mkdocs source files for my arch linux setup guide site, published at <https://archconfig.tahmidul612.com>.

## MkDocs Setup

Dependencies are managed with [uv](https://docs.astral.sh/uv/). Install it first, then:

- Create the virtual environment and install everything from `uv.lock`

    ```shell
    uv sync
    ```

- Serve the site locally at <http://localhost:8000>

    ```shell
    uv run mkdocs serve
    ```

- Build the static site into `site/`

    ```shell
    uv run mkdocs build
    ```

To add a dependency, use `uv add <package>` so `pyproject.toml` and `uv.lock` stay in sync.

## Dotfiles

`dotfiles/` holds config shared between machines that the site documents, installed with a script per tool:

- `dotfiles/install-tmux.sh` installs the tmux setup ([docs](docs/Utilities/tmux.md)). The canonical copy lives in my private laptop dotfiles repo; copy changes here so other hosts get them. Per-machine settings go in an untracked `~/.config/tmux/local.conf`.
- `dotfiles/install-git-signers.sh` sets up git's SSH allowed-signers file so signed commits verify ([docs](docs/Development%20Tools/git.md#verify-signed-commits)).
