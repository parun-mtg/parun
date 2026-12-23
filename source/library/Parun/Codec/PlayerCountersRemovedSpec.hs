{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerCountersRemovedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerCountersRemoved as PlayerCountersRemoved
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCountersRemoved as PlayerCountersRemoved
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerCountersRemoved" $ do
  Spec.it s "MkPlayerCountersRemoved, every key" $
    CommonSpec.assertCodec
      s
      PlayerCountersRemoved.codec
      ( PlayerCountersRemoved.MkPlayerCountersRemoved
          { PlayerCountersRemoved.player = PlayerId.MkPlayerId 1,
            PlayerCountersRemoved.kind = PlayerCounterKind.Energy,
            PlayerCountersRemoved.amount = 3
          }
      )
      " {\"player\":1,\"kind\":\"Energy\",\"amount\":3} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PlayerCountersRemoved.codec
