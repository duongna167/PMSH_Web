window.FormModal = (function () {
    const pendingSaves = new WeakSet();

    function open(modalId, formSelector, options = {}) {
        resetForm(formSelector);
        if (options.onOpen) options.onOpen();
        $(modalId).modal("show");
    }

    function close(modalId, formSelector) {
        resetForm(formSelector);
        $(modalId).modal("hide");
    }

    function resetForm(formSelector) {
        const $form = $(formSelector);
        if ($form.length === 0) return;

        $form[0].reset();

        $form.find("select").each(function () {
            if (this.tomselect) {
                this.tomselect.clear();
            }
        });

        ValidationAdapter.clear(formSelector);
    }


    function bindSave(saveId, save) {
        const okSelector = `[data-save-close-for="${saveId}"]`;
        const buttons = `#${saveId}, ${okSelector}`;

        $(document).off("click.formModalSave", buttons).on("click.formModalSave", buttons, function (event) {
            event.preventDefault();
            const editor = this.closest(".modal");
            if (!editor || pendingSaves.has(editor)) return;

            pendingSaves.add(editor);
            const release = () => pendingSaves.delete(editor);
            let request;
            try {
                request = save(this.matches(okSelector));
            } catch (error) {
                release();
                throw error;
            }

            if (typeof request?.always === "function") {
                request.always(release);
            } else if (typeof request?.then === "function") {
                request.then(release, release);
            } else {
                release();
            }
        });
    }

    function keepSavedRecord(idSelector, savedId) {
        if (Number(savedId) > 0) $(idSelector).val(savedId);
    }

    return { open, close, bindSave, keepSavedRecord };

})();
