# Orchestrating a set

How to run one set of a ladder: every card of the set in the pool, and its
set list committed. The ladders are #6476 (expansion and core sets) and #8355
(supplemental products); a set's ladder is the one listing it. Read with
`docs/agents/set-by-set.md`, which the sessions working the set's issues
follow; `CLAUDE.md` and `CONTRIBUTING.md` apply throughout and override both
except where they say otherwise. Rules only: the incidents behind them are in
git history.

## The shape

A set is one **tracking issue**, linked from its ladder's tick list, whose
sub-issues are the set's units. Each unit is one issue a fresh cloud session
can finish from its body alone, and one PR closing it. GitHub is the only
progress record: open and closed sub-issues, their blocked-by links and the
tracker's census snapshot. No unit edits a file another unit of the set also
edits for bookkeeping: the set's row in `docs/sets.md` is written once, by
the finish unit. In a path, `<set>` is the code in lower case, plus `_` where
Windows reserves it as a device name (`con_`; `script/check-windows-names.sh`).

The orchestrator dispatches a unit by applying a label to its issue,
`claude-opus` for an Opus session or `claude-sonnet` for a Sonnet one; the
session that starts (its instructions are `docs/agents/label-routine.md`)
opens the PR.
Absent a pick from the owner for the run: batches and the finish
`claude-sonnet`; census, capabilities and fixes `claude-opus`; audit
subagents Opus, the model passed explicitly, since a subagent otherwise
inherits the orchestrator's.
The orchestrator owns the tracker, which only the census unit also writes (its
snapshot), and the body of every unlabelled issue. A labelled issue's body
belongs to its unit: nobody edits it after labelling.

The units, as sub-issues of the tracker:

- **Census**: one, first.
- **Batch**: about 20 expressible cards: the set's new shapes (batch 1), or
  a contiguous run in name order.
- **Capability**: one missing capability and the cards waiting on it.
- **Fix**: an audit finding on a merged unit.
- **Finish**: one, last, filed when everything else is closed.

A **product line** spread over mixed sets, such as schemes or planes, can be
one tracker scoped by card type instead of a set code. Its census takes every
name the type's printings carry in AllPrintings and gives `parun read`
the list as `@FILE` in place of `--set`. Its finish commits the set list only
of each set the tracker completes, and ticks those; a mixed set keeps its own
run, whose census finds the type's cards already in the pool. It takes one
row of `docs/sets.md`.

A **pool run** covers many sets of a ladder under one tracker, for sets whose
missing cards overlap. Each missing card is censused once, whichever sets
print it. It differs from a set's run in this:

- The census is several issues of about 100 cards, each a few neighbouring
  sets of the ladder; a card is censused with the first set in ladder order
  that prints it. Each files its own batch and capability issues, after
  searching the run's other open issues: a card needing a capability already
  filed is a comment there. Its batch 1 is for shapes its own cards share.
- Before labelling a census, the orchestrator checks that the census lists
  and the named exclusions together are the whole diff, no card twice. An
  exclusion is judged on the card the set prints, by set and collector
  number: a playtest card can share a real card's name.
- An issue holds at most 100 sub-issues, so each census issue is a
  parent of the issues it files, and "a sub-issue of the tracker" reads as
  "of the census issue". The orchestrator writes the snapshot.
- A finish covers every set of the run whose cards are all in the pool, one
  finish at a time, and the run takes one row of `docs/sets.md`, which
  later finishes extend. A set printing cards the run excludes is ticked with
  the exclusions listed there.

A **companion** on #8355 (MTGJSON `parentCode` names an expansion or core
set) runs only once its parent is ticked on its ladder. Rank a capability issue
by the cards it unlocks across every censused set, not the run's alone.

## Session setup

A cloud session's machine is set up by `script/cloud-setup.sh`, which
fetches MTGJSON into `_scratch/` (gitignored) up to a week
before the session. Fetch any other input when a step needs it, and re-fetch
one that is missing or too old; a missing file is a fetch, not a blocker.

- MTGJSON: `curl -sfL -o _scratch/X.json.gz
  https://mtgjson.com/api/v5/X.json.gz && gunzip _scratch/X.json.gz` for `X`
  in `AllPrintings` (set lists) and `AtomicCards`, then `jq -f
  script/ingest/candidates.jq _scratch/AtomicCards.json >
  _scratch/candidates.json`, the CANDIDATES file.
