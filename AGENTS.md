# Agent Instructions

Astro Starlight source for a public Arch Linux / CachyOS setup guide, plus the scripts and dotfiles it documents. Published at <https://archconfig.tahmidul612.com> by Cloudflare Pages from `main`.

## Package Manager

- Use **npm**: `npm ci`, and `npm install <pkg>@<exact version>` so `package-lock.json` stays in sync.

## Commands

| Task | Command |
| --- | --- |
| Preview with reload | `npm run dev` (<http://localhost:4321>) |
| Everything, before a merge | `scripts/check` |
| Check the site | `npm run build` (fails on any broken internal link or anchor) |
| Shell scripts | `uvx --from shellcheck-py shellcheck path/to/script.sh` |
| Python scripts | `python -I -m py_compile path/to/script.py` |

## Runbooks

| Need | File |
| --- | --- |
| Game streaming: Punktfunk host, low fps, VRAM, pairing a device | `src/content/docs/gaming/punktfunk.md` ("Tune a game to 60 fps"; tools in `tools/punktfunk/`) |
| SnapRAID: sync stopped ("NOT fully synced"), disk SMART checks, the n8n report email | `src/content/docs/storage/snapraid-maintenance.md` ("A sync that didn't finish"), `storage/n8n-report.md`; tools in `tools/snapraid/` |
| Travel drive: Ventoy boot menu, encrypted APFS volume, work VMs, the `StartHere.html` guide | `src/content/docs/storage/travel-drive.md`, `storage/travel-drive-vms.md`; tools in `tools/travel-drive/` |

## Docs Conventions

- Pages live in `src/content/docs/<group>/`; each folder's `index.md` is its Overview page (`sidebar: {label: Overview, order: 0}`).
- Subfolders appear in the sidebar automatically under their folder name (`gaming/Windows VM/`); a new top-level folder needs an entry in `sidebar` in `astro.config.mjs` and in `GROUPS` in `src/components/Home.astro`.
- Every page starts with frontmatter `title:`; the body has no `# H1`.
- Asides: `:::note[Title]` ... `:::` (`note`, `tip`, `caution`, `danger`).
- Tabs need a `.mdx` page importing `Tabs, TabItem` from `@astrojs/starlight/components`; in `.mdx`, escape `{`, `}` and `<` outside code.
- Keys: `<kbd>Ctrl</kbd>+<kbd>C</kbd>`.
- Margin note (the reason behind a choice): `:::why[short label]` ... `:::` right after its paragraph; right column on wide screens, inline on phones.
- A paragraph starting `Check:` renders as a CHECK line; numbered top-level lists render as `01`, `02` steps.
- Frontmatter: `description:` is the one-liner on the home page index; optional `meta:` is the mono "tested on" line under the title.
- Page dates come from git; after a bulk move or reformat of pages, add its full hash to `.git-blame-ignore-revs` so dates skip it.
- Theme and motion: tokens in `src/styles/custom.css`, overrides in `src/components/`, GSAP in `src/scripts/motion.ts`, code blocks in `ec.config.mjs`; design context in `PRODUCT.md`.
- Link other pages by site path with a trailing slash: `/gaming/windows-vm/display/#looking-glass`.
- Single newlines are line breaks (`remark-breaks`): write each paragraph as one line.
- `development-tools/fish.mdx` is generated from the fish-config README by `scripts/sync-fish.mjs` on every build: edit it there.
- Link repo files with GitHub blob URLs (`https://github.com/tahmidul612/arch-config/blob/main/...`); style reference: `src/content/docs/utilities/tmux.md`.
- Each setup step gives what it does, why, the command, and how to check it.

## tools/ Convention

- One folder per tool (`tools/<name>/`) with a `README.md` table: file, installs to, setup, status.
- Ship generators for keys, certificates and passwords; the files themselves stay out of the repo.
- Machine-specific values become placeholders (`<USER>`, `<HOST>`) or come from `$SUDO_USER`, `$XDG_RUNTIME_DIR` and env variables.

## Privacy (public site)

- Committed text is public: use placeholders for real names, emails, account and host names, public or LAN IPs (libvirt's `192.168.122.0/24` is fine), MACs, serials, UUIDs, Windows SIDs and home paths.
- Describe private projects and services as a pattern, unnamed.
- Grep staged files for these before every commit.

## Git

- Conventional commits: `type(scope): summary`, e.g. `docs(gaming): ...`, `feat(resmon): ...`.
- Before merging, run `scripts/check` on the branch, up to date with `main`. Put new checks there or in `.pre-commit-config.yaml`, not in GitHub Actions. `pre-commit install` runs the quick ones on commit and push.
- Stage explicit paths; other sessions may share the working tree.
- AI commits MUST end with the agent's `Co-Authored-By:` attribution line (and session link if one is provided).
