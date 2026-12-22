# Card data tools

Verifying, finding, ingesting and reading cards. `CLAUDE.md` applies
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
  prior art --- `phase`, `argentum-engine`; see
  `docs/agents/set-by-set.md`, "Prior art". Consult it AFTER deriving the rule
  from `data/comprehensive-rules.txt`; the CR wins every disagreement.

- A card whose whole text is keywords is ingested, never hand-written: `jq -f
  script/ingest/candidates.jq` over MTGJSON's `AtomicCards.json`, then `parun
  ingest` on the result. That run also stamps every pool card's faces'
  `oracleText` and names on stderr each card disagreeing with MTGJSON; re-run
  it after adding cards by hand. `script/ingest/printings.jq` over
  `AllPrintings.json` likewise regenerates `data/printings.json`, which a deck
  list's `(SET) NUMBER` suffix reads; its header has the command.

- A card is read from its Oracle text before it is hand-written: `parun read
  CANDIDATES (NAME | @FILE | --set CODE)...`, CANDIDATES being the
  `candidates.jq` output. It writes only cards whose every passage is read,
  and one way, naming every other on stderr with the passage it stopped at;
  `--out DIR` writes the pool's own cards too, for comparison. An accepted
  ability marked `new` owes a scenario; a shared one does too unless a test of
  the card it names exercises it. A passage it stops at that the DSL expresses
  is a missing wording: add it to `Parun.Oracle.Syntax` rather than hand-write
  the card, unless only that card says it.

- `Parun.Oracle.Syntax` reads Oracle text into abilities, by a grammar that
  words them too. `Parun.OracleReadingSpec` holds each card to it: text it
  reads as something the card's data does not say fails. Take that for a bug
  in the card first and in the grammar second. Where both are right, say why
  in `data/oracle-misread/<slug>.txt`, by hand; a file no longer needed fails
  too.
