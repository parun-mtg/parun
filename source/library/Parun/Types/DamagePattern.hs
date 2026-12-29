{-# LANGUAGE Safe #-}

module Parun.Types.DamagePattern where

import qualified Parun.Types.ComparedTo as ComparedTo
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SlotName as SlotName

-- | CR 614.1a / 615.1: which damage events a replacement or prevention
-- intercepts. Nothing in a field means any.
--
-- `whatSource` describes the damage's source (CR 120.1), evaluated at the event
-- rather than at the shield's creation (CR 609.7b); `And []` admits every
-- source. `HeldByRecipient` in it relates the source to the damaged player, or
-- the damaged permanent's controller: Bitter Feud's "the other chosen player"
-- is not the source's own controller. CR 614.15's "own effect(s)" is
-- Filter.IsSource, read with the damage's source as the candidate.
--
-- `whichRecipient` is the one permanent or player a shield covers (CR 615.3,
-- 615.7). BAKED by the engine, never authored: card data cannot name an id.
--
-- `whatRecipient` is the CARD-PRINTED half of that question: Stormwild
-- Capridor's "dealt to this creature" is `Just Filter.IsSource`, read against
-- the candidate's own source. `Just` admits only an OBJECT recipient, since a
-- Filter cannot describe CR 120.3a's player, which is why "any" is Nothing and
-- not `And []`. The damage's source is its Evaluated object (CR 120.1):
-- Well-Laid Plans' "by another creature if they share a color".
--
-- `whoRecipient` is the PLAYER half (CR 120.3a). Divine Deflection's "dealt to
-- you" is `Just (Related You)`, CR 109.5's relation to the row's own
-- controller; Lightning, Army of One's "that player" is `Just (InSlot
-- thatPlayer)`, which Parun.Engine.Resolve.Arms.Objects's Effect.Replace arm
-- bakes into Among as it installs the row (CR 608.2h).
--
-- The two printed halves are DISJOINED: Divine Deflection's "you and/or
-- permanents you control" is a single CR 615.7 shield over both. Nothing on
-- BOTH is the unrestricted pattern, players included, not the empty
-- disjunction. `whichRecipient` is a separate conjunct that narrows whatever
-- they admit.
--
-- Read LIVE at the damage event rather than swept when the effect is created
-- (CR 611.2c), so a creature that comes under your control later is covered.
--
-- `whichSource` is the ONE object a row watches, as an id: CR 609.7a's
-- player-CHOSEN source (Healing Grace), answered when the effect is created, or
-- CR 601.2c's TARGETED one (Dovin, Hand of Control). It does not replace
-- `whatSource`: a chosen source's PROPERTIES are rechecked when it would deal
-- damage (CR 609.7b, 615.9), so a "red source of your choice" writes both.
--
-- BAKED and never authored, as `whichRecipient` is; Parun.EffectLintSpec's
-- engineOnlyOffends holds the corpus to it. Not fixed for the row's life: a
-- chosen PERMANENT SPELL is followed onto the battlefield (CR 400.7c, 609.7a),
-- so Parun.Engine.Event.Carry.carryOver re-keys this field.
--
-- `boundRecipient` is the AUTHORED half of `whichRecipient`: the SLOT the
-- card's own resolution filled (CR 601.2c), Whippoorwill's "that creature".
-- Parun.Engine.Resolve.Arms.Objects's Effect.AffectPlayers arm writes the
-- recipient it named into `whichRecipient` and clears this field, so nothing
-- downstream reads a slot, and CR 608.2b's unfilled or illegal slot stores no
-- effect at all. Only the CR 615.12 / 614.17 prohibitions can carry it.
--
-- `whatAmount` admits only an event whose amount compares thus with its
-- threshold, read against the row's source as the event would happen (CR
-- 614.1a): Ojer Axonil, Deepest Might.
data DamagePattern = MkDamagePattern
  { whichKind :: Maybe DamageKind.DamageKind,
    whatSource :: Filter.Filter Keyword.Keyword,
    whatRecipient :: Maybe (Filter.Filter Keyword.Keyword),
    whoRecipient :: Maybe ControllerRelation.ControllerRelation,
    whichRecipient :: Maybe Recipient.Recipient,
    whichSource :: Maybe ObjectId.ObjectId,
    boundRecipient :: Maybe SlotName.SlotName,
    whatAmount :: Maybe ComparedTo.ComparedTo
  }
  deriving (Eq, Ord, Show)
