// Packs the scenarios into the shards the web client fetches one at a time
// (engine.js), as lists of files for tar: a scenario's shard is the sum of its
// name's UTF-8 bytes modulo their number, as Parun.Web.Loading.shardOf has it.
// script/scenario-shards.json holds the number and some names' shards, which
// this and Parun.Web.LoadingSpec both check, so the two agree.
//   node script/scenario-shards.js OUT
// writes OUT/shard-K, the files of shard K beneath data/, for every K.
const fs = require("fs");
const { count, examples } = require("./scenario-shards.json");

const shardOf = (name) => Buffer.from(name, "utf8").reduce((sum, byte) => sum + byte, 0) % count;

for (const [name, shard] of Object.entries(examples)) {
  if (shardOf(name) !== shard) throw new Error(`${name} goes to shard ${shardOf(name)}, not ${shard}`);
}
module.exports = { shardOf };

if (require.main === module) {
  const shards = Array.from({ length: count }, () => []);
  for (const file of fs.readdirSync("data/scenarios", { recursive: true })) {
    if (file.endsWith(".json")) shards[shardOf(file.slice(0, -".json".length))].push(`scenarios/${file}`);
  }
  shards.forEach((files, k) => fs.writeFileSync(`${process.argv[2]}/shard-${k}`, files.sort().map((file) => `${file}\n`).join("")));
}
