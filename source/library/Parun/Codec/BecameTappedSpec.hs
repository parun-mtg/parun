{-# LANGUAGE Safe #-}

module Parun.Codec.BecameTappedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.BecameTapped as BecameTapped
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BecameTapped as BecameTapped
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.TapCause as TapCause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BecameTapped" $ do
  Spec.it s "MkBecameTapped, every key" $
    CommonSpec.assertCodec
      s
      BecameTapped.codec
      (BecameTapped.MkBecameTapped (ObjectId.MkObjectId 7) (PlayerId.MkPlayerId 1) TapCause.DeclaredAsAttacker)
      " {\"permanent\":7,\"tapper\":1,\"cause\":\"DeclaredAsAttacker\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s BecameTapped.codec
