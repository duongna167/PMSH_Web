(function () {
    'use strict';
    window.oneSPmsCardReaderStation = {
        get: function () { return window.oneSSharedReader?.getStation() || ''; },
        resolve: async function () { return await window.oneSSharedReader?.resolveStation() || ''; }
    };
}());
