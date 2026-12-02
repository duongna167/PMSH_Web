// Khi người khác đang chạy Night Audit: phủ lớp chặn thao tác và hiện cảnh báo màu vàng.
// Server cũng chặn mọi yêu cầu (HTTP 423); file này chỉ lo phần hiển thị.
(function () {
    const POLL_MS = 5000;
    let message = "Night Audit is running. You cannot perform any operation until it is finished.";
    let overlay = null;

    function warn() {
        showToast("Warning", message, false);
    }

    function lock() {
        if (overlay || !document.body) return;
        overlay = document.createElement("div");
        // z-index thấp hơn thông báo (20000) để cảnh báo vẫn nhìn thấy
        overlay.style.cssText = "position:fixed;inset:0;z-index:19000;cursor:not-allowed;background:rgba(255,255,255,0.15);";
        overlay.addEventListener("click", warn);
        document.body.appendChild(overlay);
        warn();
    }

    function unlock() {
        if (!overlay) return;
        overlay.remove();
        overlay = null;
        window.pmshNightAuditBlockedAt = 0;
    }

    // Một yêu cầu vừa bị server chặn
    function rejected() {
        window.pmshNightAuditBlockedAt = Date.now(); // toast.js bỏ qua thông báo đỏ phát sinh theo sau
        if (overlay) warn(); else lock();
    }

    // Chặn bàn phím khi đang khóa (vẫn cho F5, F12 và tổ hợp Ctrl)
    document.addEventListener("keydown", function (e) {
        if (!overlay || e.ctrlKey || e.metaKey || e.altKey || e.key === "F5" || e.key === "F12") return;
        e.preventDefault();
        e.stopImmediatePropagation();
        warn();
    }, true);

    // Đăng ký trong prefilter để chạy trước hàm error của từng màn
    if (window.jQuery) {
        jQuery.ajaxPrefilter(function (options, original, xhr) {
            xhr.fail(function (response) {
                if (response.status === 423) rejected();
            });
        });
    }

    const nativeFetch = window.fetch.bind(window);
    window.fetch = async function (...args) {
        const response = await nativeFetch(...args);
        if (response.status === 423) rejected();
        return response;
    };

    async function check() {
        try {
            const response = await nativeFetch("/NightAudit/LockStatus", { cache: "no-store" });
            if (response.ok) {
                const data = await response.json();
                message = data.message || message;
                if (data.locked) lock(); else unlock();
            }
        } catch (e) {
            // mất mạng: giữ nguyên trạng thái, lần sau kiểm tra lại
        }
        setTimeout(check, POLL_MS);
    }

    if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", check);
    else check();
})();
