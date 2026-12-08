{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.OfferCast where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Codec.CastObligation as CastObligation
import qualified Parun.Codec.CastOffer as CastOffer
import qualified Parun.Codec.CastRepetition as CastRepetition
import qualified Parun.Codec.ObjectRef as ObjectRef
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

-- | A bare object keyed by the record's field names, with the riders elided when
-- they are the default -- MoveToZone's posture with its EntryRiders.
--
-- Every key defaults, and every default is the narrow reading: the
-- resolving controller casts, they may decline, one card is cast, and the card
-- itself is what goes on the stack. A defaulted Mandatory would silently turn
-- every existing offer into an instruction, a defaulted AnyNumber would turn
-- every one of them into a repeated offer, and a defaulted True on `copied`
-- would make CR 707.12's copy of every one of them. Likewise `verb` defaults to
-- Cast, `controlWhileResolving` to no control, `slot` to binding nothing, and
-- `outsideTheGame` to the game's own objects. An offer of nothing, with neither
-- `ref` nor `outsideTheGame`, is refused.
--
-- Unprinted: an offer to cast a card as an Adventure. It is refused, and
-- Parun.Codec.OfferCastSpec's "rejects casting as an Adventure" proves the
-- refusal.
codec :: Codec.Codec OfferCast.OfferCast
codec = Fields.objectWith verbIsPrinted $ do
  ref <- Fields.optional "ref" ObjectRef.codec OfferCast.ref
  outsideTheGame <- Fields.defaulted "outsideTheGame" False Common.boolean OfferCast.outsideTheGame
  caster <- Fields.defaulted "caster" (PlayerRef.Type.Relative PlayerRelation.You) PlayerRef.codec OfferCast.caster
  optionality <- Fields.defaulted "optionality" CastObligation.Type.Optional CastObligation.codec OfferCast.optionality
  verb <- Fields.defaulted "verb" PermissionVerb.Type.Cast PermissionVerb.codec OfferCast.verb
  offer <- Fields.defaulted "offer" CastOffer.defaultValue CastOffer.codec OfferCast.offer
  repetition <- Fields.defaulted "repetition" CastRepetition.Type.Once CastRepetition.codec OfferCast.repetition
  copied <- Fields.defaulted "copied" False Common.boolean OfferCast.copied
  controlWhileResolving <- Fields.defaulted "controlWhileResolving" False Common.boolean OfferCast.controlWhileResolving
  slot <- Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) OfferCast.slot
  pure
    OfferCast.MkOfferCast
      { OfferCast.ref = ref,
        OfferCast.outsideTheGame = outsideTheGame,
        OfferCast.caster = caster,
        OfferCast.optionality = optionality,
        OfferCast.verb = verb,
        OfferCast.offer = offer,
        OfferCast.repetition = repetition,
        OfferCast.copied = copied,
        OfferCast.controlWhileResolving = controlWhileResolving,
        OfferCast.slot = slot
      }

verbIsPrinted :: OfferCast.OfferCast -> Either Text.Text OfferCast.OfferCast
verbIsPrinted offer
  | OfferCast.verb offer == PermissionVerb.Type.CastAsAdventure = Left (Text.pack "OfferCast: casting as an Adventure is unprinted and not supported")
  | OfferCast.verb offer == PermissionVerb.Type.PlayLand = Left (Text.pack "OfferCast: an offer to play a land alone is unprinted and not supported")
  | Maybe.isNothing (OfferCast.ref offer) && not (OfferCast.outsideTheGame offer) = Left (Text.pack "OfferCast: an offer needs a ref or outsideTheGame")
  | otherwise = Right offer
