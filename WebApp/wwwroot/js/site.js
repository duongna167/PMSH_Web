// Secure UUID compatibility for HTTP deployments.
(function () {
    var provider = window.crypto || window.msCrypto;
    if (!provider || typeof provider.randomUUID === 'function' || typeof provider.getRandomValues !== 'function') return;
    provider.randomUUID = function () {
        var bytes = new Uint8Array(16);
        provider.getRandomValues(bytes);
        bytes[6] = (bytes[6] & 15) | 64;
        bytes[8] = (bytes[8] & 63) | 128;
        var hex = Array.from(bytes, function (b) { return b.toString(16).padStart(2, '0'); }).join('');
        return hex.slice(0, 8) + '-' + hex.slice(8, 12) + '-' + hex.slice(12, 16) + '-' + hex.slice(16, 20) + '-' + hex.slice(20);
    };
})();

﻿// Please see documentation at https://learn.microsoft.com/aspnet/core/client-side/bundling-and-minification
// for details on configuring this project to bundle and minify static web assets.

// Write your JavaScript code.
// Hàm gọi để lấy business-date

// Báo business date cho toàn cục
window.dateTimeSystem = null;
window.dateSystem = null;
async function businessDateGlobal() {
    try {
        const result = await $.ajax({
            url: '/Reservation/GetBusinessDate',
            type: 'GET',
            dataType: 'json',
        });

        // Ví dụ result: "2026-01-29T00:00:00"
        window.dateTimeSystem = result;
        window.dateSystem = result?.split('T')[0] ?? null;

        console.log('dateTimeSystem:', window.dateTimeSystem);
        console.log('dateSystem:', window.dateSystem);

        return result;
    } catch (err) {
        console.error('AJAX GetBusinessDates ERROR', err);
        window.dateTimeSystem = null;
        window.dateSystem = null;
        return null;
    }
}

window.businessDateReady = (async () => {
    await businessDateGlobal();
    await initDateInputs();
})();

/**
 * Chuẩn hóa chuỗi giờ cho <input type="time"> (HTML5 yêu cầu HH:mm).
 * Giá trị config/DB dạng "6:00", "06:00:00", có khoảng trắng… nếu không chuẩn trình duyệt có thể để trống lần render đầu.
 * @param {string|null|undefined} raw
 * @returns {string|null} "HH:mm" hoặc null
 */
window.normalizeHtmlTimeInput = function (raw) {
    if (raw == null || raw === '') return null;
    const s = String(raw).trim();
    const m = s.match(/^(\d{1,2}):(\d{2})(?::\d{2})?/);
    if (!m) return null;
    const h = parseInt(m[1], 10);
    const min = parseInt(m[2], 10);
    if (isNaN(h) || isNaN(min) || h < 0 || h > 23 || min < 0 || min > 59) return null;
    return `${String(h).padStart(2, '0')}:${String(min).padStart(2, '0')}`;
};

/**
 * Gán lại ETA/ETD sau khi inject partial (jQuery .html() không chạy &lt;script&gt; trong form).
 * @param {ParentNode|JQuery|HTMLElement} [root] - ưu tiên tìm trong container (modal body) nếu có
 */
window.applyNormalizedTimeInputs = function (root) {
    const scope = root && root.jquery ? root[0] : root;
    const find = function (id) {
        if (scope && scope.querySelector) return scope.querySelector('#' + id);
        return document.getElementById(id);
    };
    ['txtETA', 'txtETD'].forEach(function (id) {
        const el = find(id);
        if (!el || el.type !== 'time') return;
        const attr = el.getAttribute('value');
        const norm = window.normalizeHtmlTimeInput(attr);
        if (norm) el.value = norm;
    });
};

function formatDate(date, format = 'DD/MM/YYYY') {
    if (!date) return '';

    const d = new Date(date);
    if (isNaN(d)) return '';

    const day = String(d.getDate()).padStart(2, '0');
    const month = String(d.getMonth() + 1).padStart(2, '0');
    const year = d.getFullYear();

    return format.replace('DD', day).replace('MM', month).replace('YYYY', year);
}

function getAllBusinessDate(callback, displayFormat = 'DD/MM/YYYY') {
    return $.ajax({
        url: '/Reservation/GetBusinessDate',
        type: 'get',
        dataType: 'json',
        success: function (result) {
            const businessDateISO = result.split('T')[0]; // YYYY-MM-DD
            const businessDateFormatted = formatDate(businessDateISO, displayFormat);

            $('[data-business-date]').each(function () {
                // Set cho input type="date" → luôn dùng ISO
                if (this.type === 'date') {
                    $(this).val(businessDateISO);
                } else {
                    // Input text / span / label
                    $(this).val?.(businessDateFormatted);
                    $(this).text?.(businessDateFormatted);
                }
            });

            if (typeof callback === 'function') {
                callback({
                    iso: businessDateISO,
                    formatted: businessDateFormatted,
                });
            }
        },
        error: function (xhr) {
            console.error('AJAX ERROR', xhr.status);
        },
    });
}

