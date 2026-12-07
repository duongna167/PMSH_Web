from pathlib import Path
import json,re,sys,collections,copy
sys.stdout.reconfigure(encoding='utf-8')
OUT=Path(__file__).parent; ROOT=OUT.parents[1]
old=json.loads((ROOT/'outputs/testcases_pms_20261204/testcase_data.json').read_text(encoding='utf-8-sig'))
inv=json.loads((OUT/'source_inventory.json').read_text(encoding='utf-8'))
views={x['path']:x for x in inv['views']}
d=copy.deepcopy(old); screens=d['screens']; cases=d['cases']
for s in screens:
 s['view']=s['view'].replace('\\','/');s['nav']=s['menu']+' > '+s['name'];s['route']='';s['active']=True
 if s['id']=='CH-01':s['name']='Quy tắc chung cho các menu trong phạm vi'
 if s['id']=='IT-01':s['name']='Luồng liên thông nghiệp vụ'
for c in cases:
 c['ref']=c['ref'].replace('\\','/');c['form']=c['screen'];c['screen']=next(s['name'] for s in screens if s['id']==c['sid'])
 c['note']=c.get('note','').replace('5 menu','các menu trong phạm vi')
byid={s['id']:s for s in screens}
def screen(sid,menu,name,path,nav='',route='',scope='Màn hình / form con',active=True,note=''):
 p=path if path.startswith('WebApp/') else 'WebApp/Views/'+path
 assert p in views,(sid,p)
 s=dict(id=sid,menu=menu,name=name,view=p,right='',scope=scope,note=note,nav=nav or menu+' > '+name,route=route,active=active)
 screens.append(s);byid[sid]=s;return sid
def add(sid,title,data,steps,expected,priority='P1',basis='Chức năng trong code',form='',pre=''):
 s=byid[sid];n=sum(c['sid']==sid for c in cases)+1
 if isinstance(steps,list):steps='\n'.join(f'{i}. {z}' for i,z in enumerate(steps,1))
 cases.append(dict(id=f'{sid}-{n:03}',sid=sid,menu=s['menu'],screen=s['name'],form=form or s['name'],group='Nghiệp vụ' if basis=='Chức năng trong code' else 'Biên / hồi quy',priority=priority,title=title,pre=pre or 'Đăng nhập QA_FULL có quyền của chức năng. D là Business Date. Chuẩn bị fixture tại sheet Du_lieu. Mỗi ca dùng bản ghi QA riêng.',data=data,steps=steps,expected=expected,basis=basis,status='Not Run',actual='',bug='',tester='',date='',ref=s['view'],note=''))
def spec(sid,txt,default='P1'):
 for l in txt.strip().splitlines():
  if not l.strip():continue
  z=l.split('|');assert len(z)>=4,(sid,l)
  title,data,st,ex=z[:4];add(sid,title,data,st.split(' > '),ex,z[4] if len(z)>4 else default)
def openclose(sid):
 s=byid[sid]
 add(sid,'Mở đúng màn và đúng ngữ cảnh','QA_FULL; bản ghi QA đang chọn',[s['nav'],'Kiểm tra tiêu đề, thông tin đối tượng, danh sách chọn và dữ liệu mặc định.'],'Màn mở được, không 404/500 hoặc loading treo. Đúng khách, phòng, confirmation hoặc tài khoản đang chọn.')
 add(sid,'Đóng rồi mở lại không giữ dữ liệu của đối tượng trước','QA_A và QA_B là hai bản ghi khác nhau',[s['nav'],'Nhập hoặc chọn dữ liệu của QA_A rồi Close/Cancel khi chưa xác nhận lưu.','Mở lại cho QA_B.'],'Không ghi dữ liệu chưa xác nhận. Form đọc dữ liệu QA_B; không mang ID hoặc lựa chọn của QA_A.',basis='Kỳ vọng hồi quy')

# Tài khoản và trang chủ là điều kiện vào các menu, không phải menu Admin.
screen('SYS-01','He thong','Đăng nhập','User/Index.cshtml','Mở /User/Index','/User/Index')
screen('SYS-02','He thong','Đổi mật khẩu','User/ChangePassword.cshtml','Đăng nhập bằng tài khoản lần đầu hoặc sắp hết hạn > Change Password','/User/ChangePassword')
screen('HOME-01','Home','Trang chủ','Home/Index.cshtml','HOME','/Home/Index')
spec('SYS-01','''Đăng nhập thành công|QA_FULL đang active, mật khẩu còn hơn 5 ngày|Nhập Login Name và Password đúng > Login|Vào trang chủ. Tên người dùng, Business Date và quyền của tài khoản được nạp.|P0
Thiếu cả hai thông tin|Login Name trống; Password trống|Login|Hiển thị yêu cầu nhập username và password, không vào hệ thống.
Thiếu tên đăng nhập|Password đúng; Login Name trống|Login|Yêu cầu nhập username.
Thiếu mật khẩu|Login Name QA_FULL; Password trống|Login|Yêu cầu nhập password.
Sai mật khẩu hoặc tên không tồn tại|QA_LOGIN; mật khẩu sai; tên QA_NOUSER|Thử từng tên với mật khẩu sai|Báo đăng nhập thất bại. Không tạo phiên sử dụng được.
Khóa sau 5 lần sai|QA_LOGIN riêng, đã reset bộ đếm|Nhập sai 4 lần > Nhập sai lần thứ 5 > Thử mật khẩu đúng|Lần thứ 5 tài khoản bị khóa/inactive. Đăng nhập đúng sau đó vẫn bị chặn cho tới khi được khôi phục.|P0
Đúng mật khẩu xóa chuỗi sai liên tiếp|QA_LOGIN active|Sai 4 lần > Đăng nhập đúng > Đăng xuất > Sai thêm 1 lần|Lần sai sau đăng nhập thành công là chuỗi mới, không khóa như lần sai thứ 5.
Inactive và terminated|QA_INACTIVE Status=0; QA_TERMINATED Status=-1|Đăng nhập đúng mật khẩu từng tài khoản|Thông báo đúng trạng thái. Không vào được hệ thống.
Mật khẩu hết hạn|QA_EXPIRED PassExpireDate trước ngày máy chủ|Đăng nhập đúng mật khẩu|Báo hết hạn và khóa tài khoản. Không đăng nhập được.|P0
Mật khẩu còn 0, 1, 5 và 6 ngày|4 tài khoản QA_EXP0/1/5/6|Đăng nhập lần lượt > Chọn đổi ngay hoặc bỏ qua tại cảnh báo|0..5 ngày có cảnh báo và số ngày đúng. 6 ngày không cảnh báo. Bỏ qua được vào hệ thống khi chưa hết hạn.
Đăng nhập lần đầu|QA_FIRST PasswordStatus=false|Đăng nhập đúng > Hủy đổi mật khẩu > Đăng nhập lại|Bắt buộc mở form đặt mật khẩu mới. Hủy không được bỏ qua bước bắt buộc.|P0
Tên đăng nhập hoa thường và khoảng trắng|Login Name của QA_FULL viết hoa và có khoảng trắng đầu cuối|Đăng nhập với mật khẩu đúng|Tìm cùng tài khoản do tên được trim và so sánh không phân biệt hoa thường.
Ẩn mật khẩu và Enter|QA_FULL|Nhập mật khẩu > Quan sát ký tự > Nhấn Enter|Mật khẩu được che. Enter gửi đăng nhập một lần, không tạo hai yêu cầu/lỗi.
Lỗi kết nối lúc đăng nhập|Môi trường test; DevTools Offline|Nhập thông tin > Login > Online trở lại > Login|Có thông báo lỗi kết nối, nút không kẹt. Thử lại đăng nhập được.
Đăng xuất và mở lại trang bằng Back|Phiên QA_FULL đã đăng nhập|Bấm biểu tượng logout > Back > Reload > Mở URL nghiệp vụ cũ|Kỳ vọng: phiên đã kết thúc, yêu cầu đăng nhập trước khi truy cập dữ liệu. Nếu chỉ chuyển về login nhưng phiên còn dùng được thì ghi bug.|P0
Hai tài khoản kế tiếp không dùng nhầm quyền|QA_FULL và QA_NONE|Đăng nhập QA_FULL > Đăng xuất > Đăng nhập QA_NONE > Mở menu nghiệp vụ|Dữ liệu hiển thị, tên và quyền được thay theo QA_NONE. Không giữ quyền của phiên trước.|P0''')
spec('SYS-02','''Đặt mật khẩu lần đầu|QA_FIRST; mới QApass2026|Nhập New Password và Confirm trùng nhau > OK > Đăng xuất > Đăng nhập mật khẩu mới|Mật khẩu mới được dùng, PasswordStatus được hoàn tất. Hạn mới là 60 ngày tính từ ngày máy chủ.|P0
Thiếu New Password|New Password trống|OK|Báo New password is required, không đổi mật khẩu.
Thiếu Confirm Password|New Password=QApass2026; Confirm trống|OK|Báo thiếu xác nhận, không đổi.
Xác nhận khác mật khẩu|New=QApass2026; Confirm=QApass2027|OK|Báo hai giá trị không khớp.
Thiếu chữ hoặc số|abcdef; 123456|Thử từng giá trị làm New và Confirm > OK|Bị chặn vì mật khẩu phải có cả chữ và số.
Renew bắt buộc mật khẩu hiện tại|QA_RENEW|Bỏ trống hoặc nhập sai Current Password > Điền mới hợp lệ > OK|Bị chặn. Mật khẩu cũ vẫn đăng nhập được.
Mật khẩu mới trùng cũ ở renew|QA_RENEW; New bằng Current|OK|Báo mật khẩu mới phải khác mật khẩu hiện tại.
Hủy renew|QA_RENEW chưa hết hạn|Mở đổi mật khẩu từ cảnh báo > Cancel|Quay lại luồng đăng nhập đã được phép. Mật khẩu cũ vẫn có hiệu lực.
Truy cập form khi không có phiên pending|Cửa sổ ẩn danh|Mở /User/ChangePassword|Quay lại trang đăng nhập, không đổi mật khẩu của tài khoản khác.|P0''')
spec('HOME-01','''Đối chiếu các chỉ số khách và phòng|DS-ROOM; DS-RSV|HOME > Ghi Due In, Guest in House, Due Out, Checked out, Adults, Children, Assigned > So với danh sách nghiệp vụ cùng D|Mỗi chỉ số khớp đúng trạng thái, số người và phạm vi cùng Business Date, không đếm trùng sharer.|P0
Chuyển Pie Chart và Bar Chart|Cùng tập dữ liệu D|Chọn Pie Chart > Chọn Bar Chart|Hai biểu đồ cùng số liệu và nhóm. Chỉ biểu đồ được chọn hiển thị.
Lối tắt Room Availability|QA_FULL|HOME > Bấm thẻ Room Availability|Mở đúng Room Availability, dùng được View và đóng quay lại Home.
Cập nhật sau nhận và trả phòng|QA_DI; QA_DO, folio zero|Ghi chỉ số Home > Check-in QA_DI > Reload Home > Check-out QA_DO > Reload Home|Các chỉ số tương ứng đổi theo dữ liệu mới, không giữ dữ liệu phiên trước.|P0
Trường hợp không có khách hoặc tổng phòng bằng 0|Property QA_EMPTY riêng|HOME > Quan sát biểu đồ và Occupancy|Có trạng thái rỗng/0 phù hợp. Không NaN, Infinity hoặc lỗi JavaScript.''')

# PROFILE: sáu kiểu hồ sơ có đường vào riêng.
profiles=[('PR-01','Individual','Individual',0),('PR-02','Company','Company',2),('PR-03','Travel Agent','Company',1),('PR-04','Source','Company',3),('PR-05','Group','Group',4),('PR-06','Contact','Contact',5)]
for sid,name,file,typ in profiles:
 screen(sid,'Profile',name,'Profile/NewProfileModal/'+file+'.cshtml','PROFILE > New Profile > '+name,scope='Menu chính')
 openclose(sid)
 required={'Individual':['Code','Full Name','First Name','Last Name','Nationality'],'Company':['Code','Account'],'Travel Agent':['Code','Account'],'Source':['Code','Account'],'Group':['Code','Group Name'],'Contact':['Code','Full Name','First Name','Last Name']}[name]
 for f in required:
  add(sid,'Bỏ trống '+f,'Các trường khác hợp lệ. '+f+' trống.',['Mở New Profile > '+name,'Xóa '+f+'.','Save.'],'Hiển thị lỗi tại '+f+'. Không tạo hoặc cập nhật hồ sơ không hợp lệ.')
 add(sid,'Tạo hồ sơ '+name+' và tìm lại','DS-PROFILE; Code mới, không trùng. Individual: 13 ký tự.',['Điền đầy đủ thông tin bắt buộc và thông tin liên lạc.','Save.','Đóng và tìm Code tại Search Profile.','Mở lại hồ sơ.'],'Chỉ tạo một hồ sơ, đúng kiểu '+name+f' (Type={typ}). Các thông tin đã nhập đọc lại đúng.','P0')
 add(sid,'Sửa hồ sơ không tạo thêm bản ghi','Hồ sơ '+name+' QA đã lưu',['Từ Search Profile mở Edit.','Đổi địa chỉ và Notes, Save.','Tìm lại theo Code.'],'Vẫn một ID/Code. Địa chỉ và Notes là giá trị mới; các trường khác giữ đúng dữ liệu.','P0')
 add(sid,'Code trùng hồ sơ đã có','Code của một hồ sơ QA đang tồn tại',['Tạo hồ sơ mới loại '+name+'.','Nhập Code trùng và các trường bắt buộc.','Save.'],'Báo code đã tồn tại, không tạo bản ghi trùng.')
 for code in (['123456789012','1234567890123','12345678901234'] if typ==0 else ['Q','1234567890123','12345678901234']):
  add(sid,'Biên độ dài Code '+str(len(code))+' ký tự','Code='+code+'; các thông tin còn lại hợp lệ',['Nhập Code mới độ dài tương ứng.','Save.'],('Chấp nhận Code đúng 13 ký tự.' if len(code)==13 else 'Bị chặn do Code phải đúng 13 ký tự.') if typ==0 else ('Chấp nhận Code tối đa 13 ký tự.' if len(code)<=13 else 'Bị chặn do Code vượt 13 ký tự.'))
 add(sid,'Clear form đang nhập và mở lại','Bộ dữ liệu QA chưa lưu',['Nhập các tab thông tin.','Clear.','Nhập Code khác rồi Save.'],'Form trở về mặc định và không lưu bộ dữ liệu trước. Chỉ hồ sơ sau Clear được tạo.')
 v=views[byid[sid]['view']]
 for label in v['labels']:
  if label in required or len(label)>55 or label in ['Upload','Image','First','Search Name']:continue
  add(sid,'Lưu và đọc lại trường '+label,'DS-PROFILE; giá trị QA riêng cho '+label,['Mở hồ sơ '+name+' đã lưu.','Đổi trường '+label+' với một giá trị hợp lệ khác ban đầu.','Save, Close, mở lại cùng hồ sơ.'],'Giá trị '+label+' hiển thị lại đúng. Nếu là checkbox/dropdown, giữ đúng lựa chọn và quan hệ liên quan.',basis='Kỳ vọng hồi quy')
spec('PR-01','''Số điện thoại 8 và 15 chữ số|Telephone=01234567; 012345678901234|Nhập từng giá trị > Save|Chấp nhận cả hai biên khi các trường khác hợp lệ.
Số điện thoại 7 và 16 chữ số|Telephone=1234567; 1234567890123456|Nhập từng giá trị > Save|Báo sai định dạng Telephone, không lưu.
Hand Phone có chữ|Hand Phone=090ABC1234|Save|Báo sai định dạng Hand phone.
Điện thoại có ký tự cho phép|Telephone=+84 (90) 123-4567|Save > Mở lại|Chấp nhận khi số chữ số nằm trong 8..15 và chỉ có ký tự cho phép.
Email hợp lệ và không hợp lệ|qa.test@example.com; qa@; @example.com; qa test@example.com|Thử từng Email > Save|Chỉ email dạng hợp lệ được lưu. Giá trị sai hiển thị lỗi Email.
CMND và CCCD 9 hoặc 12 chữ số|Identity Card=123456789; 012345678901|Lưu từng giá trị > Mở lại|Chấp nhận 9 hoặc 12 chữ số. Số 0 đầu không bị mất.
Giấy tờ 8, 10, 11, 13 số hoặc có chữ|Identity Card mẫu sai độ dài hoặc ABC123456|Lần lượt Save|Báo Identity card must be 9 or 12 digits.
City theo Country|Country Việt Nam/Thái Lan có City khác nhau|Chọn Country Việt Nam > Chọn City > Đổi Country > Mở danh sách City|Chỉ City thuộc Country mới. Không âm thầm giữ City không phù hợp.
Tìm hồ sơ từ form Individual|DS-PROFILE có hai người cùng họ|Search theo Search Name và First > Chọn kết quả|Đúng ID và toàn bộ thông tin của người được chọn, không tạo profile trùng.
Ảnh đại diện|Ảnh QA jpg/png; file txt giả ảnh|Upload ảnh > Save > Mở lại > Thử file không phải ảnh|Kỳ vọng: ảnh được lưu và hiện lại, file không hợp lệ bị từ chối. Nếu chỉ preview tại máy thì ghi thiếu chức năng.
Đồng bộ tên sang booking|Individual QA có reservation hiện hữu|Sửa First/Last/Full Name > Save > Mở booking dùng profile|Tên khách trong booking được đồng bộ theo hồ sơ, không đổi nhầm khách khác.|P0''')

for sid,name,file,nav in [
 ('PR-07','Search Profile','SearchProfile','PROFILE > Search Profile'),('PR-08','Export Profile by date','ProfileExport','PROFILE > Export Profile by date'),('PR-09','Export Profile to Excel','ProfileExportV2','PROFILE > Export Profile to Excel'),('PR-10','Export Data to CSV','ProfileExportCSV','PROFILE > Export Data to .CSV'),
 ('PR-11','Profile Options','Options/ProfileOption','Search Profile > chọn hồ sơ > Options'),('PR-12','Memberships','Options/Membership','Search Profile > chọn hồ sơ > Options > Memberships'),('PR-13','Negotiated Rates','Options/RateCodeNegotiated','Search Profile > chọn hồ sơ > Options > Neg.Rates'),('PR-14','Future Reservations','Options/Future','Search Profile > chọn hồ sơ > Options > Future'),('PR-15','Profile Changes','Options/Changes','Search Profile > chọn hồ sơ > Options > Changes'),('PR-16','Profile Update','Options/ProfileUpdate','Search Profile > chọn hồ sơ > Options > Profile Update'),('PR-17','Merge Profile','Options/MergeProfile','Search Profile > chọn đúng hai hồ sơ > Merge')]:
 screen(sid,'Profile',name,'Profile/'+file+'.cshtml',nav);openclose(sid)
