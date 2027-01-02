{-# LANGUAGE Safe #-}

module Parun.Types.RuleWaiver where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | The rule a Parun.Types.RulePermission lifts.
data RuleWaiver
  = -- | CR 702.3b: "can attack as though it didn't have defender".
    Defender
  | -- | CR 302.6's attack half: "can attack as though it had haste".
    AttackSickness
  | -- | CR 302.6's {T}/{Q} half: "activate abilities ... as though those creatures had haste".
    ActivationSickness
  | -- | CR 514.2: "damage isn't removed from this creature during cleanup steps".
    CleanupDamage
  | -- | CR 702.9b / 702.17b: "can block ... as though it had reach".
    FlyingEvasion
  | -- | CR 702.28b: "as though" the Blocker "had shadow", or the Attacker "didn't have" it.
    ShadowEvasion BlockRole.BlockRole
  | -- | CR 702.14c: the Keyword.Landwalk criterion lifted; Nothing is every landwalk.
    LandwalkEvasion (Maybe (Filter.Filter Keyword.Keyword))
  | -- | CR 509.1a's "must be untapped": "can block as though they were untapped".
    UntappedBlocker
  | -- | CR 509.1a's one creature per blocker: that many more; Nothing is any number.
    BlockLimit (Maybe Natural.Natural)
  | -- | CR 508.1f / 702.20b: "attacking doesn't cause it to tap", with no vigilance keyword.
    AttackTap
  | -- | CR 122.2: counters remain on it as it moves to any zone but a player's hand or library.
    CounterLoss
  | -- | CR 701.23a: its owner's search of their library may find it whatever the search asks for.
    SearchedQuality
  deriving (Eq, Ord, Show)
