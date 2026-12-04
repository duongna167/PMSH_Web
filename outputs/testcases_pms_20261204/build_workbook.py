import json, math, re, collections, datetime, copy, zipfile, xml.etree.ElementTree as ET
from pathlib import Path
from openpyxl import Workbook, load_workbook
from openpyxl.styles import Font, PatternFill, Border, Side, Alignment
from openpyxl.worksheet.table import Table, TableStyleInfo
from openpyxl.worksheet.hyperlink import Hyperlink
from openpyxl.worksheet.datavalidation import DataValidation
from openpyxl.formatting.rule import FormulaRule
from openpyxl.workbook.properties import CalcProperties
from openpyxl.utils import get_column_letter
from PIL import Image, ImageDraw, ImageFont
BASE=Path(__file__).resolve().parent
DATA=json.loads((BASE/'testcase_data.json').read_text(encoding='utf8'))
DEST=BASE/'PMS_Test_Cases_5_Menus.xlsx'
FONT='Helvetica Neue'; DARK='233B50'; BLUE='336B87'; GRAY='F2F2F2'; AMBER='FFF5DA'; LIGHT='E9F0F4'
wb=Workbook(); wb.remove(wb.active)
wb._fonts[0].name=FONT; wb._fonts[0].sz=11
wb.calculation=CalcProperties(calcId=191029,calcMode='autoNoTable',fullCalcOnLoad=True,forceFullCalc=True,iterate=True,iterateCount=100,iterateDelta=.001)
wb.properties.title='PMS - Test cases cho 5 menu'; wb.properties.creator='QA'
wb.properties.description='Phân tích tĩnh source. Test case chưa thực thi.'
width_font=ImageFont.truetype('C:/Windows/Fonts/arial.ttf',13)
font_cache={}
char_widths={}
def measure(text,font):
    total=0
    for ch in text:
        key=(font.path,font.size,ch)
        if key not in char_widths: char_widths[key]=font.getlength(ch)
        total+=char_widths[key]
    return total
def pf(size=13,bold=False):
    key=(size,bold)
    if key not in font_cache: font_cache[key]=ImageFont.truetype('C:/Windows/Fonts/'+('arialbd.ttf' if bold else 'arial.ttf'),size)
    return font_cache[key]
def wrap_text(text,pixels,font=width_font):
    out=[]
    for part in str(text or '').split('\n'):
        if not part: out.append(''); continue
        line=''
        for word in part.split(' '):
            candidate=(line+' '+word).strip()
            if measure(candidate,font)<=pixels: line=candidate
            else:
                if line: out.append(line)
                line=word
                while measure(line,font)>pixels and len(line)>1:
                    n=max(1,int(len(line)*pixels/measure(line,font)))
                    while n>1 and measure(line[:n],font)>pixels: n-=1
                    out.append(line[:n]); line=line[n:]
        out.append(line)
    return out

def init_sheet(name,title,last_col):
    ws=wb.create_sheet(name); ws.sheet_view.showGridLines=False; ws.sheet_view.zoomScale=85
    ws.column_dimensions['A'].width=2.83203125
    ws['B2']=title; ws['B2'].font=Font(name=FONT,size=14,bold=True,color=DARK)
    ws['B3']=name; ws['B3'].font=Font(name=FONT,size=10,color='666666')
    ws.row_dimensions[1].height=None; ws.row_dimensions[2].height=24; ws.row_dimensions[3].height=14
    for row in ws.iter_rows(min_row=2,max_row=2,min_col=2,max_col=last_col):
        for c in row: c.border=Border(bottom=Side(style='thin',color='B4C8D4')); c.alignment=Alignment(vertical='center')
    ws.sheet_properties.pageSetUpPr.fitToPage=True
    ws.page_setup.orientation='landscape'; ws.page_setup.paperSize=ws.PAPERSIZE_A3
    ws.page_margins.left=ws.page_margins.right=ws.page_margins.top=ws.page_margins.bottom=.25
    ws.print_options.gridLines=False; ws.print_options.headings=False
    return ws

