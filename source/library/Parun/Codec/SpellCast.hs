{-# LANGUAGE Safe #-}

module Parun.Codec.SpellCast where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Codec.ActingPermanent as ActingPermanent
import qualified Parun.Codec.Comparison as Comparison
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.Copies as Copies
import qualified Parun.Codec.PhaseSelector as PhaseSelector
import qualified Parun.Codec.TurnScope as TurnScope
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Comparison as Comparison.Type
import qualified Parun.Types.Copies as Copies
import qualified Parun.Types.SpellCast as SpellCast

-- | The first two keys are required: a cast of this spell and a cast of a
-- matching one are different cards, and so are an unscoped trigger and a scoped
-- one. The rest are elided at the default most printings write.
codec :: Codec.Codec SpellCast.SpellCast
codec =
  Fields.objectWith comparesAnOrdinal $
    SpellCast.MkSpellCast
      <$> Fields.required "spell" ActingPermanent.codec SpellCast.spell
      <*> Fields.required "scope" TurnScope.codec SpellCast.scope
      <*> Fields.defaulted "zone" Nothing (Common.maybe Zone.codec) SpellCast.zone
      <*> Fields.defaulted "ordinal" Nothing (Common.maybe Common.natural) SpellCast.ordinal
      <*> Fields.defaulted "comparison" Comparison.Type.Exactly Comparison.codec SpellCast.comparison
      <*> Fields.defaulted "phase" Nothing (Common.maybe PhaseSelector.codec) SpellCast.phase
      <*> Fields.defaulted "copies" Copies.NoCopies Copies.codec SpellCast.copies
      <*> Fields.defaulted "while" Nothing (Common.maybe Condition.codec) SpellCast.while
      <*> Fields.defaulted "thisWay" False Common.boolean SpellCast.thisWay
      <*> Fields.defaulted "additionalCost" False Common.boolean SpellCast.additionalCost

-- A comparison other than Exactly compares the cast's place with an ordinal, so
-- one beside no ordinal is a card-data mistake. An ordinal counts the turn's
-- casts without asking what was paid for each.
comparesAnOrdinal :: SpellCast.SpellCast -> Either Text.Text SpellCast.SpellCast
comparesAnOrdinal cast
  | SpellCast.comparison cast /= Comparison.Type.Exactly && Maybe.isNothing (SpellCast.ordinal cast) = Left (Text.pack "a SpellCast comparison needs an ordinal")
  | SpellCast.additionalCost cast && Maybe.isJust (SpellCast.ordinal cast) = Left (Text.pack "a SpellCast ordinal counting casts paid an additional cost for is unprinted and not supported")
  | otherwise = Right cast
