{-# LANGUAGE Safe #-}

module Parun.Codec.CombatDeclarationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CombatDeclaration as CombatDeclaration
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CombatDeclaration as CombatDeclaration

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CombatDeclaration" $ do
  Spec.it s "Blockers" $
    CommonSpec.assertCodec
      s
      CombatDeclaration.codec
      CombatDeclaration.Blockers
      " \"Blockers\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CombatDeclaration.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CombatDeclaration.codec
