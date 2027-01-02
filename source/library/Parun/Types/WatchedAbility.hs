{-# LANGUAGE Safe #-}

module Parun.Types.WatchedAbility where

import qualified Parun.Types.CausingEntry as CausingEntry
import qualified Parun.Types.ChapterMoment as ChapterMoment
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

-- | Which abilities a Parun.Types.AbilityWatch watcher watches.
data WatchedAbility
  = -- | CR 715.2d: the final chapter ability of a Saga, as it triggers or resolves.
    SagaFinalChapter ChapterMoment.ChapterMoment
  | -- | CR 508.3: an ability of a creature, triggering because that creature attacked.
    CausedByOwnAttack
  | -- | CR 603.6a: a triggered ability, triggering because a permanent entered.
    CausedByEntry CausingEntry.CausingEntry
  | -- | CR 602.2b / 603.2: any ability of the bearer, activated onto the stack or triggering.
    --
    -- FirstTimeEachTurn: the turn's first, or several that triggered at once
    -- (docs/decisions/which-of-several-abilities-triggering-at-once-is-the-first.md).
    --
    -- A mana ability is none (docs/decisions/whether-a-mana-ability-is-the-first-ability-the-cosplayzer-copies.md).
    OfBearer TriggerFrequency.TriggerFrequency
  deriving (Eq, Ord, Show)
