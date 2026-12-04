// Việt Anh - 03/12/2026
// Tự lấy (hoặc mở) ca thu ngân của chính người đang đăng nhập web, không hỏi mật khẩu lần nữa.
// Trả về "InShift" khi đã có ca; "NotYet" khi không lấy được (ví dụ hết phiên) để màn hiện Cashier Login như cũ.
function ensureCashierShift() {
    var state = "NotYet";
    $.ajax({
        url: "/Billing/EnsureShift",
        type: "POST",
        async: false, // các màn gọi cần biết kết quả ngay trước khi mở popup
        success: function (shift) {
            if (shift && shift.id > 0) {
                localStorage.setItem("shiftID", shift.id);
                localStorage.setItem("shiftName", shift.userName);
                localStorage.setItem("crashierLogin", "InShift");
                state = "InShift";
            }
        }
    });
    return state;
}
