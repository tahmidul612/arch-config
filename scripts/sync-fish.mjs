// Regenerate the Fish page from the fish-config repo's README (runs before every build).
// <!-- TAB_START:Name --> ... <!-- TAB_END --> blocks become Starlight <Tabs>; blocks
// separated only by blank lines share one tab set. On a network error the committed
// page is kept, so offline builds still work.
import { writeFile } from 'node:fs/promises';

const SRC = 'https://raw.githubusercontent.com/tahmidul612/fish-config/refs/heads/main/README.md';
const OUT = new URL('../src/content/docs/development-tools/fish.mdx', import.meta.url);

// Escape text MDX would read as JSX or expressions; code spans and fences stay as they are.
function escapeLine(line) {
	return line
		.split(/(`+[^`]*`+)/)
		.map((seg, i) =>
			i % 2
				? seg
				: seg
						.replace(/\]\(<([^>\s]+)>\)/g, ']($1)')
						.replace(/(?<!\]\()<(https?:\/\/[^>\s]+)>/g, '[$1]($1)')
						.replace(/[{}]/g, (c) => '\\' + c)
						.replace(/<(?!\/?(kbd|details|summary|br|Tabs|TabItem)\b)/g, '&lt;'),
		)
		.join('');
}

function convert(md) {
	const lines = md.split('\n');
	const out = [];
	let fence = null;
	let dropFirstH1 = true;
	for (let i = 0; i < lines.length; i++) {
		const line = lines[i];
		const f = line.match(/^\s*(`{3,}|~{3,})/);
		if (fence) {
			out.push(line);
			if (f && line.trim() === f[1] && f[1][0] === fence[0]) fence = null;
			continue;
		}
		if (f) {
			fence = f[1];
			out.push(line);
			continue;
		}
		if (dropFirstH1 && /^# /.test(line)) {
			dropFirstH1 = false;
			continue;
		}
		const start = line.match(/^(\s*)<!--\s*TAB_START:(.+?)\s*-->\s*$/);
		if (start) {
			const indent = start[1];
			const tabs = [];
			let j = i;
			for (;;) {
				const name = lines[j].match(/TAB_START:(.+?)\s*-->/)[1].trim();
				const body = [];
				j++;
				while (j < lines.length && !/<!--\s*TAB_END\s*-->/.test(lines[j])) body.push(lines[j++]);
				// The README repeats the tab name as a heading inside each tab; the tab label replaces it.
				const first = body.findIndex((l) => l.trim());
				if (first >= 0 && new RegExp(`^\\s*#+\\s+${name}\\s*$`).test(body[first])) body.splice(first, 1);
				tabs.push({ name, body });
				let k = j + 1;
				while (k < lines.length && !lines[k].trim()) k++;
				if (k < lines.length && /<!--\s*TAB_START:/.test(lines[k])) {
					j = k;
					continue;
				}
				i = j;
				break;
			}
			out.push(`${indent}<Tabs syncKey="os">`);
			for (const t of tabs) {
				out.push(`${indent}<TabItem label="${t.name}">`, '');
				let inner = null;
				for (const b of t.body) {
					const bf = b.match(/^\s*(`{3,}|~{3,})/);
					if (inner) {
						if (bf && b.trim() === bf[1]) inner = null;
						out.push(b);
					} else if (bf) {
						inner = bf[1];
						out.push(b);
					} else out.push(escapeLine(b));
				}
				out.push('', `${indent}</TabItem>`);
			}
			out.push(`${indent}</Tabs>`);
			continue;
		}
		out.push(escapeLine(line.replace(/<!--.*?-->/g, '')));
	}
	return out.join('\n').replace(/\n{3,}/g, '\n\n').trim();
}

try {
	const res = await fetch(SRC, { signal: AbortSignal.timeout(15000) });
	if (!res.ok) throw new Error(`HTTP ${res.status}`);
	const body = convert(await res.text());
	await writeFile(
		OUT,
		`---\ntitle: Fish Shell Setup\ndescription: Fish shell install, fonts, plugins and prompt, synced from the fish-config repo at build time.\nsidebar:\n  label: Fish shell\n---\n\nimport { Tabs, TabItem } from '@astrojs/starlight/components';\n\n` +
			`:::note\nThis page is generated from the [fish-config README](https://github.com/tahmidul612/fish-config) on every build. Edit it there.\n:::\n\n${body}\n`,
	);
	console.log('sync-fish: updated', OUT.pathname);
} catch (err) {
	console.warn(`sync-fish: kept the committed page (${err.message})`);
}
