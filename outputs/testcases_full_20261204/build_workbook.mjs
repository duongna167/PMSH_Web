import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {Workbook,SpreadsheetFile} from '@oai/artifact-tool';
const out=path.dirname(fileURLToPath(import.meta.url));
const data=JSON.parse(await fs.readFile(path.join(out,'full_testcase_data.json'),'utf8'));
const wb=Workbook.create();
const FONT='Helvetica Neue';
const sheets=[];const meta={file:path.join(out,'PMS_Manual_Test_Cases_All_Menus.xlsx'),caseRanges:{},titles:[],headers:[],gutters:[],previews:[]};
const groups=[['He_thong',['He thong'],'Đăng nhập và đổi mật khẩu'],['Home',['Home'],'Trang chủ'],['Profile',['Profile'],'Test case Profile'],['Reservation',['Reservation'],'Test case Reservation và các form Options'],['Billing',['Billing'],'Test case Billing, thanh toán và folio'],['Frontdesk',['Frontdesk'],'Test case Frontdesk và thông báo'],['Room_Management',['Room Management'],'Test case Room Management'],['House_Keeping',['House Keeping'],'Test case House Keeping'],['Cashiering',['Cashiering'],'Test case Cashiering, AR và E-Invoice'],['Miscellaneous',['Miscellaneous'],'Test case thẻ và bữa ăn'],['Night_Audit',['Night Audit'],'Test case Night Audit'],['Security',['Security'],'Test case Security, user và quyền'],['Chung_lien_thong',['Chung','Lien thong'],'Test case dùng chung và liên thông']];
function col(n){let s='';while(n){n--;s=String.fromCharCode(65+n%26)+s;n=Math.floor(n/26);}return s;}
function base(name,title,last){
 const s=wb.worksheets.add(name);sheets.push(s);s.showGridLines=false;
 const width=last;
 s.getRange(`A1:${col(width)}6`).format.font={name:FONT,size:10,color:'#202020'};
 s.getRange('B2').values=[[title]];s.getRange('B2').format.font={name:FONT,size:14,bold:true,color:'#233B50'};
 s.getRange(`B2:${col(width)}2`).format.borders={bottom:{style:'thin',color:'#B4C8D4'}};
 s.getRange('B2').format.rowHeight=24;s.getRange('B3').values=[[name]];
 s.getRange('B3').format.font={name:FONT,size:10,color:'#666666'};
 s.getRange(`B5:${col(width)}5`).format.rowHeight=32;
 s.getRange('A1:A6').format.columnWidth=2.83203125;
 meta.titles.push(`${name}!B2:${col(width)}2`);meta.gutters.push(`${name}!A`);
 return s;
}
function table(s,heads,rows,widths,name){
 const end=6+rows.length;const last=col(heads.length+1);
 s.getRange(`B6:${last}${end}`).values=[heads,...rows];
 const all=s.getRange(`B6:${last}${end}`);all.format.font={name:FONT,size:10,color:'#202020'};
 all.format.verticalAlignment='center';all.format.wrapText=true;
 for(let i=0;i<widths.length;i++)s.getRange(`${col(i+2)}6:${col(i+2)}${end}`).format.columnWidthPx=widths[i];
 all.format.rowHeight=14;
 const t=s.tables.add(`B6:${last}${end}`,true,name);t.style='TableStyleLight1';t.showFilterButton=true;
 const h=s.getRange(`B6:${last}6`);h.format.fill='#F2F2F2';h.format.font={name:FONT,size:10,bold:true,color:'#233B50'};
 h.format.horizontalAlignment='center';h.format.verticalAlignment='center';h.format.rowHeight=30;
 s.freezePanes.freezeRows(6);s.freezePanes.freezeColumns(3);
 meta.headers.push(`${s.name}!B6:${last}6`);
 return end;
}
const summary=base('Tong_quan','Bộ test thủ công PMS: toàn bộ menu ngoài Admin và Report',12);
summary.getRange('B5').values=[['Chưa chạy ứng dụng. Mọi kết quả thực tế và mã lỗi để trống. 18 màn source cũ/chưa rõ lối mở được đặt Blocked.']];summary.getRange('B5:L5').format.rowHeight=30;
const sums=groups.map(([name])=>[name,0,0,0,0,0,0,0,0,0,0]);
table(summary,['Phân hệ / sheet','Tổng ca','P0','Not Run','Pass','Fail','Blocked','Retest','N/A','Đã chạy','Hoàn tất'],sums,[215,90,65,90,75,75,90,80,75,90,100],'SummaryTable');
const catalog=base('Danh_muc_man','Danh mục menu, màn hình và form trong phạm vi',10);
catalog.getRange('B5').values=[['Lọc “Phạm vi” để phân biệt menu hiện hành, form dùng chung và màn source cũ. Mã màn là tiền tố của Test Case ID.']];
const catRows=data.screens.map(s=>[s.id,s.menu,s.name,s.scope,s.nav,groups.find(g=>g[1].includes(s.menu==='Kiểm thử chung'?'Chung':s.menu==='Liên thông'?'Lien thong':s.menu))?.[0]||'',data.cases.filter(c=>c.sid===s.id).length,s.active?'Trong phạm vi':'Cần xác minh lối mở',s.note]);
const catEnd=table(catalog,['Mã màn','Menu','Màn / form','Phạm vi','Đường mở','Sheet test case','Số ca','Tình trạng phạm vi','Ghi chú'],catRows,[105,150,250,240,500,155,75,210,420],'ScreenCatalog');
for(let r=7;r<=catEnd;r++)catalog.getRange(`B${r}:J${r}`).format.rowHeight=52;
for(let idx=0;idx<groups.length;idx++){
 const [name,menus,title]=groups[idx];const cs=data.cases.filter(c=>menus.includes(c.menu));
 const s=base(name,title,16);
 s.getRange('B5').values=[['Lọc theo Màn / form, Ưu tiên hoặc Trạng thái. P0 chạy trước. Nhập kết quả vào các cột Trạng thái đến Ghi chú.']];
 const rows=cs.map(c=>[c.id,c.screen,c.priority,c.title,c.pre,c.data,c.steps,c.expected,c.basis,c.status,c.actual||null,c.bug||null,c.tester||null,c.date||null,c.note||null]);
 const end=table(s,['Test Case ID','Màn / form','Ưu tiên','Tình huống','Tiền điều kiện','Dữ liệu test','Bước thực hiện','Kết quả mong đợi','Căn cứ kỳ vọng','Trạng thái','Kết quả thực tế','Mã lỗi / link lỗi','Người test','Ngày test','Ghi chú'],rows,[155,230,65,300,330,350,560,560,165,130,350,145,140,125,350],`Cases${idx+1}`);
 s.getRange(`K7:P${end}`).format.fill='#FFF5DA';
 s.getRange(`K7:K${end}`).dataValidation={rule:{type:'list',values:['Not Run','Pass','Fail','Blocked','Retest','N/A']}};
 s.getRange(`K7:K${end}`).format.horizontalAlignment='center';
 s.getRange(`O7:O${end}`).setNumberFormat('dd/mm/yyyy');
 for(const [state,fill,color] of [['Fail','#FCE4D6','#9C0006'],['Pass','#E2F0D9','#375623'],['Blocked','#FFF2CC','#7F6000'],['Retest','#DDEBF7','#1F4E78']])
  s.getRange(`K7:K${end}`).conditionalFormats.add('containsText',{text:state,format:{fill,font:{color,bold:true}}});
 s.getRange(`D7:D${end}`).format.horizontalAlignment='center';
 s.getRange(`D7:D${end}`).conditionalFormats.add('containsText',{text:'P0',format:{font:{color:'#9C0006',bold:true}}});
 // Row fitting is applied with measured fonts to the saved XML during validation.
 for(let i=0;i<rows.length;i++){
  const widths=[155,230,65,300,330,350,560,560,165,130,350,145,140,125,350];
  let lines=1;
  rows[i].forEach((x,j)=>{if(x)lines=Math.max(lines,String(x).split('\n').reduce((sum,v)=>sum+Math.max(1,Math.ceil(v.length/(widths[j]/7))),0));});
  s.getRange(`B${i+7}:P${i+7}`).format.rowHeight=Math.max(28,lines*12+6);
 }
 meta.caseRanges[name]=[7,end];
 const r=7+idx;const q=`'${name}'`;const ids=`${q}!$B$7:$B$${end}`;const statuses=`${q}!$K$7:$K$${end}`;
 summary.getRange(`C${r}`).formulas=[[`=COUNTIFS(${ids},"<>")`]];
 summary.getRange(`D${r}`).formulas=[[`=COUNTIFS(${q}!$D$7:$D$${end},"P0",${ids},"<>")`]];
 ['Not Run','Pass','Fail','Blocked','Retest','N/A'].forEach((st,i)=>summary.getRange(`${col(i+5)}${r}`).formulas=[[`=COUNTIFS(${statuses},"${st}",${ids},"<>")`]]);
 summary.getRange(`K${r}`).formulas=[[`=SUM(F${r}:G${r})`]];
 summary.getRange(`L${r}`).formulas=[[`=IFERROR(SUM(F${r}:G${r},J${r})/C${r},"n.a.")`]];
 console.log(JSON.stringify({sheet:name,cases:cs.length}));
}
const total=7+groups.length;
summary.getRange(`B${total}`).values=[['Tổng cộng']];
for(let c=3;c<=11;c++)summary.getRange(`${col(c)}${total}`).formulas=[[`=SUM(${col(c)}7:${col(c)}${total-1})`]];
summary.getRange(`L${total}`).formulas=[[`=IFERROR(SUM(F${total}:G${total},J${total})/C${total},"n.a.")`]];
summary.getRange(`B${total}:L${total}`).format.font={name:FONT,size:10,bold:true,color:'#233B50'};
summary.getRange(`B${total}:L${total}`).format.borders={top:{style:'thin',color:'#B4C8D4'}};
summary.getRange(`C7:K${total}`).setNumberFormat('#,##0');summary.getRange(`C7:L${total}`).format.horizontalAlignment='right';summary.getRange(`L7:L${total}`).setNumberFormat('0.0%');
summary.getRange(`B7:L${total}`).format.rowHeight=20;
const guide=[
 ['Phạm vi','Home, Profile, Reservation (gồm Group Admin), Frontdesk, Room Management, House Keeping, Cashiering (gồm AR và E-Invoice), Miscellaneous, Night Audit, Security và Billing dùng chung.'],
 ['Loại trừ','Hai menu cấp cao ADMIN và REPORT. Báo cáo nằm trong menu nghiệp vụ khác vẫn thuộc phạm vi.'],
 ['Cách dùng','1. Chuẩn bị dữ liệu tại Du_lieu. 2. Chọn màn tại Danh_muc_man. 3. Lọc P0 và Not Run trong sheet nghiệp vụ. 4. Làm từng bước và ghi kết quả.'],
 ['Thứ tự chạy','Đăng nhập > Profile > Reservation > Assignment > Check In > Billing/Housekeeping/Meal > Payment > Check Out > AR/E-Invoice > Night Audit.'],
 ['Tài khoản và môi trường','Dùng môi trường QA và tài khoản thử. Ca xóa/merge/post/audit dùng fixture riêng có thể phục hồi. E-Invoice dùng sandbox nhà cung cấp, thẻ/tổng đài dùng thiết bị test.'],
 ['Ngày D','D là Business Date của PMS. Hạn mật khẩu tính theo ngày máy chủ. Ghi D và phiên bản triển khai trước mỗi lượt test.'],
 ['P0 / P1 / P2','P0: luồng cốt lõi, tiền, số phòng, trạng thái. P1: chức năng/validation. P2: tiện ích và hiển thị. Chạy P0 trước, sau đó chạy đủ P1/P2.'],
 ['Căn cứ kỳ vọng','Chức năng trong code: rút từ xử lý hiện hành. Kỳ vọng hồi quy: điều kiện mong muốn để phát hiện lỗi. Cần xác nhận: phụ thuộc cấu hình/quy tắc/lối mở chưa rõ.'],
 ['Trạng thái','Not Run: chưa chạy. Pass: đúng kỳ vọng. Fail: sai kỳ vọng. Blocked: chưa chạy được do thiếu dữ liệu/quyền/thiết bị/lối mở. Retest: cần chạy lại sau sửa. N/A: được xác nhận không áp dụng.'],
 ['Đã chạy / Hoàn tất','Đã chạy = Pass + Fail. Hoàn tất = (Pass + Fail + N/A) / tổng ca. Blocked và Retest chưa tính hoàn tất. Các tỷ lệ tự đổi khi cập nhật trạng thái.'],
 ['Nguồn dự phòng','18 màn source cũ/chưa rõ đường mở có ca xác minh riêng và bắt đầu ở Blocked. Khi xác nhận không dùng, đặt N/A kèm phiên bản/lý do. Không coi file source tồn tại là chức năng đã chạy được.'],
 ['Ghi lỗi','Điền actual, ảnh/video hoặc link bằng chứng, dữ liệu/confirmation, phiên bản, user, D và mã lỗi. Ca tiền phải ghi tổng trước/sau, tiền tệ và tỷ giá đang dùng.'],
 ['Tình trạng tài liệu','Biên soạn từ rà soát source và bộ test có sẵn trong project ngày 04/12/2026. Chưa chạy website, kết nối DB hay xác nhận Pass/Fail thực tế.'],
 ['Độ phủ source',`${data.source_stats.views} file view được đối chiếu. ${data.screens.length} mục màn/form/lối vào, gồm 18 mục nguồn dự phòng. Danh_muc_man ghi các mục có test, không đếm component layout như một màn nghiệp vụ.`]
];
for(let i=0;i<guide.length;i++){
 const r=22+i;summary.getRange(`B${r}`).values=[[guide[i][0]]];summary.getRange(`C${r}`).values=[[guide[i][1]]];
 summary.getRange(`B${r}`).format.font={name:FONT,size:10,bold:true,color:'#233B50'};
 summary.getRange(`C${r}`).format.font={name:FONT,size:10,color:'#202020'};
 summary.getRange(`C${r}`).format.columnWidthPx=90;
 // Plain unmerged instructions are moved to a wide dedicated column at the right.
 summary.getRange(`C${r}`).values=[[null]];summary.getRange(`D${r}`).values=[[guide[i][1]]];
 summary.getRange(`D${r}:L${r}`).format.wrapText=false;
 summary.getRange(`B${r}:L${r}`).format.rowHeight=30;
}
// A compact guide sheet avoids long overflowing notes in the summary.
const guideSheet=base('Huong_dan','Hướng dẫn thực hiện test thủ công',3);
table(guideSheet,['Nội dung','Hướng dẫn'],guide,[230,1000],'GuideTable');
for(let i=0;i<guide.length;i++)guideSheet.getRange(`B${7+i}:C${7+i}`).format.rowHeight=52;
summary.getRange('B22:L40').clear({applyTo:'contents'});
summary.getRange('B22').values=[['Bắt đầu tại Huong_dan và Du_lieu, rồi lọc màn cần chạy trong Danh_muc_man.']];summary.getRange('B22').format.font={name:FONT,size:10,color:'#233B50'};
const ds=base('Du_lieu','Dữ liệu và điều kiện chuẩn bị trước khi test',7);
ds.getRange('B5').values=[['Fixture là gợi ý chuẩn bị. Điền ID/Code/Confirmation thực tế của môi trường QA vào cột cuối. D là Business Date.']];
const dsRows=data.datasets.map(x=>[x[0],x[1],x[2],x[3],x[4],null]);
const dsEnd=table(ds,['Mã bộ dữ liệu','Nhóm','Dữ liệu mẫu','Cách chuẩn bị / đối chiếu','Lưu ý','ID / dữ liệu QA thực tế'],dsRows,[140,220,650,500,470,450],'Datasets');
ds.getRange(`G7:G${dsEnd}`).format.fill='#FFF5DA';
for(let r=7;r<=dsEnd;r++)ds.getRange(`B${r}:G${r}`).format.rowHeight=90;
const gaps=base('Can_xac_minh','Các điểm cần xác minh trước khi kết luận test',9);
gaps.getRange('B5').values=[['Đây là quan sát từ source và phụ thuộc nghiệp vụ, chưa phải kết quả lỗi đã tái hiện. Ghi quyết định hoặc bug sau khi chạy.']];
const gapRows=data.gaps.map(x=>[x[0],x[1],x[2],x[3],x[4],x[5],x[7],null]);
const gapEnd=table(gaps,['Mã','Phân hệ','Màn / chức năng','Quan sát cần kiểm tra','Cách kiểm tra / test case','Kết quả cần xác nhận','Tình trạng','Kết luận / mã lỗi'],gapRows,[125,160,260,600,500,550,240,450],'Clarifications');
gaps.getRange(`I7:I${gapEnd}`).format.fill='#FFF5DA';for(let r=7;r<=gapEnd;r++)gaps.getRange(`B${r}:I${r}`).format.rowHeight=78;
for(const s of sheets){s.getRange('A1:A6').format.columnWidth=2.83203125;}
wb.recalculate();
const probe=wb.worksheets.getItem('He_thong');
const originalID=probe.getRange('B7').values[0][0];
probe.getRange('K7').values=[['Pass']];wb.recalculate();
if(Number(summary.getRange('F7').values[0][0])!==1)throw new Error('Status mutation did not update Pass count');
probe.getRange('B7').values=[[null]];wb.recalculate();
if(Number(summary.getRange('F7').values[0][0])!==0||Number(summary.getRange('C7').values[0][0])!==24)throw new Error('Cleared ID retained stale status');
probe.getRange('B7').values=[[originalID]];probe.getRange('K7').values=[['Not Run']];wb.recalculate();
if(Number(summary.getRange('C7').values[0][0])!==25||Number(summary.getRange('F7').values[0][0])!==0)throw new Error('Status probe was not restored');
console.log('SUMMARY_MUTATION_CHECK_PASSED');
console.log((await wb.inspect({kind:'region',sheetId:'Tong_quan',range:`B6:L${total}`,maxChars:3000,tableMaxRows:16,tableMaxCols:11})).ndjson);
const xlsx=await SpreadsheetFile.exportXlsx(wb);await xlsx.save(meta.file);
await fs.writeFile(path.join(out,'build_meta.json'),JSON.stringify(meta,null,2));
console.log('EXPORTED '+meta.file);
for(const s of sheets){
 const range=meta.caseRanges[s.name]?'B2:I9':s.name==='Tong_quan'?`B2:L${total}`:s.name==='Huong_dan'?'B2:C12':s.name==='Danh_muc_man'?'B2:G10':s.name==='Du_lieu'?'B2:F10':'B2:G10';
 try{
  const blob=await wb.render({sheetName:s.name,range,scale:1,format:'png'});
  const dest=path.join(out,`preview_${s.name}.png`);await fs.writeFile(dest,new Uint8Array(await blob.arrayBuffer()));meta.previews.push(dest);
  console.log('RENDERED '+s.name);
 }catch(err){console.log('RENDER_FAILED '+s.name+' '+err.message);}
}
await fs.writeFile(path.join(out,'build_meta.json'),JSON.stringify(meta,null,2));
console.log('DONE');
