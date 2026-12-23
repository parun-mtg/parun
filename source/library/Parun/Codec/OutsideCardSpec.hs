{-# LANGUAGE Safe #-}

module Parun.Codec.OutsideCardSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.OutsideCard as OutsideCard
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.PrintingId as PrintingId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.OutsideCard" $ do
  Spec.it s "InPool" $
    CommonSpec.assertCodec
      s
      OutsideCard.codec
      (OutsideCard.InPool (PrintingId.MkPrintingId 3))
      " {\"type\":\"InPool\",\"value\":3} "
  Spec.it s "InAnotherGame" $
    CommonSpec.assertCodec
      s
      OutsideCard.codec
      (OutsideCard.InAnotherGame (ObjectId.MkObjectId 7))
      " {\"type\":\"InAnotherGame\",\"value\":7} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s OutsideCard.codec
