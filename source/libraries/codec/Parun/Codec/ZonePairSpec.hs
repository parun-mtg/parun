{-# LANGUAGE Safe #-}

module Parun.Codec.ZonePairSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ZonePair as ZonePair
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.ZonePair as ZonePair

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ZonePair" $ do
  Spec.it s "HandAndGraveyard" $
    Common.assertCodec
      s
      ZonePair.codec
      ZonePair.HandAndGraveyard
      " \"HandAndGraveyard\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s ZonePair.codec
  Spec.it s "has a schema" $
    Common.assertHasSchema s ZonePair.codec
