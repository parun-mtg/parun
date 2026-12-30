{-# LANGUAGE Safe #-}

module Parun.Codec.ZonePairSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ZonePair as ZonePair
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ZonePair as ZonePair

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ZonePair" $ do
  Spec.it s "HandAndGraveyard" $
    CommonSpec.assertCodec
      s
      ZonePair.codec
      ZonePair.HandAndGraveyard
      " \"HandAndGraveyard\" "
