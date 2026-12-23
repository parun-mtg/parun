{-# LANGUAGE Safe #-}

module Parun.Codec.EnclosingEventSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EnclosingEvent as EnclosingEvent
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DestructionCause as DestructionCause
import qualified Parun.Types.EnclosingEvent as EnclosingEvent
import qualified Parun.Types.ObjectId as ObjectId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EnclosingEvent" $ do
  Spec.it s "a board and a cause" $
    CommonSpec.assertCodec
      s
      (EnclosingEvent.codec Common.natural)
      EnclosingEvent.MkEnclosingEvent {EnclosingEvent.board = 3, EnclosingEvent.cause = DestructionCause.ByEffect, EnclosingEvent.departed = Set.empty}
      " { \"board\": 3, \"cause\": \"ByEffect\" } "
  Spec.it s "what the event has taken off the battlefield" $
    CommonSpec.assertCodec
      s
      (EnclosingEvent.codec Common.natural)
      EnclosingEvent.MkEnclosingEvent {EnclosingEvent.board = 3, EnclosingEvent.cause = DestructionCause.ByEffect, EnclosingEvent.departed = Set.singleton (ObjectId.MkObjectId 4)}
      " { \"board\": 3, \"cause\": \"ByEffect\", \"departed\": [4] } "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (EnclosingEvent.codec Common.natural)
