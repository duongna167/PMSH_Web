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