spec('PR-07','''Tìm riêng từng loại hồ sơ|Individual, Company, Travel Agent, Source, Group, Contact QA|Chọn View By từng loại > Search|Chỉ trả hồ sơ đúng loại. Xóa lọc về danh sách đầy đủ trong quyền.
Lọc từng tiêu chí|Code, Account/Name, First Name, Keyword, City, Sale in charge QA|Nhập riêng từng trường > Search > Kết hợp nhiều trường > Clear|Mỗi kết quả thỏa điều kiện đang nhập. Clear xóa lọc, không xóa hồ sơ.
Tên tiếng Việt và dấu nháy|Tên QA Nguyễn Ánh; O'Neil|Tìm tên có dấu > Tìm O'Neil > Tìm chuỗi không có kết quả|Không lỗi truy vấn hoặc 500. Kết quả đúng dữ liệu; không có kết quả hiển thị lưới rỗng.
Phân trang và đổi page size|Hơn 30 hồ sơ QA|Search > Sang trang 2 > Đổi page size > Mở Edit một dòng|Không mất/trùng dòng giữa các trang. Edit đúng hồ sơ đã chọn.
New từ Search Profile|Không chọn dòng|New/Add > Chọn loại hồ sơ > Lưu hồ sơ QA|Mở đúng form tương ứng. Sau lưu refresh tìm thấy hồ sơ mới.
Export kết quả lọc|Lọc một kiểu và một tên QA|Export Excel > Mở file|File mở được, đúng các dòng/cột đang được xuất và giữ mã có số 0 đầu.
Merge khi chọn thiếu hoặc quá hai hồ sơ|0, 1, 3 hồ sơ được chọn|Bấm Merge trong từng trường hợp|Báo yêu cầu chọn đúng 2 hồ sơ. Không tự chọn nhầm nguồn/đích.''')
for sid in ['PR-08','PR-09','PR-10']:
 spec(sid,'''Khoảng ngày có dữ liệu|From=D-2; To=D; hồ sơ tạo trong và ngoài khoảng|Nhập khoảng ngày > Search/View > Export theo nút của màn|Kết quả và file đúng phạm vi ngày, không xuất hồ sơ ngoài khoảng.
Biên ngày đầu và cuối|Hồ sơ tại ngày From và To|Chọn cùng khoảng > Search > Đối chiếu hai hồ sơ biên|Hai đầu được xử lý theo ngày đã chọn, không mất hồ sơ ngày To do giờ phút.
Khoảng ngày đảo và ngày trống|From=D+1; To=D; một ngày để trống|Thử Search/Export từng tình huống|Kỳ vọng: thông báo ngày không hợp lệ, không âm thầm xuất toàn bộ dữ liệu.
Không có kết quả|Khoảng không có hồ sơ QA|Search > Export|Hiển thị rỗng hoặc báo không có dữ liệu. Không tải file chứa dữ liệu lần tìm trước.''')
spec('PR-09','''Guest in House|Một khách in-house, một khách chưa đến|Bật Guest in House > Search > Export > Tắt và Search lại|Khi bật chỉ hồ sơ phù hợp khách đang ở. Khi tắt trở về phạm vi ngày thông thường.''')
spec('PR-10','''CSV giữ dữ liệu có dấu, dấu phẩy và xuống dòng|Tên Nguyễn Ánh; Address có dấu phẩy; Notes nhiều dòng; Code có 0 đầu|Export CSV > Mở bằng Excel và trình đọc văn bản|Tiếng Việt đúng, các ô được escape đúng, không lệch cột hoặc mất số 0 trong dữ liệu gốc.''')
spec('PR-11','''Options khi hồ sơ chưa lưu|Hồ sơ mới chưa có ID|Mở Options > Thử Changes/Future/Membership/Neg.Rates|Yêu cầu lưu hồ sơ trước. Không truy vấn bằng ID của hồ sơ trước.
History theo đúng hồ sơ|QA_A có stay đã kết thúc; QA_B khác|Options > History cho QA_A > Đối chiếu booking > Mở QA_B và xem History|Chỉ lịch sử của đúng hồ sơ và đúng loại liên kết.
Relationships chưa hỗ trợ|Hồ sơ QA đã lưu|Options > Relationships|Hiển thị Relationships is not available yet. Không có thay đổi dữ liệu. Ghi nhận là chức năng chưa triển khai.
Hủy xóa hồ sơ|Hồ sơ QA chưa liên quan booking|Options > Delete > Cancel/No > Search lại|Hồ sơ còn nguyên.
Xóa hồ sơ và kiểm tra liên kết|Hồ sơ QA độc lập; hồ sơ khác đã dùng trong booking|Delete hồ sơ độc lập > Search lại > Thử Delete hồ sơ đang có liên kết|Độc lập được xóa đúng một hồ sơ. Với hồ sơ có liên kết, xác minh quy tắc bảo toàn booking và ghi bug nếu mất liên kết.''')
spec('PR-12','''Thêm thẻ thành viên|Member Type QA; Card=000012345; ngày hết hạn D+365|New > Điền Type, Name on Card, Card Number, Expire Date, Sequence > OK > Search|Thẻ gắn đúng profile, giữ số 0 đầu và ngày hết hạn.
Sửa thẻ thành viên|Thẻ QA đã lưu|Chọn một thẻ > Edit > Sửa Description và Expire Date > OK|Cập nhật đúng thẻ, không nhân đôi thẻ.
Edit/Delete khi không chọn hoặc chọn nhiều|0 hoặc 2 thẻ|Edit > Delete|Thông báo yêu cầu chọn đúng một dòng, không tác động dữ liệu.
Show active và Inactive|Một thẻ active và một thẻ inactive|Bật Show active > Search > Tắt Show active|Bật chỉ thẻ active, tắt có cả inactive.
Xóa thẻ|Thẻ QA riêng|Delete > Cancel > Kiểm tra > Delete > Confirm|Cancel giữ nguyên, xác nhận xóa đúng thẻ của profile hiện tại.
Thiếu Type và Card Number|Một trong hai thông tin để trống|New > OK|Kỳ vọng: báo thông tin bắt buộc, không tạo thẻ không sử dụng được.''')
spec('PR-13','''Thêm giá đàm phán|Rate Code QA hợp lệ; Start=D; End=D+30|New > Chọn Rate Code, ngày bắt đầu/kết thúc > Save|Lưu liên kết giá với đúng profile và đúng thời hạn.
Ngày kết thúc trước bắt đầu|Start=D+5; End=D|Save|Kỳ vọng: từ chối khoảng hiệu lực đảo.
Edit và Delete|Giá QA đã liên kết|Edit sửa thời hạn > Save > Delete rồi xác nhận|Đổi đúng liên kết, xóa không xóa master Rate Code.
Export danh sách|Hai giá QA có kỳ hiệu lực khác nhau|Excel > Mở file|Đủ Rate Code và ngày hiệu lực của đúng profile.''')
spec('PR-14','''Future phân biệt lịch sử và tương lai|QA_A có stay quá khứ và booking D+5; QA_B có booking khác|Mở Future của QA_A|Chỉ booking tương lai đúng profile và quan hệ profile hiện tại.
New từ Future|QA_A hiện tại|Bấm New > Nhập booking tương lai > Save|Mở New Reservation đúng ngữ cảnh, không tự thay profile sang khách khác.''')
spec('PR-15','''Nhật ký trước và sau sửa|Hồ sơ QA; thay địa chỉ A thành B|Ghi thời gian > Save thay đổi > Options Changes|Có trường đổi, giá trị cũ A, mới B, thời gian và user đúng.
In Changes|Lịch sử hồ sơ QA|Print > Xem bản in > Hủy in|Nội dung đúng profile và lịch sử. Hủy không thay dữ liệu.''')
spec('PR-16','''Lọc ngày phòng confirmation và tên|DS-RSV gắn profile QA|View từng tiêu chí Date, Room No, Conf.No, Name > Kết hợp lọc|Chỉ profile khớp các tiêu chí, không lấy dữ liệu cũ của filter trước.
Edit từ Profile Update|Một dòng QA|Chọn dòng > Edit > Sửa thông tin > Save > View lại|Mở đúng profile, lưu thành công, lưới phản ánh dữ liệu mới.
Xuất danh sách đã lọc|Một nhóm QA đã lọc|Excel > Mở file|Đúng tập dữ liệu theo filter và các thông tin hồ sơ.''')
spec('PR-17','''Xem hai nguồn và Swap|QA_SRC và QA_DST cùng loại, khác thông tin|Chọn đúng hai hồ sơ > Merge > Swap|Nguồn và đích hiển thị đúng rồi đảo vai trò, chưa thay đổi dữ liệu đã lưu.
Gộp và kiểm tra thông tin chọn ghi đè|QA_SRC có Address khác QA_DST, một trường nguồn trống|Chọn Address để ghi đè > Merge > Tìm QA_DST|Đích nhận Address nguồn. Trường nguồn rỗng không ghi đè giá trị đích đang có.|P0
Gộp chỉ tiêu cộng dồn|Nguồn có 2 room nights, đích 3; fixture điểm/doanh thu ghi trước|Ghi các tổng hai hồ sơ > Merge > Mở đích|Room nights=5, các điểm/doanh thu cộng đúng. Không cộng hai lần khi reload.|P0
Chuyển liên kết và xóa hồ sơ nguồn|Nguồn có booking, AR, folio, accompany, traces, routing QA|Merge nguồn vào đích > Tìm Code nguồn > Mở các booking và nghiệp vụ liên quan|Nguồn không còn, các liên kết chuyển về đích, không mất booking/folio hoặc tạo bản ghi mồ côi.|P0
Hủy gộp|QA_SRC và QA_DST độc lập|Mở Merge > Chọn một số trường > Close|Hai hồ sơ và liên kết không thay đổi.
Nguồn và đích phải khác|Cùng một hồ sơ nếu UI cho phép chọn|Thử Merge cùng hồ sơ|Bị từ chối Source and Destination must be different.
Nhật ký gộp|Hai hồ sơ QA mới|Merge > Mở Changes của đích|Có lịch sử Merge gắn đúng người thực hiện và nguồn bị gộp.''')

# RESERVATION: các lối vào chính và các bộ chọn.
for sid,name,path,nav in [
 ('RS-01','New Reservation','NewReservation','RESERVATION > New Reservation'),('RS-02','Search Reservation','SearchReservation','RESERVATION > Search Reservation'),('RS-03','New Group Reservation','NewGroupReservation','RESERVATION > New Group Reservation'),('RS-04','Search Group Reservation','SearchGroupReservationModal','RESERVATION > Search Group Reservation'),('RS-05','Group Admin','GroupAdmin','Search Reservation > chọn booking đoàn > Grp Admin'),('RS-06','Group Check In','GroupAdmin/GroupCheckIn','Grp Admin > Check In > Group Check In'),('RS-07','Over Booking','OverBooking','RESERVATION > Over Booking'),('RS-08','Allotment Search','Allotment/AllotmentSearch','RESERVATION > Allotment > Allotment Search'),('RS-09','Allotment Type','Allotment/AllotmentType','RESERVATION > Allotment > Allotment Type'),('RS-10','Allotment Stage','Allotment/AllotmentStage','RESERVATION > Allotment > Allotment Stage'),('RS-11','Allotment Report','Allotment/AllotmentReport','RESERVATION > Allotment > Allotment Report')]:
 screen(sid,'Reservation',name,'Reservation/'+path+'.cshtml',nav);openclose(sid)
spec('RS-01','''Đặt một phòng một khách hợp lệ|DS-PROFILE; QA_STD; Arrival=D+1, 2 đêm, Adults=1, Rooms=1, rate QA|Chọn profile > Điền ngày, Room Type, Res.Type, Market, Nationality, Rate > Save > Tìm lại confirmation|Tạo một booking đúng khách và kỳ lưu trú. Có confirmation mới, 2 dòng giá cho 2 đêm, tổng tiền khớp.|P0
Save và OK|Hai booking QA độc lập|Điền hợp lệ > Save > Mở booking khác và OK|Save giữ form theo thiết kế; OK hoàn tất/đóng luồng. Mỗi thao tác chỉ tạo một booking.
Option trước khi lưu|Form mới chưa lưu|Quan sát Option > Thử gọi Option nếu truy cập được|Option bị vô hiệu hoặc nhắc lưu trước. Không dùng ID booking cũ.
Sửa booking đang Reserved|Booking QA_D1|Mở Edit > Đổi Comments và ETD > Save > Tìm lại|Giữ confirmation và ID, thông tin sửa được cập nhật.|P0
Booking đã check-out chỉ xem|QA_CO Status=2|Mở Edit > Thử sửa ngày/giá > Save|Không lưu. Thông báo booking đã check-out không thể sửa.|P0
No.of Room lớn hơn 1 không chọn Room|Rooms=2; Room Type=QA_STD|Bấm chọn Room > Thử Save với số phòng cụ thể|Yêu cầu Split trước khi chọn phòng. Không gán cùng một phòng cho booking nhiều phòng.|P0
Trùng phòng trong thời gian giao nhau|QA_ROOM101 D+1..D+3 đã giữ phòng 101|Đặt booking mới phòng 101 D+2..D+4 > Save|Báo phòng không khả dụng và không tạo booking trùng.|P0
Hai kỳ ở chạm ngày trả và nhận|Phòng 101 có booking D+1..D+3|Tạo booking phòng 101 Arrival=D+3, Departure=D+5 > Save|Không coi là giao nhau theo khoảng lưu trú nửa mở. Booking mới được lưu nếu các điều kiện khác hợp lệ.
Ngày rời đi trước Business Date khi sửa|Booking còn hiệu lực|Đổi Departure=D-1 > Save|Bị chặn và thông báo không được sớm hơn Business Date.
Ngày không hợp lệ hoặc đảo|Arrival trống/sai; Departure trống/sai; Departure trước Arrival|Thử từng dữ liệu > Save|Kỳ vọng: báo lỗi ngày phù hợp, không tạo booking có số đêm âm hoặc ngày mặc định.|P0
Đổi Nights và Departure hai chiều|Arrival=D+1; Nights=2|Đổi Nights=3 > Quan sát Departure > Đổi Departure=D+6|Departure và Nights đồng bộ đúng số đêm, rate/total cập nhật theo kỳ ở mới.
Số người và số phòng ở biên|Adults=0,-1,1; Child=-1,0; Rooms=0,-1,1,1.5|Thử từng giá trị, Save khi các trường khác hợp lệ|Kỳ vọng: từ chối số âm, Rooms không nguyên hoặc không dương. Quy tắc Adults=0 phải xác minh theo cấu hình khách trẻ em.
Discount theo số tiền và phần trăm|Giá 1000000 VND; discount 10%; discount amount 100000|Thử hai cách giảm > Kiểm tra net và total > Save > Mở lại|Số giảm và giá sau giảm khớp quy tắc thuế/phí đang cấu hình. Không giảm hai lần.|P0
Đổi Room Type hoặc Rate Code tính lại giá|QA_STD và QA_DLX, 2 rate code khác mức giá|Chọn loại/rate đầu > Ghi giá > Đổi loại/rate > Save > Mở lại|Giá và tiền tệ tương ứng lựa chọn mới, không giữ giá của loại cũ nếu không Fixed Rate.
Tên khách theo định dạng được hướng dẫn|Tên hợp lệ theo gợi ý UI; chuỗi thiếu thành phần; Title không tồn tại|Nhập từng tên > Rời ô tên > Save|Tên sai hoặc Title không tồn tại bị báo lỗi, tên hợp lệ cập nhật đúng First/Last/Title.
Sửa tên đồng bộ profile|Booking QA đang gắn Individual QA|Đổi tên hợp lệ tại booking > Xác nhận > Mở Profile và booking khác dùng profile|Tên được cập nhật theo luồng đồng bộ, không đổi profile không liên quan.|P0
Day Use|Arrival=Departure=D; rate cho day use|Chọn Day Use từ Rate Code > Điền thông tin > Save|Booking có kỳ dùng trong ngày đúng cấu hình, tổng charge và danh sách day-use hiển thị đúng.
Nhấp Save hai lần và mạng chậm|Dữ liệu QA mới; DevTools Slow 3G|Bấm Save liên tiếp 2 lần > Chờ > Tìm tên QA|Kỳ vọng: chỉ một booking/confirmation được tạo, không nhân đôi do gửi lặp.|P0
Clear và đóng form|Dữ liệu mới chưa lưu|Nhập khách, ngày, phòng, rate > Clear > Mở form lại|Clear về mặc định theo D. Không giữ ProfileID/RoomID/RateCodeID cũ hoặc tạo booking ngầm.
Các cờ No Post, Print Rate, Video C/Out, Confirmation|Booking QA|Bật từng cờ > Save > Mở lại > Kiểm tra chức năng liên quan|Các cờ được giữ đúng. No Post được đối chiếu ở Billing; Print Rate ở mẫu in, không chỉ kiểm tra tick.''')
for f in ['Name','Profile','Room Type','Res.Type','Market','Nationality']:
 add('RS-01','Thiếu '+f,'Các trường khác hợp lệ; '+f+' trống',['Mở New Reservation.','Bỏ trống '+f+'.','Save và OK ở hai lần thử độc lập.'],'Báo trường '+f+' bắt buộc. Không tạo booking thiếu thông tin.','P0')
for label in ['Phone','Email','Identity Card','Passport','Address','Date of Birth','VIP','Member Type','Card No.','Agent','Company','Group Code','Contact','Contact Phone','Pref. Room','Source','Sale','Payment','CRS No','Booker','ETA','ETD','Specials','Promotions','Item.Inv','Set Color','Comments']:
 add('RS-01','Lưu và đọc lại '+label,'Giá trị QA hợp lệ cho '+label,['Mở booking QA có thể sửa.','Nhập hoặc chọn '+label+'.','Save, đóng, tìm lại confirmation.'],'Đọc lại đúng '+label+'. Không nhầm ID và tên hiển thị hoặc ghi đè trường không liên quan.',basis='Kỳ vọng hồi quy')
spec('RS-02','''Tìm theo từng loại trạng thái|DS-RSV có mọi trạng thái|Chọn từng Search Type > Search|Đúng tập trạng thái và ngày của từng Search Type. Số dòng khớp fixture.|P0
Các bộ lọc độc lập và kết hợp|Arr.From/To, First Name, Name, Owner, Conf.No, Resv.No, CRS No/GC, Package, Zone, Room No, Room Type|Lọc riêng từng trường bằng giá trị QA > Kết hợp 2-3 trường > Search|Mỗi dòng thỏa toàn bộ điều kiện. Không bị bỏ qua trường lọc.
Room Sharer và RSV Online|Một main, một sharer, một booking online QA|Bật/tắt từng checkbox > Search|Đúng phạm vi main/sharer và online đã chọn, không đổi tổng phòng sai.
Clear và không có kết quả|Filter có dữ liệu rồi filter không có dữ liệu|Search có dữ liệu > Search tên QA_NONE > Clear > Search|Lưới rỗng khi không khớp, Clear xóa lọc. Không để dòng trước được chọn ngầm.
Mở booking từ double click và Edit|Hai booking QA tên gần nhau|Double click dòng A > Đóng > Chọn B > Edit|Mỗi lối vào mở đúng confirmation/ID, không mở dòng A khi đã chọn B.|P0
Options không chọn booking|Không có dòng được chọn|Thử Check In, Billing, Cancel, Room Move, Split|Có cảnh báo chọn booking. Không gọi thao tác lên booking cũ.
Phân trang sort và cột|Hơn 30 booking QA|Đổi trang > Sort theo Arrival > Đổi độ rộng/cột > Chọn dòng > Edit|Không mất/trùng dữ liệu, lựa chọn vẫn gắn đúng booking sau sắp xếp.
Export và Confirmation Letter|Booking QA đã có confirmation|Export kết quả > Chọn booking > Confirmation Letter > Mở tài liệu tải về|File đúng dữ liệu booking và mẫu đã cấu hình. Thiếu mẫu/không có dữ liệu có thông báo, không tải tài liệu của khách khác.
Quay lại tìm kiếm sau thay đổi trạng thái|Booking QA_DI|Từ Search Check In > Quay lại Search filter cũ > Refresh|Booking rời đúng nhóm cũ và xuất hiện đúng nhóm trạng thái mới.|P0''')
spec('RS-03','''Tạo đoàn nhiều loại phòng|Profile Group QA_GROUP; STD=2, DLX=1; Arrival=D+1, Nights=2|Chọn Book from > Điền Res.Type, Currency, Market, ngày > View > Nhập số phòng mỗi loại > Save|Tạo nhóm đúng 3 phòng và kỳ ở. Master và booking con có liên kết/confirmation đúng, số lượng không tăng khi refresh.|P0
Thiếu profile/reservation type/market|Từng trường bắt buộc để trống|Điền các trường còn lại > View > Nhập số phòng > Save|Thông báo đúng thông tin thiếu, không tạo đoàn một phần.
Chưa View hoặc tất cả số phòng bằng 0|Form mới hoặc tất cả Num of Room=0|Save|Báo không có dữ liệu phòng hoặc yêu cầu nhập số phòng cho ít nhất một loại.
Số phòng âm, lẻ và vượt khả dụng|STD=-1,1.5 hoặc lớn hơn Available|Nhập từng giá trị > Save|Kỳ vọng: từ chối số không nguyên/không dương và xử lý giới hạn availability theo cấu hình overbooking. Không tạo số phòng âm.
Thay ngày sau View|Đã View D+1..D+3|Đổi Arrival/Departure > View lại > Nhập số lượng > Save|Availability và giá cập nhật theo kỳ mới, không lưu dòng giá của kỳ cũ.
Tạo profile từ New Group|Tên đoàn QA chưa tồn tại|Dùng bộ chọn/tạo profile trong form > Lưu profile > Save booking đoàn|Chỉ tạo một profile, booking mới gắn đúng profile đó.
Refresh form|Đã nhập số lượng từng loại chưa Save|Refresh > View lại|Reset đúng trạng thái nhập theo thiết kế. Không ghi booking khi chưa Save.
Hai phiên tạo đoàn đồng thời|Cùng room type/ngày, chỉ đủ số phòng cho một đoàn|Hai phiên View > Cùng Save số lượng cuối|Kỳ vọng: không vượt inventory ngoài quyền/cấu hình overbooking; thông báo kết quả rõ cho phiên đến sau.|P0''')
spec('RS-04','''Lọc đoàn theo khoảng ngày và tối thiểu phòng|Một đoàn 1 phòng và một đoàn 3 phòng|From=D; To=D+7; Num Room min=2 > View|Chỉ đoàn thỏa khoảng ngày và ngưỡng số phòng.
Mở đoàn và đối chiếu thành viên|Đoàn QA 3 phòng|Double click/chọn đoàn > Mở Group Admin|Đúng confirmation, tổng số phòng và các booking con.
Excel và Print|Danh sách đoàn đã lọc|Excel > Mở file > Print > Xem trước|File và bản in khớp danh sách đã lọc và tổng phòng.
Khoảng ngày đảo và ngưỡng âm|From>DTo; Num Room min=-1|Thử View|Kỳ vọng: báo điều kiện không hợp lệ, không treo hoặc bỏ lọc.''')
spec('RS-05','''Display và Sorting|Đoàn có reserved, in-house, canceled, checked-out QA|Chọn từng Display > Đổi Sorting > Search Name và Room No|Đúng các thành viên thuộc đoàn và bộ lọc, không lẫn đoàn khác.
Assignment và UnAssign|Booking con Reserved có Rooms=1|Chọn dòng > Assignment > Chọn phòng khả dụng > UnAssign|Gán/bỏ đúng phòng của dòng, tổng phòng đoàn không đổi.
Auto Room Assignment|3 booking con chưa phòng; 3 phòng phù hợp|Chọn các dòng > Auto Room Assignment > Đặt filter > Start|Mỗi booking nhận một phòng phù hợp khác nhau. Không thay phòng booking không chọn.|P0
Auto thiếu phòng hoặc không chọn|0 booking; hoặc 3 booking nhưng chỉ 2 phòng|Start|Báo không đủ phòng/chưa chọn, không gán sai hoặc bỏ qua lỗi không thông báo.
Room Sharer chỉ main guest|Một main và một sharer|Chọn main > Room Sharer > Chọn sharer > Room Sharer|Main mở đúng luồng. Sharer bị chặn thao tác yêu cầu main.
Split theo đoàn|Một booking con Rooms=3|Split > Kiểm tra danh sách đoàn|Số phòng được tách đúng, giữ tổng số phòng và liên kết với master.|P0''')
spec('RS-06','''Group check-in thành công|3 booking arrival D đã gán Clean/CNC room|Chọn All Rooms hoặc filter phù hợp > Chọn dòng > Check In|Chỉ booking được chọn check-in. Thông báo tổng yêu cầu/thành công và từng booking khớp.|P0
Chưa gán phòng|Tất cả booking đoàn chưa có Room|Mở Group Check In > Check In|Báo cần assign phòng, không check-in hoặc đổi trạng thái một phần.
Không chọn dòng|Danh sách có booking hợp lệ, bỏ chọn tất cả|Check In|Yêu cầu chọn ít nhất một reservation.
Bốn loại filter HK|Đoàn có phòng Clean, CNC, Dirty|Thử All Rooms, Clean Rooms Only, CNC Only, Clean/CNC|Chỉ các phòng phù hợp điều kiện filter được xử lý. Lỗi từng dòng được hiển thị.
Main có check-in alert và sharer|Main QA có alert Check In, IgnoreAlert=false|Chọn main và sharer > Check In|Main bị cảnh báo, sharer không được check-in trước main. Có kết quả từng dòng.|P0
Thành công một phần|Một booking hợp lệ và một booking chưa phòng/sai ngày|Chọn hai dòng > Check In|Dòng hợp lệ thành công, dòng lỗi không đổi. Tổng và thông báo thể hiện kết quả một phần, không báo tất cả thành công.|P0
Nhấp check-in lại|Đã check-in đoàn một lần|Reload > Gửi lại với cùng các booking|Không nhân đôi folio, deposit transfer hoặc check-in history.''')
spec('RS-07','''Overbooking theo số lượng|QA_STD; D+1..D+7; Type Number; Level=2; chọn đủ ngày|New > Nhập khoảng ngày và room type > Chọn thứ > OK > Search|Chỉ các ngày được chọn có mức 2 và số phòng bán tương ứng.
Overbooking theo phần trăm|QA_STD có 10 phòng; Percentage=20|New > Chọn Percentage > Nhập 20 > OK|Mức phòng bổ sung tính theo tỷ lệ và quy tắc làm tròn của hệ thống. Ghi giá trị đối chiếu với inventory.
Không chọn ngày hoặc room type|Days trống; Room Type trống|OK từng tình huống|Báo No days selected hoặc room type không hợp lệ.
Edit chỉ một dòng|0, 1 hoặc 2 dòng được chọn|Edit > Thay mức khi chọn đúng một dòng > OK|Yêu cầu đúng một dòng khi thiếu/thừa. Chỉ cập nhật ngày/loại được chọn.
Include Out of Order|Có 2 phòng OOO trong kỳ|Tắt/bật checkbox > So No to sell|No to sell thay đổi đúng số OOO theo lựa chọn, không cộng vào tồn hai lần.
Activity Log|Thêm mới rồi sửa mức QA|Activity Log > Đối chiếu user, ngày, cũ/mới|Log thể hiện đúng thay đổi, không ghi sai room type.''')
spec('RS-08','''Tìm allotment theo từng tiêu chí|Code QA_ALL; Market; All.Type; Profile; Zone; Default|Lọc từng trường > View > Kết hợp lọc|Chỉ allotment thỏa điều kiện, đúng inventory và history được chọn.
Tạo allotment|Code QA_ALL_NEW; Profile QA; Allotment Type QA|New > Điền thông tin > Save > View|Lưu một allotment với đúng Profile/Type. Code không trùng.|P0
Thiếu Code Profile hoặc Allotment Type|Từng trường để trống|New > Save|Hiển thị lỗi đúng trường, không lưu.
Sửa allotment không đổi mã|Allotment QA đã có|Edit > Sửa mô tả/market > Thử đổi Code > Save|Dữ liệu chỉnh sửa được lưu, Code được giữ như bản gốc theo xử lý hiện tại.
Detail theo ngày và room type|QA_ALL có STD và DLX, nhiều ngày|Chọn allotment > Detail > Thay From/Display Days > Chọn một room type|Chi tiết đúng ngày và loại, dữ liệu booking sử dụng allotment khớp.
Phân bổ inventory|STD còn 5 phòng; cấp 3 trong D+1..D+3|Detail > Input/From Inventory > Nhập Quantity > OK > View lại|Tăng quota đúng các ngày và lượng đã nhập, availability chung thay đổi đúng.|P0
Transfer giữa allotment|Nguồn còn 5 STD, đích 1 STD; chuyển 2 D+1..D+3|Transfer > Chọn From/To, Room Type, From Date, Night, Quantity > Input > OK|Nguồn giảm 2, đích tăng 2 ở từng ngày. Tổng quota không đổi.|P0
Transfer vượt quota hoặc trùng nguồn đích|Nguồn còn 1 nhưng chuyển 2; hoặc nguồn=đích|Thử Transfer > OK|Kỳ vọng: từ chối, không âm quota hoặc tự làm mất lượng.
Transfer History|Transfer QA vừa thành công|Trans.History > Lọc From/To/ngày|Hiển thị đúng giao dịch, số lượng, ngày và nguồn/đích.
Xóa allotment|Allotment độc lập QA; allotment đang có booking|Delete > Cancel > Delete Confirm trên mẫu độc lập > Thử mẫu đang dùng|Hủy giữ nguyên, độc lập xóa đúng dòng. Mẫu đang dùng cần xác minh quy tắc không làm mất liên kết.
Xuất ba lưới|Danh sách, detail và transfer history QA|Excel/Export tại từng lưới > Mở file|Mỗi file đúng lưới/ngày đang xem. Không xuất nhầm dữ liệu lưới khác.''')
for sid in ['RS-09','RS-10']:
 spec(sid,'''Thêm Code và Name|Code QA_NEW; Name QA Sample; Description QA|New > Nhập Code/Name/Description > Save > View|Có một bản ghi đúng dữ liệu và trạng thái Inactive.
Thiếu trường bắt buộc hoặc Code trùng|Code trống; Name trống; Code đã có|Thử từng trường hợp > Save|Thông báo validation theo trường. Code trùng không tạo bản ghi mới.
Sửa và lọc Inactive|Bản ghi QA active|Edit > Đánh Inactive > Save > View khi tắt/bật Show Inactive|Giữ ID, tên/mô tả đúng, bộ lọc trạng thái hoạt động.
Edit Delete chưa chọn và hủy xóa|Không chọn dòng; dòng QA riêng|Edit/Delete chưa chọn > Chọn QA > Delete > Cancel|Cảnh báo khi chưa chọn, Cancel không xóa.
Xóa và Export|Bản ghi QA độc lập|Delete xác nhận > View > Excel|Xóa đúng bản ghi. File xuất khớp tập lọc, không bao gồm bản đã xóa.''')
spec('RS-11','''Tám chế độ tổng hợp allotment|QA_ALL có nhiều type/profile/room type|Lần lượt chọn từng By... > Date=D > Display No of Days=7 > View|Cấu trúc nhóm tương ứng chế độ, các số phòng chi tiết cộng lại bằng tổng cùng phạm vi.
Lọc Choose Allotment Type|Hai Allotment Type QA khác nhau|Chọn một Type > View > Chọn Type còn lại|Chỉ quota và usage của Type đang chọn.
Biên Display Days và khoảng rỗng|Days=1,7,0,-1; ngày không có quota|View từng dữ liệu|1/7 hiển thị đúng số ngày. Kỳ vọng 0/-1 bị chặn; không có dữ liệu không giữ số từ lần trước.''')

