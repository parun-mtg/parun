{-# LANGUAGE Safe #-}

module Parun.Codec.CombatPartSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CombatPart as CombatPart
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CombatPart as CombatPart

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CombatPart" $ do
  Spec.it s "BlockedCreature" $
    CommonSpec.assertCodec
      s
      CombatPart.codec
      CombatPart.BlockedCreature
      " \"BlockedCreature\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CombatPart.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CombatPart.codec
