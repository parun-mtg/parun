{-# LANGUAGE Safe #-}

module Parun.Codec.RuleWaiverSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RuleWaiver as RuleWaiver
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.RuleWaiver as RuleWaiver.Type
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RuleWaiver" $ do
  Spec.it s "round trips every constructor" $ Common.assertValuesCodec s RuleWaiver.codec values
  Spec.it s "Defender" $ Common.assertCodec s RuleWaiver.codec RuleWaiver.Type.Defender " \"Defender\" "
  Spec.it s "LandwalkEvasion, every landwalk" $ Common.assertCodec s RuleWaiver.codec (RuleWaiver.Type.LandwalkEvasion Nothing) " \"LandwalkEvasion\" "
  Spec.it s "LandwalkEvasion, one landwalk" $
    Common.assertCodec s RuleWaiver.codec (RuleWaiver.Type.LandwalkEvasion (Just (Filter.HasSubtype Subtype.Island))) " {\"LandwalkEvasion\":{\"type\":\"HasSubtype\",\"value\":\"Island\"}} "
  Spec.it s "has a schema" $ Common.assertHasSchema s RuleWaiver.codec

-- | One value of every constructor, LandwalkEvasion's both shapes.
values :: [RuleWaiver.Type.RuleWaiver]
values =
  [ RuleWaiver.Type.Defender,
    RuleWaiver.Type.AttackSickness,
    RuleWaiver.Type.ActivationSickness,
    RuleWaiver.Type.CleanupDamage,
    RuleWaiver.Type.FlyingEvasion,
    RuleWaiver.Type.ShadowEvasion,
    RuleWaiver.Type.LandwalkEvasion Nothing,
    RuleWaiver.Type.LandwalkEvasion (Just (Filter.HasSubtype Subtype.Swamp)),
    RuleWaiver.Type.UntappedBlocker,
    RuleWaiver.Type.AttackTap
  ]
