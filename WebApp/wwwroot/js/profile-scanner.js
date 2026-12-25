
(function (global) {
  "use strict";

  var SDK_URL = document.currentScript.dataset.sdkUrl;
  var SCAN_ENDPOINT = document.currentScript.dataset.websocketUrl || "";
  var sdkPromise = null;
  var activeScan = null;
  var generation = 0;

  function loadSdk() {
    if (typeof WebFxScan !== "undefined") return Promise.resolve();
    if (sdkPromise) return sdkPromise;
    sdkPromise = new Promise(function (resolve, reject) {
      var script = document.createElement("script");
      script.src = SDK_URL;
      script.onload = function () { resolve(); };
      script.onerror = function () {
        script.remove();
        sdkPromise = null;
        reject(new Error("Cannot load scanner SDK. Please reload this page."));
      };
      document.head.appendChild(script);
    });
    return sdkPromise;
  }


  var SCAN_PROFILE = {
    recognizeType: "passport",
    source: "Flatbed",
    mode: "color",
    resolution: 300
  };

  var FIELD_ALIASES = {
    fullName: ["fullname", "name", "hoten", "hovaten"],
    firstName: ["givenname", "firstname", "givennames"],
    lastName: ["familyname", "lastname", "surname"],
    dateOfBirth: ["birthday", "dateofbirth", "dob", "ngaysinh", "birthdate"],
    address: ["address", "permanentaddress", "placeofresidence", "residence", "noithuongtru", "diachi", "noicutru"],
    idNumber: ["personalno", "documentnumber", "documentno", "idnumber", "id", "identitycardno", "cccdno", "citizenid", "personalid", "no"],
    passportNo: ["documentno", "documentnumber", "passportno", "passportnumber", "no"],
    nationality: ["nationality", "citizenship", "nationalitycode", "quoctich"],
    expiryDate: ["dateofexpiry", "validuntil", "expirydate", "cardexpirydate", "expiry"]
  };

  function normalizeKey(key) {
    return String(key).toLowerCase().replace(/[^a-z0-9]/g, "");
  }

  function flatten(obj, out) {
    out = out || {};
    if (obj === null || typeof obj !== "object") {
      return out;
    }
    Object.keys(obj).forEach(function (key) {
      var value = obj[key];
      if (value !== null && typeof value === "object" && !Array.isArray(value)) {
        flatten(value, out);
      } else if (!Array.isArray(value) && value !== null && value !== undefined) {
        out[normalizeKey(key)] = value;
      }
    });
    return out;
  }

  function pickField(flatData, aliases) {
    for (var i = 0; i < aliases.length; i++) {
      var normalized = normalizeKey(aliases[i]);
      if (Object.prototype.hasOwnProperty.call(flatData, normalized) && flatData[normalized] !== "") {
        return String(flatData[normalized]);
      }
    }
    return "";
  }
  function normalizeDate(value) {
    var text = String(value || "").trim();
    var year, month, day;
    var match = /^(\d{4})[\/-](\d{1,2})[\/-](\d{1,2})(?:T.*)?$/.exec(text);
    if (match) {
      year = +match[1]; month = +match[2]; day = +match[3];
    } else if ((match = /^(\d{1,2})[\/.-](\d{1,2})[\/.-](\d{4})$/.exec(text))) {
      year = +match[3]; month = +match[2]; day = +match[1];
    } else if (/^\d{8}$/.test(text)) {
      if (+text.slice(0, 4) >= 1900 && +text.slice(0, 4) <= new Date().getFullYear() && +text.slice(4, 6) >= 1 && +text.slice(4, 6) <= 12 && +text.slice(6, 8) >= 1 && +text.slice(6, 8) <= 31) {
        year = +text.slice(0, 4); month = +text.slice(4, 6); day = +text.slice(6, 8);
      } else {
        year = +text.slice(4, 8); month = +text.slice(2, 4); day = +text.slice(0, 2);
      }
    } else if (/^\d{6}$/.test(text)) {
      var shortYear = +text.slice(0, 2);
      year = shortYear + (shortYear <= new Date().getFullYear() % 100 ? 2000 : 1900);
      month = +text.slice(2, 4); day = +text.slice(4, 6);
    } else {
      return "";
    }
    var date = new Date(year, month - 1, day);
    if (year < 1900 || date > new Date() || date.getFullYear() !== year || date.getMonth() !== month - 1 || date.getDate() !== day) return "";
    return year + "-" + String(month).padStart(2, "0") + "-" + String(day).padStart(2, "0");
  }


  function classifyDocumentType(flat, fields) {
    var type = String(flat.documenttype || flat.doctype || flat.type || "").trim().toLowerCase();
    if (/passport|^p(?:<|$)/.test(type)) return "passport";
    if (/identity|idcard|citizen|^i(?:<|$)/.test(type)) return "idcard";
    var docNo = fields.passportNo || fields.idNumber || "";
    return /^(?:\d{9}|\d{12})$/.test(docNo) ? "idcard" : (docNo ? "passport" : "unknown");
  }

  function extractFields(ocrText) {
    if (typeof ocrText === "string") {
      try { ocrText = JSON.parse(ocrText); } catch (_) { throw new Error("The scanner returned unreadable OCR data. Please scan again."); }
    }
    var flat = flatten(ocrText);
    var fields = {};
    Object.keys(FIELD_ALIASES).forEach(function (field) {
      fields[field] = pickField(flat, FIELD_ALIASES[field]);
    });

    if (!fields.fullName && (fields.lastName || fields.firstName)) {
      fields.fullName = [fields.lastName, fields.firstName].filter(Boolean).join(" ").trim();
    }

    fields.documentType = classifyDocumentType(flat, fields);

    fields.dateOfBirth = normalizeDate(fields.dateOfBirth);
    fields.expiryDate = normalizeDate(fields.expiryDate);
    return fields;
  }

  var state = {
    scanner: null,
    deviceName: null,
    readyPromise: null
  };

  function ensureReady() {
    if (state.readyPromise) {
      return state.readyPromise;
    }

    var endpoint;
    try { endpoint = new URL(SCAN_ENDPOINT); } catch (_) { return Promise.reject(new Error("Configure ProfileScanner:WebSocketUrl in the PMS settings.")); }
    if (!["ws:", "wss:"].includes(endpoint.protocol) || endpoint.username || endpoint.password) return Promise.reject(new Error("The configured scanner endpoint must use WS or WSS without credentials."));
    var scanner = new WebFxScan({ mode: "prod" });
    state.scanner = scanner;

    state.readyPromise = scanner.connect({
      webSocketUrl: endpoint.href,
      errorCallback: function (e) { console.warn("[ProfileScanner] connection error", e); },
      closeCallback: function (e) {
        console.warn("[ProfileScanner] connection closed", e);
        if (state.scanner === scanner) state.readyPromise = null;
      },
      eventCallback: function () {},
      ipExceptionCallback: function (data) { console.warn("[ProfileScanner] exception", data); }
    })
      .then(function () { return scanner.init(); })
      .then(function () { return scanner.getDeviceList(); })
      .then(function (res) {
        var options = (res.data && res.data.options) || [];
        if (!options.length) {
          return Promise.reject({ error: "NO_DEVICE", message: "No scanner detected." });
        }
        state.deviceName = options[0].deviceName;
        return state.deviceName;
      })
      .catch(function (err) {
        state.readyPromise = null;
        return Promise.reject(err);
      });

    return state.readyPromise;
  }

  function performScan() {
    return ensureReady().then(function (deviceName) {
      var scanParam = { deviceName: deviceName };
      Object.keys(SCAN_PROFILE).forEach(function (key) { scanParam[key] = SCAN_PROFILE[key]; });

      return state.scanner.setScanner(scanParam).then(function () {
        return state.scanner.scan();
      });
    }).then(function (res) {
      var pages = (res && res.data) || [];
      if (!pages.length) {
        return Promise.reject({ error: "NO_PAGE", message: "No page scanned." });
      }

      var page = pages[0];
      var fields = extractFields(page.ocrText);


      return {
        image: page.base64,
        raw: page.ocrText,
        fields: fields
      };
    });
  }

  function scanDocument() {
    if (activeScan) return activeScan;
    var scanGeneration = generation;
    var timeoutId;
    var scan = loadSdk().then(function () {
      if (scanGeneration !== generation) throw new Error("Scan cancelled.");
      return performScan();
    });
    var timeout = new Promise(function (_, reject) {
      timeoutId = setTimeout(function () { reject(new Error("Scanner timed out. Please check WebFXScan Server and try again.")); }, 90000);
    });
    var operation = Promise.race([scan, timeout]).catch(function (error) {
      if (scanGeneration === generation) reset();
      throw error;
    }).finally(function () {
      clearTimeout(timeoutId);
      if (activeScan === operation) activeScan = null;
    });
    activeScan = operation;
    return operation;
  }

  function reset() {
    generation++;
    activeScan = null;
    if (state.scanner && typeof state.scanner.close === "function") {
      try { Promise.resolve(state.scanner.close()).catch(function () {}); } catch (_) {}
    }
    state.scanner = null;
    state.deviceName = null;
    state.readyPromise = null;
  }

  global.addEventListener("pagehide", reset);

  global.ProfileScanner = {
    scanDocument: scanDocument,
    reset: reset
  };
})(window);
