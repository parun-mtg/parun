{-# LANGUAGE Safe #-}

module Parun.Codec.Create where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CreatePart as CreatePart
import qualified Parun.Codec.EntryRiders as EntryRiders
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.ShownDie as ShownDie
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Create as Create
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | A bare object keyed by the record's field names, replacing the positional
-- payload this arm used to write.
--
-- That payload was FOUR shapes: two, three or four elements, and the
-- three-element form was itself two shapes told apart by JSON TYPE, since a slot
-- name is a string and riders are an object. Independently elided keys say all
-- of it with nothing to disambiguate, and CR 111.2's creator joined them as a
-- third.
--
-- The card codec is a PARAMETER, the posture Parun.Codec.Filter takes with its
-- keyword: this arm is where card data nests inside card data, and
-- Parun.Codec.Card is what ties the knot.
--
-- Unprinted: further kinds beside a field that says something of one kind
-- alone. Refused, as Parun.Codec.CreateSpec's "rejects also beside" cases prove.
codec :: (Typeable.Typeable card, Eq card, Typeable.Typeable ability, Eq ability) => Codec.Codec card -> Codec.Codec ability -> Codec.Codec (Create.Create card ability)
codec cardCodec abilityCodec =
  Fields.objectWith alsoIsPlain $
    Create.MkCreate
      <$> Fields.required "quantity" Quantity.codec Create.quantity
      <*> Fields.required "card" cardCodec Create.card
      <*> Fields.defaulted "riders" EntryRiders.defaultValue (EntryRiders.codec abilityCodec) Create.riders
      <*> Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) Create.slot
      -- CR 111.2 under CR 109.5: elided is "you", which is all but one printing.
      <*> Fields.defaulted "creator" (PlayerRef.Relative PlayerRelation.You) PlayerRef.codec Create.creator
      <*> Fields.defaulted "linked" False Common.boolean Create.linked
      <*> Fields.defaulted "investigate" False Common.boolean Create.investigate
      <*> Fields.defaulted "die" Nothing (Common.maybe (ShownDie.codec Quantity.codec)) Create.die
      <*> Fields.defaulted "triggeredAbilitiesOf" Nothing (Common.maybe ObjectRef.codec) Create.triggeredAbilitiesOf
      <*> Fields.defaulted "individually" False Common.boolean Create.individually
      <*> Fields.defaulted "also" [] (Common.list (CreatePart.codec cardCodec)) Create.also

alsoIsPlain :: Create.Create card ability -> Either Text.Text (Create.Create card ability)
alsoIsPlain create =
  let refused field = Left (Text.pack ("Create: also beside " <> field <> " is unprinted and not supported"))
      beside
        | Foldable.null (Create.also create) = Right create
        | Create.investigate create = refused "investigate"
        | Create.individually create = refused "individually"
        | Maybe.isJust (Create.die create) = refused "die"
        | Maybe.isJust (Create.triggeredAbilitiesOf create) = refused "triggeredAbilitiesOf"
        | not (Foldable.null (EntryRiders.characteristics (Create.riders create))) = refused "characteristics"
        | Maybe.isJust (EntryRiders.attachedTo (Create.riders create)) = refused "attachedTo"
        | otherwise = Right create
   in beside
