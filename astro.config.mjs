// @ts-check
import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';
import starlightLinksValidator from 'starlight-links-validator';
import { unified } from '@astrojs/markdown-remark';
import remarkBreaks from 'remark-breaks';
import { remarkCheck, remarkWhy } from './src/plugins/remark-workbench.mjs';

export default defineConfig({
	site: 'https://archconfig.tahmidul612.com',
	markdown: { processor: unified({ remarkPlugins: [remarkBreaks, remarkWhy, remarkCheck] }) },
	integrations: [
		starlight({
			title: 'archconfig',
			description: 'How one CachyOS desktop is set up: gaming, VMs, shell and tools, written down so it can be rebuilt.',
			favicon: '/favicon.png',
			social: [{ icon: 'github', label: 'GitHub', href: 'https://github.com/tahmidul612/arch-config' }],
			editLink: { baseUrl: 'https://github.com/tahmidul612/arch-config/edit/main/' },
			lastUpdated: true,
			// Lets CSS hand the sidebar highlight to the JS marker before first paint.
			head: [{ tag: 'script', content: "document.documentElement.classList.add('wb-js')" }],
			customCss: [
				'@fontsource/ibm-plex-sans/400.css',
				'@fontsource/ibm-plex-sans/400-italic.css',
				'@fontsource/ibm-plex-sans/500.css',
				'@fontsource/ibm-plex-sans/600.css',
				'@fontsource-variable/jetbrains-mono/wght.css',
				'./src/styles/custom.css',
			],
			components: {
				Header: './src/components/Header.astro',
				ThemeSelect: './src/components/ThemeSelect.astro',
				PageTitle: './src/components/PageTitle.astro',
				LastUpdated: './src/components/LastUpdated.astro',
			},
			plugins: [starlightLinksValidator()],
			sidebar: [
				{ label: 'background', link: '/background/' },
				{ label: 'cachyos', items: [{ autogenerate: { directory: 'cachyos' } }] },
				{ label: 'development-tools', items: [{ autogenerate: { directory: 'development-tools' } }] },
				{ label: 'gaming', items: [{ autogenerate: { directory: 'gaming' } }] },
				{ label: 'storage', items: [{ autogenerate: { directory: 'storage' } }] },
				{ label: 'utilities', items: [{ autogenerate: { directory: 'utilities' } }] },
			],
		}),
	],
});
