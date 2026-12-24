// Drops the whitespace outside strings from JSON, in place, for the copies a
// release ships: gzip's window is too short to squeeze the indentation out.
// Only that, not a parse and a print, so every token stays as written.
//   node script/minify-json.js PATH...
// A directory stands for every .json file under it.
const fs = require("fs");
const path = require("path");

const minify = (json) => json.replace(/("(?:[^"\\]|\\.)*")|[ \t\r\n]+/g, "$1");
module.exports = { minify };

if (require.main === module) {
  for (const root of process.argv.slice(2)) {
    const files = fs.statSync(root).isDirectory()
      ? fs.readdirSync(root, { recursive: true }).filter((file) => file.endsWith(".json")).map((file) => path.join(root, file))
      : [root];
    for (const file of files) fs.writeFileSync(file, minify(fs.readFileSync(file, "utf8")));
  }
}
