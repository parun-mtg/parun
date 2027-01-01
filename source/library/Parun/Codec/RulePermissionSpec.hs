{-# LANGUAGE Safe #-}

module Parun.Codec.RulePermissionSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.RulePermission as RulePermission
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.CrownHeld as CrownHeld
import qualified Parun.Types.CrownMoment as CrownMoment
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RulePermission as RulePermission
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RulePermission" $ do
  -- Prison Barricade's kicked grant (CR 702.3b): "This creature".
  Spec.it s "MkRulePermission" $
    CommonSpec.assertCodec
      s
      RulePermission.codec
      (RulePermission.MkRulePermission (Affected.Matching Filter.IsSource) Nothing RuleWaiver.Defender Nothing Nothing)
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}}} "
  Spec.it s "MkRulePermission with while" $
    CommonSpec.assertCodec
      s
      RulePermission.codec
      ( RulePermission.MkRulePermission
          (Affected.Matching Filter.IsSource)
          (Just (Condition.Compares (Compares.MkCompares (Quantity.IsMonarch (CrownHeld.MkCrownHeld (SoleDesignation.Crown Crown.Monarch) (PlayerRef.Relative PlayerRelation.You) CrownMoment.Now)) Comparison.AtLeast (Quantity.Literal 1))))
          RuleWaiver.Defender
          Nothing
          Nothing
      )
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"while\":{\"type\":\"Compares\",\"value\":{\"comparison\":\"AtLeast\",\"measured\":{\"type\":\"IsMonarch\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}},\"threshold\":{\"type\":\"Literal\",\"value\":1}}}} "
  -- Instill Energy (CR 302.6): "Enchanted creature".
  Spec.it s "MkRulePermission waiving the attack half of summoning sickness" $
    CommonSpec.assertCodec
      s
      RulePermission.codec
      (RulePermission.MkRulePermission Affected.Attached Nothing RuleWaiver.AttackSickness Nothing Nothing)
      " {\"affected\":{\"type\":\"Attached\"},\"waives\":\"AttackSickness\"} "
  -- Frenzied Saddlebrute (CR 508.1b): "can attack your opponents and
  -- planeswalkers your opponents control".
  Spec.it s "MkRulePermission bound to what the creature attacks" $
    CommonSpec.assertCodec
      s
      RulePermission.codec
      ( RulePermission.MkRulePermission
          Affected.Attached
          Nothing
          RuleWaiver.AttackSickness
          (Just (AimedAt.MkAimedAt (AimedPlayers.Scoped (PlayerScope.Related PlayerRelation.Opponent)) (Set.fromList [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker]) Nothing))
          Nothing
      )
      " {\"affected\":{\"type\":\"Attached\"},\"against\":{\"defenders\":{\"type\":\"Scoped\",\"value\":{\"type\":\"Opponent\"}},\"kinds\":[\"OfPlayer\",\"OfPlaneswalker\"]},\"waives\":\"AttackSickness\"} "
  -- Dragon Hunter (CR 702.9b): "can block Dragons as though it had reach".
  Spec.it s "MkRulePermission waiving flying's evasion for some attackers" $
    CommonSpec.assertCodec
      s
      RulePermission.codec
      (RulePermission.MkRulePermission (Affected.Matching Filter.IsSource) Nothing RuleWaiver.FlyingEvasion Nothing (Just (Filter.HasSubtype (Subtype.Listed ListedSubtype.Dragon))))
      " {\"affected\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsSource\"}},\"attackers\":{\"type\":\"HasSubtype\",\"value\":\"Dragon\"},\"waives\":\"FlyingEvasion\"} "
