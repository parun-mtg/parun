{-# LANGUAGE Safe #-}

module Parun.Types.Chooser where

import qualified Parun.Types.SlotName as SlotName

-- | WHO announces a choice an effect offers as it is applied (CR 608.2d), for
-- Parun.Types.ObjectRef's ChosenCardInGraveyard.
--
-- CR 608.2c makes the controller of the spell or ability the player who follows
-- its instructions, so the default needs no spelling at all; this type exists
-- because a sentence can hand the instruction to somebody else, and then the
-- player who announces the choice is the player the instruction names.
--
-- It also decides WHO MAKES how many choices, which is not a second axis: one
-- instruction addressed to one player is that player's to answer, and the same
-- instruction addressed to each player in a scope is answered by each of them
-- (CR 608.2e, whose choices are made in APNAP order -- CR 101.4 -- before the
-- actions are processed). HOW MANY CARDS each of them picks is the ref's own
-- count, not this type's.
data Chooser
  = -- | CR 608.2c \/ 608.2d's default: the resolving controller, choosing once
    -- across every graveyard the scope names rather than once per graveyard --
    -- Port of Karfell's "return a creature card from your graveyard to the
    -- battlefield tapped", and Extract from Darkness' "a graveyard", where the
    -- scope widens and the chooser does not.
    TheController
  | -- | Each player the scope names, choosing in THEIR OWN graveyard --
    -- Exhume's "each player puts a creature card from their graveyard onto the
    -- battlefield".
    --
    -- The ref's COUNT is per player in scope (Fall of the Thran's two land
    -- cards each). A player with fewer matching cards gives what they have (CR
    -- 609.3), and one with none is not asked (CR 101.3).
    --
    -- WHO CONTROLS what arrives is Parun.Types.EntryRiders' `under` rider (CR
    -- 110.2a): Dredge the Mire's "under YOUR control" is this chooser with the
    -- rider left off.
    EachInScope
  | -- | The resolving controller, choosing once in each graveyard the scope names (CR 608.2c).
    TheControllerInEach
  | -- | The one player a slot names, choosing once across the scope's graveyards (CR 608.2c, 608.2d).
    BoundInSlot SlotName.SlotName
  deriving (Eq, Ord, Show)
