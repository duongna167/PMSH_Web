from pathlib import Path
import re,json,sys,hashlib,collections
sys.stdout.reconfigure(encoding='utf-8')
ROOT=Path(__file__).resolve().parents[2]
OUT=Path(__file__).parent
mods=['Profile','Reservation','FrontDesk','Accounting','Cashiering','HouseKeeping','RoomManagement','NightAudit','Miscellaneous','EInvoice','User','Home','Shared','Security']
def clean(s):
 s=re.sub(r'<[^>]+>',' ',s);s=re.sub(r'\s+',' ',s)
 return s.strip()
def unique(xs): return list(dict.fromkeys(x for x in xs if x))
views=[]
for mod in mods:
 for p in sorted((ROOT/'WebApp/Views'/mod).rglob('*.cshtml')):
  if ' - Copy' in p.name: continue
  raw=p.read_text(encoding='utf-8-sig',errors='replace')
  txt=re.sub(r'@\*.*?\*@|<!--.*?-->','',raw,flags=re.S)
  fields=[]
  for m in re.finditer(r'<(input|select|textarea)\b([^>]*)>',txt,re.I):
   a=dict(re.findall(r'([\w-]+)\s*=\s*["\']([^"\']*)["\']',m[2]));
   if a.get('type')=='hidden':continue
   fields.append({k:a[k] for k in ['id','name','type','value','maxlength','min','max','required','placeholder'] if k in a})
  labels=unique(clean(x) for x in re.findall(r'<label\b[^>]*>(.*?)</label>',txt,re.S|re.I))
  buttons=unique(clean(x) for x in re.findall(r'<button\b[^>]*>(.*?)</button>',txt,re.S|re.I))
  links=unique(clean(x) for x in re.findall(r'<a\b[^>]*>(.*?)</a>',txt,re.S|re.I))
  titles=unique(clean(x) for x in re.findall(r'<h[1-6]\b[^>]*>(.*?)</h[1-6]>',txt,re.S|re.I))
  messages=[]
  for i,line in enumerate(txt.splitlines(),1):
   if re.search(r'showToast|alert\(|confirm\(|required|cannot|must |not blank|not available|invalid|validation|disabled.*true|not implemented',line,re.I):
    messages.append([i,line.strip()[:320]])
  urls=unique(re.findall(r'["\'](/(?:Profile|Reservation|Billing|Settlement|FrontDesk|Accounting|Cashiering|HouseKeeping|RoomManagement|NightAudit|Miscellaneous|EInvoice\w*|NewInvoice|Allotment|User|Notification|MapTransaction|ExportRevenue|MealChange|CardReaderConfig)/[^"\'\s]*)',txt))
  partials=unique(re.findall(r'PartialAsync\("([^"]+)"',txt))
  views.append(dict(path=p.relative_to(ROOT).as_posix(),module=mod,lines=len(raw.splitlines()),labels=labels,buttons=buttons,links=links,titles=titles,fields=fields,messages=messages,urls=urls,partials=partials))
sources=[]
for mod in ['Profile','Reservation','FrontDesk','Cashiering','Billing','HouseKeeping','RoomManagement','NightAudit','Miscellaneous','EInvoice','User','BaseBusiness','WebApp','Database','sql','Security']:
 for p in (ROOT/mod).rglob('*'):
  if not p.is_file() or p.suffix.lower() not in ['.cs','.cshtml','.js','.sql']:continue
  if any(x.lower() in ['bin','obj','lib','.git'] for x in p.parts):continue
  if mod=='WebApp' and any(x in ['Administration','Report','Email'] for x in p.parts):continue
  raw=p.read_text(encoding='utf-8-sig',errors='replace')
  rec={'path':p.relative_to(ROOT).as_posix(),'lines':len(raw.splitlines()),'sha256':hashlib.sha256(raw.encode()).hexdigest()}
  if p.suffix=='.cs' and ('Controllers' in p.parts or 'Services' in p.parts):
   rec['actions']=re.findall(r'public\s+(?:async\s+)?(?:Task<[^>]+>|\w+)\s+(\w+)\s*\(',raw)
   rec['rules']=[[i,l.strip()[:360]] for i,l in enumerate(raw.splitlines(),1) if re.search(r'(msg|message)\s*=|throw new|Check\(|RuleFor\(|MaximumLength|MinimumLength|MaxPasswordFails',l,re.I)]
  sources.append(rec)
(OUT/'source_inventory.json').write_text(json.dumps({'views':views,'sources':sources},ensure_ascii=False,indent=2),encoding='utf-8')
print('views',len(views),'source files',len(sources),'source lines',sum(x['lines'] for x in sources))
for mod in mods:
 rows=[x for x in views if x['module']==mod]
 (OUT/('evidence_'+mod+'.txt')).write_text('\n\n'.join(x['path']+'\nTITLES: '+str(x['titles'])+'\nLABELS: '+str(x['labels'])+'\nBUTTONS: '+str(x['buttons'])+'\nLINKS: '+str(x['links'])+'\nFIELDS: '+str(x['fields'])+'\nURLS: '+str(x['urls'])+'\nRULES:\n'+'\n'.join(str(i)+' '+l for i,l in x['messages']) for x in rows),encoding='utf-8')
 print(mod,len(rows))
