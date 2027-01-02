{-# LANGUAGE Safe #-}

module Parun.Codec.CountedLoyalty where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.VanillaCreatureToken as VanillaCreatureToken
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CountedLoyalty as CountedLoyalty

codec :: Codec.Codec CountedLoyalty.CountedLoyalty
codec =
  Fields.object $
    CountedLoyalty.MkCountedLoyalty
      <$> Fields.required "permanents" (Filter.codec Keyword.codec) CountedLoyalty.permanents
      <*> Fields.required "token" VanillaCreatureToken.codec CountedLoyalty.token
