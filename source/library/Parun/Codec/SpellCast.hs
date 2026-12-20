{-# LANGUAGE ApplicativeDo #-}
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

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be. The first two keys are required: a cast of
-- this spell and a cast of a matching one are different cards, and so are an
-- unscoped trigger and a scoped one, not defaulted ones. The zone and the ordinal are
-- elided instead, because a trigger that names neither is what almost every
-- printing writes, and the phase, the copy choice and the while for the same
-- reason, and the comparison, which reads nothing without an ordinal.
codec :: Codec.Codec SpellCast.SpellCast
codec = Fields.objectWith comparesAnOrdinal $ do
  spell <- Fields.required "spell" ActingPermanent.codec SpellCast.spell
  scope <- Fields.required "scope" TurnScope.codec SpellCast.scope
  zone <- Fields.defaulted "zone" Nothing (Common.maybe Zone.codec) SpellCast.zone
  ordinal <- Fields.defaulted "ordinal" Nothing (Common.maybe Common.natural) SpellCast.ordinal
  comparison <- Fields.defaulted "comparison" Comparison.Type.Exactly Comparison.codec SpellCast.comparison
  phase <- Fields.defaulted "phase" Nothing (Common.maybe PhaseSelector.codec) SpellCast.phase
  copies <- Fields.defaulted "copies" Copies.NoCopies Copies.codec SpellCast.copies
  while_ <- Fields.defaulted "while" Nothing (Common.maybe Condition.codec) SpellCast.while
  pure SpellCast.MkSpellCast {SpellCast.spell = spell, SpellCast.scope = scope, SpellCast.zone = zone, SpellCast.ordinal = ordinal, SpellCast.comparison = comparison, SpellCast.phase = phase, SpellCast.copies = copies, SpellCast.while = while_}

-- A comparison other than Exactly compares the cast's place with an ordinal, so
-- one beside no ordinal is a card-data mistake.
comparesAnOrdinal :: SpellCast.SpellCast -> Either Text.Text SpellCast.SpellCast
comparesAnOrdinal cast
  | SpellCast.comparison cast /= Comparison.Type.Exactly && Maybe.isNothing (SpellCast.ordinal cast) = Left (Text.pack "a SpellCast comparison needs an ordinal")
  | otherwise = Right cast
