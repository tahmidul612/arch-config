---
title: "n8n email report"
meta: "n8n 2.48 (Docker) · Gemini 2.5 Flash · Apple Mail first"
description: "The n8n workflow that turns each SnapRAID run's log into an email, and flags a run that stopped"
sidebar:
  label: n8n email report
---

After every [nightly run](/storage/snapraid-maintenance/), the script's hook posts the whole run log to an n8n workflow, "SnapRAID Summarizer". It parses the log, has an LLM write a summary and judge each disk, renders an HTML email, and sends it. A run that stopped early gets a `SnapRAID STOPPED` subject so it can't pass for a normal report.

Files: [`tools/snapraid/n8n/`](https://github.com/tahmidul612/arch-config/blob/main/tools/snapraid/README.md): `workflow.json` (the whole workflow, credentials and addresses as placeholders) and `email/` (the email template's source and previews).

## How it works

| Node | Type | Does |
| --- | --- | --- |
| Webhook | Webhook, `POST /webhook/snapraid-summary`, basic auth | receives the log from `n8n-notification.sh` |
| Code | Code | turns the log (HTML or text) into JSON: start and end time, duration, job statuses, file counts, warnings, the `snapraid smart` table per disk, and the overall failure probability |
| Detect stopped run | Code | adds `stopped` and `stop_reason` when the log has `Stopping the script`, `SnapRAID is already running`, or no `All jobs ended` |
| Basic LLM Chain | LLM chain + Gemini 2.5 Flash + structured output parser | writes `subject`, `summary`, `warnings`, `major_problems` and a per-disk `judgment` (`ok`, `warn`, `fail`) with a comment |
| Code1 | Code | renders the email: `{ subject, html }` ([template](#the-email)) |
| Flag stopped run | Code | on a stopped run, forces the subject `SnapRAID STOPPED: no sync or scrub ran (<start time>)` |
| Send email | Send Email (SMTP) | sends it |
| HTML | HTML | shows the rendered email in the n8n editor; sends nothing |

If any node fails, n8n runs the error workflow set in this workflow's settings, so a broken parser doesn't fail silently.

:::why[stopped-run detection]
The script's own subject says `[WARNING]` both for a stopped run and for small things, and in July 2026 a run whose sync stuck at 99% still reported `[COMPLETED]`. Stopped runs went unnoticed for months. The Detect node reads the log itself, and the email draws a stopped run in red with the stop reason and the two commands to run.
:::

## The LLM prompt

The prompt, in the Basic LLM Chain node, sets the rules the model judges by:

- **Major problems**: data-integrity risks, missed or failed jobs, a disk with errors, a temperature of 45 °C or more, or a per-disk failure probability of 10% or more.
- **Overall failure probability**: a major problem only at **25%** or more. About 17% is this array's normal baseline (five healthy drives at about 4% each), so a lower threshold flagged every clean run.
- **Stopped runs**: a `job_status` problem quoting the stop reason, a summary saying no diff, sync, scrub or SMART check ran, and a subject starting `SnapRAID STOPPED`.
- **Known exceptions**: the disk with serial `<D4_SERIAL>` (d4) has one lifetime UDMA CRC error (a cable error, see [Disk health](/storage/snapraid-maintenance/#disk-health)). While its error count is exactly 1, it is judged `ok` with the comment "1 old UDMA CRC (cable) error, known and safe to ignore". Above 1, it becomes a disk-health problem with a suggestion to reseat or replace the SATA cable.

The structured output parser holds the model to a JSON schema (in `workflow.json`), so the template always gets the same fields.

## The email

The template is the `Code1` node. Its source is in [`tools/snapraid/n8n/email/`](https://github.com/tahmidul612/arch-config/blob/main/tools/snapraid/n8n/email/README.md):

- **Top:** one verdict in colour: All synced, Synced with warnings, Synced but something needs a look, Sync skipped, or Stopped before syncing. Then the summary, and what needs attention.
- **Facts:** start time, duration, last complete sync, disk failure risk (green below 25%, amber from 25%, red from 40%).
- **Disks:** one row per disk with a status light, temperature, errors, failure risk and age.
- **File changes:** added, deleted, updated, moved, copied, unchanged.
- It's built for Apple Mail on iPhone and Mac first, in light and dark mode, and falls back to one light column where a client strips `<style>` (some Gmail setups).

The node also keeps a memory in workflow static data: the time of the last complete sync and the last SMART snapshot. A stopped run uses them to say how long ago parity was last updated and to show the disks as they were. Static data is saved only on production runs (the webhook), not on test runs in the editor.

### Change the template

1. Edit `email/src/render-core.js`, run `node build.js` in `email/`, and check `preview/*.html` at phone and desktop widths in both themes.
2. Rebuild `email/src/code1-node.js` (header, core, n8n wrapper; see the folder's README).
3. Paste it into the `Code1` node, save, and publish.

Check: the next run's email renders. A test run from the editor sends a real email, so test with the previews instead.

## Import the workflow

1. In n8n, **Workflows → Import from file**, and pick `tools/snapraid/n8n/workflow.json`.
2. Create and set the three credentials: Basic Auth on the Webhook (the same user and password as `/etc/snapraid-n8n.env`), a Google Gemini API key on the chat model, and SMTP on Send email.
3. Replace `<FROM_EMAIL>` and `<TO_EMAIL>` in Send email, `<D4_SERIAL>` in the LLM prompt (or delete that exception), and pick an error workflow in the workflow's settings.
4. Publish. The production webhook URL goes into `WEBHOOK_URL` in `/etc/snapraid-n8n.env`.

Check: `sudo <AIO_DIR>/snapraid-aio-script.sh --config <AIO_DIR>/default-run.sh` ends with `Notification sent successfully to n8n.`, and the email arrives.

Every publish keeps the previous version in the workflow's history; roll back from there if an edit breaks the report.
