const fs = require('fs');
const vm = require('vm');
const assert = require('assert/strict');

const view = fs.readFileSync('WebApp/Views/Miscellaneous/MealManagement.cshtml', 'utf8');
new vm.Script(view.match(/<script>\s*([\s\S]*?)<\/script>/)[1]);

// Exercise the actual reader client without a physical reader or database.
(async () => {
const flush = async () => { for (let i = 0; i < 4; i++) await Promise.resolve(); };
const sockets = [], timers = new Map(), cards = [], statuses = [], seen = new Set();
let nextTimer = 0, enabled = true, focused = true, disposed = 0, station = 'front-desk';
class Socket {
    constructor(url) { this.url = url; sockets.push(this); }
    close() { this.onclose?.(); }
    message(data) { this.onmessage({ data: JSON.stringify(data) }); }
}
const shared = {
    resolveStation: async () => station,
    lease(socket, canRead) {
        socket.canRead = canRead;
        return { dispose: () => disposed++ };
    },
    accept(data) {
        if (!focused || seen.has(data.scanId)) return false;
        seen.add(data.scanId);
        return true;
    }
};
const window = { location: { protocol: 'https:', host: 'pms.example' }, oneSSharedReader: shared };
const readerContext = {
    window, WebSocket: Socket,
    setTimeout(fn) { timers.set(++nextTimer, fn); return nextTimer; },
    clearTimeout(id) { timers.delete(id); }
};
vm.runInNewContext(fs.readFileSync('WebApp/wwwroot/js/meal-management-reader.js', 'utf8'), readerContext);
const reader = window.MealManagementReader.create({
    isEnabled: () => enabled,
    onStatus: status => statuses.push(status),
    onCard: card => cards.push(card)
});
reader.start();
await flush();
assert.equal(sockets[0].url, 'wss://pms.example/Billing/PaymentCardReader?station=front-desk');
assert.equal(sockets[0].canRead(), true);
sockets[0].message({ type: 'status', connected: false });
assert.equal(statuses.at(-1), 'Disconnected', 'an open socket is not proof the reader is connected');
sockets[0].message({ type: 'status', connected: true });
assert.equal(statuses.at(-1), 'Connected');
sockets[0].message({ type: 'card', cardNumber: '00010930469', scanId: '1' });
sockets[0].message({ type: 'card', cardNumber: '00010930469', scanId: '1' });
assert.deepEqual(cards, ['00010930469'], 'preserve leading zeros and ignore duplicate scans');
focused = false;
sockets[0].message({ type: 'card', cardNumber: '999', scanId: '2' });
focused = true;
enabled = false;
assert.equal(sockets[0].canRead(), false);
sockets[0].message({ type: 'card', cardNumber: '999', scanId: '3' });
enabled = true;
sockets[0].message({ type: 'card', cardNumber: 'invalid', scanId: '4' });
sockets[0].onmessage({ data: 'not JSON' });
assert.equal(cards.length, 1);
sockets[0].close();
assert.equal(timers.size, 1);
const retry = [...timers.values()][0]; timers.clear(); retry();
await flush();
assert.equal(sockets.length, 2);
sockets[0].message({ type: 'card', cardNumber: '123', scanId: 'stale' });
assert.equal(cards.length, 1, 'ignore events from old connections');
reader.stop();
assert.equal(timers.size, 0);
assert.ok(disposed >= 2);
assert.equal(sockets[1].canRead(), false);
station = '';
reader.start();
await flush();
assert.equal(statuses.at(-1), 'Disconnected');
assert.equal(sockets.length, 2, 'never guess a station or read cards from another desk');
assert.equal(timers.size, 1, 'retry station discovery while the reader agent is unavailable');
station = 'front-desk';
const discover = [...timers.values()][0]; timers.clear(); discover();
await flush();
assert.equal(sockets.length, 3, 'connect after the local reader agent becomes available');
reader.stop();
reader.start(); reader.stop();
await flush();
assert.equal(sockets.length, 3, 'stopping during station discovery prevents a stale connection');

// Zone dropdown must use viewport coordinates after scrolling and resizing.
const events = {}, handlers = {};
let bounds = { bottom: 450, left: 100 }, dropdownTop, initialized;
const zone = { isOpen: true, on: (name, fn) => { handlers[name] = fn; }, close() { this.isOpen = false; } };
const zoneContext = {
    document: { getElementById: () => ({ tomselect: zone }) },
    window: {
        addEventListener(name, fn) { events[name] = fn; },
        removeEventListener(name, fn) { if (events[name] === fn) delete events[name]; }
    },
    initTomSelect(selector) { initialized = selector; },
    pinTomSelectDropdown() { dropdownTop = bounds.bottom + 2; }
};
vm.runInNewContext(view.slice(view.indexOf('        function initZoneFilter()'), view.indexOf('        function initReader()')), zoneContext);
zoneContext.initZoneFilter();
assert.equal(initialized, '#mmgt_zone');
zone.positionDropdown(); assert.equal(dropdownTop, 452);
bounds.bottom = 210; events.scroll(); assert.equal(dropdownTop, 212);
bounds.bottom = 190; events.resize(); assert.equal(dropdownTop, 192);
handlers.destroy(); assert.deepEqual(Object.keys(events), []);

// Manual entry and scanned cards use the same search and filter path.
const requests = [], rendered = [], notices = [];
let loading = false;
const values = { mmgt_cardId: '00010930469', mmgt_zone: ['BGL', 'GLR'], mmgt_searchType: '0',
    mmgt_arrFrom: '2026-12-15', mmgt_arrTo: '2026-12-15' };
const $ = selector => ({
    val: () => values[selector.slice(1)] || '',
    is: () => true
});
$.get = (url, data) => {
    const request = { url, data, done(fn) { this.success = fn; return this; },
        fail(fn) { this.failure = fn; return this; }, always(fn) { this.complete = fn; return this; },
        abort() { this.failure({}, 'abort'); this.complete(); } };
    requests.push(request); return request;
};
const searchContext = { $, document: zoneContext.document,
    sourceGrid: { beginCustomLoading() { loading = true; }, endCustomLoading() { loading = false; },
        clearSelection() {}, option(name, rows) { rendered.push(rows); } },
    value: name => values[name] || '', targets: [{ reservationid: 42 }],
    showGuest() {}, notify: (...args) => notices.push(args), errorText: () => 'error' };
vm.createContext(searchContext);
vm.runInContext('let searchSequence = 0, searchRequest, currentId;', searchContext);
vm.runInContext(view.slice(view.indexOf('        function search()'), view.indexOf('        function setTargets(')), searchContext);
searchContext.search();
assert.equal(requests[0].data.cardID, '00010930469');
assert.equal(requests[0].data.zone, 'BGL,GLR');
assert.equal(requests[0].data.excludeIds, '42');
assert.equal(zone.isOpen, false);
values.mmgt_cardId = '123'; searchContext.search();
requests[0].success([{ reservationid: 1 }]); requests[0].complete();
assert.equal(rendered.length, 0, 'a previous card search cannot overwrite the latest results');
assert.equal(loading, true);
requests[1].success([{ reservationid: 2 }]); requests[1].complete();
assert.equal(rendered[0][0].reservationid, 2); assert.equal(loading, false);
assert.deepEqual(notices, []);
assert.ok(view.includes("$('#mmgt_cardId').val(card);"));
assert.ok(view.includes("if (e.key === 'Enter') { e.preventDefault(); search(); }"));
assert.ok(!/id="mmgt_cardId"[^>]*(?:readonly|disabled)/.test(view));
console.log('PASS: meal reader routing/status/reconnect/focus/deduplication, manual card search, zone position after scroll, latest search wins.');
})().catch(error => { console.error(error); process.exitCode = 1; });
