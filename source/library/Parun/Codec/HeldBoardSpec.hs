{-# LANGUAGE Safe #-}

module Parun.Codec.HeldBoardSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.HeldBoard as HeldBoard
import qualified Parun.Codec.PendingTriggerSpec as PendingTriggerSpec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.HeldBoard as HeldBoard

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.HeldBoard" $ do
  Spec.it s "a board and what it armed" $
    CommonSpec.assertCodec
      s
      (HeldBoard.codec Common.natural)
      HeldBoard.MkHeldBoard {HeldBoard.board = 5, HeldBoard.armed = [PendingTriggerSpec.state]}
      ("{\"board\":5,\"armed\":[{\"source\":{\"type\":\"OfObject\",\"value\":4},\"controller\":1,\"ability\":" <> PendingTriggerSpec.abilityJson <> ",\"since\":3,\"copies\":2}]}")
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (HeldBoard.codec Common.natural)
