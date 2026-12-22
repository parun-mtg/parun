# Card data tools

Verifying, finding, ingesting and translating cards. `CLAUDE.md` applies
throughout. Rules only: the incidents behind them are in git history.

- Verify Oracle text with `curl -s
  'https://api.scryfall.com/cards/named?fuzzy=<name>'` (WebFetch gets 403s).
  `/cards/search` needs a `User-Agent` header for regex queries and
  rate-limits a loop into empty bodies; for bulk querying use MTGJSON's
  `AllPrintings.json` in `_scratch/`. A dump is dated: sound for FINDING a
  card, unsound for ruling one out. In it there is no space after the colon
  (`"name":"Foo"`), and `rulings` sorts before `text`, so a hit near a name is
  usually ruling boilerplate.

- `_scratch/` (gitignored; a missing input is a fetch,
  `docs/agents/orchestrating.md`'s "Session setup", and missing prior art a
  skipped step, not a blocker) holds
  prior art --- `phase`, `mtgish`, `argentum-engine`; see
  `docs/agents/set-by-set.md`, "Prior art". Consult it AFTER deriving the rule
  from `data/comprehensive-rules.txt`; the CR wins every disagreement.

- A card whose whole text is keywords is ingested, never hand-written: `jq -f
  script/ingest/candidates.jq` over MTGJSON's `AtomicCards.json`, then `parun
  ingest` on the result. That run also stamps every pool card's faces'
  `oracleText` and names on stderr each card disagreeing with MTGJSON; re-run
  it after adding cards by hand. `script/ingest/printings.jq` over
  `AllPrintings.json` likewise regenerates `data/printings.json`, which a deck
  list's `(SET) NUMBER` suffix reads; its header has the command.

- A card the DSL already expresses is translated before it is hand-written:
  `parun translate _scratch/mtgish/data/mtgish.lines.json CANDIDATES (NAME |
  @FILE | --set CODE)...`, CANDIDATES being the `candidates.jq` output. It
  writes only cards that render back to their Oracle text, naming every other
  on stderr with the node it stopped at; `--out DIR` writes the pool's own
  cards too, for comparison. An accepted ability marked `new` owes a
  scenario; a shared one does too unless a test of the card it names
  exercises it. Rendering back proves the words, not the binding: read an
  accepted filter's `And`/`Or` where a type list takes a trailing qualifier
  ("artifact, enchantment, or creature with flying" qualifies the last only).

- `Parun.Oracle.Syntax` reads Oracle text into abilities, by a grammar that
  words them too. `Parun.OracleReadingSpec` holds each card to it: text it
  reads as something the card's data does not say fails. Take that for a bug
  in the card first and in the grammar second. Where both are right, say why
  in `data/oracle-misread/<slug>.txt`, by hand; a file no longer needed fails
  too.
