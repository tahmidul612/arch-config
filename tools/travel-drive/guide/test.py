import sys, concurrent.futures as cf, urllib.request, os
from playwright.sync_api import sync_playwright
U="file://"+os.path.abspath("StartHere.html"); os.makedirs("shots",exist_ok=True)
axe=urllib.request.urlopen("https://cdn.jsdelivr.net/npm/axe-core@4.10.2/axe.min.js",timeout=20).read().decode()
def page(p,w,h,scheme="light",size="m",dpr=1,**k):
    b=p.chromium.launch(channel="chrome"); c=b.new_context(viewport=dict(width=w,height=h),color_scheme=scheme,device_scale_factor=dpr,**k); c.add_init_script(f"try{{localStorage.setItem('drive-size','{size}')}}catch{{}}"); g=c.new_page(); g.errs=[]
    g.on("console",lambda m:g.errs.append(m.text) if m.type=="error" else None); g.on("pageerror",lambda e:g.errs.append(str(e))); g.on("request",lambda r:g.errs.append("NET "+r.url[:80]) if r.url.startswith("http") else None); g.goto(U); g.evaluate("document.fonts.ready"); g.wait_for_timeout(300); return b,g
def look(a):
    name,w,h,s,z,dpr=a
    with sync_playwright() as p:
        b,g=page(p,w,h,s,z,dpr); g.screenshot(path=f"shots/{name}.png")
        o=g.evaluate("""()=>({root:getComputedStyle(document.documentElement).fontSize,over:document.documentElement.scrollWidth-innerWidth,bad:[...document.querySelectorAll('main *')].filter(e=>!e.closest('pre,.vh,.screen,table')&&!e.matches('.orb')&&e.getBoundingClientRect().right>innerWidth+1).slice(0,3).map(e=>e.className||e.tagName),clip:[...document.querySelectorAll('.part,.seg span,.btn')].filter(e=>e.scrollWidth>e.clientWidth+2||e.scrollHeight>e.clientHeight+2).map(e=>(e.className||e.textContent).toString().slice(0,30))})""")
        g.evaluate(axe); v=g.evaluate("axe.run(document,{runOnly:['wcag2a','wcag2aa','wcag21aa','wcag22aa','best-practice']}).then(r=>r.violations.map(v=>v.id+' x'+v.nodes.length+': '+v.nodes[0].target+' '+(v.nodes[0].any[0]?.message||'').slice(0,140)))")
        if name in("fhd-dark","fhd-light","phone","uhd-light"):
            for i in"mac borrowed start check install care trouble pending".split(): g.evaluate(f"document.documentElement.style.scrollBehavior='auto';document.getElementById('{i}').scrollIntoView()"); g.wait_for_timeout(150); g.screenshot(path=f"shots/{name}-{i}.png")
            g.locator("#sb-demo").scroll_into_view_if_needed(); g.evaluate("document.getElementById('sb-demo').scrollIntoView({block:'center'})"); g.wait_for_timeout(150); g.screenshot(path=f"shots/{name}-sb.png"); g.evaluate("document.getElementById('menu-demo').scrollIntoView({block:'center'})"); g.wait_for_timeout(150); g.screenshot(path=f"shots/{name}-menu.png")
        r=f"{name}: root={o['root']} overflow={o['over']} beyond={o['bad']} clipped={o['clip']} axe={v} errors={g.errs}"; b.close(); return r
def t_menu(_):
    out=[]; ok=lambda n,c:out.append(("PASS " if c else "FAIL ")+n)
    with sync_playwright() as p:
        b,g=page(p,1920,1080); g.context.grant_permissions(["clipboard-read","clipboard-write"])
        for v,t in dict(other="Asks for the password",win="Stays locked",boot="Not used",mac="Unlocks by itself").items(): g.check(f"input[value={v}]",force=True); ok("map "+v,g.inner_text("#p-state")==t)
        d=g.locator("#menu-demo"); d.focus(); g.keyboard.press("ArrowDown"); g.keyboard.press("Enter"); g.keyboard.press("Enter"); ok("menu keys reach SystemRescue","SystemRescue is ready" in d.locator(".cap").inner_text()); g.wait_for_timeout(450); ok("one image left",d.locator(".screen img").count()==1)
        d.locator("[data-k=again]").click(); ok("start over",d.locator("[data-k=up]").is_disabled()); d.locator("[data-k=down]").click(); d.locator("[data-k=down]").click(); ok("focus kept",g.evaluate("document.activeElement.id")=="menu-demo")
        d.locator("[data-k=f5]").click(); ok("F5 tools","tools" in d.locator(".cap").inner_text()); d.locator("[data-k=esc]").click()
        ok("no errors "+str(g.errs),not g.errs); b.close()
    return "\n".join(out)