def fit_rows(ws,start,end,cmin,cmax):
    for r in range(start,end+1):
        n=1
        for c in range(cmin,cmax+1):
            cell=ws.cell(r,c)
            if cell.value is None: continue
            pixels=max(20,ws.column_dimensions[get_column_letter(c)].width*7-10)
            n=max(n,len(wrap_text(cell.value,pixels)))
        ws.row_dimensions[r].height=max(14,n*11.5+6) if n>1 else 14
        if ws.row_dimensions[r].height>409: raise ValueError(f'Row too high {ws.title}!{r}')

def grid(ws,headers,rows,widths,table_name,freeze='C7'):
    end=6+len(rows); last=len(headers)+1
    for i,width in enumerate(widths,2): ws.column_dimensions[get_column_letter(i)].width=width
    for j,h in enumerate(headers,2): ws.cell(6,j,h)
    for r,row in enumerate(rows,7):
        for c,v in enumerate(row,2): ws.cell(r,c,v)
    for row in ws.iter_rows(min_row=5,max_row=end,min_col=2,max_col=last):
        for c in row:
            c.font=Font(name=FONT,size=10,color='202A32'); c.alignment=Alignment(vertical='center',wrap_text=True)
            if c.row>=7 and c.row%2==0: c.fill=PatternFill('solid',fgColor='F8FAFB')
    for c in ws[6][1:last]:
        c.font=Font(name=FONT,size=10,bold=True,color=DARK); c.fill=PatternFill('solid',fgColor=GRAY)
        c.alignment=Alignment(horizontal='center',vertical='center',wrap_text=True)
        c.border=Border(bottom=Side(style='thin',color='B4C8D4'))
    ws.row_dimensions[6].height=30
    table=Table(displayName=table_name,ref=f'B6:{get_column_letter(last)}{end}')
    table.tableStyleInfo=TableStyleInfo(name='TableStyleLight1',showFirstColumn=False,showLastColumn=False,showRowStripes=False,showColumnStripes=False)
    ws.add_table(table); ws.freeze_panes=freeze; ws.print_title_rows='1:6'
    fit_rows(ws,7,end,2,last)
    return end