pickers=[('RS-P01','Profile','ModalSearchProfile'),('RS-P02','Agent','ModalSearchAgent'),('RS-P03','Company','ModalSearchCompany'),('RS-P04','Contact','ModalSearchContact'),('RS-P05','Booker','ModalSearchBooker'),('RS-P06','Market','ModalSearchMarket'),('RS-P07','Allotment','ModalSearchAllotment'),('RS-P08','Preference','ModalSearchPreference'),('RS-P09','Room','ModalSearchRoom'),('RS-P10','Rate Code','ModalRateCode'),('RS-P11','Rate by Date','ModalMultipleRateCode'),('RS-P12','More Fields','ModalMoreFields')]
for sid,name,file in pickers:
 screen(sid,'Reservation',name+' picker','Reservation/ModalNewReservation/'+file+'.cshtml','New Reservation/Edit > '+('More fields' if name=='More Fields' else 'bộ chọn '+name));openclose(sid)
 if sid not in ['RS-P11','RS-P12']:
  add(sid,'Chọn '+name+' trả đúng thông tin về booking','Fixture '+name+' QA_A và QA_B khác ID',['Mở bộ chọn '+name+'.','Dùng bộ lọc tìm QA_B.','Chọn bằng double click hoặc nút chọn được hỗ trợ.','Quay lại booking, Save rồi mở lại.'],'Booking dùng đúng ID/tên của '+name+' đã chọn, không lấy QA_A. Đóng picker không tự lưu booking.','P0' if name in ['Profile','Room','Rate Code'] else 'P1')
  add(sid,'Không có kết quả và xóa lọc','Một giá trị QA không tồn tại',['Tìm chuỗi QA_NO_MATCH.','Quan sát lưới, Clear nếu có.','Tìm giá trị hợp lệ.'],'Không có kết quả hiển thị rỗng. Không cho chọn dòng của lần tìm trước. Tìm lại được dữ liệu hợp lệ.')
  if views[byid[sid]['view']]['labels']:
   add(sid,'Các bộ lọc trong bộ chọn '+name,', '.join(views[byid[sid]['view']]['labels'][:16]),['Dùng từng bộ lọc có trên picker với fixture phân biệt.','Kết hợp hai điều kiện, thực hiện Search/View.'],'Mọi kết quả thỏa điều kiện đã chọn. Những dropdown phụ thuộc đổi đúng theo bộ lọc cha.',basis='Kỳ vọng hồi quy')
spec('RS-P08','''Chọn nhiều preference và bỏ chọn|Hai Preference QA thuộc hai Group|Lọc Group > Chọn hai mã > Save > Mở lại > Bỏ một mã > Save|Booking giữ đúng tập preference, không nhân đôi mã hoặc giữ mã đã bỏ.''')
spec('RS-P09','''Bộ lọc FO và HK phòng|DS-ROOM; kỳ ở D+1..D+3|Chọn RoomType, Smoking, Floor, From/To, FO Vacant/Occupied và các HK status > Search|Chỉ phòng khớp loại, thời gian và trạng thái. Không hiển thị phòng conflict như phòng chắc chắn khả dụng.
Phòng bị người khác giữ sau khi mở picker|Hai phiên cùng chọn phòng cuối|Phiên A chọn và Save > Phiên B chọn phòng cũ và Save|Server xác minh lại availability. Phiên B không tạo booking trùng phòng.|P0''')
spec('RS-P10','''So sánh giá First Avg Total và ++ Net|Giá từng đêm QA khác nhau, thuế/phí có cấu hình|Arrival/Departure 3 đêm > Search > Chuyển First/Avg/Total và ++/Net|First là đêm đầu; Avg là trung bình kỳ ở; Total là tổng đúng 3 đêm. Thuế/phí khớp cấu hình, không cộng lặp.|P0
Currency và Package Promo|Rate có VND/USD, package/promo khác nhau|Lọc từng Currency, Package, Promo > Search > Chọn Rate|Chỉ giá phù hợp điều kiện, booking nhận đúng rate/currency/package.
Không được dùng rate code|QA_VIEW không có quyền Rate Code QA_SECRET|Tìm và thử chọn QA_SECRET|Không dùng được rate code ngoài quyền. Có cảnh báo rõ.''')
spec('RS-P11','''Sửa giá một ngày|Booking QA 3 đêm; giá khác nhau|Chọn dòng ngày D+1 > Edit > Đổi Rate > OK|Chỉ dòng ngày đó thay đổi, total booking khớp tổng các đêm.|P0
Update Through|Booking 4 đêm; dòng D+1, Update Through=D+3|Edit Rate > Chọn Update Through > OK > Mở lại|Các dòng từ ngày chọn tới Through đổi đúng. Ngoài khoảng giữ nguyên.
Không sửa ngày trước D|Booking có dòng giá D-1|Chọn D-1 > Edit > OK|Bị chặn do không được đổi rate trước Business Date.
Fixed Rate do người khác đặt|QA_A khóa fixed rate; đăng nhập QA_B|Mở Rate by Date > Bỏ Fixed Rate|Cảnh báo người đặt Fixed Rate, không cho tự mở khóa khi thiếu quyền.
Rate code không tồn tại/không hiệu lực|Code QA_BAD; Code hết hạn với kỳ ở|Nhập từng rate > OK|Thông báo rate không tồn tại hoặc không phù hợp, không lưu ID=0.
Excel giá theo đêm|Booking QA nhiều đêm|Excel > Mở file|Đủ từng đêm, giá, currency và trường giá đã xem.''')
spec('RS-P12','''Lưu pickup và dropoff|Transport/Station/Carrier QA; thời gian hợp lệ|Bật Picked Reqd > Điền pickup > Bật Dropoff Reqd > Điền dropoff > OK > Save booking > Mở lại|Lưu đúng hai chặng, ngày, giờ, số chuyến và Description.
Tắt nhu cầu vận chuyển|Đã có pickup/dropoff QA|Bỏ chọn Reqd > OK > Save > Mở lại|Trạng thái nhu cầu tắt đúng, không phát sinh yêu cầu vận chuyển ẩn.
Clear và Close popup|Dữ liệu pickup chưa OK|Clear > Nhập lại > Close|Kỳ vọng: Clear chỉ xóa dữ liệu popup theo thiết kế, Close không lưu thay đổi chưa OK vào booking.
Ngày giờ vận chuyển không hợp lệ|Pickup sau Departure; Dropoff trước Arrival; giờ 25:61|Nhập từng dữ liệu > OK|Kỳ vọng: báo lỗi hoặc quy tắc rõ ràng, không lưu giờ/ngày không có nghĩa.''')

# OPTIONS, mỗi partial có screen ID riêng, kể cả dialog không có markup.
opts=[('RO-01','Check In','CheckIn'),('RO-02','Check Out','CheckOut'),('RO-03','Check Out All','CheckOutAll'),('RO-04','Check Out Zero','CheckOutZero'),('RO-05','Cancel','Cancel'),('RO-06','Reinstate','Reinstate'),('RO-07','Delete Reservation','Delete'),('RO-08','Accompanying','Accompanying'),('RO-09','Add On','AddOn'),('RO-10','Alerts','Alerts'),('RO-11','Deposit and DXL','Deposit'),('RO-12','Fixed Charges','FixedCharges'),('RO-13','Routing','Routing'),('RO-14','Share','Share'),('RO-15','Split','Split'),('RO-16','Room Assignment','RoomAssignment'),('RO-17','Room Move','RoomMove'),('RO-18','Packages','Packages'),('RO-19','Traces','Traces'),('RO-20','Reservation Changes','Changes'),('RO-21','Registration Card','RegistrationCard'),('RO-22','Reservation Messages','Message'),('RO-23','Waitlist option','WaitList'),('RO-24','Waitlist management','../WaitList'),('RO-25','Invoicing','Invoicing'),('RO-26','View Profile','ViewProfile'),('RO-27','Wake Up Call option','WakeUpCall')]
for sid,name,file in opts:
 p='Reservation/WaitList.cshtml' if file=='../WaitList' else 'Reservation/Options/'+file+'.cshtml'
 screen(sid,'Reservation',name,p,'Search Reservation > chọn booking > Options > '+name)
 if sid not in ['RO-01','RO-02','RO-04','RO-06','RO-07']:openclose(sid)
spec('RO-01','''Nhận phòng đúng ngày|QA_DI Status Reserved/Due In; Arrival=D; Rooms=1; phòng Clean hoặc inspected|Chọn booking > Check In > Xác nhận các cảnh báo hợp lệ|Chuyển In House, phòng Occupied, folio/deposit xử lý đúng. Không tạo lặp khi refresh.|P0
Ngày đến khác Business Date|Arrival=D-1 hoặc D+1|Check In|Bị chặn, thông báo Arrival Date phải bằng Business Date.
Chưa gán phòng|Room trống|Check In|Báo assign room trước, không đổi trạng thái.
Booking nhiều phòng chưa Split|Rooms=2|Check In|Báo Split first reservation, không check-in gộp vào một phòng.
Phòng Dirty hoặc chưa đủ điều kiện HK|QA_DI phòng Dirty|Check In > Không chấp thuận bỏ qua điều kiện|Thông báo kiểm tra phòng clean/inspected, không nhận phòng âm thầm.
Main trước sharer|Main chưa in-house, sharer QA|Check In sharer trước > Check In main > Check In sharer|Lần đầu bị chặn, sau khi main in-house sharer được xử lý đúng.|P0
Trạng thái không cho Check In|QA_CI, QA_CO, QA_CANCEL, QA_NOSHOW|Thử Check In từng trạng thái|In-house báo already checked-in, các trạng thái không hợp lệ bị chặn.
Alert Check In|QA_DI có alert active đúng Area|Check In > Xem alert > Hủy rồi thử xác nhận|Nội dung alert đúng khách/area. Hủy không check-in. Xác nhận theo lựa chọn mới tiếp tục.
Nhận phòng chuyển deposit|Booking QA có deposit đã thanh toán|Ghi deposit/balance trước > Check In > Xem Billing và deposit|Số tiền deposit được chuyển đúng một lần, không tăng/giảm tổng tiền.|P0''')
spec('RO-02','''Trả phòng Due Out số dư 0|QA_DO; Reservation và mọi folio VND/USD=0|Check Out > Xác nhận > Refresh|Status Checked Out, phòng về Vacant/Dirty theo luồng, folio được đóng đúng.|P0
Reservation hoặc folio còn dư|Một folio dư 1 VND; mẫu khác dư USD; tổng có thể bù nhau|Check Out|Bị chặn khi còn dư tại điều kiện kiểm tra, không đóng booking trước khi thanh toán.|P0
Không phải Due Out|Booking Reserved, In House chưa đến Departure, Canceled, Checked Out|Thử Check Out|Chỉ Due Out hợp lệ. Đã trả báo already checked out; các trạng thái còn lại bị chặn.
Hủy xác nhận|QA_DO balance=0|Check Out > Cancel/No|Booking, phòng, folio giữ nguyên.
Gửi lại hoặc hai phiên cùng trả|Hai phiên cùng QA_DO zero|Phiên A trả > Phiên B trả với dữ liệu cũ|Chỉ một lần đổi trạng thái/đóng folio, phiên B được báo trạng thái đã đổi.|P0''')
for sid,zero in [('RO-03',False),('RO-04',True)]:
 spec(sid,'''Không chọn booking|Không dòng nào được chọn|Mở luồng C/O > Process/xác nhận|Báo chưa chọn booking, không dùng lựa chọn cũ.
Kết quả từng booking khi có dòng lỗi|QA_DO zero; QA_DO có dư; QA_DI; QA_CO|Chọn các dòng > Process|Chỉ Due Out đủ điều kiện được trả. Dòng dư/sai trạng thái giữ nguyên. Kết quả từng dòng và tổng số thành công đúng.|P0
Thử lại sau lần hoàn tất một phần|Một dòng đã trả, một dòng lỗi được xử lý về zero|Chạy lại danh sách > Refresh|Dòng cũ không bị xử lý lặp, dòng đã đủ điều kiện được trả. Không báo thành công cho dòng còn lỗi.''')
 if zero:add(sid,'C/O Zero chọn đúng booking zero','Ba booking Due Out có balance 0, +1 và -1',['Từ Search hoặc Cashiering chọn C/O Zero.','Quan sát danh sách và Process.'],'Chỉ booking có số dư bằng 0 và đúng trạng thái được xử lý. Số dư âm không được hiểu là zero.','P0')
