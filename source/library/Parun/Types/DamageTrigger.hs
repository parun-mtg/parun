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
    -- | The recipients admitted, any one sufficing; empty for "deals damage"
    -- to anything, which is also what makes one damage event one occurrence
    -- per damager (CR 603.2c).
    recipients :: Set.Set (DamageRecipient.DamageRecipient Keyword.Keyword),
    -- | How the damage the trigger event deals relates to `amount`: AtLeast for
    -- Spinneret and Spiderling's "deals 4 or more damage", Exactly for Ghyrson
    -- Starn, Kelermorph's "deals exactly 1 damage".
    comparison :: Comparison.Comparison,
    -- | The number compared with, the damage summed over a batch the recipients
    -- leave whole (CR 603.2c); AtLeast 0 for any amount.
    amount :: Natural.Natural,
    -- | Whether `amount` is asked of the damage dealt to each recipient, any one
    -- sufficing, rather than of the sum: Matoc, Lavamancer's "if at least one
    -- permanent or player was dealt exactly 2 of that damage".
    perRecipient :: Bool,
    -- | FirstTimeEachTurn for Stensia's "for the first time each turn": one
    -- occurrence per damager per turn, whichever recipients the first damage
    -- reached.
    frequency :: TriggerFrequency.TriggerFrequency,
    -- | OneOrMore for Briarbridge Patrol's "to one or more creatures": one
    -- occurrence per damager per damage event, however many recipients it
    -- reached (CR 603.2c).
    batching :: Batching.Batching
  }
  deriving (Eq, Ord, Show)
