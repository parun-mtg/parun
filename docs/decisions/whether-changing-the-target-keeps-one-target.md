# Whether changing the target keeps one target

- **Question**: Rebound: "Change the target of target spell that targets only
  a player. The new target must be a player." Silver Wyvern says the same of
  itself and a creature. A spell can target that one player or creature
  several times (Ashling's Command, Seeds of Strength). Do all of those
  targets move to one new target, or may each move to a different one?
- **Rules**: CR 115.7a, 115.7e, 115.9c; CR of 2026-11-06. CR 115.7a asks only
  that each target change to another legal one. Torchling, "change the target
  of target spell that targets only this creature", has a ruling of
  2007-02-01: "you change all of those targets to the same new target, as long
  as it meets each of the spell's targeting conditions". Rebound and Silver
  Wyvern have none.
- **Decision**: One new target, legal for every one of those targets, as
  Torchling's ruling has it for the same wording. Where there is none, nothing
  changes.
- **Rejected**: Each target moving on its own, which is Goblin Flectomancer's
  "change the targets" (its ruling of 2006-02-01: "Each target is treated
  individually"). "The target" and "the new target" name one.
- **Site**: `Parun.Types.ChangeCount.EveryAlike`, read by
  `Parun.Engine.Resolve.Common.changeTargetsFor` and proved by the scenarios
  `cr-115-7a-rebound-moves-both-of-ashling-s-command-s-target-words-to-one-player`
  and
  `cr-115-7a-silver-wyvern-moves-all-three-of-seeds-of-strength-s-targets-to-one-creature`.
- **Issue**: #14911.
