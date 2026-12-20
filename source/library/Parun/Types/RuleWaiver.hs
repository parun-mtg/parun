{-# LANGUAGE Safe #-}

module Parun.Types.RuleWaiver where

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
  | -- | CR 702.28b: "can block creatures with shadow as though they didn't have shadow".
    ShadowEvasion
  | -- | CR 702.14c: "can block creatures with landwalk abilities as though they didn't have those abilities".
    LandwalkEvasion
  | -- | CR 509.1a's "must be untapped": "can block as though they were untapped".
    UntappedBlocker
  | -- | CR 508.1f / 702.20b: "attacking doesn't cause it to tap", vigilance's effect without the keyword.
    AttackTap
  deriving (Bounded, Enum, Eq, Ord, Show)
