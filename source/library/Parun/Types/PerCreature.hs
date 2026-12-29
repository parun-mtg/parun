{-# LANGUAGE Safe #-}

module Parun.Types.PerCreature where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity

-- | CR 508.1h / 509.1d: one taxed creature's share of a cost to attack
-- (Parun.Types.AttackCost) or of a cost to block (Parun.Types.BlockCost),
-- totalled over the whole declaration. Counted carries no colour: every counted
-- share in the pool is written {X}, which is generic mana in a cost (CR
-- 107.4b).
data PerCreature
  = -- | CR 508.1h / 509.1d: a whole Parun.Types.Cost, since a share may be a
    -- sacrifice and no mana (Exalted Dragon).
    --
    -- A share whose mana is Nothing is an unpayable cost (CR 118.6), and
    -- Parun.Engine.Cost.payToll refuses the whole toll rather than treating it
    -- as {0}. No printing writes one.
    Fixed (Cost.Cost Keyword.Keyword)
  | -- | Cashed out as that many generic mana by Parun.Engine.AttackCost.costsOn
    -- and Parun.Engine.BlockCost.costsOn, LIVE at the moment CR 508.1h or CR
    -- 509.1d determines the total. The lock-in the rule then imposes belongs to
    -- Parun.Engine.Combat.declareAttackers and declareBlockers, which bind the
    -- total once, exactly as they do for Fixed.
    Counted Quantity.Quantity
  deriving (Eq, Ord, Show)
