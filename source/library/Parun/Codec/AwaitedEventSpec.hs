{-# LANGUAGE Safe #-}

module Parun.Codec.AwaitedEventSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AwaitedEvent as AwaitedEvent
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AwaitedEvent as AwaitedEvent
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AwaitedEvent" $ do
  -- CR 610.3 / 726: the player whose opponent's crowning is awaited.
  Spec.it s "an opponent crowned" $
    CommonSpec.assertCodec
      s
      AwaitedEvent.codec
      (AwaitedEvent.OpponentCrowned (PlayerId.MkPlayerId 1))
      " {\"type\":\"OpponentCrowned\",\"value\":1} "
  Spec.it s "CR 901.11 a planeswalk" $
    CommonSpec.assertCodec
      s
      AwaitedEvent.codec
      AwaitedEvent.Planeswalked
      " {\"type\":\"Planeswalked\"} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s AwaitedEvent.codec
