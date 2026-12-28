# Decisions

Every behaviour parun commits to that nothing official forces: a question the
CR leaves undefined, ambiguous, or open to more than one reading, and no
Gatherer ruling or erratum settles. Each entry records the reading chosen so
nobody re-derives it, possibly differently, and names the rules it rests on so
a new CR can be checked against it.

An entry is owed whenever a change picks such a reading, and only when both
hold: the readings are observable, giving different game states or different
legal choices on a board printed cards can build, and nothing official picks
one. It lands in the same PR as the code, as a file here named by its heading's
slug, and the code site cites it by path (`docs/decisions/<slug>.md`).
Four things are not entries: a reading the CR or an official ruling forces, whose
code site cites that rule or ruling; an implementation choice no legal board can
tell apart from the alternative; a reading only a synthetic card can observe,
which goes in `docs/synthetic-readings/`; and an elision, which is a known gap
with an issue rather than a settled answer.

When `data/comprehensive-rules.txt` is updated, or a ruling lands on a question
here, re-read each entry against the new text. An entry it decides is either
confirmed, and dropped from here, or contradicted, and filed as
`rules-correctness`.

Each entry's file opens with its heading and gives:

- **Question**: what the rules leave open.
- **Rules**: the CR rules read, and the CR date they were read against.
- **Decision**: the reading parun takes.
- **Rejected**: the other readings, and why each lost.
- **Site**: the code that implements it, and the test that proves it.
- **Issue**: where it was decided.

There is no index: a file's name is its question, so list the directory, or
`grep -rl 'CR 601.2c' docs/decisions/` for the entries reading a rule.
`script/check-doc-citations.sh` fails on a cited path that does not exist.
