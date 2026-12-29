(function (window, document, $) {
    'use strict';

    function hasReusableOptions() {
        var packages = document.getElementById('modalPackage');
        // Options embedded in the current form disappear when its body is replaced.
        // Only a persistent Search Reservation / ReservationOptionsHost can be reused.
        return !!(packages && !packages.closest('#newReservationModal')
            && document.querySelector('#rvh_host, #btnSearchResv')
            && typeof window.resetReservationPackageDrafts === 'function'
            && typeof window.openModalPackage === 'function');
    }

    function prepareRequest(options) {
        if (!/\/Reservation\/NewReservation(?:\?|$)/i.test(options.url || '')) return;
        if (/[?&]withOptions=/i.test(options.url)) return;
        var data = options.data;
        if (typeof data === 'string') {
            if (/(?:^|&)withOptions=/i.test(data)) return;
        } else {
            if (data && Object.prototype.hasOwnProperty.call(data, 'withOptions')) return;
        }
        // Prefilters run after jQuery serializes data, so add the flag to the URL.
        options.url += (options.url.indexOf('?') >= 0 ? '&' : '?') + 'withOptions=' + !hasReusableOptions();
    }

    function retireDuplicateModals(root) {
        if (!root) return;
        var obsolete = new Set();
        root.querySelectorAll('.modal[id]').forEach(function (fresh) {
            document.querySelectorAll('[id="' + fresh.id + '"]').forEach(function (element) {
                if (element !== fresh && element.parentElement === document.body) obsolete.add(element);
            });
        });
        // Retire children first so the stack manager does not cancel a parent's hide.
        Array.from(obsolete).sort(function (a, b) {
            return (parseInt(b.style.zIndex, 10) || 0) - (parseInt(a.style.zIndex, 10) || 0);
        }).forEach(function (element) {
            element.setAttribute('data-reservation-retiring', 'true');
            if (typeof window.destroyDateInputs === 'function') window.destroyDateInputs(element);
            if (window.DevExpress && window.DevExpress.ui && window.DevExpress.ui.dxDataGrid) {
                element.querySelectorAll('[id]').forEach(function (gridElement) {
                    var grid = window.DevExpress.ui.dxDataGrid.getInstance(gridElement);
                    if (grid) grid.dispose();
                });
            }
            var instance = window.bootstrap && window.bootstrap.Modal.getInstance(element);
            var reconcile = function () { document.dispatchEvent(new Event('reservation:modal-retired')); };
            var dispose = function () { if (instance) instance.dispose(); element.remove(); reconcile(); };
            if (instance && (element.classList.contains('show') || instance._isTransitioning)) {
                $(element).one('hidden.bs.modal.reservationRetire', dispose);
                if (instance._isTransitioning) {
                    $(element).one('shown.bs.modal.reservationRetire', function () { instance.hide(); });
                } else instance.hide();
                // Remove stale input IDs immediately; Bootstrap can finish hiding the detached node.
                element.remove();
                reconcile();
            } else dispose();
        });
    }

    window.ReservationFormContext = { hasReusableOptions: hasReusableOptions, prepareRequest: prepareRequest,
        retireDuplicateModals: retireDuplicateModals };
    $.ajaxPrefilter(prepareRequest);
})(window, document, jQuery);
