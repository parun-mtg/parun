{-# LANGUAGE Safe #-}

module Parun.Types.BecomesTargetedTrigger where

import qualified Data.Set as Set
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.TargetedSubject as TargetedSubject
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.Zone as Zone

-- | CR 601.2c: which targets becoming targets fire the ability, by which
-- announcement road, per target or per batch (CR 603.2c), whether only the
-- first such targeting this turn counts, and whether only a keyword's ability
-- (CR 702.165a's backup) or an object a Filter admits does.
data BecomesTargetedTrigger = MkBecomesTargetedTrigger
  { -- | Which targets it watches, a permanent read off CR 603.10's sample of the battlefield.
    subject :: TargetedSubject.TargetedSubject,
    -- | How the TARGETING object's controller (CR 405.4) stands to CR 109.5's "you".
    relation :: PlayerRelation.PlayerRelation,
    -- | Which of CR 601.2c's announcement roads; every kind is "a spell or ability".
    kinds :: Set.Set StackObjectKind.StackObjectKind,
    -- | Once per target, or once for the whole announcement.
    batching :: Batching.Batching,
    -- | CR 115.1: the zones a Matching subject's object is read in; a Self subject ignores it.
    zones :: Set.Set Zone.Zone,
    -- | CR 207.2c: whether only an object's first admitted targeting each turn counts.
    frequency :: TriggerFrequency.TriggerFrequency,
    -- | CR 702.165a: only an ability a keyword of this family represents; Nothing is any source.
    sourceKeyword :: Maybe KeywordFamily.KeywordFamily,
    -- | CR 115.1b: only a targeting object the Filter admits, as it stood then; Nothing admits any.
    --
    -- That is the stack object, so an ability's CR 113.7 source is read through
    -- Filter.FromSource.
    sourceFilter :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 115.7: exempts a target changed by a source the Filter admits; Nothing exempts none.
    exceptChangedBy :: Maybe (Filter.Filter Keyword.Keyword),
    -- | Whether only a target a player chose counts (BecameTarget.chosen).
    chosenOnly :: Bool
  }
  deriving (Eq, Ord, Show)

-- | "Whenever this permanent becomes the target of a spell or ability": the
-- bearer, any player's, either road, once per announcement. The codec's
-- defaults.
defaultValue :: BecomesTargetedTrigger
defaultValue =
  MkBecomesTargetedTrigger
    { subject = TargetedSubject.Permanent ActingPermanent.Self,
      relation = PlayerRelation.AnyPlayer,
      kinds = Set.fromList [minBound .. maxBound],
      batching = Batching.EachOccurrence,
      zones = Set.singleton Zone.Battlefield,
      frequency = TriggerFrequency.EveryTime,
      sourceKeyword = Nothing,
      sourceFilter = Nothing,
      exceptChangedBy = Nothing,
      chosenOnly = False
    }

-- | "Whenever a [permanent] becomes the target of a spell or ability": a
-- permanent the Filter admits, once per permanent.
matching :: Filter.Filter Keyword.Keyword -> BecomesTargetedTrigger
matching f = defaultValue {subject = TargetedSubject.Permanent (ActingPermanent.Matching f)}
