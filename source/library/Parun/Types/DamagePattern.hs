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
-- `whatSource` says WHAT the damage's source is (CR 120.1), as a Filter over its
-- characteristics: Luminesce's "black sources and red sources" is
-- `Or [HasColor Black, HasColor Red]`, and CR 609.7b's recheck is what evaluating
-- it at the event rather than at the shield's creation means. `And []` is the
-- trivial predicate, so a pattern that says nothing about the source needs no
-- "any source" arm -- ZoneChangePattern.whatObject's shape, for its reason.
-- `HeldByRecipient` in it relates the source to the damaged player, or the
-- damaged permanent's controller: Bitter Feud's "the other chosen player" is not
-- the source's own controller.
--
-- CR 614.15's "own effect(s)" is Filter.IsSource, read with the damage's source
-- as the candidate.
--
-- `whichRecipient` is the one permanent or player a shield covers (CR 615.3,
-- 615.7), Nothing meaning EVERY recipient. BAKED by the engine, never authored:
-- card data cannot name an id.
--
-- `whatRecipient` is the CARD-PRINTED half of that same question, and the two
-- are not one field: `whichRecipient` names an id the engine baked, where this
-- one describes the recipient by characteristic -- Stormwild Capridor's "dealt
-- to this creature" is `Just Filter.IsSource`, read against the candidate's own
-- source the way `whatSource` reads CR 614.15's "own effect(s)". `Just` admits only an
-- OBJECT recipient matching the filter, since a Filter describes objects and CR
-- 120.3a's player is not one. A Maybe rather than `And []`, for exactly that
-- reason: the trivial filter would otherwise have to mean "any object OR any
-- player", which is not what any other Filter position means. The damage's
-- source is its Evaluated object (CR 120.1): Well-Laid Plans' "by another
-- creature if they share a color".
--
-- `whoRecipient` is the PLAYER half of that same printed question -- CR 120.3a's
-- other kind of recipient, which no Filter can describe -- as the
-- ControllerRelation every other replacement pattern's player is. Divine
-- Deflection's "dealt to you" is `Just (Related You)`, CR 109.5's relation to the
-- row's own controller; Lightning, Army of One's "that player" is `Just (InSlot
-- thatPlayer)`, which Parun.Engine.Resolve.Arms.Objects's Effect.Replace arm
-- bakes into Among as it installs the row (CR 608.2h). A pattern saying nothing
-- about a player carries Nothing.
--
-- The two printed halves are DISJOINED rather than conjoined, and that is what
-- lets ONE shield cover a player and objects at once: Divine Deflection's "you
-- and/or permanents you control" is a single CR 615.7 shield over both, where a
-- conjunction would admit nothing at all, no recipient being both a player and an
-- object. Nothing on BOTH halves is the unrestricted pattern rather than the
-- empty disjunction -- a row saying nothing about its recipient covers every one,
-- players included -- and `whichRecipient` below is a separate conjunct that
-- narrows whatever the printed halves admit.
--
-- Read LIVE at the damage event rather than swept when the effect is created (CR
-- 611.2c), so a creature that comes under your control later is covered.
--
-- `whichSource` is the ONE object a row watches -- a prevention shield's or CR
-- 614.9's redirection (Oracle's Attendants, Mirror Strike) -- baked as an id, and two
-- unlike questions land in it: CR 609.7a's player-CHOSEN source (Healing Grace's
-- "by a source of your choice", answered when the effect is created) and CR
-- 601.2c's TARGETED one (Dovin, Hand of Control's "prevent all damage ... dealt
-- by target permanent", declared on the stack). Nothing means EVERY source, the
-- way Nothing means every recipient above, rather than an unanswered choice.
--
-- It does not replace `whatSource`: a chosen source's PROPERTIES are rechecked
-- when it would deal damage (CR 609.7b, 615.9), so a "red source of your choice"
-- writes both.
--
-- BAKED and never authored, as `whichRecipient` is; Parun.EffectLintSpec's
-- engineOnlyOffends holds the corpus to it.
-- Not fixed for the row's life: CR 400.7c and CR 609.7a's last sentence follow a
-- chosen PERMANENT SPELL onto the battlefield, so Parun.Engine.Event.Carry.carryOver
-- re-keys this field to the permanent the spell became.
--
-- `boundRecipient` is the AUTHORED half of `whichRecipient`, and the two never
-- stand together: a card cannot name an ObjectId, but it can name the SLOT its
-- own resolution filled (CR 601.2c), which is Whippoorwill's "that creature".
-- Parun.Engine.Resolve.Arms.Objects's Effect.AffectPlayers arm reads the slot, writes
-- the recipient it named into `whichRecipient` and clears this field, exactly as
-- AffectedPlayers.Named beside it turns a player reference into a seat -- so nothing
-- downstream of that arm ever reads a slot, and CR 608.2b's unfilled or illegal
-- slot stores no effect at all.
--
-- Only the CR 615.12 / 614.17 prohibitions can carry it. A prevention shield's
-- pattern is built by Parun.Engine.Resolve.Common.installDamageRow, which has
-- already baked its recipient and writes Nothing here.
--
-- `whatAmount` admits only an event whose amount compares thus with its
-- threshold, read against the row's source as the event would happen (CR
-- 614.1a): Ojer Axonil, Deepest Might's "an amount of noncombat damage less
-- than Ojer Axonil's power". Nothing admits any amount.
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
