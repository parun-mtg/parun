{-# LANGUAGE Safe #-}

module Parun.Codec.ActingPermanentSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ActingPermanent as ActingPermanent
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ActingPermanent" $ do
  Spec.it s "Self" $
    CommonSpec.assertCodec
      s
      ActingPermanent.codec
      ActingPermanent.Self
      " {\"type\":\"Self\"} "
  Spec.it s "Matching" $
    CommonSpec.assertCodec
      s
      ActingPermanent.codec
      (ActingPermanent.Matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)))
      " {\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ActingPermanent.codec
