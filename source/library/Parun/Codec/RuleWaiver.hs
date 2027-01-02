{-# LANGUAGE Safe #-}

module Parun.Codec.RuleWaiver where

import qualified Parun.Codec.BlockRole as BlockRole
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.BlockRole as BlockRole.Type
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.Subtype as Subtype

-- | Externally tagged (Arm.keyed): every waiver a bare tag, and one with a
-- payload (ShadowEvasion's side, LandwalkEvasion's one landwalk, BlockLimit's
-- number) an object keyed by its tag.
codec :: Codec.Codec RuleWaiver.RuleWaiver
codec =
  Arm.keyed
    tagOf
    [ Arm.nullary "Defender" RuleWaiver.Defender,
      Arm.nullary "AttackSickness" RuleWaiver.AttackSickness,
      Arm.nullary "ActivationSickness" RuleWaiver.ActivationSickness,
      Arm.nullary "CleanupDamage" RuleWaiver.CleanupDamage,
      Arm.nullary "FlyingEvasion" RuleWaiver.FlyingEvasion,
      Arm.payload "ShadowEvasion" BlockRole.codec RuleWaiver.ShadowEvasion (\x -> case x of RuleWaiver.ShadowEvasion y -> Just y; _ -> Nothing),
      Arm.optionalPayload "LandwalkEvasion" (Filter.codec Keyword.codec) RuleWaiver.LandwalkEvasion (\x -> case x of RuleWaiver.LandwalkEvasion y -> Just y; _ -> Nothing),
      Arm.nullary "UntappedBlocker" RuleWaiver.UntappedBlocker,
      Arm.optionalPayload "BlockLimit" Common.natural RuleWaiver.BlockLimit (\x -> case x of RuleWaiver.BlockLimit y -> Just y; _ -> Nothing),
      Arm.nullary "AttackTap" RuleWaiver.AttackTap,
      Arm.nullary "CounterLoss" RuleWaiver.CounterLoss,
      Arm.nullary "SearchedQuality" RuleWaiver.SearchedQuality
    ]

tagOf :: RuleWaiver.RuleWaiver -> String
tagOf waiver = case waiver of
  RuleWaiver.Defender -> "Defender"
  RuleWaiver.AttackSickness -> "AttackSickness"
  RuleWaiver.ActivationSickness -> "ActivationSickness"
  RuleWaiver.CleanupDamage -> "CleanupDamage"
  RuleWaiver.FlyingEvasion -> "FlyingEvasion"
  RuleWaiver.ShadowEvasion {} -> "ShadowEvasion"
  RuleWaiver.LandwalkEvasion {} -> "LandwalkEvasion"
  RuleWaiver.UntappedBlocker -> "UntappedBlocker"
  RuleWaiver.BlockLimit {} -> "BlockLimit"
  RuleWaiver.AttackTap -> "AttackTap"
  RuleWaiver.CounterLoss -> "CounterLoss"
  RuleWaiver.SearchedQuality -> "SearchedQuality"

-- | One value of every waiver, in declaration order, ShadowEvasion,
-- LandwalkEvasion and BlockLimit in both shapes: the list Enum would derive,
-- which their payloads keep it from deriving.
values :: [RuleWaiver.RuleWaiver]
values =
  [ RuleWaiver.Defender,
    RuleWaiver.AttackSickness,
    RuleWaiver.ActivationSickness,
    RuleWaiver.CleanupDamage,
    RuleWaiver.FlyingEvasion,
    RuleWaiver.ShadowEvasion BlockRole.Type.Attacker,
    RuleWaiver.ShadowEvasion BlockRole.Type.Blocker,
    RuleWaiver.LandwalkEvasion Nothing,
    RuleWaiver.LandwalkEvasion (Just (Filter.Type.HasSubtype (Subtype.Listed ListedSubtype.Island))),
    RuleWaiver.UntappedBlocker,
    RuleWaiver.BlockLimit Nothing,
    RuleWaiver.BlockLimit (Just 1),
    RuleWaiver.AttackTap,
    RuleWaiver.CounterLoss,
    RuleWaiver.SearchedQuality
  ]
