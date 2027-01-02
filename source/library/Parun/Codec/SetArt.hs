{-# LANGUAGE Safe #-}

module Parun.Codec.SetArt where

import qualified Data.Map.Strict as Map
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.SetArt as SetArt

-- | The artists' numbers apart from the artists beside them, which keeps the web
-- client's download small.
codec :: Codec.Codec SetArt.SetArt
codec =
  Fields.object $
    (\numbers artists illustrations -> SetArt.MkSetArt {SetArt.artists = Map.fromList (zip numbers artists), SetArt.illustrations = illustrations})
      <$> Fields.required "numbers" (Common.list Common.text) (Map.keys . SetArt.artists)
      <*> Fields.required "artists" (Common.list (Common.list Common.natural)) (Map.elems . SetArt.artists)
      <*> Fields.defaulted "illustrations" Map.empty (Common.textMap id Right (Common.list Common.natural)) SetArt.illustrations
