// Page dates come from git history. CI checkouts can be shallow, so fetch the rest first.
import { execFileSync } from 'node:child_process';

const run = (...args) => execFileSync('git', args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
try {
	if (run('rev-parse', '--is-shallow-repository') === 'true') {
		run('fetch', '--unshallow', '--quiet');
		console.log('[unshallow] fetched full git history for page dates');
	}
} catch (e) {
	console.warn(`[unshallow] could not fetch full history, page dates may be off: ${e.message.split('\n')[0]}`);
}
