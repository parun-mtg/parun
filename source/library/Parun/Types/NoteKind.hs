{-# LANGUAGE Safe #-}

module Parun.Types.NoteKind where

import qualified Parun.Types.ArtistInitials as ArtistInitials
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.KeptNote as KeptNote
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | CR 607.2e: what an ability notes, for its source or on its controller's list.
data NoteKind
  = -- | CR 602.2b: the type and amount of mana spent to activate this ability.
    ManaSpent
  | -- | A number, replacing the last (CR 607.2e) or added to the player's total (CR 607.1).
    Number Quantity.Quantity (Maybe PlayerRef.PlayerRef)
  | -- | The first letter of each of an object's artists.
    ArtistInitials ArtistInitials.ArtistInitials
  | -- | A note on the controller's list of this name, for the rest of the game.
    InGame CardName.CardName KeptNote.KeptNote
  deriving (Eq, Ord, Show)
