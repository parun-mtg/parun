{-# LANGUAGE Safe #-}

module Parun.Types.MatchScope where

import qualified Data.Map.Strict as Map
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Banked as Banked
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.MatchRemovals as MatchRemovals
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 100.6a: what belongs to the match rather than to one game of it.
-- Parun.Engine.Setup's restartGame (CR 728.1) and subgameStateFrom (CR 730.2)
-- carry it whole into the game they build.
data MatchScope = MkMatchScope
  { -- | CR 800.2: the options this game was started with, never written after it begins.
    settings :: !GameSettings.GameSettings,
    -- | CR 100.6a / 730.1a: how many subgames have begun this match, one in progress included.
    subgamesThisMatch :: !Natural.Natural,
    -- | CR 728.1 / 730.1a: how many games have begun this match, subgames and restarts included.
    gamesThisMatch :: !Natural.Natural,
    -- | CR 728.1 / 730.1a: which of `gamesThisMatch` this is, each numbering its turns from 1.
    gameNumber :: !Natural.Natural,
    -- | The host's limits on how large the game may grow.
    limits :: !Limits.Limits,
    -- | What its games have removed from the match so far, which the next are played without.
    removals :: !MatchRemovals.MatchRemovals,
    -- | How many games of the match each player has lost: GameSettings.losses, and finished subgames.
    losses :: !(Map.Map PlayerId.PlayerId Natural.Natural),
    -- | The match's banked cards (Parun.Engine.Bank), each with its printing.
    banked :: !(Map.Map CardIdentity.CardIdentity Banked.Banked),
    -- | Snap Judgment: whether the winner of this very game also wins the match.
    decides :: !Bool,
    -- | Who won a finished subgame that decided the match.
    wonBy :: !(Maybe PlayerId.PlayerId)
  }
  deriving (Eq, Ord, Show)