spec('RO-05','''Hủy booking hợp lệ|Reserved QA; không có deposit chưa cân bằng|Cancel > Chọn Reason > Nhập Description > OK|Booking chuyển Canceled, room/quota được trả đúng. Reason và user có nhật ký.|P0
Thiếu lý do hủy|Reserved QA; Reason trống|Cancel > OK|Kỳ vọng: yêu cầu lý do hủy, không hủy mà thiếu dấu vết.
Có deposit hoặc tiền ứng trước|Reserved QA có deposit chưa hoàn/cân|Cancel > Chọn Reason > OK|Quy tắc cân bằng tiền được kiểm tra và cảnh báo. Không làm mất tiền/nhật ký thanh toán.|P0
Trạng thái không cho Cancel|In-house, checked-out QA|Cancel > Xác nhận nếu có|Bị chặn trạng thái, không chuyển ngược về Canceled.
Đóng popup chưa OK|Reserved QA|Cancel > Nhập lý do > Close|Booking giữ nguyên, không giải phóng inventory ngầm.''')
spec('RO-06','''Khôi phục booking đã hủy|QA_CANCEL; phòng/quota còn hợp lệ|Reinstate > Xác nhận|Trở về trạng thái được phép theo ngày, cập nhật inventory và lịch sử đúng.|P0
Khôi phục trạng thái không được phép|QA_CI hoặc QA_CO|Reinstate|Báo không cho phép theo trạng thái, không thay đổi booking.
Hủy xác nhận Reinstate|QA_CANCEL|Reinstate > No|Không đổi trạng thái và inventory.
Khôi phục khi phòng đã được giữ lại|QA_CANCEL còn RoomNo cũ đã có booking khác giao thời gian|Reinstate > Xác nhận|Kỳ vọng: không tạo xung đột phòng, yêu cầu xử lý phòng/khả dụng nếu cần.|P0''')
spec('RO-07','''Hủy xóa booking|Booking QA riêng|Delete > No > Tìm lại|Booking và dữ liệu giá/phụ trợ còn nguyên.
Xóa booking được phép|Booking QA mới không có tiền hay liên kết phụ thuộc|Delete > Yes > Search confirmation|Chỉ booking đã chọn bị xóa theo luồng, không xóa booking khác cùng tên.
Xóa booking đang ở hoặc có folio|QA_CI; QA có deposit/payment|Delete > Xác nhận nếu được mở|Kỳ vọng: chặn hoặc có quy tắc bảo toàn lịch sử tiền và phòng. Nếu mất dữ liệu nghiệp vụ ghi bug.|P0
Chưa chọn booking|Bỏ chọn tất cả|Delete|Có thông báo chọn booking, không xóa ID của lần trước.''')
spec('RO-08','''Attach người đi cùng|Booking QA và profile QA_ACC riêng|Accompany > Attach > Tìm profile > Chọn|Danh sách có người đi cùng đúng profile. Không tạo một phòng bán mới.
Detach|Người đi cùng vừa attach|Chọn người > Detach > Mở lại|Chỉ gỡ quan hệ accompany, profile gốc còn tồn tại.
Attach trùng|Người đã accompany cùng booking|Thử Attach cùng profile lần nữa|Kỳ vọng: không nhân đôi quan hệ accompany.
Xem Profile người đi cùng|Có hai người accompany|Chọn người thứ hai > Profile|Mở đúng hồ sơ người thứ hai, không mở main guest.''')
spec('RO-09','''Tạo Add On có chọn sao chép|Booking QA có payment/specials/routing/comment/package/item|Add On > Chọn một số mục copy > New > Hoàn tất khách/ngày > Save|Tạo booking mới có confirmation/ID đúng. Chỉ các nhóm được chọn được sao chép theo thiết kế.|P0
Không copy dữ liệu không chọn|Booking gốc có package và routing QA|Bỏ chọn tất cả > New > Save booking mới|Booking mới không nhận package/routing cũ khi không chọn copy.
Đóng Add On trước Save|Đang chỉnh booking mới từ Add On|Close > Search theo tên mới|Không tạo booking chưa Save, booking gốc giữ nguyên.
Billing từ Add On|Booking mới đã Save|Billing > Quan sát khách/folio|Billing thuộc booking mới đúng ID, không charge nhầm vào booking gốc.|P0''')
spec('RO-10','''Thêm alert đúng Area|Booking QA; setup code QA_ALERT; Area Check In|New > Chọn Code, Area, Description, Active > Save|Alert lưu đúng booking và chỉ xuất hiện trong Area phù hợp.
Edit và Delete|Alert QA đã lưu|Chọn alert > Edit > Đổi Description > Save > Delete > Xác nhận|Sửa/xóa đúng alert, danh sách cập nhật ngay.
Thiếu Code và chưa chọn dòng|Code trống; không chọn alert|New > Save > Edit/Delete không chọn|Báo chọn Code hoặc alert, không dùng ID cũ.
Include Roomsharer và Warning Day|Main và sharer QA; Warning Day=1|Tạo alert Include Roomsharer > Kiểm tra trong và ngoài ngày áp dụng|Alert hiển thị đúng khách và cửa sổ cảnh báo, không lan sang phòng khác.
Tắt Active|Alert QA active|Edit > Tắt Is Active > Save > Mở luồng Check In|Alert không active không chặn hoặc hiện như alert active.''')
spec('RO-11','''Deposit request theo tiền và phần trăm|Booking tổng 2000000 VND; rule 50% hoặc amount 1000000|Request > Chọn Type/Rule > Save|Request đúng 1000000, due date/currency/comment đúng và tổng yêu cầu chính xác.|P0
Deposit amount bằng 0|Request Amount=0|Save|Báo deposit amount không được bằng 0, không tạo request.
Sửa hoặc xóa request chưa trả|Request QA Paid=0|Edit Amount > Save > Delete > Xác nhận|Cập nhật/xóa đúng request, không đổi request booking khác.
Không sửa/xóa request đã có paid|Request QA đã Payment một phần|Edit hoặc Delete|Báo Cannot edit/delete: this request already has paid amount.
Thanh toán deposit|Request QA còn 1000000; transaction hợp lệ; Amount=400000|Payment > Điền Trans Type, Amount, Reference > OK > Mở lại|Paid tăng 400000 và outstanding giảm tương ứng, phát sinh chứng từ đúng một lần.|P0
Payment thiếu loại hoặc amount zero|Trans Type trống; Amount=0|OK từng trường hợp|Bị chặn đúng trường, không phát sinh chứng từ.
Receipt|Một payment QA|Chọn payment > Receipt > Xem bản in|Đúng người nộp, booking, số tiền, currency, user và chứng từ.
Apply và thay Res.Type|Request theo rule QA có trạng thái đặt phòng mục tiêu|Apply > Xác nhận nếu có > Mở booking|Rule và trạng thái áp dụng đúng cấu hình, không nhân đôi deposit request.
Không trả vượt yêu cầu hoặc hoàn tiền thiếu quy tắc|Request còn 100000; thử amount 100001 và -1|Payment > OK|Kỳ vọng: xử lý vượt/âm có quy tắc và thông báo rõ, không làm mất cân đối. Cần đối chiếu quyền hoàn tiền.''')
spec('RO-12','''Tạo fixed charge mỗi ngày|Booking D..D+3; transaction QA; qty=2; price=100000|New > Everyday > Begin=D End=D+2 > OK > Refresh|Đúng charge và lịch áp dụng. Mỗi đêm phù hợp có 200000 trước quy tắc thuế/phí.|P0
Năm posting rhythms|Everyday, Date, Day, At Check In, At Check Out|Tạo fixture riêng cho từng nhịp > Kiểm tra danh sách và nghiệp vụ phát sinh|Charge chỉ được post vào ngày/sự kiện của nhịp chọn, không lặp cả 5 nhịp.
Thiếu transaction hoặc quantity không dương|Tran.Code trống; qty=0,-1|OK từng dữ liệu|Báo chọn transcode hoặc quantity must be greater than 0.
End trước Begin|Begin=D+2; End=D|OK|Bị chặn End Date phải không sớm hơn Begin Date.
Sửa xóa và defaults|Charge QA đã có; các nút EB-TA/EB-IND/CS-TA/CS-IND|Edit sửa qty > Save > Từng nút default trên booking riêng > Delete charge QA|Đúng mẫu mặc định và số lượng, không tạo lặp do Refresh. Xóa đúng dòng.
Tax Net và Gross|Transaction có thuế/phí QA|Đổi Price > Quan sát giá net > Save > Mở lại|Giá hiển thị và charge phát sinh khớp cấu hình, làm tròn nhất quán.''')
spec('RO-13','''Routing sang Window|Booking QA có Window 2; transaction ROOM|New > Chọn Window 2 > Entire Stay > Chọn transaction > OK > Post ROOM|Giao dịch đủ điều kiện đến Window 2, không ghi cả Window 1 và 2.|P0
Routing sang Room|Booking nguồn và đích QA cùng kỳ ở|New > Chọn Room đích > Chọn transaction > OK > Post tại nguồn|Giao dịch được chuyển đúng phòng/folio đích, tổng toàn hệ thống không đổi.|P0
Routing Master Folio|Đoàn QA có master folio|New > Master Folio > Chọn master đúng đoàn > OK > Post|Charge về đúng master, không master của đoàn khác.
Không chọn transaction hoặc đích|Từng điều kiện trống: transaction, Room, Master, Window hợp lệ|OK|Báo chọn trường tương ứng; Window phải hợp lệ từ 2 trở lên theo xử lý hiện tại.
Routing một phần kỳ ở và Limit|Other Dates D+1..D+2; Limit=100000|Tạo routing > Post giao dịch trong/ngoài ngày và hai giao dịch vượt Limit|Kỳ vọng: chỉ đúng kỳ và giới hạn đã cấu hình được route, phần ngoài xử lý rõ. Đối chiếu rule limit trước khi kết luận.
Ngày kết thúc trước bắt đầu|Begin=D+2; End=D|OK|Từ chối khoảng ngày đảo.
Edit Delete và vòng routing|Routing QA; thử A tới B và B tới A|Edit đích/ngày > OK > Delete hủy/xác nhận > Thử tạo vòng|Sửa/xóa đúng dòng. Kỳ vọng không lặp charge vô hạn khi có vòng routing.|P0''')
spec('RO-14','''Combine từ Profile|Main QA Rooms=1 còn đủ số người; Profile sharer hợp lệ|Combine > From Profile > Chọn hồ sơ > OK|Tạo quan hệ sharer đúng main/phòng. Không bán thêm một phòng vật lý.|P0
Combine từ Reservation chưa hỗ trợ|From Reservation|Combine > Chọn Reservation|Hiển thị chưa hỗ trợ trên web, không âm thầm tạo quan hệ sai.
Entire và Split giá|Main và sharer có cùng ratecode, currency, Fixed Rate|Ghi tổng giá > Entire > Split > Đọc giá từng khách|Tổng giá chia/ghép bảo toàn và đúng quy tắc main/sharer.|P0
Giá sharer không đồng nhất|Main/sharer khác ratecode/currency hoặc fixed rate|Entire hoặc Split|Bị từ chối do các thuộc tính giá khác nhau, không đổi giá một phần.
Vượt số người hoặc nhiều phòng|Sharer vượt số người; booking Rooms>1|Combine > OK|Báo vượt number person hoặc không đủ điều kiện, không tạo sharer sai.
Break Share khách chưa đến|Sharer Reserved/Due In|Break Shr > Hủy > Break Shr > Xác nhận|Hủy giữ share, xác nhận tách đúng sharer. Main guest không bị tách/xóa.
Không break main guest|Chọn main|Break Shr|Báo không thể break share cho main guest.
Break Share khách đang ở yêu cầu Room Move|Sharer In House|Break Shr > Đọc hướng dẫn|Yêu cầu Room Move, không tách khách đang ở mà không xử lý phòng.|P0''')
spec('RO-15','''Split một booking nhiều phòng|Booking QA Rooms=3, Adults=3, giá mẫu rõ|Split > Chọn đúng một dòng > Split > Xác nhận > Search|Tách đúng số phòng, tổng phòng/người/giá bảo toàn theo rule. Booking con giữ đúng confirmation/group.|P0
Split All|Nhóm QA có nhiều dòng Rooms>1|Split All > Xác nhận|Tất cả dòng được tách đúng, dòng Rooms=1 không nhân bản.
Split Special và Split All Special|Fixture phòng nhiều người có cấu hình special|Chạy từng biến thể trên hai bộ dữ liệu riêng > Đối chiếu trước/sau|Tổng phòng/người/giá giữ đúng quy tắc special hiện hành. Cần chốt quy tắc phân phối người nếu chưa có SRS.
Split All RoomSharer|Đoàn QA có main/sharer|Chọn Split All RoomSharer > Xác nhận|Tách đúng nhóm sharer và quan hệ main, không làm tăng tổng phòng vật lý sai.
Không chọn hoặc chọn quá một dòng|0 hoặc 2 dòng|Split|Yêu cầu chọn đúng một dòng khi thao tác cần một dòng.
Hủy và chạy lặp Split|Booking Rooms=2|Split > No > Kiểm tra > Split Yes > Thử Split lại|Hủy không đổi. Sau tách không được tạo thêm phòng ngoài tổng ban đầu.|P0''')
spec('RO-16','''Gán phòng Reserved hoặc Due In|Booking Rooms=1 chưa phòng; phòng QA khả dụng|Assignment > Lọc phòng > Chọn phòng|Gán đúng RoomID/RoomNo và kỳ ở, lưới tìm booking cập nhật.|P0
Booking đã gán phòng|QA có RoomNo|Assignment|Yêu cầu Unassign trước khi chọn phòng khác.
Bỏ gán và trạng thái không hợp lệ|QA Reserved đã phòng; QA In House|UnAssign Reserved > Xác nhận > Thử UnAssign In House|Reserved bỏ gán đúng. In House bị chặn chỉ Reserved/Due In được assign/unassign.
Hủy UnAssign|QA Reserved đã phòng|UnAssign > No|Giữ nguyên RoomID/RoomNo.
Auto Assignment theo các filter|Nhiều booking chưa phòng; room type/start room/HK/due out/OOS|Mở Auto > Chọn filter > Start|Mỗi booking có phòng phù hợp không trùng, số đã/chưa assign được báo đúng.
Phòng conflict sau khi tìm|Hai booking cùng kỳ|Mở danh sách phòng > Phiên khác giữ phòng > Chọn và xác nhận|Kỳ vọng: kiểm tra lại conflict, không gán phòng trùng.|P0''')
spec('RO-17','''Chuyển khách đang ở sang phòng mới|QA_CI phòng 101; phòng 104 khả dụng; Reason QA|Room Move > Chọn phòng 104, Move Date, Reason > Save|Booking sang 104, phòng 101/104 và room history đổi đúng; folio/charge vẫn thuộc khách đúng.|P0
Booking chưa check-in|QA_DI|Room Move|Bị chặn, yêu cầu chọn guest checked in.
Thiếu phòng mới hoặc Reason|QA_CI; một thông tin để trống|Save|Báo chọn new room/reason, không thay đổi phòng.
Phòng mới bằng phòng hiện tại|Current=101; Move to=101|Save|Bị chặn không được trùng phòng hiện tại.
Phòng đích có người hoặc OOO|QA_CI; phòng 102 occupied hoặc 105 OOO|Thử tìm/chọn phòng đích > Save|Kỳ vọng: kiểm soát khả dụng và HK, không làm hai khách không share cùng phòng.|P0
Main và sharer khi room move|Main có một sharer đang ở|Chuyển phòng theo lựa chọn UI > Mở cả main và sharer|Quan hệ share và phòng các khách được xử lý theo lựa chọn, không bỏ khách vào phòng đã vacant.
Hủy Room Move|QA_CI|Nhập phòng mới và lý do > Close|Phòng và history giữ nguyên.''')
spec('RO-18','''Thêm package hợp lệ|Package QA còn hạn; qty=1; Begin/End trong kỳ ở|New > Chọn package > OK > Mở lại|Lưu đúng package, quantity, posting rhythm và thời gian.|P0
Sửa package|Package QA đang có|Edit > Đổi quantity hoặc kỳ áp dụng > OK|Cập nhật đúng liên kết và giá phát sinh theo rule.
Package hết hạn hoặc ngày ngoài kỳ|QA_PACKAGE_EXPIRED; Begin/End không phù hợp|New/Edit > OK|Báo package out of date hoặc các validation hiện hành, không lưu sai ngày.
Booking đã check-out|QA_CO|New/Edit package > OK|Bị chặn reservation checked out.
Không xóa package khi đã check-in|QA_CI có package|Delete > Xác nhận|Bị chặn theo xử lý hiện tại đối với reservation đã check-in.
Xóa package booking chưa đến|QA_DI có package riêng|Delete > Xác nhận > Mở lại|Chỉ gỡ đúng package được chọn, không xóa master package.
Quantity zero âm và chưa chọn package|qty=0,-1; hoặc không chọn package|OK|Kỳ vọng: báo lỗi rõ theo quy tắc, không post số lượng package vô nghĩa.''')
spec('RO-19','''Tạo trace nhiều khách và nhiều ngày|Hai guest QA cùng booking; D..D+2; Department QA; Time=09:30|New > Chọn guest > Điền From/To, Time, Department, Text > OK|Trace đúng từng guest/ngày theo luồng. Nội dung, phòng, department đúng.
Thiếu guest department hoặc text|Từng trường bắt buộc trống|OK|Báo chọn guest/department hoặc Trace text không được trống.
Ngày trước Business Date và ngày đảo|From=D-1; To=D-1; hoặc From=D+2 To=D|OK từng trường hợp|Bị chặn ngày trước Business Date hoặc To trước From.
Resolve nhiều trace|Hai trace unresolved QA và một trace không chọn|Chọn hai dòng > Resolve > Search Resolved|Hai dòng có user/time resolve đúng, dòng không chọn giữ nguyên.
Filter resolved/name/date/department|DS-TRACE|Search từng filter rồi kết hợp|Chỉ trace phù hợp, không lẫn booking khác khi mở từ Options.
Đổi booking sau khi mở popup|QA_A và QA_B|Mở Traces QA_A > Close > Mở QA_B|Không giữ guest selection hoặc ReservationID của QA_A.''')
spec('RO-20','''Lịch sử đặt phòng|Booking QA đổi Arrival, Room và giá|Thực hiện thay đổi > Changes|Đúng Object booking, user, thời gian, giá trị cũ/mới và nghiệp vụ.
Booking không có lịch sử|QA mới chưa sửa|Changes|Lưới rỗng phù hợp, không hiển thị lịch sử booking xem trước.''')
spec('RO-21','''In mẫu Registration Card|Booking QA; hai template đã cấu hình|Chọn từng template > Print > Mở bản in|Đúng tên, giấy tờ, phòng, ngày, giá theo cờ Print Rate và template đang chọn.
Chưa chọn template hoặc template lỗi|Không chọn template; mẫu không có file|Print|Yêu cầu chọn template hoặc báo không in được. Không tải phiếu của lần trước.
Không sửa dữ liệu khi chỉ in|Booking QA|Ghi thông tin > Print > Close > Mở lại booking|In không đổi trạng thái, giá hoặc thông tin khách.''')
spec('RO-22','''Lọc thông điệp và trạng thái|Message QA received/unreceived/printed; nhiều trạng thái booking|Search từng Name, Conf.No, Room, Zone, CRS, Holder và checkbox status|Chỉ message phù hợp tiêu chí, đúng received/printed và tình trạng booking.
Thông tin người nhận và kỳ ở|Chọn message của QA_B|Xem Info Arrival/Departure|Đúng người/booking nhận message, không dữ liệu của dòng trước.
Không có message|Filter tên QA_NO_MESSAGE|Search|Lưới và Info rỗng, không giữ nội dung của message trước.''')
spec('RO-23','''Đưa booking vào waitlist|Reserved/Due In QA; Reason và Priority QA|WaitList > Chọn reason/priority, Telephone, Description > OK|Booking vào Wait List, giữ đúng các thông tin waitlist.
Trạng thái không được phép|QA_CI hoặc QA_CO|Mở WaitList|Báo chỉ booking Reserved/Due In được thao tác.
Close không lưu|Reserved QA|Điền waitlist > Close|Booking không đổi trạng thái.''')
spec('RO-24','''Search waitlist|QA_WAIT có tên, roomtype, reason, priority, market, rate, phone|Lọc riêng và kết hợp các trường > Search|Chỉ các booking waitlist khớp điều kiện.
Details và sửa|Chọn QA_WAIT|Details > Đổi Priority/Description > OK|Thông tin cập nhật đúng waitlist đang chọn.
Accept Reservation|QA_WAIT; đủ khả dụng|Accept.Res > Xác nhận > Search Reservation|Booking ra khỏi waitlist và trở về trạng thái đặt phòng phù hợp, inventory đúng.|P0
Accept khi hết khả dụng|QA_WAIT cùng ngày đã kín phòng|Accept.Res|Kỳ vọng: chặn hoặc xử lý theo quyền overbooking, không nhận phòng vượt cấu hình âm thầm.''')
spec('RO-25','''Danh sách invoice theo Date|Booking QA nhiều folio/invoice|Chọn Date > View|Chỉ invoice thuộc booking và ngày đã chọn, số tiền khớp Billing.
Billing và Folio từ dòng invoice|Hai invoice QA khác folio|Chọn invoice thứ hai > Billing > Trở lại > Folio|Mở đúng booking/folio/invoice được chọn.
Excel Invoicing|Danh sách đã lọc|Excel > Mở file|Dữ liệu xuất đúng danh sách và tiền tệ.
Không chọn invoice|Bỏ chọn dòng|Billing/Folio|Kỳ vọng: yêu cầu chọn dòng, không mở folio của lần trước.''')
spec('RO-26','''Xem và sửa profile từ booking|Booking QA gắn Individual|Options > Profile > Đổi một trường hợp lệ > Save > Mở Profile menu|Dữ liệu cùng profile được cập nhật đúng, booking vẫn gắn đúng ID.|P0
Đổi loại Profile|Profile QA riêng; có nút Change Profile Type|Bấm đổi loại > Chọn loại đích > Xác nhận nếu có|Các trường bắt buộc của loại mới được kiểm tra. Cần xác minh quy tắc giữ liên kết booking trước khi kết luận.
Tìm và thay profile từ popup|Booking QA; Profile QA_B|Search profile > Chọn QA_B > Save booking > Mở lại|Booking trỏ đúng profile mới, không sửa nội dung profile cũ nhầm.
Validation Individual dùng trong popup|Code sai độ dài; thiếu Nationality; Email sai; ID 10 chữ số|Thử từng dữ liệu > Save|Áp dụng validation giống form Individual; thông báo đúng trường.''')

# BILLING dùng chung Reservation/Cashiering nhưng mỗi form được kiểm riêng.
screen('BL-00','Billing','Billing và Folio','Reservation/Options/Billing.cshtml','Search Reservation hoặc CASHIERING > Guest in House > chọn khách > Billing');openclose('BL-00')
bill=[('BL-01','Posting','Posting'),('BL-02','Payment','Payment'),('BL-03','New Folio','NewFolio'),('BL-04','Edit Posting','EditPosting'),('BL-05','Split Transaction','SplitTransaction'),('BL-06','Transfer Transaction','TransferTransaction'),('BL-07','Adjust Transaction','AdjustTransaction'),('BL-08','Folio Option and VAT','FolioOption'),('BL-09','Select Transaction Options','SelectOption'),('BL-10','Settlement','Settlement'),('BL-11','Cashier Shift Login','ShiftLogin'),('BL-12','Posting History','PostingHistory')]
for sid,name,file in bill:
 screen(sid,'Billing',name,'Reservation/Billing/'+file+'.cshtml','Billing > '+name);openclose(sid)
