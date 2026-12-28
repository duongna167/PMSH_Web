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

    window.ReservationFormContext = { hasReusableOptions: hasReusableOptions, prepareRequest: prepareRequest };
    $.ajaxPrefilter(prepareRequest);
})(window, document, jQuery);
