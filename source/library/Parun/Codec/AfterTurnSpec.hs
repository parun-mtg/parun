{-# LANGUAGE Safe #-}

module Parun.Codec.AfterTurnSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AfterTurn as AfterTurn
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AfterTurn as AfterTurn
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AfterTurn" $ do
  -- CR 611.2a's baked seat and the turn the duration began on. Runtime-only:
  -- the one thing that serialises this is a DelayedTrigger (CR 603.7b).
  Spec.it s "MkAfterTurn, both keys" $
    CommonSpec.assertCodec
      s
      AfterTurn.codec
      ( AfterTurn.MkAfterTurn
          { AfterTurn.player = Just (PlayerId.MkPlayerId 1),
            AfterTurn.turn = 7
          }
      )
      " {\"player\":1,\"turn\":7} "
  -- Peace Talks' "next turn", whoever takes it: the seat is omitted.
  Spec.it s "MkAfterTurn, no player" $
    CommonSpec.assertCodec s AfterTurn.codec (AfterTurn.MkAfterTurn {AfterTurn.player = Nothing, AfterTurn.turn = 7}) " {\"turn\":7} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AfterTurn.codec