- Prior art, optional: clone `https://github.com/phase-rs/phase` and
  `https://github.com/wingedsheep/argentum-engine` into `_scratch/`.
- Every command reads `data` in the working directory; run from elsewhere,
  pass `--data` the checkout's `data/`.

## The procedure

1. **Tracker.** Resume an open tracker for the set if one exists, found by
   `gh api -X GET search/issues -f q='repo:parun-mtg/parun is:issue is:open
   in:title "(SET)"'` or by the link on the ladder's tick list, never by the
   ladder's sub-issues. Otherwise open `SETNAME (SET)` with a dated
   plain-language summary opening `Part of #LADDER.`, and link it from the
   set's line on the ladder by a REST `PATCH` of the ladder's body: `- [ ]
   SETNAME (SET) #T`. Never attach it as a sub-issue of the ladder: a parent
   holds at most 100 sub-issues, which #6476 reached; the 422 that attach
   answers is not a question for the owner. File the census issue under the
   tracker ("Templates") and label it.
2. **Census unit.** Diff AllPrintings' `.data[SET].cards[].name` against
   every pool card's whole name, its faces joined by ` // ` (`jq -r
   '[.faces[].name] | join(" // ")' data/cards/*.json`), never against face
   names (a one-faced card matches another card's face of the same name) or
   names a card's text mentions. Meld is the exception: AllPrintings names
   a meld front `Front // Melded` and the melded card alone, where the pool
   stores the pair under its fronts' names, so take a meld front by its face
   name and drop the melded card. A reversible printing, `X // X`, is in the
   pool as `X`. Both, as one filter: `jq -r '.data[SET].cards[] | if
   .layout=="meld" then (if .side=="a" then .faceName else empty end) else
   (.name | split(" // ") | if length==2 and .[0]==.[1] then .[0] else
   join(" // ") end) end'`; the set list spells them the same way. Put each
   missing card in exactly one place:
   - added in the census PR: what `parun read` accepts;
   - a batch issue: what the DSL expresses but `parun read` rejects, in name
     order, about 20 a batch, each card with the passage it stops at;
   - a capability issue: what needs a capability (`gap`, an `area:*`,
     `expires:card-driven`, no priority), hardest first. An open issue
     already covering it gets a comment naming the card instead; if it has a
     parent elsewhere (an issue has one), link it as blocking the tracker.

   Another set's census may be running: search the open issues again just
   before filing. A card an open issue of another tracker already adds stays
   there, linked as blocking this tracker and counted in the snapshot as
   behind an open issue elsewhere.

   Every issue it files is a sub-issue of the tracker, written per "Writing
   an issue". Classify cheaply: start from `parun read --set SET
   --no-sharing --out DIR`'s rejections, judge whether the DSL expresses the blocking passage (a
   pool card using it is the evidence), and Scryfall-verify only the
   capability cards. Batch 1 takes every card using a shape no pool card
   has yet (an ability word, a token, a keyword's wording) that another of
   the set's cards also needs, or one card per shape where that is more than
   about 20. The rest are name runs, except that a meld pair goes in one
   unit: `Parun.EffectLintSpec`'s `unpairedMelds` fails a meld card whose
   partner is absent, so a pair split across two units holds both back. A
   run needing a batch-1 shape names it in its body and is linked as blocked by batch 1, and no run blocks another,
   so every run is labellable once batch 1 merges. Then append the census snapshot to the tracker's body:
   the date, the count per place, and the two trend numbers (the first dry
   run's cards read, and the cards needing a capability).
3. **Fan out** ("Mechanics"). Capabilities don't wait for the batches: label
   the census's as soon as the census merges, hardest first, and a
   batch-filed one as soon as it is filed and its body meets the template. A
   batch-filed capability is a claim: before labelling it, grep the pool for
   a card already writing the clause, and if one does, say so in the body so
   the unit tries that first. Where only a lint stopped the batch, the body
   names the lint and says whether the card plays right with it aside: the
   unit is then the lint's, not the engine's. Watch for a capability that renames a wire
   shape, or lints one, that an in-flight batch writes.
4. **Audit** a merged PR that changes what many games pass through: a
   `GameState` field, a reader every resolution, search, combat or cast
   passes through, a codec shape, or a new `docs/decisions/` entry (one
   file). Audit any other at the orchestrator's judgement: more of a kind
   that keeps finding defects, none of a kind clean twice running. A one-line diff, or
   an additive arm or field only the new card reads, is reviewed inline
   instead, by reading the engine diff once. The auditor is a
   read-only subagent of the orchestrator ("Templates"); each finding that
   holds on the orchestrator's own reading becomes a fix issue (`bug`,
   `rules-correctness`) under the tracker. Record each audit, inline review
   and skip, with its reason and the PR's `Cost:` line, on the tracker.
5. **Finish.** When every other sub-issue and every issue blocking the
   tracker is closed, file the finish issue, and label it once no other set's
   finish is in flight, since each regenerates `data/legalities.json`. Its PR
   commits the set list as `data/decks/sets/<set>/all.txt` (`1 Name` a line,
   one per card name, a card that makes a choice as its deck is built
   carrying it (`1 Cryptic Spires {circled: W U}`); `DecksSpec` proves each
   resolves), adds the set's code,
   name and release date to `data/decks/sets.json` (`DecksSpec` fails on a set
   directory it does not name), regenerates
   `data/legalities.json` with `parun ingest` (no other unit commits it),
   and adds to `docs/sets.md` the set's row, whatever it left out and any
   audit lead nobody filed. It comments the run's record on the tracker, a
   frozen one (the no-tallies rule for trackers does not apply) built from the
   tracker and its sub-issues' merged PRs, where a figure nobody recorded is
   "not recorded", never an estimate. Once the PR merges, the orchestrator
   ticks the set on its ladder, keeping the link: `- [x] SETNAME (SET): #T`.
   The record:

   ```markdown
   ## How it went

   Finished YYYY-MM-DD.

   | Route | Cards | PRs |
   | --- | --- | --- |
   | Read (census) | N | #census |
   | Batches | N | #batch1, #batch2 |
   | Behind a capability | N, plus M from other sets | below |

   - Census trend: the first dry run read T of the N missing; C
     needed a capability.
   - Capability issues, hardest first: #issue Card (#PR), ...
   - Filed along the way: #N (one phrase), ...
   - Audits: A of K capability PRs; D found rules defects.
     - #PR: the defect, in a line, and its fix issue.
   - Cost: each PR's `Cost:` line, summed, else "not recorded". Wall clock
     ~Nh.
   - Owner review:
     - #PR: a `docs/decisions/` entry, wire-format change or contested
       reading.
   ```

Preconstructed and theme decks are optional, never a unit's goal. Add no cards
from other sets unless a scenario needs one. Widen the grammar only when
the census's top blocking construct unlocks enough remaining-ladder cards to
beat hand-writing them. A filed issue opens with a dated plain-language
summary, and its title carries no CR numbers.

## Mechanics

- **Other orchestrators** may be running other sets, one to a tracker; these
  rules narrow the races between them and lock nothing.
  - Label and edit only issues under your own tracker. A blocker with no
    parent is adopted as a sub-issue first; one under another open tracker is
    that orchestrator's to label. `script/wait-issues.sh` exits at once on an
    unlabelled issue, so wait for such a blocker in the background with:

    ```
    until [ "$(gh api repos/parun-mtg/parun/issues/N --jq .state)" = closed ]; do sleep 240; done
    ```

  - Before labelling, read every open issue labelled `claude-opus` or
    `claude-sonnet`, whatever its tracker: "Shared edit sites serialize"
    holds across sets.
  - A ladder's body is one shared text and a `PATCH` replaces all of it.
    Fetch it immediately before writing, change only your set's line, then
    fetch it again and redo the edit if the line is not there.
- **Ten at a time** per tracker, audit subagents counted. Toposort the
  tracker's open sub-issues, and the open issues blocking it, by their blocked-by links, and
  label those whose blockers are all closed, up to the cap. As each PR merges, label the next. Never label an
  issue with an open blocker.
- **Shared edit sites serialize.** Two issues that edit the same function or
  constructor are never in flight together: link the later as blocked by
  the earlier, so the toposort orders them. A run batch takes a contiguous run in
  name order, so batches meet only at their ends in a sorted list. The
  numbered parts of one split ("FooSpec (1/3)", "(2/3)") all edit one file
  and are filed unlinked: chain each as blocked by the part before it before
  labelling any.
- **Hot lists are one file per entry.** A list every card PR edits is a
  directory of empty marker files, so parallel PRs touch different paths:
  `data/oracle-unrendered/<slug>.txt`. A new list of that kind gets the same
  treatment, or one writer: `data/legalities.json` is the finish unit's
  alone, since adjacent batches insert at the same line of a sorted file.
- **Carry findings forward** by editing unlabelled issues: a census verdict a
  merged unit overturned, a renderer wording or `docs/decisions/` entry (one
  file) it added that a later unit must extend rather than duplicate, a case
  it found listed under the wrong card or in no part. An issue a unit
  files for the set goes under the tracker; adopt it if it did not.
- **Short units.** Size an issue to finish in about 150 turns: about 20 cards
  a batch, one capability an issue, or two or three parameter-sized ones
  that share an edit site (name it, and read it; if you cannot, they are a
  topic, not one issue). A batch makes no engine change: one made at the end
  of a batch re-reads the whole batch every turn, where its own unit starts
  from an empty context. A unit works its whole issue; one that ran long
  is the cue to size later issues smaller.
- **Cost** is cache reads: every turn re-reads the whole context, so cost
  grows with the square of a session's length. Each unit measures its own
  and writes it as the PR body's `Cost:` line (`docs/agents/set-by-set.md`,
  "Git and the PR"), since its transcript is unreachable from outside; the
  finish unit collects those lines.
- **Merging.** The unit's session marks its PR ready and arms auto-merge
  itself; the orchestrator only watches. A PR stalled out of the queue is
  read from `gh api repos/parun-mtg/parun/issues/P/events`: a queued PR shows
  no `autoMergeRequest`, so the last `auto_merge_*` or `*_merge_queue` event
  says whether it is still queued. On a conflict or a CI failure that needs
  `main`, a fresh agent merges `origin/main` into the branch
  (`docs/agents/set-by-set.md`, "Git and the PR"). Don't update a `BEHIND`
  branch: the queue tests each PR against main. Read a failed job's log
  first: one that died in `Set up job` is not a real failure.
- **Waiting** is one background `script/wait-issues.sh ISSUE...` over every
  labelled issue in flight: it exits when one closes, loses its `claude*`
  label, or is left open by a PR merged since its label, and costs no turns
  meanwhile. Restart it after each event and stop the one it replaces, since
  a stale waiter re-fires on an issue already handled. Never poll by hand or
  schedule check-ins. Removing a label stops no session already started:
  read the issue's blockers before labelling, not after.
- **Per merged unit**, `script/issue-status.sh ISSUE` prints what the
  orchestrator reads: the issue's state, its last comment, and the closing
  PR's merge SHA, `Cost:` and `Deferred` lines and changed files outside
  `data/`. Read the diff only of those files, and only to decide an audit.

## Writing an issue

The labelled session sees the issue, `CLAUDE.md` and the tree, and nothing the
orchestrator knows: everything it needs is in the body or one link away. It
names the set and the tracker (`#T`), says the PR closes this issue, and lists
the deliverables. It carries facts reading settles (producers, Oracle text
fetched that day, what the census found, which merged PRs it must reuse) and
flags anything else unverified --- never a predicted wire spelling, test
board, mutation outcome or file list. Never tell an implementer not to chase
something.

## Templates

Placeholders: `SET` (code, e.g. `HOB`), `SETNAME`, `T` (the tracker), `DATE`.
Every unit issue but the finish ends with **Footer**.

**Footer.**

> Follow `CLAUDE.md` and `docs/agents/set-by-set.md` ("What every unit
> repeats" and "Implementing a unit"). Part of SETNAME (SET), tracked in #T;
> file anything new for the set as a sub-issue of #T. Do not edit
> `docs/sets.md`. The PR closes this issue.

**Census.**

> **Summary (DATE).** Census SETNAME (SET): find the hard cards early, and
> cut the rest into issues. Follow `docs/agents/orchestrating.md`, "The
> procedure", step 2. Deliverables: one PR adding the cards `parun
> read` accepts, each `new` ability (and each shared one no test
> exercises) with a gameplay-level scenario, ten spot-checked on Scryfall,
> every added card compared with its rulings
> (`docs/agents/card-data-tools.md`),
> keyword-only cards ingested; the batch and capability issues, each a
> sub-issue of #T written per "Writing an issue"; the census snapshot on
> #T's body. Before filing a capability, check the DSL for a sibling a
> parameter would extend ("Parameters, not siblings"). Read `git log
> --oneline` since the previous set's census and use today's names for
> every wire shape. Confirm every sibling you name is in the pool and
> expresses the wording.

**Batch.**

> **Summary (DATE).** Add N SETNAME cards, FIRST through LAST. The census
> found the DSL expresses each; `parun read` stopped at the passage named
> ("verify" marks a clause it did not settle):
>
> - CARD: "PASSAGE"
>
> `parun read` first, hand-write on rejection. Verify each card's Oracle text,
> cost, type line and P/T on Scryfall, and its data against every ruling
> (`docs/agents/card-data-tools.md`), the PR body naming each ruling that
> changed a card; stamp `oracleText` via `parun ingest`, restoring the
> `data/legalities.json` it rewrites (the finish's alone);
> one scenario per new ability wording, the PR body naming each card left
> without its own and the scenario covering it. Each verdict above is a
> claim: a card that needs a capability goes to a capability issue (file
> one, or comment on the open one) and the PR says so. This unit is card
> data, scenarios and renderer wording only: a card that needs a change under
> `source/` outside the oracle layer is such a card, however small the
> change, and "fold it in" does not apply. A card leaves as a remainder only
> if you tried writing it with today's DSL and it needs an engine change; the
> PR names what you tried. Before filing, grep the pool for a card already
> writing the clause you are stuck on, and write it that way if one does.
> Reuse: MERGED.

**Capability** is a `gap` issue in the project's usual form, plus: the
SETNAME cards needing it (Oracle text fetched DATE), the census's one-line
claim to verify ("needs only a parameter on X"), the merged units whose shape
it must reuse, "prefer a parameter on an existing type", and "every
capability needs a gameplay-level scenario on the real card".

**Fix.**

> **Summary (DATE).** An audit of #P (merged) found: FINDING, as board,
> action sequence, engine behaviour, CR or ruling, file and identifier.
> Verify it before fixing; if it does not hold, close this issue as not
> planned with the evidence.

**Finish.**

> **Summary (DATE).** Finish SETNAME: every other sub-issue of #T, and
> every issue blocking it, is closed.
> Follow `docs/agents/orchestrating.md`, "The procedure", step 5. Check the
> set list with `parun deck` from a scratch file first; a card still missing
> is a new sub-issue of #T, not this unit's work. The PR also closes #T.

**Audit** (a subagent prompt, not an issue).

> You are a read-only auditor on parun. Read `CLAUDE.md` and
> `docs/agents/set-by-set.md` ("Auditing a unit") first and follow them. Do
> not edit, commit, push, build or run tests. Audit PR #P, merged as SHA:
> `git fetch origin main`, then `git show SHA`. It implements #ISSUE, adds
> CARDS, and its body states the design (`gh api
> repos/parun-mtg/parun/pulls/P --jq .body`). Find rules-correctness
> defects: a legal board on which the change plays differently from
> `data/comprehensive-rules.txt` or the cards' rulings (Scryfall
> `named?fuzzy=`, then each `rulings_uri`). The riskiest part is SHAREDGATE,
> which every RESOLUTION/SEARCH/COMBAT passes through. Check: BOARDS (that
> unaffected games are unchanged; two such effects at once; control or zone
> changes mid-effect; multiplayer). Enumerate with jq the pool cards that
> reach the changed reader and say whether any now reads differently. Also
> check `docs/agents/werror-blind-sites.md`'s sites for the new constructors and fields, every
> arm matching a constructor whose payload gained a field (one reading only
> the old fields compiles unchanged), every path still going around any
> funnel the PR claims every path now takes, and whether the tests prove
> what they claim. Report findings only, most severe first.