/*
function applyValidationErrors(errors, formSelector) {
  // Reset các lỗi cũ
  $(
    `${formSelector} .form-control, ${formSelector} select, ${formSelector} textarea`,
  ).removeClass("is-invalid");
  $(`${formSelector} .invalid-feedback`).text("");

  if (!errors || errors.length === 0) return;

  errors.forEach(function (err) {
    // Tìm input/select/textarea theo name
    let $field = $(`${formSelector} [name='${err.field}']`);
    if ($field.length) {
      $field.addClass("is-invalid");
      // Gán nội dung vào invalid-feedback ngay sau field
      $field.siblings(".invalid-feedback").text(err.message);
    }
  });
}
*/

//Hàm validation
/**
 * Áp dụng lỗi JSON vào form bất kỳ với Bootstrap validation
 * @param {Array} errors - Array {field, message} từ backend
 * @param {string} formSelector - selector của form/modal
 */
function applyValidationErrors(errors, formSelector) {
    const $form = $(formSelector);

    // Reset lỗi cũ
    $form.find('.is-invalid').removeClass('is-invalid');
    $form.find('.invalid-feedback').text('').hide();

    if (!errors || !errors.length) return;

    let firstInvalidElement = null;

    errors.forEach((err) => {
        const $field = $form.find(`[name='${err.field}']`);
        if (!$field.length) return;

        let $errorTarget = null; // element add is-invalid
        let $feedback = null; // nơi hiển thị message

        //  TomSelect
        if ($field[0].tomselect) {
            $errorTarget = $($field[0].tomselect.wrapper);
            $feedback = findFeedback($errorTarget);
        }

        //  Input / textarea / select thường
        else {
            $errorTarget = $field;
            $feedback = findFeedback($field);
        }

        if ($errorTarget) {
            $errorTarget.addClass('is-invalid');

            if (!firstInvalidElement) {
                firstInvalidElement = $errorTarget;
            }
        }

        if ($feedback) {
            $feedback.text(err.message).show();
        }
    });

    //  Focus field lỗi đầu tiên
    if (firstInvalidElement) {
        focusElement(firstInvalidElement);
    }
}

// Tìm invalid-feedback gần nhất, KHÔNG phụ thuộc bootstrap
function findFeedback($el) {
    // Ưu tiên: sibling → parent → gần nhất trong form
    return $el.siblings('.invalid-feedback').first().length
        ? $el.siblings('.invalid-feedback').first()
        : $el.closest('[class]').find('.invalid-feedback').first();
}

// Focus đúng element (kể cả TomSelect)
function focusElement($el) {
    $el.focus();
}

