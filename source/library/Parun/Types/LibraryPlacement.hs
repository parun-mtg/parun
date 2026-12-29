{-# LANGUAGE Safe #-}

module Parun.Types.LibraryPlacement where

import qualified Parun.Types.ArrangedArrival as ArrangedArrival
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | How a move settles CR 401.2's end, and who settles CR 401.4's order: the card
-- states the end, or a player picks it.
--
-- A SIBLING of LibraryPosition rather than a third inhabitant of it, because
-- Parun.Engine.Game.insertIntoZone turns an end into an index and sits below
-- the prompt channel. The choice is made in Parun.Engine.Resolve BEFORE the CR
-- 400.7 funnel is entered.
--
-- 'EndChosenBy' naming nobody asks the OWNER and not the resolving spell's
-- controller, as the card's own text does (Aetherspouts' "its owner puts it").
data LibraryPlacement
  = Stated LibraryPosition.LibraryPosition
  | -- | CR 608.2d: the named player chooses the end, or each moved object's owner where it names nobody.
    EndChosenBy (Maybe PlayerRef.PlayerRef)
  | -- | The end is stated and the ORDER is random, so nobody arranges the cards
    -- (CR 401.4) and no player knows the order (CR 701.24a's standard).
    --
    -- NOT a shuffle: only the arriving cards are randomised, the library they
    -- join keeps its order, and nothing that triggers on a library being
    -- shuffled sees this.
    RandomOrder LibraryPosition.LibraryPosition
  | -- | CR 608.2c / 608.2d: the end is stated and the ORDER is the payload's
    -- chooser's rather than the owner's -- Agonizing Memories' "put them on top
    -- of that player's library in any order", which the caster orders.
    ArrangedBy ArrangedArrival.ArrangedArrival
  | -- | CR 401.7: just beneath this many cards from the top, or the bottom of
    -- a library holding fewer. Oust's "second from the top" is 1, Unexpectedly
    -- Absent's "just beneath the top X cards" is X.
    Beneath Quantity.Quantity
  | -- | CR 401.7 with the end left to the owner: 'Beneath' this many, or the
    -- bottom. Temporal Cleansing's "second from the top or on the bottom" is 1.
    BeneathOrBottom Quantity.Quantity
  deriving (Eq, Ord, Show)

-- | What a move that says nothing about an end uses, which is
-- 'LibraryPosition.defaultValue' stated -- see that value for the two specs that
-- observe it.
defaultValue :: LibraryPlacement
defaultValue = Stated LibraryPosition.defaultValue
