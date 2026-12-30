// Compiles a dart2wasm-generated main module from `source` which can then
// be instantiated via the `instantiate` method.
//
// `source` needs to be a `Response` object (or promise thereof) e.g. created
// via the `fetch()` JS API.
export async function compileStreaming(source) {
  const builtins = {builtins: ['js-string'], importedStringConstants: ''};
  return new CompiledApp(
      await _compileStreaming(source, builtins), builtins);
}

// Compiles a dart2wasm-generated wasm module from `bytes` which is then
// instantiable via the `instantiate` method.
export async function compile(bytes) {
  const builtins = {builtins: ['js-string'], importedStringConstants: ''};
  return new CompiledApp(await WebAssembly.compile(bytes, builtins), builtins);
}

let _isCompileStreamingSupported;
async function _compileStreaming(source, builtins) {
  _isCompileStreamingSupported ??= WebAssembly.compileStreaming(
    new Response(
      new Uint8Array([0,97,115,109,1,0,0,0,1,4,1,96,0,0,2,23,1,14,119,97,115,109,58,106,115,45,115,116,114,105,110,103,4,99,97,115,116,0,0]),
      {headers: {'Content-Type': 'application/wasm'}},
    ),
    builtins,
  ).then(() => false, (e) => e instanceof WebAssembly.CompileError);
  if (await _isCompileStreamingSupported) {
    return WebAssembly.compileStreaming(source, builtins);
  }
  return WebAssembly.compile(await (await source).arrayBuffer(), builtins);
}

class CompiledApp {
  constructor(module, builtins) {
    this.module = module;
    this.builtins = builtins;
  }

