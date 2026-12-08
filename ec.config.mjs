// @ts-check
// Expressive Code settings for Starlight: the warm "workbench" code theme, terminal headers and prompts.
import { defineEcConfig } from '@astrojs/starlight/expressive-code';

/** @param {'dark'|'light'} type @param {Record<string,string>} c */
const theme = (type, c) => ({
	name: `workbench-${type}`,
	type,
	colors: {
		'editor.background': c.bg,
		'editor.foreground': c.fg,
		'titleBar.activeBackground': c.bg,
		'editorGroupHeader.tabsBackground': c.bg,
	},
	tokenColors: [
		{ scope: ['comment', 'punctuation.definition.comment'], settings: { foreground: c.comment, fontStyle: 'italic' } },
		{ scope: ['string', 'string.quoted', 'markup.inline.raw'], settings: { foreground: c.string } },
		{ scope: ['constant.numeric', 'constant.language', 'constant.character'], settings: { foreground: c.number } },
		{ scope: ['keyword', 'storage', 'keyword.operator.logical', 'support.function.builtin'], settings: { foreground: c.keyword } },
		{ scope: ['entity.name.function', 'support.function', 'entity.name.command'], settings: { foreground: c.fn } },
		{ scope: ['variable', 'variable.other', 'support.variable', 'entity.name.tag', 'entity.other.attribute-name'], settings: { foreground: c.variable } },
		{ scope: ['punctuation', 'keyword.operator'], settings: { foreground: c.punct } },
		{ scope: ['markup.inserted'], settings: { foreground: c.string } },
		{ scope: ['markup.deleted'], settings: { foreground: c.keyword } },
	],
});

const dark = theme('dark', {
	bg: '#121110', fg: '#ece6dc', comment: '#8a8275', string: '#b5cf9a', number: '#e6b87a',
	keyword: '#e8a04a', fn: '#f0dcb8', variable: '#c9b8e0', punct: '#a59d90',
});
const light = theme('light', {
	bg: '#fbf8f2', fg: '#24211d', comment: '#7a7166', string: '#3f6b2a', number: '#8a4b0c',
	keyword: '#a2580f', fn: '#4a3418', variable: '#5b4a85', punct: '#6b6357',
});

const SHELLS = new Set(['sh', 'bash', 'shell', 'zsh', 'fish', 'console', 'shellsession', 'powershell', 'ps1', 'pwsh']);

/** Blocks that came with their own title (a file name): no prompts there. */
const hadTitle = new WeakSet();

/** Puts the shell name in empty terminal headers and marks command lines so CSS can draw a prompt. */
function terminalPlugin() {
	return {
		name: 'workbench-terminal',
		hooks: {
			/** @param {any} ctx */
			postprocessRenderedLine: ({ codeBlock, line, lineIndex, renderData }) => {
				if (!SHELLS.has(codeBlock.language) || hadTitle.has(codeBlock)) return;
				const lines = codeBlock.getLines();
				if (lines.length > 12 || lines[0]?.text.startsWith('#!')) return;
				// Skip heredoc bodies, continuation lines, indented lines, comments and blanks.
				let inHeredoc = null;
				for (let i = 0; i < lineIndex; i++) {
					const t = lines[i].text;
					if (inHeredoc) { if (t.trim() === inHeredoc) inHeredoc = null; continue; }
					const m = t.match(/<<-?\s*['"]?(\w+)['"]?/);
					if (m) inHeredoc = m[1];
				}
				const prev = lineIndex > 0 ? lines[lineIndex - 1].text : '';
				const t = line.text;
				if (inHeredoc || /\\\s*$/.test(prev) || /^\s/.test(t) || /^\s*(#|$)/.test(t)) return;
				const ast = renderData.lineAst;
				const cls = ast.properties.className ?? [];
				ast.properties.className = [...(Array.isArray(cls) ? cls : [cls]), 'cmd'];
			},
			/** @param {any} ctx */
			preprocessCode: ({ codeBlock }) => {
				if (!SHELLS.has(codeBlock.language)) return;
				if (codeBlock.props.title) hadTitle.add(codeBlock);
				else codeBlock.props.title = codeBlock.language === 'console' ? 'shell' : codeBlock.language;
			},
		},
	};
}

export default defineEcConfig({
	themes: [dark, light],
	plugins: [terminalPlugin()],
	styleOverrides: {
		borderRadius: '6px',
		borderColor: 'var(--wb-rule)',
		codeFontFamily: 'var(--__sl-font-mono)',
		uiFontFamily: 'var(--__sl-font-mono)',
		codeFontSize: '0.875rem',
		codeLineHeight: '1.65',
		codePaddingBlock: '0.85rem',
		codePaddingInline: '1rem',
		frames: {
			frameBoxShadowCssValue: 'none',
			terminalTitlebarDotsOpacity: '0',
			terminalTitlebarBorderBottomColor: 'var(--wb-code-rule)',
			editorTabBarBorderBottomColor: 'var(--wb-code-rule)',
			editorActiveTabIndicatorTopColor: 'transparent',
			editorActiveTabIndicatorBottomColor: 'var(--wb-accent)',
			inlineButtonBorder: 'var(--wb-rule)',
			inlineButtonBackground: 'transparent',
			inlineButtonForeground: 'var(--wb-muted)',
			tooltipSuccessBackground: 'var(--wb-check-bg)',
			tooltipSuccessForeground: 'var(--wb-check-fg)',
		},
	},
});
