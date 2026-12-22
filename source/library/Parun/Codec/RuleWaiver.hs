{-# LANGUAGE Safe #-}

module Parun.Codec.RuleWaiver where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.Subtype as Subtype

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
      Arm.nullary "AttackTap" RuleWaiver.AttackTap,
      Arm.nullary "CounterLoss" RuleWaiver.CounterLoss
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
  RuleWaiver.CounterLoss -> "CounterLoss"

-- | One value of every waiver, in declaration order, LandwalkEvasion in both
-- shapes: the list Enum would derive, which its payload keeps it from deriving.
values :: [RuleWaiver.RuleWaiver]
values =
  [ RuleWaiver.Defender,
    RuleWaiver.AttackSickness,
    RuleWaiver.ActivationSickness,
    RuleWaiver.CleanupDamage,
    RuleWaiver.FlyingEvasion,
    RuleWaiver.ShadowEvasion,
    RuleWaiver.LandwalkEvasion Nothing,
    RuleWaiver.LandwalkEvasion (Just (Filter.Type.HasSubtype Subtype.Island)),
    RuleWaiver.UntappedBlocker,
    RuleWaiver.AttackTap,
    RuleWaiver.CounterLoss
  ]
