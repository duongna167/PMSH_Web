(function () {
    'use strict';
    var frame = document.getElementById('ones-app');
    if (!frame) return;
    var query = new URLSearchParams(window.location.search);
    var entry = query.get('entry');
    try { entry = entry || sessionStorage.getItem('oneS.shell.entry'); sessionStorage.removeItem('oneS.shell.entry'); } catch (_) { }
    var destination = new URL(frame.dataset.entry, window.location.origin);
    if (entry) {
        try {
            var candidate = new URL(entry, window.location.origin);
            if (candidate.origin === window.location.origin && candidate.pathname !== '/') destination = candidate;
        } catch (_) { }
    }
    var station = query.get('cardStation');
    if (station && /^[a-z0-9][a-z0-9._-]{0,63}$/i.test(station)) destination.searchParams.set('cardStation', station.toLowerCase());
    window.history.replaceState(window.history.state, '', '/');
    frame.addEventListener('load', function () {
        try {
            var current = frame.contentWindow.location;
            if (current.origin === window.location.origin && current.pathname !== '/')
                sessionStorage.setItem('oneS.shell.entry', current.pathname + current.search + current.hash);
        } catch (_) { }
        if (document.hasFocus()) frame.focus();
    });
    frame.src = destination.pathname + destination.search + destination.hash;
}());
