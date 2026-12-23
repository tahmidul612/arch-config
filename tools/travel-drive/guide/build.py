#!/usr/bin/env python3
"""Pack page.html, style.css, app.js and assets/ into one offline file: StartHere.html. {{vault}} becomes $VAULT."""
import base64, html, os, re
from pathlib import Path
H = Path(__file__).resolve().parent; A = H / "assets"
b64 = lambda f, t: f"data:{t};base64," + base64.b64encode((A / f).read_bytes()).decode()
def icon(m):
    n, _, c = m[1].partition("|"); s = re.sub(r"<!--.*?-->", "", (A / f"{n}.svg").read_text(), flags=re.S)
    s = re.sub(r'\s+(class|width|height)="[^"]*"', "", s.split(">", 1)[0]) + ">" + s.split(">", 1)[1]
    s = re.sub(r"\s+", " ", s).strip().replace("> <", "><")
    return s.replace("<svg", f'<svg class="i {c}" aria-hidden="true"' + (" hidden" if c == "pa" else ""), 1)
def cmd(m):
    t, c = m[1].split("|", 1); label = html.escape(t.split(".")[0], quote=True)
    return f'<div class="cmd"><div><p>{t}</p><pre tabindex="0" aria-label="Command"><code>{c}</code></pre></div><button class="btn copy" type="button" aria-label="Copy command: {label}">{{{{icon:copy|c1}}}}{{{{icon:check|c2}}}}<span>Copy</span></button></div>'
named = lambda f: (H / f).read_text().replace("{{vault}}", html.escape(os.environ.get("VAULT", "Vault")))
p = named("page.html")
used = "m0 m1 m2 sub0 sub2 f1 f5 c8 r7 mem sec0 sec1 sec2 k1 k3 k4 k5 k6".split()
p = re.sub(r"\{\{cmd:(.*?)\}\}", cmd, p); p = re.sub(r"\{\{icon:(.*?)\}\}", icon, p)
p = re.sub(r"\{\{img:(\w+)\|(.*?)\}\}", lambda m: f'<img src="{b64(m[1]+".webp","image/webp")}" alt="{m[2]}">', p)
p = re.sub(r"\{\{src:(\w+)\}\}", lambda m: b64(m[1] + ".webp", "image/webp"), p)
# keep short bold names (button and menu labels) on one line
p = re.sub(r"<b>([^<]{1,26})</b>", lambda m: "<b>" + m[1].replace(" ", "\u00a0") + "</b>", p)
p = p.replace("{{templates}}", "".join(f'<template data-img="{u}"><img src="{b64(u+".webp","image/webp")}" alt=""></template>' for u in used))
css = re.sub(r"\{\{font:(\w+)\}\}", lambda m: b64(m[1] + ".woff2", "font/woff2"), (H / "style.css").read_text())
p = p.replace("{{css}}", css).replace("{{js}}", named("app.js"))
assert "{{" not in re.sub(r"<script>.*?</script>", "", p, flags=re.S), "unfilled placeholder"
(H / "StartHere.html").write_text(p); print(len(p) // 1024, "KB")