  // The second argument is an options object containing:
  // `loadDeferredModules` is a JS function that takes an array of module names
  //   matching wasm files produced by the dart2wasm compiler. It also takes a
  //   callback that should be invoked for each loaded module with 2 arguments:
  //   (1) the module name, (2) the loaded module in a format supported by
  //   `WebAssembly.compile` or `WebAssembly.compileStreaming`. The callback
  //   returns a Promise that resolves when the module is instantiated.
  //   loadDeferredModules should return a Promise that resolves when all the
  //   modules have been loaded and the callback promises have resolved.
  // `loadDeferredId` is a JS function that takes load ID produced by the
  //   compiler when the `use-load-ids` option is passed. Each load ID maps to
  //   one or more wasm files as specified in the emitted JSON file. It also
  //   takes a callback that should be invoked for each loaded module with 2
  //   arguments: (1) the module name, (2) the loaded module in a format
  //   supported by `WebAssembly.compile` or `WebAssembly.compileStreaming`.
  //   The callback returns a Promise that resolves when the module is
  //   instantiated.
  //   loadDeferredId should return a Promise that resolves when all the
  //   modules have been loaded and the callback promises have resolved.
  async instantiate(additionalImports, {loadDeferredModules, loadDeferredId} = {}) {
    let dartInstance;

    // Prints to the console
    function printToConsole(value) {
      if (typeof dartPrint == "function") {
        dartPrint(value);
        return;
      }
      if (typeof console == "object" && typeof console.log != "undefined") {
        console.log(value);
        return;
      }
      if (typeof print == "function") {
        print(value);
        return;
      }

      throw "Unable to print message: " + value;
    }

    // A special symbol attached to functions that wrap Dart functions.
    const jsWrappedDartFunctionSymbol = Symbol("JSWrappedDartFunction");

    function finalizeWrapper(dartFunction, wrapped) {
      wrapped.dartFunction = dartFunction;
      wrapped[jsWrappedDartFunctionSymbol] = true;
      return wrapped;
    }

    // Imports
    const dart2wasm = {
            AB: () => globalThis.Math,
      AC: Function.prototype.call.bind(DataView.prototype.setInt32),
      AD: x0 => x0.visualViewport,
      AE: (x0,x1) => x0.getComputedStyle(x1),
      AF: x0 => x0.right,
      AG: (x0,x1) => x0.go(x1),
      AH: (x0,x1) => x0.dispatchEvent(x1),
      AI: (ms, c) =>
      setInterval(() => dartInstance.exports.$invokeCallback(c), ms),
      AJ: () => ({}),
      AK: (x0,x1) => x0.sqlite3_extended_errcode(x1),
      AL: (x0,x1,x2) => x0.setBigInt64(x1,x2),
      AM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      AN: (x0,x1) => ({name: x0,length: x1}),
      AO: x0 => x0.tracks,
      AP: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      AQ: (x0,x1) => x0.removeItem(x1),
      B: s => printToConsole(s),
      BB: (x0,x1,x2,x3) => x0.addEventListener(x1,x2,x3),
      BC: Function.prototype.call.bind(DataView.prototype.setUint32),
      BD: x0 => x0.devicePixelRatio,
      BE: x0 => x0.documentElement,
      BF: x0 => x0.clientY,
      BG: x0 => x0.hash,
      BH: (x0,x1) => x0.createEvent(x1),
      BI: () => Date.now(),
      BJ: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      BK: (x0,x1) => x0.sqlite3_step(x1),
      BL: x0 => new Worker(x0),
      BM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      BN: (x0,x1) => x0.update(x1),
      BO: x0 => x0.tee(),
      BP: x0 => ({xhrSetup: x0}),
      BQ: x0 => x0.localStorage,
      C: Function.prototype.call.bind(Number.prototype.toString),
      CB: b => !!b,
      CC: Function.prototype.call.bind(DataView.prototype.setInt16),
      CD: x0 => x0.height,
      CE: x0 => x0.computedStyleMap(),
      CF: x0 => x0.clientX,
      CG: x0 => x0.location,
      CH: (x0,x1,x2,x3) => x0.initEvent(x1,x2,x3),
      CI: (x0,x1,x2) => x0.insertBefore(x1,x2),
      CJ: (x0,x1,x2,x3) => x0.request(x1,x2,x3),
      CK: (x0,x1,x2,x3,x4) => x0.dart_sqlite3_bind_blob(x1,x2,x3,x4),
      CL: (x0,x1,x2) => new DataView(x0,x1,x2),
      CM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      CN: x0 => x0.name,
      CO: x0 => x0.getReader(),
      CP: x0 => new Hls(x0),
      CQ: x0 => x0.sessionStorage,
      D: Function.prototype.call.bind(BigInt.prototype.toString),
      DB: () => globalThis.document,
      DC: Function.prototype.call.bind(DataView.prototype.setUint16),
      DD: x0 => x0.width,
      DE: (x0,x1) => x0.get(x1),
      DF: x0 => x0.changedTouches,
      DG: x0 => x0.search,
      DH: x0 => x0.readText(),
      DI: x0 => x0.id,
      DJ: x0 => x0.name,
      DK: (x0,x1) => x0.dart_sqlite3_malloc(x1),
      DL: () => globalThis.Uint8Array,
      DM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      DN: x0 => globalThis.IDBKeyRange.only(x0),
      DO: x0 => x0.length,
      DP: (x0,x1) => x0.attachMedia(x1),
      DQ: (x0,x1) => x0.getItem(x1),
      E: (exn) => {
        let stackString = exn.toString();
        let frames = stackString.split('\n');
        let drop = 4;
        if (frames[0].startsWith('Error')) {
            drop += 1;
        }
        return frames.slice(drop).join('\n');
      },
      EB: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      EC: Function.prototype.call.bind(DataView.prototype.setUint8),
      ED: x0 => x0.screen,
      EE: (o, p) => p in o,
      EF: x0 => x0.key,
      EG: x0 => x0.pathname,
      EH: x0 => x0.clipboard,
      EI: x0 => x0.offsetHeight,
      EJ: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      EK: (x0,x1,x2,x3,x4) => x0.dart_sqlite3_bind_text(x1,x2,x3,x4),
      EL: x0 => x0.communicationBuffer,
      EM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      EN: (x0,x1,x2) => x0.put(x1,x2),
      EO: x0 => x0.value,
      EP: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      EQ: (x0,x1,x2,x3) => x0.decrypt(x1,x2,x3),
      F: () => new Error().stack,
      FB: (x0,x1) => x0.focus(x1),
      FC: Function.prototype.call.bind(DataView.prototype.setInt8),
      FD: o => {
        if (o === null || o === undefined) return 0;
        if (typeof(o) === 'string') return 1;
        return 2;
      },
      FE: (x0,x1) => { x0.textContent = x1 },
      FF: x0 => x0.identifier,
      FG: (x0,x1) => x0.querySelectorAll(x1),
      FH: (x0,x1) => x0.writeText(x1),
      FI: x0 => x0.offsetWidth,
      FJ: (o, p, v) => o[p] = v,
      FK: (x0,x1,x2,x3) => x0.sqlite3_bind_double(x1,x2,x3),
      FL: () => globalThis.Int32Array,
      FM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      FN: (x0,x1) => x0.getKey(x1),
      FO: x0 => x0.done,
      FP: (x0,x1,x2) => x0.on(x1,x2),
      FQ: x0 => x0.subtle,
      G: s => JSON.stringify(s),
      GB: () => ({}),
      GC: Function.prototype.call.bind(DataView.prototype.getInt8),
      GD: x0 => x0.tabIndex,
      GE: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      GF: x0 => x0.touches,
      GG: (x0,x1) => x0.requestAnimationFrame(x1),
      GH: x0 => x0.unlock(),
      GI: x0 => x0.stopPropagation(),
      GJ: (o,s,v) => o[s] = v,
      GK: (x0,x1,x2,x3) => x0.sqlite3_bind_int64(x1,x2,x3),
      GL: x0 => x0.byteLength,
      GM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      GN: (x0,x1) => x0.delete(x1),
      GO: x0 => x0.read(),
      GP: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      GQ: x0 => x0.crypto,
      H: Function.prototype.call.bind(Number.prototype.toString),
      HB: (o, p, v) => o[p] = v,
      HC: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Int8Array) return 1;
        return 2;
      },
      HD: (x0,x1) => x0.contains(x1),
      HE: x0 => x0.matches,
      HF: x0 => x0.pressure,
      HG: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      HH: (x0,x1) => x0.lock(x1),
      HI: x0 => x0.disabled,
      HJ: () => Symbol("jsBoxedDartObjectProperty"),
      HK: x0 => globalThis.BigInt(x0),
      HL: x0 => x0.synchronizationBuffer,
      HM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2) { return wasmFunction(f,arguments.length,x0,x1,x2) }),
      HN: (x0,x1) => x0.put(x1),
      HO: x0 => x0.cancel(),
      HP: x0 => x0.message,
      HQ: x0 => x0.isSecureContext,
      I: Function.prototype.call.bind(String.prototype.indexOf),
      IB: () => [],
      IC: (o, start, length) => new Float64Array(o.buffer, o.byteOffset + start, length),
      ID: x0 => x0.activeElement,
      IE: (x0,x1) => x0.matchMedia(x1),
      IF: x0 => x0.tiltY,
      IG: x0 => x0.now(),
      IH: x0 => x0.orientation,
      II: (x0,x1) => { x0.min = x1 },
      IJ: (x0,x1) => x0.call(x1),
      IK: (o, a) => o + a,
      IL: (x0,x1,x2) => x0.postMessage(x1,x2),
      IM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      IN: (x0,x1,x2) => x0.postMessage(x1,x2),
      IO: x0 => x0.body,
      IP: x0 => x0.code,
      IQ: (x0,x1,x2,x3,x4,x5,x6,x7) => x0.unwrapKey(x1,x2,x3,x4,x5,x6,x7),
      J: (s, p, i) => s.lastIndexOf(p, i),
      JB: (a, i) => a.push(i),
      JC: (o, start, length) => new Float32Array(o.buffer, o.byteOffset + start, length),
      JD: x0 => x0.parentNode,
      JE: x0 => x0.matches,
      JF: x0 => x0.tiltX,
      JG: x0 => x0.performance,
      JH: (x0,x1) => x0.querySelector(x1),
      JI: (x0,x1) => { x0.max = x1 },
      JJ: x0 => x0.abort(),
      JK: (o, a) => o * a,
      JL: x0 => new SharedArrayBuffer(x0),
      JM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      JN: x0 => x0.randomUUID(),
      JO: () => globalThis.window.ImageDecoder,
      JP: x0 => x0.error,
      JQ: (x0,x1,x2,x3,x4,x5) => x0.importKey(x1,x2,x3,x4,x5),
      K: o => o,
      KB: x0 => new Int8Array(x0),
      KC: (o, start, length) => new Uint32Array(o.buffer, o.byteOffset + start, length),
      KD: x0 => x0.tagName,
      KE: o => typeof o === 'function' && o[jsWrappedDartFunctionSymbol] === true,
      KF: x0 => x0.pointerType,
      KG: (d, digits) => d.toFixed(digits),
      KH: (x0,x1) => { x0.title = x1 },
      KI: (x0,x1) => { x0.disabled = x1 },
      KJ: x0 => x0.locks,
      KK: (x0,x1,x2) => x0.sqlite3_bind_null(x1,x2),
      KL: (x0,x1,x2,x3) => ({clientVersion: x0,root: x1,synchronizationBuffer: x2,communicationBuffer: x3}),
      KM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      KN: () => globalThis.crypto,
      KO: (x0,x1) => x0.get(x1),
      KP: (x0,x1) => x0.start(x1),
      KQ: (x0,x1,x2,x3) => x0.generateKey(x1,x2,x3),
      L: o => {
        if (o === undefined || o === null) return 0;
        if (typeof o === 'number') return 1;
        return 2;
      },
      LB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmI8ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      LC: (o, start, length) => new Int32Array(o.buffer, o.byteOffset + start, length),
      LD: x0 => x0.target,
      LE: f => f.dartFunction,
      LF: x0 => x0.pointerId,
      LG: x0 => x0.maxHeight,
      LH: (x0,x1) => x0.vibrate(x1),
      LI: (x0,x1) => { x0.scrollLeft = x1 },
      LJ: () => globalThis.navigator,
      LK: (x0,x1) => x0.sqlite3_bind_parameter_count(x1),
      LL: x0 => x0.close(),
      LM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3,x4) { return wasmFunction(f,arguments.length,x0,x1,x2,x3,x4) }),
      LN: x0 => x0.port2,
      LO: x0 => x0.headers,
      LP: (x0,x1) => x0.end(x1),
      LQ: (x0,x1,x2,x3,x4) => x0.wrapKey(x1,x2,x3,x4),
      M: x0 => x0.index,
      MB: x0 => new Uint8Array(x0),
      MC: (o, start, length) => new Uint16Array(o.buffer, o.byteOffset + start, length),
      MD: x0 => x0.clientY,
      ME: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      MF: x0 => x0.getCoalescedEvents(),
      MG: x0 => x0.maxWidth,
      MH: x0 => x0.arrayBuffer(),
      MI: (x0,x1) => { x0.spellcheck = x1 },
      MJ: (o, p) => p in o,
      MK: (x0,x1) => x0.sqlite3_stmt_isexplain(x1),
      ML: x0 => x0.getSize(),
      MM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      MN: x0 => x0.terminate(),
      MO: (x0,x1,x2,x3,x4,x5) => ({method: x0,headers: x1,body: x2,credentials: x3,redirect: x4,signal: x5}),
      MP: x0 => x0.length,
      MQ: (x0,x1,x2) => x0.exportKey(x1,x2),
      N: o => String(o),
      NB: x0 => new Uint8ClampedArray(x0),
      NC: (o, start, length) => new Int16Array(o.buffer, o.byteOffset + start, length),
      ND: x0 => x0.clientX,
      NE: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      NF: s => s.trimLeft(),
      NG: x0 => x0.minHeight,
      NH: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof ArrayBuffer) return 1;
        if (globalThis.SharedArrayBuffer !== undefined &&
            o instanceof SharedArrayBuffer) {
          return 2;
        }
        return 3;
      },
      NI: (x0,x1) => { x0.disabled = x1 },
      NJ: x0 => x0.groups,
      NK: (x0,x1) => x0.dart_sqlite3_free(x1),
      NL: (x0,x1) => x0.truncate(x1),
      NM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      NN: (x0,x1) => new SharedWorker(x0,x1),
      NO: (x0,x1) => globalThis.fetch(x0,x1),
      NP: x0 => x0.buffered,
      NQ: (x0,x1,x2) => x0.setItem(x1,x2),
      O: o => o === undefined,
      OB: x0 => new Int16Array(x0),
      OC: (o, start, length) => new Uint8ClampedArray(o.buffer, o.byteOffset + start, length),
      OD: (x0,x1,x2) => x0.addEventListener(x1,x2),
      OE: (p, s, f) => p.then(s, (e) => f(e, e === undefined)),
      OF: s => s.toUpperCase(),
      OG: x0 => x0.minWidth,
      OH: x0 => x0.status,
      OI: (a, i) => a.splice(i, 1),
      OJ: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      OK: (x0,x1,x2,x3,x4,x5,x6) => x0.sqlite3_prepare_v3(x1,x2,x3,x4,x5,x6),
      OL: x0 => ({at: x0}),
      OM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      ON: x0 => x0.start(),
      OO: (x0,x1) => x0.get(x1),
      OP: x0 => x0.videoWidth,
      OQ: (x0,x1) => x0.getRandomValues(x1),
      P: (x0,x1) => x0.exec(x1),
      PB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmI16ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      PC: (o, start, length) => new Uint8Array(o.buffer, o.byteOffset + start, length),
      PD: (x0,x1,x2) => x0.setAttribute(x1,x2),
      PE: (o, i) => o[i],
      PF: x0 => x0.pop(),
      PG: (x0,x1) => x0.removeProperty(x1),
      PH: (x0,x1) => x0.fetch(x1),
      PI: a => a.pop(),
      PJ: (x0,x1) => x0.postMessage(x1),
      PK: (x0,x1,x2,x3,x4,x5) => x0.sqlite3_exec(x1,x2,x3,x4,x5),
      PL: x0 => x0.flush(),
      PM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      PN: x0 => x0.port,
      PO: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2) { return wasmFunction(f,arguments.length,x0,x1,x2) }),
      PP: x0 => x0.videoHeight,
      PQ: (x0,x1,x2,x3) => x0.encrypt(x1,x2,x3),
      Q: (x0,x1) => { x0.lastIndex = x1 },
      QB: x0 => new Uint16Array(x0),
      QC: (o, start, length) => new Int8Array(o.buffer, o.byteOffset + start, length),
      QD: (x0,x1) => x0.closest(x1),
      QE: o => o.length,
      QF: x0 => x0.flags,
      QG: (x0,x1) => x0.add(x1),
      QH: x0 => x0.content,
      QI: x0 => new WeakRef(x0),
      QJ: x0 => x0.close(),
      QK: (x0,x1,x2) => x0.sqlite3_column_name(x1,x2),
      QL: (x0,x1) => x0.write(x1),
      QM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      QN: x0 => x0.close(),
      QO: (x0,x1) => x0.forEach(x1),
      QP: x0 => x0.duration,
      QQ: x0 => x0.extraAssets,
      R: o => o,
      RB: x0 => new Int32Array(x0),
      RC: (x0,x1) => x0.querySelector(x1),
      RD: (ms, c) =>
      setTimeout(() => dartInstance.exports.$invokeCallback(c),ms),
      RE: o => {
        if (o === undefined) return 1;
        var type = typeof o;
        if (type === 'boolean') return 2;
        if (type === 'number') return 3;
        if (type === 'string') return 4;
        if (o instanceof Array) return 5;
        if (ArrayBuffer.isView(o)) {
          if (o instanceof Int8Array) return 6;
          if (o instanceof Uint8Array) return 7;
          if (o instanceof Uint8ClampedArray) return 8;
          if (o instanceof Int16Array) return 9;
          if (o instanceof Uint16Array) return 10;
          if (o instanceof Int32Array) return 11;
          if (o instanceof Uint32Array) return 12;
          if (o instanceof Float32Array) return 13;
          if (o instanceof Float64Array) return 14;
          if (o instanceof DataView) return 15;
        }
        if (o instanceof ArrayBuffer) return 16;
        // Feature check for `SharedArrayBuffer` before doing a type-check.
        if (globalThis.SharedArrayBuffer !== undefined &&
            o instanceof SharedArrayBuffer) {
            return 17;
        }
        if (o instanceof Promise) return 18;
        return 19;
      },
      RF: (a, s) => a.join(s),
      RG: x0 => x0.data,
      RH: x0 => x0.document,
      RI: () => globalThis.WeakRef,
      RJ: (x0,x1) => ({i: x0,p: x1}),
      RK: (x0,x1,x2) => x0.sqlite3_column_blob(x1,x2),
      RL: (x0,x1,x2) => x0.write(x1,x2),
      RM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      RN: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      RO: x0 => x0.statusText,
      RP: (x0,x1) => { x0.src = x1 },
      RQ: x0 => x0.fontManifest,
      S: (s, m) => {
        try {
          return new RegExp(s, m);
        } catch (e) {
          return String(e);
        }
      },
      SB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmI32ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      SC: (x0,x1) => x0.item(x1),
      SD: (handle) => clearTimeout(handle),
      SE: x0 => x0.language,
      SF: (x0,x1) => x0.error(x1),
      SG: (x0,x1) => x0.removeAttribute(x1),
      SH: () => typeof dartUseDateNowForTicks !== "undefined",
      SI: () => new XMLHttpRequest(),
      SJ: () => new Array(),
      SK: (x0,x1,x2) => x0.sqlite3_column_bytes(x1,x2),
      SL: x0 => x0.createSyncAccessHandle(),
      SM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3,x4) { return wasmFunction(f,arguments.length,x0,x1,x2,x3,x4) }),
      SN: (x0,x1,x2) => x0.removeEventListener(x1,x2),
      SO: x0 => x0.url,
      SP: (x0,x1) => x0.loadSource(x1),
      SQ: x0 => x0.assetManifest,
      T: o => o instanceof RegExp,
      TB: x0 => new Uint32Array(x0),
      TC: x0 => x0.length,
      TD: x0 => x0.maxTouchPoints,
      TE: (x0,x1,x2,x3) => x0.register(x1,x2,x3),
      TF: () => globalThis.console,
      TG: (x0,x1) => { x0.value = x1 },
      TH: () => Date.now(),
      TI: (x0,x1,x2) => x0.open(x1,x2),
      TJ: (x0,x1) => ({c: x0,r: x1}),
      TK: (x0,x1,x2) => x0.sqlite3_column_text(x1,x2),
      TL: x0 => ({create: x0}),
      TM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      TN: x0 => x0.fullscreenEnabled,
      TO: x0 => x0.status,
      TP: () => globalThis.Hls.isSupported(),
      TQ: x0 => x0.buildConfig,
      U: (string, times) => string.repeat(times),
      UB: x0 => new Float32Array(x0),
      UC: (x0,x1) => x0.querySelectorAll(x1),
      UD: x0 => x0.platform,
      UE: () => globalThis.window.FinalizationRegistry,
      UF: s => s.trimRight(),
      UG: (x0,x1) => { x0.value = x1 },
      UH: () => 1000 * performance.now(),
      UI: (x0,x1) => x0.send(x1),
      UJ: (x0,x1) => { x0.onmessage = x1 },
      UK: (x0,x1,x2) => x0.sqlite3_column_double(x1,x2),
      UL: (x0,x1,x2) => x0.getFileHandle(x1,x2),
      UM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      UN: x0 => x0.fullscreenElement,
      UO: x0 => x0.getReader(),
      UP: (x0,x1) => x0.canPlayType(x1),
      UQ: (x0,x1) => new OffscreenCanvas(x0,x1),
      V: o => o,
      VB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmF32ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      VC: (x0,x1) => x0.getAttribute(x1),
      VD: s => new Date(s * 1000).getTimezoneOffset() * 60,
      VE: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      VF: x0 => x0.blur(),
      VG: x0 => x0.value,
      VH: x0 => new Uint8Array(x0),
      VI: x0 => x0.send(),
      VJ: (o, a) => o == a,
      VK: x0 => globalThis.Number(x0),
      VL: x0 => ({create: x0}),
      VM: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2) { return wasmFunction(f,arguments.length,x0,x1,x2) }),
      VN: () => globalThis.document,
      VO: x0 => x0.read(),
      VP: (x0,x1) => { x0.playsInline = x1 },
      VQ: x0 => x0.assetBase,
      W: o => {
        if (o === undefined || o === null) return 0;
        if (typeof o === 'boolean') return 1;
        return 2;
      },
      WB: x0 => new Float64Array(x0),
      WC: x0 => x0.remove(),
      WD: Date.now,
      WE: x0 => new window.FinalizationRegistry(x0),
      WF: x0 => x0.button,
      WG: x0 => x0.selectionDirection,
      WH: (x0,x1,x2) => x0.slice(x1,x2),
      WI: x0 => x0.abort(),
      WJ: (o, t) => typeof o === t,
      WK: x0 => globalThis.Number.isSafeInteger(x0),
      WL: (x0,x1,x2) => x0.getDirectoryHandle(x1,x2),
      WM: (x0,x1) => x0.getBigInt64(x1),
      WN: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      WO: x0 => x0.value,
      WP: (x0,x1) => { x0.controls = x1 },
      WQ: x0 => x0.loader,
      X: x0 => x0.dotAll,
      XB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmF64ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      XC: (x0,x1) => x0.appendChild(x1),
      XD: (x0,x1) => x0.contains(x1),
      XE: (x0,x1) => x0.unregister(x1),
      XF: (x0,x1) => x0.prepend(x1),
      XG: x0 => x0.selectionStart,
      XH: (x0,x1) => x0.decode(x1),
      XI: x0 => x0.upload,
      XJ: x0 => x0.r,
      XK: (o, a) => o % a,
      XL: (x0,x1) => new URL(x0,x1),
      XM: (x0,x1) => x0.getInt32(x1),
      XN: (x0,x1,x2) => x0.addEventListener(x1,x2),
      XO: x0 => x0.done,
      XP: (x0,x1) => { x0.autoplay = x1 },
      XQ: () => globalThis._flutter,
      Y: x0 => x0.unicode,
      YB: x0 => new ArrayBuffer(x0),
      YC: (x0,x1) => x0.append(x1),
      YD: (decoder, codeUnits) => decoder.decode(codeUnits),
      YE: x0 => x0.preventDefault(),
      YF: x0 => x0.parentElement,
      YG: x0 => x0.selectionEnd,
      YH: (x0,x1) => x0.adoptText(x1),
      YI: x0 => x0.readyState,
      YJ: x0 => x0.c,
      YK: (o, a) => o / a,
      YL: x0 => x0.pathname,
      YM: (x0,x1) => x0.read(x1),
      YN: x0 => x0.requestFullscreen(),
      YO: x0 => x0.cancel(),
      YP: (x0,x1) => { x0.width = x1 },
      Z: x0 => x0.ignoreCase,
      ZB: (x0,x1,x2) => new Uint8Array(x0,x1,x2),
      ZC: (x0,x1,x2,x3) => x0.setProperty(x1,x2,x3),
      ZD: () => new TextDecoder("utf-8", {fatal: true}),
      ZE: x0 => x0.parent,
      ZF: x0 => x0.innerHeight,
      ZG: x0 => x0.value,
      ZH: x0 => x0.first(),
      ZI: x0 => x0.responseURL,
      ZJ: x0 => x0.p,
      ZK: (x0,x1,x2) => x0.sqlite3_column_int64(x1,x2),
      ZL: x0 => x0.getDirectory(),
      ZM: (x0,x1,x2) => x0.read(x1,x2),
      ZN: x0 => x0.documentElement,
      ZO: x0 => x0.body,
      ZP: (x0,x1) => { x0.height = x1 },
      a: x0 => x0.multiline,
      aB: (x0,x1,x2) => new DataView(x0,x1,x2),
      aC: x0 => x0.style,
      aD: () => new TextDecoder("utf-8", {fatal: false}),
      aE: x0 => x0.timeStamp,
      aF: x0 => x0.innerWidth,
      aG: x0 => x0.selectionDirection,
      aH: x0 => x0.next(),
      aI: x0 => x0.statusText,
      aJ: x0 => x0.i,
      aK: (x0,x1,x2) => x0.sqlite3_column_type(x1,x2),
      aL: x0 => x0.storage,
      aM: () => globalThis.WebAssembly,
      aN: x0 => x0.exitFullscreen(),
      aO: x0 => x0.headers,
      aP: (x0,x1) => { x0.border = x1 },
      b: (exn) => {
        if (exn instanceof Error) {
          return exn.stack;
        } else {
          return null;
        }
      },
      bB: (o, p) => o[p],
      bC: x0 => x0.debugShowSemanticsNodes,
      bD: (a, i, v) => a[i] = v,
      bE: (x0,x1) => x0.hasAttribute(x1),
      bF: x0 => x0.height,
      bG: x0 => x0.selectionStart,
      bH: x0 => x0.current(),
      bI: x0 => x0.getAllResponseHeaders(),
      bJ: x0 => x0.port1,
      bK: (x0,x1) => x0.sqlite3_column_count(x1),
      bL: () => globalThis.navigator,
      bM: x0 => x0.href,
      bN: x0 => x0.close(),
      bO: x0 => x0.signal,
      bP: x0 => x0.style,
      c: () => globalThis.Promise.resolve(),
      cB: (o) => new DataView(o.buffer, o.byteOffset, o.byteLength),
      cC: (x0,x1) => x0.warn(x1),
      cD: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmI8ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      cE: x0 => x0.type,
      cF: x0 => x0.width,
      cG: x0 => x0.selectionEnd,
      cH: (x0,x1) => new Intl.v8BreakIterator(x0,x1),
      cI: x0 => x0.status,
      cJ: (x0,x1) => x0.getRandomValues(x1),
      cK: (x0,x1) => x0.sqlite3_close_v2(x1),
      cL: (x0,x1) => globalThis.fetch(x0,x1),
      cM: (x0,x1) => x0.openCursor(x1),
      cN: x0 => x0.height,
      cO: (x0,x1) => x0.postMessage(x1),
      cP: (x0,x1) => { x0.id = x1 },
      d: (x0,x1) => x0.then(x1),
      dB: Function.prototype.call.bind(Object.getOwnPropertyDescriptor(DataView.prototype, 'byteLength').get),
      dC: x0 => x0.console,
      dD: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmI16ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      dE: (x0,x1) => x0.getModifierState(x1),
      dF: x0 => x0.clientHeight,
      dG: (x0,x1) => { x0.name = x1 },
      dH: x0 => x0.v8BreakIterator,
      dI: x0 => x0.response,
      dJ: () => globalThis.crypto,
      dK: (x0,x1,x2,x3,x4,x5,x6) => x0.dart_sqlite3_create_function_v2(x1,x2,x3,x4,x5,x6),
      dL: (x0,x1) => x0.sqlite3session_delete(x1),
      dM: x0 => x0.arrayBuffer(),
      dN: x0 => x0.width,
      dO: (x0,x1) => ({kind: x0,table: x1}),
      dP: (x0,x1) => x0.createElement(x1),
      e: (c) =>
      queueMicrotask(() => dartInstance.exports.$invokeCallback(c)),
      eB: o => o.byteOffset,
      eC: () => globalThis.window,
      eD: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmI32ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      eE: x0 => x0.buttons,
      eF: x0 => x0.clientWidth,
      eG: (x0,x1) => { x0.placeholder = x1 },
      eH: () => globalThis.Intl,
      eI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      eJ: l => new DataView(new ArrayBuffer(l)),
      eK: (x0,x1,x2,x3) => x0.sqlite3_result_error(x1,x2,x3),
      eL: (x0,x1,x2,x3) => x0.register(x1,x2,x3),
      eM: () => globalThis.Blob,
      eN: (x0,x1,x2,x3,x4,x5) => x0.createImageBitmap(x1,x2,x3,x4,x5),
      eO: (x0,x1) => x0.sqlite3_last_insert_rowid(x1),
      eP: (x0,x1) => { x0.loop = x1 },
      f: (x0,x1) => x0.didCreateEngineInitializer(x1),
      fB: o => o.buffer,
      fC: (o, c) => o instanceof c,
      fD: (s) => +s,
      fE: x0 => x0.ctrlKey,
      fF: x0 => x0.isConnected,
      fG: (x0,x1) => { x0.autocomplete = x1 },
      fH: (x0,x1) => x0.segment(x1),
      fI: (x0,x1,x2,x3) => x0.addEventListener(x1,x2,x3),
      fJ: (x0,x1,x2) => x0.transaction(x1,x2),
      fK: (x0,x1,x2) => x0.sqlite3_result_subtype(x1,x2),
      fL: (x0,x1) => x0.unregister(x1),
      fM: x0 => x0.value,
      fN: (x0,x1) => x0.createImageBitmap(x1),
      fO: (x0,x1,x2,x3,x4,x5,x6,x7,x8,x9) => x0.drawImage(x1,x2,x3,x4,x5,x6,x7,x8,x9),
      fP: (x0,x1) => { x0.volume = x1 },
      g: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      gB: Function.prototype.call.bind(DataView.prototype.getUint8),
      gC: (x0,x1) => x0[x1],
      gD: s => {
        if (!/^\s*[+-]?(?:Infinity|NaN|(?:\.\d+|\d+(?:\.\d*)?)(?:[eE][+-]?\d+)?)\s*$/.test(s)) {
          return NaN;
        }
        return parseFloat(s);
      },
      gE: x0 => x0.getBoundingClientRect(),
      gF: x0 => x0.head,
      gG: (x0,x1) => { x0.type = x1 },
      gH: x0 => x0.index,
      gI: (x0,x1,x2,x3) => x0.removeEventListener(x1,x2,x3),
      gJ: x0 => x0.close(),
      gK: (x0,x1,x2,x3,x4) => x0.sqlite3_result_blob64(x1,x2,x3,x4),
      gL: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      gM: x0 => x0.key,
      gN: x0 => new Blob(x0),
      gO: (x0,x1) => x0.getContext(x1),
      gP: (x0,x1) => { x0.muted = x1 },
      h: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      hB: (b, o) => new DataView(b, o),
      hC: x0 => x0.length,
      hD: s => s.trim(),
      hE: x0 => x0.y,
      hF: (x0,x1) => { x0.content = x1 },
      hG: (x0,x1) => { x0.name = x1 },
      hH: x0 => x0.next(),
      hI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      hJ: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      hK: (x0,x1,x2,x3,x4) => x0.sqlite3_result_text(x1,x2,x3,x4),
      hL: x0 => new FinalizationRegistry(x0),
      hM: x0 => x0.continue(),
      hN: x0 => x0.close(),
      hO: (x0,x1) => { x0.height = x1 },
      hP: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      i: (x0,x1) => ({initializeEngine: x0,autoStart: x1}),
      iB: (b, o, l) => new DataView(b, o, l),
      iC: (string, token) => string.split(token),
      iD: x0 => x0.classList,
      iE: x0 => x0.x,
      iF: (x0,x1) => { x0.name = x1 },
      iG: (x0,x1) => { x0.placeholder = x1 },
      iH: x0 => x0.value,
      iI: x0 => x0.withCredentials,
      iJ: x0 => x0.commit(),
      iK: (x0,x1,x2) => x0.sqlite3_result_double(x1,x2),
      iL: () => globalThis.FinalizationRegistry,
      iM: x0 => x0.error,
      iN: x0 => x0.naturalHeight,
      iO: (x0,x1) => { x0.width = x1 },
      iP: (x0,x1) => { x0.disableRemotePlayback = x1 },
      j: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      jB: Function.prototype.call.bind(DataView.prototype.getFloat64),
      jC: o => o instanceof Array,
      jD: x0 => x0.relatedTarget,
      jE: x0 => x0.top,
      jF: (x0,x1) => x0.removeChild(x1),
      jG: (x0,x1) => { x0.scrollTop = x1 },
      jH: x0 => x0.done,
      jI: (x0,x1) => { x0.timeout = x1 },
      jJ: x0 => x0.abort(),
      jK: (x0,x1,x2) => x0.sqlite3_result_int64(x1,x2),
      jL: x0 => x0.exports,
      jM: x0 => x0.result,
      jN: x0 => x0.naturalWidth,
      jO: (x0,x1) => x0.transferFromImageBitmap(x1),
      jP: x0 => x0.preventDefault(),
      k: x0 => new Promise(x0),
      kB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Float64Array) return 1;
        return 2;
      },
      kC: (a, i) => a[i],
      kD: x0 => x0.hasFocus(),
      kE: x0 => x0.left,
      kF: x0 => x0.firstChild,
      kG: (x0,x1,x2) => x0.setSelectionRange(x1,x2),
      kH: (o, m, a) => o[m].apply(o, a),
      kI: (x0,x1,x2) => x0.setRequestHeader(x1,x2),
      kJ: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      kK: (x0,x1) => x0.sqlite3_result_null(x1),
      kL: x0 => x0.call(),
      kM: (x0,x1) => globalThis.IDBKeyRange.bound(x0,x1),
      kN: (x0,x1) => { x0.src = x1 },
      kO: x0 => x0.rasterEndMilliseconds,
      kP: (x0,x1) => x0.removeAttribute(x1),
      l: (x0,x1,x2) => x0.call(x1,x2),
      lB: Function.prototype.call.bind(DataView.prototype.setFloat64),
      lC: a => a.length,
      lD: x0 => x0.shiftKey,
      lE: x0 => x0.scrollTop,
      lF: x0 => x0.viewConstraints,
      lG: (x0,x1,x2) => x0.setSelectionRange(x1,x2),
      lH: x0 => x0.iterator,
      lI: (x0,x1) => { x0.withCredentials = x1 },
      lJ: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      lK: (x0,x1) => x0.sqlite3_value_blob(x1),
      lL: x0 => x0.instance,
      lM: x0 => x0.length,
      lN: x0 => x0.displayHeight,
      lO: x0 => x0.rasterStartMilliseconds,
      lP: x0 => x0.nextSibling,
      m: (constructor, args) => {
        const factoryFunction = constructor.bind.apply(
            constructor, [null, ...args]);
        return new factoryFunction();
      },
      mB: (t, s) => t.set(s),
      mC: (x0,x1) => x0.test(x1),
      mD: x0 => x0.body,
      mE: x0 => x0.offsetTop,
      mF: x0 => x0.hostElement,
      mG: s => {
        if (/[[\]{}()*+?.\\^$|]/.test(s)) {
            s = s.replace(/[[\]{}()*+?.\\^$|]/g, '\\$&');
        }
        return s;
      },
      mH: () => globalThis.Symbol,
      mI: (x0,x1) => { x0.responseType = x1 },
      mJ: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      mK: (x0,x1) => x0.sqlite3_value_bytes(x1),
      mL: (x0,x1,x2) => x0.instantiateStreaming(x1,x2),
      mM: (x0,x1) => x0.get(x1),
      mN: x0 => x0.displayWidth,
      mO: x0 => x0.imageBitmaps,
      mP: (x0,x1) => x0.debug(x1),
      n: x0 => new Array(x0),
      nB: Function.prototype.call.bind(DataView.prototype.setFloat32),
      nC: x0 => x0.userAgent,
      nD: x0 => x0.visibilityState,
      nE: x0 => x0.scrollLeft,
      nF: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      nG: x0 => x0.keyCode,
      nH: (x0,x1) => new Intl.Segmenter(x0,x1),
      nI: (o, offsetInBytes, lengthInBytes) => {
        var dst = new ArrayBuffer(lengthInBytes);
        new Uint8Array(dst).set(new Uint8Array(o, offsetInBytes, lengthInBytes));
        return new DataView(dst);
      },
      nJ: (x0,x1) => { x0.onerror = x1 },
      nK: (x0,x1) => x0.sqlite3_value_text(x1),
      nL: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      nM: (x0,x1) => x0.index(x1),
      nN: x0 => x0.duration,
      nO: x0 => x0.canvasKitMaximumSurfaces,
      nP: (x0,x1) => { x0.currentTime = x1 },
      o: o => [o],
      oB: Function.prototype.call.bind(DataView.prototype.getFloat32),
      oC: x0 => x0.navigator,
      oD: (x0,x1,x2) => x0.removeEventListener(x1,x2),
      oE: x0 => x0.offsetLeft,
      oF: x0 => ({runApp: x0}),
      oG: (x0,x1) => x0.scrollIntoView(x1),
      oH: x0 => x0.Segmenter,
      oI: (a, s, e) => a.slice(s, e),
      oJ: x0 => new DOMException(x0),
      oK: (x0,x1) => x0.sqlite3_value_double(x1),
      oL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      oM: x0 => x0.openKeyCursor(),
      oN: (x0,x1) => ({frameIndex: x0,completeFramesOnly: x1}),
      oO: x0 => x0.baseURI,
      oP: x0 => x0.currentTime,
      p: (o0, o1) => [o0, o1],
      pB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Float32Array) return 1;
        return 2;
      },
      pC: Function.prototype.call.bind(String.prototype.toLowerCase),
      pD: x0 => x0.disconnect(),
      pE: x0 => x0.offsetParent,
      pF: Function.prototype.call.bind(DataView.prototype.setBigInt64),
      pG: x0 => x0.multiViewEnabled,
      pH: x0 => x0.buffer,
      pI: x0 => x0.deref(),
      pJ: x0 => x0.error,
      pK: (x0,x1) => x0.sqlite3_value_int64(x1),
      pL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3,x4) { return wasmFunction(f,arguments.length,x0,x1,x2,x3,x4) }),
      pM: x0 => x0.primaryKey,
      pN: (x0,x1) => x0.decode(x1),
      pO: x0 => x0.hostElement,
      pP: (x0,x1) => { x0.playbackRate = x1 },
      q: (o0, o1, o2) => [o0, o1, o2],
      qB: Function.prototype.call.bind(DataView.prototype.getUint32),
      qC: Object.is,
      qD: x0 => new Intl.Locale(x0),
      qE: x0 => x0.offsetY,
      qF: (o, start, length) => new BigInt64Array(o.buffer, o.byteOffset + start, length),
      qG: (x0,x1) => x0.replaceWith(x1),
      qH: x0 => x0.wasmMemory,
      qI: (a, i) => a.splice(i, 1)[0],
      qJ: (x0,x1) => { x0.onabort = x1 },
      qK: (x0,x1) => x0.sqlite3_value_type(x1),
      qL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2) { return wasmFunction(f,arguments.length,x0,x1,x2) }),
      qM: (x0,x1,x2) => x0.open(x1,x2),
      qN: x0 => x0.image,
      qO: x0 => x0.location,
      qP: x0 => x0.pause(),
      r: (o0, o1, o2, o3) => [o0, o1, o2, o3],
      rB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Uint32Array) return 1;
        return 2;
      },
      rC: x0 => x0.vendor,
      rD: x0 => x0.region,
      rE: x0 => x0.offsetX,
      rF: Function.prototype.call.bind(DataView.prototype.getBigInt64),
      rG: (x0,x1) => { x0.className = x1 },
      rH: () => globalThis.window._flutter_skwasmInstance,
      rI: () => {
        return typeof process != "undefined" &&
               Object.prototype.toString.call(process) == "[object process]" &&
               process.platform == "win32"
      },
      rJ: (x0,x1) => { x0.oncomplete = x1 },
      rK: (x0,x1,x2) => x0.sqlite3_extended_result_codes(x1,x2),
      rL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      rM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      rN: x0 => x0.close(),
      rO: (x0,x1) => x0.getModifierState(x1),
      rP: x0 => x0.play(),
      s: (x0,x1,x2) => { x0[x1] = x2 },
      sB: Function.prototype.call.bind(DataView.prototype.getInt32),
      sC: (x0,x1) => x0.createTextNode(x1),
      sD: x0 => x0.script,
      sE: (o, p, r) => o.replace(p, () => r),
      sF: o => o.byteLength,
      sG: (x0,x1) => { x0.tabIndex = x1 },
      sH: () => new TextDecoder(),
      sI: () => {
        // On browsers return `globalThis.location.href`
        if (globalThis.location != null) {
          return globalThis.location.href;
        }
        return null;
      },
      sJ: (x0,x1) => x0.objectStore(x1),
      sK: (x0,x1,x2,x3,x4) => x0.sqlite3_open_v2(x1,x2,x3,x4),
      sL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      sM: (x0,x1) => { x0.onupgradeneeded = x1 },
      sN: (x0,x1,x2,x3,x4) => ({type: x0,data: x1,premultiplyAlpha: x2,colorSpaceConversion: x3,preferAnimation: x4}),
      sO: x0 => x0.metaKey,
      sP: x0 => x0.message,
      t: (o, p) => o[p],
      tB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Int32Array) return 1;
        return 2;
      },
      tC: (x0,x1) => { x0.id = x1 },
      tD: x0 => x0.language,
      tE: (o, p, r) => o.replaceAll(p, () => r),
      tF: (x0,x1,x2,x3) => x0.pushState(x1,x2,x3),
      tG: (x0,x1) => { x0.action = x1 },
      tH: (map, o, v) => map.set(o, v),
      tI: () => new MessageChannel(),
      tJ: (x0,x1) => x0.sqlite3_get_autocommit(x1),
      tK: x0 => x0.sqlite3_initialize(),
      tL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2) { return wasmFunction(f,arguments.length,x0,x1,x2) }),
      tM: x0 => ({autoIncrement: x0}),
      tN: x0 => new window.ImageDecoder(x0),
      tO: x0 => x0.altKey,
      tP: x0 => x0.load(),
      u: () => globalThis,
      uB: o => o instanceof Uint16Array,
      uC: (x0,x1) => { x0.nonce = x1 },
      uD: x0 => x0.languages,
      uE: x0 => x0.deltaMode,
      uF: x0 => x0.history,
      uG: (x0,x1) => { x0.method = x1 },
      uH: (map, o) => map.get(o),
      uI: x0 => new BroadcastChannel(x0),
      uJ: (x0,x1) => x0.sqlite3_finalize(x1),
      uK: (x0,x1,x2,x3) => x0.dart_sqlite3_register_vfs(x1,x2,x3),
      uL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      uM: (x0,x1,x2) => x0.createObjectStore(x1,x2),
      uN: x0 => x0.name,
      uO: x0 => x0.ctrlKey,
      uP: x0 => x0.stopLoad(),
      v: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      vB: Function.prototype.call.bind(DataView.prototype.getUint16),
      vC: x0 => x0.nonce,
      vD: (x0,x1) => x0.observe(x1),
      vE: x0 => x0.deltaY,
      vF: (x0,x1,x2,x3) => x0.replaceState(x1,x2,x3),
      vG: (x0,x1) => { x0.noValidate = x1 },
      vH: () => new WeakMap(),
      vI: x0 => globalThis.Array.isArray(x0),
      vJ: (x0,x1) => x0.sqlite3_reset(x1),
      vK: (x0,x1,x2) => globalThis.Atomics.wait(x0,x1,x2),
      vL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      vM: x0 => ({unique: x0}),
      vN: x0 => x0.repetitionCount,
      vO: x0 => x0.isComposing,
      vP: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      w: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      wB: o => o instanceof Int16Array,
      wC: () => globalThis.window.flutterConfiguration,
      wD: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      wE: x0 => x0.deltaX,
      wF: o => {
        const proto = Object.getPrototypeOf(o);
        return proto === Object.prototype || proto === null;
      },
      wG: x0 => x0.click(),
      wH: x0 => x0.debugSkipFontRetryDelay,
      wI: x0 => x0.table,
      wJ: x0 => x0.buffer,
      wK: (x0,x1) => globalThis.Atomics.load(x0,x1),
      wL: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      wM: (x0,x1,x2,x3) => x0.createIndex(x1,x2,x3),
      wN: x0 => x0.frameCount,
      wO: x0 => x0.code,
      wP: x0 => x0.userAgent,
      x: (x0,x1) => ({addView: x0,removeView: x1}),
      xB: Function.prototype.call.bind(DataView.prototype.getInt16),
      xC: (x0,x1) => x0.attachShadow(x1),
      xD: x0 => new ResizeObserver(x0),
      xE: x0 => x0.wheelDeltaY,
      xF: o => Object.keys(o),
      xG: (x0,x1) => x0.getElementsByClassName(x1),
      xH: (x0,x1,x2) => x0.set(x1,x2),
      xI: x0 => x0.kind,
      xJ: (x0,x1) => x0.sqlite3_errstr(x1),
      xK: (x0,x1,x2) => globalThis.Atomics.notify(x0,x1,x2),
      xL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      xM: (x0,x1) => x0.createObjectStore(x1),
      xN: x0 => x0.selectedTrack,
      xO: x0 => x0.repeat,
      xP: x0 => x0.navigator,
      y: (l, r) => l === r,
      yB: o => o instanceof Uint8ClampedArray,
      yC: (x0,x1) => x0.createElement(x1),
      yD: (x0,x1) => x0.getPropertyValue(x1),
      yE: x0 => x0.wheelDeltaX,
      yF: x0 => x0.state,
      yG: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmF32ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      yH: x0 => x0.fontFallbackBaseUrl,
      yI: x0 => x0.data,
      yJ: (x0,x1) => x0.sqlite3_errmsg(x1),
      yK: (x0,x1,x2) => globalThis.Atomics.store(x0,x1,x2),
      yL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1,x2,x3) { return wasmFunction(f,arguments.length,x0,x1,x2,x3) }),
      yM: x0 => x0.oldVersion,
      yN: x0 => x0.completed,
      yO: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      yP: (x0,x1,x2,x3) => x0.open(x1,x2,x3),
      z: x0 => x0.random(),
      zB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Uint8Array) return 1;
        return 2;
      },
      zC: x0 => x0.scale,
      zD: x0 => globalThis.parseFloat(x0),
      zE: x0 => x0.bottom,
      zF: x0 => x0.state,
      zG: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmF64ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      zH: (handle) => clearInterval(handle),
      zI: () => new AbortController(),
      zJ: (x0,x1) => x0.sqlite3_error_offset(x1),
      zK: (x0,x1,x2) => x0.setInt32(x1,x2),
      zL: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      zM: () => globalThis.indexedDB,
      zN: x0 => x0.ready,
      zO: (x0,x1,x2) => x0.setAttribute(x1,x2),
      zP: () => globalThis.window,

    };

    const baseImports = {
      _: dart2wasm,
      Math: Math,
      Date: Date,
      Object: Object,
      Array: Array,
      Reflect: Reflect,
      WebAssembly: {
        JSTag: WebAssembly.JSTag,
      },
      "": new Proxy({}, { get(_, prop) { return prop; } }),

    };

    

    dartInstance = await WebAssembly.instantiate(this.module, {
      ...baseImports,
      ...additionalImports,
      
    });

    return new InstantiatedApp(this, dartInstance);
  }
}

class InstantiatedApp {
  constructor(compiledApp, instantiatedModule) {
    this.compiledApp = compiledApp;
    this.instantiatedModule = instantiatedModule;
  }

  // Call the main function with the given arguments.
  invokeMain(...args) {
    this.instantiatedModule.exports.$invokeMain(args);
  }
}
