import importlib.util,sys
s=importlib.util.spec_from_file_location("t","test.py"); t=importlib.util.module_from_spec(s); s.loader.exec_module(t)
with t.sync_playwright() as p:
    for size in "sml":
        b,g=t.page(p,1920,1080,"light",size); n=g.locator(".side li a").count(); r=[]
        for i in list(range(n))+[0,5,2]:
            a=g.locator(".side li a").nth(i); a.click(); g.evaluate("window._n=0;window._y=-1"); g.wait_for_timeout(80)
            t0=g.evaluate("performance.now()"); g.wait_for_function("()=>{const y=scrollY,w=window;if(w._y===y){w._n=(w._n||0)+1}else{w._n=0;w._y=y}return w._n>12}",polling=16)
            r.append((g.locator(".side a[aria-current]").inner_text()==a.inner_text(), round(g.evaluate("performance.now()")-t0)))
        ok=all(x[0] for x in r); bad=globals().get('bad',0)+(not ok); print(size,all(x[0] for x in r),[x[1] for x in r],[i for i,x in enumerate(r) if not x[0]]); b.close()
sys.exit(bad)
