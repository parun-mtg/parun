{-# LANGUAGE Safe #-}

module Parun.Codec.OfferCast where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Codec.CastObligation as CastObligation
import qualified Parun.Codec.CastOffer as CastOffer
import qualified Parun.Codec.CastRepetition as CastRepetition
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.OutsideOffer as OutsideOffer
import qualified Parun.Codec.PermissionVerb as PermissionVerb
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CastObligation as CastObligation.Type
import qualified Parun.Types.CastRepetition as CastRepetition.Type
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.PermissionVerb as PermissionVerb.Type
import qualified Parun.Types.PlayerRef as PlayerRef.Type
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | Every key defaults, and every default is the narrow reading: any other
-- would silently change every offer already written. An offer of nothing, with
-- neither `ref` nor `outsideTheGame`, is refused.
--
-- Unprinted: an offer to cast a card as an Adventure. Refused;
-- Parun.Codec.OfferCastSpec's "rejects casting as an Adventure" proves it.
codec :: Codec.Codec OfferCast.OfferCast
codec =
  Fields.objectWith verbIsPrinted $
    OfferCast.MkOfferCast
      <$> Fields.optional "ref" ObjectRef.codec OfferCast.ref
      <*> Fields.optional "outsideTheGame" OutsideOffer.codec OfferCast.outsideTheGame
      <*> Fields.defaulted "caster" (PlayerRef.Type.Relative PlayerRelation.You) PlayerRef.codec OfferCast.caster
      <*> Fields.defaulted "optionality" CastObligation.Type.Optional CastObligation.codec OfferCast.optionality
      <*> Fields.defaulted "verb" PermissionVerb.Type.Cast PermissionVerb.codec OfferCast.verb
      <*> Fields.defaulted "offer" CastOffer.defaultValue CastOffer.codec OfferCast.offer
      <*> Fields.defaulted "repetition" CastRepetition.Type.Once CastRepetition.codec OfferCast.repetition
      <*> Fields.defaulted "copied" False Common.boolean OfferCast.copied
      <*> Fields.defaulted "controlWhileResolving" False Common.boolean OfferCast.controlWhileResolving
      <*> Fields.defaulted "handingChoices" False Common.boolean OfferCast.handingChoices
      <*> Fields.defaulted "targeting" Nothing (Common.maybe ObjectRef.codec) OfferCast.targeting
      <*> Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) OfferCast.slot

verbIsPrinted :: OfferCast.OfferCast -> Either Text.Text OfferCast.OfferCast
verbIsPrinted offer
  | OfferCast.verb offer == PermissionVerb.Type.CastAsAdventure = Left (Text.pack "OfferCast: casting as an Adventure is unprinted and not supported")
  | OfferCast.verb offer == PermissionVerb.Type.PlayLand = Left (Text.pack "OfferCast: an offer to play a land alone is unprinted and not supported")
  | Maybe.isNothing (OfferCast.ref offer) && Maybe.isNothing (OfferCast.outsideTheGame offer) = Left (Text.pack "OfferCast: an offer needs a ref or outsideTheGame")
  | otherwise = Right offer
