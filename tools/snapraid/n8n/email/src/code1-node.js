// n8n "Code1" node (Run Once for Each Item): renders the SnapRAID report email.
// Mobile first, widens on desktop; light and dark mode for Apple Mail; degrades to one column in Gmail.
// Remembers the last complete sync and the last SMART snapshot in workflow static data,
// so a stopped run can say how stale parity is. Static data only saves on production (webhook) runs.
// SnapRAID report email renderer (core). Pure function: no n8n globals.
// data   = Basic LLM Chain output ($json.output)
// parsed = "Detect stopped run" output (parser fields + stopped/stop_reason)
// memory = { lastSync, lastSmart } remembered from earlier runs (may be empty)
function renderReport(data, parsed, memory) {
  data = data || {};
  parsed = parsed || {};
  memory = memory || {};

  const esc = (s) => String(s ?? '')
    .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
  const n = (v) => (typeof v === 'number' && isFinite(v)) ? v : null;
  const fmtInt = (v) => n(v) === null ? '–' : Math.round(v).toLocaleString('en-US');

  // "Thu 23 Jul 2026 04:00:00 AM EDT" -> "Thu 23 Jul, 4:00 AM" (or "23 Jul, 4:00 AM" with noWeekday)
  function shortTime(raw, noWeekday) {
    if (!raw) return null;
    const m = String(raw).match(/^(\w{3})\w*,?\s+(\d{1,2})\s+(\w{3})\w*\s+\d{4},?\s+(\d{1,2}):(\d{2})(?::\d{2})?\s*(AM|PM)?/i);
    if (!m) return String(raw);
    return `${noWeekday ? '' : m[1] + ' '}${Number(m[2])} ${m[3]}, ${Number(m[4])}:${m[5]}${m[6] ? ' ' + m[6].toUpperCase() : ''}`;
  }
  // calendar day of "Thu 23 Jul 2026 ..." as UTC ms, for whole-day differences
  function dayStamp(raw) {
    const m = String(raw || '').match(/(\d{1,2})\s+([A-Za-z]{3})[A-Za-z]*,?\s+(\d{4})/);
    if (!m) return null;
    const mi = 'jan feb mar apr may jun jul aug sep oct nov dec'.split(' ').indexOf(m[2].toLowerCase());
    return mi < 0 ? null : Date.UTC(Number(m[3]), mi, Number(m[1]));
  }
  // "1hrs 31min 18sec" -> "1 h 31 min"
  function shortDuration(raw) {
    if (!raw || /n\/?a/i.test(raw)) return null;
    const h = (raw.match(/(\d+)\s*h/i) || [])[1];
    const m = (raw.match(/(\d+)\s*m/i) || [])[1];
    const s = (raw.match(/(\d+)\s*s/i) || [])[1];
    const parts = [];
    if (h && Number(h)) parts.push(`${Number(h)} h`);
    if (m && Number(m)) parts.push(`${Number(m)} min`);
    if (!parts.length && s) parts.push(`${Number(s)} s`);
    return parts.join(' ') || String(raw);
  }
  const years = (days) => n(days) === null ? '–' : (days >= 365 ? `${(days / 365).toFixed(1)} yr` : `${days} d`);

  const stopped = parsed.stopped === true;
  const syncSkipped = !stopped && parsed.job_statuses && parsed.job_statuses.sync && parsed.job_statuses.sync.skipped;
  const disks = Array.isArray(data.disk_health) ? data.disk_health : [];
  const problems = Array.isArray(data.major_problems) ? data.major_problems : [];
  const warnings = Array.isArray(data.warnings) ? data.warnings : [];
  const failAll = n(data.fail_probability_overall ?? parsed.fail_probability_overall);
  const diskFail = disks.some(d => d.judgment === 'fail');
  const diskWarn = disks.some(d => d.judgment === 'warn');

  // Overall risk bands, kept in step with the LLM prompt: about 17% is this array's
  // healthy baseline (five drives at ~4% each); warn from 25%, alarm from 40%.
  const RISK_WARN = 25, RISK_STOP = 40;

  // whole days between the last complete sync and this run, when both are known
  const syncAgeDays = (() => {
    const a = dayStamp(memory.lastSync), b = dayStamp(parsed.start_time);
    return a === null || b === null ? null : Math.round((b - a) / 864e5);
  })();

  // ---------- verdict ----------
  let tone, verdict, lede;
  const started = shortTime(parsed.start_time) || data.period || 'Time unknown';
  if (stopped) {
    tone = 'stop';
    verdict = 'Stopped before syncing';
    lede = 'Parity wasn’t updated, and no scrub or SMART check ran.'
      + (syncAgeDays >= 1 ? ` The last complete sync was ${syncAgeDays} day${syncAgeDays === 1 ? '' : 's'} ago.` : '');
  } else if (syncSkipped) {
    tone = 'warn';
    verdict = 'Sync skipped';
    lede = data.summary || 'The script held back the sync. Check the warnings below.';
  } else if (problems.length || diskFail) {
    tone = 'stop';
    verdict = 'Synced, but something needs a look';
    lede = data.summary || '';
  } else if (warnings.length || diskWarn || (failAll !== null && failAll >= RISK_WARN)) {
    tone = 'warn';
    verdict = 'Synced with warnings';
    lede = data.summary || '';
  } else {
    tone = 'ok';
    verdict = 'All synced';
    lede = data.summary || '';
  }

  const C = { // light palette; dark overrides live in <style>
    canvas: '#EDF0F2', surface: '#FFFFFF', ink: '#172026', muted: '#5F6B75', line: '#D9DFE4',
    ok: '#17734A', warn: '#9A5B00', stop: '#C42B2B',
    stopTint: '#FBECEB', warnTint: '#FBF2E3',
    slab: '#1C252C', slabInk: '#DCE3E8', slabMuted: '#8D9AA5', slabLine: '#2C3740',
    ledOk: '#3DD68C', ledWarn: '#FFB224', ledFail: '#FF5A5F', ledOff: '#4A5660',
  };
  const toneColor = { ok: C.ok, warn: C.warn, stop: C.stop }[tone];
  const font = "-apple-system,BlinkMacSystemFont,'SF Pro Text','Segoe UI',Roboto,Helvetica,Arial,sans-serif";
  const mono = "ui-monospace,'SF Mono',SFMono-Regular,Menlo,Consolas,monospace";

  const subject = stopped
    ? `SnapRAID STOPPED: no sync or scrub ran (${parsed.start_time || 'time unknown'})`
    : (data.subject || `SnapRAID report, ${started}`);

  // inbox preview text
  const preheader = stopped
    ? `${verdict}. ${parsed.stop_reason || ''}`
    : `${verdict}.${failAll !== null ? ` Disk failure risk this year: ${failAll}%.` : ''}`;

  // ---------- drive bays ----------
  const ledColor = (j) => j === 'fail' ? C.ledFail : j === 'warn' ? C.ledWarn : j === 'ok' ? C.ledOk : C.ledOff;
  const judgmentWord = (j) => j === 'fail' ? 'Failing' : j === 'warn' ? 'Watch' : j === 'ok' ? 'Healthy' : 'Not checked';

  function metric(label, value, color) {
    return `<div class="bay-m" style="display:inline-block;vertical-align:top;width:25%;padding:0 0 2px 0;">
      <div class="num" style="font-family:${font};font-size:17px;line-height:22px;font-weight:600;color:${color || C.slabInk};font-variant-numeric:tabular-nums;">${value}</div>
      <div style="font-family:${font};font-size:12px;line-height:16px;color:${C.slabMuted};">${label}</div>
    </div>`;
  }

  function bayRow(d, i, dim) {
    const j = dim ? 'off' : d.judgment;
    const led = ledColor(j);
    const errs = n(d.error_count);
    const fp = n(d.fail_probability);
    const temp = n(d.temp_c);
    return `<tr><td style="padding:${i ? '14px' : '4px'} 0 14px 0;${i ? `border-top:1px solid ${C.slabLine};` : ''}">
      <div style="font-size:0;">
        <div class="bay-id" style="display:inline-block;vertical-align:top;width:100%;padding-bottom:10px;">
          <table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr>
            <td style="vertical-align:top;padding:5px 12px 0 0;">
              <div style="width:10px;height:10px;border-radius:5px;background:${led};box-shadow:0 0 6px ${dim ? 'transparent' : led};font-size:0;line-height:0;">&nbsp;</div>
            </td>
            <td style="vertical-align:top;">
              <div style="font-family:${font};font-size:16px;line-height:20px;font-weight:600;color:${C.slabInk};">${esc(d.disk)} <span style="font-weight:400;color:${dim ? C.slabMuted : led};">${dim ? `${judgmentWord(d.judgment)} last time` : judgmentWord(j)}</span></div>
              <div style="font-family:${mono};font-size:12px;line-height:17px;color:${C.slabMuted};">${esc(d.device)}&nbsp;&nbsp;${esc(d.model_or_serial)}</div>
            </td>
          </tr></table>
        </div><!--
     --><div class="bay-ms" style="display:inline-block;vertical-align:top;width:100%;padding-left:22px;box-sizing:border-box;">
          ${metric('temp', temp === null ? '–' : `${temp}°C`, temp !== null && temp >= 45 && !dim ? C.ledWarn : null)}${metric('errors', fmtInt(errs), errs && !dim ? C.ledFail : null)}${metric('fail risk', fp === null ? '–' : `${fp}%`, fp !== null && fp >= 10 && !dim ? C.ledWarn : null)}${metric('powered on', years(n(d.power_on_days)))}
        </div>
        ${d.comment && !dim && j !== 'ok' ? `<div style="font-family:${font};font-size:13px;line-height:19px;color:${C.slabMuted};padding:8px 0 0 22px;">${esc(d.comment)}</div>` : ''}
      </div>
    </td></tr>`;
  }

  let bays;
  let bayCaption;
  if (disks.length) {
    bayCaption = 'Disks, checked this run';
    bays = disks.map((d, i) => bayRow(d, i, false)).join('');
  } else if (memory.lastSmart && Array.isArray(memory.lastSmart.disks) && memory.lastSmart.disks.length) {
    bayCaption = `Disks were not checked this run. Last check: ${esc(shortTime(memory.lastSmart.at) || memory.lastSmart.at)}`;
    bays = memory.lastSmart.disks.map((d, i) => bayRow(d, i, true)).join('');
  }
  // no SMART data at all: a plain line, not an empty dark slab
  const baysHtml = bays
    ? `<tr><td class="px" style="padding:4px 12px 26px 12px;">
      <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" class="slab" style="background:${C.slab};border-radius:14px;">
        <tr><td style="padding:16px 18px 6px 18px;">
          <div style="font-family:${font};font-size:13px;line-height:18px;color:${C.slabMuted};padding-bottom:12px;">${bayCaption}</div>
          <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">${bays}</table>
        </td></tr>
      </table>
    </td></tr>`
    : `<tr><td class="px muted" style="padding:2px 20px 24px 20px;font-family:${font};font-size:14px;line-height:21px;color:${C.muted};">Disks were not checked this run, and there’s no earlier SMART check on record yet.</td></tr>`;

  // ---------- facts ----------
  // facts drop the weekday (the header line has it) so dates fit the half-width phone column
  const staleSync = (stopped || syncSkipped) && !!memory.lastSync;
  const lastSync = stopped || syncSkipped
    ? (memory.lastSync ? shortTime(memory.lastSync, true) : 'Not recorded yet')
    : (shortTime(parsed.end_time, true) || 'This run');
  const facts = [
    ['Started', shortTime(parsed.start_time, true) || started],
    ['Took', stopped ? 'Stopped early' : (shortDuration(parsed.duration || data.duration) || '–')],
    ['Last complete sync', lastSync],
    ['Disk failure risk', failAll === null ? 'Not checked' : `${failAll}% this year`],
  ];
  const riskTone = failAll === null ? null : failAll >= RISK_STOP ? 'stop' : failAll >= RISK_WARN ? 'warn' : 'ok';
  const factTone = (i) => (i === 2 && staleSync) ? 'stop' : (i === 3 ? riskTone : null);
  const factColor = (i) => ({ stop: C.stop, warn: C.warn, ok: C.ok }[factTone(i)] || C.ink);
  const factCls = (i) => factTone(i) ? `t-${factTone(i)}` : 'ink';
  const factsHtml = facts.map(([k, v], i) => `<div class="fact" style="display:inline-block;vertical-align:top;width:50%;padding:0 12px 18px 0;box-sizing:border-box;">
      <div class="muted" style="font-family:${font};font-size:13px;line-height:18px;color:${C.muted};">${k}</div>
      <div class="${factCls(i)} num" style="font-family:${font};font-size:16px;line-height:22px;font-weight:600;color:${factColor(i)};font-variant-numeric:tabular-nums;">${esc(v)}</div>
    </div>`).join('');

  // ---------- lists ----------
  // one tinted panel per list, a tone dot per item (no side-stripe bars)
  function panel(items, tone) {
    const bg = tone === 'stop' ? C.stopTint : C.warnTint;
    const dot = tone === 'stop' ? C.stop : C.warn;
    return `<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" class="${tone}-tint" style="background:${bg};border-radius:10px;">
      <tr><td style="padding:14px 16px 4px 14px;">
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">${items.map(t => `<tr>
          <td style="vertical-align:top;width:20px;padding:7px 0 10px 0;"><div class="${tone}-dot" style="width:8px;height:8px;border-radius:4px;background:${dot};font-size:0;line-height:0;">&nbsp;</div></td>
          <td class="ink" style="vertical-align:top;padding:0 0 10px 0;font-family:${font};font-size:15px;line-height:22px;color:${C.ink};">${esc(t)}</td>
        </tr>`).join('')}</table>
      </td></tr>
    </table>`;
  }
  const problemItems = problems.map(p => p.message);
  if (stopped && parsed.stop_reason && !problemItems.some(m => m && m.includes(parsed.stop_reason))) {
    problemItems.unshift(`The script said: “${parsed.stop_reason}”`);
  }
  const steps = stopped
    ? ['Run snapraid status on Ollivanders to see what’s out of date.', 'Then run a sync by hand. The next 4 AM run picks up from there.']
    : [];

  // ---------- file changes ----------
  const fc = data.file_changes || parsed.files || {};
  const changes = [['added', fc.added], ['deleted', fc.deleted], ['updated', fc.updated], ['moved', fc.moved], ['copied', fc.copied], ['unchanged', fc.equal]];
  const changesHtml = changes.map(([k, v]) => `<div class="chg" style="display:inline-block;vertical-align:top;width:33.33%;padding:0 8px 16px 0;box-sizing:border-box;">
      <div class="${k === 'deleted' && v ? 't-warn' : (v ? 'ink' : 'muted')} num" style="font-family:${font};font-size:22px;line-height:28px;font-weight:600;color:${k === 'deleted' && v ? C.warn : (v ? C.ink : C.muted)};font-variant-numeric:tabular-nums;letter-spacing:-0.3px;">${fmtInt(n(v) ?? 0)}</div>
      <div class="muted" style="font-family:${font};font-size:13px;line-height:18px;color:${C.muted};">${k}</div>
    </div>`).join('');

  const rule = `<tr><td class="px" style="padding:0 20px;"><div class="line" style="border-top:1px solid ${C.line};font-size:0;line-height:0;">&nbsp;</div></td></tr>`;
  const section = (title, inner) => `<tr><td class="px" style="padding:22px 20px 8px 20px;">
      <div class="ink" style="font-family:${font};font-size:15px;line-height:20px;font-weight:600;color:${C.ink};padding-bottom:14px;">${title}</div>
      ${inner}
    </td></tr>`;

  let body = '';

  // hero
  body += `<tr><td class="px" style="padding:28px 20px 24px 20px;">
      <div class="muted" style="font-family:${font};font-size:13px;line-height:18px;color:${C.muted};padding-bottom:10px;">SnapRAID on Ollivanders, ${esc(started)}</div>
      <div class="verdict t-${tone}" style="font-family:${font};font-size:28px;line-height:34px;font-weight:700;letter-spacing:-0.5px;color:${toneColor};">${esc(verdict)}</div>
      ${lede ? `<div class="ink" style="font-family:${font};font-size:16px;line-height:24px;color:${C.ink};padding-top:10px;max-width:560px;">${esc(lede)}</div>` : ''}
    </td></tr>`;

  // what needs you
  if (problemItems.length || steps.length) {
    let inner = problemItems.length ? panel(problemItems, 'stop') : '';
    if (steps.length) {
      inner += `<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin-top:${problemItems.length ? 16 : 0}px;">${steps.map((s, i) => `<tr>
        <td class="muted num" style="vertical-align:top;width:24px;padding:0 0 8px 0;font-family:${font};font-size:15px;line-height:22px;color:${C.muted};">${i + 1}.</td>
        <td class="ink" style="vertical-align:top;padding:0 0 8px 0;font-family:${font};font-size:15px;line-height:22px;color:${C.ink};">${esc(s).replace('snapraid status', `<span style="font-family:${mono};font-size:14px;">snapraid status</span>`)}</td></tr>`).join('')}</table>`;
    }
    body += rule + section('What needs you', inner);
  }
  body += rule;

  // facts
  body += `<tr><td class="px" style="padding:22px 20px 4px 20px;"><div style="font-size:0;">${factsHtml}</div></td></tr>`;

  // drive bays (the one bold element)
  body += baysHtml;

  if (warnings.length) {
    body += rule + section('Warnings', panel(warnings, 'warn'));
  }

  if (!stopped) {
    body += rule;
    body += `<tr><td class="px" style="padding:22px 20px 8px 20px;">
      <div class="ink" style="font-family:${font};font-size:15px;line-height:20px;font-weight:600;color:${C.ink};padding-bottom:14px;">File changes</div>
      <div style="font-size:0;">${changesHtml}</div></td></tr>`;
  }

  const html = `<!DOCTYPE html>
<html lang="en" xmlns="http://www.w3.org/1999/xhtml">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="x-apple-disable-message-reformatting">
<meta name="format-detection" content="telephone=no,date=no,address=no">
<meta name="color-scheme" content="light dark">
<meta name="supported-color-schemes" content="light dark">
<title>${esc(subject)}</title>
<style>
body { margin:0 !important; padding:0 !important; -webkit-text-size-adjust:100%; }
@media (min-width: 640px) {
  .px { padding-left:36px !important; padding-right:36px !important; }
  .verdict { font-size:34px !important; line-height:40px !important; }
  .fact { width:25% !important; }
  .chg { width:16.66% !important; }
  .bay-id { width:38% !important; padding-bottom:0 !important; }
  .bay-ms { width:62% !important; padding-left:0 !important; }
  .card { border-radius:18px !important; }
  .outer { padding:32px 16px !important; }
}
</style>
<style>
:root { color-scheme: light dark; supported-color-schemes: light dark; }
@media (prefers-color-scheme: dark) {
  .canvas, body { background:#0B0F12 !important; }
  .card { background:#141B20 !important; border-color:#222C34 !important; }
  .ink { color:#E6EBEF !important; }
  .muted { color:#97A3AD !important; }
  .line { border-color:#26313A !important; }
  .slab { background:#0A0E11 !important; }
  .t-ok { color:#5BD69A !important; }
  .t-warn { color:#F4B04A !important; }
  .t-stop { color:#FF7B7B !important; }
  .stop-tint { background:#2A1719 !important; }
  .warn-tint { background:#2A2113 !important; }
  .stop-dot { background:#FF7B7B !important; }
  .warn-dot { background:#F4B04A !important; }
}
</style>
</head>
<body class="canvas" style="margin:0;padding:0;background:${C.canvas};">
<div style="display:none;max-height:0;overflow:hidden;mso-hide:all;font-size:1px;line-height:1px;color:${C.canvas};">${esc(preheader)}&#8199;&#847;&#8199;&#847;&#8199;&#847;&#8199;&#847;&#8199;&#847;&#8199;&#847;</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" class="canvas" style="background:${C.canvas};">
  <tr><td class="outer" align="center" style="padding:12px 8px;">
    <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" class="card" style="max-width:720px;background:${C.surface};border:1px solid ${C.line};border-radius:14px;">
      ${body}
    </table>
    <div class="muted" style="font-family:${font};font-size:12px;line-height:18px;color:${C.muted};padding:14px 8px 4px 8px;max-width:720px;">Sent by the SnapRAID Summarizer in n8n after the 4 AM run on Ollivanders.</div>
  </td></tr>
</table>
</body>
</html>`;

  return { subject, html };
}

const data = $json.output;
const parsed = $('Detect stopped run').first().json;
const store = $getWorkflowStaticData('global');
const out = renderReport(data, parsed, { lastSync: store.lastSync, lastSmart: store.lastSmart });

if (!parsed.stopped && parsed.job_statuses && parsed.job_statuses.sync && parsed.job_statuses.sync.success) {
  store.lastSync = parsed.end_time || parsed.start_time;
}
if (Array.isArray(data.disk_health) && data.disk_health.length) {
  store.lastSmart = { at: parsed.start_time, disks: data.disk_health };
}

return out;
