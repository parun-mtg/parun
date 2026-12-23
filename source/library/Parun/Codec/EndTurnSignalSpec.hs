{-# LANGUAGE Safe #-}

module Parun.Codec.EndTurnSignalSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.EndTurnSignal as EndTurnSignal
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EndTurnSignal as EndTurnSignal

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EndTurnSignal" $ do
  Spec.it s "Running" $
    CommonSpec.assertCodec
      s
      EndTurnSignal.codec
      EndTurnSignal.Running
      " \"Running\" "
  -- CR 725.1f: raised means no player gets priority for the rest of the process,
  -- so a state written out mid-process has to say which of the two it is in.
  Spec.it s "Ended" $
    CommonSpec.assertCodec
      s
      EndTurnSignal.codec
      EndTurnSignal.Ended
      " \"Ended\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s EndTurnSignal.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s EndTurnSignal.codec
