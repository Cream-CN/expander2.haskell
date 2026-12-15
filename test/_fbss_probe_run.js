const p = require("path");
require(p.resolve("test/_fbss_probe.js"));
const {core} = globalThis.__fbss;
const show = (x) => JSON.stringify(x);
for (const t of ["sho","q","0","1","2","w","e0","(0,1)","(0,1,(0,1))"]) {
  const term = core.parse(t);
  const raw = core.raw(term);
  console.log(t, "raw=", show(raw), "terms=", term.terms && term.terms.length, "tail=", show(term.tail), "small=", core.small(term));
}
