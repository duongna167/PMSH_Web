const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync(__dirname + '/../../WebApp/wwwroot/js/core/login-session.js', 'utf8');
let sequence = 0;
function browser({ initial = 204, beacon = true } = {}) {
    const events = {}, timers = new Map(), requests = [], notices = [], redirects = [];
    let acknowledge, timerId = 0, answer = initial;
    const attrs = { 'data-tab': 'a'.repeat(32), 'data-login': '/User/Index', 'data-endpoint': '/User/TabPresence', 'data-scope': 'pms' };
    const config = { getAttribute: key => attrs[key], querySelector: () => ({ value: 'csrf' }) };
    const document = { readyState: 'complete', hidden: false, getElementById: () => config, addEventListener: (name, action) => { events[name] = action; } };
    const fetch = (url, options = {}) => {
        requests.push({ url, ...options });
        if (answer === 'network') return Promise.reject(Error('offline'));
        return Promise.resolve({ status: answer, ok: answer >= 200 && answer < 300 });
    };
    const window = { fetch, location: { href: 'http://localhost/Home/Index', origin: 'http://localhost', replace: url => redirects.push(url) },
        crypto: { getRandomValues: bytes => { bytes.fill(++sequence); return bytes; } },
        addEventListener: (name, action) => { events[name] = action; },
        PmshDialog: { open: options => { notices.push(options); return new Promise(resolve => { acknowledge = resolve; }); } } };
    const beacons = [];
    vm.runInNewContext(source, { window, document, URL, Headers, FormData, Uint8Array,
        navigator: { sendBeacon: (url, body) => { beacons.push({ url, body }); return beacon; } },
        setTimeout: (action, delay) => { timers.set(++timerId, { action, delay }); return timerId; },
        clearTimeout: id => timers.delete(id)
    });
    return { window, events, timers, requests, notices, redirects, beacons,
        reply: status => { answer = status; }, ok: () => acknowledge(true),
        tick: () => { const [id, next] = timers.entries().next().value; timers.delete(id); next.action(); } };
}
const flush = async () => { for (let i = 0; i < 10; i++) await Promise.resolve(); };
(async () => {
    const normal = browser(); await flush();
    assert.equal(normal.requests[0].body.get('tabId'), 'a'.repeat(32), 'Use the server navigation reservation');
    assert.equal(normal.requests[0].body.get('__RequestVerificationToken'), 'csrf');
    assert.equal([...normal.timers.values()][0].delay, 20000);
    normal.events.pageshow({ persisted: false });
    assert.equal(normal.requests.length, 1);
    normal.events.pagehide();
    assert.equal(normal.beacons[0].body.get('open'), 'false');
    assert.equal(normal.timers.size, 0);
    normal.events.pageshow({ persisted: true }); await flush();
    assert.notEqual(normal.requests[1].body.get('tabId'), 'a'.repeat(32), 'BFCache restore has a fresh document ID');
    assert.equal(normal.events.beforeunload, undefined);

    for (const initial of [500, 'network']) {
        const retry = browser({ initial }); await flush();
        assert.equal([...retry.timers.values()][0].delay, 2000, 'Retry failed registration');
        retry.reply(204); retry.tick(); await flush();
        assert.equal([...retry.timers.values()][0].delay, 20000);
    }
    const fallback = browser({ beacon: false }); await flush(); fallback.events.pagehide();
    assert.equal(fallback.requests[1].keepalive, true);
    assert.equal(fallback.requests[1].body.get('open'), 'false');
    const auth = browser(); await flush();
    auth.reply(401);
    await auth.window.fetch('/Home/Dashboard');
    await auth.window.fetch('/Home/Another'); await flush();
    assert.equal(auth.notices.length, 1);
    assert.equal(auth.redirects.length, 0, 'Do not leave before OK');
    auth.ok(); await flush(); assert.deepEqual(auth.redirects, ['/User/Index']);
    assert.equal(auth.timers.size, 0);
    const replaced = browser(); await flush();
    replaced.reply(401); replaced.tick(); await flush();
    assert.equal(replaced.notices.length, 1, 'Heartbeat detects a login replaced on another device without user activity');
    assert.equal(replaced.timers.size, 0, 'Replaced login stops heartbeats');
    replaced.ok(); await flush();
    assert.deepEqual(replaced.redirects, ['/User/Index'], 'Replaced login returns to sign-in after acknowledgement');
    const permissions = browser(); await flush(); permissions.reply(403);
    await permissions.window.fetch('/Protected'); await flush();
    assert.equal(permissions.notices.length, 0, '403 is not session expiry');
    permissions.reply(401); await permissions.window.fetch('https://example.com/api'); await flush();
    assert.equal(permissions.notices.length, 0, 'Do not handle foreign-service authentication');
    const changed = browser({ initial: 403 }); await flush();
    assert.equal(changed.notices.length, 1, 'A rejected account-specific presence proof must not retry forever');
    console.log('PASS: browser registration, heartbeat, retry, BFCache, final close fallback, OK redirect, duplicate 401, 403 and foreign requests');
})().catch(error => { console.error(error); process.exitCode = 1; });