summary=init_sheet('Tong_quan','Bộ test PMS cho 5 menu',11)
for col,w in {'B':34,'C':12,'D':13,'E':15,'F':12,'G':12,'H':12,'I':12,'J':18,'K':17}.items(): summary.column_dimensions[col].width=w
summary['B5']='Ngày lập: 04/12/2026. D trong test case là Business Date của môi trường.'
summary['B5'].font=Font(name=FONT,size=10,italic=True,color='666666')
sheet_map=[('Room Management','Room Management'),('House Keeping','House Keeping'),('Cashiering','Cashiering'),('Night Audit','Night Audit'),('Miscellaneous','Miscellaneous'),('Chung và liên thông','Chung_lien_thong')]
headers=['Menu / nhóm','Tổng test','Not Run','In Progress','Pass','Fail','Blocked','N/A','Đã có kết quả','Pass rate']
for c,h in enumerate(headers,2): summary.cell(6,c,h)
cache={}; sheet_ranges={}
case_headers=['Test Case ID','Màn hình / popup','Nhóm test','Ưu tiên','Nội dung cần test','Tiền điều kiện','Dữ liệu test','Các bước thực hiện','Kết quả mong đợi','Cơ sở test','Trạng thái','Kết quả thực tế','Bug ID / link','Người test','Ngày test','Tham chiếu mã nguồn','Ghi chú']
widths=[17,31,22,9,43,54,47,72,79,24,17,58,28,20,15,80,48]
case_sheets=[]
for idx,(menu,name) in enumerate(sheet_map,1):
    ws=init_sheet(name,'Test cases - '+menu,18); case_sheets.append(name)
    records=[x for x in DATA['cases'] if (x['menu']==menu if name!='Chung_lien_thong' else x['menu'] in ['Kiểm thử chung','Liên thông'])]
    records.sort(key=lambda x:(x['sid'],0 if x['group']=='Smoke' else 1,int(x['id'].split('-')[-1])))
    rows=[[x[k] for k in ['id','screen','group','priority','title','pre','data','steps','expected','basis','status','actual','bug','tester','date','ref','note']] for x in records]
    end=grid(ws,case_headers,rows,widths,'Cases'+str(idx),'D7'); sheet_ranges[name]=(7,end)
    ws['B5']=f'{len(rows)} test case. Lọc cột Màn hình / popup và Ưu tiên để chọn bài cần chạy.'
    ws['B5'].font=Font(name=FONT,size=10,italic=True,color='666666'); ws['B5'].alignment=Alignment(wrap_text=False)
    for row in ws.iter_rows(min_row=7,max_row=end,min_col=12,max_col=16):
        for c in row: c.fill=PatternFill('solid',fgColor=AMBER)
    for c in ws['R'][6:end]: c.fill=PatternFill('solid',fgColor='FFFAEE')
    for col in ['B','E','K','L','O','P']:
        for c in ws[col][6:end]: c.alignment=Alignment(horizontal='center',vertical='center',wrap_text=True)
    for c in ws['P'][6:end]: c.number_format='dd/mm/yyyy'
    dv=DataValidation(type='list',formula1='"Not Run,In Progress,Pass,Fail,Blocked,N/A"',allow_blank=False)
    dv.errorTitle='Trạng thái không hợp lệ'; dv.error='Chọn trạng thái trong danh sách.'; dv.showErrorMessage=True; dv.errorStyle='stop'
    ws.add_data_validation(dv); dv.add(f'L7:L{end}')
    pdv=DataValidation(type='list',formula1='"P0,P1,P2"',allow_blank=False); pdv.showErrorMessage=True; ws.add_data_validation(pdv); pdv.add(f'E7:E{end}')
    ddv=DataValidation(type='date',operator='between',formula1='DATE(2020,1,1)',formula2='DATE(2099,12,31)',allow_blank=True)
    ddv.showErrorMessage=True; ddv.error='Nhập ngày Excel hợp lệ từ 2020 đến 2099.'; ws.add_data_validation(ddv); ddv.add(f'P7:P{end}')
    for status,fill,color in [('Fail','FCE8E6','9C1C20'),('Pass','E7F1EA','245C38'),('Blocked','FFF0D0','9C6200'),('In Progress','E5EFF8','24516B')]:
        ws.conditional_formatting.add(f'L7:L{end}',FormulaRule(formula=[f'L7="{status}"'],fill=PatternFill('solid',fgColor=fill),font=Font(name=FONT,color=color,bold=True)))
    ws.conditional_formatting.add(f'E7:E{end}',FormulaRule(formula=['E7="P0"'],font=Font(name=FONT,color='9C1C20',bold=True)))
    ws.conditional_formatting.add(f'N7:N{end}',FormulaRule(formula=['AND($L7="Fail",$N7="")'],fill=PatternFill('solid',fgColor='FCE8E6')))
    row=idx+6; summary.cell(row,2,menu)
    dollar='$'; r_id=f"'{name}'!{dollar}B{dollar}7:{dollar}B{dollar}{end}"; r_status=f"'{name}'!{dollar}L{dollar}7:{dollar}L{dollar}{end}"
    summary.cell(row,3,f'=COUNTIFS({r_id},"<>")'); cache[f'Tong_quan!C{row}']=len(rows)
    for col in range(4,10):
        letter=get_column_letter(col); label=summary.cell(6,col).value
        summary.cell(row,col,f'=COUNTIFS({r_id},"<>",{r_status},{letter}$6)'); cache[f'Tong_quan!{letter}{row}']=len(rows) if label=='Not Run' else 0
    summary.cell(row,10,f'=SUM(F{row}:I{row})'); cache[f'Tong_quan!J{row}']=0
    summary.cell(row,11,f'=IFERROR(F{row}/SUM(F{row}:G{row}),"n.a.")'); cache[f'Tong_quan!K{row}']='n.a.'
summary['B13']='Tổng cộng'
for col in range(3,11):
    letter=get_column_letter(col); summary.cell(13,col,f'=SUM({letter}7:{letter}12)'); cache[f'Tong_quan!{letter}13']=DATA['stats']['total'] if col in [3,4] else 0
summary['K13']='=IFERROR(F13/SUM(F13:G13),"n.a.")'; cache['Tong_quan!K13']='n.a.'
for row in summary.iter_rows(min_row=6,max_row=13,min_col=2,max_col=11):
    for c in row:
        c.font=Font(name=FONT,size=10,bold=c.row in [6,13],color=DARK if c.row in [6,13] else '202A32')
        c.alignment=Alignment(horizontal='left' if c.column==2 else 'right',vertical='center',wrap_text=True)
        if c.row==6: c.fill=PatternFill('solid',fgColor=GRAY); c.alignment=Alignment(horizontal='center',vertical='center',wrap_text=True)
        if c.row==13: c.border=Border(top=Side(style='thin',color=BLUE)); c.fill=PatternFill('solid',fgColor=LIGHT)
