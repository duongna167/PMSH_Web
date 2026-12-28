const fs = require('fs');
const path = require('path');
const vm = require('vm');
const assert = require('node:assert/strict');
const root = path.resolve(__dirname, '../..');
const source = fs.readFileSync(path.join(root, 'WebApp/wwwroot/js/commons/reservation-form-context.js'), 'utf8');

function page({ packages = false, embedded = false, persistentHost = false, runtime = false } = {}) {
    let prefilter;
    const window = runtime ? { resetReservationPackageDrafts() {}, openModalPackage() {} } : {};
    const packageModal = packages ? { closest: () => embedded ? {} : null } : null;
    const document = { getElementById: () => packageModal, querySelector: () => persistentHost ? {} : null };
    vm.runInNewContext(source, { window, document, jQuery: { ajaxPrefilter: fn => { prefilter = fn; } } });
    return { window, prepare: prefilter };
}

// A clean Room Plan/Profile/Front Desk page must load the complete form runtime.
for (const state of [{}, { runtime: true }, { packages: true, embedded: true, runtime: true },
    { packages: true, runtime: true }]) {
    const context = page(state);
    const request = { url: '/Reservation/NewReservation', data: 'key=existing-booking' };
    context.prepare(request);
    assert.equal(new URL(request.url, 'http://localhost').searchParams.get('withOptions'), 'true');
    assert.equal(request.data, 'key=existing-booking', 'preserve the original serialized booking key');
}

// Search Reservation and a persistent OptionsHost reuse their already-rendered dialogs.
const shared = page({ packages: true, persistentHost: true, runtime: true });
const request = { url: '/Reservation/NewReservation?key=abc', data: undefined };
shared.prepare(request);
assert.equal(new URL(request.url, 'http://localhost').searchParams.get('withOptions'), 'false');
assert.equal(request.data, undefined, 'do not introduce unprocessed object data in a jQuery prefilter');

for (const explicit of [
    { url: '/Reservation/NewReservation?withOptions=true' },
    { url: '/Reservation/NewReservation', data: 'key=abc&withOptions=false' },
    { url: '/Reservation/NewReservation', data: { withOptions: false } },
    { url: '/Reservation/SearchReservation', data: 'key=abc' }
]) {
    const original = JSON.stringify(explicit);
    shared.prepare(explicit);
    assert.equal(JSON.stringify(explicit), original, 'respect explicit options flags and unrelated requests');
}

// Server fallback is self-contained even if a caller omits the new client helper.
const controller = fs.readFileSync(path.join(root, 'Reservation/Controllers/ReservationController.cs'), 'utf8');
assert.match(controller, /NewReservation\(string key, bool withOptions = true\)/);
const layout = fs.readFileSync(path.join(root, 'WebApp/Views/Shared/_Layout.cshtml'), 'utf8');
assert.match(layout, /reservation-form-context\.js" asp-append-version="true"/);
const form = fs.readFileSync(path.join(root, 'WebApp/Views/Reservation/NewReservation.cshtml'), 'utf8');
assert.match(form, /const needOptions = !window\.ReservationFormContext \|\| !window\.ReservationFormContext\.hasReusableOptions\(\)/);
console.log('PASS: independent page, stale inline options, persistent Search/OptionsHost, explicit flags, serialized keys, and save/reopen context.');
