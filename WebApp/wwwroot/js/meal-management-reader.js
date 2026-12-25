(function () {
    'use strict';

    window.MealManagementReader = {
        create: function (options) {
            let socket = null, lease = null, reconnectTimer = null, stopped = true, generation = 0;

            function status(state, message) { options.onStatus(state, message || ''); }
            function enabled() { return !stopped && options.isEnabled(); }

            function stop() {
                stopped = true; generation++;
                clearTimeout(reconnectTimer);
                reconnectTimer = null;
                if (lease) lease.dispose();
                lease = null;
                const previous = socket;
                socket = null;
                if (previous) previous.close();
                status('Disconnected');
            }

            function retry() {
                if (stopped || reconnectTimer !== null) return;
                reconnectTimer = setTimeout(function () {
                    reconnectTimer = null;
                    connect();
                }, 3000);
            }

            async function connect() {
                if (stopped) return;
                const attempt = ++generation;
                const shared = window.oneSSharedReader;
                const station = await shared?.resolveStation() || '';
                if (stopped || attempt !== generation) return;
                if (!shared || !station) {
                    status('Disconnected', 'Waiting for the reader agent on this workstation.');
                    retry();
                    return;
                }
                status('Connecting...');
                let current;
                try {
                    const protocol = window.location.protocol === 'https:' ? 'wss:' : 'ws:';
                    current = new WebSocket(protocol + '//' + window.location.host + '/Billing/PaymentCardReader?station=' + encodeURIComponent(station));
                    socket = current;
                    lease = shared.lease(current, enabled);
                } catch (_) {
                    status('Disconnected');
                    retry();
                    return;
                }

                current.onmessage = function (event) {
                    if (socket !== current || stopped) return;
                    let data;
                    try { data = JSON.parse(event.data); } catch (_) { return; }
                    if (data.type === 'status' || data.type === 'error') {
                        status(data.type === 'status' && data.connected === true ? 'Connected' : 'Disconnected',
                            [data.machineName, data.portName, data.message].filter(Boolean).join(' — '));
                    } else if (data.type === 'card' && enabled()) {
                        const card = String(data.cardNumber || '');
                        if (!/^[0-9]{1,21}$/.test(card) || !shared.accept(data)) return;
                        status('Connected');
                        options.onCard(card);
                    }
                };
                current.onerror = function () {
                    if (socket === current) status('Disconnected');
                };
                current.onclose = function () {
                    if (socket !== current) return;
                    if (lease) lease.dispose();
                    lease = null;
                    socket = null;
                    status('Disconnected');
                    retry();
                };
            }

            function start() {
                stop();
                stopped = false;
                connect();
            }

            return { start: start, stop: stop };
        }
    };
}());
