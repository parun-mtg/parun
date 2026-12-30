{-# LANGUAGE Safe #-}

module Parun.Codec.AttackTargetKindSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackTargetKind as AttackTargetKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackTargetKind as AttackTargetKind

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttackTargetKind" $ do
  Spec.it s "OfPlayer" $
    CommonSpec.assertCodec
      s
      AttackTargetKind.codec
      AttackTargetKind.OfPlayer
      " \"OfPlayer\" "
  Spec.it s "OfPlaneswalker" $
    CommonSpec.assertCodec
      s
      AttackTargetKind.codec
      AttackTargetKind.OfPlaneswalker
      " \"OfPlaneswalker\" "
  Spec.it s "OfBattle" $
    CommonSpec.assertCodec
      s
      AttackTargetKind.codec
      AttackTargetKind.OfBattle
      " \"OfBattle\" "
