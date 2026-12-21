(function () {
    'use strict';
    if (window.OneSLoginSession) return;
    var notice = null, config = null, tabId = null, timer = null, stopped = false;
    var nativeFetch = window.fetch && window.fetch.bind(window);
    function loginUrl() { return config ? config.getAttribute('data-login') : '/User/Index'; }
    function expired(message) {
        if (notice) return notice;
        stopped = true;
        clearTimeout(timer);
        notice = Promise.resolve().then(function () {
            var text = message || 'Your login session has expired. Please sign in again.';
            if (window.PmshDialog) return window.PmshDialog.open({ type: 'warning', text: text });
            if (window.Swal) return window.Swal.fire({ icon: 'warning', text: text, allowOutsideClick: false });
            return window.alert(text);
        }).then(function () { window.location.replace(loginUrl()); });
        return notice;
    }
    window.OneSLoginSession = { expired: expired, start: function () {
        var element = document.getElementById('ones-login-session');
        if (element) { element.setAttribute('data-enabled', 'true'); enter(false); }
    } };
    window.sessionTimeout = function () { return expired(); };
    function isLoginResponse(response) {
        if (!config) return false;
        if (response.status === 401) return true;
        if (!response.redirected || !response.url) return false;
        var url = new URL(response.url, window.location.href);
        return url.origin === window.location.origin && /\/(User\/(Index|Login)|Default\/Login)\/?$/i.test(url.pathname);
    }
    if (nativeFetch) window.fetch = function (input, options) {
        options = options || {};
        var url = new URL(typeof input === 'string' || input instanceof URL ? input : input.url, window.location.href);
        var own = url.origin === window.location.origin;
        if (own && config) {
            options = Object.assign({}, options);
            options.headers = new Headers(options.headers || (input && input.headers));
            options.headers.set('X-Login-Scope', config.getAttribute('data-scope') || 'pms');
        }
        return nativeFetch(input, options).then(function (response) {
            if (own && isLoginResponse(response)) expired();
            return response;
        });
    };
    if (window.jQuery) {
        window.jQuery.ajaxPrefilter(function (options, _original, xhr) {
            if (!config) return;
            var url = new URL(options.url || window.location.href, window.location.href);
            if (url.origin === window.location.origin) xhr.setRequestHeader('X-Login-Scope', config.getAttribute('data-scope') || 'pms');
        });
        window.jQuery(document).ajaxError(function (_event, xhr) {
            if (config && xhr && xhr.status === 401) expired();
        });
    }
    function body(open) {
        var data = new FormData();
        data.set('__RequestVerificationToken', config.querySelector('input[name="__RequestVerificationToken"]').value);
        data.set('tabId', tabId); data.set('open', String(open));
        data.set('scope', config.getAttribute('data-scope') || 'pms');
        data.set('presenceKey', config.getAttribute('data-presence-key') || '');
        return data;
    }
    function pulse() {
        if (stopped || !tabId || !config || !nativeFetch) return;
        var id = tabId;
        nativeFetch(config.getAttribute('data-endpoint'), { method: 'POST', credentials: 'same-origin',
            body: body(true), keepalive: true, headers: { Accept: 'application/json' } })
            .then(function (response) {
                if (isLoginResponse(response)) expired();
                else if (response.status === 403) expired('Your login context has changed. Please sign in again.');
                // A failed initial registration is retried rather than silently forgotten.
                return response.ok ? 20000 : 2000;
            }, function () { return 2000; })
            .then(function (delay) {
                if (!stopped && tabId === id) timer = setTimeout(pulse, delay);
            });
    }
    function enter(restored) {
        config = document.getElementById('ones-login-session');
        if (!config || stopped || tabId) return;
        if (config.getAttribute('data-enabled') === 'false') return;
        if (!config.querySelector('input[name="__RequestVerificationToken"]')) return;
        tabId = !restored && config.getAttribute('data-tab');
        if (!tabId) tabId = Array.from(window.crypto.getRandomValues(new Uint8Array(16)), function (n) { return n.toString(16).padStart(2, '0'); }).join('');
        pulse();
    }
    window.addEventListener('pagehide', function () {
        if (!config || !tabId) return;
        clearTimeout(timer);
        var data = body(false), endpoint = config.getAttribute('data-endpoint');
        tabId = null;
        if (!navigator.sendBeacon || !navigator.sendBeacon(endpoint, data)) {
            nativeFetch(endpoint, { method: 'POST', body: data, credentials: 'same-origin', keepalive: true }).catch(function () {});
        }
    });
    window.addEventListener('pageshow', function (event) { enter(!!event.persisted); });
    document.addEventListener('visibilitychange', function () {
        if (!document.hidden && tabId && !stopped) { clearTimeout(timer); pulse(); }
    });
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', function () { enter(false); });
    else enter(false);
})();
