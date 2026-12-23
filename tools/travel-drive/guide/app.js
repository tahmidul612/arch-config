(()=>{const $=(s,r=document)=>r.querySelector(s),$$=(s,r=document)=>[...r.querySelectorAll(s)],R=document.documentElement;
const save=(k,v)=>{try{localStorage.setItem(k,v)}catch{}};
for(const n of['theme','size']){$$(`input[name=${n}]`).forEach(i=>{if(i.value===(R.dataset[n]||(n==='theme'?'auto':'m')))i.checked=true;i.onchange=()=>{if(i.value==='auto')delete R.dataset[n];else R.dataset[n]=i.value;save('drive-'+n,i.value)}})}
// drive map
const where={mac:['yes','yes','Both open by themselves, because this Mac remembers the password.','#mac','Use it on this Mac'],
other:['yes','ask','<b>Shared</b> opens straight away. <b>{{vault}}</b> asks for its password. Don’t let someone else’s Mac remember it.','#borrowed','Use a borrowed computer'],
win:['yes','no','<b>Shared</b> opens like a normal USB drive. <b>{{vault}}</b> can’t be opened on Windows. If it offers to format the drive, choose <b>Cancel</b>.','#borrowed','Use a borrowed computer'],
boot:['yes','no','The PC starts from the images on <b>Shared</b>. An installer can still <b>erase this whole drive</b>, so never choose it as the target.','#start','Start a PC']};
const setMap=v=>{const w=where[v];$('.p-s').dataset.on=w[0];$('.p-p').dataset.on=w[1];
$('#s-state').textContent=v==='boot'?'Provides the boot menu':'Opens without a password';$('#p-state').textContent={mac:'Unlocks by itself',other:'Asks for the password',win:'Stays locked',boot:'Not used'}[v];
$('#p-lock').hidden=v==='mac';$('#p-open').hidden=v!=='mac';$('#map-say').innerHTML=w[2];const b=$('#map-go');b.href=w[3];$('span',b).textContent=w[4]};
$$('input[name=where]').forEach(i=>i.onchange=()=>setMap(i.value));setMap($('input[name=where]:checked').value);
// copy
document.addEventListener('click',async e=>{const b=e.target.closest('.copy');if(!b)return;const t=$('code',b.closest('.cmd')).textContent;let ok=true;
try{await navigator.clipboard.writeText(t)}catch{const a=document.createElement('textarea');a.value=t;a.style.position='fixed';a.style.opacity=0;document.body.append(a);a.select();ok=document.execCommand('copy');a.remove();b.focus()}
clearTimeout(b._t);b.classList.toggle('done',ok);$('span',b).textContent=ok?'Copied':'Failed';$('#live').textContent=ok?'Command copied':'Copy failed. Select the text instead.';b._t=setTimeout(()=>{b.classList.remove('done');$('span',b).textContent='Copy';$('#live').textContent=''},2000)});
// screens
const swap=(d,id,alt)=>{const s=$('.screen',d),n=$(`template[data-img="${id}"]`).content.firstElementChild.cloneNode();n.alt=alt;if(id==='m0')n.dataset.dark='';n.className='in-new';const old=$$('img',s);s.append(n);setTimeout(()=>old.forEach(o=>o.remove()),330)};
// boot menu
{const d=$('#menu-demo'),S={
m0:['m0','The menu opens on the first entry. The panel at the bottom says what it does.',{down:'m1',enter:'s0',f1:'f1',f5:'f5'}],
m1:['m1','<b>Diagnose and rescue a PC</b> is selected. Press Enter to choose it.',{up:'m0',down:'m2',enter:'s1',f1:'f1',f5:'f5'}],
m2:['m2','<b>Test the memory</b> is selected.',{up:'m1',enter:'s2',f1:'f1',f5:'f5'}],
s0:['sub0','Every entry asks how to start. Keep <b>Boot in normal mode</b> and press Enter.',{enter:'r0',esc:'m0'}],
s1:['sub0','Every entry asks how to start. Keep <b>Boot in normal mode</b> and press Enter.',{enter:'r1',esc:'m1'}],
s2:['sub2','Every entry asks how to start. Keep <b>Boot in normal mode</b> and press Enter.',{enter:'r2',esc:'m2'}],
r0:['c8','CachyOS runs from the drive. Nothing is installed until you open the installer and confirm.',{}],
r1:['r7','SystemRescue is ready. Type a command, or type <code>startx</code> for a desktop.',{}],
r2:['mem','The memory test starts by itself. Watch the <b>Errors</b> number.',{}],
f1:['f1','F1 lists every shortcut. Esc goes back.',{esc:'m0'}],f5:['f5','F5 opens Ventoy’s tools, including restart and shut down under <b>Power</b>.',{esc:'m0'}]};
let st='m0',timer=null;const cap=$('.cap',d),play=$('.play',d);
const show=n=>{if(n===st)return;const same=S[n][0]===S[st][0];st=n;if(!same)swap(d,S[n][0],cap0(n));cap.innerHTML=S[n][1];sync()};
const cap0=n=>'Real screenshot. '+S[n][1].replace(/<[^>]+>/g,'');
const sync=()=>$$('[data-k]',d).forEach(b=>{b.disabled=b.dataset.k!=='again'&&!S[st][2][b.dataset.k];});
const hit=k=>{const b=$(`[data-k=${k}]`,d);b.classList.add('hit');setTimeout(()=>b.classList.remove('hit'),220)};
const press=k=>{if(k==='again')return show('m0');const n=S[st][2][k];if(n){hit(k);show(n)}};
const stop=()=>{clearTimeout(timer);timer=null;$('span',play).textContent='Show me';$('.pl',play).toggleAttribute('hidden',false);$('.pa',play).toggleAttribute('hidden',true)};
play.onclick=()=>{if(timer)return stop();show('m0');$('span',play).textContent='Stop';$('.pl',play).toggleAttribute('hidden',true);$('.pa',play).toggleAttribute('hidden',false);const q=['down','enter','enter'];const next=()=>{const k=q.shift();if(!k)return stop();press(k);timer=setTimeout(next,2400)};timer=setTimeout(next,1300)};
$$('[data-k]',d).forEach(b=>b.onclick=()=>{stop();const had=document.activeElement===b;press(b.dataset.k);if(had&&b.disabled)d.focus()});
d.onkeydown=e=>{const k={ArrowDown:'down',ArrowUp:'up',Enter:'enter',Escape:'esc'}[e.key];if(!k||e.target!==d)return;e.preventDefault();stop();press(k)};sync()}
// secure boot
{const d=$('#sb-demo'),seq=['sec0','sec1','sec2','k1','k3','k4','k5','k6','m0'],B=$$('.steps button',d);let i=0;const go=n=>{if(n<0||n>=seq.length||n===i)return;i=n;swap(d,seq[i],'Real screenshot. '+B[i].textContent);B.forEach((b,x)=>x===i?b.setAttribute('aria-current','step'):b.removeAttribute('aria-current'));$('.prev',d).disabled=i===0;$('.next',d).disabled=i===seq.length-1;$('.sr',d).textContent=`Step ${i+1} of ${seq.length}: ${B[i].textContent}`};
B.forEach((b,n)=>b.onclick=()=>go(n));$('.prev',d).onclick=()=>go(i-1);$('.next',d).onclick=()=>go(i+1)}
// boot key
{const K={dell:['F12','Press it repeatedly as soon as the Dell logo appears.'],hp:['Esc, then F9','Tap Esc as the PC turns on, then F9 for the boot list.'],lenovo:['F12','On some IdeaPad and Yoga laptops, press the small Novo button while it’s off.'],asusl:['Esc','Hold or tap it as the laptop turns on.'],asusd:['F8','Tap it as the ASUS logo appears.'],acer:['F12','If nothing happens, press F2 at startup and turn on “F12 Boot Menu”.'],msi:['F11','Tap it as the MSI logo appears.'],giga:['F12','Tap it as the Gigabyte logo appears.'],asrock:['F11','Tap it as the ASRock logo appears.'],surface:['Volume Down','With the Surface off, hold Volume Down, then press and release Power.'],imac:['Option','Hold it as the Mac turns on. Newer ones must first allow external startup.'],other:['F12, F11 or Esc','Try one per restart. The first screen often shows the right key.']};
const s=$('#brand'),f=()=>{const [k,t]=K[s.value];$('#bk').innerHTML=k.split(/(, then |, | or )/).map((x,n)=>n%2?x:`<kbd>${x}</kbd>`).join('');$('#bt').textContent=t};s.onchange=f;f()}
// where am I
{const L=$$('.side li a'),T=L.map(a=>$(a.hash));let q=false;const f=()=>{q=false;const y=innerHeight*.35;let c=-1;T.forEach((t,i)=>{if(t.getBoundingClientRect().top<=y)c=i});if(innerHeight+scrollY>=document.body.scrollHeight-4){c=T.length-1;const h=T.findIndex(t=>'#'+t.id===location.hash);if(h>=0&&T[h].getBoundingClientRect().top>=0)c=h}L.forEach((a,i)=>i===c?a.setAttribute('aria-current','true'):a.removeAttribute('aria-current'))};addEventListener('hashchange',f);addEventListener('scroll',()=>{if(!q){q=true;requestAnimationFrame(f)}},{passive:true});f()}
})();
