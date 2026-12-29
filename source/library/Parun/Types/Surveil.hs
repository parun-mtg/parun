{-# LANGUAGE Safe #-}

module Parun.Types.Surveil where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Surveil arm: who surveils, how many, and
-- the slot binding the cards it put into a graveyard, for a later clause to
-- look back at (CR 608.2c, Chandra, Chill of Compliance).
--
-- The ids bound are the ones the moves ARRIVED at (CR 400.7), so a card a
-- replacement diverted out of the graveyard is bound too, and the reader's
-- filter decides whether it went "into your graveyard".
data Surveil = MkSurveil
  { player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity,
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
