{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerRelationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerRelation" $ do
  Spec.it s "You" $
    CommonSpec.assertCodec
      s
      PlayerRelation.codec
      PlayerRelation.You
      " \"You\" "
  Spec.it s "Opponent" $
    CommonSpec.assertCodec
      s
      PlayerRelation.codec
      PlayerRelation.Opponent
      " \"Opponent\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PlayerRelation.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PlayerRelation.codec
