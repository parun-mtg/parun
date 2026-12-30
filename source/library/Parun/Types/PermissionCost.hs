{-# LANGUAGE Safe #-}

module Parun.Types.PermissionCost where

import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaValuePayment as ManaValuePayment

-- | CR 118.9: the alternative cost a CR 601.3 permission states for the card it
-- lets a player cast. Rides the permission: the same card cast any other way
-- pays what it prints.
data PermissionCost
  = -- | CR 118.9: this mana instead; an empty cost is "without paying its mana cost".
    InsteadOfManaCost ManaCost.ManaCost
  | -- | CR 118.9 / 202.3d: the mana value of the face being cast, paid as the payload says.
    PayManaValue ManaValuePayment.ManaValuePayment
  deriving (Eq, Ord, Show)
