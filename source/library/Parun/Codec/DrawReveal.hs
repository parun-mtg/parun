{-# LANGUAGE Safe #-}

module Parun.Codec.DrawReveal where

import qualified Parun.Codec.RevealObligation as RevealObligation
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DrawReveal as DrawReveal

-- | The ordinal is elided when absent, so "each card" writes no key.
codec :: Codec.Codec DrawReveal.DrawReveal
codec =
  Fields.object $
    DrawReveal.MkDrawReveal
      <$> Fields.required "obligation" RevealObligation.codec DrawReveal.obligation
      <*> Fields.defaulted "nth" Nothing (Common.maybe Common.natural) DrawReveal.nth
