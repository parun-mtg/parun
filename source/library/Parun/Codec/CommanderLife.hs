{-# LANGUAGE Safe #-}

module Parun.Codec.CommanderLife where

import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.StartingLifeChange as StartingLifeChange
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CommanderLife as CommanderLife

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec CommanderLife.CommanderLife
codec =
  Fields.object $
    CommanderLife.MkCommanderLife
      <$> Fields.defaulted "identity" Nothing (Common.maybe (Common.set Color.codec)) CommanderLife.identity
      <*> Fields.required "change" StartingLifeChange.codec CommanderLife.change