spec('BL-00','''Mở đúng folio và tổng dư|Booking QA có Window 1,2; VND/USD; debit/credit|Billing > Đổi Window > View|Các giao dịch, tổng debit/credit, balance đúng từng folio và toàn booking.|P0
Delete Window trống và có giao dịch|Một window trống; một window có charge|Delete Window trống > Xác nhận > Thử window có giao dịch|Xóa đúng window trống, window có giao dịch được kiểm soát không mất tiền.
Lock một folio và tất cả|Booking có 2 folio|Lock Only One > Thử Posting/Payment > Lock All > Thử các window|Chỉ folio trong phạm vi bị khóa. Không cho cập nhật trái phép vào folio khóa.|P0
Unlock một folio và tất cả|Folio QA đã khóa; tài khoản đủ/thiếu quyền|Unlock Only One/All > Thử lại Posting|Chỉ mở khóa đúng phạm vi và quyền, không mở folio khách khác.
Delete Transactions có lý do|Giao dịch QA riêng|Chọn dòng > Delete Transactions > Chọn Reason và Description > Confirm > Posting History|Chứng từ xóa/đảo được ghi đúng, balance thay đổi đúng và có audit trail.|P0
Thiếu lý do hoặc hủy xóa|Giao dịch QA|Delete > Bỏ Reason > Confirm > Sau đó Cancel|Kỳ vọng: thiếu lý do bị chặn, hủy giữ nguyên tiền và giao dịch.
Transfer to Window|Một charge 200000 tại Window 1; Window 2 trống|Chọn charge > Transfer to Window 2|Charge chuyển đúng một lần, tổng booking giữ nguyên, window nguồn/đích cân đúng.|P0
Transfer vào folio khóa|Charge QA; Window 2 khóa|Transfer to Window 2|Kỳ vọng: từ chối hoặc yêu cầu quyền mở khóa, không chuyển một nửa.
View Transaction Detail và Export|Charge có thuế/phí QA|View Transaction Detail > Export Excel|Chi tiết tax/service và file khớp dòng đã chọn, không cộng trùng master/detail.
Ba kiểu in Billing|By Total; By Detail Include Tax; By Detail Not Include Tax|Chọn từng kiểu > Print > Xem trước|Tổng cuối giữ nhất quán, khác biệt phần thuế đúng tên kiểu in và cấu hình.
No Post của booking|Booking QA bật No Post|Billing > Posting charge|Kỳ vọng: chặn charge theo No Post và quyền được cấp. Không chỉ hiển thị cờ mà bỏ kiểm tra.|P0''')
spec('BL-01','''Post Detail một dòng|Transaction QA có article giá 100000; Quantity=2; Window 1|Chọn Group/Subgroup/Transaction/Article > Điền Qty Price > Post|Tạo charge đúng 200000 trước quy tắc thuế/phí, đúng folio, cashier, business date.|P0
Danh sách nhiều dòng trước Post|Hai article QA giá khác nhau|Add/Push To List từng dòng > Kiểm tra tổng > Post|Mọi dòng được post đúng một lần, tổng bằng tổng chi tiết. Không mất dòng đầu.|P0
Sửa xóa và Clear dòng chờ|3 dòng chưa post|Sửa qty một dòng > Xóa một dòng > Clear Posted/Clear Invoice theo tab|Chỉ danh sách chưa gửi được chỉnh/xóa. Không xóa giao dịch đã ghi sổ âm thầm.
Đổi Net và Gross tính hai chiều|Transaction QA cấu hình thuế/phí rõ|Nhập Price++ > Đọc Price.Net > Đổi Price.Net > Đọc Price++|Hai chiều khớp thuế/phí và làm tròn, Amount=Price×Qty theo từng cơ sở giá.|P0
Express Service và Discount|Giá 100000; express 10%; discount 20%|Bật express > Nhập discount > Quan sát tiền > Post|Tiền theo thứ tự tính đang cấu hình, không áp dụng lặp sau mỗi lần đổi Qty.
Thiếu mã, folio hoặc số lượng hợp lệ|T/A Code trống; Win.No không chọn; Qty=0,-1,1.5|Thử Post từng dữ liệu|Validation phù hợp. Không ghi charge sai folio hoặc amount ngoài quy tắc.
Post Invoice F3|Hai chi tiết QA; default invoice transaction đã cấu hình|F3 > Điền invoice info > Add chi tiết > Post Invoice|Ghi invoice master/detail đúng cấu hình, tổng master khớp chi tiết. Không post lại chi tiết như charge độc lập hai lần.|P0
Phím F2 F3 và mobile|Màn 1366x768 và 390x844|F2 > F3 > Đổi Group Trans/List Trans/Posting trên mobile|Chọn đúng tab/view, dữ liệu nhập không mất, không che nút Post.
Chưa vào ca hoặc ca đã đóng|QA không có ca mở|Mở Posting > Hoàn thành Cashier Login > Post|Bắt đăng nhập ca trước, charge ghi đúng cashier/shift. Ca đóng không được dùng lại.|P0
Nhấp Post lặp và lỗi mạng|Slow network, một dòng QA có Reference duy nhất|Post 2 lần > Reload Billing > Thử lại sau lỗi mạng|Kỳ vọng: không ghi trùng charge khi phản hồi chậm. Có thể đối chiếu Reference/amount trước retry.|P0''')
spec('BL-02','''Thanh toán đủ|Folio QA dư 200000 VND; Payment Code cash|Payment > Amount=200000 > Currency VND > Post|Folio về 0, có payment đúng cashier/shift, không tự check-out nếu chưa chọn nghiệp vụ.|P0
Thanh toán một phần|Folio QA dư 200000; pay=50000|Post > Reload|Còn 150000 VND, payment 50000 xuất hiện một lần.|P0
Currency và tỷ giá|Folio có VND/USD; tỷ giá QA đã chốt|Chọn currency khác > Nhập số tiền > Post > Xem cả hai balance|Quy đổi và làm tròn đúng tỷ giá được áp dụng, không lấy sai chiều mua/bán.
Credit Card|Payment Code thẻ; Card No có 0 đầu; Exp Date hợp lệ|Điền thông tin > Post > Xem giao dịch|Lưu đúng loại thanh toán, tham chiếu và ngày. Dữ liệu thẻ hiển thị theo quy tắc bảo mật của sản phẩm.
Thiếu code amount hoặc ngày sai|Payment Code trống; Amount=0; chữ; Exp Date sai|Thử từng dữ liệu > Post|Kỳ vọng: báo lỗi phù hợp, không tạo payment zero/sai dữ liệu.
Hoàn hoặc thanh toán vượt dư|Folio dư 100000; Amount=-1 hoặc 100001|Post trên dữ liệu QA riêng|Kỳ vọng: cho phép/chặn theo quyền hoàn tiền và nghiệp vụ, balance phải phản ánh đúng. Cần xác nhận quy tắc overpayment.
Folio khóa hoặc booking khác|Folio QA_LOCKED; hai booking QA_A/B|Mở Payment A > Chuyển ngữ cảnh B > Post nếu UI cho phép|Không thanh toán nhầm A hoặc folio khóa. Nhận diện đúng booking hiện tại.|P0''')
spec('BL-03','''Tạo guest folio|Booking QA; Win.No mới chưa dùng|New Window > Guest Folio > Account hợp lệ > Create|Có window đúng booking và account, balance ban đầu 0.
Tạo master folio|Đoàn QA; master confirmation|New Window > Master Folio > Nhập Conf.No > Create|Folio đúng master/confirmation và loại, không gắn sai khách.
Window trùng hoặc thiếu account|Win.No đã tồn tại; Account trống|Create từng dữ liệu|Kỳ vọng: thông báo rõ và không tạo window trùng/không có chủ.
Đóng form trước tạo|Dữ liệu window chưa Create|Close > Mở Billing|Không tạo window ngầm.''')
spec('BL-04','''Sửa thông tin giao dịch được phép|Charge QA chưa khóa|Edit > Sửa Supplement/Ref/Check No > Save|Đúng dòng được cập nhật, số tiền và nhật ký thay đổi nhất quán.
Sửa Qty Price và tax|Charge QA qty=1, price=100000|Edit > Đổi Qty=2 > Save > Reload Billing|Tổng và thuế/phí tính lại đúng nếu cho sửa. Nếu không cho sửa phải chặn rõ, không lệch master/detail.|P0
Không sửa trường bất biến|Charge QA có cashier/shift/post date|Mở Edit > Quan sát Room/Name/Cashier/Post Date/Currency/Win.No|Những trường bị khóa không chỉnh được qua UI. Các trường được phép theo code lưu lại đúng.
Đóng không Save|Charge QA|Thay Ref/Price > Close > Reload|Giữ dữ liệu gốc, không thay amount ngầm.''')
spec('BL-05','''Split theo Percentage|Charge QA 100000; Percentage=30|Split Transaction > Chọn Percentage > Nhập 30 > Split|Có phần 30000 và phần còn 70000, tổng trước/sau 100000, thuế/phí phân bổ nhất quán.|P0
Split theo Value|Charge QA 100000; Value=25000|Chọn Value > Split|Phần tách 25000, còn 75000, lịch sử SPLIT đúng.
Biên 0 100 và vượt 100|Percentage=0,100,101,-1; Value=0,100001|Thử từng giá trị trên fixture mới|Quy tắc biên được báo rõ. Không tạo số tiền sai hoặc tổng tăng/giảm.|P0
Làm tròn khi chia lẻ|Charge 100001 VND chia 33.33%|Split > Cộng các phần|Tổng giữ đúng 100001, phần chênh làm tròn không mất tiền.
Folio khóa và chưa chọn giao dịch|Không chọn; charge trong folio khóa|Mở Split/Thử Split|Bị chặn khi chưa chọn hoặc không có quyền sửa folio.''')
spec('BL-06','''Transfer sang khách khác|Charge QA 200000 tại A; khách B có folio mở|Search Room/Name B > Chọn folio B > Transfer|A giảm 200000, B tăng 200000, tổng bảo toàn, history nguồn/đích đủ.|P0
Tìm đích không có dữ liệu|Room/name QA_NO_MATCH|Search > Transfer khi không chọn|Yêu cầu chọn đích hợp lệ, không dùng folio đích lần trước.
Chuyển về cùng folio|Chọn chính folio nguồn|Transfer|Kỳ vọng: chặn hoặc không phát sinh giao dịch thừa, tổng tiền giữ nguyên.
Đích khóa hoặc đã check-out|Khách B folio khóa/closed|Transfer|Kỳ vọng: chặn và giữ nguyên toàn bộ ở nguồn, không chuyển một phần.|P0
Nhiều transaction|Hai charge QA khác tiền, chọn cả hai|Transfer sang B > Reload hai khách|Chỉ những dòng chọn được chuyển, số lượng và tổng đúng.''')
spec('BL-07','''Adjust theo Amount|Charge QA 100000; Amount điều chỉnh 10000; Reason QA|Chọn By Amount > ++ hoặc net > Reason > Adjust|Điều chỉnh đúng cơ sở giá và lý do, balance đổi đúng. Có audit trail.|P0
Adjust theo Percentage|Charge QA 100000; Percent=10|By Percentage > 10 > Reason > Adjust|Tiền điều chỉnh theo 10% và thuế/phí đúng, không tác động giao dịch khác.
Thiếu reason và không chọn giao dịch|Reason trống; không có dòng|Adjust|Kỳ vọng: bị chặn với thông báo rõ.
RT.Charge và lựa chọn Net/Gross|Charge phòng có thuế/phí|Thử từng lựa chọn trên fixture riêng > So master/detail|Phân bổ phần phòng/thuế đúng tùy lựa chọn, tổng đối chiếu được.
Lặp adjustment và vượt giá trị gốc|Charge đã điều chỉnh; nhập giá trị vượt số gốc|Adjust lần nữa|Áp dụng quy tắc giới hạn/permission, không tạo số liệu trái quy tắc. Cần đối chiếu chính sách rebate.''')
spec('BL-08','''Preview Folio Information và Summary|Folio QA nhiều transaction|Chọn từng Style có trên form > Preview|Nội dung đúng folio, tổng thu/chi/balance nhất quán theo kiểu nhóm.|P0
Chỉ selected transaction và by date|Chọn 2 trong 5 dòng; ngày D|Chọn kiểu selected > Preview > Chọn kiểu by date > Preview|Chỉ các giao dịch được chọn hoặc thuộc kỳ ngày xuất hiện, tổng trong bản in khớp.
VAT và thông tin khách|Folio có VAT; Guest VAT các biến thể|Chọn Folio VAT/Guest VAT/No Name/Detail/Summary > Preview|Đúng mẫu, customer name/tax/address theo kiểu được chọn, tiền thuế không chênh.
Vietnamese Print for Guest Local và VND|Folio QA|Đổi từng tùy chọn > Preview|Đúng ngôn ngữ, cách in và currency; không thay dữ liệu gốc.
Lưu thông tin VAT và Print History|Thông tin VAT QA mới|Mở nhập VAT > OK > Preview/Print > Print History|Thông tin được lưu đúng folio, history đúng người/ngày/mẫu/số lần. Hủy popup không đổi VAT.
Preview không có dòng hoặc template lỗi|Không chọn transaction cho selected style; mẫu chưa cấu hình|Preview|Thông báo có ý nghĩa, không tải nhầm bản in trước.''')
spec('BL-09','''Chọn giao dịch theo bộ lọc|From/To, Group, Sub Group, Code, User, Shift No, Check No QA|Đặt từng filter > OK > Quan sát Billing|Chỉ dòng thỏa tiêu chí được chọn/hiển thị theo chức năng, không làm thay đổi dữ liệu.
Dropdown Group Sub Group Code|Hai group và subgroup khác nhau|Chọn Group A > Subgroup > Code > Đổi Group B|Các lựa chọn phụ thuộc nạp đúng, không giữ Code của Group A.
Hủy filter|Một tập giao dịch đang xem|Đổi filter > Close|Kỳ vọng: không đổi tập chọn khi chưa OK, không xóa giao dịch.''')
spec('BL-10','''Interim Bill|Khách QA đang ở còn tiền|Settlement > Interim Bill > OK > Thanh toán các folio cần thiết|Có thông tin folio còn dư đúng khách. Sau thanh toán balance cập nhật, khách vẫn ở.|P0
Early Departure zero balance|QA_CI Departure>D, mọi folio zero|Settlement > Early Departure > OK > Xác nhận|Booking checked-out, Departure về D, các đêm tương lai và folio được xử lý đúng. Phòng về Vacant/Dirty khi cả phòng rời.|P0
Early Departure có tiền chưa trả|QA_CI một folio còn VND hoặc USD|Early Departure > OK|Yêu cầu thanh toán trước. Không check-out khi còn dư ở bất kỳ folio liên quan.|P0
Main rời một mình và đổi main guest|Main cùng sharer đang ở; balance phù hợp|Early Departure > Chọn một sharer ở lại làm main > Hoàn tất|Sharer mới nhận vai trò main, phòng vẫn occupied, khách rời checked-out, rate/người xử lý đúng.|P0
Check-out cả phòng sharer|Main và sharer cùng phòng; mọi folio zero|Early Departure > Chọn trả cả phòng > OK|Tất cả khách thuộc phòng được trả đúng, phòng vacant/dirty, không trả khách phòng khác.
Phòng cuối của đoàn|Đoàn còn phòng cuối; master folio còn dư|Early Departure cả phòng > Quan sát yêu cầu thanh toán master > Thanh toán > Thực hiện lại|Không hoàn tất khi master còn dư. Khi đủ điều kiện đóng cả master liên quan đúng.|P0
Advance Bill và Post All/Post to date|Booking QA nhiều đêm; mốc D+1|Chọn Advance Bill > Thử Post All và Post to date > Kiểm tra kết quả|Cần xác minh triển khai hiện tại: phải chỉ post đúng mốc/nghiệp vụ đã chọn. Nếu chưa có xử lý, ghi thiếu chức năng.
Không early departure trạng thái sai|Reserved/Canceled/Checked Out|Thử Early Departure|Bị chặn chỉ checked-in mới được phép, đã trả không xử lý lần nữa.''')
spec('BL-11','''Đăng nhập ca đúng|Cashier QA active, mật khẩu đúng|Cashier No > Password > Login > Mở Posting|Có ca hợp lệ, đúng cashier/shift/date và user. Chức năng đang mở được tiếp tục.|P0
Mật khẩu sai hoặc cashier trống|Cashier QA mật khẩu sai; không chọn Cashier|Login từng dữ liệu|Không tạo ca sử dụng được, thông báo rõ.
Tái sử dụng ca đang mở|QA đã có ca mở|Mở Posting/Payment nhiều lần > Kiểm tra ca|Dùng đúng ca đang mở, không tạo ca mới cho mỗi popup.
Ca đã đóng|QA vừa Close Shift|Thử post qua popup còn mở|Không ghi vào ca cũ, yêu cầu đăng nhập ca hợp lệ mới.|P0''')
spec('BL-12','''Lịch sử theo folio và invoice|QA có POST, PAY, SPLIT, TRANSFER, DELETED|Billing > Posting History > By Folio > By Invoice|Đúng lịch sử tương ứng, tiền và hành động theo thứ tự, không trộn invoice khác.
Mở lịch sử sau chỉnh sửa|Charge QA vừa Edit hoặc Adjust|Mở Posting History|Có người/thời gian và nội dung thay đổi khớp nghiệp vụ.
Folio không có lịch sử|Folio QA mới trống|Posting History|Hiển thị rỗng và không giữ lịch sử folio trước.''')

# FRONTDESK có ba lối vào danh sách dùng chung Reservation.
for sid,name,query in [('FD-01','Arrivals','arrivals'),('FD-02','Check Out Today','checkedOutToday'),('FD-03','Guest In House','guestInHouse')]:
 screen(sid,'Frontdesk',name,'Reservation/SearchReservation.cshtml','FRONTDESK > '+name,'/Reservation/SearchReservation?type='+query,scope='Menu chính');openclose(sid)
 add(sid,'Preset '+name+' khi mở từ menu','DS-RSV nhiều trạng thái và ngày',['FRONTDESK > '+name+'.','Quan sát Search Type, ngày mặc định và các dòng.','Đối chiếu các booking QA đã chuẩn bị.'],'Đúng preset '+query+' và Business Date. Không dùng preset đã chọn từ màn Search trước.','P0')
 add(sid,'Chuyển filter rồi mở lại menu','Đã mở '+name,['Đổi Search Type và khoảng ngày.','Rời màn rồi mở FRONTDESK > '+name+'.'],'Menu áp dụng lại preset '+name+', không giữ điều kiện trạng thái của lần trước.')
 add(sid,'Options mở đúng booking từ preset','Hai booking QA trong danh sách',['Chọn dòng B.','Mở Resv/Edit và Billing.'],'Mọi popup nhận đúng booking B, áp dụng trạng thái và quyền như màn Search Reservation.')
fd=[('FD-04','Trace Search','TraceSearch'),('FD-05','Room Assignment','RoomAssignment'),('FD-06','Account Management','AccountManagement'),('FD-07','Wake Up Calls','WakeUpCall'),('FD-08','Telephone Book','TelephoneBook'),('FD-09','Posting To Room','PostingToRoom'),('FD-10','Process FO Status','ProcessFOStatus'),('FD-11','Dialing Information','DialingInformation'),('FD-12','Create Message','CreateMessage')]
for sid,name,file in fd:
 screen(sid,'Frontdesk',name,'FrontDesk/'+file+'.cshtml','FRONTDESK > '+name,scope='Menu chính');openclose(sid)
