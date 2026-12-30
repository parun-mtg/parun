{-# LANGUAGE Safe #-}

module Parun.Types.LibraryPlacement where

import qualified Parun.Types.ArrangedArrival as ArrangedArrival
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | How a move settles which end of a library its cards go to (CR 401.2) and in
-- what order (CR 401.4).
--
-- A choice is made before the CR 400.7 funnel is entered:
-- Parun.Engine.Game.insertIntoZone can't prompt.
data LibraryPlacement
  = Stated LibraryPosition.LibraryPosition
  | -- | CR 608.2d: the named player chooses the end, or each moved object's owner under Nothing.
    EndChosenBy (Maybe PlayerRef.PlayerRef)
  | -- | The end is stated and the arriving cards' order random (CR 401.4), known to no player.
    --
    -- Not a shuffle (CR 701.24a): the library keeps its order, and no shuffle
    -- trigger sees this.
    RandomOrder LibraryPosition.LibraryPosition
  | -- | CR 608.2c / 608.2d: the end is stated and the payload's chooser orders the cards.
    ArrangedBy ArrangedArrival.ArrangedArrival
  | -- | CR 401.7: just beneath this many cards from the top, or the bottom of a smaller library.
    Beneath Quantity.Quantity
  | -- | CR 401.7: 'Beneath' this many or the bottom, as the owner chooses.
    BeneathOrBottom Quantity.Quantity
  deriving (Eq, Ord, Show)

-- | What a move that says nothing about an end uses.
defaultValue :: LibraryPlacement
defaultValue = Stated LibraryPosition.defaultValue
