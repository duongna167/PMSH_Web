// Việt Anh - 04/12/2026
// Nhấn đúp vào một dòng trên lưới = bấm nút Edit của màn đó cho dòng này.
// Đi qua đúng nút Edit để giữ nguyên các kiểm tra sẵn có: nút bị ẩn (không có quyền) hoặc bị khóa thì không mở.
// Gọi trong onRowDblClick sau khi màn đã ghi nhận dòng đang chọn.
function editRowOnDblClick(e, buttonSelector) {
    if (!e || e.rowType !== "data") return;
    // Nhấn đúp vào ô checkbox hoặc nút nằm trong dòng thì không tính
    var target = e.event && e.event.target;
    if (target && $(target).closest(".dx-command-select, .dx-select-checkbox, button, a, input").length) return;

    var $button = $(buttonSelector);
    if (!$button.length || $button.prop("disabled") || $button.hasClass("disabled") || !$button.is(":visible")) return;
    $button.trigger("click");
}

window.pmshEditGridRow = async function (event, editSelector, selectRow = true) {
    if (event.rowType !== "data" || !event.data) return;
    if (event.event?.target?.closest?.("button, a, input, select, textarea, [contenteditable], .dx-button, .dx-command-select, .dx-command-expand")) return;

    const button = document.querySelector(editSelector);
    const canEdit = () => button && !button.disabled && button.getClientRects().length > 0
        && getComputedStyle(button).visibility === "visible";
    if (!canEdit()) return;

    const grid = event.component;
    if (selectRow && !grid.isRowSelected(event.key)) {
        try {
            await grid.selectRows([event.key], false);
        } catch {
            return;
        }
    }

    if (canEdit() && (!selectRow || grid.isRowSelected(event.key))) {
        button.click();
    }
};