for n in range(1,6):
 sid=f'FD-R{n:02}';screen(sid,'Frontdesk','Report of staying form '+str(n),'FrontDesk/ReportOfStaying.cshtml','FRONTDESK > Report of staying - form'+str(n),'/FrontDesk/ReportOfStaying?form='+str(n),scope='Menu chính');openclose(sid)
 spec(sid,'''Tìm đúng mẫu và tập khách|DS-RSV; From=D-2 To=D; form theo tên màn|Search > Kiểm tra tiêu đề/cột của form > Đối chiếu khách và ngày ở|Mẫu đang mở đúng số form, chỉ khách thuộc điều kiện ngày được trả về.
Ba bộ lọc quốc tịch|Khách Việt Nam và khách nước ngoài QA|Chọn All > Search > Việt Nam > Search > Nước ngoài > Search|All gồm hai tập, Việt Nam và Nước ngoài không trộn; tổng khớp dữ liệu nguồn.
Export đúng form|Danh sách QA đã lọc|Export > Mở file|Đúng cấu trúc mẫu hiện tại, thông tin giấy tờ/ngày/quốc tịch không lệch cột hoặc mất số 0.
Ngày đảo và tập rỗng|From>DTo; kỳ không có khách|Search từng dữ liệu|Kỳ vọng: báo ngày đảo, tập rỗng không giữ dữ liệu mẫu trước.''')
spec('FD-04','''Search theo name date department resolved|DS-TRACE có nhiều bộ phận/ngày|Thử từng filter, Date bật/tắt, Resolved/UnResolved > Search|Chỉ trace thỏa điều kiện, đúng phạm vi ngày khi dùng Date.
Tạo và sửa trace|Booking QA; Department QA; From=D To=D+2 Time=10:30; Text QA|New > Chọn booking > Điền nội dung > OK > Edit > Đổi Text > OK|Tạo/sửa đúng trace và khách, không tạo thêm bản ghi khi Edit.
Thiếu Department Text và ngày đảo|Department trống; Text trống; To<From|OK từng trường hợp|Báo đúng validation, không lưu trace không hợp lệ.
Check All Resolve và bỏ chọn|Ba trace unresolved; chọn hai|Resolve > Search Resolved > Check All trên tập lọc|Chỉ các trace được chọn được resolve với user/time đúng, không resolve trace ẩn ngoài tập lọc.
Delete hủy và xác nhận|Trace QA độc lập|Delete > Cancel > Delete > Confirm|Hủy giữ nguyên, xác nhận xóa đúng trace.
Resv và Report|Trace QA của booking B|Chọn dòng > Resv > Trở lại > Report|Mở đúng booking và báo cáo đúng bộ lọc, không sửa trace khi chỉ xem/in.
Không chọn dòng|Không lựa chọn trace|Edit/Delete/Resolve/Resv|Yêu cầu chọn trace, không thao tác lên dòng cũ.''')
spec('FD-05','''Tìm booking cần assign|QA Reserved và Due In, một số đã phòng|View > Lọc Arrival, Name, Group, VIP, Res.Type, Room Type, Zone|Đúng các booking khớp từng điều kiện và hiển thị đúng đã/chưa có phòng.
Gán phòng từ dòng|QA_DI chưa phòng; một room khả dụng|Chọn dòng > mở Assignment theo hành động của lưới > Chọn phòng|Đúng booking được gán, Room No cập nhật. Kiểm tra lại Search Reservation.|P0
Group Preferred Company Agent Source Specials|DS-RSV có các thuộc tính khác nhau|Chọn từng filter > View > Kết hợp|Dữ liệu phản ánh đủ các filter, không bỏ qua thuộc tính ít dùng.
Excel|Lưới đã lọc|Excel > Mở file|Danh sách và thông tin phòng khớp dữ liệu đang xem.''')
spec('FD-06','''Tạo account/pseudo reservation|Guest QA; Date From=D To=D+1; Room Type/Room/Rate/Market/Source QA|Chọn Name bằng Search > Điền các thông tin > OK > Tìm confirmation|Tạo đúng account booking và loại phòng đã chọn, không trừ nhầm phòng thật ngoài quy tắc.|P0
Lookup khách phòng và mã|Nhiều profile/room/rate QA|Mở từng lookup > Nhập từ khóa > Chọn một dòng|Trả đúng ID/tên/code vào field tương ứng.
Thiếu Guest và dữ liệu bắt buộc|Không chọn guest; thiếu room type/market theo form|OK|Báo lỗi đúng trường, không tạo account ID=0.
Ngày đảo hoặc phòng không phù hợp|To<From; phòng khác room type|OK|Kỳ vọng: chặn dữ liệu không hợp lệ, không tạo booking sai loại/ngày.
Close sau nhập|Form chưa OK|Close > Tìm tên QA|Không tạo account chưa xác nhận.''')
spec('FD-07','''Set Wake Up Call một phòng|QA_CI phòng 101; Call Type QA; Date=D+1 Time=06:30|Set Wake Up Call > Chọn phòng > Set|Có đúng lịch gọi cho phòng/khách/ngày/giờ đã nhập.
Daily và nhiều phòng|Hai phòng QA; From=D+1 To=D+3; Time=07:00|Daily > Chọn hai phòng > Set > View Wake Up Calls|Đúng số lịch theo ngày/phòng, không nhân đôi do main/sharer cùng phòng.
Chọn phòng Select All Select và tìm kiếm|Name Group Room RoomClass Zone Holder Confirm QA|Search từng filter > Select/Select All > OK|Chỉ phòng được chọn theo tập lọc đưa vào lịch, không lấy phòng ngoài phạm vi.
Cancel Wake Up Call|Lịch QA sắp tới|Cancel Wake Up Call > Chọn lịch > Delete > Confirm > View|Chỉ lịch chọn bị hủy; lịch phòng khác giữ nguyên.
Ngày giờ sai và không chọn phòng|Time=25:61; To<From; Rooms trống|Set|Kỳ vọng: báo lỗi đúng đầu vào, không tạo lịch rỗng.
Excel và trạng thái gọi|Có lịch completed và pending QA|View Wake Up Calls > Chọn kỳ > Excel|Danh sách/trạng thái/schedule và file đúng dữ liệu, không gửi cuộc gọi khi chỉ xem.''')
spec('FD-08','''Thêm số điện thoại|Category QA; Telephone=0123456789; Name QA_CONTACT|New > Điền Name/Telephone/Address/Remarks/Web Link/Color > Save > View|Đúng contact và category, giữ số 0 đầu và màu.
Sửa contact|Contact QA|Edit > Đổi Telephone và Address > Save|Cập nhật đúng dòng, không tạo mới.
Category filter|Hai contact khác Category|Chọn từng Category > View|Chỉ contact thuộc loại đang chọn.
Delete hủy và xác nhận|Contact QA độc lập|Delete > Cancel > Delete > Yes|Hủy giữ, xác nhận xóa đúng contact.
Thiếu Name Telephone và link lỗi|Name/Telephone trống; Website không phải URL|Save từng dữ liệu|Kỳ vọng: validation hữu ích, link không dẫn tới mã thực thi hoặc gây lỗi trang.
Excel và chưa chọn dòng|Lưới QA|Excel > Edit/Delete khi không chọn|File khớp lưới, thao tác yêu cầu dòng không dùng contact lần trước.''')
spec('FD-09','''View giao dịch theo ngày|Posting source QA có dòng D và D-1|Date=D > View|Chỉ dòng thuộc ngày đang xem, trạng thái đã/chưa post rõ ràng.
Check All chỉ tập lọc|Ba dòng QA, hai được lọc|Check All > Post > Xem folio|Chỉ dòng được chọn được post vào đúng phòng/folio, đúng số tiền.|P0
Chưa chọn hoặc phòng không hợp lệ|Không chọn dòng; dòng có Room chưa tồn tại|Post|Cảnh báo/chi tiết lỗi rõ, không ghi vào phòng mặc định.
Chạy Post lại|Dòng QA đã post|View > Chọn lại nếu được > Post|Kỳ vọng: không nhân đôi charge đã post, kết quả dòng đã xử lý rõ.|P0
Excel PDF|Dữ liệu theo Date=D|Excel và PDF > Mở hai file|Đúng ngày, phòng, giao dịch và tổng tiền.
Một phần có lỗi|Một dòng hợp lệ, một dòng phòng lỗi|Post cùng batch|Kết quả chỉ rõ từng dòng thành công/thất bại. Dòng thành công không post lại khi retry lỗi.''')
spec('FD-10','''Chuyển FO Vacant Occupied|Phòng QA độc lập|Chọn Room > Chọn Vacant > OK > Mở lại > Occupied > OK|Chỉ FO status phòng chọn đổi, hiển thị Room Plan/House Status cập nhật đúng.
Không chọn Room|Room trống|OK|Kỳ vọng: yêu cầu chọn phòng, không cập nhật hàng loạt.
Không tự đổi booking hay HK|Phòng QA có trạng thái HK và booking đã ghi trước|Đổi FO Status > Kiểm tra booking và HK|Chỉ trường FO theo chức năng bị đổi, không tự check-in/out booking hoặc đổi HK ngoài quy tắc.
Close không áp dụng|Phòng QA|Đổi lựa chọn > Close|Không lưu khi chưa OK.''')
spec('FD-11','''Filter cuộc gọi|Dữ liệu QA nhiều ngày, Phone và Zone|From/To, Phone, View, Zone > View|Chỉ lịch sử đúng điều kiện, thời lượng và tiền khớp fixture.
Biên thời gian và khoảng rỗng|Cuộc gọi ở đầu/cuối ngày; kỳ không có dữ liệu|View từng kỳ|Không mất dữ liệu ngày cuối, tập rỗng không giữ lần xem trước.
Excel|Filter một Phone QA|Excel > Mở file|Đúng số điện thoại, thời điểm, thời lượng và tiền của tập lọc.
Ngày đảo|From>To|View|Kỳ vọng: có validation, không tải toàn bộ lịch sử ngoài ý muốn.''')
spec('FD-12','''Gửi message cho department|QA_USER thuộc Department A; người nhận Department B; D..D+1; Message QA|Chọn To Department B > Điền kỳ hiệu lực và Message > OK|Lưu message đúng người gửi/bộ phận nhận và kỳ. Người B thấy notification.|P0
Thiếu nội dung hoặc department|Message trống; To Department trống|OK từng trường hợp|Báo Message can not be blank hoặc chọn To Department.
Thiếu hoặc đảo ngày|From/To trống; To<From|OK|Báo ngày bắt buộc hoặc To Date không trước From.
Nhiều bộ phận nhận|Department B và C|Chọn nhiều department > OK > Đăng nhập B/C|Đúng người/bộ phận nhận thấy message, không hiện cho bộ phận ngoài phạm vi.
Close chưa gửi|Message QA chưa OK|Close > Kiểm tra notification người nhận|Không có message mới chưa được xác nhận gửi.''')
for sid,name,file,nav in [('NT-01','Birthday notifications','NotificationBirthday','Chuông thông báo > Birthday'),('NT-02','Message notifications','NotificationMessage','Chuông thông báo > Message'),('NT-03','Trace notifications','NotificationTrace','Chuông thông báo > Trace')]:
 screen(sid,'Frontdesk',name,'FrontDesk/'+file+'.cshtml',nav);openclose(sid)
spec('NT-01','''Danh sách sinh nhật và counter|Khách QA sinh nhật hôm nay và ngày khác|Bấm chuông > Birthday > Đối chiếu count và danh sách > Excel|Chỉ đúng khách sinh nhật trong phạm vi chức năng, count khớp, file đúng nội dung.
Không có sinh nhật|Fixture không có khách phù hợp|Mở Birthday|Counter 0 và danh sách rỗng, không giữ khách ngày trước.''')
spec('NT-02','''Đánh dấu đã nhận|Message QA gửi đúng department chưa nhận|Mở Message > Chọn nội dung > Thực hiện Received theo UI > Đóng mở lại|Ngày/user nhận đúng. Counter chưa nhận giảm theo logic, không giảm hai lần.
Phân quyền message|Message gửi bộ phận B; tài khoản bộ phận A|Mở notification của A|Không đọc/đánh nhận message ngoài phạm vi bộ phận.|P0
Nội dung và kỳ hiệu lực|Message QA có From/To rõ|Mở trước/trong/sau kỳ bằng fixture tương ứng|Nội dung hiển thị đúng kỳ hiệu lực và From Department.''')
spec('NT-03','''Resolve trace từ notification|Trace QA unresolved thuộc bộ phận user|Mở Trace > Chọn dòng > Resolve theo UI > Mở Trace Search|Đúng trace được resolve, counter/trạng thái đồng bộ.
Chi tiết trace|Hai trace khác khách và ngày|Chọn lần lượt hai dòng|Department, Guest Name, Time, From/To, Text đúng dòng hiện tại.
Không có trace và refresh|User không có trace trong phạm vi|Mở chuông > Trace|Counter/danh sách rỗng đúng, không hiện trace của phiên trước.''')

# Gắn Lost And Found vào cả lối vào FRONTDESK đang có.
byid['HK-11']['nav']='FRONTDESK > Lost And Found';byid['HK-11']['scope']='Menu FRONTDESK dùng chung House Keeping';byid['HK-11']['note']='Có lối vào hiện hành ở FRONTDESK.'
screen('FD-13','Frontdesk','Lost And Found từ Frontdesk','HouseKeeping/LostAndFound.cshtml','FRONTDESK > Lost And Found',scope='Menu chính')
add('FD-13','Mở Lost And Found và đối chiếu đường vào','Dữ liệu Lost And Found QA',['FRONTDESK > Lost And Found.','View một kỳ có dữ liệu QA.','Chạy thêm các ca HK-11 trong House Keeping.'],'Mở đúng màn Lost And Found. Dùng đầy đủ ca HK-11 để kiểm tra New/Edit/Delete/Export, không cần nhập lại fixture hai lần.')

# Các form con trước đây được gộp ở Cashiering được tách để có đường chạy rõ ràng.
extra=[('CA-X01','AR Invoice Detail','Accounting/Options/Invoice.cshtml','Search Account Receivable > AR > Detail/Invoice'),('CA-X02','AR Adjustment','Accounting/Options/Adjust.cshtml','AR Invoice Detail > Adjust'),('CA-X03','AR Transfer','Accounting/Options/Transfer.cshtml','AR Invoice Detail > Transfer'),('CA-X04','AR Profile Search','Accounting/Options/ModalSearchProfile.cshtml','Search Account Receivable > New/Edit > tìm Profile'),('CA-X05','AR Shift Login','Accounting/Options/ShiftLogin.cshtml','AR Posting/Payment khi chưa đăng nhập ca'),('CA-X06','Cashier Report','Cashiering/CashierReport.cshtml','Cashier Audit/Close Shift > Preview & Print/Cashier Report'),('CA-X07','VAT Table','Cashiering/VATSearch.cshtml','Cashier Report > VAT TABLE'),('CA-X08','Folio VAT Search','Cashiering/FolioVATSearch.cshtml','Cashier Report > SEARCH VAT VOUCHER'),('CA-X09','Folio VAT Accounting Search','Cashiering/FolioVATSearchByAccouting.cshtml','Cashier Report > SEARCH VAT VOUCHER FOR ACCOUNTING')]
for sid,name,p,nav in extra:screen(sid,'Cashiering',name,p,nav);openclose(sid)
spec('CA-X01','''Chi tiết account và invoice|AR QA có hai folio invoice|Mở Detail > Đối chiếu Account Name/No, guest, confirmation, folio, arrival/departure|Đúng account/invoice hiện tại, tiền và các giao dịch khớp Maintenance.
Post từ AR Invoice|AR invoice QA mở|Post > Thêm một charge QA > Hoàn tất|Charge vào đúng account/invoice, không vào guest folio đang xem trước.
Đi đến Adjust và Transfer|Chọn invoice QA thứ hai|Adjust > Close > Transfer|Cả hai form nhận đúng account/invoice/dòng chọn thứ hai.
Không chọn invoice|Không có dòng chọn|Detail/Post/Adjust/Transfer|Kỳ vọng: yêu cầu chọn invoice, không dùng invoice cũ.''')
spec('CA-X02','''AR Adjust theo Amount|AR invoice 100000; adjust 10000; Reason QA|Chọn TransCode/Type Amount > Nhập Amount và Reason > Post|Account balance và invoice detail đổi đúng 10000 theo quy tắc dấu, có lịch sử.|P0
AR Adjust theo Percentage|AR invoice 100000; Percentage=10|Chọn Type Percentage > Post|Tiền adjustment đúng tỷ lệ, không nhân đôi tax/detail.
Thiếu TransCode Reason hoặc số sai|Code/Reason trống; amount chữ; percent=101/-1|Post từng dữ liệu|Kỳ vọng: kiểm tra dữ liệu và quyền, không post số ngoài quy tắc.
Close trước Post|Adjustment chưa ghi|Close > Xem balance|Balance giữ nguyên.''')
spec('CA-X03','''Transfer invoice sang AR khác|AR_A có invoice 200000; AR_B active|Search Account B > Chọn Folio đích > OK|Invoice/tiền chuyển đúng đích, tổng A+B không đổi, audit đủ.|P0
Filter Active và Account No|AR active/inactive QA|Search từng account > Bật/tắt Active|Đúng phạm vi, không cho dùng tài khoản đích không được phép.
Cùng account hoặc không chọn đích|Đích trống hoặc chính nguồn|OK|Kỳ vọng: chặn hoặc không làm thay đổi số dư vô nghĩa.
Close hủy transfer|Đã chọn đích chưa OK|Close > Xem hai account|Không chuyển tiền khi chưa xác nhận.''')
spec('CA-X04','''Chọn Profile làm account|Company QA và Individual QA cùng tên gần nhau|Search theo Code/Name/View By > Chọn Company|AR form nhận đúng ProfileID, tên và địa chỉ của Company.
Tập rỗng và lần tìm kế tiếp|QA_NO_MATCH rồi QA_COMPANY|Search hai lần > Chọn kết quả lần sau|Không giữ selection của lần trước, chọn đúng hồ sơ mới.''')
spec('CA-X05','''Ca AR đúng và sai mật khẩu|Cashier QA active|Login sai > Login đúng > Thực hiện AR posting|Sai không vào ca, đúng ghi posting đúng cashier/shift.
Ca AR đã đóng|Ca QA vừa Close Shift|Thử gửi AR posting từ popup cũ|Kỳ vọng: yêu cầu ca mới, không nhận ca đã đóng.|P0''')
spec('CA-X06','''Sáu nhóm cashier report|Ca QA có cash/card/check/foreign currency/AR/misc payments|Lần lượt chọn từng report option > View|Các nhóm chứa đúng transaction và số tiền, tổng ca đối chiếu được.
Details và sửa được phép|Một giao dịch QA từ ca|Details > Đối chiếu Room/Name/Code/Price/Qty/Currency/Cashier > Save nếu sửa|Đúng transaction chọn. Thay đổi nếu được phép phản ánh đúng Billing và audit.
Excel đúng ca|Hai ca QA khác nhau|Mở ca A > Excel > Mở ca B > Excel|Mỗi file đúng Cashier No/Shift No, không xuất dữ liệu ca trước.''')
spec('CA-X07','''Search VAT theo các tiêu chí|Invoice QA khác ngày/user/zone/PMS-POS/Disposed|Lọc từng From/To, UserName, Invoice No, FolioNo, Printer, Zone, Search Type|Kết quả đúng tiêu chí và nguồn, không trộn PMS/POS khi lọc riêng.
Clear và số chứng từ có 0 đầu|Invoice No QA=0000123|Search chính xác > Clear|Tìm đúng mã, Clear xóa filter không xóa voucher.''')
for sid in ['CA-X08','CA-X09']:
 spec(sid,'''Folio Status và Print Status|Folio QA open/closed, printed/not printed trong D..D+2|Lọc từng trạng thái và kỳ > Thực hiện tìm theo UI|Chỉ voucher phù hợp, các số tiền và invoice khớp Billing.
Khoảng rỗng và ngày đảo|Kỳ không có voucher; From>To|Tìm từng tình huống|Không giữ voucher của lần trước. Kỳ vọng ngày đảo có thông báo rõ.''')
spec('CA-X09','''Lọc By Market và By Source|Hai voucher QA khác Market/Source|Lọc riêng từng tiêu chí > Kết hợp|Chỉ voucher đúng Market/Source được chọn hiển thị.''')

# Night Audit notice là các form phụ, vẫn phải có tình huống để kiểm tra.
for sid,name,p,nav in [('NA-X01','Not Check In notice','NotCheckIn','Run Night Audit > kiểm tra khách chưa nhận phòng'),('NA-X02','Not Check Out notice','NotCheckOut','Run Night Audit > kiểm tra khách chưa trả phòng')]:
 screen(sid,'Night Audit',name,'NightAudit/FormNotice/'+p+'.cshtml',nav)
 add(sid,'Hiển thị đúng booking chưa hoàn tất','QA_DI chưa check-in hoặc QA_DO chưa check-out ở D',[nav,'Đối chiếu confirmation/room/name trong danh sách với Search Reservation.'],'Danh sách cảnh báo đúng trạng thái và D, không đưa khách đã hoàn tất vào danh sách. Nếu partial không được gọi hiện tại, đánh Blocked và ghi lối mở thực tế.')
 add(sid,'Xử lý booking rồi chạy lại kiểm tra','Booking QA đang có trong notice',['Đóng cảnh báo.','Hoàn tất check-in/check-out đúng nghiệp vụ.','Quay lại Run Night Audit và kiểm tra lần nữa.'],'Booking đã xử lý rời danh sách. Không yêu cầu xử lý lặp hoặc đổi Business Date khi vẫn còn bước bắt buộc khác.')

# Wake Up Call option dùng cùng các tình huống với Frontdesk, kiểm tra riêng ID ngữ cảnh.
add('RO-27','Set lịch từ Options đúng phòng đang chọn','QA_CI phòng 101',['Search Reservation > QA_CI > Options > Wake up Call.','Set ngày D+1, giờ 06:30.','Mở FRONTDESK > Wake Up Calls > View.'],'Lịch thuộc đúng phòng 101 và khách chọn từ Options. Chạy thêm FD-07 để kiểm đủ Daily/Cancel/Export, không cần tạo dữ liệu trùng.')
add('RO-27','Đổi ngữ cảnh Options không giữ phòng cũ','QA_A phòng 101; QA_B phòng 104',['Mở Wake Up Call từ QA_A, Close.','Mở từ QA_B.','Quan sát/phát sinh lịch QA.'],'Không tự Set lịch cho phòng 101 khi đang thao tác QA_B.','P0')

# Các rủi ro code nhìn thấy rõ phải có ca quan sát, không gắn Pass giả.
newgaps=[
 ['FULL-G01','Profile','Relationships','Nút hiện tại trả thông báo chưa hỗ trợ.','PR-11 Relationships','Đánh giá là chức năng chưa triển khai, không coi thông báo này là đủ yêu cầu Relationships.','Profile Options','Chưa triển khai'],
 ['FULL-G02','Reservation','Share Combine from Reservation','UI hiện tại báo chưa hỗ trợ trên web.','RO-14 Combine từ Reservation','Ghi thiếu chức năng nếu nằm trong yêu cầu nghiệm thu.','Share','Chưa triển khai'],
 ['FULL-G03','Reservation','Advance/Clear trong Options','Một số liên kết Options không có handler trong markup.','RS-02 Options > Advance/Clear','Xác minh đường mở thực tế và yêu cầu, ghi Blocked khi chưa có luồng.','Reservation Options','Cần chạy xác minh'],
 ['FULL-G04','Billing','Settlement Advance Bill','Có lựa chọn trên UI, cần xác minh xử lý Post All/Post to date.','BL-10 Advance Bill','Không kết luận hỗ trợ chỉ dựa vào nhãn lựa chọn.','Settlement','Cần chạy xác minh'],
 ['FULL-G05','He thong','Logout','Biểu tượng logout điều hướng /User/Index. Cần kiểm tra phiên server sau khi điều hướng.','SYS-01 Đăng xuất và mở lại','Không truy cập dữ liệu nghiệp vụ bằng phiên cũ sau logout.','Header Logout','Cần chạy xác minh'],
 ['FULL-G06','Profile','Upload ảnh','Có file input và ảnh preview. Cần xác minh ảnh được gửi/lưu và đọc lại từ server.','PR-01 Ảnh đại diện','Ghi thiếu lưu ảnh nếu chỉ preview cục bộ.','Individual','Cần chạy xác minh'],
 ['FULL-G07','Reservation','Group Admin','Là màn nghiệp vụ quản lý đoàn trong Reservation, thuộc phạm vi test.','RS-05/RS-06','Chỉ menu cấp cao ADMIN bị loại trừ, không bỏ Group Admin.','Group Admin','Trong phạm vi'],
 ['FULL-G08','Night Audit','NotCheckIn/NotCheckOut','Có partial notice, có thể không dùng trong luồng hiện hành.','NA-X01/NA-X02','Nếu không có lối mở thì Blocked, không tự tạo route giả.','Night Audit notices','Cần chạy xác minh'],
 ['FULL-G09','He thong','Giới hạn độ dài/số tiền ngoài code','Các kỳ vọng biên/permission chưa được chứng minh bằng rule được gắn Kỳ vọng hồi quy hoặc Cần xác nhận.','Các ca biên','Chốt yêu cầu nếu hành vi actual khác. Không thay kỳ vọng bằng lỗi hiện tại.','Toàn bộ form','Cần xác nhận nghiệp vụ']
]
d['gaps'].extend(newgaps)

# SECURITY là menu riêng, không thuộc menu ADMIN bị loại trừ.
security=[('SC-01','User of group','UserGroup'),('SC-02','Function List','AddFuncitionsToList'),('SC-03','Users Management','UsersManagement'),('SC-04','Password History','PasswordHistory'),('SC-05','User mapping','UserMapping'),('SC-06','User mapping by group','UserMappingByGroup')]
for sid,name,file in security:
 screen(sid,'Security',name,'Security/'+file+'.cshtml','SECURITY > '+name,scope='Menu chính');openclose(sid)
for sid,name,file,nav in [('SC-07','New/Edit User Group','UserGroup','SECURITY > User of group > New/Edit'),('SC-08','New/Edit Function or Data Right','AddFuncitionsToList','SECURITY > Function List > chọn Function/Data > New/Edit'),('SC-09','Function and Data Groups','AddFuncitionsToList','SECURITY > Function List > Group'),('SC-10','New/Edit User and Reset Password','UsersManagement','SECURITY > Users Management > New/Edit')]:
 screen(sid,'Security',name,'Security/'+file+'.cshtml',nav);openclose(sid)
