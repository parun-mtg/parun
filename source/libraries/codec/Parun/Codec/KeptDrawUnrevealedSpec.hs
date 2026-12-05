{-# LANGUAGE Safe #-}

module Parun.Codec.KeptDrawUnrevealedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.KeptDrawUnrevealed as KeptDrawUnrevealed
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.KeptDrawUnrevealed as KeptDrawUnrevealed
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.KeptDrawUnrevealed" $ do
  Spec.it s "MkKeptDrawUnrevealed, both keys" $
    Common.assertCodec
      s
      KeptDrawUnrevealed.codec
      (KeptDrawUnrevealed.MkKeptDrawUnrevealed {KeptDrawUnrevealed.player = PlayerId.MkPlayerId 0, KeptDrawUnrevealed.under = ObjectId.MkObjectId 7})
      " {\"player\":0,\"under\":7} "
  Spec.it s "has a schema" $ Common.assertHasSchema s KeptDrawUnrevealed.codec
