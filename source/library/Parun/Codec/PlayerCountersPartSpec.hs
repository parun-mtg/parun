{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerCountersPartSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerCountersPart as PlayerCountersPart
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCountersPart as PlayerCountersPart
import qualified Parun.Types.Quantity as Quantity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerCountersPart" $ do
  Spec.it s "MkPlayerCountersPart" $
    CommonSpec.assertCodec
      s
      PlayerCountersPart.codec
      ( PlayerCountersPart.MkPlayerCountersPart
          { PlayerCountersPart.kind = PlayerCounterKind.Poison,
            PlayerCountersPart.quantity = Quantity.Literal 1
          }
      )
      " {\"kind\":\"Poison\",\"quantity\":{\"type\":\"Literal\",\"value\":1}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PlayerCountersPart.codec
