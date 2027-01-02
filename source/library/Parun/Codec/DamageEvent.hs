{-# LANGUAGE Safe #-}

module Parun.Codec.DamageEvent where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.DamageKind as DamageKind
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.Recipient as Recipient
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.Supertype as Supertype
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.SlotName as SlotName

codec :: Codec.Codec DamageEvent.DamageEvent
codec =
  Fields.object $
    DamageEvent.MkDamageEvent
      <$> Fields.required "source" ObjectId.codec DamageEvent.source
      <*> Fields.required "target" Recipient.codec DamageEvent.target
      <*> Fields.required "amount" Common.natural DamageEvent.amount
      <*> Fields.defaulted "excess" 0 Common.natural DamageEvent.excess
      <*> Fields.defaulted "dealtByDeathtouch" False Common.boolean DamageEvent.dealtByDeathtouch
      <*> Fields.defaulted "dealtByInfect" False Common.boolean DamageEvent.dealtByInfect
      <*> Fields.defaulted "dealtByWither" False Common.boolean DamageEvent.dealtByWither
      <*> Fields.defaulted "dealtByToxic" 0 Common.natural DamageEvent.dealtByToxic
      -- CR 702.15b's answer is a player or nobody, so Nothing (no lifelink at deal
      -- time) is what an absent key means.
      <*> Fields.defaulted "dealtByLifelink" Nothing (Common.maybe PlayerId.codec) DamageEvent.dealtByLifelink
      -- CR 702.76a and CR 702.173a: three deal-time reads about the SOURCE, each
      -- defaulted to the answer an absent key gives -- nobody controlled it, it had
      -- no creature types, it was no commander.
      <*> Fields.defaulted "dealtByController" Nothing (Common.maybe PlayerId.codec) DamageEvent.dealtByController
      <*> Fields.defaulted "dealtByCreatureTypes" Set.empty (Common.set Subtype.codec) DamageEvent.dealtByCreatureTypes
      <*> Fields.defaulted "dealtByCommander" False Common.boolean DamageEvent.dealtByCommander
      <*> Fields.defaulted "dealtByCardTypes" Set.empty (Common.set CardType.codec) DamageEvent.dealtByCardTypes
      <*> Fields.defaulted "dealtBySupertypes" Set.empty (Common.set Supertype.codec) DamageEvent.dealtBySupertypes
      <*> Fields.defaulted "dealtByColors" Set.empty (Common.set Color.codec) DamageEvent.dealtByColors
      <*> Fields.defaulted "dealtByNames" Set.empty (Common.set CardName.codec) DamageEvent.dealtByNames
      <*> Fields.defaulted "dealtFromZone" Nothing (Common.maybe Zone.codec) DamageEvent.dealtFromZone
      <*> Fields.defaulted "dealtByTargets" Map.empty (Common.textMap SlotName.unwrap (Right . SlotName.MkSlotName) (Common.set Recipient.codec)) DamageEvent.dealtByTargets
      <*> Fields.defaulted "causeTargets" Map.empty (Common.textMap SlotName.unwrap (Right . SlotName.MkSlotName) (Common.set Recipient.codec)) DamageEvent.causeTargets
      <*> Fields.defaulted "recipientCardTypes" Set.empty (Common.set CardType.codec) DamageEvent.recipientCardTypes
      <*> Fields.defaulted "recipientController" Nothing (Common.maybe PlayerId.codec) DamageEvent.recipientController
      <*> Fields.defaulted "recipientToughness" Nothing (Common.maybe Common.integer) DamageEvent.recipientToughness
      <*> Fields.required "kind" DamageKind.codec DamageEvent.kind
      <*> Fields.defaulted "unpreventable" False Common.boolean DamageEvent.unpreventable
      <*> Fields.defaulted "dealtBySquirrellink" False Common.boolean DamageEvent.dealtBySquirrellink
      <*> Fields.defaulted "dealtByProliferatelink" False Common.boolean DamageEvent.dealtByProliferatelink
      <*> Fields.defaulted "dealtByOnionfect" False Common.boolean DamageEvent.dealtByOnionfect
      <*> Fields.defaulted "psychic" False Common.boolean DamageEvent.psychic
      <*> Fields.defaulted "fightOrBite" False Common.boolean DamageEvent.fightOrBite
      <*> Fields.defaulted "lethal" False Common.boolean DamageEvent.lethal
