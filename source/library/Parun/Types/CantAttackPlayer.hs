{-# LANGUAGE Safe #-}

module Parun.Types.CantAttackPlayer where

import qualified Data.Set as Set
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.PlayerScope as PlayerScope

-- | CR 508.1c's PAIRWISE restriction: which creatures are restricted, whose side
-- of the board they may not attack, which of CR 506.3's attackable things on that
-- side are barred, and CR 508.1c's "unless" gate. Blazing Archon's "creatures
-- can't attack you" and Vow of Flight's "can't attack you or planeswalkers you
-- control".

-- 'affected' names the creatures restricted and 'defenders' the players they
-- may not be announced against.
--
-- A Parun.Types.PlayerScope and not a Filter over players, because the printed
-- sentences name players only by the source: "you" is its controller (CR
-- 109.5), and Bloodthirster's "a player it has already attacked this turn" is
-- PlayerScope.NamedBySource. Parun.Types.RequiredDefender says why the
-- REQUIREMENT side could not take this type.
data CantAttackPlayer = MkCantAttackPlayer
  { affected :: Affected.Affected,
    defenders :: PlayerScope.PlayerScope,
    -- | CR 506.3: which announcements aimed at a player in 'defenders' are
    -- barred -- the seat itself, their planeswalkers, the battles they protect.
    -- Blazing Archon writes OfPlayer alone, Vow of Flight adds OfPlaneswalker;
    -- no card in data/cards writes OfBattle (Scryfall @o:/can't attack
    -- .*battles/@, 2026-09-01, no hit), so that arm is a regression fence rather
    -- than a proven behaviour. The empty set bars nothing, which the codec
    -- accepts as Parun.Codec.TypeLine accepts an empty required set.
    kinds :: Set.Set AttackTargetKind.AttackTargetKind,
    -- | Nothing is the unconditional restriction. Elided rather than written
    -- null.
    unless :: Maybe Condition.Condition,
    -- | CR 116.2d: the name this face gives the ability stating the
    -- restriction, so that face's own SpecialAction.IgnoreThisUntilEndOfTurn
    -- can say WHICH effect a payment ignores; a lint in
    -- Parun.AbilitySlotLintSpec joins the two. Nothing for every printing.
    name :: Maybe AbilityName.AbilityName
  }
  deriving (Eq, Ord, Show)
