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
-- intercepts. Nothing in a field means any. Read LIVE at the damage event
-- rather than swept when the effect is created (CR 611.2c).
--
-- `whatSource` describes the damage's source (CR 120.1), as it is at the event
-- (CR 609.7b). `HeldByRecipient` in it relates the source to the damaged
-- player, or the damaged permanent's controller. CR 614.15's "own effect(s)" is
-- Filter.IsSource, read with the damage's source as the candidate.
--
-- `whatRecipient` is the printed permanent half, read against the candidate's
-- own source. `Just` admits only an OBJECT recipient, so "any" is Nothing and
-- not `And []`.
--
-- `whoRecipient` is the PLAYER half (CR 120.3a), a relation to the row's own
-- controller (CR 109.5). The two printed halves are DISJOINED: "you and/or
-- permanents you control" is a single CR 615.7 shield over both. Nothing on
-- BOTH is the unrestricted pattern, players included.
--
-- `whichRecipient` is the one permanent or player a shield covers (CR 615.3,
-- 615.7), a separate conjunct. `whichSource` is the ONE object a row watches:
-- CR 609.7a's CHOSEN source or CR 601.2c's TARGETED one. A chosen source's
-- properties are rechecked (CR 609.7b, 615.9), so a "red source of your choice"
-- writes `whatSource` too.
--
-- Both are BAKED by the engine, never authored (Parun.EffectLintSpec's
-- engineOnlyOffends). A chosen PERMANENT SPELL is followed onto the battlefield
-- (CR 400.7c, 609.7a): Parun.Engine.Event.Carry.carryOver re-keys
-- `whichSource`.
--
-- `boundRecipient` is the AUTHORED half of `whichRecipient`, a slot the card's
-- own resolution filled (CR 601.2c). Effect.AffectPlayers and Effect.Replace
-- write that recipient into `whichRecipient` and clear it, so nothing downstream
-- reads a slot, and an unfilled or illegal slot stores no effect (CR 608.2b).
-- Only a stored row and the CR 615.12 / 614.17 prohibitions can carry it.
--
-- `whatAmount` admits only an event whose amount compares thus with its
-- threshold, read against the row's source as the event would happen
-- (CR 614.1a).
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
