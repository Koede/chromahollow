// Stitches the studio sources into one self-contained page: docs/pixel-guide.html
// Run: node docs/studio/build.js
const fs = require("fs");
const path = require("path");

const here = __dirname;
const read = name => fs.readFileSync(path.join(here, name), "utf8");
const jsFiles = fs.readdirSync(path.join(here, "js")).filter(f => f.endsWith(".js")).sort();
const script = jsFiles.map(f => `/* ---------- ${f} ---------- */\n${read(path.join("js", f)).trim()}`).join("\n\n");
const page = read("template.html")
  .replace("/*STYLE*/", () => read("style.css").trim())
  .replace("/*SCRIPT*/", () => script);

// Catch syntax errors before the page ever loads (the strict-mode directive must stay first).
new Function(script);

const out = path.join(here, "..", "pixel-guide.html");
fs.writeFileSync(out, page);
console.log(`wrote ${path.relative(process.cwd(), out)}  (${(page.length / 1024).toFixed(0)} KB, ${jsFiles.length} scripts)`);
