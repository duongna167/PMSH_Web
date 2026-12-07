from pathlib import Path
import json,sys,math,re,zipfile,os,subprocess,collections
from lxml import etree as ET
from PIL import Image,ImageFont,ImageDraw
from openpyxl import load_workbook
from openpyxl.utils import get_column_letter
sys.stdout.reconfigure(encoding='utf-8')
P=Path(__file__).parent.resolve();m=json.loads((P/'build_meta.json').read_text(encoding='utf-8'));d=json.loads((P/'full_testcase_data.json').read_text(encoding='utf-8'))
F=Path(m['file']);w=load_workbook(F);wc=load_workbook(F,data_only=True)
font=ImageFont.truetype('C:/Windows/Fonts/arial.ttf',13)
bold=ImageFont.truetype('C:/Windows/Fonts/arialbd.ttf',13)
cache={}
def measure(x,f):
 total=0
 for c in x:
  key=(c,f.path)
  if key not in cache:cache[key]=f.getlength(c)
  total+=cache[key]
 return total
def linecount(value,px,f):
 n=0
 for para in str(value).split('\n'):
  line='';n+=1
  for word in para.split(' '):
   candidate=(line+' '+word).strip()
   if measure(candidate,f)<=px:line=candidate;continue
   if line:n+=1
   line=word
   while measure(line,f)>px and len(line)>1:
    k=max(1,int(len(line)*px/measure(line,f)))
    while k>1 and measure(line[:k],f)>px:k-=1
    line=line[k:];n+=1
 return n

# Fit the saved native cells using measured text at their final widths.
S='{http://schemas.openxmlformats.org/spreadsheetml/2006/main}'
replacements={};heights={};single=[]
with zipfile.ZipFile(F) as z:
 for idx,s in enumerate(w,1):
  part=f'xl/worksheets/sheet{idx}.xml';root=ET.fromstring(z.read(part));heights[s.title]={}
  for row in root.findall(S+'sheetData/'+S+'row'):
   r=int(row.get('r'))
   if r<6:continue
   maxlines=1
   for cell in s[r]:
    if cell.value is None or cell.data_type=='f':continue
    width=s.column_dimensions[cell.column_letter].width
    px=max(25,width*7-4)
    f=bold if cell.font.bold else font
    count=linecount(cell.value,px,f) if cell.alignment.wrap_text else 1
    maxlines=max(maxlines,count)
   h=14 if maxlines==1 else min(409,maxlines*12+4)
   row.set('ht',str(h));row.set('customHeight','1');heights[s.title][str(r)]=h
   if maxlines==1:single.append(f'{s.title}!B{r}:{get_column_letter(s.max_column)}{r}')
  replacements[part]=ET.tostring(root,encoding='utf-8',xml_declaration=True)
 # Excel opens on the summary sheet.
 wbroot=ET.fromstring(z.read('xl/workbook.xml'))
 for v in wbroot.findall(S+'bookViews/'+S+'workbookView'):v.set('activeTab','0')
 replacements['xl/workbook.xml']=ET.tostring(wbroot,encoding='utf-8',xml_declaration=True)
 temp=F.with_suffix('.fit.xlsx')
 with zipfile.ZipFile(temp,'w',zipfile.ZIP_DEFLATED) as dest:
  for item in z.infolist():dest.writestr(item,replacements.get(item.filename,z.read(item.filename)))
os.replace(temp,F)
(P/'fit_meta.json').write_text(json.dumps({'heights':heights,'single':single}),encoding='utf-8')

# Use the bundled skill formatters, with a Windows compatibility shim only.
skill=Path('C:/Users/LapTrinh-PC/.codex/plugins/cache/openai-primary-runtime/spreadsheets/26.1203.11240/skills/spreadsheets/container_tools')
wrapper=P/'run_skill_tool.py'
wrapper.write_text("import os,sys,runpy\nif not hasattr(os,'fchmod'):os.fchmod=lambda fd,mode:None\ntool=sys.argv[1];sys.argv=sys.argv[1:];runpy.run_path(tool,run_name='__main__')\n",encoding='utf-8')
args=[sys.executable,str(wrapper),str(skill/'set_default_font.py'),str(F),'--middle']
for s in w.sheetnames:args+=['--print-support',s]
subprocess.run(args,check=True)
w=load_workbook(F);wc=load_workbook(F,data_only=True)
assert w.active.title=='Tong_quan'
assert w.calculation.calcMode=='autoNoTable' and w.calculation.iterate and w.calculation.iterateCount==100 and w.calculation.iterateDelta==.001
ids=[];statuses=collections.Counter();byid={c['id']:c for c in d['cases']}
for name,(start,end) in m['caseRanges'].items():
 s=w[name];assert s.freeze_panes=='D7',(name,s.freeze_panes)
 assert len(s.tables)==1 and list(s.tables.values())[0].autoFilter is not None
 assert any(f'K7:K{end}' in str(v.sqref) for v in s.data_validations.dataValidation),name
 assert len(s.conditional_formatting)>=2
 for r in range(start,end+1):
  cid=s.cell(r,2).value;ids.append(cid);case=byid[cid]
  assert all(s.cell(r,c).value for c in range(2,12)),(name,r,'missing field')
  assert s.cell(r,8).value==case['steps'] and s.cell(r,9).value==case['expected'],cid
  assert s.cell(r,4).value in ['P0','P1','P2']
  assert s.cell(r,11).value==case['status'];statuses[case['status']]+=1
  assert all(s.cell(r,c).value is None for c in range(12,16)),(cid,'execution result filled')
  assert s.cell(r,2).value not in ['MI-04','MI-05']
