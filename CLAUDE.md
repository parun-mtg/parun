# CLAUDE.md

Guidance for Claude Code (and other agents) working in this repository. Rules
only: the incidents that motivated them are in git history.

## What Parun is

A pure Haskell rules engine for *Magic: The Gathering*, a virtual machine in
two halves:

- A closed half: the comprehensive rules (turn structure, priority, the stack,
  zones, state-based actions, layers, combat). Finite; it can be finished.

- An open half: a first-order, non-recursive, statically-analyzable effect DSL,
  loaded as runtime data, never as Haskell modules. Grows forever.

The invariant that keeps them apart: the closed half depends on a
*classification* of effects (which layer, is it a mana ability, does it
target), never on an effect's *identity*. The rules core must never write
`case effect of DealDamage{} -> ...`; fusing the halves is the failure mode
that sinks this project --- audit for it. Keywords are rulebook (CR 702), so
`case keyword of Flying` is like casing on `Phase`.

The second invariant: the engine never makes a player's choice. Eliding a
prompt is legitimate only for indistinguishable options, and every elision
carries an issue. Where the rules leave nothing to ask, don't prompt.

Scope is four rings, worked in order: basic paper Magic, paper extras,
digital-only, non-engine (`docs/design.md` section 6). Rank work by ring first.

Read `docs/` by section, on demand, never a whole doc "for context".

- What's next? `gh issue list`
- Architecture rationale: `docs/design.md`
- Rules ground truth: `data/comprehensive-rules.txt`, grepped by rule number ---
  never memory, and never a rule number quoted in an issue or a brief. A CR
  update adds every new entry of a closed list (card types, supertypes, a
  subtype family) to its enum in the same PR, card or no card: a flat list is
  data, not a capability. `Parun.SubtypeSpec` fails until it does.
- Readings the rules don't force: `docs/decisions/`, one file per entry,
  checked before deciding one and on every CR update
- Readings only a synthetic card can observe: `docs/synthetic-readings/`,
  checked likewise
- Prior-art evidence: `docs/prior-art-lessons.md`
- What landed units established: git history, their merged PRs and issues. The
  milestone era's log, specs and plans are there too, as `docs/progress.md` and
  `docs/superpowers/`
- Every card out of the pool, impossible or not done yet:
  `docs/missing-cards.md`. A PR that adds a card deletes its row; a card left
  out gets a row saying what it needs, and no issue until someone starts on it
- Audit leads nobody filed: `docs/sets.md`
- Working an issue, or auditing a change read-only?
  `docs/agents/implementing.md`, the half that applies

## Workflow

`CONTRIBUTING.md` has the loop --- issue, branch, TDD, draft PR --- and applies
to agents as written. What it doesn't say:

- The gitignored `cabal.project.local`, which the cloud environment writes
  (`script/cloud-setup.sh`), turns on `pedantic` and `-Werror`; a
  checkout without it builds without them.

- Run tests through `cabal run -v0 parun-test-suite -- -p PATTERN`, never the built
  test binary. While `script/mutate.sh` runs, run no other build in that
  checkout and edit no source: both read the mutated tree. A `-p` pattern is a
  case-sensitive substring of the test's dotted path (`--list` prints what it
  selects without running it); repeat `-p` to run the tests matching any.

