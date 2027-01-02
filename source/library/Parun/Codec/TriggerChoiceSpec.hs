{-# LANGUAGE Safe #-}

module Parun.Codec.TriggerChoiceSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TriggerChoice as TriggerChoice
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.TriggerChoice as TriggerChoice

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TriggerChoice" $ do
  Spec.it s "Chosen" $ CommonSpec.assertCodec s TriggerChoice.codec TriggerChoice.Chosen " \"Chosen\" "
  Spec.it s "SelfAttacks" $ CommonSpec.assertCodec s TriggerChoice.codec TriggerChoice.SelfAttacks " \"SelfAttacks\" "
