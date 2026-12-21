{-# LANGUAGE Safe #-}

module Parun.Codec.ZoneChange where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ZoneChange as ZoneChange

-- | The wire format is unchanged by the conversion to a bundle; what it adds is
-- the schema.
--
-- All four keys are named rather than positional, and two pairs of them share a
-- type: CR 400.7's move has a departing id and an arriving one, and a zone it
-- left and a zone it reached.
codec :: Codec.Codec ZoneChange.ZoneChange
codec =
  Fields.object $
    ZoneChange.MkZoneChange
      <$> Fields.required "departed" ObjectId.codec ZoneChange.departed
      <*> Fields.required "object" ObjectId.codec ZoneChange.object
      <*> Fields.required "from" Zone.codec ZoneChange.from
      <*> Fields.required "to" Zone.codec ZoneChange.to
