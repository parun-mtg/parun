{-# LANGUAGE Safe #-}

module Parun.Codec.ReturnEndingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ReturnEnding as ReturnEnding
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.MonarchWatch as MonarchWatch
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ReturnEnding as ReturnEnding

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ReturnEnding" $ do
  Spec.it s "Leaves" $
    CommonSpec.assertCodec
      s
      ReturnEnding.codec
      (ReturnEnding.Leaves (ObjectId.MkObjectId 3))
      " {\"type\":\"Leaves\",\"value\":3} "
  Spec.it s "OpponentCrowned" $
    CommonSpec.assertCodec
      s
      ReturnEnding.codec
      (ReturnEnding.OpponentCrowned (MonarchWatch.MkMonarchWatch {MonarchWatch.controller = PlayerId.MkPlayerId 2, MonarchWatch.due = Just (EventGroup.MkEventGroup 7)}))
      " {\"type\":\"OpponentCrowned\",\"value\":{\"controller\":2,\"due\":7}} "
  -- CR 901.11: armed undischarged, then marked with the planeswalk's group.
  Spec.it s "Planeswalked before a planeswalk" $
    CommonSpec.assertCodec
      s
      ReturnEnding.codec
      (ReturnEnding.Planeswalked Nothing)
      " {\"type\":\"Planeswalked\",\"value\":null} "
  Spec.it s "Planeswalked after one" $
    CommonSpec.assertCodec
      s
      ReturnEnding.codec
      (ReturnEnding.Planeswalked (Just (EventGroup.MkEventGroup 4)))
      " {\"type\":\"Planeswalked\",\"value\":4} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ReturnEnding.codec
