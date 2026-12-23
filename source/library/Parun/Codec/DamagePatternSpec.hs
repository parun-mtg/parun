{-# LANGUAGE Safe #-}

module Parun.Codec.DamagePatternSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.DamagePattern as DamagePattern
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s =
  let thatPlayer = SlotName.MkSlotName (Text.pack "thatPlayer")
   in Spec.describe s "Parun.Codec.DamagePattern" $ do
        -- A named kind, no source restriction, no recipient restriction.
        Spec.it s "a named kind" $
          CommonSpec.assertCodec
            s
            DamagePattern.codec
            (DamagePattern.MkDamagePattern (Just DamageKind.Combat) (Filter.And []) Nothing Nothing Nothing Nothing Nothing Nothing)
            " {\"whichKind\":\"Combat\"} "
        -- No kind, no source, no recipient -- every field elided at its default, so
        -- the pattern matches any damage instance whatsoever.
        Spec.it s "no kind (matches any)" $
          CommonSpec.assertCodec
            s
            DamagePattern.codec
            (DamagePattern.MkDamagePattern Nothing (Filter.And []) Nothing Nothing Nothing Nothing Nothing Nothing)
            " {} "
        -- CR 614.15's keying: names the damage its own resolution is dealing, and
        -- says nothing about the kind.
        Spec.it s "the effect's own source (CR 614.15)" $
          CommonSpec.assertCodec
            s
            DamagePattern.codec
            (DamagePattern.MkDamagePattern Nothing Filter.IsSource Nothing Nothing Nothing Nothing Nothing Nothing)
            " {\"whatSource\":{\"type\":\"IsSource\"}} "
        -- The permanent a shield covers (CR 615.7's, and CR 615.3's unbounded one),
        -- baked by Resolve's prevention arms and never authored on a card.
        Spec.it s "a shielded recipient (CR 615.7)" $
          CommonSpec.assertCodec
            s
            DamagePattern.codec
            (DamagePattern.MkDamagePattern Nothing (Filter.And []) Nothing Nothing (Just (Recipient.ToCreature (ObjectId.MkObjectId 7))) Nothing Nothing Nothing)
            " {\"whichRecipient\":{\"type\":\"ToCreature\",\"value\":7}} "
        -- The recipient a CARD describes rather than one the engine baked -- Stormwild
        -- Capridor's "to this creature".
        Spec.it s "a described recipient (CR 615.1)" $
          CommonSpec.assertCodec
            s
            DamagePattern.codec
            (DamagePattern.MkDamagePattern (Just DamageKind.Noncombat) (Filter.And []) (Just Filter.IsSource) Nothing Nothing Nothing Nothing Nothing)
            " {\"whichKind\":\"Noncombat\",\"whatRecipient\":{\"type\":\"IsSource\"}} "
        -- CR 615.7's DISJOINED recipient side, both halves written: Divine
        -- Deflection's "you and/or permanents you control", where the player half is a
        -- relation rather than an id and so is authorable beside the object filter.
        Spec.it s "a described recipient covering a player too (CR 615.7)" $
          CommonSpec.assertCodec
            s
            DamagePattern.codec
            (DamagePattern.MkDamagePattern Nothing (Filter.And []) (Just (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You))) (Just (ControllerRelation.Related PlayerRelation.You)) Nothing Nothing Nothing Nothing)
            " {\"whatRecipient\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}},\"whoRecipient\":{\"type\":\"You\"}} "
        -- CR 608.2h's player by SLOT on the player half: Lightning, Army of One's
        -- "that player or a permanent that player controls".
        Spec.it s "a described recipient naming a slot's player (CR 608.2h)" $
          CommonSpec.assertCodec
            s
            DamagePattern.codec
            (DamagePattern.MkDamagePattern Nothing (Filter.And []) (Just (Filter.HeldByBound Holder.Controller thatPlayer)) (Just (ControllerRelation.InSlot thatPlayer)) Nothing Nothing Nothing Nothing)
            " {\"whatRecipient\":{\"type\":\"HeldByBound\",\"value\":{\"holder\":\"Controller\",\"slot\":\"thatPlayer\"}},\"whoRecipient\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"}} "
        -- CR 609.7a's chosen source, baked as an id by Resolve's prevention arms and
        -- never authored either -- Healing Grace's "a source of your choice", whose
        -- printed properties are none, so the trivial filter rides beside the id.
        Spec.it s "a chosen source (CR 609.7a)" $
          CommonSpec.assertCodec
            s
            DamagePattern.codec
            (DamagePattern.MkDamagePattern Nothing (Filter.And []) Nothing Nothing Nothing (Just (ObjectId.MkObjectId 9)) Nothing Nothing)
            " {\"whichSource\":9} "
        -- CR 601.2c's recipient by SLOT, the one half of this pattern's recipient side
        -- a card writes as a name rather than as a description -- Whippoorwill's "that
        -- creature". Resolve turns it into `whichRecipient` above as the effect is
        -- stored, so no stored pattern carries both.
        Spec.it s "a recipient named by slot (CR 601.2c)" $
          CommonSpec.assertCodec
            s
            DamagePattern.codec
            (DamagePattern.MkDamagePattern Nothing (Filter.And []) Nothing Nothing Nothing Nothing (Just (SlotName.MkSlotName (Text.pack "target"))) Nothing)
            " {\"boundRecipient\":\"target\"} "
        Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DamagePattern.codec
