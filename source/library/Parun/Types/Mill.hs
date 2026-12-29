{-# LANGUAGE Safe #-}

module Parun.Types.Mill where

import qualified Parun.Types.MillTally as MillTally
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Mill arm.
--
-- The MillTally remembers HOW MANY of the cards matched, read as
-- Quantity.InSlot (CR 729.1's "for each nonland card milled this way"); `slot`
-- remembers WHICH cards were milled (CR 701.17c), so a card wanting both writes
-- both.
--
-- `slot` binds the ids the move ARRIVED at (CR 400.7), since rule 701.17c names
-- the card in the zone it moved to; one in a hidden zone answers a question but
-- cannot be taken
-- (docs/decisions/whether-a-milled-card-hidden-in-a-library-answers.md). The
-- tally counts the pre-move ids instead, because it asks after characteristics
-- the library card had.
data Mill = MkMill
  { player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity,
    tally :: Maybe MillTally.MillTally,
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
