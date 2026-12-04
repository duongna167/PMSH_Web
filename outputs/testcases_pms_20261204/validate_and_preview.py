import json,re,zipfile,math,collections,xml.etree.ElementTree as ET
from pathlib import Path
from openpyxl import load_workbook
from openpyxl.utils import get_column_letter
from PIL import Image,ImageDraw,ImageFont
P=Path(__file__).resolve().parent
F=P/'PMS_Test_Cases_5_Menus.xlsx'
meta=json.loads((P/'build_meta.json').read_text(encoding='utf8'))
data=json.loads((P/'testcase_data.json').read_text(encoding='utf8'))
w=load_workbook(F)
assert len(w.sheetnames)==10
assert w.active.title=='Tong_quan'
assert w.calculation.calcMode=='autoNoTable' and w.calculation.iterate and w.calculation.iterateCount==100
seen=[]; refs=[]
for name,(start,end) in meta['case_ranges'].items():
    s=w[name]; assert s.freeze_panes=='D7'; assert len(s.tables)==1
    assert any('L7:L'+str(end) in str(x.sqref) for x in s.data_validations.dataValidation)
    for r in range(start,end+1):
        assert all(s.cell(r,c).value for c in range(2,13)),(name,r,'required')
        assert s.cell(r,12).value=='Not Run'
        assert all(s.cell(r,c).value is None for c in range(13,17))
        assert s.cell(r,5).value in ['P0','P1','P2']
        seen.append(s.cell(r,2).value)
        refs.extend(str(s.cell(r,17).value).split('\n'))
assert len(seen)==len(set(seen))==723
assert set(seen)=={x['id'] for x in data['cases']}
for s in w:
    assert not s.sheet_view.showGridLines
    assert not s.merged_cells.ranges
    for row in s:
        for c in row:
            assert c.data_type!='e',(s.title,c.coordinate,c.value)
    assert s['B2'].font.sz==14 and s['B3'].value==s.title
for r in range(7,w['Danh_muc_man'].max_row+1):
    h=w['Danh_muc_man'].cell(r,4).hyperlink
    assert h and h.location and '!B6' in h.location
    sid=w['Danh_muc_man'].cell(r,2).value
    assert w['Danh_muc_man'].cell(r,9).value==sum(x['sid']==sid for x in data['cases'])
root=P.parent.parent
for ref in refs:
    for part in ref.split('; '):
        part=part.split(':')[0]
        if part.endswith(('.cs','.cshtml')): assert (root/part.replace('\\','/')).exists(),part

def calc(coord,memo=None):
    memo={} if memo is None else memo
    if coord in memo:return memo[coord]
    val=w['Tong_quan'][coord].value
    if not isinstance(val,str) or not val.startswith('='):return val
    m=re.fullmatch(r'=COUNTIFS\(\x27([^\x27]+)\x27!\$B\$7:\$B\$(\d+),"<>"(?:,\x27([^\x27]+)\x27!\$L\$7:\$L\$(\d+),([D-I])\$6)?\)',val)
    if m:
        sheet,end,other,other_end,col=m.groups(); s=w[sheet]
        assert not other or (other==sheet and other_end==end)
        result=sum(s.cell(r,2).value not in [None,''] and (not col or s.cell(r,12).value==w['Tong_quan'][col+'6'].value) for r in range(7,int(end)+1))
    elif m:=re.fullmatch(r'=SUM\(([A-Z]+)(\d+):([A-Z]+)(\d+)\)',val):
        c1,r1,c2,r2=m.groups()
        from openpyxl.utils import column_index_from_string as ci
        result=sum(calc(get_column_letter(c)+str(r),memo) for r in range(int(r1),int(r2)+1) for c in range(ci(c1),ci(c2)+1))
    elif m:=re.fullmatch(r'=IFERROR\(F(\d+)/SUM\(F\d+:G\d+\),"n.a."\)',val):
        r=m.group(1); a=calc('F'+r,memo); b=calc('G'+r,memo); result=a/(a+b) if a+b else 'n.a.'
    else: raise ValueError('Unsupported validation formula '+val)
    memo[coord]=result; return result
