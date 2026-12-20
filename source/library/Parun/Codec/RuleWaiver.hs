{-# LANGUAGE Safe #-}

module Parun.Codec.RuleWaiver where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.RuleWaiver as RuleWaiver

-- | Externally tagged (Arm.keyed): every waiver a bare tag, and LandwalkEvasion
-- naming one landwalk an object keyed by its tag.
codec :: Codec.Codec RuleWaiver.RuleWaiver
codec =
  Arm.keyed
    tagOf
    [ Arm.nullary "Defender" RuleWaiver.Defender,
      Arm.nullary "AttackSickness" RuleWaiver.AttackSickness,
      Arm.nullary "ActivationSickness" RuleWaiver.ActivationSickness,
      Arm.nullary "CleanupDamage" RuleWaiver.CleanupDamage,
      Arm.nullary "FlyingEvasion" RuleWaiver.FlyingEvasion,
      Arm.nullary "ShadowEvasion" RuleWaiver.ShadowEvasion,
      Arm.optionalPayload "LandwalkEvasion" (Filter.codec Keyword.codec) RuleWaiver.LandwalkEvasion (\x -> case x of RuleWaiver.LandwalkEvasion y -> Just y; _ -> Nothing),
      Arm.nullary "UntappedBlocker" RuleWaiver.UntappedBlocker,
      Arm.nullary "AttackTap" RuleWaiver.AttackTap
    ]

tagOf :: RuleWaiver.RuleWaiver -> String
tagOf waiver = case waiver of
  RuleWaiver.Defender -> "Defender"
  RuleWaiver.AttackSickness -> "AttackSickness"
  RuleWaiver.ActivationSickness -> "ActivationSickness"
  RuleWaiver.CleanupDamage -> "CleanupDamage"
  RuleWaiver.FlyingEvasion -> "FlyingEvasion"
  RuleWaiver.ShadowEvasion -> "ShadowEvasion"
  RuleWaiver.LandwalkEvasion {} -> "LandwalkEvasion"
  RuleWaiver.UntappedBlocker -> "UntappedBlocker"
  RuleWaiver.AttackTap -> "AttackTap"