def t_play(_):
    out=[]; ok=lambda n,c:out.append(("PASS " if c else "FAIL ")+n)
    with sync_playwright() as p:
        b,g=page(p,1920,1080); g.context.grant_permissions(["clipboard-read","clipboard-write"])
        d=g.locator("#menu-demo")
        d.locator(".play").click(); ok("one play icon",d.locator(".play svg:visible").count()==1); g.wait_for_timeout(9200); ok("show me finishes",d.locator(".play").inner_text().strip()=="Show me" and "SystemRescue is ready" in d.locator(".cap").inner_text())
        ok("no errors "+str(g.errs),not g.errs); b.close()
    return "\n".join(out)
def t_steps(_):
    out=[]; ok=lambda n,c:out.append(("PASS " if c else "FAIL ")+n)
    with sync_playwright() as p:
        b,g=page(p,1920,1080); g.context.grant_permissions(["clipboard-read","clipboard-write"])
        s=g.locator("#sb-demo"); [s.locator(".next").click() for _ in range(4)]; g.wait_for_timeout(450); s.screenshot(path="shots/sb-step5.png"); [s.locator(".next").click() for _ in range(4)]; g.wait_for_timeout(450); s.screenshot(path="shots/sb-step9.png"); ok("9 key steps",s.locator("[aria-current]").inner_text().startswith("Open the boot menu again") and s.locator(".next").is_disabled())
        ok("no errors "+str(g.errs),not g.errs); b.close()
    return "\n".join(out)
def t_copy(_):
    out=[]; ok=lambda n,c:out.append(("PASS " if c else "FAIL ")+n)
    with sync_playwright() as p:
        b,g=page(p,1920,1080); g.context.grant_permissions(["clipboard-read","clipboard-write"])
        cs=g.locator(".copy"); res=[]
        for i in range(cs.count()): cs.nth(i).click(); g.wait_for_timeout(60); res.append(g.evaluate("navigator.clipboard.readText()")==g.locator(".cmd code").nth(i).inner_text())
        ok(f"{len(res)} copy buttons",all(res)); out.append("      "+g.evaluate("navigator.clipboard.readText()"))
        g.select_option("#brand","hp"); ok("boot key",g.inner_text("#bk")=="Esc, then F9"); n=g.locator("#brand option").count(); ok("all brands",all(g.select_option("#brand",index=i) and g.inner_text("#bt") for i in range(n)))
        ok("no errors "+str(g.errs),not g.errs); b.close()
    return "\n".join(out)
def t_prefs(_):
    out=[]; ok=lambda n,c:out.append(("PASS " if c else "FAIL ")+n)
    with sync_playwright() as p:
        b,g=page(p,1920,1080); g.context.grant_permissions(["clipboard-read","clipboard-write"])
        g.check("input[value=dark]",force=True); g.check("input[value=l]",force=True); f=g.evaluate("getComputedStyle(document.body).backgroundColor+getComputedStyle(document.documentElement).fontSize"); out.append("      dark+large: "+f)
        g.goto(U+"#care"); g.wait_for_timeout(2500); ok("dark remembered",g.evaluate("document.documentElement.dataset.theme")=="dark"); ok("nav tracks",g.locator(".side a[aria-current]").inner_text()=="Look after the drive"); g.locator("summary").first.click(); ok("details open",g.locator("details[open]").count()==1)
        ok("no errors "+str(g.errs),not g.errs); b.close()
    return "\n".join(out)
J=[("fhd-light",1920,1080,"light","m",1),("fhd-dark",1920,1080,"dark","m",1),("fhd-large",1920,1080,"light","l",1),("fhd-small",1920,1080,"dark","s",1),("qhd-dark",2560,1440,"dark","m",1.5),("uhd-light",3840,2160,"light","m",1),("laptop-large",1366,768,"dark","l",1),("phone",390,844,"light","m",2)]
import multiprocessing as mp
if __name__=='__main__':
  with cf.ProcessPoolExecutor(10,mp_context=mp.get_context('fork')) as x:
    a=[x.submit(f,0) for f in(t_menu,t_play,t_steps,t_copy,t_prefs)]; [print(r) for r in x.map(look,J)]; [print(r.result()) for r in a]
