{-# LANGUAGE Safe #-}

module Parun.Types.AlternativeCost where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaValuePayment as ManaValuePayment

-- | CR 118.9: one alternative cost a face prints, which its controller may pay
-- rather than the spell's mana cost, and the condition, if any, rule 611.3a
-- re-reads for that permission.
--
-- CR 604.7 forbids answering the condition from an object's last known
-- information.
data AlternativeCost = MkAlternativeCost
  { condition :: Maybe Condition.Condition,
    cost :: Cost.Cost Keyword.Keyword,
    -- | CR 118.9 / 202.3: pays the spell's mana value so, in place of `cost`'s mana; Nothing for no such cost.
    payingManaValue :: Maybe ManaValuePayment.ManaValuePayment,
    -- | CR 601.2h: the only mana that may pay this cost; Nothing for any.
    spendOnly :: Maybe ManaSpecification.ManaSpecification
  }
  deriving (Eq, Ord, Show)