assert len(ids)==len(set(ids))==len(d['cases'])
expected_statuses=collections.Counter(c['status'] for c in d['cases'])
assert statuses==expected_statuses,statuses
for s in w:
 assert not s.sheet_view.showGridLines
 assert s['B2'].font.sz==14 and s['B3'].value==s.title
 assert not s.merged_cells.ranges
 assert s.page_setup.orientation=='landscape'
 for row in s:
  for c in row:
   assert c.data_type!='e',(s.title,c.coordinate,c.value)
totalrow=7+len(m['caseRanges'])
assert wc['Tong_quan'][f'C{totalrow}'].value==len(ids)
assert wc['Tong_quan'][f'E{totalrow}'].value==expected_statuses['Not Run'] and wc['Tong_quan'][f'H{totalrow}'].value==expected_statuses['Blocked']
assert wc['Tong_quan'][f'F{totalrow}'].value==wc['Tong_quan'][f'G{totalrow}'].value==0
assert len(d['screens'])==205
assert all(any(c['sid']==s['id'] for c in d['cases']) for s in d['screens'])
assert not any(c['menu'] in ['Admin','Administration','Report'] for c in d['cases'])
assert not any(c['sid'] in ['MI-04','MI-05'] for c in d['cases'])
assert not d['uncovered']

# Rà soát độc lập tất cả leaf menu hiện hành từ layout.
from html.parser import HTMLParser
raw=(P.parents[1]/'WebApp/Views/Shared/_Layout.cshtml').read_text(encoding='utf-8-sig')
raw=re.sub(r'@\*.*?\*@|<!--.*?-->','',raw,flags=re.S)
class MenuParser(HTMLParser):
 def __init__(self):super().__init__();self.in_nav=False;self.anchor=None;self.menu='';self.items=[]
 def handle_starttag(self,tag,attrs):
  attrs=dict(attrs)
  if tag=='nav' and 'navbar' in attrs.get('class','').split():self.in_nav=True
  if self.in_nav and tag=='a':self.anchor={'classes':attrs.get('class','').split(),'text':''}
 def handle_data(self,value):
  if self.anchor is not None:self.anchor['text']+=value
 def handle_endtag(self,tag):
  if tag=='a' and self.anchor is not None:
   label=' '.join(self.anchor['text'].split());classes=self.anchor['classes']
   if 'nav-link' in classes:
    self.menu=label
    if label=='HOME':self.items.append((label,label))
   elif self.menu and 'dropdown-submenu-toggle' not in classes:self.items.append((self.menu,label))
   self.anchor=None
  if tag=='nav':self.in_nav=False
