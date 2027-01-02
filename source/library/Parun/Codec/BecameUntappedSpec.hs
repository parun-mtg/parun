{-# LANGUAGE Safe #-}

module Parun.Codec.BecameUntappedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.BecameUntapped as BecameUntapped
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BecameUntapped as BecameUntapped
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BecameUntapped" $ do
  Spec.it s "MkBecameUntapped, every key" $
    CommonSpec.assertCodec
      s
      BecameUntapped.codec
      (BecameUntapped.MkBecameUntapped (ObjectId.MkObjectId 7) (PlayerId.MkPlayerId 1))
      " {\"permanent\":7,\"untapper\":1} "