spec('SC-01','''Lọc nhóm theo Code Name Inactive|QA_GRP_A active; QA_GRP_B inactive|Lọc Code > View > Lọc Name > View > Bật/tắt Show Inactive|Kết quả đúng Code/Name và trạng thái, không giữ nhóm của lần tìm trước.
New và Edit mở đúng group|Hai nhóm QA tên gần nhau|New > Close > Chọn dòng thứ hai > Edit|New là bản ghi mới. Edit đúng group đã chọn, không group đầu tiên.
Không chọn dòng|Không chọn group|Edit > Delete|Có cảnh báo chọn nhóm, không thao tác group cũ.
Xóa nhóm độc lập hủy và xác nhận|Group QA không user/quyền phụ thuộc|Delete > No > View > Delete > Yes > View|Hủy giữ nguyên, xác nhận xóa đúng group.
Xóa nhóm đang được dùng|QA_GRP_USED có user và phân quyền|Thử Delete > Đối chiếu user và quyền sau thao tác|Kỳ vọng: bảo toàn user/quyền, chặn hoặc xử lý liên kết rõ. Ghi bug nếu để user trỏ group không tồn tại.|P0
Excel nhóm đã lọc|Lọc một group QA|Excel > Mở file|Đúng Code Name Description Inactive và các cột của tập lọc.''')
spec('SC-07','''Tạo User Group|Code=QA_GRP_NEW; Name=QA Test Group; Description QA|Điền Code Name Description > Save > View tìm lại|Tạo một nhóm, có Created/Updated user và thời gian đúng. Không tự cấp quyền nghiệp vụ.|P0
Sửa thông tin group|Group QA riêng|Edit > Đổi Name/Description/Inactive > Save > Mở lại|Giữ ID và Created fields, Updated fields thay đúng, trạng thái Inactive được lưu.
Code hoặc Name trống|Từng trường trống hoặc toàn khoảng trắng|Save|Báo Code/Name required, không lưu.
Code trùng không phân biệt hoa thường|Code của QA_GRP_A; biến thể viết hoa và thêm khoảng trắng|New > Nhập Code trùng > Save|Báo Code already exists, không tạo nhóm trùng.
Biên Code và Name|Chuỗi dài 50 rồi 51 ký tự; Code mới riêng|Save từng độ dài|50 được phép, 51 bị chặn với thông báo tối đa 50 ký tự.
Biên Description|Chuỗi 500 rồi 501 ký tự|Save từng độ dài|500 được phép, 501 bị chặn tối đa 500.
Save và OK|Hai group QA độc lập|Save với group A > OK với group B|Save lưu theo luồng, OK lưu rồi đóng. Không tạo hai nhóm vì hai handler chạy lặp.
Phiên hết hạn lúc lưu|Form group QA chưa Save|Hết hạn phiên test > Save|Báo thiếu user/phiên. Không lưu dưới user rỗng hoặc báo thành công giả.|P0''')
spec('SC-02','''Search Function và Data Rights|QA_FN_A và QA_DATA_A có code/name khác nhau|Chọn Function Rights > Search Code tag/Function > Chọn Data Rights > Search|Danh sách/cây đổi đúng hai danh mục, không trộn ID hai bảng.
New ở group gốc không được phép|Chọn root hoặc không chọn function group phù hợp|New > Save|Yêu cầu chọn function/subgroup hợp lệ theo xử lý, không lưu vào root sai.
Edit/Delete node group khác leaf|Chọn group rồi thử Edit/Delete của function|Thực hiện từng nút > Chọn leaf QA và mở Edit|Không xóa group qua API xóa function. Leaf mở đúng chi tiết.
Xuất cây quyền|Danh sách Function hoặc Data Rights đã lọc|Excel > Mở file|Đúng danh mục và dữ liệu hiện tại, phân biệt group và leaf.
Refresh sau thay đổi catalog|Tạo function QA từ form con|Quay về Function List > Search > Mở User mapping|Catalog mới xuất hiện ở cây, không giữ cache danh mục cũ.''')
spec('SC-08','''Tạo function quyền chức năng|Code QA_TEST_FN; Function QA Test; Group con QA; Display bật|New Function Rights > Điền trường > Save > Search lại|Tạo leaf đúng group và danh mục Function, thông tin đọc lại đúng.
Tạo data right cùng Code khác danh mục|Data Code QA_TEST_DATA; Data Group QA|Chọn Data Rights > New > Save|Leaf ở Data Rights riêng, không đổi function đã tạo.
Sửa tên mô tả group display|Leaf QA đã tồn tại|Edit > Đổi Function Description Group Display > OK > Mở lại|Giữ ID, các trường lưu đúng. Cây mapping cập nhật theo catalog mới.
Ẩn và hiện quyền|Function QA đang có trong mapping|Tắt/bật Display theo nhãn UI > Save > Mở mapping và đăng nhập lại user thử|Quyền ẩn không xuất hiện như quyền cấp hiệu lực ngoài quy tắc. Mapping và UI hiển thị thống nhất.
Thiếu Code Name hoặc trùng Code|Trường trống; code leaf đã có|Save từng tình huống|Kỳ vọng: báo validation hoặc quy tắc trùng rõ, không tạo quyền không thể nhận diện. Cần xác nhận nếu code đang cho phép trùng.
Xóa function/data leaf|Leaf QA độc lập|Delete > No > Delete > Yes > Search và mapping lại|Hủy giữ nguyên, xác nhận xóa đúng leaf ở đúng danh mục. Không xóa leaf cùng ID ở danh mục còn lại.
Xóa quyền đang cấp|Leaf QA đã gán cho nhóm/user thử|Delete > Đăng nhập lại user > Kiểm quyền tương ứng ngoài Admin/Report|Kỳ vọng: không giữ quyền mồ côi hoặc cấp nhầm chức năng. Ghi chênh lệch giữa catalog/distribution nếu có.|P0
Close trước Save|Đã sửa Function QA|Close > Mở lại|Giữ giá trị đã lưu ban đầu, không ghi thay đổi chưa Save.''')
spec('SC-09','''Tạo group và group con|Group QA_FN_PARENT; child QA_FN_CHILD|Group > New > Điền Code Name Parent Description Display > Save > Search|Có cây cha/con đúng, Function và Data có danh mục group riêng.
Sửa group|QA_FN_CHILD|Edit > Đổi Name Description và parent hợp lệ > Save|Cây cập nhật đúng, các leaf giữ liên kết group phù hợp.
Name group bắt buộc|Name trống hoặc khoảng trắng|Save|Báo Name is required, không lưu.
Group không là cha của chính nó|Group QA hiện có|Edit > Parent chọn chính group > Save|Báo A group cannot be its own parent.
Không tạo vòng qua group con|A có con B|Edit A > Chọn Parent=B > Save|Báo Invalid parent group, không tạo vòng trong cây.|P0
Không xóa group có group con|A có con B|Delete A|Bị chặn Cannot delete a group that has child groups.
Không xóa group đang có leaf|Group QA đang chứa function/data|Delete|Bị chặn Cannot delete a group that is in use.
Xóa group trống|Group QA riêng không con/leaf|Delete > Confirm > Search|Xóa đúng group, danh mục mapping được refresh.
Display group|Group QA chứa leaf test|Đổi Display > Save > Mở mapping|Ẩn/hiện cây đúng cấu hình, không làm quyền treo ở root ngoài dự kiến.''')
spec('SC-03','''Lọc Users Management|User QA khác First/Last/Login, group, status, cashier, job title|Lần lượt lọc mỗi tiêu chí > View > Kết hợp các tiêu chí|Chỉ user phù hợp toàn bộ filter. Chú ý User Group không được nhầm Department.
Ba trạng thái user và Cashier|QA active/inactive/terminated, cashier/non-cashier|Đổi User Status và Cashier status > View|Đúng tập từng trạng thái, không bỏ terminated hoặc nhận inactive như active.
Mở đúng user sau sort và chọn dòng|Hơn 20 user QA|Sort Login Name > Chọn dòng thứ hai > Edit|Form nhận đúng UserID/LoginName, không dòng trước khi sort.
New và Edit không chọn dòng|Không chọn user|New > Close > Edit/Delete|New mở form sạch, Edit/Delete yêu cầu chọn user.
Xóa user độc lập|QA_USER_DELETE riêng không có giao dịch|Delete > No > Delete > Yes > View > Thử login|Hủy giữ nguyên, xác nhận xóa đúng user. User bị xóa không đăng nhập được.
Xóa user đã có nghiệp vụ|QA_USER_USED có activity/shift/booking|Thử Delete trên fixture QA > Kiểm lịch sử và quyền|Kỳ vọng: bảo toàn dấu vết nghiệp vụ và liên kết, không xóa mất chứng từ hay để cashier vô chủ.|P0''')
spec('SC-10','''Tạo user mới|Login=QA_NEW_USER; First/Middle/Last; Password/Confirm=QApass2026; Job Title Department Group hợp lệ|New > Điền đủ thông tin > Save > Login user mới|Tạo một user và PasswordStatus=false. Lần đăng nhập đầu bắt buộc đổi mật khẩu.|P0
Login Name trùng và khác hoa thường|QA_EXISTING; biến thể qA_eXiStInG và khoảng trắng|New > Save từng Login Name|Báo Login Name already exists, không tạo user trùng.
Confirm Password khác Password|Password=QApass2026; Confirm=QApass2027|Save|Báo Password and Confirm Password do not match.
Sửa user không đổi mật khẩu|User QA đã qua lần đăng nhập đầu|Edit > Đổi Address > Save > Login lại|Giữ PasswordStatus và mật khẩu hiện tại, không bắt đổi lại chỉ vì sửa địa chỉ.
Đổi mật khẩu từ quản lý user|User QA active|Edit > Đổi Password và Confirm > Save > Login mật khẩu mới|Mật khẩu mới hiệu lực và buộc đổi lần đầu theo PasswordStatus=false. Có lịch sử Change.|P0
Không kích hoạt lại terminated|QA_TERMINATED Status=-1|Edit > Đổi Status thành Active > Save|Bị chặn A terminated user cannot be activated again.
Tắt Active và đăng nhập|QA active độc lập|Đổi Status=Inactive > Save > Login QA đó|Không đăng nhập được. Bật Active lại trên user chưa terminated có hiệu lực.
Tạo cashier|User mới QA Is Cashier=true|Save > Mở lại > Login ca|CashierNo được sinh theo ID×17 khi tạo mới, đúng user và vào ca theo quyền/cấu hình.|P0
Reset password khi user chưa lưu|Form user mới ID=0|Reset Pws|Yêu cầu lưu user trước, không reset user xem trước.
Reset password hủy và xác nhận|QA_RESET inactive; email QA test|Reset > No > Thử mật khẩu cũ > Reset > Yes|No giữ mật khẩu cũ. Yes sinh mật khẩu tạm 8 ký tự có chữ và số, PasswordStatus=false, hạn mới 60 ngày và user không terminated về Active.|P0
Reset user terminated|QA_TERMINATED riêng|Reset > Confirm|Mật khẩu có thể reset theo luồng nhưng Status vẫn -1, không kích hoạt và không đăng nhập được.
Reset không có Email|QA_RESET_NO_EMAIL|Reset > Confirm|Reset thành công, thông báo email không được gửi vì thiếu địa chỉ. Mật khẩu mới vẫn hiệu lực.
Gửi email reset trên sandbox|SMTP test inbox QA, template reset có placeholder|Reset > Chấp nhận gửi email theo luồng UI > Kiểm inbox test|Đúng người nhận QA, LoginName/FullName được thay vào template, lịch sử gửi thành công. Không gửi tới email người thật.
Reset thành công nhưng lỗi SMTP|SMTP test bị ngắt hoặc cấu hình lỗi mô phỏng|Reset > Gửi mail > Login bằng mật khẩu mới|Thông báo reset đã xong nhưng gửi mail thất bại. Không khôi phục mật khẩu cũ hoặc báo toàn bộ reset thất bại.
Nhấp Reset nhiều lần|QA_RESET; Slow network|Bấm Reset liên tiếp > Kiểm thông báo/Email và đăng nhập|Kỳ vọng: có khóa busy, không phát hành nhiều mật khẩu không rõ cái cuối hiệu lực.|P0
Ứng dụng được phép truy cập|User QA; các cờ PMS POS Inventory PBX Smart Card Booking Online|Đổi từng checkbox > Save > Mở lại > Đăng nhập nơi đã cấu hình test|Lưu đúng từng cờ. Quyền PMS thực tế phù hợp cấu hình, các app ngoài chỉ kiểm khi có môi trường kết nối.''')
for f in ['Login Name','Password','Confirm Password','First Name','Last Name','Middle Name','Job Title','Department','User Group']:
 add('SC-10','Bỏ trống '+f,'Các trường khác hợp lệ; '+f+' trống',['New/Edit user QA.','Xóa '+f+'.','Save.'],'Thông báo yêu cầu '+f+' theo validation hiện hành, không lưu user thiếu trường bắt buộc.')
for f in ['First Name','Middle Name','Last Name','Sex','Job Title','Department','User Group','Date of Birth','Pws expire date','Email Address','Address','Telephone','Hand phone','Communication','Postal Code','Resident']:
 add('SC-10','Lưu và đọc lại '+f,'Giá trị QA hợp lệ khác ban đầu cho '+f,['Edit user QA.','Đổi '+f+'.','Save, Close, View rồi Edit lại.'],'Trường '+f+' giữ đúng giá trị và đúng quan hệ. Không thay password hoặc trạng thái ngoài lựa chọn.',basis='Kỳ vọng hồi quy')
spec('SC-04','''Search lịch sử theo User Type|QA có wrong login và Change password; user khác có lịch sử riêng|Nhập User > Chọn All Types > Search > Chọn Change rồi Wrong|Đúng tài khoản và loại sự kiện, không trộn user cùng tên gần nhau.
Lịch sử Wrong sau login sai|QA_LOGIN_TEST; ghi thời gian trước test|Login sai mật khẩu > Mở Password History > User QA Type Wrong > Search|Có bản ghi sai với user/thời điểm/IP theo trường lưới hiện hành, không ghi mật khẩu dạng rõ.
Lịch sử Change sau đổi hoặc reset|QA_CHANGE và QA_RESET|Đổi mật khẩu hoặc reset > Search Type Change|Có sự kiện đúng user/time, không lưu/hiện mật khẩu cũ mới dạng rõ.|P0
Username không có dữ liệu|QA_NO_USER_HISTORY|Search|Lưới rỗng, không giữ lịch sử user trước.
Excel chưa hỗ trợ|Form Password History hiện tại|Quan sát nút Excel > Có dữ liệu Search > Thử nếu nút được bật trên bản test|Theo source hiện tại Excel disabled. Ghi nhận chưa hỗ trợ export, không coi nút disabled là export thành công.
Không có quyền xem|QA_NONE|Mở Password History từ menu và URL được lưu trước|Không xem được lịch sử khi không có quyền, không lộ thông tin tài khoản khác.|P0''')
for sid,kind in [('SC-05','user'),('SC-06','group')]:
 spec(sid,'''Tải và chọn đúng chủ quyền|Hai user/group QA khác bộ quyền|Mở màn > Chọn A > Đọc cây > Chọn B > Đọc lại|Tên chủ quyền và trạng thái tick đúng từng đối tượng, không giữ tick A cho B.
Function Rights và Data Rights riêng|User/group QA có tập quyền khác ở hai danh mục|Chọn Function Rights > Tick một quyền QA > Save > Chọn Data Rights > Đọc cây > Save > Mở lại|Hai danh mục được lưu độc lập, không xóa/ghi nhầm quyền có cùng ID ở bảng còn lại.|P0
Expand Collapse và tick node cha|Nhóm quyền QA có nhiều leaf ở nhiều cấp|Mở rộng/thu gọn > Tick/bỏ tick node cha > Quan sát các leaf > Save > Mở lại|Trạng thái full/partial/none đúng các leaf, chỉ leaf hợp lệ được lưu, không mất lựa chọn ẩn khi collapse.
Save và OK|Chủ quyền QA đã chọn|Thay tick > Save > Mở lại > Thay tick khác > OK|Save ghi đúng và giữ luồng, OK ghi rồi đóng, không nhân đôi các bản phân phối.
Không chọn đối tượng hoặc cây chưa tải|Chưa chọn user/group; mạng chậm khi đổi lựa chọn|Bấm Save/OK|Bị chặn, yêu cầu chọn đối tượng hoặc đợi cây tải. Không lưu tập rỗng từ cây đang loading.|P0
Close không lưu|Đã đọc quyền ban đầu QA|Thay tick > Close > Mở lại cùng đối tượng|Giữ nguyên tập đã lưu, thay đổi chưa Save không ảnh hưởng quyền.
Kiểm quyền sau login lại|QA có quyền Profile View, không có Profile Delete ban đầu|Cấp/thu quyền trên user/group QA > Save > Logout QA > Login lại > Thử chức năng Profile tương ứng|UI và truy cập đúng quyền mới. Không dùng cache quyền cũ sau đăng nhập lại.|P0
Data right giới hạn phạm vi|QA_PROP_A và QA_PROP_B; dữ liệu hai vùng/property đã cấu hình|Cấp Data Rights một phạm vi > Login lại > Search/Export nghiệp vụ|Kỳ vọng: chỉ dữ liệu được phép được xem/xuất. Cần đối chiếu quy tắc phạm vi từng data right trước kết luận.|P0''')
spec('SC-05','''Kế thừa quyền nhóm không override|QA_USER thuộc QA_GRP đã được cấp quyền A|Chọn user > Giữ A checked > Save > Login lại|User vẫn được A, không sinh override vô nghĩa hoặc mất quyền nhóm.|P0
Thu quyền nhóm tại cá nhân|Nhóm có A, user A đang checked|Bỏ tick A ở User mapping > Save > Login lại|User bị thu A riêng, user khác cùng group vẫn có A.|P0
Cấp bổ sung ngoài nhóm|Group không có B|Tick B cho user > Save > Login lại|User có B ngoài quyền nhóm, các user cùng group không tự nhận B.|P0
Xóa override bằng cách trở về lựa chọn nhóm|User đang có A bị thu và B được bổ sung|Tick A, bỏ B để khớp quyền nhóm > Save > Mở lại/login|Quyền user trở về theo group, không đảo sai vì lưu chồng các override cũ.|P0
Excel quyền user|QA_USER đang chọn|Excel > Mở file > Đối chiếu cây Function/Data|File đúng user/danh mục và quyền hiệu lực, không user đã xem trước.
Chỉ user active trong danh sách|QA active/inactive/terminated|Mở danh sách chọn User|Theo source chỉ user Status=1 được tải. Không gán nhầm user bị ẩn.''')
spec('SC-06','''Group active và thành viên|QA_GRP_A active có user active và inactive; QA_GRP_B inactive|Chọn group A > Đọc thành viên > Mở danh sách group|Chỉ group active được chọn và danh sách thành viên active đúng group.
Bảo vệ xóa toàn bộ quyền group|Group QA đã có ít nhất một quyền|Bỏ chọn toàn bộ cây > Save|Báo Save cancelled: no functions ticked, không xóa sạch group rights.|P0
Thay đổi group không ảnh hưởng group khác|QA_GRP_A/B khác nhau|Cấp quyền leaf cho A > Save > Mở B > Login user từng group|Chỉ A và user kế thừa phù hợp nhận thay đổi, B giữ nguyên.
Quyền cá nhân sau thay đổi nhóm|User QA có override riêng, nhóm thay quyền A|Save thay quyền group > Mở lại User mapping > Login user|Quyền hiệu lực khớp phép kết hợp hiện tại giữa group và override, không mặc định cộng gộp đơn giản. Ghi rõ tick cũ/mới để đối chiếu.|P0''')
d['datasets'].append(['DS-SECURITY','User và nhóm quyền QA','QA_GRP_A/B active, QA_GRP_OFF inactive; user active/inactive/terminated; QA_FN_A/B và QA_DATA_A/B là leaf thử.','Dùng một người quản trị QA độc lập giữ quyền phục hồi. Thử quyền trên Profile/Reservation, không cần chạy menu Admin/Report. SMTP dùng test inbox.','Ghi snapshot group/user rights trước test. Không xóa user hoặc quyền thật đang dùng.'])
d['gaps'].append(['FULL-G10','Security','Quyền cá nhân so với nhóm','Source sử dụng quyền nhóm kết hợp override theo cơ chế đảo quyền, không phải chỉ cộng hai danh sách.','SC-05 và SC-06 bốn tổ hợp quyền','Sau Save và login lại, quyền hiệu lực phải khớp tick đã chọn và tác động nhóm.','User mapping','Cần chạy xác minh'])

# Rà soát view có source nhưng không có đường mở hiện hành để công bố rõ độ phủ.
inactive={
 'Profile/Index.cshtml':'Bộ chọn loại profile cũ. Menu hiện mở trực tiếp từng loại.',
 'Profile/NewProfileModal/ProfileIndividual.cshtml':'Form Individual khác với form Individual đang gọi từ menu; cần xác minh lối dùng.',
 'Profile/TestExportProfile.cshtml':'Trang thử xuất dữ liệu, không thấy menu người dùng.',
 'Reservation/NewGroupReservation - backup.cshtml':'Bản backup, không phải màn nghiệm thu hiện hành.',
 'Reservation/RateQuery.cshtml':'Menu Rate Query đang bị comment; cần xác minh trước khi dùng.',
 'Reservation/RateCodeAuthor.cshtml':'Có route/view nhưng không có menu Reservation hiện hành; liên quan phân quyền giá.',
 'Reservation/Options/Option.cshtml':'Partial Options cũ. Luồng hiện dùng các partial tách riêng trong OptionsHost/NewReservation.',
 'Reservation/Billing/Post.cshtml':'Biến thể posting, phải xác minh lối gọi so với Posting.cshtml.',
 'Reservation/Billing/Posting.cshtml':'Biến thể posting cũ; Billing hiện nạp PostingNew.cshtml.',
 'Accounting/AccountingSearch_BackUp.cshtml':'Bản backup của Search AR, không phải menu hiện hành.',
 'Cashiering/EInvoiceManager.cshtml':'Màn e-invoice cũ, lối menu bị comment; menu hiện dùng EInvoiceInvoice.',
 'Cashiering/Index.cshtml':'Trang index trống/placeholder, không có nghiệp vụ riêng trong menu.',
 'FrontDesk/Index.cshtml':'Trang index placeholder, menu mở từng chức năng trực tiếp.',
 'FrontDesk/TelephoneSwitch.cshtml':'View có source nhưng chưa thấy lối mở trong menu hiện hành.',
 'FrontDesk/MapTransactionCode.cshtml':'Biến thể mapping cũ; menu Night Audit dùng MapTransaction.',
 'RoomManagement/Index.cshtml':'Trang index placeholder, menu mở trực tiếp các màn.',
 'HouseKeeping/MakeupServiceRoom.cshtml':'Biến thể cũ; Make up Service Room hiện gọi TurndownManagement.',
 'Home/Privacy.cshtml':'Trang Privacy mẫu, không phải nghiệp vụ PMS.'
}
# Card Management và cấu hình reader chỉ nằm trong ADMIN hiện hành, nên loại cả test mở rộng cũ.
excluded_admin={'Miscellaneous/CardManagement.cshtml','Miscellaneous/ConfigComputerCardReader.cshtml'}
screens[:]=[s for s in screens if s['id'] not in ['MI-04','MI-05']]
cases[:]=[c for c in cases if c['sid'] not in ['MI-04','MI-05']]
byid={s['id']:s for s in screens}
exclude={'Shared/_Layout.cshtml','Shared/_CardManagement.cshtml','Shared/Navbar.cshtml','Shared/Error.cshtml','Shared/_ValidationScriptsPartial.cshtml','Reservation/ReservationOptionsHost.cshtml'}|excluded_admin
mapped=collections.defaultdict(list)
for s in screens:mapped[s['view']].append(s['id'])
for rel,note in inactive.items():
 path='WebApp/Views/'+rel
 if path not in views:continue
 sid='LEG-'+str(len([s for s in screens if s['id'].startswith('LEG-')])+1).zfill(2)
 menu={'Profile':'Profile','Reservation':'Reservation','Accounting':'Cashiering','Cashiering':'Cashiering','FrontDesk':'Frontdesk','RoomManagement':'Room Management','HouseKeeping':'House Keeping','Home':'Home'}[rel.split('/')[0]]
 screen(sid,menu,Path(rel).stem+' (cần xác minh lối mở)',path,'Chỉ chạy khi phiên bản triển khai có lối mở tương ứng',scope='Source dự phòng / chưa xác minh',active=False,note=note)
 add(sid,'Xác minh đường mở của '+Path(rel).stem,'Phiên bản triển khai đang test',['Kiểm tra menu và chức năng gọi tương ứng.','Nếu có lối mở được sản phẩm xác nhận, mở màn và đối chiếu với form hiện hành.','Nếu không có lối mở, ghi Blocked và lý do.'],note+' Không đánh Pass cho nghiệp vụ chỉ vì file source tồn tại.',basis='Cần xác nhận')
 mapped[path].append(sid)