parser=MenuParser();parser.feed(raw);menuAudit=[]
mapping={
 'HOME':{'HOME':'HOME-01'},
 'PROFILE':dict(zip(['Individual','Company','Travel Agent','Source','Group','Contact','Search Profile','Export Profile by date','Export Profile to Excel','Export Data to .CSV'],['PR-01','PR-02','PR-03','PR-04','PR-05','PR-06','PR-07','PR-08','PR-09','PR-10'])),
 'RESERVATION':dict(zip(['New Reservation','Search Reservation','Search Group Reservation','New Group Reservation','Room Assignment','Over Booking','Allotment Search','Allotment Type','Allotment Stage','Allotment Report'],['RS-01','RS-02','RS-04','RS-03','FD-05','RS-07','RS-08','RS-09','RS-10','RS-11'])),
 'FRONTDESK':dict(zip(['Trace Search','Arrivals','Check Out Today','Guest In House','Room Assignment','Account Management','Wake Up Calls','Telephone Book','Posting To Room','Lost And Found','Process FO Status','Dialing Information','Create Message'],['FD-04','FD-01','FD-02','FD-03','FD-05','FD-06','FD-07','FD-08','FD-09','FD-13','FD-10','FD-11','FD-12'])),
 'ROOM MANAGEMENT':dict(zip(['Room Availability','House Status','Room Control Panel','Room Facility','Room Plan','Floor Plan','Room Status','Discrepancy','Out Of Order','Item List','Item Daily Inventory','Item Availability'],[f'RM-{i:02}' for i in range(1,13)])),
 'HOUSE KEEPING':dict(zip(['Task Assignment','Room Attendant Daily Worksheet','Task Sheet Status','Update Room Status','Make up Service Room','Guest Service Status','Attendant Point','HKP Status','PostingMinibar'],[f'HK-{i:02}' for i in range(1,10)])),
 'CASHIERING':dict(zip(['Posting Journal','Cashier Audit','Folio History','Exchange Rate','Exchange Currency','Exchange Report','AR Opening Balance','Search Account Receivable','Aging Level','AR Type','AR Traces','AR Payment Report','Guest in House','Property E-Invoice','Provider Management','Invoice Request Preview','E Invoice Management'],[f'CA-{i:02}' for i in range(1,18)])),
 'MISCELLANEOUS':{"Guest's meal card":'MI-01','Guest meal management':'MI-02','Meal Report':'MI-03'},
 'NIGHT AUDIT':dict(zip(['Room Rate','Recalculate Room Revenue','Fixed Charge','Map Transaction Code','Posting Room','Export Revenue','Export Revenue By Market','Export Revenue (Sun System format)','Export Revenue By Invoice','Run Night Audit'],[f'NA-{i:02}' for i in range(1,11)])),
 'SECURITY':dict(zip(['User of group','Function List','Users Management','Password History','User mapping','User mapping by group'],[f'SC-{i:02}' for i in range(1,7)]))
}
for n in range(1,6):mapping['FRONTDESK']['Report of staying - form'+str(n)]=f'FD-R{n:02}'
for menu,label in parser.items:
 if menu in ['ADMIN','REPORT']:continue
 sid=mapping.get(menu,{}).get(label)
 assert sid,(menu,label)
 assert sid in {s['id'] for s in d['screens']},sid
 menuAudit.append({'menu':menu,'item':label,'screen_id':sid,'cases':sum(c['sid']==sid for c in d['cases'])})
assert all(a['cases']>0 for a in menuAudit)

# Sheet previews, all rendered using artifact-tool. A contact sheet is only for visual review.
files=m['previews'];assert len(files)==len(w.sheetnames),(len(files),len(w.sheetnames))
thumbs=[]
for fp in files:
 im=Image.open(fp).convert('RGB');im.thumbnail((1000,310))
 card=Image.new('RGB',(1020,350),'white');ImageDraw.Draw(card).text((10,5),Path(fp).stem,fill='#233B50',font=bold);card.paste(im,(10,32));thumbs.append(card)
for n in range(0,len(thumbs),6):
 page=Image.new('RGB',(2040,1050),'#e7e7e7')
 for i,im in enumerate(thumbs[n:n+6]):page.paste(im,((i%2)*1020,(i//2)*350))
 page.save(P/f'contact_{n//6+1}.png')

report={'cases':len(ids),'screens_and_entries':len(d['screens']),'menu_entries':len(menuAudit),'menus':list(mapping),'source_views':len(d['coverage']),'excluded_admin_views':2,'statuses':dict(statuses),'unique_ids':True,'mandatory_columns':True,'all_source_views_classified':True,'all_enabled_menu_entries_mapped':True,'status_dropdowns':True,'freeze_panes':'D7','summary_mutation_checked_in_artifact_engine':True,'native_excel_checked':False,'previews':len(files),'file':str(F)}
(P/'validation_report.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
(P/'menu_coverage.json').write_text(json.dumps(menuAudit,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(report,ensure_ascii=False,indent=2))
args=[sys.executable,str(wrapper),str(skill/'check_style.py'),str(F),'--middle']
for title in m['titles']:args+=['--title',title]
for gutter in m['gutters']:args+=['--gutter',gutter]
for header in m['headers']:args+=['--neutral-header',header]
for s in w.sheetnames:args+=['--print-support',s]
subprocess.run(args,check=True)
subprocess.run([sys.executable,str(skill/'check_formulas.py'),str(F)],check=True)
subprocess.run([sys.executable,str(skill/'check_worksheet_order.py'),str(F)],check=True)
