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
import qualified Parun.Types.Quantity as Quantity

-- | The card codec is a PARAMETER: this arm is where card data nests inside
-- card data, and Parun.Codec.Card ties the knot.
--
-- Unprinted: further kinds beside a field that says something of one kind
-- alone. Refused, as Parun.Codec.CreateSpec's "rejects also beside" cases
-- prove.
codec :: (Typeable.Typeable card, Eq card, Typeable.Typeable ability, Eq ability) => Codec.Codec card -> Codec.Codec ability -> Codec.Codec (Create.Create card ability)
codec cardCodec abilityCodec =
  Fields.objectWith printable $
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
      <*> Fields.defaulted "named" False Common.boolean Create.named
      <*> Fields.defaulted "alsoCommander" False Common.boolean Create.alsoCommander

printable :: Create.Create card ability -> Either Text.Text (Create.Create card ability)
printable create =
  let refused field = Left (Text.pack ("Create: also beside " <> field <> " is unprinted and not supported"))
      beside
        | Create.named create && Create.quantity create /= Quantity.Literal 1 = Left (Text.pack "Create: named beside a quantity other than 1 is unprinted and not supported")
        | Foldable.null (Create.also create) = Right create
        | Create.investigate create = refused "investigate"
        | Create.individually create = refused "individually"
        | Create.named create = refused "named"
        | Create.alsoCommander create = refused "alsoCommander"
        | Maybe.isJust (Create.die create) = refused "die"
        | Maybe.isJust (Create.triggeredAbilitiesOf create) = refused "triggeredAbilitiesOf"
        | not (Foldable.null (EntryRiders.characteristics (Create.riders create))) = refused "characteristics"
        | Maybe.isJust (EntryRiders.attachedTo (Create.riders create)) = refused "attachedTo"
        | otherwise = Right create
   in beside
