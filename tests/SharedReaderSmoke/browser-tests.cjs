const fs=require('fs'), vm=require('vm'), assert=require('assert/strict');
const readerCode=fs.readFileSync('SharedCardReaderAgent/web/ones-shared-reader.js','utf8');
const shellCode=fs.readFileSync('SharedCardReaderAgent/web/ones-app-shell.js','utf8');
function page(address, topLevel=false) {
 const local=new Map(), session=new Map(), events={}, docEvents={}, ticks=new Map(); let focused=true, now=100000, timer=0;
 const store=map=>({getItem:k=>map.get(k)||null,setItem:(k,v)=>map.set(k,v),removeItem:k=>map.delete(k)});
 const initial=new URL(address), location={href:initial.href,pathname:initial.pathname,search:initial.search,hash:initial.hash,origin:initial.origin,replace:value=>location.replaced=value};
 const window={location,addEventListener:(name,fn)=>(events[name]??=[]).push(fn),history:{state:null,replaceState:(state,title,value)=>{window.cleaned=value;const u=new URL(value,location.origin);Object.assign(location,{href:u.href,pathname:u.pathname,search:u.search,hash:u.hash});}}};
 window.self=window;window.top=topLevel?window:{};
 const document={hidden:false,hasFocus:()=>focused,addEventListener:(name,fn)=>(docEvents[name]??=[]).push(fn)};
 const context={window,document,URL,URLSearchParams,localStorage:store(local),sessionStorage:store(session),Date:{now:()=>now},Set,
  setInterval:fn=>{ticks.set(++timer,fn);return timer;},clearInterval:id=>ticks.delete(id)};
 vm.runInNewContext(readerCode,context);
 return {window,document,context,local,session,ticks,step(){now+=10;},tick(){now+=1000;[...ticks.values()].forEach(f=>f());},focus(value){focused=value;now+=10;(events[value?'focus':'blur']||[]).forEach(f=>f());},visibility(value){document.hidden=value;(docEvents.visibilitychange||[]).forEach(f=>f());}};
}
function socket(){const events={};return {readyState:1,messages:[],send(value){this.messages.push(JSON.parse(value));},addEventListener:(e,f)=>(events[e]??=[]).push(f),removeEventListener:(e,f)=>events[e]=(events[e]||[]).filter(x=>x!==f),close(){this.readyState=3;(events.close||[]).slice().forEach(f=>f());}};}
const p=page('http://localhost:8024/User?cardStation=DESKTOP-TEST'); const api=p.window.oneSSharedReader;
assert.equal(api.getStation(),'desktop-test'); assert.equal(p.window.cleaned,'/User');
assert.equal(p.local.get('oneS.pmsCardReader.stationId'),'desktop-test');
const passive=socket();const passiveLease=api.lease(passive,()=>false);assert.equal(passive.messages.length,0);
const main=socket();const mainLease=api.lease(main);assert.equal(main.messages.at(-1).type,'reader-claim');const first=main.messages.at(-1).focusedAt;
p.tick();assert.equal(main.messages.at(-1).focusedAt,first,'heartbeat must not masquerade as a new focus');
p.step();const popup=socket();const popupLease=api.lease(popup);assert.equal(main.messages.at(-1).type,'reader-release');assert.equal(popup.messages.at(-1).type,'reader-claim');
p.step();popupLease.dispose();assert.equal(main.messages.at(-1).type,'reader-claim');assert.ok(main.messages.at(-1).focusedAt>first,'base reader must reclaim after popup closes');
p.focus(false);assert.equal(main.messages.at(-1).type,'reader-release');assert.equal(api.accept({scanId:'x'}),false);
p.focus(true);assert.equal(main.messages.at(-1).type,'reader-claim');assert.equal(api.accept({scanId:'x'}),true);assert.equal(api.accept({scanId:'x'}),false);
p.visibility(true);assert.equal(main.messages.at(-1).type,'reader-release');p.visibility(false);assert.equal(main.messages.at(-1).type,'reader-claim');
main.close();passiveLease.dispose();assert.equal(p.ticks.size,0,'closed sockets must not leave heartbeat timers');mainLease.dispose();
const direct=page('http://localhost:8023/Payment/Index?cardStation=PC-POS',true);assert.equal(direct.window.location.replaced,'/');assert.equal(direct.session.get('oneS.shell.entry'),'/Payment/Index');assert.equal(direct.local.get('oneS.posCardReader.stationId'),'pc-pos');
function shell(query,entry='/User',pending){let source;const storage=new Map(pending?[['oneS.shell.entry',pending]]:[]);const frame={dataset:{entry},addEventListener(){},set src(value){source=value;}};const window={location:{origin:'http://localhost:8024',search:query},history:{state:null,replaceState(s,t,url){window.cleaned=url;}}};vm.runInNewContext(shellCode,{window,document:{getElementById:()=>frame,hasFocus:()=>true},URL,URLSearchParams,sessionStorage:{getItem:k=>storage.get(k),removeItem:k=>storage.delete(k)}});return{source,window};}
let s=shell('?cardStation=PC-PMS');assert.equal(s.source,'/User?cardStation=pc-pms');assert.equal(s.window.cleaned,'/');
s=shell('?entry=https%3A%2F%2Fevil.invalid%2Fsteal');assert.equal(s.source,'/User','shell must reject cross-origin destinations');
s=shell('','/Default/Login','/Payment/Index?bill=10');assert.equal(s.source,'/Payment/Index?bill=10');assert.equal(s.window.cleaned,'/');
console.log('PASS: browser focus/visibility, single local reader, popup handoff, heartbeat lifecycle, deduplication, station capture, clean root URL, deep links, same-origin shell.');
