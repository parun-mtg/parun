{-# LANGUAGE Safe #-}

module Parun.Codec.DeferredLotSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DeferredLot as DeferredLot
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackChoice as AttackChoice
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BlockChoice as BlockChoice
import qualified Parun.Types.DeferredLot as DeferredLot
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s =
  let lot = DeferredLot.MkDeferredLot [ObjectId.MkObjectId 7, ObjectId.MkObjectId 8]
   in Spec.describe s "Parun.Codec.DeferredLot" $ do
        Spec.it s "without riders" $
          CommonSpec.assertCodec s DeferredLot.codec (lot Nothing Nothing) " {\"tokens\":[7,8]} "
        Spec.it s "attacking Any" $
          CommonSpec.assertCodec s DeferredLot.codec (lot (Just AttackChoice.Any) Nothing) " {\"attacking\":{\"type\":\"Any\"},\"tokens\":[7,8]} "
        Spec.it s "attacking Specified" $
          CommonSpec.assertCodec s DeferredLot.codec (lot (Just (AttackChoice.Specified (AttackTarget.OfPlaneswalker (ObjectId.MkObjectId 3)))) Nothing) " {\"attacking\":{\"type\":\"Specified\",\"value\":{\"type\":\"OfPlaneswalker\",\"value\":3}},\"tokens\":[7,8]} "
        Spec.it s "attacking Under" $
          CommonSpec.assertCodec s DeferredLot.codec (lot (Just (AttackChoice.Under (PlayerId.MkPlayerId 1))) Nothing) " {\"attacking\":{\"type\":\"Under\",\"value\":1},\"tokens\":[7,8]} "
        Spec.it s "blocking AnyAttacker" $
          CommonSpec.assertCodec s DeferredLot.codec (lot Nothing (Just BlockChoice.AnyAttacker)) " {\"blocking\":{\"type\":\"AnyAttacker\"},\"tokens\":[7,8]} "
        Spec.it s "blocking SpecifiedAttacker" $
          CommonSpec.assertCodec s DeferredLot.codec (lot Nothing (Just (BlockChoice.SpecifiedAttacker (ObjectId.MkObjectId 3)))) " {\"blocking\":{\"type\":\"SpecifiedAttacker\",\"value\":3},\"tokens\":[7,8]} "
        Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DeferredLot.codec
