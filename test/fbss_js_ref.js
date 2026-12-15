// Differential-test reference driver for FBSS-Zomega-v13.js.
//
//   node test/fbss_js_ref.js <path-to-FBSS-Zomega-v13.js>
//
// One JSON request per stdin line, one JSON reply per stdout line:
//   {"op":"label"|"gloss"|"value"|"line"|"expand"|"limit"|"arity"|"cmp"|"trace", ...}
// Replies: {"ok":true,"result":...} or {"ok":false,"error":"...","kind":"resource"|"invalid"}.
"use strict";

const path = require("path");
const readline = require("readline");

const target = process.argv[2];
if (!target) {
  console.error("usage: node test/fbss_js_ref.js <FBSS-Zomega-v13.js>");
  process.exit(2);
}
const api = require(path.resolve(target));

const raw = api.display_equiv.raw;
const ordinal = api.display_equiv.ordinal;
const valueView = api.display_equiv.value;

const id = (s) => raw.from_display(s);
const label = (x) => raw.plain(x);
const gloss = (x) => ordinal.plain(x);
const value = (x) => valueView.plain(x);

function isResource(e) {
  return e instanceof RangeError || /資源|资源|保护|预算|超出/.test(String(e && e.message));
}

function run(req) {
  try {
    switch (req.op) {
      case "label":
        return { ok: true, result: label(id(req.text)) };
      case "gloss":
        return { ok: true, result: gloss(id(req.text)) };
      case "value":
        return { ok: true, result: value(id(req.text)) };
      case "line":
        return { ok: true, result: api.display.plain(id(req.text)) };
      case "expand": {
        const x = id(req.text);
        return { ok: true, result: label(api.FS(x, req.n)) };
      }
      case "limit":
        return { ok: true, result: api.is_limit(id(req.text)) };
      case "arity":
        return { ok: true, result: api.debug.arity(id(req.text)) };
      case "cmp":
        return { ok: true, result: api.compare(id(req.a), id(req.b)) };
      case "trace": {
        const x = id(req.text);
        return { ok: true, result: JSON.parse(JSON.stringify(api.debug.trace(x, req.n))) };
      }
      default:
        return { ok: false, error: "unknown op " + req.op, kind: "invalid" };
    }
  } catch (e) {
    return { ok: false, error: String(e && e.message ? e.message : e), kind: isResource(e) ? "resource" : "invalid" };
  }
}

const rl = readline.createInterface({ input: process.stdin, crlfDelay: Infinity });
rl.on("line", (line) => {
  if (!line.trim()) return;
  let req;
  try {
    req = JSON.parse(line);
  } catch (e) {
    process.stdout.write(JSON.stringify({ ok: false, error: "bad request json", kind: "invalid" }) + "\n");
    return;
  }
  process.stdout.write(JSON.stringify(run(req)) + "\n");
});
