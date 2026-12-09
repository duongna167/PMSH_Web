(function (window, $) {
    if (window.SmcRightsTree) return;

    function injectCheckStyle() {
        if (document.getElementById("smc-rights-tree-style")) return;
        const style = document.createElement("style");
        style.id = "smc-rights-tree-style";
        style.textContent =
            "input.smc-check.smc-mix{" +
            "appearance:none;-webkit-appearance:none;" +
            "width:14px;height:14px;min-width:14px;min-height:14px;margin:0;padding:0;" +
            "border:1px solid #027C75;border-radius:2px;background:#027C75;" +
            "position:relative;flex:0 0 14px;cursor:pointer;vertical-align:middle;" +
            "}" +
            "input.smc-check.smc-mix::after{" +
            "content:'';position:absolute;left:2px;right:2px;top:5px;height:2px;background:#fff;" +
            "}";
        document.head.appendChild(style);
    }

    window.SmcRightsTree = {
        bind: function ($el, options) {
            options = options || {};
            const checkClass = options.checkClass || "smc-check";
            const cellClass = options.cellClass || "smc-check-cell";
            const nameClass = options.nameClass || "smc-check-name";
            const caption = options.caption || "List of functions";
            let childrenByParent = {};
            let checkedSet = {};
            let tree = null;
            let ready = false;
            let boundSig = "";
            let loadVersion = 0;

            function nid(v) {
                const n = parseInt(v, 10);
                return isNaN(n) ? 0 : n;
            }

            function indexTree(data) {
                childrenByParent = {};
                (data || []).forEach(function (row) {
                    const p = nid(row.parentId);
                    const id = nid(row.id);
                    if (!childrenByParent[p]) childrenByParent[p] = [];
                    childrenByParent[p].push(id);
                });
            }

            function expandedKeysFrom(data) {
                const keys = [];
                (data || []).forEach(function (row) {
                    const p = row.parentId == null ? 0 : row.parentId;
                    if (p === 0 && row.id < 0) keys.push(row.id);
                });
                return keys;
            }

            function leafIdsOfKey(key) {
                const ids = [];
                function walk(id) {
                    id = nid(id);
                    const kids = childrenByParent[id] || [];
                    if (!kids.length) {
                        if (id > 0) ids.push(id);
                        return;
                    }
                    kids.forEach(walk);
                }
                walk(key);
                return ids;
            }

            function nodeState(key) {
                key = nid(key);
                const kids = childrenByParent[key] || [];
                if (!kids.length)
                    return key > 0 && checkedSet[key] ? "on" : "off";
                let sawOn = false, sawOff = false;
                for (let i = 0; i < kids.length; i++) {
                    const st = nodeState(kids[i]);
                    if (st === "mix") return "mix";
                    if (st === "on") sawOn = true;
                    else sawOff = true;
                    if (sawOn && sawOff) return "mix";
                }
                return sawOn ? "on" : "off";
            }

            function fillCheckbox(box, key) {
                if (!box) return;
                const st = nodeState(key);
                const mix = st === "mix";
                const on = st === "on";
                box.disabled = !ready;
                box.checked = on;
                box.indeterminate = mix;
                box.classList.toggle("smc-mix", mix);
                box.setAttribute("aria-checked", mix ? "mixed" : on ? "true" : "false");
            }

            function syncCheckboxes() {
                $el.find("input." + checkClass).each(function () {
                    const key = parseInt(this.getAttribute("data-key"), 10);
                    fillCheckbox(this, key);
                });
            }

            function toggleKey(key) {
                if (!ready) return;
                key = nid(key);
                const ids = leafIdsOfKey(key);
                if (!ids.length) return;
                const on = nodeState(key) !== "on";
                ids.forEach(function (id) {
                    if (on) checkedSet[id] = true;
                    else delete checkedSet[id];
                });
                syncCheckboxes();
            }

            function bindCheckClicks() {
                const host = $el[0];
                if (!host) return;
                host._smcToggle = toggleKey;
                if (host._smcCheckBound) return;
                host._smcCheckBound = true;
                host.addEventListener("click", function (ev) {
                    if (ev.target.closest?.("." + cellClass)) ev.stopPropagation();
                }, true);
                host.addEventListener("change", function (ev) {
                    const box = ev.target;
                    if (!box.matches?.("input." + checkClass)) return;
                    ev.stopPropagation();
                    if (host._smcToggle) host._smcToggle(box.getAttribute("data-key"));
                }, true);
            }

            function applyGranted(ids) {
                checkedSet = {};
                (ids || []).forEach(function (id) {
                    id = parseInt(id, 10);
                    if (id > 0) checkedSet[id] = true;
                });
                ready = true;
                syncCheckboxes();
            }

            function collect() {
                if (!ready) return null;
                return Object.keys(checkedSet)
                    .map(function (k) { return parseInt(k, 10); })
                    .filter(function (k) { return k > 0 && checkedSet[k]; })
                    .join(",");
            }

            function paintCell(el, key, value) {
                if (!el) return;
                let box = el.querySelector("input." + checkClass);
                if (!box) {
                    const wrap = document.createElement("label");
                    wrap.className = cellClass;
                    box = document.createElement("input");
                    box.type = "checkbox";
                    box.className = checkClass;
                    box.setAttribute("data-key", key);
                    const name = document.createElement("span");
                    name.className = nameClass;
                    name.textContent = value || "";
                    wrap.appendChild(box);
                    wrap.appendChild(name);
                    el.appendChild(wrap);
                }
                fillCheckbox(box, key);
            }

            function init(data) {
                data = data || [];
                ready = false;
                injectCheckStyle();
                bindCheckClicks();
                indexTree(data);
                if ($el.data("dxTreeList")) $el.dxTreeList("dispose");
                tree = $el.dxTreeList({
                    dataSource: data,
                    keyExpr: "id",
                    parentIdExpr: "parentId",
                    rootValue: 0,
                    autoExpandAll: false,
                    expandedRowKeys: expandedKeysFrom(data),
                    width: "100%",
                    height: "100%",
                    showBorders: true,
                    showRowLines: true,
                    showColumnLines: false,
                    showTreeLines: false,
                    selection: { mode: "none" },
                    columns: [{
                        dataField: "name",
                        caption: caption,
                        cellTemplate: function (container, cellOptions) {
                            const wrap = $("<label class='" + cellClass + "'>");
                            const box = $("<input type='checkbox' class='" + checkClass + "'>").attr("data-key", cellOptions.key);
                            fillCheckbox(box[0], cellOptions.key);
                            wrap.append(box);
                            wrap.append($("<span class='" + nameClass + "'>").text(cellOptions.value || ""));
                            wrap.appendTo(container);
                        }
                    }],
                    scrolling: { mode: "standard", useNative: true, showScrollbar: "always" },
                    paging: { enabled: false },
                    onRowPrepared: function (e) {
                        if (e.rowType === "data" && e.node && e.node.hasChildren)
                            e.rowElement.addClass("smc-parent-node");
                    },
                    onCellPrepared: function (e) {
                        if (e.rowType !== "data" || !e.column || e.column.dataField !== "name") return;
                        const el = e.cellElement && e.cellElement.get ? e.cellElement.get(0) : e.cellElement;
                        paintCell(el, e.key, e.value);
                    },
                    onRowExpanded: function () { setTimeout(syncCheckboxes, 0); },
                    onRowCollapsed: function () { setTimeout(syncCheckboxes, 0); },
                    onContentReady: function () { syncCheckboxes(); }
                }).dxTreeList("instance");
            }

            function catalogSig(data) {
                return JSON.stringify(data.map(function (r) { return [r.id, r.parentId, r.name]; }));
            }

            function ensure(data, key) {
                data = data || [];
                const sig = (key || "") + "@" + catalogSig(data);
                if (tree && boundSig === sig) {
                    indexTree(data);
                    return;
                }
                boundSig = sig;
                init(data);
            }

            async function load(ownerId, isDataRight, isUser) {
                const version = ++loadVersion;
                ready = false;
                checkedSet = {};
                syncCheckboxes();
                if (!ownerId) return;

                try {
                    const nodes = await $.getJSON("/UserMapping/RightTree", { ownerId, isDataRight, isUser });
                    if (version !== loadVersion) return;
                    if (!Array.isArray(nodes)) throw new Error(nodes?.error || "Unable to load rights.");
                    ensure(nodes, isDataRight);
                    applyGranted(nodes.filter(node => node.isLeaf && node.granted).map(node => node.id));
                } catch (error) {
                    if (version === loadVersion)
                        throw new Error(error.responseJSON?.message || error.message || "Unable to load rights.");
                }
            }

            return {
                load: load,
                collect: collect,
                isReady: function () { return ready; },
                updateDimensions: function () {
                    if (tree) {
                        tree.option("height", $el.height());
                        tree.updateDimensions();
                    }
                },
                dispose: function () {
                    loadVersion++;
                    if ($el.data("dxTreeList")) $el.dxTreeList("dispose");
                    $el.empty();
                    tree = null;
                    checkedSet = {};
                    childrenByParent = {};
                    boundSig = "";
                    ready = false;
                }
            };
        }
    };
})(window, jQuery);
