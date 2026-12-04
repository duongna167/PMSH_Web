// Việt Anh - 04/12/2026
// Toàn bộ thông báo của web dùng chung một hộp thoại: người dùng phải bấm trên hộp thoại mới thao tác tiếp được.
//   Xác nhận (confirm) : xanh lá, nút Yes bên trái - No bên phải
//   Cảnh báo (warning) : vàng
//   Lỗi (error)        : đỏ
// Gồm: showToast, DevExpress.ui.notify, alert, confirm, Swal.fire (kiểu dáng ở css/assets/confirm-popup.css).
(function () {
    if (window.PmshDialog) return; // file bị nạp lại bởi màn con

    var TITLES = { confirm: 'Confirm', warning: 'Warning', error: 'Error', success: 'Success', info: 'Information' };
    var ICONS = {
        confirm: '<circle cx="12" cy="12" r="10"/><path d="M9.1 9a3 3 0 0 1 5.8 1c0 2-3 3-3 3"/><line x1="12" y1="17" x2="12.01" y2="17"/>',
        warning: '<path d="M10.29 3.86L1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0z"/><line x1="12" y1="9" x2="12" y2="13"/><line x1="12" y1="17" x2="12.01" y2="17"/>',
        error: '<circle cx="12" cy="12" r="10"/><line x1="15" y1="9" x2="9" y2="15"/><line x1="9" y1="9" x2="15" y2="15"/>',
        success: '<circle cx="12" cy="12" r="10"/><path d="M8 12l3 3 5-6"/>',
        info: '<circle cx="12" cy="12" r="10"/><line x1="12" y1="11" x2="12" y2="16"/><line x1="12" y1="8" x2="12.01" y2="8"/>'
    };

    var queue = [];
    var current = null;

    // Tiêu đề riêng theo thao tác, nhận từ nội dung câu hỏi xác nhận. Thứ tự quan trọng: cụ thể đặt trước.
    var ACTION_TITLES = [
        [/delete[^?]*transaction/i, 'Delete Transaction'],
        [/delete\s+(this\s+)?(reservation|booking)/i, 'Delete Reservation'],
        [/run night audit/i, 'Run Night Audit'],
        [/reinstate/i, 'Reinstate Reservation'],
        [/un-?assign/i, 'Unassign Room'],
        [/break share|sharing guests|charge full rate/i, 'Room Sharer'],
        [/\bsplit\b|create (all )?room sharer/i, 'Split Reservation'],
        [/\bdelete\b|\bremove\b|xóa/i, 'Delete Record'],
        [/check[- ]?in\b/i, 'Check-In Confirmation'],
        [/check[- ]?out\b/i, 'Check-Out Confirmation'],
        [/reset the password/i, 'Reset Password'],
        [/change room status/i, 'Change Room Status'],
        [/recalculate room revenue/i, 'Recalculate Room Revenue'],
        [/merge profile/i, 'Merge Profile']
    ];

    // Chỉ thay tiêu đề chung chung; màn đã đặt tiêu đề riêng thì giữ nguyên
    function isGenericTitle(title) {
        return !title || /^(confirm|confirmation|are you sure\??|message|warning)$/i.test(String(title).trim());
    }

    function actionTitle(content) {
        var plain = String(content || '').replace(/<[^>]*>/g, ' ');
        var found = ACTION_TITLES.filter(function (rule) { return rule[0].test(plain); })[0];
        return found ? found[1] : null;
    }

    function injectStyle() {
        if (document.getElementById('cc-style')) return;
        var style = document.createElement('style');
        style.id = 'cc-style';
        style.innerHTML =
            '.cc-overlay{position:fixed;inset:0;background:rgba(0,0,0,.35);z-index:99999;display:flex;align-items:center;justify-content:center;pointer-events:auto;animation:cc-fade-in .15s ease}' +
            '@keyframes cc-fade-in{from{opacity:0}to{opacity:1}}' +
            '@keyframes cc-slide-in{from{opacity:0;transform:scale(.93) translateY(8px)}to{opacity:1;transform:scale(1) translateY(0)}}' +
            '@keyframes cc-shake{0%,100%{transform:none}25%{transform:translateX(-6px)}75%{transform:translateX(6px)}}' +
            '.cc-box{--cc-color:#009444;--cc-hover:#007a38;background:#fff;border-radius:10px;box-shadow:0 20px 50px rgba(0,0,0,.2);width:340px;max-width:calc(100vw - 32px);overflow:hidden;text-align:left;animation:cc-slide-in .18s ease}' +
            '.cc-box.cc-shake{animation:cc-shake .25s ease}' +
            '.cc-warning{--cc-color:#f59e0b;--cc-hover:#d97706}' +
            '.cc-error{--cc-color:#ef4444;--cc-hover:#dc2626}' +
            '.cc-body{padding:0 0 8px}' +
            '.cc-title{font-weight:700;font-size:14px;color:#fff;background:var(--cc-color);display:flex;align-items:center;gap:8px;padding:7px 20px;line-height:18px;margin-bottom:14px}' +
            '.cc-title svg{flex-shrink:0}' +
            '.cc-message{padding:0 20px;font-size:13px;color:#4b5563;line-height:1.6;max-height:50vh;overflow:auto;overflow-wrap:anywhere}' +
            '.cc-footer{display:flex;gap:8px;padding:14px 20px 18px;justify-content:flex-end}' +
            '.cc-btn{min-width:60px;padding:7px 20px;border-radius:6px;border:none;font-size:13px;font-weight:600;cursor:pointer;transition:background .15s,transform .1s}' +
            '.cc-btn:active{transform:scale(.97)}' +
            '.cc-btn:focus-visible{outline:2px solid #93c5fd;outline-offset:2px}' +
            '.cc-btn-ok{background:var(--cc-color);color:#fff}' +
            '.cc-btn-ok:hover{background:var(--cc-hover)}' +
            '.cc-btn-cancel{background:#f3f4f6;color:#374151}' +
            '.cc-btn-cancel:hover{background:#e5e7eb}';
        document.head.appendChild(style);
    }

    // options: { type, title, message (HTML), text (chữ thuần), ask (hỏi Yes/No) } -> Promise<boolean>
    function open(options) {
        var type = TITLES[options.type] ? options.type : 'info';
        var html = options.message;
        if (html == null) {
            var holder = document.createElement('div');
            holder.textContent = options.text == null ? '' : String(options.text);
            html = holder.innerHTML;
        }
        html = String(html);
        if (!/<[a-z][^>]*>/i.test(html)) html = html.replace(/\r?\n/g, '<br>');

        var title = options.title;
        if (options.ask && isGenericTitle(title)) title = actionTitle(html) || title;

        var item = { type: type, title: title || TITLES[type], html: html, ask: !!options.ask };

        // Thông báo giống hệt đang hiện hoặc đang chờ thì không xếp thêm
        if (!item.ask) {
            var same = [current].concat(queue).filter(function (x) {
                return x && !x.ask && x.title === item.title && x.html === item.html;
            })[0];
            if (same) return same.promise;
        }

        item.promise = new Promise(function (resolve) { item.resolve = resolve; });
        queue.push(item);
        showNext();
        return item.promise;
    }

    function showNext() {
        if (current || !queue.length) return;
        if (!document.body) { document.addEventListener('DOMContentLoaded', showNext); return; }
        injectStyle();

        var item = current = queue.shift();
        var previousFocus = document.activeElement;
        var el = document.createElement('div');
        el.className = 'cc-overlay';
        el.innerHTML =
            '<div class="cc-box cc-' + item.type + '" role="alertdialog" aria-modal="true">' +
              '<div class="cc-body">' +
                '<div class="cc-title">' +
                  '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round">' + ICONS[item.type] + '</svg>' +
                  '<span></span>' +
                '</div>' +
                '<div class="cc-message">' + item.html + '</div>' +
              '</div>' +
              '<div class="cc-footer">' +
                (item.ask
                    ? '<button type="button" class="cc-btn cc-btn-ok">Yes</button><button type="button" class="cc-btn cc-btn-cancel">No</button>'
                    : '<button type="button" class="cc-btn cc-btn-ok">OK</button>') +
              '</div>' +
            '</div>';
        el.querySelector('.cc-title span').textContent = item.title;

        var box = el.querySelector('.cc-box');
        var ok = el.querySelector('.cc-footer .cc-btn-ok');
        var cancel = el.querySelector('.cc-footer .cc-btn-cancel');
        var armedKey = null;

        // Chặn bàn phím tới trang phía sau. Xử lý khi nhả phím để phím không "rơi" xuống màn sau khi đóng.
        function onKeyDown(e) {
            e.stopImmediatePropagation();
            if (e.ctrlKey || e.metaKey || e.altKey || /^F\d+$/.test(e.key)) return;
            e.preventDefault();
            if (e.key === 'Tab' || e.key === 'ArrowLeft' || e.key === 'ArrowRight') {
                if (cancel) (document.activeElement === ok ? cancel : ok).focus();
                else ok.focus();
            } else if (!e.repeat) {
                armedKey = e.key;
            }
        }

        function onKeyUp(e) {
            e.stopImmediatePropagation();
            if (e.key !== armedKey) return;
            armedKey = null;
            if (e.key === 'Enter' || e.key === ' ') done(!(cancel && document.activeElement === cancel));
            else if (e.key === 'Escape') done(!item.ask);
        }

        function done(result) {
            if (current !== item) return;
            window.removeEventListener('keydown', onKeyDown, true);
            window.removeEventListener('keyup', onKeyUp, true);
            el.remove();
            current = null;
            if (previousFocus && previousFocus.focus && document.contains(previousFocus)) previousFocus.focus();
            item.resolve(result);
            setTimeout(showNext, 0);
        }

        // Không cho sự kiện lọt ra ngoài: tránh Bootstrap giành lại focus, popup/menu phía sau tự đóng
        ['focusin', 'mousedown', 'pointerdown', 'touchstart', 'click'].forEach(function (name) {
            el.addEventListener(name, function (e) { e.stopPropagation(); });
        });
        el.addEventListener('click', function (e) {
            if (e.target !== el) return;
            box.classList.remove('cc-shake');
            void box.offsetWidth;
            box.classList.add('cc-shake');
        });
        ok.addEventListener('click', function () { done(true); });
        if (cancel) cancel.addEventListener('click', function () { done(false); });

        window.addEventListener('keydown', onKeyDown, true);
        window.addEventListener('keyup', onKeyUp, true);
        document.body.appendChild(el);
        ok.focus();
    }

    window.PmshDialog = {
        open: open,
        confirm: function (text, title) { return open({ type: 'confirm', title: title, text: text, ask: true }); }
    };

    // ========== showToast ==========
    // Thông báo thành công của showToast vẫn ẩn như trước, chỉ cảnh báo và lỗi hiện lên.
    window.showToast = function (title, message, isSuccess) {
        var rawTitle = String(title == null ? '' : title).trim();
        if (isSuccess === true || /^success$/i.test(rawTitle)) return;
        if (!message) return;
        var isWarning = /^warning$/i.test(rawTitle);
        // Yêu cầu bị chặn do đang chạy Night Audit: chỉ giữ cảnh báo vàng, bỏ thông báo lỗi đỏ của màn gọi
        if (!isWarning && Date.now() - (window.pmshNightAuditBlockedAt || 0) < 1500) return;
        open({ type: isWarning ? 'warning' : 'error', title: rawTitle || null, message: message });
    };

    // ========== alert ==========
    window.alert = function (message) {
        var text = String(message == null ? '' : message);
        var type = /error|fail|cannot|can't|could not|unable|không thể|lỗi/i.test(text) ? 'error'
            : /success|thành công/i.test(text) ? 'success'
            : 'warning';
        open({ type: type, text: text });
    };

    // ========== confirm ==========
    // Hoạt động theo cơ chế RE-TRIGGER — không cần sửa code cũ dùng if(!confirm()) return;
    //   1. Lần gọi đầu: hiển thị hộp thoại, trả về false → hàm hiện tại thoát sớm
    //   2. Người dùng bấm Yes → bấm lại phần tử vừa được bấm
    //   3. Lần gọi lại: trả về true → thao tác được thực thi
    // Hỗ trợ chuỗi confirm (A? rồi B?) tự động qua bộ đếm.
    var lastClickTarget = null;
    var isRetriggering = false;
    var approvedUntil = 0;
    var confirmIndex = 0;

    document.addEventListener('click', function (e) {
        if (isRetriggering || (e.target.closest && e.target.closest('.cc-overlay'))) return;
        lastClickTarget = e.target;
        approvedUntil = 0;
        confirmIndex = 0;
    }, true);

    window.confirm = function (message, title) {
        var myIndex = confirmIndex++;
        if (myIndex < approvedUntil) return true;

        confirmIndex = 0;
        var target = lastClickTarget;

        open({ type: 'confirm', title: title, message: message, ask: true }).then(function (yes) {
            approvedUntil = 0;
            confirmIndex = 0;
            if (!yes || !target) return;
            approvedUntil = myIndex + 1;
            isRetriggering = true;
            try {
                if (typeof jQuery !== 'undefined') jQuery(target).trigger('click');
                else target.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true }));
            } catch (ex) { /* bỏ qua lỗi khi bấm lại */ }
            isRetriggering = false;
        });

        return false;
    };

    // ========== SweetAlert2 ==========
    function normalizeSwal(args) {
        var options = typeof args[0] === 'object' && args[0] !== null
            ? Object.assign({}, args[0])
            : { title: args[0], text: args[1], icon: args[2] };
        if (options.toast) return options;

        var ask = !!(options.showCancelButton || options.showDenyButton);
        var heading = String(options.title || '');
        var type = ask
            ? (options.icon === 'error' ? 'error' : /^warning$/i.test(heading) ? 'warning' : 'confirm')
            : ({ error: 'error', warning: 'warning', success: 'success', info: 'info' }[options.icon] || 'confirm');

        // Hộp thoại chỉ có một câu ở title: chuyển câu đó xuống nội dung và đặt tiêu đề theo loại
        if (!options.text && !options.html && !options.input) {
            options.text = heading;
            options.title = TITLES[type];
        } else if (!heading) {
            options.title = TITLES[type];
        }

        if (ask && !options.input && isGenericTitle(options.title)) {
            var content = [heading, options.text, options.html, options.confirmButtonText].join(' ');
            options.title = actionTitle(content) || options.title;
        }

        // Bỏ tự tắt: người dùng phải bấm nút
        if (options.timer) {
            delete options.timer;
            delete options.timerProgressBar;
            delete options.showConfirmButton;
        }

        if (ask && !options.input && !options.showDenyButton) {
            options.confirmButtonText = 'Yes';
            options.cancelButtonText = 'No';
        }

        delete options.icon;
        delete options.width;
        delete options.confirmButtonColor;
        delete options.cancelButtonColor;
        delete options.denyButtonColor;
        options.reverseButtons = false;
        options.allowOutsideClick = false;

        var custom = Object.assign({}, options.customClass);
        custom.popup = [custom.popup, 'pmsh-swal', 'pmsh-swal-' + type].filter(Boolean).join(' ');
        options.customClass = custom;
        return options;
    }

    function patchSwal() {
        if (!window.Swal || window.Swal.fire.pmshPatched) return;
        var original = window.Swal.fire;
        window.Swal.fire = function () {
            return original.call(this, normalizeSwal(arguments));
        };
        window.Swal.fire.pmshPatched = true;
    }

    patchSwal();
    document.addEventListener('DOMContentLoaded', patchSwal);
    window.addEventListener('load', patchSwal);

    // ========== DevExpress.ui.notify ==========
    // Giữ nguyên cách gọi: notify(message, type, displayTime) hoặc notify({ message, type }).
    if (window.DevExpress && DevExpress.ui) {
        DevExpress.ui.notify = function (message, type) {
            var config = message && typeof message === 'object' ? message : { message: message, type: type };
            if (!config.message) return;
            open({ type: String(config.type || 'info').toLowerCase(), text: config.message });
        };
    }
})();
