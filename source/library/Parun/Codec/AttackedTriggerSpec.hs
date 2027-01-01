{-# LANGUAGE Safe #-}

module Parun.Codec.AttackedTriggerSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackedTrigger as AttackedTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackCount as AttackCount
import qualified Parun.Types.AttackMeasure as AttackMeasure
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackedSubject as AttackedSubject
import qualified Parun.Types.AttackedTrigger as AttackedTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttackedTrigger" $ do
  -- Lulu, Stern Guardian's "whenever an opponent attacks you": the two keys hold
  -- DIFFERENT relations, so a codec that crossed them would not round-trip.
  Spec.it s "an attacker and an attacked subject" $
    CommonSpec.assertCodec
      s
      AttackedTrigger.codec
      (AttackedTrigger.MkAttackedTrigger (Just PlayerRelation.Opponent) (AttackedSubject.Related PlayerRelation.You (Set.singleton AttackTargetKind.OfPlayer)) Nothing)
      " {\"attacker\":\"Opponent\",\"attacked\":{\"type\":\"Related\",\"value\":{\"relation\":\"You\"}}} "
  -- Curse of Vitality's "whenever enchanted player is attacked".
  Spec.it s "no attacker writes no key" $
    CommonSpec.assertCodec
      s
      AttackedTrigger.codec
      (AttackedTrigger.MkAttackedTrigger Nothing (AttackedSubject.NamedBySource SourcePlayer.Enchanted (Set.singleton AttackTargetKind.OfPlayer)) Nothing)
      " {\"attacked\":{\"type\":\"NamedBySource\",\"value\":{\"player\":{\"type\":\"Enchanted\"}}}} "
  -- Attuma, Atlantean Warlord's "whenever one or more Merfolk you control
  -- attack a player".
  Spec.it s "a count writes its attackers" $
    CommonSpec.assertCodec
      s
      AttackedTrigger.codec
      (AttackedTrigger.MkAttackedTrigger (Just PlayerRelation.You) (AttackedSubject.Related PlayerRelation.AnyPlayer (Set.singleton AttackTargetKind.OfPlayer)) (Just (AttackCount.MkAttackCount AttackMeasure.Creatures 1 (Filter.HasSubtype (Subtype.Listed ListedSubtype.Merfolk)))))
      " {\"attacker\":\"You\",\"attacked\":{\"type\":\"Related\",\"value\":{\"relation\":\"AnyPlayer\"}},\"attackers\":{\"floor\":1,\"filter\":{\"type\":\"HasSubtype\",\"value\":\"Merfolk\"}}} "
