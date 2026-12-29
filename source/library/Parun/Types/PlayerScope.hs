{-# LANGUAGE Safe #-}

module Parun.Types.PlayerScope where

import qualified Data.Set as Set
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackedDuring as AttackedDuring
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.Superlative as Superlative

-- | A SET of players, named relative to a perspective. Membership is
-- Parun.Engine.PlayerEffect.inScope and the set is the fold over it,
-- Parun.Engine.PlayerEffect.playersInScope.
--
-- Each carrier supplies its own perspective, usually CR 109.5's "you".
-- Parun.Types.PlayerEffect.CantBeTargetedBy's is the PROTECTED player (CR
-- 702.18a, 702.11c), which is not that "you".
--
-- Always resolved DYNAMICALLY on the PlayerEffect carriers, printed and stored:
-- CR 611.2c freezes a stored effect's OBJECT set, but its third sentence carves
-- out an effect that modifies the rules rather than any object. Freeze it and
-- Silence, which resolves with no opponent spell on the stack, does nothing.
data PlayerScope
  = -- | The players in this relation to the perspective (CR 109.5, 102.3).
    Related PlayerRelation.PlayerRelation
  | -- | CR 110.1 / 119.1 / 122.1: the players leading or trailing the table on a measure.
    --
    -- Over the whole table it is PERSPECTIVE-FREE, like AnyPlayer, so
    -- Parun.Engine.PlayerEffect.playersInScope answers it with an absent
    -- perspective; "among your opponents" asks the perspective who is compared.
    -- Its membership is a fact about the BOARD rather than about the two players
    -- being compared, which is why inScope takes a GameState at all.
    Superlative Superlative.Superlative
  | -- | CR 102.1 / 805.9: the players holding this role, read off the game --
    -- the active players a "the active player" ability chooses one of (Siren's
    -- Call), the defending players, or a designation's holder.
    InRole PlayerRole.PlayerRole
  | -- | CR 108.3 / 303.4b / 508.5 / 607.2d: the player the source names, nobody without a source.
    NamedBySource SourcePlayer.SourcePlayer
  | -- | CR 508.1b / 508.5: the players who, in the window, attacked the perspective or a
    -- permanent of one of these kinds the perspective then defended.
    AttackedYou AttackedDuring.AttackedDuring (Set.Set AttackTargetKind.AttackTargetKind)
  deriving (Eq, Ord, Show)
