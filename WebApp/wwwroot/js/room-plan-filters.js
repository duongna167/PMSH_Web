(function (root) {
    'use strict';

    const text = value => String(value ?? '').trim().toLowerCase();
    const includes = (values, value) => !values.length || values.some(item => text(item) === text(value));

    root.RoomPlanFilters = {
        apply(rows, filters, features) {
            // Match rooms once, then retain all their reservations and OOO/S periods.
            const rooms = new Map();
            rows.forEach(row => {
                const key = String(row.roomID);
                if (!rooms.has(key)) rooms.set(key, { row, dueout: false });
                if (String(row.reservationStatus) === '6') rooms.get(key).dueout = true;
            });
            const allowed = new Set();
            rooms.forEach(({ row, dueout }, key) => {
                const feature = features[key] || {};
                if (!includes(filters.zones, row.zoneCode)
                    || !includes(filters.rooms, row.roomNumber || row.roomNo)
                    || !includes(filters.roomTypes, row.roomTypeCode)) return;
                if (filters.floor && text(filters.floor) !== text(row.floor)) return;
                if (filters.smoking !== '' && text(filters.smoking) !== text(row.smoking)) return;
                if (filters.special === '1' && !feature.connecting) return;
                if (filters.special === '2' && feature.balcony !== false) return;

                if (!(filters.occupied && filters.vacant && filters.dueout && filters.ooos)) {
                    const status = text(row.foStatus).replace(/[\s/-]/g, '');
                    const hkStatus = text(row.status).replace(/[\s/-]/g, '');
                    const ooos = ['5', '6'].includes(text(row.hkStatus))
                        || ['ooo', 'oos', 'oooos', 'outoforder', 'outofservice'].includes(hkStatus)
                        || ['ooo', 'oos', 'oooos', 'outoforder', 'outofservice'].includes(status);
                    const isDueOut = dueout || status === 'dueout';
                    const matches = ooos ? filters.ooos : isDueOut ? filters.dueout
                        : (filters.occupied && (status === 'occupied' || status === '1'))
                            || (filters.vacant && (status === 'vacant' || status === '0'));
                    if (!matches) return;
                }
                if (!(filters.clean && filters.cleanNonChecked && filters.dirty)) {
                    const status = text(row.status).replace(/[\s-]/g, '');
                    const matches = (filters.clean && (status === 'clean' || text(row.hkStatus) === '4'))
                        || (filters.cleanNonChecked && (['cleannonchecked', 'cleannoncheck', 'cleanunchecked'].includes(status) || text(row.hkStatus) === '1'))
                        || (filters.dirty && (status === 'dirty' || text(row.hkStatus) === '2'));
                    if (!matches) return;
                }
                allowed.add(key);
            });
            return rows.filter(row => allowed.has(String(row.roomID)));
        }
    };
})(window);
