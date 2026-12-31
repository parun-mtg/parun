{-# LANGUAGE Safe #-}

module Parun.Codec.HandedChoiceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.HandedChoice as HandedChoice
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CombatDeclaration as CombatDeclaration
import qualified Parun.Types.HandedChoice as HandedChoice

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.HandedChoice" $ do
  Spec.it s "Declaration" $
    CommonSpec.assertCodec s HandedChoice.codec (HandedChoice.Declaration CombatDeclaration.Blockers) " {\"type\":\"Declaration\",\"value\":\"Blockers\"} "
  Spec.it s "Votes" $
    CommonSpec.assertCodec s HandedChoice.codec HandedChoice.Votes " {\"type\":\"Votes\"} "
  Spec.it s "Targets" $
    CommonSpec.assertCodec s HandedChoice.codec HandedChoice.Targets " {\"type\":\"Targets\"} "
