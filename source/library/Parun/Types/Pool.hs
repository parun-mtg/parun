{-# LANGUAGE Safe #-}

module Parun.Types.Pool where

import qualified Parun.Types.GraveyardPartner as GraveyardPartner
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.ZoneScope as ZoneScope

-- | CR 115: the closed set of recipient kinds a target slot may draw from,
-- fixing both WHICH objects are candidates and HOW they are referenced
-- (Recipient.ToCreature / ToPlaneswalker / ToBattle / ToPlayer / ToObject).
--
-- It grows when the rules admit a new kind of targetable object, or a new ZONE
-- for one, never with a card's own restriction, which is the Filter's job. A
-- card can also force a union of two admitted kinds, since CR 601.2c fixes one
-- count per slot and a slot has one pool.
data Pool
  = Creatures -- CR 115.2: creatures on the battlefield (ToCreature).
  | Players -- CR 115: players still in the game (ToPlayer).
  | -- | CR 115.4: "target creature, player, planeswalker, or battle", and nothing else.
    AnyTarget
  | Permanents -- CR 110.1: permanents on the battlefield (ToObject).
  | Spells -- CR 112.1: spells on the stack (ToObject).
  | -- | CR 113.9 / 115.2 clause (b): activated and triggered abilities on the stack (ToObject).
    --
    -- A MANA ability is never a candidate, and nothing filters for one, because
    -- none is ever on the stack (CR 605.3b, 605.4a).
    Abilities
  | SpellsAndPermanents -- CR 115: spells on the stack + battlefield permanents (ToObject).
  | -- | CR 115.2 clause (b): Spells and Abilities above in one slot (ToObject).
    SpellsAndAbilities
  | -- | CR 115.2: planeswalkers (ToPlaneswalker) and players (ToPlayer) in one slot.
    --
    -- (data/scenarios/planeswalker's "spell offers neither Goblin")
    PlayersAndPlaneswalkers
  | -- | CR 115.2 clause (a): Permanents and the PermanentPartner's in one slot (CR 601.2c).
    PermanentsAnd PermanentPartner.PermanentPartner
  | -- | CR 404.1: the cards in a graveyard (ToObject), the ZoneScope saying whose (CR 400.1).
    --
    -- "Creature card" here is a Filter over an untagged card (CR 109.2), so the
    -- pool is DISJOINT from Creatures. The scope cannot be pushed down into the
    -- Filter: a card in a graveyard has no controller (CR 108.4), so
    -- Filter.HeldBy Holder.Controller is False for every one of them.
    --
    -- Unprinted: a target in a library. No pool reaches it.
    CardsInGraveyard ZoneScope.ZoneScope
  | -- | CR 406.1: the cards in the exile zone (ToObject), DISJOINT from every other pool.
    --
    -- NO ZoneScope: exile is a SHARED zone (CR 400.1), and "you own" is a
    -- Filter's job.
    --
    -- "FACE-UP" is a Filter (Filter.IsExiledFaceDown), not redundant beside
    -- CR 406.4: a foretold card's owner MAY look at it, so that rule offers it
    -- and only the Filter refuses it.
    CardsInExile
  | -- | CR 115.2 / 407: the cards in the ante (ToObject).
    CardsInAnte
  | -- | CR 402.1: the cards in the chooser's own hand (ToObject), which no opponent is shown.
    CardsInHand
  | -- | CR 115.2: CardsInGraveyard and the GraveyardPartner's candidates, each tagged as its own.
    --
    -- One slot, because the printed count covers both halves at once
    -- (CR 601.2c).
    --
    -- The Filter is asked of both halves; a card whose halves ask different
    -- things says so with Filter.IsInZone. The ZoneScope is the graveyard
    -- half's.
    CardsInGraveyardAnd GraveyardPartner.GraveyardPartner ZoneScope.ZoneScope
  deriving (Eq, Ord, Show)
