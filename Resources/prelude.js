// JavaScriptCore has no browser features, so this adds the few that tlock.js needs.
// `nativeRandom(count)` is provided by Timelock.swift and returns secure random bytes.
globalThis.window = globalThis.self = globalThis;
globalThis.console = { log() {}, warn() {}, error() {}, debug() {}, info() {} };
globalThis.crypto = {
  getRandomValues(array) {
    const bytes = new Uint8Array(array.buffer, array.byteOffset, array.byteLength);
    bytes.set(nativeRandom(bytes.length));
    return array;
  },
};
globalThis.TextEncoder = class {
  encode(text = "") {
    return Uint8Array.from(unescape(encodeURIComponent(text)), (c) => c.charCodeAt(0));
  }
};
globalThis.TextDecoder = class {
  decode(data = new Uint8Array()) {
    const bytes = ArrayBuffer.isView(data) ? new Uint8Array(data.buffer, data.byteOffset, data.byteLength) : new Uint8Array(data);
    let text = "";
    for (const byte of bytes) text += String.fromCharCode(byte);
    return decodeURIComponent(escape(text));
  }
};
{
  const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  globalThis.btoa = (text) => {
    let out = "";
    for (let i = 0; i < text.length; i += 3) {
      const [a, b, c] = [text.charCodeAt(i), text.charCodeAt(i + 1), text.charCodeAt(i + 2)];
      const n = (a << 16) | ((b || 0) << 8) | (c || 0);
      out += alphabet[n >> 18] + alphabet[(n >> 12) & 63];
      out += i + 1 < text.length ? alphabet[(n >> 6) & 63] : "=";
      out += i + 2 < text.length ? alphabet[n & 63] : "=";
    }
    return out;
  };
  globalThis.atob = (text) => {
    let out = "", bits = 0, held = 0;
    for (const char of text.replace(/[\s=]/g, "")) {
      const value = alphabet.indexOf(char);
      if (value < 0) throw Error("not base64");
      held = ((held << 6) | value) & 0xffff;
      bits += 6;
      if (bits >= 8) {
        bits -= 8;
        out += String.fromCharCode((held >> bits) & 255);
      }
    }
    return out;
  };
}
