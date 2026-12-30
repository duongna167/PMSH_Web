// Real Bootstrap/DevExtreme/ModalManager regression, with deterministic API responses.
// Uses a separate headless Chrome profile; never connects to the PMS database.
const fs = require('fs'), path = require('path'), os = require('os');
const { pathToFileURL } = require('url');
const { spawnSync } = require('child_process');
const assert = require('node:assert/strict');
const root = path.resolve(__dirname, '../..');
const partial = fs.readFileSync(path.join(root, 'WebApp/Views/Reservation/Options/Packages.cshtml'), 'utf8');
const packageCode = partial.match(/<script>([\s\S]*?)<\/script>/)[1];
const markup = partial.replace(/@\*[\s\S]*?\*@/g, '').replace(/<script>[\s\S]*?<\/script>/, '');
const layout = fs.readFileSync(path.join(root, 'WebApp/Views/Shared/_Layout.cshtml'), 'utf8');
const manager = layout.slice(layout.indexOf('var ModalManager = {'), layout.indexOf('function waitForFunction(', layout.indexOf('var ModalManager = {')));
const contextCode = fs.readFileSync(path.join(root, 'WebApp/wwwroot/js/commons/reservation-form-context.js'), 'utf8');
const asset = name => pathToFileURL(path.join(root, 'WebApp/wwwroot', name)).href;
const scratch = fs.mkdtempSync(path.join(os.tmpdir(), 'pmsh-package-dialog-'));
const fields = '<div id="partial-content"><input id="arrival" value="2026-12-27"><input id="departure" value="2026-12-29"><input id="txtRateCurrency" value="VND"><select id="txtPackage"><option value="0"></option></select><input id="txtPackageDisplay"></div>';
const spec = async function () {
    const result = document.getElementById('result');
    const requests = [], errors = [], checks = [];
    window.addEventListener('error', event => errors.push(event.message));
    window.showToast = (title, message) => { if (title === 'Error') errors.push(message); };
    window.Swal = { fire: async () => ({ isConfirmed: false }) };
    window.idReservation = 0;
    window.initDateInputs = root => root.querySelectorAll('[data-date-input]').forEach(wrapper => {
        if (!wrapper.querySelector('input[type=hidden]')) {
            const input = document.createElement('input'); input.type = 'hidden'; input.id = wrapper.dataset.name;
            wrapper.appendChild(input);
        }
    });
    $.get = (url, data, callback) => {
        if (typeof data === 'function') { callback = data; data = {}; }
        const deferred = $.Deferred(); requests.push({ url, data, callback, deferred }); return deferred.promise();
    };
    $.ajax = options => { requests.push({ url: options.url, data: options.data, options }); return $.Deferred().promise(); };
    const check = (condition, message) => { if (!condition) throw Error(message); checks.push(message); };
    const tick = () => new Promise(resolve => setTimeout(resolve, 400));
    function answer(url, data) {
        const index = requests.findIndex(request => request.url === url);
        if (index < 0) throw Error('Missing request: ' + url);
        const request = requests.splice(index, 1)[0];
        if (request.options) { request.options.success(data); if (request.options.complete) request.options.complete(); }
        else { request.callback(data); request.deferred.resolve(data); }
        return request;
    }
    const catalog = [{ id: 3, code: 'BF', description: 'Breakfast' }, { id: 4, code: 'SPA', description: 'Spa' },
        { id: 6, code: 'Combo', description: 'Combo BV + DN + LN' }];
    const preview = (id = 3, code = 'BF') => ({ code: 0, packageID: id, packageCode: code, description: code, postingRhythm: 'Every Night', currencyID: 'VND', totalPrice: 100, totalPriceAfterTax: 110 });
    function active(id) {
        const shown = ['modalPackage', 'modalNewPackage', 'modalPackageetUp'].filter(name => $('#' + name).hasClass('show'));
        check(shown.length === (id ? 1 : 0) && (!id || shown[0] === id), 'single package dialog: ' + (id || 'closed'));
    }
    function reload() {
        const host = document.getElementById('newReservationModalBody');
        const oldGrid = document.getElementById('gridContainerPackage');
        $(host).html(window.fixtureFields + window.fixtureMarkup);
        $.globalEval(window.fixturePackageCode);
        ReservationFormContext.retireDuplicateModals(host);
        check(!DevExpress.ui.dxDataGrid.getInstance(oldGrid), 'retired form disposes its previous grid instance');
        window.idReservation = 0;
    }
    try {
        ModalManager.init();
        $('#newReservationModal').modal('show');
        await tick();
        for (let cycle = 0; cycle < 3; cycle++) {
            openModalPackage(); active('modalPackage');
            openModalNewPackage(); active('modalNewPackage');
            openModalPackageetUp(); active('modalPackageetUp');
            answer('/Reservation/SearchActivePackage', catalog);
            if (cycle === 0) {
                const grid = $('#gridContainerPackageSetUp').dxDataGrid('instance');
                check($('#modalPackageetUp .search-filter #packageSearchCode').length === 1
                    && $('#packageSearchDescription').length === 1 && grid.option('showBorders'), 'search uses the shared filter toolbar and bordered grid');
                $('#packageSearchCode').val('Combo'); filterPackageSearch();
                await grid.getDataSource().load();
                check(grid.getDataSource().items().length === 1 && grid.getDataSource().items()[0].id === 6, 'code filter finds the Combo package');
                clearPackageSearch(); await grid.getDataSource().load();
                check(grid.getDataSource().items().length === 3 && grid.getSelectedRowsData().length === 0, 'Clear restores the catalog and removes stale selection');
                $('#packageSearchDescription').val('BV + DN'); filterPackageSearch();
                await grid.getDataSource().load();
                check(grid.getDataSource().items().length === 1 && grid.getDataSource().items()[0].code === 'Combo', 'description filter finds the meal composition');
                GetPackageetUp(); answer('/Reservation/SearchActivePackage', catalog);
                const refreshed = $('#gridContainerPackageSetUp').dxDataGrid('instance');
                await refreshed.getDataSource().load();
                check(refreshed.getDataSource().items().length === 1, 'Search refresh retains current filters');
                clearPackageSearch(); await refreshed.getDataSource().load();
            }
            await $('#gridContainerPackageSetUp').dxDataGrid('instance').selectRows([3]);
            choosePackageSetUp();
            const before = requests.length;
            SavePackage(); check(requests.length === before, 'Save waits for package selection validation');
            answer('/Reservation/PreviewReservationPackage', preview()); active('modalNewPackage');
            check($('#codePackageNew').val() === 'BF', 'chosen package returns to the editor');
            $('#quantityPackage').val('2');
            SavePackage(); answer('/Reservation/PreviewReservationPackage', preview()); active('modalPackage');
            check(reservationPackageDrafts.length === 1 && $('#txtPackageDisplay').val() === 'BF', 'draft reaches the reservation field');
            const form = new FormData(); appendReservationPackageDrafts(form);
            check(form.get('DraftPackages[0].PackageId') === '3' && form.get('DraftPackages[0].Quantity') === '2', 'selected draft reaches combined reservation save');
            closeModalPackage(); active(null);
            await tick();
            check($('.modal-backdrop').length === $('.modal.show').length, 'backdrops remain aligned with visible modals');
            check(!$('#newReservationModal .modal-content').first().hasClass('modal-blur'), 'New Reservation becomes interactive again');
            reload();
            for (const id of ['modalPackage', 'modalNewPackage', 'modalPackageetUp', 'codePackageNew', 'gridContainerPackageSetUp'])
                check(document.querySelectorAll('[id="' + id + '"]').length === 1, 'reopen has one DOM instance: ' + id);
        }

        openModalPackage(); openModalNewPackage(); openModalPackageetUp();
        answer('/Reservation/SearchActivePackage', catalog); pickPackage(catalog[0]);
        closeModalPackageetUp(); closeModalNewPackage();
        answer('/Reservation/PreviewReservationPackage', preview());
        active('modalPackage'); check(!pkgScreen.packageID && reservationPackageDrafts.length === 0, 'late cancelled selection cannot restore a package or reopen the editor');

        openModalNewPackage(); openModalPackageetUp(); answer('/Reservation/SearchActivePackage', catalog);
        document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true })); active('modalNewPackage');
        document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true })); active('modalPackage');
        openModalNewPackage(); pickPackage(catalog[0]);
        const oldVersion = reservationPackageDraftVersion;
        reload();
        check(reservationPackageDraftVersion > oldVersion, 'partial reload never reuses an old request epoch');
        answer('/Reservation/PreviewReservationPackage', preview());
        await tick(); active(null);
        check(document.body.classList.contains('modal-open') && $('.modal-backdrop').length === 1
            && !$('#newReservationModal .modal-content').first().hasClass('modal-blur'),
            'replacing an open child restores the parent focus, blur and backdrop state');
        check(!pkgScreen.packageID && reservationPackageDrafts.length === 0, 'response from an old form cannot mutate the replacement form');

        // Persisted reservation follows the same navigation; APIs and payloads remain unchanged.
        idReservation = 93;
        openModalPackage(); answer('/Reservation/GetPackageByReservationID', { success: true, packages: '', details: [] });
        openModalNewPackage(); answer('/Reservation/GetReservationPackageScreen', { code: 0, arrival: '2026-12-27', departure: '2026-12-29', status: 0 });
        openModalPackageetUp(); answer('/Reservation/SearchActivePackage', catalog);
        await $('#gridContainerPackageSetUp').dxDataGrid('instance').selectRows([4]); choosePackageSetUp();
        answer('/Reservation/PickReservationPackage', preview(4, 'SPA')); active('modalNewPackage');
        SavePackage();
        const save = answer('/Reservation/SaveReservationPackage', { code: 0, msg: 'Saved' });
        check(save.data.get('packageID') === '4' && save.data.get('reservationID') === '93', 'saved reservation posts the selected package identity');
        answer('/Reservation/GetPackageByReservationID', { success: true, packages: 'SPA', details: [{ packageID: 4, package: 'SPA', qty: 1 }] });
        active('modalPackage'); check($('#txtPackageDisplay').val() === 'SPA', 'saved selection refreshes reservation package field');
        closeModalPackage(); await tick();
        check(errors.length === 0, 'no browser errors: ' + errors.join('; '));
        result.textContent = 'PASS: ' + checks.length + ' real-browser checks for modal navigation, repeated reloads, selection, cancellation, stale responses, drafts and saved reservations.';
        result.dataset.status = 'pass';
    } catch (error) { result.textContent = 'FAIL: ' + error.stack + '\nBrowser errors: ' + errors.join('; '); result.dataset.status = 'fail'; }
};
const safe = value => JSON.stringify(value).replace(/</g, '\\u003c');
const html = `<!doctype html><html><head><meta charset="utf-8"><link rel="stylesheet" href="${asset('lib/bootstrap/dist/css/bootstrap.min.css')}"><link rel="stylesheet" href="${asset('lib/devextreme/dist/css/dx.light.css')}"></head><body>
<div class="modal" id="newReservationModal" tabindex="-1"><div class="modal-dialog"><div class="modal-content"><div class="modal-body" id="newReservationModalBody">${fields}${markup}</div></div></div></div><pre id="result" data-status="pending"></pre>
<script src="${asset('lib/jquery/dist/jquery.min.js')}"></script><script src="${asset('lib/bootstrap/dist/js/bootstrap.bundle.min.js')}"></script><script src="${asset('lib/devextreme/dist/js/dx.all.js')}"></script>
<script>${contextCode}</script><script>${manager}</script><script>var idReservation=0;${packageCode}</script>
<script>window.fixtureFields=${safe(fields)};window.fixtureMarkup=${safe(markup)};window.fixturePackageCode=${safe(packageCode)};$(function(){setTimeout(${spec.toString()},100);});</script></body></html>`;
const fixturePath = path.join(scratch, 'fixture.html');
fs.writeFileSync(fixturePath, html);
const chrome = process.env.CHROME_PATH || 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const run = spawnSync(chrome, ['--headless', '--disable-gpu', '--no-first-run', '--no-default-browser-check', '--disable-background-networking', '--allow-file-access-from-files', '--user-data-dir=' + path.join(scratch, 'profile'), '--virtual-time-budget=15000', '--dump-dom', pathToFileURL(fixturePath).href], { encoding: 'utf8', windowsHide: true, timeout: 60000, maxBuffer: 12 * 1024 * 1024 });
fs.writeFileSync(path.join(scratch, 'result.html'), run.stdout || '');
const result = (run.stdout || '').match(/<pre id="result" data-status="(.*?)">([\s\S]*?)<\/pre>/);
if (!result || result[1] !== 'pass') {
    console.error(result ? result[2] : (run.error || run.stderr || 'Chrome produced no test result'));
    console.error('Fixture/results: ' + scratch);
    process.exitCode = 1;
} else { console.log(result[2]); assert.equal(run.status, 0); }
