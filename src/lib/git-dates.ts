// Page dates from git history, with no dates kept by hand.
// A page's date is its last commit, skipping the bulk commits listed in .git-blame-ignore-revs
// (moves and reformatting). When such a commit re-added a page under a new path, the history
// continues at the old path, matched by name (docs/Gaming/Windows VM/README.md -> gaming/windows-vm).
import { execFileSync } from 'node:child_process';
import { readFileSync, statSync } from 'node:fs';

const git = (...args: string[]) => {
	try {
		return execFileSync('git', args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], maxBuffer: 16 << 20 });
	} catch {
		return '';
	}
};

const ignored = new Set(
	(() => {
		try {
			return readFileSync('.git-blame-ignore-revs', 'utf8');
		} catch {
			return '';
		}
	})()
		.split('\n')
		.map((l) => l.trim())
		.filter((l) => /^[0-9a-f]{40}$/.test(l))
);

interface Entry {
	hash: string;
	date: string;
	status: string;
	path: string;
}

/** Commits touching `path` up to `rev`, newest first, following renames. */
function history(path: string, rev = 'HEAD'): Entry[] {
	const out = git('log', rev, '--follow', '-M30%', '--format=%x00%H %cs', '--name-status', '--', path);
	return out
		.split('\0')
		.filter(Boolean)
		.map((chunk) => {
			const [head, ...rest] = chunk.trim().split('\n');
			const [hash, date] = head.split(' ');
			const change = rest.find(Boolean)?.split('\t') ?? [];
			return { hash, date, status: change[0]?.[0] ?? '', path: change.at(-1) ?? path };
		});
}

/** "src/content/docs/gaming/Windows VM/index.mdx" and "docs/Gaming/Windows VM/README.md" both give "gaming/windows-vm". */
const pageKey = (path: string) =>
	path
		.replace(/^(src\/content\/)?docs\//, '')
		.replace(/\.mdx?$/, '')
		.replace(/(^|\/)(README|index)$/i, '')
		.toLowerCase()
		.replace(/\s+/g, '-');

/** The path a page had before `hash` re-added it, if that commit deleted a file with the same page name. */
function oldPathBefore(hash: string, newPath: string): string | undefined {
	const key = pageKey(newPath);
	return git('show', '--format=', '--name-status', '--no-renames', hash)
		.split('\n')
		.map((l) => l.split('\t'))
		.find(([status, p]) => status === 'D' && p && /\.mdx?$/.test(p) && pageKey(p) === key)?.[1];
}

const cache = new Map<string, string | undefined>();

/** YYYY-MM-DD of the last real edit to a page. */
export function lastEdited(filePath: string): string | undefined {
	if (cache.has(filePath)) return cache.get(filePath);
	let date: string | undefined;
	let path = filePath;
	let rev = 'HEAD';
	let firstSeen: string | undefined;
	for (let hops = 0; hops < 5 && !date; hops++) {
		const entries = history(path, rev);
		if (!entries.length) break;
		firstSeen ??= entries[0].date;
		date = entries.find((e) => !ignored.has(e.hash))?.date;
		const oldest = entries.at(-1)!;
		if (date || oldest.status !== 'A' || !ignored.has(oldest.hash)) break;
		const old = oldPathBefore(oldest.hash, oldest.path);
		if (!old) break;
		path = old;
		rev = `${oldest.hash}^`;
	}
	// Only bulk commits touched it (a page born in one), or no history yet (uncommitted).
	date ??= firstSeen;
	if (!date) {
		try {
			date = statSync(filePath).mtime.toISOString().slice(0, 10);
		} catch {}
	}
	cache.set(filePath, date);
	return date;
}

/** YYYY-MM of the first commit under the docs folder (old and new location). */
export function firstCommitMonth(): string | undefined {
	const out = git('log', '--reverse', '--format=%cs', '--', 'docs', 'src/content/docs').trim();
	return out.split('\n')[0]?.slice(0, 7) || undefined;
}
