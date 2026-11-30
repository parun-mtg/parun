{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.PermissionLimit where

import qualified Data.Data as Data

-- | CR 601.3: how often a permission an effect grants may be used. Johann,
-- Apprentice Sorcerer's "Once each turn, you may cast an instant or sorcery
-- spell from the top of your library" is OnceEachTurn; Future Sight's
-- unrestricted sentence is Unlimited.
--
-- Carried by the permission itself (Parun.Types.CastFromZone.limit), because CR
-- 601.3 supplies no default budget: nothing in the rules counts how often a
-- permission has been used, so an effect that prints a limit is the only thing
-- that can say there is one.
--
-- Also the budget on a CR 706.2 die-roll modifier (Parun.Types.ModifiedRoll's
-- `limit`, Night Shift of the Living Dead's "Do this only once each turn"),
-- spent in Parun.Types.TurnRegisters.rollModifiersUsedThisTurn, and on a CR
-- 118.9 grant (Parun.Types.FreeCast's `limit`, Warped Space's "Once each
-- turn"), spent in Parun.Types.TurnRegisters.freeCastsUsedThisTurn.
--
-- The CASTING-side twin of Parun.Types.ActivationRestriction's TimesEachTurn,
-- and deliberately a separate type rather than that one reused: CR 602.5b's
-- rider is one clause of a list an activated ability prints about itself, while
-- this is a field of a permission, and the two vocabularies share nothing else.
--
-- A sum type rather than a Bool or a Maybe Natural: no boolean blindness, and a
-- budget of two would want a card to state it -- Scryfall
-- @o:"twice each turn" o:cast@, 2026-09-20, one hit, and it budgets loyalty
-- abilities rather than a cast (Urza, Planeswalker).
data PermissionLimit
  = -- | No printed budget: the permission applies whenever it otherwise would
    -- (Future Sight, Garruk's Horde, Yawgmoth's Will).
    Unlimited
  | -- | "Once each turn": one use per turn, reset at the turn handoff
    -- (Parun.Engine.Engine.beginTurnOf), which is the whole of "each turn". The
    -- memory is Parun.Types.TurnRegisters.castPermissionsUsedThisTurn, keyed by the
    -- object granting the permission for CR 602.5b's reason its activation-side
    -- twin is: the budget is the ability's and survives a change of control.
    OnceEachTurn
  | -- | "Once during each of your turns" (Serra Paragon): OnceEachTurn, and only on your own turns.
    OnceEachOfYourTurns
  | -- | CR 611.2a: one use for as long as the effect granting the permission lasts (Raphael, Most Attitude's "until end of turn, you may play a card").
    --
    -- The memory is the stored row, dropped with its use, so two resolutions
    -- budget a play each:
    -- data/scenarios/raphael-most-attitude-attacking-twice-in-a-turn-plays-two-of-his-cards.json
    -- proves it. A static ability's permission and a die-roll modifier are no
    -- stored row and so have no use under this budget; Parun.EffectLintSpec's
    -- "no card writes OncePerEffect where no stored row carries it" keeps a
    -- card from writing one.
    OncePerEffect
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
