{-# LANGUAGE Safe #-}

module Parun.Codec.SetPowerToughness where

import qualified Data.Typeable as Typeable
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.SetPowerToughness as SetPowerToughness

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be (#1464). This is the one place the order of the
-- two boxes is stated, and it is now stated as key names.
codec :: (Typeable.Typeable count) => Codec.Codec count -> Codec.Codec (SetPowerToughness.SetPowerToughness count)
codec countCodec =
  Fields.object $
    SetPowerToughness.MkSetPowerToughness
      <$> Fields.required "power" countCodec SetPowerToughness.power
      <*> Fields.required "toughness" countCodec SetPowerToughness.toughness
