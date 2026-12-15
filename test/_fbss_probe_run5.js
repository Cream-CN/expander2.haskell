require(require("path").resolve("test/_fbss_probe.js"));
const {core} = globalThis.__fbss;
console.log(core.raw.toString());
console.log("rawS first:", JSON.stringify(core.raw(core.S)));
console.log("rawW:", JSON.stringify(core.raw(core.W)));
