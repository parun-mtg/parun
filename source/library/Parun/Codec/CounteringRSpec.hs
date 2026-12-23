{-# LANGUAGE Safe #-}

module Parun.Codec.CounteringRSpec where

import qualified Data.Sequence as Seq
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CounteringR as CounteringR
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CounteringR as CounteringR
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CounteringR" $ do
  -- CR 614.1a / 701.6a: Guile's shape, with a natural standing in for the
  -- effect.
  Spec.it s "MkCounteringR" $
    CommonSpec.assertCodec
      s
      (CounteringR.codec Common.natural)
      (CounteringR.MkCounteringR (ControllerRelation.Related PlayerRelation.You) (Seq.fromList [7]))
      " {\"whose\":{\"type\":\"You\"},\"instead\":[7]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (CounteringR.codec Common.natural)
