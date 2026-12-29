const fs = require('fs');
const vm = require('vm');
const assert = require('node:assert/strict');
const path = require('path');
const root = path.resolve(__dirname, '../..');
const source = fs.readFileSync(path.join(root, 'WebApp/Views/Reservation/Options/Packages.cshtml'), 'utf8');
const script = source.match(/<script>([\s\S]*?)<\/script>/)[1];
const values = new Map([['#arrival', '2026-12-27'], ['#departure', '2026-12-29'], ['#txtRateCurrency', 'VND']]);
const gets = [], posts = [], warnings = [];
const modalActions = [];
const shownModals = new Set();
let rows = [];
function $(selector) {
    return {
        length: selector === '#txtPackageDisplay' ? 1 : 0,
        val(value) { if (arguments.length) { values.set(selector, value); return this; } return values.get(selector) || ''; },
        text() { return ''; }, find() { return this; }, closest() { return $('#newReservationModal'); }, is() { return false; }, prop() { return this; }, off() { return this; }, on() { return this; },
        one() { return this; }, addClass() { return this; }, toggleClass() { return this; },
        removeClass() { return this; }, attr() { return this; },
        hasClass(name) { return name === 'show' && shownModals.has(selector); },
        modal(action) { modalActions.push([selector, action]); if (action === 'show') shownModals.add(selector); else shownModals.delete(selector); return this; }
    };
}
$.get = (url, data, success) => {
    const call = { url, data, success, done: () => {} };
    gets.push(call);
    return { fail() { return this; }, always(callback) { call.done = callback; return this; } };
};
$.ajax = call => posts.push(call);
const context = {
    $, jQuery: $, document: {}, window: {}, idReservation: 0, checkEdit: false, reservationSaving: false,
    showToast: (...args) => warnings.push(args), setTimeout: () => {}, console, Date, FormData,
    localStorage: { getItem: () => '"1"' }, Swal: { fire: async () => ({ isConfirmed: true }) }
};
vm.createContext(context);
vm.runInContext(script, context);
context.initializeDataGridPackage = data => { rows = data; };
context.pkgSetDate = (name, value) => values.set('#' + name, value);
function answer(packageID = 3, code = 'BF') {
    const call = gets.shift();
    assert.equal(call.url, '/Reservation/PreviewReservationPackage');
    call.success({ code: 0, packageID, packageCode: code, description: 'Package', postingRhythm: 'Daily', currencyID: 'VND', totalPrice: 100, totalPriceAfterTax: 110 });
    call.done();
}

(async () => {
    context.openModalPackage();
    assert.equal(warnings.length, 0);
    assert.equal(posts.length, 0);
    context.openModalNewPackage();
    assert.equal(values.get('#quantityPackage'), '1');
    assert.equal(values.get('#beginDatePackage'), '2026-12-27');
    assert.equal(values.get('#endDatePackage'), '2026-12-29');
    context.pickPackage({ id: 3 }); answer();
    values.set('#quantityPackage', '2');
    context.SavePackage(); answer();
    assert.equal(rows.length, 1);
    assert.equal(rows[0].qty, 2);
    assert.equal(values.get('#txtPackageDisplay'), 'BF');
    assert.equal(posts.length, 0, 'draft selection must not persist packages');

    context.selecteReservationPackage = rows[0];
    context.openModalEditPackage();
    values.set('#quantityPackage', '3');
    context.SavePackage(); answer();
    assert.equal(rows.length, 1);
    assert.equal(rows[0].qty, 3);
    context.openModalNewPackage();
    context.pickPackage({ id: 4 }); answer(4, 'SPA');
    context.SavePackage(); answer(4, 'SPA');
    assert.equal(rows.length, 2);
    assert.equal(values.get('#txtPackageDisplay'), 'BF,SPA');
    context.syncReservationPackageField();
    assert.equal(values.get('#txtPackageDisplay'), 'BF,SPA', 'rate-code changes retain manually selected draft packages');

    const form = new FormData();
    context.appendReservationPackageDrafts(form);
    assert.equal(form.get('DraftPackages[0].PackageId'), '3');
    assert.equal(form.get('DraftPackages[0].Quantity'), '3');
    assert.equal(form.get('DraftPackages[1].PackageId'), '4');
    assert.equal([...form.keys()].length, 8, 'send IDs, quantities, dates; prices come from server');

    context.selecteReservationPackage = rows[0];
    await context.openModalDeletePackage();
    assert.equal(rows.length, 1);
    assert.equal(values.get('#txtPackageDisplay'), 'SPA');
    context.selecteReservationPackage = rows[0];
    context.openModalEditPackage();
    values.set('#endDatePackage', '2026-12-30');
    context.SavePackage();
    assert.equal(gets.length, 0, 'reject dates outside the stay');
    values.set('#endDatePackage', '2026-12-29');
    context.SavePackage();
    context.resetReservationPackageDrafts();
    answer(4, 'SPA');
    assert.equal(context.reservationPackageDrafts.length, 0, 'late preview must not restore a cleared draft');

    // Exercise the actual form submit function: one POST carries reservation + draft fields.
    const page = fs.readFileSync(path.join(root, 'WebApp/Views/Reservation/NewReservation.cshtml'), 'utf8');
    const save = page.slice(page.indexOf('   function OkReservation('), page.indexOf('    // Nạp lại form New Reservation'));
    vm.runInContext(save, context);
    context.validateReservationBeforeSave = () => true;
    context.reservationPackageDrafts = [{ packageID: 3, qty: 2, beginDate: '2026-12-27', endDate: '2026-12-29' }];
    values.set('#txtDiscountPercent', '0'); values.set('#txtDiscountAmount', '0');
    context.OkReservation(0, false);
    const request = posts.shift();
    assert.equal(request.url, '/Reservation/SaveReservation');
    assert.equal(request.data.get('reservationID'), '0');
    assert.equal(request.data.get('DraftPackages[0].Quantity'), '2');
    context.OkReservation(0, false);
    assert.equal(posts.length, 0, 'block duplicate submission');
    request.success({ code: 1, msg: 'Package out of date' }); request.complete();
    assert.equal(context.reservationPackageDrafts.length, 1, 'failed save retains package drafts for retry');
    context.idReservation = 93;
    context.openModalPackage();
    const savedList = posts.shift();
    assert.equal(savedList.url, '/Reservation/GetPackageByReservationID', 'saved booking keeps existing package workflow');
    savedList.success({ success: true, packages: 'DN', details: [], inheritedPackages: true });
    const before = gets.length;
    context.openModalNewPackage();
    assert.equal(gets.length, before, 'inherited packages are managed on the main guest');

    const close = page.slice(page.indexOf('    function closeForm(button)'), page.indexOf('    function resetForm()'));
    vm.runInContext(close, context);
    context.resetForm = () => { throw Error('page-specific reset must not block Close'); };
    context.isFormLoaded = true;
    context.closeForm();
    assert.ok(modalActions.some(([selector, action]) => selector === '#newReservationModal' && action === 'hide'));
    assert.equal(context.isFormLoaded, false, 'reopening loads a fresh reservation on any page');
    assert.equal(context.reservationPackageDrafts.length, 0);
    console.log('PASS: draft packages, combined save/retry, inherited-package protection, and Close independent of page-specific reset.');
})().catch(error => { console.error(error); process.exitCode = 1; });
