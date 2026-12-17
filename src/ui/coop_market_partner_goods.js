/* Detached Battle Brothers town-shop panel. No backend or inventory calls. */
(function (root, factory) {
    var api = factory();
    if (typeof module === 'object' && module.exports) module.exports = api;
    else root.BBCoopPartnerGoods = api;
}(this, function () {
    'use strict';
    var copy = {
        en: {title: "Partner's goods", empty: 'No offers here', buy: 'Buy', pending: 'Waiting for purchase...'},
        ru: {title: '\u0422\u043e\u0432\u0430\u0440\u044b \u043d\u0430\u043f\u0430\u0440\u043d\u0438\u043a\u0430',
             empty: '\u0417\u0434\u0435\u0441\u044c \u043f\u043e\u043a\u0430 \u043d\u0435\u0442 \u0442\u043e\u0432\u0430\u0440\u043e\u0432',
             buy: '\u041a\u0443\u043f\u0438\u0442\u044c',
             pending: '\u041e\u0436\u0438\u0434\u0430\u043d\u0438\u0435 \u043f\u043e\u043a\u0443\u043f\u043a\u0438...'}
    };
    function townKey(s) {
        return typeof s === 'string' && /^(?:0|-?[1-9][0-9]{0,5}),(?:0|-?[1-9][0-9]{0,5})$/.test(s);
    }
    function integer(n, max) {
        return typeof n === 'number' && n >= 0 && n <= max && n % 1 === 0;
    }
    function listing(id) {
        return typeof id === 'string' && /^party_[AB]:[1-9][0-9]{0,9}$/.test(id) &&
            +id.slice(8) <= 2147483647;
    }
    function validate(value, town) {
        var seen = {}, rows = [], i, row;
        if (!value || value.Town !== town || !integer(value.Revision, 2147483647) ||
            typeof value.Pending !== 'boolean' || !Array.isArray(value.Rows) || value.Rows.length > 12) return null;
        for (i = 0; i < value.Rows.length; ++i) {
            row = value.Rows[i];
            if (!row || !listing(row.ID) || seen[row.ID] || typeof row.Name !== 'string' ||
                !row.Name.length || row.Name.length > 120 || /[\x00-\x1f\x7f]/.test(row.Name) ||
                !integer(row.Price, 1000000) || row.Price === 0) return null;
            seen[row.ID] = true;
            rows.push({ID: row.ID, Name: row.Name, Price: row.Price});
        }
        return {Town: town, Revision: value.Revision, Pending: value.Pending, Rows: rows};
    }
    function mount(anchor, onRequest, locale) {
        if (!anchor || !anchor.ownerDocument || typeof onRequest !== 'function') return null;
        var doc = anchor.ownerDocument, words = locale === 'ru' ? copy.ru : copy.en;
        var town = null, model = null, open = false, disposed = false, epoch = 0, lock = null;
        function el(tag, name, value) {
            var n = doc.createElement(tag);
            n.className = name;
            if (value !== undefined) n.textContent = value;
            return n;
        }
        var tray = el('div', 'bb-coop-market-tray');
        var toggle = el('button', 'bb-coop-market-toggle', words.title);
        var panel = el('div', 'bb-coop-market-panel');
        var label = el('div', 'bb-coop-market-heading', words.title);
        var contents = el('div', 'bb-coop-market-contents');
        var status = el('div', 'bb-coop-market-status');
        toggle.type = 'button';
        toggle.setAttribute('aria-expanded', 'false');
        panel.setAttribute('role', 'region');
        panel.setAttribute('aria-label', words.title);
        status.setAttribute('aria-live', 'polite');
        panel.appendChild(label); panel.appendChild(contents); panel.appendChild(status);
        tray.appendChild(toggle); tray.appendChild(panel);
        anchor.appendChild(tray);
        function addRow(row, generation, rev) {
            var tr = el('div', 'bb-coop-market-row');
            var name = el('span', 'bb-coop-market-name', row.Name);
            var price = el('span', 'bb-coop-market-price', String(row.Price));
            var buy = el('button', 'bb-coop-market-buy', words.buy);
            buy.type = 'button';
            buy.disabled = model.Pending || lock !== null;
            buy.setAttribute('aria-label', words.buy + ' ' + row.Name + ' (' + row.Price + ')');
            buy.addEventListener('click', function (e) {
                e.preventDefault(); e.stopPropagation();
                if (disposed || !open || epoch !== generation || !model || model.Revision !== rev ||
                    model.Pending || lock !== null) return;
                lock = {Revision: rev, ID: row.ID, SawPending: false};
                render(); // invalidate queued duplicate events before crossing the bridge
                onRequest(rev, row.ID);
            });
            tr.appendChild(name); tr.appendChild(price); tr.appendChild(buy);
            contents.appendChild(tr);
        }
        function render() {
            var i, id = ++epoch;
            tray.style.display = town === null ? 'none' : '';
            panel.style.display = open && town !== null ? '' : 'none';
            toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
            while (contents.firstChild) contents.removeChild(contents.firstChild);
            status.textContent = model && (model.Pending || lock !== null) ? words.pending :
                model && !model.Rows.length ? words.empty : '';
            if (!open || town === null || !model) return;
            for (i = 0; i < model.Rows.length; ++i) addRow(model.Rows[i], id, model.Revision);
        }
        function clear() {town = null; model = null; open = false; lock = null; render();}
        toggle.addEventListener('click', function (e) {
            e.preventDefault(); e.stopPropagation();
            if (disposed || town === null) return;
            open = !open; render();
        });
        render();
        return {
            enter: function (key) {
                if (disposed || !townKey(key)) return false;
                clear(); town = key; render(); return true;
            },
            snapshot: function (value) {
                if (disposed || town === null) return false;
                var next = validate(value, town);
                if (!next || model && next.Revision < model.Revision) return false;
                if (lock) {
                    if (next.Pending) lock.SawPending = true;
                    if (!next.Pending && (lock.SawPending || next.Revision > lock.Revision)) lock = null;
                }
                model = next; render(); return true;
            },
            // Only a definitive local backend rejection before taking a
            // request may reopen the unchanged quote. Never use on timeout.
            rejectedBeforeRequest: function (rev, id) {
                if (disposed || !model || model.Pending || !lock || lock.SawPending ||
                    lock.Revision !== rev || lock.ID !== id) return false;
                lock = null; render(); return true;
            },
            clear: clear,
            dispose: function () {
                if (disposed) return;
                disposed = true; clear();
                if (tray.parentNode) tray.parentNode.removeChild(tray);
            }
        };
    }
    return {mount: mount};
}));

