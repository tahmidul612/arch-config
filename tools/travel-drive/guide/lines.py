import importlib.util,sys,concurrent.futures as cf,multiprocessing as mp
s=importlib.util.spec_from_file_location("t","test.py"); t=importlib.util.module_from_spec(s); s.loader.exec_module(t)
JS="""()=>{const out=[];const rem=parseFloat(getComputedStyle(document.documentElement).fontSize);
for(const e of document.querySelectorAll('main p,main li,main h1,main h2,main h3,main td,main th,.side a,.part small,.seg span,.btn,figcaption,summary,.steps button')){if(e.closest('.vh')||!e.offsetParent||e.querySelector('p,li,button')||e.matches('li')&&e.closest('.steps'))continue;
const r=document.createRange(),w=document.createTreeWalker(e,4),L=[];let n;while(n=w.nextNode()){for(const m of n.data.matchAll(/\\S+/g)){r.setStart(n,m.index);r.setEnd(n,m.index+m[0].length);for(const b of r.getClientRects()){let l=L.find(l=>Math.abs(l.y-(b.top+b.bottom)/2)<rem*.7);if(!l)L.push(l={y:(b.top+b.bottom)/2,a:1e9,b:0,t:''});l.a=Math.min(l.a,b.left);l.b=Math.max(l.b,b.right);if(!l.t.endsWith(m[0]+' '))l.t+=m[0]+' '}}}
if(L.length>1){const x=L[L.length-1],mx=Math.max(...L.map(l=>l.b-l.a));if((x.b-x.a)/mx<.3)out.push([L.length,Math.round(100*(x.b-x.a)/mx)+'%',L.map(l=>l.t.trim()).slice(-2).join(' / ')])}}
const ed={};for(const e of document.querySelectorAll('main .in>*')){const b=e.getBoundingClientRect();if(!b.width)continue;const k=Math.round(b.left)+'..'+Math.round(b.right);(ed[k]??=[]).push(e.className||e.tagName)}
return [out,Object.entries(ed).map(([k,v])=>k+': '+[...new Set(v)].join(','))]}"""
def run(a):
    n,w,h,z,d=a
    with t.sync_playwright() as p:
        b,g=t.page(p,w,h,"dark" if z=="s" else "light",z,d); g.evaluate("document.querySelectorAll('details').forEach(d=>d.open=true)"); o,e=g.evaluate(JS); g.screenshot(path=f"shots/full-{n}.png",full_page=True); b.close()
    return n,o,e
J=[("fhd-m",1920,1080,"m",1),("fhd-s",1920,1080,"s",1),("fhd-l",1920,1080,"l",1),("qhd-m",2560,1440,"m",1),("mac-m",1512,860,"m",1),("uhd-m",3840,2160,"m",.5)]
if __name__=="__main__":
    with cf.ProcessPoolExecutor(6,mp_context=mp.get_context("fork")) as x:
        for n,o,e in x.map(run,J):
            print("==",n,len(o)); [print("  ",*i) for i in o]; print("  EDGES",*e,sep="\n    ")
