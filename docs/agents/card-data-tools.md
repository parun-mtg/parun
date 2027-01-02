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

- Compare every card you add or change with every one of its rulings, however
  it was written: `parun read` and `Parun.OracleReadingSpec` check the text,
  not what a ruling says about it. `jq -r --arg n NAME '[.data[$n][].rulings[]?
  | "\(.date) \(.text)"] | unique[]' _scratch/AtomicCards.json`, where `NAME`
  joins the faces with ` // `, or Scryfall's `rulings_uri`. For each ruling,
  name the clause of the card's data, or the engine behaviour, that satisfies
  it. One that only restates the rules needs nothing; one the data contradicts
  is a bug in the card until the CR says otherwise. A card with no rulings may
  share its wording with one that has them: read those.

  The confusions rulings catch most often, and that a scenario on a plain
  board does not:

  - the card in its new zone, or the permanent as it last existed;
  - the source or host now, or as it was when the ability triggered or left;
  - a replacement or a duration written as a trigger, or the reverse;
  - a quality of the object ("can't be blocked") written as an ability it
    gains, or the reverse;
  - owner or controller, and whose hand, graveyard or library;
  - one event for the batch, or one for each source, card or repetition;
  - what "this way" counts once a replacement sent the card elsewhere.

- `_scratch/` (gitignored) holds MTGJSON, which `script/cloud-setup.sh` fetches up
  to a week before a cloud session. A missing or too old file is a fetch, not a
  blocker: `curl -sfL -o _scratch/X.json.gz
  https://mtgjson.com/api/v5/X.json.gz && gunzip _scratch/X.json.gz` for `X` in
  `AllPrintings` and `AtomicCards`. It also holds prior art, optional: clone
  `https://github.com/phase-rs/phase` and
  `https://github.com/wingedsheep/argentum-engine`; see
  `docs/agents/implementing.md`, "Prior art". Consult it AFTER deriving the rule
  from `data/comprehensive-rules.txt`; the CR wins every disagreement.

- A card whose whole text is keywords is ingested, never hand-written: `jq -f
  script/ingest/candidates.jq` over MTGJSON's `AtomicCards.json`, then `parun
  ingest` on the result. Commit the `data/legalities.json` it rewrites. That run also stamps every pool card's faces'
  `oracleText` and names on stderr each card disagreeing with MTGJSON; re-run
  it after adding cards by hand. `script/ingest/printings.jq` over
  `AllPrintings.json` likewise regenerates `data/printings.json`, which a deck
  list's `(SET) NUMBER` suffix, what a card asks of a printing
  (`Filter.Printed`) and a conjure from one expansion are read from; its header has the command. Then
  `script/ingest/printed-texts.jq` regenerates `data/printed-texts.json`, the
  words printed on each, from the new table: the two must share a date. Who drew
  each is `data/printing-art.json`, from `script/ingest/printing-art.jq`: it covers
  every printing there is, so only a new dump changes it, never a new card. And
  `script/ingest/boosters.jq` rebuilds `data/boosters`, what each set's
  boosters hold, which gains a set once the pool has its every card. After
  adding a silver-bordered or acorn card, `script/ingest/un-cards.sh` marks it
  (`docs/decisions/which-cards-are-un-cards.md`).

- The second card of a name or a file slug says what tells it apart in
  `variant`, its set's name, `playtest` or `Plane`, which its file, its printings and its
  legalities are keyed by (`Parun.Engine.Card.cardKey`): `Joven and Chandler
  (Unknown Event)` is `joven-and-chandler-unknown-event.json`. `parun ingest`
  stamps no text on it, so check its text by hand. The cards an un-set prints
  under one name are all variants, each by the letter of its collector number
  (`ineffable-blessing-c.json`), and a bare name is `a`; `parun ingest` fails on
  one whose text is none of the name's. A reprint without the letter goes in
  `printings.jq`'s `reprinted`.

- A card is read from its Oracle text before it is hand-written: `parun read
  CANDIDATES (NAME | @FILE | --set CODE)...`, CANDIDATES being the
  `candidates.jq` output. It writes only cards whose every passage is read,
  and one way, naming every other on stderr, a line for each passage not read
  with `>>>` where it stops; `script/ingest/stops.sh` ranks those stops;
  `--out DIR` writes the pool's own cards too, for comparison. A count or a dry
  run passes `--no-sharing`, which skips wording the whole pool; one command
  reads every name on all cores, so never split the names. An accepted
  ability marked `new` owes a scenario; a shared one does too unless a test of
  the card it names exercises it. A passage it stops at that the DSL expresses
  is a missing wording: add it to `Parun.Oracle.Syntax` rather than hand-write
  the card. One only that card says may go in the phrase book.

- `Parun.Oracle.Syntax` reads Oracle text into abilities, by a grammar that
  words them too. `Parun.OracleReadingSpec` holds each card to it: text it
  reads as something the card's data does not say fails. Take that for a bug
  in the card first and in the grammar second. Where both are right, say why
  in `data/oracle-misread/<slug>.txt`, by hand; a file no longer needed fails
  too. A card read in full renders, or has such a file.

- Text read in full must come back among the wordings written of what it says,
  so words another says better are `Scope.rarely`, not left unwritten. A card
  whose text does not has a marker in `data/oracle-reworded/`; `parun oracle`
  syncs them and counts the cards read in full by how near their wording comes.

- `Parun.Oracle.Syntax.PhraseBook` holds wordings only one card has: a table of
  fixed phrases and the DSL value each stands for, offered wherever the grammar
  takes a value of that kind.

  - An entry is the smallest passage the grammar can't take, never a card's
    whole text, and names no card.
  - It must be all that stops its card: with it the card reads in full.
  - A wording two cards share goes in the grammar. Once the grammar reads an
    entry's phrase, delete the entry.
  - A one-off left out needs no issue: its marker in `data/oracle-unrendered/`
    stays.
