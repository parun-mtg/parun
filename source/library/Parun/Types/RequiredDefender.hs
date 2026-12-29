{-# LANGUAGE Safe #-}

module Parun.Types.RequiredDefender where

import qualified Parun.Types.CardName as CardName

-- | CR 508.1d: whom a printed attacking requirement says the creature has to
-- attack, named by relation to the permanent printing it (Public Enemy).
--
-- Not a Parun.Types.PlayerRef, whose ControllerOf arm names a slot, nor a
-- Parun.Types.PlayerScope, resolved against CR 109.5's "you": a static ability
-- has no slot, and its "you" is the Aura's controller, not the enchanted
-- creature's.
--
-- An arm may name several players: a requirement naming a tied-for-the-lead
-- pair is obeyed by attacking either (Parun.Engine.AttackRequirement's
-- `admissible`).
--
-- Scryfall `o:/attacks [a-z ]{2,40} if able/ game:paper` (2026-09-05) finds no
-- printing wanting a fifth arm: every other narrowing is created by a
-- resolution (ActiveAttackRequirement) or printed as a CR 508.1c restriction
-- (Parun.Types.CombatRestriction).
data RequiredDefender
  = -- | CR 108.4 / 303.4m: the controller of the object the source is attached
    -- to. Names nobody when the source is attached to nothing, or to a player
    -- (Parun.Engine.Game.hostOf answers Nothing for both).
    ControllerOfAttached
  | -- | CR 109.5 / 102.3: an opponent of the source's controller holding the
    -- greatest life total among them (Galactus, Devourer of Worlds). Names every
    -- opponent tied for the lead, and nobody when there is no opponent left.
    OpponentWithMostLife
  | -- | CR 109.5 / 306.6: the source's controller, TOGETHER WITH the
    -- planeswalkers that player controls (Trove of Temptation's "you or a
    -- planeswalker you control"). The one arm naming permanents as well as a
    -- seat, so its filter keeps two of CR 506.3's three kinds of announcement at
    -- one seat and never a battle -- proved by
    -- data/scenarios/combat-cost/cr-508-1d-trove-of-temptation-is-obeyed-by-attacking-its-controller-s-planeswalker-not-carol.json.
    ControllerOrTheirPlaneswalkers
  | -- | CR 109.5 / 905.2b: a player the source's controller noted during the draft for cards of this name (Cogwork Tracker).
    Noted CardName.CardName
  deriving (Eq, Ord, Show)
