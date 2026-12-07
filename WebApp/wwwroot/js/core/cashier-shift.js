// Reuse the signed-in web user; cashier context is prepared automatically without a second login.
function clearCashierShift() {
    localStorage.removeItem("shiftID");
    localStorage.removeItem("shiftName");
    localStorage.setItem("crashierLogin", "NotYet");
}

function ensureCashierShift() {
    var state = "NotYet";
    var expired = false;
    var message = "Unable to continue. Please try again.";
    clearCashierShift();
    $.ajax({
        url: "/Billing/EnsureShift",
        type: "POST",
        async: false,
        headers: { "X-CSRF-TOKEN-HEADERNAME": $("input[name='__RequestVerificationToken']").val() || "" },
        success: function (shift) {
            if (shift && shift.id > 0) {
                localStorage.setItem("shiftID", shift.id);
                localStorage.setItem("shiftName", shift.userName);
                localStorage.setItem("crashierLogin", "InShift");
                state = "InShift";
            }
        },
        error: function (xhr) {
            expired = xhr.status === 401;
            message = xhr.responseJSON?.message || message;
        }
    });
    if (state !== "InShift") {
        if (expired && typeof sessionTimeout === "function") sessionTimeout();
        else if (typeof showToast === "function") showToast("Error", message, false);
    }
    return state;
}
