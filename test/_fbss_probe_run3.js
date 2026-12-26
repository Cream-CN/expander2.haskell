require(require("path").resolve("test/_fbss_probe.js"));
const {core,api} = globalThis.__fbss;
console.log("core keys", Object.keys(core));
console.log("api keys", Object.keys(api));
