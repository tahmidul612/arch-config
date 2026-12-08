// Last real edit of a docs page, from git. Renames (like the MkDocs to Astro move) don't count,
// so a moved page keeps the date of its last content change.
import { execFileSync } from 'node:child_process';
import { statSync } from 'node:fs';

const cache = new Map<string, string | undefined>();

const git = (...args: string[]) => {
	try {
		return execFileSync('git', args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim();
	} catch {
		return '';
	}
};

/** YYYY-MM-DD of the last commit that added or modified the file; mtime if it has no history yet. */
export function lastEdited(filePath: string): string | undefined {
	if (cache.has(filePath)) return cache.get(filePath);
	let date = git('log', '-1', '--follow', '--diff-filter=AM', '--format=%cs', '--', filePath) || undefined;
	if (!date) {
		try {
			date = statSync(filePath).mtime.toISOString().slice(0, 10);
		} catch {
			date = undefined;
		}
	}
	cache.set(filePath, date);
	return date;
}

/** YYYY-MM of the first commit under the docs folder (old and new location). */
export function firstCommitMonth(): string | undefined {
	const out = git('log', '--reverse', '--format=%cs', '--', 'docs', 'src/content/docs');
	return out.split('\n')[0]?.slice(0, 7) || undefined;
}
