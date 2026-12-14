{-# LANGUAGE Safe #-}

module Parun.Codec.TargetStanceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TargetStance as TargetStance
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.TargetStance as TargetStance

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TargetStance" $ do
  -- CR 115 / 101.2's prohibition, Dense Foliage's.
  Spec.it s "CantBeChosen" $
    Common.assertCodec s TargetStance.codec TargetStance.CantBeChosen " \"CantBeChosen\" "
  -- CR 601.2c's requirement, Standard Bearer's.
  Spec.it s "OneMustBeChosen" $
    Common.assertCodec s TargetStance.codec TargetStance.OneMustBeChosen " \"OneMustBeChosen\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s TargetStance.codec
  Spec.it s "has a schema" $
    Common.assertHasSchema s TargetStance.codec