summary.row_dimensions[6].height=28
for r in range(7,14): summary.row_dimensions[r].height=18; summary.cell(r,11).number_format='0.0%'
summary.conditional_formatting.add('G7:G13',FormulaRule(formula=['G7>0'],fill=PatternFill('solid',fgColor='FCE8E6'),font=Font(name=FONT,color='9C1C20',bold=True)))

notes=[
('Phạm vi và cách dùng',True),
('51 mục menu hiện hành. Danh mục gồm 60 màn / nhóm popup và 2 nhóm kiểm thử chung, liên thông.',False),
('Nguồn phân tích: cấu trúc solution .NET 9, layout menu, view, controller, service, DTO và SQL có trong repo.',False),
('Đã khảo sát 16 project; đi sâu 5 menu cùng các luồng AR, Billing và E-Invoice được gọi từ menu.',False),
('Bộ test được lập từ phân tích tĩnh. Chưa chạy ứng dụng, DB, provider hóa đơn hoặc thiết bị đầu đọc.',False),
('Bắt đầu tại Danh_muc_man để xem từng màn có trường, nút và bao nhiêu test. Lọc sheet menu theo màn để thực thi.',False),
('Chuẩn bị Du_lieu, thay mã fixture bằng ID thực của môi trường test, ghi baseline và bằng chứng trước thao tác.',False),
('Ưu tiên chạy',True),
('P0: mở màn, quyền, số dư/doanh thu, posting, checkout, chốt ngày, phát hành hóa đơn và thay đổi thẻ/bữa.',False),
('P1: bộ lọc, validation, chi tiết, trạng thái, lỗi kết nối, xuất dữ liệu. P2: layout, dữ liệu lớn và phần mở rộng.',False),
('Chạy Room Management, House Keeping, Cashiering, Miscellaneous trước. Chạy Night Audit cuối trên snapshot riêng.',False),
('E-Invoice dùng provider sandbox/mock. Bài yêu cầu đầu đọc hoặc giả lập lỗi ghi DB cần môi trường QA tương ứng.',False),
('Ghi kết quả',True),
('Điền Trạng thái, Kết quả thực tế, Bug ID/link, Người test, Ngày test. Mỗi ID là một bài, ghi đủ biến thể trong bài.',False),
('Not Run: chưa chạy. In Progress: đang chạy. Pass/Fail: có kết quả. Blocked: thiếu điều kiện. N/A: không áp dụng có lý do.',False),
('Đã có kết quả gồm Pass, Fail, Blocked, N/A. Pass rate = Pass / (Pass + Fail), chưa có lượt chạy thì n.a.',False),
('Nếu một biến thể lỗi, đặt Fail và ghi rõ biến thể. Không đánh Pass dựa riêng vào toast hoặc icon Success.',False),
('Cơ sở và điểm cần xác minh',True),
('Chức năng trong code: có luồng/validation để test. Đây là mục tiêu kiểm thử, chưa chứng nhận chức năng đang chạy đúng.',False),
('Đề xuất kiểm thử: bài rủi ro/biên/quyền/khôi phục. Cần xác minh: UI hoặc quy tắc có điểm chưa rõ trong source.',False),
('Can_xac_minh ghi các điểm nghi ngờ và thiếu triển khai. Các mục này chưa được kết luận là lỗi runtime.',False),
('Một số report phụ thuộc stored procedures/config không đầy đủ trong repo. Chốt công thức và enum với BA/DBA.',False),
('File có bảng lọc, dropdown kết quả, cố định ID/màn/header và tổng hợp trạng thái bằng công thức Excel.',False),
('Công thức tổng hợp đã kiểm tra tham chiếu và kết quả ban đầu; chưa kiểm tra tính toán trong ứng dụng Excel thực tế.',False)
]
for r,(txt,ishead) in enumerate(notes,16):
    summary.cell(r,2,txt); summary.cell(r,2).font=Font(name=FONT,size=10,bold=ishead,color=DARK if ishead else '202A32')
    summary.cell(r,2).alignment=Alignment(vertical='center',wrap_text=False)
    summary.row_dimensions[r].height=20 if ishead else 16
    if ishead:
        summary.cell(r,1,'x'); summary.cell(r,1).font=Font(name=FONT,size=10,color='D0D0D0')
        for c in range(2,12): summary.cell(r,c).fill=PatternFill('solid',fgColor=LIGHT)