//Init Input Date
(function () {
    class DateInput {
        constructor(root) {
            this.$root = $(root); // Thẻ CHA
            this.$ui = this.$root.find('.date-ui'); // Thẻ CON
            // Kiểm tra nếu thẻ cha có thuộc tính business-date
            this.source = this.$root.data('source') || 'default';

            this.isBusinessDate = this.$root.is('[business-date]');

            // TỰ ĐỘNG THÊM CLASS KHI KHỞI TẠO
            this.$root.addClass('date-input-group'); // Ví dụ class cho cha
            this.$ui.addClass('ms-input '); // Ví dụ class cho con

            this.name = this.$root.data('name');
            this.format = (this.$root.data('format') || 'dd/mm/yyyy').toLowerCase();
            this.defaultISO = this.$root.data('default');
            // 1. Thêm class cho cha để làm mốc căn tọa độ
            this.$root.addClass('ms-input-wrap');

            // 2. Chèn SVG của bạn vào cuối thẻ cha
            const svgIcon = `
        <div class="ms-svg">
            <svg xmlns="http://www.w3.org/2000/svg" enable-background="new 0 0 24 24" height="20px" viewBox="0 0 24 24" width="20px" fill="currentColor">
                <g><rect fill="none" height="24" width="24"></rect></g>
                <g><path d="M17,2c-0.55,0-1,0.45-1,1v1H8V3c0-0.55-0.45-1-1-1S6,2.45,6,3v1H5C3.89,4,3.01,4.9,3.01,6L3,20c0,1.1,0.89,2,2,2h14 c1.1,0,2-0.9,2-2V6c0-1.1-0.9-2-2-2h-1V3C18,2.45,17.55,2,17,2z M19,20H5V10h14V20z M11,13c0-0.55,0.45-1,1-1s1,0.45,1,1 s-0.45,1-1,1S11,13.55,11,13z M7,13c0-0.55,0.45-1,1-1s1,0.45,1,1s-0.45,1-1,1S7,13.55,7,13z M15,13c0-0.55,0.45-1,1-1s1,0.45,1,1 s-0.45,1-1,1S15,13.55,15,13z M11,17c0-0.55,0.45-1,1-1s1,0.45,1,1s-0.45,1-1,1S11,17.55,11,17z M7,17c0-0.55,0.45-1,1-1 s1,0.45,1,1s-0.45,1-1,1S7,17.55,7,17z M15,17c0-0.55,0.45-1,1-1s1,0.45,1,1s-0.45,1-1,1S15,17.55,15,17z"></path></g>
            </svg>
        </div>`;
            this.$root.append(svgIcon);
            // Tạo input hidden để lưu giá trị YYYY-MM-DD
            this.$hidden = $('<input type="hidden">')
                .attr('name', this.name)
                .attr('id', this.name)
                .appendTo(this.$root);

            this.initCalendar();
            this.setupResponsive(); //
            this.bindTyping();

            // LOGIC TỰ ĐỘNG CHÈN NGÀY
            if (this.isBusinessDate) {
                window.businessDateReady.then(() => {
                    this.loadAndSetBusinessDate();
                });
            } else if (this.defaultISO) {
                this.setISO(this.defaultISO);
            }
        }

        // Ngày gõ tay phải được ghi vào input hidden (giá trị thật gửi đi), không chỉ khi chọn trên lịch.
        // Chỉ xử lý khi rời ô hoặc bấm Enter, và chỉ khi người dùng thực sự gõ/dán.
        // Không dùng sự kiện "input" vì thư viện lịch cũng tự phát sự kiện này.
        bindTyping() {
            if (!this.format.startsWith('dd')) return;
            let typed = false;
            const commit = () => {
                if (!typed) return;
                typed = false;
                this.commitTyped();
            };
            this.$ui
                .on('paste cut drop', () => { typed = true; })
                .on('pick.datepicker', () => { typed = false; })
                .on('blur', commit)
                .on('keydown', (e) => {
                    if (e.key === 'Enter') commit();
                    // Phím ký tự, Backspace, Delete; bàn phím điện thoại báo "Unidentified"
                    else if ((e.key && e.key.length === 1 && !e.ctrlKey && !e.metaKey)
                        || e.key === 'Backspace' || e.key === 'Delete' || e.key === 'Unidentified') typed = true;
                });
        }

        commitTyped() {
            const text = String(this.$ui.val() || '').trim();
            if (!text) {
                if (this.$hidden.val()) this.$hidden.val('').trigger('change');
                return;
            }

            const iso = DateInput.parseTyped(text);
            const current = this.$hidden.val();
            if (iso && iso !== current) {
                this.setISO(iso);
                return;
            }

            // Gõ đúng ngày cũ thì chỉ định dạng lại; gõ sai thì trả lại ngày cũ
            const parts = (current || '').split('-').map(Number);
            if (parts.length === 3) this.$ui.datepicker('setDate', new Date(parts[0], parts[1] - 1, parts[2]));
            else this.$ui.val('');
        }

        // dd/mm/yyyy, dd/mm/yy hoặc ddmmyyyy -> yyyy-mm-dd; không hợp lệ trả về null
        static parseTyped(text) {
            const match = /^(\d{1,2})[\/\-.](\d{1,2})[\/\-.](\d{4}|\d{2})$/.exec(text) || /^(\d{2})(\d{2})(\d{4})$/.exec(text);
            if (!match) return null;

            const day = Number(match[1]);
            const month = Number(match[2]);
            const year = match[3].length === 2 ? 2000 + Number(match[3]) : Number(match[3]);
            // SQL Server datetime không nhận năm trước 1753
            if (year < 1753) return null;

            const date = new Date(year, month - 1, day);
            if (date.getFullYear() !== year || date.getMonth() !== month - 1 || date.getDate() !== day) return null;

            return `${year}-${String(month).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
        }

        hideOtherPickers() {
            if (typeof window.closeAllDatepickers === 'function') {
                window.closeAllDatepickers(this.$ui[0]);
            }
        }

        destroy() {
            if (this._ro) {
                try { this._ro.disconnect(); } catch (e) { }
                this._ro = null;
            }
            if (this.$ui && this.$ui.data('datepicker')) {
                try { this.$ui.datepicker('destroy'); } catch (e) { }
            }
        }

        initCalendar() {
            const self = this;

            // Khởi tạo thư viện (Sẽ sinh ra HTML có class .datepicker-container)
            this.$ui.datepicker({
                autoHide: true,
                format: self.format,
                zIndex: 2048,
                container: 'body',

                // Thêm class tạm thời vào CHA khi đang mở lịch
                show: function () {
                    self.hideOtherPickers();
                    self.$root.addClass('datepicker-active');
                },
                hide: function () {
                    self.$root.removeClass('datepicker-active');
                },

                // Khi người dùng click chọn ngày (li.picked)
                pick: function (e) {
                    const date = e.date;
                    const y = date.getFullYear();
                    const m = String(date.getMonth() + 1).padStart(2, '0');
                    const d = String(date.getDate()).padStart(2, '0');

                    //self.$hidden.val(`${y}-${m}-${d}`);
                    self.$hidden.val(`${y}-${m}-${d}`).trigger('change');
                },
            });
            // BẮT SỰ KIỆN CLICK VÀO ICON ĐỂ MỞ / ĐÓNG LỊCH
            this.$root.find('.ms-svg').on('click', function (e) {
                e.stopPropagation();

                // KIỂM TRA: Nếu input có thuộc tính disabled hoặc readonly thì không làm gì cả
                if (self.$ui.is(':disabled') || self.$ui.prop('readonly')) {
                    return;
                }

                const inst = self.$ui.data('datepicker');
                if (inst && inst.shown) {
                    self.$ui.datepicker('hide');
                } else {
                    self.$ui.datepicker('show');
                }
            });

            // Chống đóng lịch khi click vào input và mở lại nếu input đang focus sẵn
            this.$ui.on('click', function (e) {
                e.stopPropagation();
                if (self.$ui.is(':disabled') || self.$ui.prop('readonly')) return;
                const inst = self.$ui.data('datepicker');
                if (inst && !inst.shown) {
                    self.$ui.datepicker('show');
                }
            });
            // Ngày gõ tay được ghi vào hidden ở bindTyping()
        }

        setupResponsive() {
            const self = this;
            const ro = new ResizeObserver((entries) => {
                for (let entry of entries) {
                    const width = entry.contentRect.width;

                    // Xác định các ngưỡng kích thước
                    const isSmall = width < 110;
                    const extraSmall = width < 90;

                    // 1. Cập nhật class để CSS điều khiển ẩn/hiện Icon
                    self.$root.toggleClass('is-compact', isSmall);
                    self.$root.toggleClass('is-extra-small', extraSmall);

                    // 2. Logic thay đổi Format Datepicker (Dựa trên ngưỡng 120px)
                    const targetFormat = isSmall ? 'dd/mm/yy' : self.format;

                    // Lấy format hiện tại của plugin để so sánh
                    const currentPlugin = self.$ui.data('datepicker');
                    if (currentPlugin && currentPlugin.options.format !== targetFormat) {
                        self.$ui.datepicker('destroy');
                        self.$ui.datepicker({
                            autoHide: true,
                            format: targetFormat,
                            zIndex: 2048,
                            container: 'body',
                            show: function () {
                                self.hideOtherPickers();
                                self.$root.addClass('datepicker-active');
                            },
                            hide: function () {
                                self.$root.removeClass('datepicker-active');
                            },
                            pick: function (e) {
                                const date = e.date;
                                const y = date.getFullYear();
                                const m = String(date.getMonth() + 1).padStart(2, '0');
                                const d = String(date.getDate()).padStart(2, '0');
                                //self.$hidden.val(`${y}-${m}-${d}`);
                                self.$hidden.val(`${y}-${m}-${d}`).trigger('change');
                            },
                        });

                        // Đổ lại ngày để hiển thị đúng format mới
                        const currentVal = self.$hidden.val();
                        if (currentVal) {
                            self.setISO(currentVal);
                        }
                    }
                }
            });

            this._ro = ro;
            ro.observe(this.$root[0]);
        }

        async loadAndSetBusinessDate() {
            try {
                if (!window.dateTimeSystem) {
                    console.warn('Business date chưa sẵn sàng');
                    return;
                }

                const businessDateISO = window.dateTimeSystem.split('T')[0];
                this.setISO(businessDateISO);
            } catch (err) {
                console.error('Unable to retrieve the business date:', err);
            }
        }

        setISO(iso) {
            if (!iso || typeof iso !== 'string') return; // Đảm bảo iso là chuỗi

            const datePart = iso.split('T')[0]; // Lấy "2025-10-25"
            const parts = datePart.split('-');

            if (parts.length === 3) {
                // Tạo đối tượng ngày tháng chuẩn
                const year = parseInt(parts[0]);
                const month = parseInt(parts[1]) - 1;
                const day = parseInt(parts[2]);
                const dateObj = new Date(year, month, day);

                if (!isNaN(dateObj.getTime())) {
                    // Cập nhật Plugin (Hiển thị text)
                    this.$ui.datepicker('setDate', dateObj);

                    // Cập nhật Hidden Input (Giá trị để submit)
                    if (this.$hidden) {
                        this.$hidden.val(datePart).trigger('change');
                    }
                }
            }
        }
    }

    window.closeAllDatepickers = function (exceptInput) {
        const livePickers = new Set();
        let exceptPickerEl = null;
        $('.date-ui').each(function () {
            const inst = $(this).data('datepicker');
            const pickerNode = inst && inst.$picker && inst.$picker[0] ? inst.$picker[0] : null;
            if (pickerNode && document.body && document.body.contains(this)) {
                livePickers.add(pickerNode);
                if (this === exceptInput) {
                    exceptPickerEl = pickerNode;
                }
            }
            if (this === exceptInput) return;
            if (inst && inst.shown) {
                $(this).datepicker('hide');
            }
            $(this).closest('[data-date-input]').removeClass('datepicker-active');
            if (document.activeElement === this) {
                this.blur();
            }
        });
        document.querySelectorAll('body > .datepicker-container').forEach(function (pickerEl) {
            if (!livePickers.has(pickerEl)) {
                pickerEl.remove();
            } else if (pickerEl !== exceptPickerEl) {
                pickerEl.classList.add('datepicker-hide');
            }
        });
    };

    window.destroyDateInputs = function (root) {
        if (!root) return;
        $(root).find('[data-date-input]').each(function () {
            const instance = this.dateInput || $(this).data('dateInput');
            if (instance && typeof instance.destroy === 'function') {
                instance.destroy();
            } else {
                const $ui = $(this).find('.date-ui');
                if ($ui.data('datepicker')) {
                    try { $ui.datepicker('destroy'); } catch (e) { }
                }
            }
        });
        window.closeAllDatepickers(null);
    };

    function handleGlobalDatepickerPointerDown(e) {
        const target = e.target;
        if (!target || !target.closest) return;
        if (target.closest('.datepicker-container:not(.datepicker-hide)')) return;
        const dateWrap = target.closest('[data-date-input]');
        if (dateWrap) {
            const inputEl = dateWrap.querySelector('.date-ui');
            window.closeAllDatepickers(inputEl || null);
            return;
        }
        window.closeAllDatepickers(null);
    }

    document.addEventListener('mousedown', handleGlobalDatepickerPointerDown, true);
    document.addEventListener('touchstart', handleGlobalDatepickerPointerDown, true);
    document.addEventListener('keydown', function (e) {
        if (e.key === 'Escape') window.closeAllDatepickers(null);
    });
    document.addEventListener('hide.bs.modal', function () {
        window.closeAllDatepickers(null);
    });

    window.initDateInputs = function (root) {
        const $root = root ? $(root) : $(document);
        const tasks = [];

        $root.find('[data-date-input]').each(function () {
            if ($(this).data('date-initialized')) return;
            const instance = new DateInput(this);
            this.dateInput = instance; // native DOM
            $(this).data('dateInput', instance); // jQuery-safe
            $(this).data('date-initialized', true);
        });
    };
})();

/**
 * Reload Business Date cho tất cả hoặc 1 date input cụ thể
 * @param {string|null} name - name của date input (hidden input)
 */
window.reloadBusinessDate = async function (name = null) {
    let $targets = $('[data-date-input][business-date]');
    if (name) $targets = $targets.filter(`[data-name="${name}"]`);

    if (!$targets.length) {
        console.warn('[reloadBusinessDate] Không tìm thấy date input');
        return;
    }

    for (const el of $targets) {
        const instance = $(el).data('dateInput');
        if (instance && typeof instance.loadAndSetBusinessDate === 'function') {
            await instance.loadAndSetBusinessDate();
        }
    }
};

// Thêm helper này (có thể đặt ở global scope hoặc trong file chính)
function waitForBusinessDate(name = 'fromDate', timeoutMs = 8000) {
    return new Promise((resolve, reject) => {
        const $hidden = $(`input[type=hidden][name="${name}"]`);

        if ($hidden.val() && /^\d{4}-\d{2}-\d{2}$/.test($hidden.val())) {
            return resolve($hidden.val());
        }

        const start = Date.now();
        const interval = setInterval(() => {
            const val = $hidden.val();
            if (val && /^\d{4}-\d{2}-\d{2}$/.test(val)) {
                clearInterval(interval);
                resolve(val);
            }
            if (Date.now() - start > timeoutMs) {
                clearInterval(interval);
                reject(new Error(`Timed out waiting for the business date for ${name}`));
            }
        }, 100);
    });
}

/**
 * UI.setHiddenDate
 * ----------------
 * Set giá trị cho input hidden (YYYY-MM-DD) và tự động đồng bộ
 * lại input hiển thị (datepicker UI) nếu đã được khởi tạo.
 *
 * Mục đích:
 * - Dùng cho dữ liệu ngày trả về từ AJAX / API
 * - Không phụ thuộc vào DateInput instance
 * - Gọi được trước hoặc sau khi datepicker init
 *
 * @param {string} name
 *   Tên của date input (trùng với:
 *   - data-name="..."
 *   - name="..."
 *   - id="..." của input hidden)
 *
 * @param {string} iso
 *   Chuỗi ngày dạng:
 *   - "YYYY-MM-DD"
 *   - "YYYY-MM-DDTHH:mm:ss"
 *
 * @example
 *   UI.setHiddenDate("arrivalInvoice", "2022-11-04T00:00:00");
 *   UI.setHiddenDate("departureInvoice", "2022-11-05");
 */
window.UI = window.UI || {};

UI.setHiddenDate = function (name, value) {
    // 1. Chấp nhận cả String và Date Object
    if (!name || !value) return null;

    let year, month, day;

    if (value instanceof Date) {
        year = value.getFullYear();
        month = value.getMonth();
        day = value.getDate();
    } else if (typeof value === 'string') {
        // ... Giữ nguyên logic split "-" và "/" của bạn ...
        if (value.includes('-')) {
            const parts = value.split('T')[0].split('-');
            if (parts.length !== 3) return null;
            year = parseInt(parts[0], 10);
            month = parseInt(parts[1], 10) - 1;
            day = parseInt(parts[2], 10);
        } else if (value.includes('/')) {
            const parts = value.split('/');
            if (parts.length !== 3) return null;
            day = parseInt(parts[0], 10);
            month = parseInt(parts[1], 10) - 1;
            year = parseInt(parts[2], 10);
        } else {
            return null;
        }
    } else {
        return null;
    }

    const dateObj = new Date(year, month, day);
    if (isNaN(dateObj.getTime())) return null;

    const hiddenValue = `${year}-${String(month + 1).padStart(2, '0')}-${String(day).padStart(2, '0')}`;

    // 2. CHỖ THAY ĐỔI: Chỉ tìm và set giá trị nếu thẻ input tồn tại
    const $hidden = $(`input[type="hidden"][name="${name}"]`);
    if ($hidden.length) {
        //$hidden.val(hiddenValue);
        $hidden.val(hiddenValue).trigger('change');
        const $wrapper = $hidden.closest('[data-date-input]');
        const $ui = $wrapper.find('.date-ui');
        if ($ui.length && $ui.data('datepicker')) {
            $ui.datepicker('setDate', dateObj);
        }
    }
    // 3. LUÔN LUÔN RETURN: Dù có tìm thấy input hay không
    return hiddenValue;
};
/**
 * UI.addDaysIso
 * ----------------
 * Nhận ISO
 *  Trả ISO
 *  Không liên quan UI
 *  Không phụ thuộc locale
 * Mục đích:
 * - Dùng cho tính toán ngày Night
 * */
UI.addDaysIso = function (isoDate, days) {
    if (isoDate == null || isoDate === '') return '';
    const raw = String(isoDate).split('T')[0].trim();
    const parts = raw.split('-');
    if (parts.length !== 3) return raw;
    const y = parseInt(parts[0], 10);
    const m = parseInt(parts[1], 10);
    const d = parseInt(parts[2], 10);
    if (isNaN(y) || isNaN(m) || isNaN(d)) return raw;
    const date = new Date(y, m - 1, d);
    if (isNaN(date.getTime())) return raw;
    date.setDate(date.getDate() + Number(days || 0));
    const yy = date.getFullYear();
    const mm = String(date.getMonth() + 1).padStart(2, '0');
    const dd = String(date.getDate()).padStart(2, '0');
    return `${yy}-${mm}-${dd}`;
};

// Hàm nào cần hãy gọi để luôn sẵn sàng
$(document).ready(async function () {
    var tooltipTriggerList = [].slice.call(document.querySelectorAll('[data-bs-toggle="tooltip"]'));
    var tooltipList = tooltipTriggerList.map(function (tooltipTriggerEl) {
        return new bootstrap.Tooltip(tooltipTriggerEl);
    });

    window.businessDateReady.then(() => {
        window.initDateInputs();
    });
});

// ========== Month-Year Input ==========
// Usage: <div data-month-year-input data-name="fieldName"></div>
// Supports typing mm/yyyy directly AND auto-formats as user types
(function () {
    class MonthYearInput {
        constructor(root) {
            this.$root = $(root);
            this.name = this.$root.data('name');
            this.$root.css({ display: 'flex', alignItems: 'center', gap: '4px' });

            // Text input — user can type mm/yyyy directly
            this.$input = $('<input type="text">')
                .addClass('form-control form-control-sm')
                .attr('placeholder', 'mm/yyyy')
                .attr('maxlength', '7')
                .css({ maxWidth: '100px' })
                .appendTo(this.$root);

            // Hidden input stores yyyy-MM-01 for server DateTime.Parse compatibility
            this.$hidden = $('<input type="hidden">')
                .attr('name', this.name)
                .attr('id', this.name)
                .appendTo(this.$root);

            this._bindEvents();
        }

        _bindEvents() {
            const self = this;

            // Auto-insert "/" after typing 2 digits for month
            this.$input.on('input', function () {
                let raw = this.value.replace(/[^0-9\/]/g, '');
                const digits = raw.replace(/\//g, '');

                if (digits.length >= 2) {
                    const mm = digits.slice(0, 2);
                    const yyyy = digits.slice(2, 6);
                    this.value = mm + (digits.length > 2 ? '/' + yyyy : '/');
                } else {
                    this.value = raw;
                }
            });

            // Validate and commit on blur
            this.$input.on('blur', function () {
                const parsed = self._parse($(this).val().trim());
                if (!$(this).val().trim()) {
                    $(this).removeClass('is-invalid');
                    self.$hidden.val('').trigger('change');
                    return;
                }
                if (parsed) {
                    $(this).val(parsed.display).removeClass('is-invalid');
                    self.$hidden.val(parsed.iso).trigger('change');
                } else {
                    $(this).addClass('is-invalid');
                    self.$hidden.val('').trigger('change');
                }
            });
        }

        _parse(val) {
            const m = val.match(/^(\d{1,2})\/(\d{4})$/);
            if (!m) return null;
            const month = parseInt(m[1], 10);
            const year  = parseInt(m[2], 10);
            if (month < 1 || month > 12 || year < 1900 || year > 2100) return null;
            return {
                display: String(month).padStart(2, '0') + '/' + year,
                iso:     year + '-' + String(month).padStart(2, '0') + '-01'
            };
        }

        // Accept "yyyy-MM-DDT..." or "yyyy-MM" from server
        set(isoStr) {
            if (!isoStr) { this.reset(); return; }
            const monthStr = String(isoStr).slice(0, 7); // "yyyy-MM"
            if (/^\d{4}-\d{2}$/.test(monthStr)) {
                const [y, m] = monthStr.split('-');
                this.$input.val(m + '/' + y).removeClass('is-invalid');
                this.$hidden.val(monthStr + '-01').trigger('change');
            }
        }

        reset() {
            this.$input.val('').removeClass('is-invalid');
            this.$hidden.val('').trigger('change');
        }

        getValue()     { return this.$hidden.val(); } // "yyyy-MM-01"
        getMonthYear() { return this.$input.val();  } // "mm/yyyy"
    }

    window.initMonthYearInputs = function (root) {
        const $root = root ? $(root) : $(document);
        $root.find('[data-month-year-input]').each(function () {
            if ($(this).data('month-year-initialized')) return;
            const instance = new MonthYearInput(this);
            this.monthYearInput = instance;
            $(this).data('monthYearInput', instance);
            $(this).data('month-year-initialized', true);
        });
    };
})();

// Func cho phép bật tắt button nhanh
UI.toggleButtons = function (ids, disabled) {
    ids.forEach((id) => {
        const el = document.getElementById(id);
        if (!el) return;

        el.disabled = disabled;
        el.style.pointerEvents = disabled ? 'none' : 'auto';
        el.style.color = disabled ? 'gray' : '';
        el.style.cursor = disabled ? 'not-allowed' : 'pointer';
    });
};

window.getFunctionPermissionTokens = function () {
    const data = JSON.parse(localStorage.getItem("PermissionNames") || "[]") || [];
    const tokens = [];
    data.forEach(function (x) {
        if (x && x.code && String(x.code).trim())
            tokens.push(String(x.code).trim().toLowerCase());
    });
    return tokens;
};

window.hasFunctionRight = function (code) {
    if (!code) return false;
    const key = String(code).trim().toLowerCase();
    return window.getFunctionPermissionTokens().includes(key);
};

window.showAccessDenied = function () {
    if (window.Swal) {
        Swal.fire({
            icon: "error",
            title: "Access Denied",
            text: "You do not have permission to access this function",
            position: "center",
            width: 320,
            showConfirmButton: false,
            timer: 2000,
            timerProgressBar: true
        });
        return;
    }
    alert("Access Denied");
};

window.PMSH_SERVER_CONNECTION_MSG =
    "Unable to connect server. Please check connection or server";

window.logoutPms = function () {
    $.ajax({
        url: '/User/Logout', type: 'POST',
        success: function () {
            ['Loginname', 'userID', 'PermissionNames', 'PermissionDataCodes', 'shiftID', 'shiftName'].forEach(function (key) { localStorage.removeItem(key); });
            localStorage.setItem('crashierLogin', 'NotYet');
            window.location.href = '/User/Index';
        },
        error: function () { showToast('Error', 'Unable to log out. Please try again.', false); }
    });
};

$(document).ajaxError(function (_event, jqxhr) {
    if (!jqxhr) return;
    if (jqxhr.status === 401) {
        if (window.OneSLoginSession) { window.OneSLoginSession.expired(); return; }
        window.location.href = "/User/Index";
        return;
    }
    if (jqxhr.status === 403 && typeof window.showAccessDenied === "function")
        window.showAccessDenied();
});

window.hasDataRight = function (code) {
    if (!code) return false;
    const data = JSON.parse(localStorage.getItem("PermissionDataCodes") || "[]") || [];
    const key = String(code).trim().toLowerCase();
    return data.some(function (x) {
        return [x.code, x.name].some(function (v) {
            return v && String(v).trim().toLowerCase() === key;
        });
    });
};

window.applyPopupRights = function (code, selectors) {
    if (!selectors) return;
    const allowed = window.hasFunctionRight(code);
    Object.keys(selectors).forEach(function (key) {
        const sel = selectors[key];
        if (!sel) return;
        $(sel).each(function () {
            if (allowed) {
                $(this).show().prop("disabled", false).css({ pointerEvents: "", opacity: "", color: "" });
            } else {
                $(this).hide();
            }
        });
    });
};

(function () {
    var menu = null;
    var owner = null;

    function closePmshSelectMenu() {
        if (menu) menu.remove();
        menu = null;
        owner = null;
    }

    function openPmshSelectMenu(select) {
        closePmshSelectMenu();
        var rect = select.getBoundingClientRect();
        menu = document.createElement('div');
        menu.className = 'pmsh-select-menu';
        var space = Math.max(80, window.innerHeight - rect.bottom - 8);
        menu.style.top = (rect.bottom + 1) + 'px';
        menu.style.left = rect.left + 'px';
        menu.style.minWidth = rect.width + 'px';
        menu.style.maxWidth = Math.min(420, window.innerWidth - 16) + 'px';
        menu.style.maxHeight = space + 'px';

        Array.prototype.forEach.call(select.options, function (opt) {
            if (opt.hidden || opt.disabled) return;
            var btn = document.createElement('button');
            btn.type = 'button';
            btn.textContent = opt.text;
            if (opt.selected) btn.classList.add('is-active');
            btn.addEventListener('click', function (ev) {
                ev.preventDefault();
                select.selectedIndex = opt.index;
                select.dispatchEvent(new Event('change', { bubbles: true }));
                closePmshSelectMenu();
            });
            menu.appendChild(btn);
        });

        document.body.appendChild(menu);
        owner = select;
        var box = menu.getBoundingClientRect();
        if (box.right > window.innerWidth - 8) {
            menu.style.left = Math.max(8, window.innerWidth - box.width - 8) + 'px';
        }
    }

    document.addEventListener('mousedown', function (e) {
        var select = e.target && e.target.closest
            ? e.target.closest('#reportContainer .sticky-header select, select[data-pmsh-select-down]')
            : null;
        if (select && (select.hasAttribute('data-report-keep-tomselect') || select.classList.contains('tomselect-custom') || select.tomselect)) {
            return;
        }
        if (select && e.button === 0) {
            e.preventDefault();
            if (owner === select) {
                closePmshSelectMenu();
                return;
            }
            if (select.hasAttribute('data-pmsh-select-down')) select.focus();
            openPmshSelectMenu(select);
            return;
        }
        if (menu && owner.hasAttribute('data-pmsh-select-down') && menu.contains(e.target)) {
            e.preventDefault();
            return;
        }
        if (menu && !menu.contains(e.target)) closePmshSelectMenu();
    }, true);

    document.addEventListener('keydown', function (e) {
        if (e.key !== 'Escape' || !owner || !owner.hasAttribute('data-pmsh-select-down')) return;
        e.preventDefault();
        e.stopImmediatePropagation();
        closePmshSelectMenu();
    }, true);
    document.addEventListener('keydown', function (e) {
        if (e.key === 'Escape') closePmshSelectMenu();
    });
    document.addEventListener('hide.bs.modal', function (e) {
        if (owner && e.target.contains(owner)) closePmshSelectMenu();
    });
    window.addEventListener('scroll', function (e) {
        if (menu && e.target && (e.target === menu || menu.contains(e.target))) return;
        closePmshSelectMenu();
    }, true);
    window.addEventListener('resize', closePmshSelectMenu);
})();

window.pmshBindDxReportGrid = function (selector, options) {
    var $el = $(selector);
    if ($el.data("dxDataGrid")) {
        try { $el.dxDataGrid("dispose"); } catch (e) { }
        $el.empty();
    }
    var cols = options && options.columns;
    var hasGroup = !!(options && options.grouping) ||
        (cols && cols.some(function (c) { return c && c.groupIndex != null; }));
    var defaults = {
        renderAsync: true,
        twoWayBindingEnabled: false,
        headerFilter: { visible: false },
        selection: { mode: "single" },
        scrolling: hasGroup
            ? { mode: "standard", useNative: false, showScrollbar: "onHover", columnRenderingMode: "virtual" }
            : { mode: "virtual", useNative: false, showScrollbar: "onHover", rowRenderingMode: "virtual", columnRenderingMode: "virtual" }
    };
    $el.dxDataGrid($.extend(true, {}, defaults, options));
};
