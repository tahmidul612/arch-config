# SnapRAID report email

The HTML email the n8n "SnapRAID Summarizer" sends after each nightly run. It is the code of the workflow's `Code1` node. The guide is [`src/content/docs/storage/n8n-report.md`](../../../../src/content/docs/storage/n8n-report.md).

## Files

| File | What it is |
| --- | --- |
| `src/render-core.js` | `renderReport(data, parsed, memory) -> { subject, html }`, a pure function with no n8n globals. Edit this one. |
| `src/code1-node.js` | What goes into the n8n `Code1` node: a header comment, `render-core.js`, then the n8n wrapper that reads `$json.output`, the "Detect stopped run" node and workflow static data. Same text as `Code1` in [`../workflow.json`](../workflow.json). |
| `samples/samples.js` | Four runs to render: `stopped` and `july` (real runs, serials replaced), `good` and `stoppedLater` (made up). |
| `build.js` | `node build.js` writes `preview/<run>.html` and `preview/<run>.dark.html` (a forced-dark copy). `preview/` is git-ignored. |
| `package.json` | Marks this folder CommonJS; the repo root is an ES module. |

## Change the email

1. Edit `src/render-core.js`, then `node build.js` and open `preview/*.html` at phone and desktop widths, light and dark.
2. Rebuild `src/code1-node.js`: the first 4 comment lines, then `render-core.js`, then the wrapper (from the line `const data = $json.output;` to the end). Split at that line, never at a bare `}`: the CSS inside the HTML template has those too.
3. Paste `src/code1-node.js` into the `Code1` node, save, and publish the workflow.

## Design rules it follows

- Tables and inline styles carry the layout. `<style>` only adds the desktop widening (`@media (min-width:640px)`) and dark mode (`@media (prefers-color-scheme: dark)`), in two separate blocks: Gmail drops a whole block it can't parse, and the layout block must survive.
- With `<style>` stripped it falls back to the one-column phone layout in light colours.
- No web fonts, images or scripts. System font stack, tabular numbers.
- `color-scheme` and `supported-color-schemes` meta, so Apple Mail uses the dark styles instead of inverting.
- Overall disk failure risk is green below 25%, amber from 25%, red from 40%. This array's healthy baseline is about 17% (five drives at about 4% each); the LLM prompt in the workflow uses the same bands.
