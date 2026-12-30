{-# LANGUAGE Safe #-}

module Parun.Types.Surveil where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | Who surveils, how many, and the slot binding the cards put into a
-- graveyard, for a later clause to look back at (CR 608.2c).
--
-- It binds the ids the moves arrived at (CR 400.7), a card a replacement
-- diverted included, so the reader's filter must check the graveyard.
data Surveil = MkSurveil
  { player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity,
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