# Mọi view thực sự chưa được gán đều phải được chỉ rõ, không âm thầm bỏ sót.
for path,v in views.items():
 rel=path.replace('WebApp/Views/','')
 if path in mapped or rel in exclude:continue
 if rel.startswith('Shared/'):continue
 sid='AUX-'+str(len([s for s in screens if s['id'].startswith('AUX-')])+1).zfill(2)
 mod=v['module'];menu={'Profile':'Profile','Reservation':'Reservation','Accounting':'Cashiering','Cashiering':'Cashiering','FrontDesk':'Frontdesk','HouseKeeping':'House Keeping','RoomManagement':'Room Management','NightAudit':'Night Audit','Miscellaneous':'Miscellaneous','EInvoice':'Cashiering','User':'He thong','Home':'Home'}.get(mod,mod)
 screen(sid,menu,(v['titles'][0] if v['titles'] else Path(path).stem),path,'Màn cha tương ứng > '+Path(path).stem,scope='Form phụ cần đối chiếu đường mở',note='Không có mục menu độc lập, cần đi từ form cha.')
 openclose(sid)
 add(sid,'Đối chiếu dữ liệu form phụ với màn cha','Bản ghi QA được chọn tại màn cha',['Mở form phụ qua màn cha.','Đối chiếu ID, tên, bộ lọc và dữ liệu với bản ghi chọn.','Thực hiện Search/View nếu có, Close quay lại màn cha.'],'Đúng bản ghi và ngữ cảnh. Nếu không có lối mở hiện hành, Blocked và ghi lý do, không tự gọi URL đoán.',basis='Cần xác nhận')
 mapped[path].append(sid)

# Kiểm thử chung và liên thông bổ sung qua đủ vòng đời khách.
spec('IT-01','''Toàn vòng đời khách lẻ|Individual QA mới; room STD sạch; rate VND; payment cash|Tạo Profile > New Reservation D..D+2 > Assign > Deposit > Check In > Post Minibar > Post charge > Payment > Early Departure hoặc Due Out Check Out|Profile, booking, room, deposit, folio, cashier và Home đồng bộ. Tổng tiền thu và charge đối chiếu được, khách đã trả không còn in-house.|P0
Đoàn có master và sharer|Đoàn 2 phòng, một main có sharer; routing ROOM về master|Tạo đoàn > Split > Auto Assign > Group Check In > Post room/minibar > Thanh toán guest và master > Check-out từng phòng|Tổng phòng/người đúng, không post trùng sharer. Phòng cuối đóng master khi đủ điều kiện, các folio cân bằng.|P0
Hủy rồi khôi phục và nhận phòng|Reserved QA có quota allotment; chưa có payment|Cancel > Đối chiếu quota > Reinstate > Assign > Check In|Quota giải phóng và giữ lại đúng, không đếm hai lần sau Reinstate.|P0
Room Move và meal card|Khách QA đang ở có card và meal entitlement|Room Move > Mở Meal Management và Card > Dùng thiết bị giả lập/môi trường test kiểm thông tin|Các nghiệp vụ dùng đúng khách/phòng mới theo quy tắc đồng bộ, không dùng phòng cũ hoặc cấp trùng quyền ăn.|P0
Profile merge với booking và AR|Hai profile QA có booking/AR riêng|Merge > Mở booking/AR/Billing > Tìm nguồn và đích|Các liên kết cập nhật thống nhất, số dư và giao dịch không mất/nhân đôi.|P0
Cuối ngày qua Night Audit|Dữ liệu QA có khách due in/out, charge, shift, meal, OOO và allotment|Xử lý toàn bộ lỗi bắt buộc > Posting Room > Kiểm tổng > Run Night Audit > Mở Home, Room Availability, Meal, Reservation|Business Date tăng đúng một lần. Room charge/quota/meal/ngày hiển thị thống nhất, không post trùng đêm.|P0
AR và e-invoice từ folio|Booking QA đã thanh toán/chuyển AR, có FolioVAT đủ điều kiện|Mở AR đối chiếu > New Invoice > Preview > Issue trên sandbox nhà cung cấp > View Log|Tiền folio/AR/invoice và thuế thống nhất. ID/serial/invoice no đúng, không xuất bản invoice trùng.|P0''')
for sid in ['CH-01']:
 spec(sid,'''Phân quyền ở lối vào và thao tác|QA_FULL, QA_VIEW, QA_NONE; form trong các menu phạm vi|Đăng nhập từng user > Mở menu > Thử New/Edit/Delete/Post/Export theo quyền|Đúng quyền hiệu lực ở UI và thao tác. Người không có quyền không ghi hoặc xem dữ liệu bằng URL lưu trước.|P0
Phiên hết hạn khi form đang mở|Popup QA chưa lưu|Hết hạn phiên trong môi trường test > Save/Post > Đăng nhập lại|Không ghi bằng user cũ hoặc ID=0, có yêu cầu đăng nhập; dữ liệu tiền không phát sinh trùng.|P0
Night Audit khóa nghiệp vụ|QA_A chạy audit; QA_B mở các form ghi|Trong audit thử Save Reservation, Check In, Posting, Payment, cập nhật phòng > Audit xong thử lại|Các thao tác thuộc phạm vi khóa bị chặn rõ. Sau audit form nạp Business Date mới và dùng lại được.|P0
Chuyển menu khi popup lồng nhau|Reservation > Billing > Posting hoặc Profile picker|Mở/đóng từng lớp > Chuyển menu > Mở lại|Không mất scroll/nút, không backdrop che toàn trang, không nhân đôi event submit.
Ký tự đặc biệt trong dữ liệu|Tên/Notes QA có tiếng Việt, O'Neil, &, <tag>, xuống dòng|Nhập và Save trong Profile/Reservation/AR > Search và Export|Giữ đúng nội dung, không lỗi SQL/HTML hoặc thực thi markup khi xem lại.
Các nút nghiệp vụ khi không chọn dòng|Mỗi form có Edit/Delete/Detail/Post/Transfer|Bỏ chọn mọi dòng > Thử từng nút trên form|Có hướng dẫn chọn dòng, không lấy selection ẩn từ lần trước.
Không có dữ liệu sau lần xem có dữ liệu|Mỗi màn Search/View|View có kết quả > Đổi filter thành QA_NO_MATCH > View|Lưới, tổng, chi tiết và export cùng trạng thái rỗng, không giữ tiền hoặc dòng cũ.
Đổi kích thước và thao tác bàn phím|1366x768,1920x1080,390x844; zoom 100%/125%|Mở từng form > Tab qua input > Scroll ngang/dọc > Thử Save/Close|Label, lỗi và nút thao tác đọc/đến được. Không che trường bắt buộc hoặc nút xác nhận.
Lỗi dịch vụ và thử lại|Offline/timeout môi trường test; fixture có Reference duy nhất|Search hoặc Save/Post > Gây lỗi > Online lại > Kiểm dữ liệu rồi retry|Thông báo lỗi rõ, bỏ loading và mở lại thao tác được. Trước retry kiểm không phát sinh bản ghi hoặc charge trùng.|P0''')

d['datasets'].extend([
 ['DS-PROFILE','Sáu loại hồ sơ','Individual: Code 13 ký tự QAIND00000001, tên theo gợi ý UI, Nationality Việt Nam. Company/TA/Source/Group/Contact có Code QA riêng <=13 ký tự.','Tạo QA_A/QA_B để phân biệt selection. Email qa.test@example.com; Phone 0901234567; CCCD 012345678901.','Mã mẫu cần thay nếu đã có. Không dùng dữ liệu cá nhân thật.'],
 ['DS-PROFILE-MERGE','Hai profile để merge','QA_SRC/QA_DST cùng loại, địa chỉ khác nhau, nguồn có trường trống. RoomNights 2 và 3; các tổng khác ghi snapshot trước.','Tạo liên kết booking/AR/folio/accompany/trace/routing ở nguồn. Ghi ID trước gộp.','Mỗi lần merge dùng cặp mới vì nguồn bị xóa sau khi thành công.'],
 ['DS-ALL','Allotment và overbooking','QA_ALL_A/QA_ALL_B; STD 10 phòng vật lý; quota A=5, B=1 mỗi ngày D+1..D+3.','Tạo type/stage trong RESERVATION. Rate/room master dùng cấu hình có sẵn, không test menu Admin.','Transfer 2: kỳ vọng A=3 B=3 từng ngày.'],
 ['DS-RATE','Giá thuế và giảm giá','Rate QA 1000000 VND/đêm; một rate nhiều đêm 100000/200000/300000; các mức thuế/phí lấy từ môi trường.','Ghi rõ rate gross/net, thuế/phí, tỷ giá và quy tắc làm tròn trước test.','Không giả định VAT/service mặc định 10%/5% khi source/config chưa xác nhận.'],
 ['DS-BILL','Folio và giao dịch','Booking QA 2 window; charge 100000, 200000; payment 50000; có mẫu folio khóa, closed và balance VND/USD.','Ghi snapshot số tiền trước thao tác. Split 100000 theo 30% phải có 30000+70000, tổng giữ nguyên.','Post/Payment/Transfer/Adjustment dùng fixture mới và Reference QA duy nhất cho từng case.'],
 ['DS-TRACE','Trace message và thông báo','Department QA_A/B/C; trace resolved/unresolved D..D+2; message có kỳ hiệu lực; khách có sinh nhật hôm nay và ngày khác.','Đăng nhập user từng department để kiểm phạm vi nhận và counter.','Test gửi message chỉ trên môi trường QA và người nhận QA.'],
 ['DS-LOGIN','Trạng thái đăng nhập','QA_LOGIN, QA_FIRST, QA_INACTIVE, QA_TERMINATED, QA_EXPIRED, QA_EXP0/1/5/6, QA_RENEW.','Chuẩn bị trước bằng dữ liệu test với người quản trị. Test LoginName hoa/thường và chuỗi sai 5 lần trên tài khoản riêng.','Ngày hết hạn dùng ngày máy chủ. Các nghiệp vụ PMS dùng Business Date D.'],
 ['DS-STATE','Trạng thái booking','Theo code các luồng chính: 0 Reserved, 1 Checked In, 2 Checked Out, 3 Canceled, 4 Waitlist, 5 Due In, 6 Due Out, 7 No Show.','Đối chiếu nhãn hiển thị và fixture hiện tại trước khi chạy. Không sửa trực tiếp trạng thái trên môi trường thật.','Các nghiệp vụ có thể tính Due In/Out theo D; dùng trạng thái và ngày phù hợp.']
])

# Chốt lại các luồng đã đọc sâu sau khi đối chiếu controller/service hiện hành.
byid['BL-01']['view']='WebApp/Views/Reservation/Billing/PostingNew.cshtml'
for c in cases:
 if c['sid']=='BL-01':c['ref']=byid['BL-01']['view']
 if c['sid']=='RO-05' and c['title']=='Trạng thái không cho Cancel':
  c['data']='QA Checked Out; QA Checked In đã qua ArrivalDate hoặc đã có folio/changes'
  c['expected']='Checked Out bị chặn. Checked In qua ngày đến hoặc có giao dịch không được hủy check-in. Không chuyển ngược thành Canceled.'
 if c['sid']=='RO-06' and c['title']=='Trạng thái không được phép':
  c['data']='QA Reserved, Due In, Due Out, Waitlist, NoShow'
  c['expected']='Bị chặn Reinstate cho các trạng thái này, không thay đổi booking.'
 if c['sid']=='RO-06' and c['title']=='Khôi phục booking đã hủy':
  c['expected']='Status từ Canceled về Reserved (0), RoomID/RoomNo được xóa. Chưa tự gán lại phòng cũ, có nhật ký đổi trạng thái.'
 if c['sid']=='RO-06' and c['title']=='Khôi phục khi phòng đã được giữ lại':
  c['expected']='Reinstate xóa RoomID/RoomNo cũ nên không chiếm lại phòng đã có người giữ. Sau đó Assignment phải kiểm tra lại availability.'
 if c['sid']=='RO-01' and c['title']=='Alert Check In':
  c['steps']='1. Chọn QA_DI có nhiều alert Check-In.\n2. Check In, đọc và OK lần lượt từng alert.\n3. Chọn No tại xác nhận Check In cuối.\n4. Thử lại và chọn Yes.'
  c['expected']='Các alert hiện lần lượt, đúng khách/Area. No tại xác nhận cuối không check-in. Yes mới xử lý các điều kiện check-in.'
 if c['sid']=='BL-10' and c['title']=='Advance Bill và Post All/Post to date':
  c['title']='Advance Bill Post All và Post to date'
  c['data']='QA Checked In phòng thật; Arrival=D; Departure=D+4; đủ giá 4 đêm'
  c['expected']='Post to date=D+1 đăng hai đêm D và D+1. Mở lại còn D+2..D+3. Post All chỉ đăng hai đêm còn lại, không post đêm Departure hoặc lặp đêm đã đăng.'
  c['priority']='P0';c['basis']='Chức năng trong code'
for g in d['gaps']:
 if g[0]=='FULL-G04':
  g[3]='Advance Bill có xử lý tại NightAudit và được gọi từ Settlement. Cần kiểm tra chống post trùng và lỗi một phần.'
  g[4]='BL-10 Advance Bill và các ca biên PostAdvanceBill';g[5]='Đêm đã ghi không post lại; thiếu giá chặn trước khi ghi, lỗi một phần nêu rõ đêm đã đăng.';g[7]='Cần chạy xác minh'
 if g[0]=='GAP-15':
  g[3]='Lost And Found có lối vào FRONTDESK. Card Management và Config Computer - CardReader chỉ nằm trong ADMIN nên đã loại khỏi ca chạy. Bản backup/legacy còn lại cần xác minh lối mở.'
 if g[0]=='GAP-14':g[6]='Services/Controllers các phân hệ trong phạm vi và dữ liệu SQL'
spec('RO-05','''Undo check-in ngay ngày đến chưa có giao dịch|QA vừa check-in Arrival=D, chưa có folio/changes, không có sharer đang ở|Cancel > Xác nhận hủy check-in theo dialog > Kiểm tra booking và phòng|Booking về Due In, không thành Canceled. FO phòng về vacant khi không còn khách khác. Tùy chọn Dirty được áp dụng đúng.|P0
Main có sharer đang ở không được undo trước|Main QA và sharer đều In House|Cancel main trước > Thử hủy check-in sharer rồi main khi đủ điều kiện|Lần đầu bị chặn yêu cầu cancel sharer trước. Không bỏ sharer đang ở trong phòng bị giải phóng.|P0
Hủy master khi còn guest chưa hủy|Đoàn QA có master và guest Reserved|Cancel master > Hủy các guest > Cancel master khi đủ điều kiện|Chặn master khi khách con chưa xử lý. Khi toàn bộ guest hủy, master cập nhật đúng, không tác động đoàn khác.''')
spec('RO-06','''Undo Check In chưa có folio detail|QA In House Status=1 không có giao dịch|Reinstate > Yes > Mở booking và phòng|Booking về Due In (5). Phòng main về vacant khi không còn khách khác, không tạo giao dịch âm.|P0
Không undo Check In đã có giao dịch|QA In House đã có FolioDetail|Reinstate > Yes|Báo không thể reinstate, booking và tiền giữ nguyên.
Undo Check Out|QA Checked Out Status=2|Reinstate > Yes > Refresh|Booking về Due Out (6), có log cũ 2 mới 6. Đối chiếu trạng thái folio/phòng để ghi chênh lệch tích hợp nếu có.|P0''')
spec('BL-10','''Advance Bill thiếu một đêm giá|Checked In thật, Departure=D+3 nhưng thiếu giá D+1 trong fixture QA|Settlement > Advance Bill > Post All|Báo danh sách ngày thiếu rate. Không đêm nào được post trước khi lỗi thiếu giá được giải quyết.|P0
Advance Bill ngày vượt Departure và trước kỳ còn lại|Departure=D+3; To=D+4 hoặc To trước ngày còn đăng|Post to date với từng giá trị|Vượt Departure bị chặn. Trước kỳ còn lại báo không còn đêm để post.
Advance Bill hết đêm và phòng pseudo|Booking đã post hết; Reserved; pseudo; master|Mở Advance Bill từng mẫu|Hết đêm hiển thị không còn đêm và vô hiệu nút Post. Chỉ khách checked-in phòng thật đủ điều kiện được phép.
Advance Bill lỗi một phần và retry|Fixture 3 đêm, mô phỏng lỗi fixed/package sau khi room charge một đêm đã ghi|Post All > Ghi đêm đã post trong thông báo > Reload folio > Thử lại|Thông báo số đêm đã post và đêm lỗi. Retry không đăng lại tiền phòng đã ghi. Không đánh tất cả thành công khi có lỗi.|P0
Hai phiên Advance Bill cùng booking|QA Checked In thật có 3 đêm chưa đăng|Hai phiên cùng Post All > Kiểm folio và trạng thái remaining|Không post trùng cùng đêm. Phiên sau thấy kỳ còn lại hoặc không còn đêm.|P0
USD còn dư khi Settlement|Folio QA có balanceUSD khác 0|Interim Bill hoặc Early Departure > OK|Thông báo settle USD manually, dừng luồng, không tự quy về VND hoặc check-out thiếu thanh toán.''')

# Kỳ vọng bổ sung không mặc định là hành vi đã chứng minh.
byid['CA-21']['nav']='Đã đăng nhập ca > mở /Cashiering/CloseShift khi phiên bản triển khai hỗ trợ route này'
byid['CA-21']['scope']='Route mở rộng, không có mục menu riêng'
byid['CA-21']['note']='Cashier Audit có popup Detail riêng; không mặc định popup Detail là trang CloseShift. Nếu không có lối mở, Blocked.'
byid['CA-X06']['nav']='Đã đăng nhập ca > mở /Cashiering/CashierReport khi phiên bản triển khai hỗ trợ route này'
byid['CA-X06']['scope']='Route mở rộng, không có mục menu riêng'
byid['CA-X06']['note']='Không thấy Cashier Audit hiện hành gọi trang CashierReport. Xác minh route trên bản triển khai; nếu không mở được, Blocked.'
for c in cases:
 if 'Kỳ vọng:' in c['expected'] and c['basis']=='Chức năng trong code':c['basis']='Kỳ vọng hồi quy'
 if 'cần xác minh' in c['expected'].lower() or 'cần xác nhận' in c['expected'].lower():c['basis']='Cần xác nhận'
 if c['sid'].startswith('LEG-'):c['status']='Blocked';c['note']='Chưa xác nhận đường mở. Chỉ chạy nếu màn được dùng trên phiên bản test.'
 c['nav']=byid[c['sid']]['nav']
 # Thêm bước vào form cho ca cũ và mọi ca chỉ nêu nghiệp vụ, để người test tự dùng được từng dòng.
 if not c['steps'].startswith('1. '+c['nav']):
  st=re.sub(r'^\d+\.\s*','',c['steps'],flags=re.M).splitlines()
  c['steps']='\n'.join(f'{i}. {x}' for i,x in enumerate([c['nav']]+st,1))
 if c['menu']=='Kiểm thử chung':c['menu']='Chung'
 if c['menu']=='Liên thông':c['menu']='Lien thong'
 c['note']=c.get('note','')

coverage=[]
for path,v in views.items():
 ids=[s['id'] for s in screens if s['view']==path]
 count=sum(c['sid'] in ids for c in cases)
 rel=path.replace('WebApp/Views/','')
 state='Có test case' if ids else ('Loại trừ: menu ADMIN' if rel in excluded_admin else 'Thành phần giao diện dùng chung / host')
 if ids and all(not byid[i]['active'] for i in ids):state='Cần xác minh lối mở / source cũ'
 coverage.append(dict(view=path,forms=v['titles'],screen_ids=ids,cases=count,state=state,labels=v['labels'],actions=[x for x in v['buttons']+v['links'] if len(x)<70]))
d['coverage']=coverage
d['stats']=dict(collections.Counter(c['menu'] for c in cases));d['source_stats']={'files':len(inv['sources']),'lines':sum(x['lines'] for x in inv['sources']),'views':len(views)}
d['uncovered']=[x['view'] for x in coverage if not x['screen_ids'] and x['view'].replace('WebApp/Views/','') not in exclude]
assert not d['uncovered'],d['uncovered']
assert len(set(c['id'] for c in cases))==len(cases)
assert all(c['steps'] and c['expected'] and c['data'] for c in cases)
(OUT/'full_testcase_data.json').write_text(json.dumps(d,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps({'cases':len(cases),'screens':len(screens),'stats':d['stats'],'conditional':sum(not s['active'] for s in screens),'uncovered':d['uncovered']},ensure_ascii=False))
