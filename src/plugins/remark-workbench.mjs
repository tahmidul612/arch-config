// Remark plugins for the "workbench" page furniture.
import { visit } from 'unist-util-visit';

const el = (tagName, className, children, extra = {}) => ({
	type: 'workbenchElement',
	data: { hName: tagName, hProperties: { className, ...extra } },
	children,
});

/**
 * `:::why[label]` ... `:::` becomes a margin note: a right-column aside on wide screens,
 * an inline aside after its paragraph everywhere else.
 */
export function remarkWhy() {
	return (tree) => {
		visit(tree, 'containerDirective', (node) => {
			if (node.name !== 'why') return;
			let label = '';
			const first = node.children[0];
			if (first?.type === 'paragraph' && first.data?.directiveLabel) {
				label = first.children.map((c) => ('value' in c ? c.value : '')).join('');
				node.children.shift();
			}
			const children = node.children.flatMap((c) => (c.type === 'paragraph' ? c.children : [c]));
			node.data = {
				hName: 'aside',
				hProperties: { className: ['why-note'], ariaLabel: label ? `Why: ${label}` : 'Why' },
			};
			node.children = [
				el('span', ['why-label'], [{ type: 'text', value: label ? `why · ${label}` : 'why' }]),
				el('span', ['why-body'], children),
			];
		});
	};
}

/** A paragraph starting with "Check:" or "Check it:" gets a CHECK badge and its own style. */
export function remarkCheck() {
	return (tree) => {
		visit(tree, 'paragraph', (node) => {
			const first = node.children[0];
			if (first?.type !== 'text') return;
			const m = first.value.match(/^Check(?: it)?:\s*/);
			if (!m) return;
			first.value = first.value.slice(m[0].length);
			if (first.value) first.value = first.value[0].toUpperCase() + first.value.slice(1);
			node.data = { ...node.data, hProperties: { className: ['check-line'] } };
			node.children = [
				el('span', ['check-badge'], [{ type: 'text', value: 'check' }]),
				el('span', ['check-text'], node.children),
			];
		});
	};
}
