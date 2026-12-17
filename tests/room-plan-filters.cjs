const fs = require('fs');
const vm = require('vm');
const assert = require('assert/strict');
const context = { window: {} };
vm.runInNewContext(fs.readFileSync('WebApp/wwwroot/js/room-plan-filters.js', 'utf8'), context);
const apply = context.window.RoomPlanFilters.apply;
const all = { zones: [], rooms: [], roomTypes: [], floor: '', smoking: '', special: '0',
    occupied: true, vacant: true, dueout: true, ooos: true, clean: true, cleanNonChecked: true, dirty: true };
const base = { roomID: '1', roomNo: '101*', roomNumber: '101', roomTypeCode: 'DB', zoneCode: 'A',
    floor: '1', smoking: '0', foStatus: 'Vacant', status: 'Clean', hkStatus: '4' };
const rows = [base, { ...base, reservationID: '25' },
    { ...base, roomID: '2', roomNumber: '102', roomTypeCode: 'TW', zoneCode: 'B', floor: '2', smoking: '1', foStatus: 'Occupied', status: 'Dirty', hkStatus: '2' },
    { ...base, roomID: '3', roomNumber: '103', foStatus: 'Occupied', status: 'Clean Non - Checked', hkStatus: '1', reservationStatus: '6' },
    { ...base, roomID: '4', roomNumber: '104', status: 'Out of Order', hkStatus: '5' }];
const features = { '1': { connecting: true, balcony: false }, '2': { connecting: false, balcony: true } };
const ids = patch => Array.from(apply(rows, { ...all, ...patch }, features), row => row.roomID);
assert.deepEqual(ids({}), ['1', '1', '2', '3', '4']);
assert.deepEqual(ids({ rooms: ['101'] }), ['1', '1'], 'keep all periods for a matched room');
assert.deepEqual(ids({ rooms: ['101', '102'] }), ['1', '1', '2']);
assert.deepEqual(ids({ zones: ['b'], roomTypes: ['TW'], floor: '2', smoking: '1' }), ['2']);
assert.deepEqual(ids({ zones: ['A'], roomTypes: ['TW'] }), []);
assert.deepEqual(ids({ special: '1' }), ['1', '1']);
assert.deepEqual(ids({ special: '2' }), ['1', '1']);
assert.deepEqual(ids({ clean: false, cleanNonChecked: false }), ['2']);
assert.deepEqual(ids({ clean: false, dirty: false }), ['3']);
assert.deepEqual(ids({ vacant: false, dueout: false, ooos: false }), ['2']);
assert.deepEqual(ids({ occupied: false, vacant: false, ooos: false }), ['3']);
assert.deepEqual(ids({ occupied: false, vacant: false, dueout: false }), ['4']);
assert.deepEqual(ids({ occupied: false, vacant: false, dueout: false, ooos: false }), []);
assert.deepEqual(ids({ clean: false, cleanNonChecked: false, dirty: false }), []);
assert.equal(apply([], all, features).length, 0);

const view = fs.readFileSync('WebApp/Views/HouseKeeping/RoomPlan.cshtml', 'utf8');
const script = view.match(/<script>\s*([\s\S]*?)<\/script>/)[1]
    .replace(/@Html.Raw\([\s\S]*?balcony = room.IsBalcony \}\)\)\);/, '{}');
new vm.Script(script); // Validate the complete inline JavaScript after replacing Razor output.
const handlerSource = view.slice(view.indexOf('    let roomPlanRequest = null;'), view.indexOf('    let roomNorl,'));
let click, currentFilters = all, rendered = [], notices = [], closed = 0, spinnerVisible = false;
const requests = [];
const fields = { '#fromDate': '2026-12-15', '#toDate': '2027-01-14', '#viewBy': '', "input[name='masterlliouppop']:checked": '1' };
const document = {};
function $(selector) {
    if (selector === document) return { off() { return this; }, on(event, target, fn) { click = fn; } };
    return { val: () => fields[selector], show() { spinnerVisible = true; }, hide() { spinnerVisible = false; } };
}
$.ajax = options => {
    const request = { options, abort() { options.error({}, 'abort'); options.complete(); } };
    requests.push(request);
    return request;
};
const browser = { $, document, jQuery: $, RoomPlanFilters: context.window.RoomPlanFilters, roomPlanFeatures: features,
    readRoomPlanFilters: () => currentFilters, closeRoomPlanDropdowns: () => closed++,
    initializeRoomScheduler: (...args) => rendered.push(args), showToast: (...args) => notices.push(args) };
vm.runInNewContext(handlerSource, browser);
click();
currentFilters = { ...all, rooms: ['102'] };
fields['#fromDate'] = '2026-12-16';
click();
requests[0].options.success(rows); // Late response from the aborted request must be ignored.
requests[0].options.complete();
assert.equal(rendered.length, 0);
assert.equal(spinnerVisible, true);
fields['#fromDate'] = '2026-12-20'; // Pending request must render with its submitted dates.
requests[1].options.success(rows);
requests[1].options.complete();
assert.deepEqual(Array.from(rendered[0][0], row => row.roomID), ['2']);
assert.equal(rendered[0][1], '2026-12-16');
assert.equal(spinnerVisible, false);
assert.equal(closed, 2);
fields['#fromDate'] = '2027-02-01';
click();
assert.equal(requests.length, 2, 'invalid range must not send a request');
assert.equal(notices.length, 1);
console.log('Room Plan filter and request regression checks passed.');
