{-# LANGUAGE Safe #-}

module Parun.Codec.CountersOnPayerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CountersOnPayer as CountersOnPayer
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CountersOnPayer as CountersOnPayer
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CountersOnPayer" $ do
  -- The Serpent Society's five poison counters.
  Spec.it s "MkCountersOnPayer" $
    CommonSpec.assertCodec
      s
      CountersOnPayer.codec
      ( CountersOnPayer.MkCountersOnPayer
          { CountersOnPayer.kind = PlayerCounterKind.Poison,
            CountersOnPayer.count = 5
          }
      )
      " {\"count\":5,\"kind\":\"Poison\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CountersOnPayer.codec
