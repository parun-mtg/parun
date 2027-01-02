{-# LANGUAGE Safe #-}

module Parun.Codec.ArtistInitials where

import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ArtistInitials as ArtistInitials

codec :: Codec.Codec ArtistInitials.ArtistInitials
codec =
  Fields.object $
    ArtistInitials.MkArtistInitials
      <$> Fields.required "object" SlotName.codec ArtistInitials.object
      <*> Fields.required "new" SlotName.codec ArtistInitials.new
