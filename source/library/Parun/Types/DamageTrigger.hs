{-# LANGUAGE Safe #-}

module Parun.Types.DamageTrigger where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

-- | CR 603.2 over CR 120.1's damage: whose damage, of which kind, and to which
-- recipients, and how much of it.
data DamageTrigger = MkDamageTrigger
  { actor :: ActingPermanent.ActingPermanent,
    -- | Nothing for damage of any kind.
    kind :: Maybe DamageKind.DamageKind,
    -- | The recipients admitted, any one sufficing; empty for "deals damage" to anything.
    recipients :: Set.Set (DamageRecipient.DamageRecipient Keyword.Keyword),
    -- | How the damage the trigger event deals relates to `amount`.
    comparison :: Comparison.Comparison,
    -- | The number compared with the damage, summed over a batch (CR 603.2c); AtLeast 0 for any.
    amount :: Natural.Natural,
    -- | Whether `amount` is asked of each recipient's damage, any one sufficing, not of the sum.
    perRecipient :: Bool,
    -- | FirstTimeEachTurn: one occurrence per damager per turn, whoever the first damage reached.
    frequency :: TriggerFrequency.TriggerFrequency,
    -- | OneOrMore: one occurrence per damager per event, however many recipients (CR 603.2c).
    batching :: Batching.Batching,
    -- | Only damage a creature dealt by fighting or biting (DamageEvent.fightOrBite).
    fightOrBite :: Bool,
    -- | CR 120.6: only damage that was lethal to the creature dealt it (DamageEvent.lethal).
    lethal :: Bool
  }
  deriving (Eq, Ord, Show)
