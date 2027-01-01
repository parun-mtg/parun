{-# LANGUAGE Safe #-}

module Parun.Codec.RuleWaiverSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RuleWaiver as RuleWaiver
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.RuleWaiver as RuleWaiver.Type
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RuleWaiver" $ do
  Spec.it s "round trips every constructor" $ CommonSpec.assertValuesCodec s RuleWaiver.codec RuleWaiver.values
  Spec.it s "Defender" $ CommonSpec.assertCodec s RuleWaiver.codec RuleWaiver.Type.Defender " \"Defender\" "
  Spec.it s "ShadowEvasion" $ CommonSpec.assertCodec s RuleWaiver.codec (RuleWaiver.Type.ShadowEvasion BlockRole.Blocker) " {\"ShadowEvasion\":\"Blocker\"} "
  Spec.it s "LandwalkEvasion, every landwalk" $ CommonSpec.assertCodec s RuleWaiver.codec (RuleWaiver.Type.LandwalkEvasion Nothing) " \"LandwalkEvasion\" "
  Spec.it s "LandwalkEvasion, one landwalk" $
    CommonSpec.assertCodec s RuleWaiver.codec (RuleWaiver.Type.LandwalkEvasion (Just (Filter.HasSubtype (Subtype.Listed ListedSubtype.Island)))) " {\"LandwalkEvasion\":{\"type\":\"HasSubtype\",\"value\":\"Island\"}} "
  Spec.it s "BlockLimit, any number" $ CommonSpec.assertCodec s RuleWaiver.codec (RuleWaiver.Type.BlockLimit Nothing) " \"BlockLimit\" "
  Spec.it s "BlockLimit, two more" $ CommonSpec.assertCodec s RuleWaiver.codec (RuleWaiver.Type.BlockLimit (Just 2)) " {\"BlockLimit\":2} "