- Performance work (profiling builds, CI's per-case timing artifacts):
  `docs/agents/performance.md`.

- Check a web client change in a browser on a `script/build-web.sh` build,
  playing on from a scenario's board: `?scenario=NAME&at=N&branch=`. Pick
  "Yourself" for the other seat to see both sides.
  While working, `script/dev-web.sh` serves the client and refreshes the page
  as its source changes, the game kept; the final check is still on a
  `script/build-web.sh` build.
  The stage (`source/web/stage.html`) asks with the Manabrew prompts: one
  added or reshaped in `Parun.Web.Manabrew.Ask` changes
  `source/web/stage/prompts.js` too.
  Only those two compile `source/libraries/browser`: a native `cabal build`
  passes over its errors.
  Anything added to the turn bar is checked at a phone's width with the menu
  open too: Concede must stay in reach.

- Derive against `origin/main`, not the working checkout: `git fetch`, then
  `git show origin/main:<path>` or a worktree cut from it. Grep for
  identifiers; line numbers in issue bodies are stale.
  A merged PR's branch is deleted on GitHub, so a branch restarted from
  `origin/main` under the same name pushes plainly; never force-push it.

- Self-review the branch before opening the PR and fix the findings there. At
  minimum re-check every CR citation against `data/comprehensive-rules.txt` and
  re-read every comment the change touched.

- The PR body carries the case for merging, a line each:
  - what changed and why, with `Closes #N` as bare text (backticks break the
    link). Never write close, fix or resolve next to an issue number you do
    not intend to close, in any phrasing, a denial included; write "related
    to #N". A keyword in any branch commit survives the squash.
  - the CR citations behind it
  - the design calls made, and the alternatives rejected
  - how it was verified: the tests run (the whole suite is CI's), the proving
    test, and for each mutation the assertion it reddened, named.
  - whether the rules core cases on an effect's *identity* --- an explicit "no"
  - what was deferred

- Keep prose terse --- PR bodies, issue comments, commit messages, code
  comments --- with a citation in place of a quoted rule. Verify in full;
  write it up short. A commit message is a subject line and at most two
  sentences of why. A PR body is the bullets above and nothing else. Never
  trim the mutation line.

- Mention no one: everything is posted as the owner, the only person on the
  project. Put any `@` or `#` not meant to link in a code span.

- A change under `data/cards/` runs `cabal run -v0 parun -- oracle`, which
  syncs the `data/oracle-unrendered/` and `data/oracle-reworded/` markers, then
  the tests `-p Parun.Ingest -p Parun.Engine.Card.Lint -p Parun.Cards -p
  Parun.Oracle.Syntax` (`Parun.OracleReadingSpec`'s path) before the push: the
  pool-wide checks no scenario reaches, which turn CI red most often.

- Mark the PR ready once the self-review's fixes are pushed and the tests
  your change reaches are green, report it, and stop: don't wait for CI,
  don't start the next unit.
  One unit at a time per checkout.

- STAGE, then `hooky fix` (staged files only; it runs every `.hooky.kdl` check
  and rewrites in place), then `git add` again. `--all` sweeps the tree; use
  it only when you suspect something landed unstaged. It exits 1 both when
  it rewrote a file and when a check it cannot fix (HLint) fails, and the
  commit hook re-runs it: repeat stage-and-fix until it exits 0, reading the
  summary rather than discarding it.
  Run `script/format-json.sh fix` on the files you wrote, never a whole
  directory: over all of `data/scenarios/` it rewrites hand-formatted
  scenarios and breaks some. It sorts keys, and a `View ManaPool` check
  compares key order, as a `View Prompt` check does, so never run it on a scenario holding either.

- After a PR merges, before the next unit, ask: did anything catch you that
  your own checks didn't? did you violate an instruction? did you learn a
  project fact the repo doesn't record? Record such a fact here, in the
  section it bears on, as a rule, in the next unit's PR. Skip it when there
  is nothing.

- Most of what's left is card-driven: working an issue means finding the real
  card and adding it to `data/cards/`; "no producer in the pool" describes the
  work, not an excuse. A capability no card exercises is forbidden: an effect
  is not done until a card exercises it in a gameplay-level test
  (`docs/design.md` section 4). The one good reason to stop is a *rules* one:
  the card turns out not to exercise the thing. A scenario proves an ability,
  not a card: cards sharing an ability's Oracle wording share one scenario
  set, and a new scenario needs new wording or a new behaviour. The PR body
  names each card left without a scenario and the scenario covering it.

- Labels: `elision`, `gap`, `rules-correctness`, `bug`, and the expiry
  triggers `expires:card-driven`, `expires:subsystem`, `expires:synthetic`.
  Priority labels are the owner's: prefer high priority when picking, never set
  one. `gap` (the capability does not exist) and
  `rules-correctness` (behaviour observably diverges) often both apply;
  `elision` excludes `rules-correctness`. `expires:card-driven` means add the
  card, not wait. No `expires:*` means the trigger already fired. Add an
  `area:*` label where one fits: the subsystem names, plus `area:keywords` (CR
  701/702), `area:effects` (the DSL), `area:cards` (card data, faces, layouts,
  schemas, lints), `area:stack` (CR 601/602/608), `area:variants` (CR 313/315,
  subgames, Commander, the Ring, dungeons), `area:client` (the web
  client and its hotseat, and `parun play`'s line protocol and bot seats).

- Card data tools --- Scryfall for Oracle text, MTGJSON dumps, `_scratch/`
  prior art (consulted AFTER the CR, which wins every disagreement), `parun
  ingest` for keyword-only cards, `parun read` before hand-writing:
  `docs/agents/card-data-tools.md`. Read it before adding a card.

- `Filter.HasCardType` matches in every zone, but "a creature" with no zone,
  "card" or "spell" means a permanent (CR 109.2). Where nothing else confines
  a filter to the battlefield (a trigger's object filter, say), conjoin
  `IsInZone Battlefield`. Never on a counter-put trigger's holder or a
  `CountersPut` look-back: the engine confines both (CR 122.6), and a
  last-known view has no zone, so the clause drops a permanent the counter
  killed.

- A synthetic card (`data/cards/synthetic-*.json`, saying `"synthetic": true`,
  which is what keeps it out of the Oracle card reference: a real card's name
  can start "Synthetic") is the last resort. Search
  first: a real card wins, in the order regular > Arena > playtest > un-set >
  synthetic (`docs/design.md` section 6), and a better-ranked card replaces a
  worse one whenever it turns up; a digital-only producer is ordinary
  card-driven work. When no printing reaches the behaviour, which case is it?

  - A CR rule is ABOUT the situation and the engine diverges from it: write
    the synthetic, provided the CR does not forbid such a card (that issue
    waits under `expires:synthetic`). A rule that merely composes with a card
    shape nobody prints is the next case.
  - The rules say what an unprinted card shape would do: build nothing and
    write no synthetic. Where card data can write the shape, a pool-wide lint
    rejects it ("no card writes X", proved by a doctored card inside the
    spec) and the issue closes with the lint; where it cannot, there is
    nothing to fence. The printed card that later needs it is card-driven
    work, and its PR deletes the lint.
  - The CR is silent and no printed card reaches it: implementation-defined.
    No card, no test, no issue; the code site says so.
  - The absence is rules-*enforced*: the elision is provably sound --- close
    the issue as wontfix.

- A reading gets a `docs/decisions/` entry (one file), in the same PR, only when
  BOTH hold: it is observable (different game states or legal choices on a board
  printed cards can build), and not forced (neither the CR nor an official
  ruling picks one). The code site cites the entry by path. A forced reading ---
  including one whose rejected alternative is refuted by a rule or ruling ---
  cites it at the code site instead; an unobservable implementation choice goes
  in the PR body and gets at most a one-line code comment. Check there first, so
  a settled question is not decided again differently. A reading only a
  synthetic card can observe goes in `docs/synthetic-readings/`, on the same
  terms.

- File the issue, cite it inline. An elision gets an issue carrying status,
  rationale and expiry trigger, and a code-site comment stating only what is
  *not* implemented, plus `(#N)` --- never the expiry. That comment dies in
  the commit closing the issue; a comment citing the test that *proves* a
  behaviour outlives it.

  The WORDING is the convention, because a `grep` finds these; no script
  checks it, and none should. A comment paragraph saying "not implemented" is
  an elision paragraph; an elision phrased otherwise cites `(gap #N)`; a
  historical reference sharing a paragraph with an elision drops the
  parentheses (`see #1116`). Closing an issue means grepping its bare number
  over the whole tree and rewriting every elision citing it, in the same PR.
  Two paragraphs cite no issue: one opening "Unprinted:" says what a card
  shape nobody prints would need and names the lint, if there is one, keeping
  it out of card data; one opening "Implementation-defined:" says what the
  engine does where the CR is silent.

  Fold a known problem in or file it, naming the card that exercises it;
  `docs/agents/implementing.md`, "Follow-ups: fold in or file", has the rule.

  A relationship between issues is an explicit GitHub link: blocked by, parent
  and sub-issue, or related. A mention is not one, "related to #N" least of
  all, since that is also the non-closing wording and can hide a blocker. Prose
  saying what the relationship is about is nice to have, on top of the link and
  never in place of it. A closed blocker keeps its link, and a blocker with no
  issue gets one filed first; `docs/agents/issue-links.md` has the commands.
  When a capability lands, read its dependents and name in the PR body the
  issues it unblocked.

- A spec or plan is optional; it goes in the issue, never the tree. Following
  one, work its tasks in order, and never edit the plan, weaken an assertion,
  or delete a test to make a check pass. If the plan looks wrong, stop and say
  so.

## Before you consider a change done

1.  Distrust the issue body --- status, blockers and size estimate are
    routinely wrong. Re-derive against the tree before planning, and correct
    the issue in a comment.

2.  Verify a scripted edit's blast radius. Bulk `sed`/Python rewrites land in
    comments, strings, mid-case bodies, and comment groups that COUNT their
    members. Read the diff before staging; move an inserted arm out of a
    counted group and give it its own comment.

3.  Mutate the change away and re-run: break the line you wrote, confirm the
    new test *fails*, put it back. If the assertion that failed is not the
    gameplay-level one, an assertion ahead of it absorbed the mutation and
    the behaviour is unproven. If nothing fails, say so in the PR.
    `script/mutate.sh` runs one mutation; `docs/agents/implementing.md`,
    "Mutation testing", lists the traps.

4.  Find the sites `-Werror` won't. Grep the sibling constructor, read every
    hit, and record in the PR which you read and why each is right as it
    stands. `docs/agents/werror-blind-sites.md` lists the silent absorbers
    (`{}`/`_` patterns, traversals, new fields, `GameState` groups, relations,
    record updates, card reads, `View` builders, orphaned helpers, widened
    results): read it for every change adding a constructor, field or read.

5.  Every CR 701 keyword action and CR 702 keyword ability has its own issue
    (`gh issue list --label area:keywords --label gap`; there is no census),
    so landing one means closing that issue and grepping its bare number.

## Code conventions

`docs/style-guide.md` is the style guide and is not repeated here. The
project-specific rules it doesn't cover:

- No API stability obligations: rename, split, merge and re-sign freely ---
  never add deprecation shims or compat re-exports.

- One type per module under `Parun.Types.<TypeName>`, holding the type and its
  instances only; cross-type logic lives in other `Parun.*` modules.

- A constructor's haddock is ONE line saying what it means, plus its CR
  citation --- not the rule's text, an example or its history. Only two things
  earn more: an elision paragraph (what is NOT implemented, with its issue)
  and a note naming the test that PROVES a behaviour.

- Constructors take a `Mk` prefix and never pun the type name ---
  `newtype Name = MkName Text` --- except a smart constructor's `UnsafeX`.

- A constructor, field or function that differs from an existing one only by
  a parameter IS that parameter on the existing one: find the sibling,
  extend it, and name it in the PR body (`docs/agents/implementing.md`,
  "Parameters, not siblings").

- An exhaustive list --- of constructors, of fields, of the `GameState` rows
  something walks --- exists once. Derive a second from the first or add to
  the first.

- `applyOneEffect` stays one exhaustive `case`, each arm a call into
  `Parun.Engine.Resolve.Arms.*`, one function per `Effect` constructor beside
  its neighbours. A helper that never reaches `applyOneEffect` goes in
  `Parun.Engine.Resolve.Common`; one that does stays in
  `Parun.Engine.Resolve.Effect`, passed by the dispatcher to the arm calling
  it.

- A new `Parun.Types.Keyword` constructor that CARRIES A PAYLOAD owes a
  matching `Parun.Types.KeywordFamily` constructor ("a creature with toxic")
  in the same change; `-Werror` forces the `Parun.Engine.Keyword.familyOf` arm
  but not the family, since `Nothing` compiles.

## Adding a module

Which layer a module belongs to, how `exposed-modules` is generated, and
where its spec goes: `docs/adding-a-module.md`. Read it before adding or
deleting a module.
