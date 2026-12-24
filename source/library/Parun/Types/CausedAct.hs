{-# LANGUAGE Safe #-}

module Parun.Types.CausedAct where

import qualified Parun.Types.Designation as Designation

-- | Which act Parun.Types.ForbiddenAct's CausedTo says a spell or ability
-- can't cause a player to perform, or Parun.Types.PickedAct performs on
-- a chosen permanent.
data CausedAct
  = -- | CR 701.9: discarding a card.
    Discard
  | -- | CR 701.21: sacrificing a permanent.
    Sacrifice
  | -- | CR 701.13: exiling an object.
    Exile
  | -- | CR 701.8: destroying a permanent.
    --
    -- Unprinted: an effect saying a spell or ability can't cause a player to
    -- destroy, which no destruction reads; Parun.CardSpec's "or any
    -- destruction" lint keeps it out of card data.
    Destroy
  | -- | CR 701.60a: giving a permanent the designation (Frantic Scapegoat's
    -- "suspect one of the other creatures").
    --
    -- Unprinted: an effect saying a spell or ability can't cause a player to
    -- give one, which nothing reads; Parun.CardSpec's lint for Destroy keeps it
    -- out of card data.
    Designate Designation.Designation
  deriving (Eq, Ord, Show)
