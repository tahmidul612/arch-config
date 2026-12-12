// Renders every sample in samples/samples.js to preview/<name>.html and preview/<name>.dark.html
// Usage: node build.js   (from this folder)
const fs = require('fs');
const path = require('path');
const core = fs.readFileSync(path.join(__dirname, 'src/render-core.js'), 'utf8');
const renderReport = new Function(core + '\nreturn renderReport;')();
const S = require('./samples/samples.js');
const out = path.join(__dirname, 'preview');
fs.mkdirSync(out, { recursive: true });
for (const [k, v] of Object.entries(S)) {
  const r = renderReport(v.data, v.parsed, v.memory);
  fs.writeFileSync(`${out}/${k}.html`, r.html);
  // forced-dark copy for previewing without switching the OS theme
  fs.writeFileSync(`${out}/${k}.dark.html`, r.html.replace('@media (prefers-color-scheme: dark)', '@media all'));
  console.log(k.padEnd(14), '|', r.subject);
}
