{-# LANGUAGE Safe #-}

module Parun.Types.PlayersWho where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The payload of Parun.Types.ObjectRef's Players arm (CR 120.3a): the players
-- a PlayerRef names, narrowed to those a player Filter matches, read as
-- Scope.OverPlayers reads one. Nothing narrows by nothing.
data PlayersWho = MkPlayersWho
  { players :: PlayerRef.PlayerRef,
    who :: Maybe (Filter.Filter Keyword.Keyword),
    -- | Narrows to the players this holds for, PlayerRef.Candidate read as each.
    whose :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
