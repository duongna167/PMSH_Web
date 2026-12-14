(function (global) {
    'use strict';
    let fonts;
    const escape = value => String(value == null ? '' : value).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
    async function load() {
        try {
            const response = await fetch('/PrintBranding/Current', { cache: 'no-store', headers: { Accept: 'application/json' } });
            if (!response.ok) {
                const details = await response.json().catch(() => null);
                throw new Error(details && details.message || (response.status === 401
                    ? 'Your session has expired. Please sign in again.'
                    : 'Unable to load the print property. Please check the Property configuration.'));
            }
            return await response.json();
        } catch (error) {
            if (typeof global.showToast === 'function') global.showToast('Error', error.message, false);
            throw error;
        }
    }
    const contacts = b => [b.address ? 'Address: ' + b.address : '',
        [b.telephone ? 'Telephone: ' + b.telephone : '', b.fax ? 'Fax: ' + b.fax : ''].filter(Boolean).join('    '),
        b.website ? 'Website: ' + b.website : '', b.email ? 'Email: ' + b.email : ''].filter(Boolean);
    function html(b) {
        return '<section class="pmsh-print-brand" style="display:flex;gap:18px;align-items:flex-start;margin:0 0 16px;color:#111;font:12px Arial;text-align:left;break-inside:avoid">' +
            (b.logoDataUrl ? '<img alt="Logo" src="' + escape(b.logoDataUrl) + '" style="width:95px;height:95px;object-fit:contain;flex:none">' : '') +
            '<div style="flex:1;min-width:0;overflow-wrap:anywhere"><strong style="display:block;font-size:15px;margin-bottom:5px">' + escape(b.name) + '</strong>' +
            contacts(b).map(line => '<div style="line-height:1.5">' + escape(line) + '</div>').join('') + '</div></section>';
    }
    async function brandWindow(target, branding) {
        branding = branding || await load();
        if (!target || target.closed) return;
        const doc = target.document;
        doc.querySelectorAll('.pmsh-print-brand, .hotel, [data-print-hotel-name]').forEach(node => node.remove());
        doc.body.insertAdjacentHTML('afterbegin', html(branding));
        await Promise.all(Array.from(doc.images).map(image => image.complete ? Promise.resolve() : new Promise(resolve => { image.onload = resolve; image.onerror = resolve; })));
        if (doc.fonts && doc.fonts.ready) await doc.fonts.ready;
    }
    function loadFonts() {
        if (!fonts) fonts = Promise.all(['Regular', 'Bold', 'Italic'].map(async style => {
            const response = await fetch('/fonts/Roboto/Roboto-' + style + '.ttf');
            if (!response.ok) throw new Error('Unable to load fonts for printing.');
            const bytes = new Uint8Array(await response.arrayBuffer());
            let binary = '';
            for (let i = 0; i < bytes.length; i += 8192) binary += String.fromCharCode.apply(null, bytes.subarray(i, i + 8192));
            return btoa(binary);
        })).catch(error => { fonts = null; throw error; });
        return fonts;
    }
    function drawPdfHeader(doc) {
        const b = doc.pmshBranding, k = doc.internal.scaleFactor;
        const left = 28 / k, gap = 12 / k, top = 24 / k, logoSize = 68 / k;
        let x = left;
        if (b.logoDataUrl) {
            const image = doc.getImageProperties(b.logoDataUrl);
            const ratio = Math.min(logoSize / image.width, logoSize / image.height);
            doc.addImage(b.logoDataUrl, 'PNG', left, top, image.width * ratio, image.height * ratio);
            x += logoSize + gap;
        }
        let y = top + 10 / k;
        doc.setTextColor(0, 0, 0);
        const width = doc.internal.pageSize.getWidth() - x - left;
        [b.name].concat(contacts(b)).forEach((line, index) => {
            if (!line) return;
            const size = index === 0 ? 12 : 9;
            doc.setFont('Roboto', index === 0 ? 'bold' : 'normal');
            doc.setFontSize(size);
            const lines = doc.splitTextToSize(line, width);
            doc.text(lines, x, y);
            y += (lines.length * size * 1.2 + 3) / k;
        });
        doc.setFont('Roboto', 'normal');
        doc.setFontSize(10);
        return Math.max(y, top + (b.logoDataUrl ? logoSize : 0)) + 10 / k;
    }
    async function createPdf() {
        const args = Array.from(arguments);
        const [branding, fontData] = await Promise.all([load(), loadFonts()]);
        const doc = new global.jspdf.jsPDF(...args);
        ['normal', 'bold', 'italic'].forEach((style, index) => {
            const file = 'PMSH-Roboto-' + style + '.ttf';
            doc.addFileToVFS(file, fontData[index]); doc.addFont(file, 'Roboto', style);
        });
        const originalFont = doc.setFont.bind(doc);
        doc.setFont = function (family, style) {
            return originalFont(!family || /^(helvetica|arial|times|courier)$/i.test(family) ? 'Roboto' : family, style);
        };
        doc.pmshBranding = branding;
        doc.pmshHeaderBottom = drawPdfHeader(doc);
        return doc;
    }
    function autoTable(doc, options) {
        const gap = 40 / doc.internal.scaleFactor;
        const minTop = doc.pmshHeaderBottom + gap;
        const margin = typeof options.margin === 'number' ? { top: options.margin, bottom: options.margin, left: options.margin, right: options.margin } : Object.assign({}, options.margin);
        margin.top = Math.max(margin.top || 0, minTop);
        const didDrawPage = options.didDrawPage;
        doc.autoTable(Object.assign({}, options, {
            startY: Math.max(options.startY || 0, minTop), margin,
            styles: Object.assign({}, options.styles, { font: 'Roboto' }),
            didDrawPage: function (data) {
                if (data.pageNumber > 1) drawPdfHeader(doc);
                if (didDrawPage) didDrawPage(data);
            }
        }));
        return doc;
    }
    async function exportGrid(options) {
        const doc = options.jsPDFDocument, top = doc.pmshHeaderBottom + 10 / doc.internal.scaleFactor;
        const margin = typeof options.margin === 'number' ? { top: options.margin, bottom: options.margin, left: options.margin, right: options.margin } : Object.assign({}, options.margin);
        margin.top = Math.max(margin.top || 0, top);
        const adjusted = Object.assign({}, options, { margin, topLeft: Object.assign({}, options.topLeft, { y: Math.max(options.topLeft && options.topLeft.y || 0, top) }) });
        if (options.autoTableOptions) adjusted.autoTableOptions = Object.assign({}, options.autoTableOptions, { margin: Object.assign({}, options.autoTableOptions.margin, { top }) });
        await DevExpress.pdfExporter.exportDataGrid(adjusted);
        const current = doc.internal.getCurrentPageInfo().pageNumber;
        for (let page = 2; page <= doc.internal.getNumberOfPages(); page++) { doc.setPage(page); drawPdfHeader(doc); }
        doc.setPage(current);
    }
    global.PMSHPrint = { load, html, brandWindow, createPdf, autoTable, exportGrid };
})(window);
