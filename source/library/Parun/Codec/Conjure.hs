{-# LANGUAGE Safe #-}

module Parun.Codec.Conjure where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CardSelection as CardSelection
import qualified Parun.Codec.ConjureCards as ConjureCards
import qualified Parun.Codec.ConjureDestination as ConjureDestination
import qualified Parun.Codec.ConjurePart as ConjurePart
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | The card codec is a PARAMETER: card data nests inside card data here, and
-- Parun.Codec.Card ties the knot.
--
-- One required "cards" key: a card the sentence names outright is the
-- one-candidate list, and a duplicate is a third shape under it, so no card
-- file can write two shapes or none.
--
-- The count is ELIDED at one: "conjure a card named Ornithopter" prints no
-- number. The selection is elided too, a card naming its card outright asking
-- neither question, and the conjurer at CR 109.5's "you". The destination has
-- no default: every conjuring card states it.
codec :: (Eq card, Typeable.Typeable card) => Codec.Codec card -> Codec.Codec (Conjure.Conjure card)
codec cardCodec =
  Fields.object $
    Conjure.MkConjure
      <$> Fields.defaulted "quantity" Conjure.defaultQuantity Quantity.codec Conjure.quantity
      <*> Fields.required "cards" (ConjureCards.codec cardCodec) Conjure.cards
      <*> Fields.defaulted "selection" Conjure.defaultSelection CardSelection.codec Conjure.selection
      <*> Fields.defaulted "drafted" False Common.boolean Conjure.drafted
      <*> Fields.required "destination" ConjureDestination.codec Conjure.destination
      <*> Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) Conjure.slot
      <*> Fields.defaulted "conjurer" (PlayerRef.Relative PlayerRelation.You) PlayerRef.codec Conjure.conjurer
      <*> Fields.defaulted "owner" Nothing (Common.maybe PlayerRef.codec) Conjure.owner
      <*> Fields.defaulted "also" [] (Common.list (ConjurePart.codec cardCodec)) Conjure.also
