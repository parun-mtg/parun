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
  | -- | CR 302.6's {T}/{Q} half: "you may activate abilities of creatures you control as though those creatures had haste".
    ActivationSickness
  | -- | CR 514.2: "damage isn't removed from this creature during cleanup steps".
    CleanupDamage
  | -- | CR 702.9b / 702.17b: "can block ... as though it had reach".
    FlyingEvasion
  | -- | CR 702.28b: "can block creatures with shadow as though ...", the side read otherwise: the Blocker "had shadow" (Heartwood Dryad), the Attacker "didn't have" it (Aetherflame Wall).
    ShadowEvasion BlockRole.BlockRole
  | -- | CR 702.14c: "can be blocked as though they didn't have [type]walk", the Keyword.Landwalk criterion named; Nothing is every landwalk (Staff of the Ages).
    LandwalkEvasion (Maybe (Filter.Filter Keyword.Keyword))
  | -- | CR 509.1a's "must be untapped": "can block as though they were untapped".
    UntappedBlocker
  | -- | CR 509.1a's one creature per blocker: "can block an additional creature", that many more; Nothing is "any number of creatures".
    BlockLimit (Maybe Natural.Natural)
  | -- | CR 508.1f / 702.20b: "attacking doesn't cause it to tap", vigilance's effect without the keyword.
    AttackTap
  | -- | CR 122.2: "counters remain on this creature as it moves to any zone other than a player's hand or library".
    CounterLoss
  deriving (Eq, Ord, Show)
