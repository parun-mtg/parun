{-# LANGUAGE Safe #-}

module Parun.Codec.Sitting where

import qualified Parun.Codec.Pilot as Pilot
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Sitting as Sitting

-- | The first sitting's start defaults to 0.
codec :: Codec.Codec Sitting.Sitting
codec =
  Fields.object $
    Sitting.MkSitting
      <$> Fields.defaulted "from" 0 Common.natural Sitting.from
      <*> Fields.required "pilot" Pilot.codec Sitting.pilot
