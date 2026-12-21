{-# LANGUAGE Safe #-}

module Parun.Codec.Combat where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Codec.AttackTarget as AttackTarget
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Combat as Combat

-- | Four maps keyed by an ObjectId, which is a Natural newtype, so they take
-- 'Common.naturalMap': a JSON object keyed by the decimal id rather than an array
-- of entries, which is what keeps a written-out combat diffable.
--
-- `struckFirst` is 'Fields.required' over 'Common.maybe' rather than
-- 'Fields.defaulted', so the absent state is written as an explicit null. That
-- is load-bearing beyond taste: CR 510.4's Nothing means the first combat
-- damage step has not happened, while an empty set means it has and nobody had
-- first or double strike -- so a second combat damage step is due in one case
-- and already run in the other. An encoder folding the two together would lose
-- that, which is why it has its own case in the spec.
--
-- `defenders` is a LIST and not a set: CR 802.4 and CR 802.5 both read it in
-- APNAP order, so the order is part of the value.
codec :: Codec.Codec Combat.Combat
codec =
  Fields.object $
    Combat.MkCombat
      <$> Fields.defaulted "attackers" Map.empty (Common.naturalMap ObjectId.codec AttackTarget.codec) Combat.attackers
      <*> Fields.defaulted "blockers" Map.empty (Common.naturalMap ObjectId.codec (Common.set ObjectId.codec)) Combat.blockers
      <*> Fields.required "struckFirst" (Common.maybe (Common.set ObjectId.codec)) Combat.struckFirst
      <*> Fields.defaulted "joinedUnder" Map.empty (Common.naturalMap ObjectId.codec PlayerId.codec) Combat.joinedUnder
      <*> Fields.defaulted "attackedUnder" Map.empty (Common.naturalMap ObjectId.codec PlayerId.codec) Combat.attackedUnder
      <*> Fields.defaulted "attackedControlledBy" Map.empty (Common.naturalMap ObjectId.codec PlayerId.codec) Combat.attackedControlledBy
      <*> Fields.defaulted "attackedProtectedBy" Map.empty (Common.naturalMap ObjectId.codec PlayerId.codec) Combat.attackedProtectedBy
      <*> Fields.defaulted "attacked" Set.empty (Common.set AttackTarget.codec) Combat.attacked
      <*> Fields.defaulted "declaredAttacked" Set.empty (Common.set AttackTarget.codec) Combat.declaredAttacked
      <*> Fields.defaulted "declaredAttackedBy" Map.empty (Common.naturalMap PlayerId.codec (Common.set AttackTarget.codec)) Combat.declaredAttackedBy
      <*> Fields.defaulted "declaredAttackedThisStep" Set.empty (Common.set AttackTarget.codec) Combat.declaredAttackedThisStep
      <*> Fields.defaulted "declaredAttackers" Set.empty (Common.set ObjectId.codec) Combat.declaredAttackers
      <*> Fields.defaulted "declaredBlockers" Set.empty (Common.set ObjectId.codec) Combat.declaredBlockers
      <*> Fields.defaulted "hadToAttack" Set.empty (Common.set ObjectId.codec) Combat.hadToAttack
      <*> Fields.defaulted "blockersDeclared" False Common.boolean Combat.blockersDeclared
      <*> Fields.defaulted "attackingNothing" Set.empty (Common.set ObjectId.codec) Combat.attackingNothing
      <*> Fields.defaulted "blockingNothing" Set.empty (Common.set ObjectId.codec) Combat.blockingNothing
      <*> Fields.defaulted "removedDefending" Map.empty (Common.naturalMap ObjectId.codec PlayerId.codec) Combat.removedDefending
      <*> Fields.defaulted "defenders" [] (Common.list PlayerId.codec) Combat.defenders
      <*> Fields.defaulted "barred" [] (Common.list PlayerId.codec) Combat.barred
      <*> Fields.defaulted "bands" [] (Common.list (Common.set ObjectId.codec)) Combat.bands
      <*> Fields.defaulted "pileBlocks" Nothing (Common.maybe (Common.naturalMap ObjectId.codec (Common.set ObjectId.codec))) Combat.pileBlocks
      <*> Fields.defaulted "blockedBy" Map.empty (Common.naturalMap ObjectId.codec (Common.set ObjectId.codec)) Combat.blockedBy
