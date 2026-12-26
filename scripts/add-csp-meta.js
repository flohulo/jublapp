// Setzt die strenge CSP der App als Meta-Tag in den Web-Build (dist/index.html).
// Quelle ist der Header für "/" in netlify.toml, damit sie nur einmal dasteht.
// Nicht in app/web/index.html: "flutter run" braucht Inline-Skripte und
// Dateien von gstatic.com.
"use strict";

const fs = require("fs");
const path = require("path");

const root = path.join(__dirname, "..");
const toml = fs.readFileSync(path.join(root, "netlify.toml"), "utf8");
const header = toml.match(
  /for = "\/"\s*\[headers\.values\]\s*Content-Security-Policy = "([^"]+)"/,
);
if (!header) throw new Error('CSP für "/" fehlt in netlify.toml');

// frame-ancestors wirkt in einem Meta-Tag nicht.
const policy = header[1]
  .split(";")
  .map((part) => part.trim())
  .filter((part) => part && !part.startsWith("frame-ancestors"))
  .join("; ");

const file = path.join(root, "dist", "index.html");
const html = fs.readFileSync(file, "utf8");
const marker = '<meta charset="UTF-8">';
if (!html.includes(marker)) throw new Error("Einfügestelle fehlt in " + file);
fs.writeFileSync(
  file,
  html.replace(marker, `${marker}\n  <meta http-equiv="Content-Security-Policy" content="${policy}">`),
);
console.log("CSP-Meta-Tag in dist/index.html eingefügt.");