values={c.coordinate:calc(c.coordinate) for row in w['Tong_quan'] for c in row if c.data_type=='f'}
assert values=={k.split('!')[1]:v for k,v in json.loads((P/'formula_cache.json').read_text(encoding='utf8')).items()}
assert values['C13']==723 and values['D13']==723 and values['K13']=='n.a.'
# Evaluate the saved formulas with independent test mutations. Excel-native execution is not claimed.
s=w['Room Management']; s['L7']='Pass'; assert calc('F7')==1 and calc('D7')==143 and calc('K7')==1
s['L8']='Fail'; assert calc('G7')==1 and calc('K7')==.5 and calc('J13')==2
s['B7']=None; assert calc('C7')==143 and calc('F7')==0
s['B7']=next(x['id'] for x in data['cases'] if x['sid']=='RM-01' and x['group']=='Smoke')
s['L7']=s['L8']='Not Run'; assert calc('C13')==calc('D13')==723
# Add display caches to the existing package without altering formulas or styles.
ns={'m':'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
ET.register_namespace('',ns['m'])
with zipfile.ZipFile(F) as z: entries={i.filename:(i,z.read(i.filename)) for i in z.infolist()}
key='xl/worksheets/sheet1.xml'; info,raw=entries[key]; tree=ET.fromstring(raw)
for cell in tree.findall('.//m:sheetData/m:row/m:c',ns):
    addr=cell.attrib['r']
    if addr not in values:continue
    node=cell.find('m:v',ns)
    if node is None: node=ET.SubElement(cell,'{'+ns['m']+'}v')
    value=values[addr]
    if isinstance(value,str):cell.set('t','str');node.text=value
    else:cell.pop('t',None) if hasattr(cell,'pop') else cell.attrib.pop('t',None);node.text=str(value)
entries[key]=(info,ET.tostring(tree,encoding='utf-8',xml_declaration=True))
tmp=F.with_suffix('.tmp')
with zipfile.ZipFile(tmp,'w',zipfile.ZIP_DEFLATED) as z:
    for name,(info,raw) in entries.items():z.writestr(info,raw)
tmp.replace(F)
actual=load_workbook(F,data_only=True)
assert actual['Tong_quan']['C13'].value==723 and actual['Tong_quan']['K13'].value=='n.a.'
assert load_workbook(F)['Tong_quan']['K13'].data_type=='f'

char_cache={}; font_cache={}
def font(size=13,bold=False):
    key=(size,bold)
    if key not in font_cache:font_cache[key]=ImageFont.truetype('C:/Windows/Fonts/'+('arialbd.ttf' if bold else 'arial.ttf'),size)
    return font_cache[key]
def measure(text,f):
    total=0
    for ch in text:
        k=(ch,f.size,f.path)
        if k not in char_cache:char_cache[k]=f.getlength(ch)
        total+=char_cache[k]
    return total

def wrap(text,width,f):
    out=[]
    for part in str('' if text is None else text).split('\n'):
        line=''
        for word in part.split(' '):
            v=(line+' '+word).strip()
            if measure(v,f)>width and line:out.append(line);line=word
            else:line=v
            while measure(line,f)>width and len(line)>1:
                n=max(1,int(len(line)*width/measure(line,f)))
                out.append(line[:n]);line=line[n:]
        out.append(line)
    return out

def render(name,cols,rows):
    s=actual[name]; styles=load_workbook(F)[name]
    widths=[round(s.column_dimensions[get_column_letter(c)].width*7+5) for c in cols]
    heights=[round((s.row_dimensions[r].height or 15)*4/3) for r in rows]
    image=Image.new('RGB',(sum(widths)+40,sum(heights)+70),'white'); d=ImageDraw.Draw(image)
    d.text((20,10),name,font=font(17,True),fill='#233B50')
    y=42
    for r,h in zip(rows,heights):
        x=20
        for i,(c,width) in enumerate(zip(cols,widths)):
            cell=s.cell(r,c); st=styles.cell(r,c); value=cell.value
            fill=st.fill.fgColor.rgb
            if st.fill.patternType=='solid' and isinstance(fill,str):d.rectangle((x,y,x+width,y+h),fill='#'+fill[-6:])
            f=font(19 if r==2 else 13,st.font.bold)
            if value is not None:
                if isinstance(value,float) and st.number_format=='0.0%':value=f'{value:.1%}'
                available=width-10
                if not st.alignment.wrap_text:
                    for j in range(i+1,len(cols)):
                        if s.cell(r,cols[j]).value is not None:break
                        available+=widths[j]
                lines=wrap(value,available,f)
                lineheight=23 if r==2 else 16
                assert len(lines)*lineheight<=h+6,(name,r,c,'preview clipped',len(lines),h)
                yy=y+max(3,(h-len(lines)*lineheight)//2)
                color='#233B50' if r in [2,6] else '#202A32'
                if r>=7 and c==5 and value=='P0':color='#9C1C20'
                if st.font.color and st.font.color.type=='rgb':color='#'+st.font.color.rgb[-6:]
                for line in lines:
                    xx=x+5
                    if st.alignment.horizontal=='center':xx=x+(width-measure(line,f))/2
                    elif st.alignment.horizontal=='right':xx=x+width-5-measure(line,f)
                    d.text((xx,yy),line,font=f,fill=color);yy+=lineheight
            if st.border.bottom and st.border.bottom.style:d.line((x,y+h-1,x+width,y+h-1),fill='#B4C8D4')
            x+=width
        y+=h
    path=P/('preview_'+name.replace(' ','_')+'.png');image.save(path)
    return str(path)
previews=[]
for name in meta['sheets']:
    if name=='Tong_quan':cols=list(range(2,12));rows=list(range(2,40))
    elif name in meta['case_ranges']:cols=[2,3,5,6,9,10,12];rows=[2,3,5,6,7,8,9]
    elif name=='Danh_muc_man':cols=[2,3,4,5,7,8,9];rows=[2,3,5,6,7,8]
    elif name=='Du_lieu':cols=list(range(2,7));rows=[2,3,5,6,7,8,9]
    else:cols=[2,3,4,5,6,7,9];rows=[2,3,5,6,7,8,9]
    previews.append(render(name,cols,rows))
report={'case_count':len(seen),'unique_ids':True,'required_fields':True,'statuses_not_run':True,'formula_reference_and_mutation_checks':True,'cached_summary':values,'previews':previews,'native_excel_checked':False}
(P/'validation_report.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf8')
print(json.dumps({'pass':True,'cases':len(seen),'previews':len(previews),'file_bytes':F.stat().st_size},ensure_ascii=False))
