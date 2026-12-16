(function () {
    'use strict';
    const key = 'oneS.pmsCardReader.stationId';
    function normalize(value) {
        value = (value || '').trim().toLowerCase();
        return /^[a-z0-9][a-z0-9._-]{0,63}$/.test(value) ? value : '';
    }
    function storage(name, value) {
        try {
            if (value) window[name].setItem(key, value);
            return normalize(window[name].getItem(key));
        } catch (_) { return ''; }
    }
    const query = new URLSearchParams(window.location.search);
    // Capture the agent's station on the login page, before navigation removes the query.
    let station = query.has('cardStation')
        ? normalize(query.get('cardStation'))
        : storage('localStorage') || storage('sessionStorage');
    if (station) {
        storage('localStorage', station);
        storage('sessionStorage', station);
    }
    window.oneSPmsCardReaderStation = { get: function () { return station; } };
}());
