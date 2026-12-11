{-# LANGUAGE Safe #-}

module Parun.Types.PermissionCost where

import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaValuePayment as ManaValuePayment

-- | CR 118.9: the alternative cost a CR 601.3 permission states for the card it
-- lets a player cast, paid rather than that card's mana cost. Rides the
-- permission rather than the card, for Parun.Types.ExilePlayPermission's
-- CR 118.14 reason: the same card cast any other way pays what it prints.
data PermissionCost
  = -- | CR 118.9: this mana rather than the mana cost -- an empty cost is
    -- "without paying its mana cost" (Extract Power), {2} is rule 701.65a's.
    InsteadOfManaCost ManaCost.ManaCost
  | -- | CR 118.9 / 202.3d: the mana value of the face being cast, paid as the
    -- payload says.
    PayManaValue ManaValuePayment.ManaValuePayment
  deriving (Eq, Ord, Show)
