{-# LANGUAGE Safe #-}

module Parun.Types.ArtistInitials where

import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.NoteKind's ArtistInitials arm.
data ArtistInitials = MkArtistInitials
  { -- | Whose artists: the object bound here.
    object :: SlotName.SlotName,
    -- | Binds how many of the letters were noted for the first time.
    new :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
