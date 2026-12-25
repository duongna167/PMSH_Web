(function () {
    'use strict';
    if (window.oneSSharedReader) return;
    var keys = ['oneS.sharedCardReader.stationId', 'oneS.pmsCardReader.stationId', 'oneS.cardReader.stationId', 'oneS.posCardReader.stationId'];
    function normalize(value) { value = String(value || '').trim().toLowerCase(); return /^[a-z0-9][a-z0-9._-]{0,63}$/.test(value) ? value : ''; }
    function stored(key) {
        try { var local = normalize(localStorage.getItem(key)); if (local) return local; } catch (_) { }
        try { return normalize(sessionStorage.getItem(key)); } catch (_) { return ''; }
    }
    var url = new URL(window.location.href);
    var station = normalize(url.searchParams.get('cardStation'));
    if (!station && url.searchParams.get('ReturnUrl')) {
        try { station = normalize(new URL(url.searchParams.get('ReturnUrl'), url.origin).searchParams.get('cardStation')); } catch (_) { }
    }
    station = station || keys.map(stored).find(Boolean) || '';
    if (station) keys.forEach(function (key) {
        try { localStorage.setItem(key, station); } catch (_) { }
        try { sessionStorage.setItem(key, station); } catch (_) { }
    });
    if (url.searchParams.has('cardStation')) {
        url.searchParams.delete('cardStation');
        window.history.replaceState(window.history.state, '', url.pathname + url.search + url.hash);
    }

    // Storage and URL values are only bootstrap hints. A live server response
    // must identify this workstation before a reader connection is opened.
    var discoveryRequest = null, nextDiscovery = 0, discoveryStarted = false;
    function rememberStation(value) {
        var previous = station;
        station = normalize(value);
        keys.forEach(function (key) {
            try { if (station) localStorage.setItem(key, station); else localStorage.removeItem(key); } catch (_) { }
            try { if (station) sessionStorage.setItem(key, station); else sessionStorage.removeItem(key); } catch (_) { }
        });
        if (previous && station !== previous && typeof leases !== 'undefined') {
            leases.slice().forEach(function (lease) { lease.socket.close(); });
        }
    }
    function resolveStation() {
        if (discoveryRequest) return discoveryRequest;
        if (Date.now() < nextDiscovery) return Promise.resolve(station);
        var controller = new AbortController();
        var timeout = setTimeout(function () { controller.abort(); }, 3000);
        // Do not carry a station from another workstation/profile into a retry.
        if (!discoveryStarted) { discoveryStarted = true; rememberStation(''); }
        discoveryRequest = (async function () {
            try {
                var response = await fetch('/card-reader/resolve-station', {
                    credentials: 'omit', cache: 'no-store', signal: controller.signal
                });
                if (!response.ok) { rememberStation(''); return ''; }
                var result = await response.json();
                rememberStation(result.ambiguous ? '' : result.stationId);
            } catch (_) { rememberStation(''); }
            finally { clearTimeout(timeout); nextDiscovery = Date.now() + (station ? 5000 : 1500); }
            return station;
        })().finally(function () { discoveryRequest = null; });
        return discoveryRequest;
    }

    var leases = [], heartbeat = null, seen = new Set();
    function canRead() { return !document.hidden && document.hasFocus(); }
    function send(lease, type) {
        if (lease.socket.readyState === 1) {
            try { lease.socket.send(JSON.stringify({ type: type, focusedAt: lease.focusedAt })); } catch (_) { }
        }
    }
    function update() {
        if (typeof fetch === "function" && typeof AbortController === "function") resolveStation();
        var winner = null;
        if (canRead()) leases.forEach(function (lease) {
            try { if (lease.socket.readyState === 1 && lease.enabled()) winner = lease; } catch (_) { }
        });
        leases.forEach(function (lease) {
            if (lease === winner) {
                if (!lease.active) { lease.focusedAt = Date.now(); lease.active = true; }
                send(lease, 'reader-claim');
            } else if (lease.active) { lease.active = false; send(lease, 'reader-release'); }
        });
    }
    function lease(socket, enabled) {
        var item = { socket: socket, enabled: enabled || function () { return true; }, active: false, focusedAt: 0 };
        leases.push(item);
        var disposed = false;
        function dispose() {
            if (disposed) return;
            disposed = true;
            send(item, 'reader-release'); item.active = false;
            leases = leases.filter(function (candidate) { return candidate !== item; });
            socket.removeEventListener('open', update); socket.removeEventListener('close', dispose);
            update();
            if (!leases.length && heartbeat !== null) { clearInterval(heartbeat); heartbeat = null; }
        }
        socket.addEventListener('open', update); socket.addEventListener('close', dispose);
        if (heartbeat === null) heartbeat = setInterval(update, 1000);
        update();
        return { dispose: dispose };
    }
    function accept(data) {
        if (!canRead()) return false;
        if (data.scanId) {
            if (seen.has(data.scanId)) return false;
            seen.add(data.scanId);
            if (seen.size > 64) seen.delete(seen.values().next().value);
        }
        return true;
    }
    window.addEventListener('focus', update);
    window.addEventListener('blur', update);
    document.addEventListener('visibilitychange', update);
    window.addEventListener('pagehide', function () { leases.slice().forEach(function (item) { send(item, 'reader-release'); }); });
    window.oneSSharedReader = { lease: lease, accept: accept, canRead: canRead, getStation: function () { return station; }, resolveStation: resolveStation };

    if (typeof fetch === "function" && typeof AbortController === "function") resolveStation();

    // Keep existing MVC pages intact inside a same-origin shell. Direct bookmarks
    // are also wrapped, preserving their destination without exposing it in the address bar.
    if (window.top === window.self && window.location.pathname !== '/') {
        var entry = window.location.pathname + window.location.search + window.location.hash;
        try { sessionStorage.setItem('oneS.shell.entry', entry); window.location.replace('/'); }
        catch (_) { window.location.replace('/?entry=' + encodeURIComponent(entry)); }
    }
}());
