// Interface motion for the workbench theme. Every animation here answers a reader action:
// a marker that follows you, feedback for a copy. Nothing plays on load, and with
// prefers-reduced-motion every move becomes an instant jump.
import { gsap } from 'gsap';

const EASE = 'expo.out';
const reduced = matchMedia('(prefers-reduced-motion: reduce)');
const dur = (s: number) => (reduced.matches ? 0 : s);

/** Box of `el` relative to `parent`, independent of scrolling. */
function boxIn(el: Element, parent: Element) {
	const a = el.getBoundingClientRect();
	const b = parent.getBoundingClientRect();
	return { x: a.left - b.left, y: a.top - b.top, w: a.width, h: a.height };
}

/* ---------- Sidebar: the current-page marker glides from the link you clicked ---------- */

const NAV_KEY = 'wb-nav-from';

function sidebarMarker() {
	const content = document.querySelector<HTMLElement>('#starlight__sidebar .sidebar-content');
	const current = content?.querySelector<HTMLAnchorElement>('a[aria-current="page"]');
	if (!content || !current) return;

	const marker = document.createElement('span');
	marker.className = 'nav-marker';
	marker.setAttribute('aria-hidden', 'true');
	content.prepend(marker);

	const place = (animateFrom?: { x: number; y: number; w: number; h: number }) => {
		const to = boxIn(current, content);
		if (animateFrom && !reduced.matches && content.offsetParent !== null) {
			gsap.fromTo(
				marker,
				{ x: animateFrom.x, y: animateFrom.y, width: animateFrom.w, height: animateFrom.h, autoAlpha: 1 },
				{ x: to.x, y: to.y, width: to.w, height: to.h, duration: 0.24, ease: EASE }
			);
		} else {
			gsap.set(marker, { x: to.x, y: to.y, width: to.w, height: to.h, autoAlpha: 1 });
		}
	};

	let from: { x: number; y: number; w: number; h: number } | undefined;
	try {
		from = JSON.parse(sessionStorage.getItem(NAV_KEY) ?? 'null') ?? undefined;
		sessionStorage.removeItem(NAV_KEY);
	} catch {}
	place(from);

	// Groups opening and closing move the current link: follow it without animation.
	new ResizeObserver(() => place()).observe(content);

	content.addEventListener('click', (e) => {
		const link = (e.target as Element).closest('a[href]');
		if (!link || link === current) return;
		try {
			sessionStorage.setItem(NAV_KEY, JSON.stringify(boxIn(current, content)));
		} catch {}
	});
}

/* ---------- Table of contents: the active bar slides with the section you are reading ---------- */

function tocMarker() {
	document.querySelectorAll<HTMLElement>('starlight-toc nav > ul').forEach((list) => {
		const marker = document.createElement('span');
		marker.className = 'toc-marker';
		marker.setAttribute('aria-hidden', 'true');
		list.prepend(marker);
		let first = true;

		const move = () => {
			const link = list.querySelector<HTMLElement>('a[aria-current="true"]');
			if (!link) return gsap.to(marker, { autoAlpha: 0, duration: dur(0.15) });
			const to = boxIn(link, list);
			gsap.to(marker, {
				y: to.y,
				height: to.h,
				autoAlpha: 1,
				duration: first ? 0 : dur(0.22),
				ease: EASE,
				overwrite: 'auto',
			});
			first = false;
		};
		new MutationObserver(move).observe(list, { subtree: true, attributeFilter: ['aria-current'] });
		new ResizeObserver(() => {
			first = true;
			move();
		}).observe(list);
		move();
	});
}

/* ---------- Tabs: the underline slides to the chosen tab ---------- */

function tabMarkers() {
	document.querySelectorAll<HTMLElement>('starlight-tabs [role="tablist"]').forEach((list) => {
		const marker = document.createElement('span');
		marker.className = 'tab-marker';
		marker.setAttribute('aria-hidden', 'true');
		list.append(marker);
		list.classList.add('has-marker');
		let first = true;

		const move = () => {
			const tab = list.querySelector<HTMLElement>('[role="tab"][aria-selected="true"]');
			if (!tab) return;
			const to = boxIn(tab, list);
			gsap.to(marker, {
				x: to.x,
				width: to.w,
				duration: first ? 0 : dur(0.2),
				ease: EASE,
				overwrite: 'auto',
			});
			first = false;
		};
		new MutationObserver(move).observe(list, { subtree: true, attributeFilter: ['aria-selected'] });
		new ResizeObserver(() => {
			first = true;
			move();
		}).observe(list);
		move();
	});
}

/* ---------- Copy: the frame outline flashes once and the icon turns into a check ---------- */

function copyFeedback() {
	document.addEventListener('click', (e) => {
		const btn = (e.target as Element).closest('.expressive-code .copy button');
		const frame = btn?.closest<HTMLElement>('.frame');
		if (!frame) return;
		frame.classList.add('is-copied');
		gsap.fromTo(frame, { '--flash': 1 }, { '--flash': 0, duration: dur(0.6), ease: 'power2.out', overwrite: true });
		window.setTimeout(() => frame.classList.remove('is-copied'), 1400);
	});
}

/* ---------- Margin notes: "why" notes sit in the right column beside their paragraph ---------- */

function marginNotes() {
	const notes = [...document.querySelectorAll<HTMLElement>('.sl-markdown-content .why-note')];
	const column = document.querySelector<HTMLElement>('.right-sidebar-container');
	const content = notes[0]?.closest<HTMLElement>('.sl-markdown-content');
	if (!notes.length || !column || !content) return;
	const wide = matchMedia('(min-width: 72rem)');
	const root = document.documentElement;

	const layout = () => {
		if (!wide.matches) {
			root.classList.remove('wb-margin');
			notes.forEach((n) => n.removeAttribute('style'));
			return;
		}
		root.classList.add('wb-margin');
		const toc = column.querySelector('.right-sidebar');
		const c = content.getBoundingClientRect();
		const col = column.getBoundingClientRect();
		const width = Math.min(col.width - 48, 272);
		let floor = toc ? toc.getBoundingClientRect().bottom - c.top + 32 : 0;
		for (const note of notes) {
			const anchor = note.previousElementSibling ?? note.parentElement!;
			const want = anchor.getBoundingClientRect().top - c.top;
			const top = Math.max(want, floor);
			note.style.left = `${col.left - c.left + 24}px`;
			note.style.top = `${top}px`;
			note.style.width = `${width}px`;
			floor = top + note.offsetHeight + 20;
		}
	};

	const ro = new ResizeObserver(() => layout());
	ro.observe(content);
	ro.observe(column);
	wide.addEventListener('change', layout);
	document.fonts?.ready.then(layout);
	layout();
}

function init() {
	sidebarMarker();
	tocMarker();
	tabMarkers();
	copyFeedback();
	marginNotes();
}

if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
else init();
