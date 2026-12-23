{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerCountersSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerCounters as PlayerCounters
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounters as PlayerCounters
import qualified Parun.Types.PlayerCountersPart as PlayerCountersPart
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerCounters" $ do
  -- GainPlayerCounters' payload. Only the further kinds are optional.
  Spec.it s "MkPlayerCounters, one kind" $
    CommonSpec.assertCodec
      s
      PlayerCounters.codec
      ( PlayerCounters.MkPlayerCounters
          { PlayerCounters.player = PlayerRef.Relative PlayerRelation.You,
            PlayerCounters.kind = PlayerCounterKind.Rad,
            PlayerCounters.quantity = Quantity.Literal 2,
            PlayerCounters.also = []
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"kind\":\"Rad\",\"quantity\":{\"type\":\"Literal\",\"value\":2}} "
  Spec.it s "MkPlayerCounters, further kinds" $
    CommonSpec.assertCodec
      s
      PlayerCounters.codec
      ( PlayerCounters.MkPlayerCounters
          { PlayerCounters.player = PlayerRef.Relative PlayerRelation.You,
            PlayerCounters.kind = PlayerCounterKind.Rad,
            PlayerCounters.quantity = Quantity.Literal 2,
            PlayerCounters.also = [PlayerCountersPart.MkPlayerCountersPart PlayerCounterKind.Poison (Quantity.Literal 1)]
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"kind\":\"Rad\",\"quantity\":{\"type\":\"Literal\",\"value\":2},\"also\":[{\"kind\":\"Poison\",\"quantity\":{\"type\":\"Literal\",\"value\":1}}]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PlayerCounters.codec