summary.print_area=f'B2:K{15+len(notes)}'; summary.page_setup.fitToWidth=1; summary.page_setup.fitToHeight=0

inv=init_sheet('Danh_muc_man','Danh mục màn hình và phạm vi kiểm thử',11)
inv_rows=[]
for s in DATA['screens']:
    labels='; '.join(dict.fromkeys(s['labels'])) or 'Xem nội dung test case của màn.'
    buttons='; '.join(dict.fromkeys(s['buttons'])) or 'Theo menu và test case.'
    inv_rows.append([s['id'],s['menu'],s['name'],s['scope'],s['right'] or 'Theo luồng cha / cần xác minh',labels,buttons,len([x for x in DATA['cases'] if x['sid']==s['id']]),s['view'],s['note']])
end=grid(inv,['Mã màn','Menu','Màn hình / popup','Phạm vi','Mã quyền','Trường / dữ liệu chính','Nút / thao tác','Số test','View tham chiếu','Ghi chú'],inv_rows,[14,24,40,34,44,92,74,12,82,70],'ScreenInventory','E7')
inv['B5']='50 mục menu có luồng mở và 1 mục Update Room Status cần xác minh. Các popup/màn mở rộng được ghi riêng.'
inv['B5'].font=Font(name=FONT,size=10,italic=True,color='666666'); inv['B5'].alignment=Alignment(wrap_text=False)
for r,s in enumerate(DATA['screens'],7):
    sh=next((n for m,n in sheet_map if m==s['menu']),'Chung_lien_thong')
    inv.cell(r,4).hyperlink=Hyperlink(ref=inv.cell(r,4).coordinate,location=f"'{sh}'!B6",display=s['name']); inv.cell(r,4).font=Font(name=FONT,size=10,color=BLUE,underline='single')
    inv.cell(r,9).number_format='0'

ds=init_sheet('Du_lieu','Dữ liệu và điều kiện chuẩn bị trước khi test',6)
end=grid(ds,['Mã dữ liệu','Nhóm','Fixture đề xuất','Thiết lập và đối chiếu','Lưu ý thực thi'],DATA['datasets'],[18,28,100,100,84],'TestData','D7')
ds['B5']='Các mã QA và số liệu là fixture đề xuất, không phải dữ liệu thật. Đổi sang ID của môi trường trước khi chạy.'
ds['B5'].font=Font(name=FONT,size=10,italic=True,color='666666'); ds['B5'].alignment=Alignment(wrap_text=False)

gap=init_sheet('Can_xac_minh','Điểm cần xác minh khi thực thi',9)
end=grid(gap,['Mã','Menu','Màn / chức năng','Dấu hiệu trong source','Cách xác minh','Tiêu chí cần chốt','Tham chiếu','Phân loại'],DATA['gaps'],[15,23,38,92,88,88,100,32],'ReviewPoints','E7')
gap['B5']='Các điểm này được phát hiện qua source. Chạy lại trong môi trường test trước khi kết luận bug.'
gap['B5'].font=Font(name=FONT,size=10,italic=True,color='666666'); gap['B5'].alignment=Alignment(wrap_text=False)

order=['Tong_quan','Danh_muc_man']+case_sheets+['Du_lieu','Can_xac_minh']
wb._sheets=[wb[n] for n in order]; wb.active=0
for ws in wb:
    if ws.title!='Tong_quan': ws.print_area='A1'
wb.save(DEST)
(BASE/'formula_cache.json').write_text(json.dumps(cache,ensure_ascii=False),encoding='utf8')
(BASE/'build_meta.json').write_text(json.dumps({'file':str(DEST),'sheets':order,'case_ranges':sheet_ranges,'cases':len(DATA['cases'])},ensure_ascii=False,indent=2),encoding='utf8')
print(json.dumps({'file':str(DEST),'cases':len(DATA['cases']),'sheets':len(order),'sizes':{n:wb[n].max_row for n in order}},ensure_ascii=False))
