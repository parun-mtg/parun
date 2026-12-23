{-# LANGUAGE Safe #-}

module Parun.Codec.LifeChangeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LifeChange as LifeChange
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.StackObjectKind as StackObjectKind

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LifeChange" $ do
  -- CR 119.4.
  Spec.it s "MkLifeChange, every key" $
    CommonSpec.assertCodec
      s
      LifeChange.codec
      (LifeChange.MkLifeChange {LifeChange.player = PlayerId.MkPlayerId 0, LifeChange.amount = 3, LifeChange.first = False, LifeChange.cause = Just LifeLossCause.ByPayment, LifeChange.causedBy = Just (Cause.MkCause (PlayerId.MkPlayerId 1) (ObjectId.MkObjectId 7) Nothing (Just StackObjectKind.Spell))})
      " {\"player\":0,\"amount\":3,\"first\":false,\"cause\":\"ByPayment\",\"causedBy\":{\"controller\":1,\"source\":7,\"kind\":\"Spell\"}} "
  -- CR 119.3: a gain.
  Spec.it s "no cause writes no key" $
    CommonSpec.assertCodec
      s
      LifeChange.codec
      (LifeChange.MkLifeChange {LifeChange.player = PlayerId.MkPlayerId 0, LifeChange.amount = 3, LifeChange.first = False, LifeChange.cause = Nothing, LifeChange.causedBy = Nothing})
      " {\"player\":0,\"amount\":3,\"first\":false} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LifeChange.codec
