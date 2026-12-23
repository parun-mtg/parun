{-# LANGUAGE Safe #-}

module Parun.Codec.RuleFamilySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RuleFamily as RuleFamily
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RuleFamily as RuleFamily

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RuleFamily" $ do
  Spec.it s "Constructed" $
    CommonSpec.assertCodec s RuleFamily.codec RuleFamily.Constructed " \"Constructed\" "
  Spec.it s "Limited" $
    CommonSpec.assertCodec s RuleFamily.codec RuleFamily.Limited " \"Limited\" "
  Spec.it s "Commander" $
    CommonSpec.assertCodec s RuleFamily.codec RuleFamily.Commander " \"Commander\" "
  Spec.it s "Brawl" $
    CommonSpec.assertCodec s RuleFamily.codec RuleFamily.Brawl " \"Brawl\" "
  Spec.it s "CommanderDraft" $
    CommonSpec.assertCodec s RuleFamily.codec RuleFamily.CommanderDraft " \"CommanderDraft\" "
