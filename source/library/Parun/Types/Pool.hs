{-# LANGUAGE Safe #-}

module Parun.Types.Pool where

import qualified Parun.Types.GraveyardPartner as GraveyardPartner
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.ZoneScope as ZoneScope

-- | CR 115: the closed set of recipient kinds a target slot may draw from, fixing
-- both WHICH objects are candidates and HOW they are referenced
-- (Recipient.ToCreature / ToPlaneswalker / ToBattle / ToPlayer / ToObject).
--
-- It grows when the rules admit a new kind of targetable object, or a new ZONE
-- for one, never with a card's own restriction, which is the Filter's job. A
-- card can also force a union of two admitted kinds, since CR 601.2c fixes one
-- count per slot and a slot has one pool.
data Pool
  = Creatures -- CR 115.2: creatures on the battlefield (ToCreature).
  | Players -- CR 115: players still in the game (ToPlayer).
  | -- | CR 115.4: "target creature, player, planeswalker, or battle" -- all four,
    -- and nothing else. "Other game objects, such as noncreature artifacts or
    -- spells, can't be chosen."
    AnyTarget
  | Permanents -- CR 110.1: permanents on the battlefield (ToObject).
  | Spells -- CR 112.1: spells on the stack (ToObject).
  | -- | CR 113.9 / 115.2 clause (b): activated and triggered abilities on the
    -- stack (ToObject), Stifle's "target activated or triggered ability". One
    -- kind alone is this pool under a Filter.IsActivatedAbility or its negation
    -- (#163), and Green Slime's "from an artifact or enchantment source" this
    -- pool under Filter.FromSource.
    --
    -- A MANA ability is never a candidate, and nothing filters for one, because
    -- none is ever on the stack (CR 605.3b, 605.4a).
    Abilities
  | SpellsAndPermanents -- CR 115: spells on the stack + battlefield permanents (ToObject).
  | -- | CR 115.2 clause (b): Spells and Abilities above in one slot (ToObject) --
    -- Radiant Performer's "target spell or ability".
    SpellsAndAbilities
  | -- | CR 115.2: planeswalkers (ToPlaneswalker) and players (ToPlayer) in one
    -- slot, Goblin War Strike's "target player or planeswalker".
    --
    -- Not CR 115.4's AnyTarget narrowed by a Filter;
    -- data/scenarios/planeswalker's "CR 115.2 a 'player or planeswalker' spell
    -- offers neither Goblin" holds the two apart.
    PlayersAndPlaneswalkers
  | -- | CR 115.2 clause (a) over Permanents: battlefield permanents (ToObject)
    -- and the PermanentPartner's candidates in one slot (CR 601.2c).
    PermanentsAnd PermanentPartner.PermanentPartner
  | -- | CR 404.1: the cards in a graveyard (ToObject) -- Raise Dead's "target
    -- creature card in your graveyard" (CR 115.2). "Creature" here is a Filter
    -- over an untagged card, CR 109.2's battlefield default not applying to
    -- text that says "card", so the pool is DISJOINT from Creatures.
    --
    -- The ZoneScope says whose graveyard (CR 400.1). It cannot be pushed down
    -- into the Filter: a card in a graveyard has no controller (CR 108.4), so
    -- Filter.HeldBy Holder.Controller is vacuously False for every one of them.
    --
    -- Unprinted: a target in a hand or a library. No pool reaches either.
    CardsInGraveyard ZoneScope.ZoneScope
  | -- | CR 406.1: the cards in the exile zone (ToObject) -- Riftsweeper's
    -- "choose target face-up exiled card". DISJOINT from every other pool.
    --
    -- NO ZoneScope: exile is a SHARED zone (CR 400.1), and "you own" (Runic
    -- Repetition) is a Filter's job.
    --
    -- "FACE-UP" is a Filter (Filter.IsExiledFaceDown), and not redundant beside
    -- CR 406.4, which the rules core applies to this pool for every card: the
    -- owner of a foretold card MAY look at it, so rule 406.4 offers it by name
    -- and Riftsweeper's own words refuse it.
    CardsInExile
  | -- | CR 115.2 / 407: the cards in the ante (ToObject), Darkpact's target.
    CardsInAnte
  | -- | CR 115.2: CardsInGraveyard above and a second zone's candidates, the
    -- GraveyardPartner, in one slot -- Savior of Ollenbock's "up to one other
    -- target creature from the battlefield or creature card from a graveyard".
    -- Each half is tagged as its own pool tags it.
    --
    -- ONE slot and not two, because the printed count covers both halves at
    -- once (CR 601.2c).
    --
    -- The Filter is asked of both halves, and a card whose halves ask different
    -- things says so with Filter.IsInZone (Sorceress's Schemes). The ZoneScope
    -- is the graveyard half's.
    CardsInGraveyardAnd GraveyardPartner.GraveyardPartner ZoneScope.ZoneScope
  deriving (Eq, Ord, Show)
