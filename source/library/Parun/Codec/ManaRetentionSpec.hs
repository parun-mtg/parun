{-# LANGUAGE Safe #-}

module Parun.Codec.ManaRetentionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaRetention as ManaRetention
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ManaRetention as ManaRetention

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaRetention" $ do
  Spec.it s "Ordinary" $
    CommonSpec.assertCodec
      s
      ManaRetention.codec
      ManaRetention.Ordinary
      " \"Ordinary\" "
  Spec.it s "UntilEndOfTurn" $
    CommonSpec.assertCodec
      s
      ManaRetention.codec
      ManaRetention.UntilEndOfTurn
      " \"UntilEndOfTurn\" "
  Spec.it s "UntilEndOfCombat" $
    CommonSpec.assertCodec
      s
      ManaRetention.codec
      ManaRetention.UntilEndOfCombat
      " \"UntilEndOfCombat\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ManaRetention.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ManaRetention.codec
