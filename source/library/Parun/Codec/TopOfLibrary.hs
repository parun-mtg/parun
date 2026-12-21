{-# LANGUAGE Safe #-}

module Parun.Codec.TopOfLibrary where

import qualified Parun.Codec.LibraryPosition as LibraryPosition
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SideDeck as SideDeck
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.TopOfLibrary as TopOfLibrary

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be (#1464).
--
-- The depth is a full 'Parun.Codec.Quantity' rather than a bare number, so Act on
-- Impulse's three is now @{"type":"Literal","value":3}@ and Commune with Lava's X
-- is an @InSlot@ naming it.
codec :: Codec.Codec TopOfLibrary.TopOfLibrary
codec =
  Fields.object $
    TopOfLibrary.MkTopOfLibrary
      <$> Fields.required "player" PlayerRef.codec TopOfLibrary.player
      <*> Fields.required "count" Quantity.codec TopOfLibrary.count
      <*> Fields.defaulted "deck" Nothing (Common.maybe SideDeck.codec) TopOfLibrary.deck
      <*> Fields.defaulted "end" LibraryPosition.Top LibraryPosition.codec TopOfLibrary.end
