{-# LANGUAGE Safe #-}

module Parun.Codec.TokenR where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Scaling as Scaling
import qualified Parun.Codec.TokenPattern as TokenPattern
import qualified Parun.Codec.TokenPlus as TokenPlus
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.TokenR as TokenR

-- | The codecs are PARAMETERS for Parun.Codec.Create's reason: `plus` is card
-- data nested inside card data.
codec :: (Typeable.Typeable card, Eq card, Typeable.Typeable effect, Eq effect) => Codec.Codec card -> Codec.Codec effect -> Codec.Codec (TokenR.TokenR card effect)
codec cardCodec effectCodec =
  Fields.object $
    TokenR.MkTokenR
      <$> Fields.required "matching" TokenPattern.codec TokenR.matching
      <*> Fields.defaulted "scaling" Nothing (Common.maybe Scaling.codec) TokenR.scaling
      <*> Fields.defaulted "plus" Nothing (Common.maybe (TokenPlus.codec cardCodec effectCodec)) TokenR.plus
      <*> Fields.defaulted "underYourControl" False Common.boolean TokenR.underYourControl
      <*> Fields.defaulted "optional" False Common.boolean TokenR.optional
