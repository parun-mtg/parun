{-# LANGUAGE Safe #-}

module Parun.Types.Teams where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.TeamId as TeamId

-- | CR 808.1: which team each player is on. Empty is CR 102.4's game that is
-- not played between teams. A player with no entry is on no team, and shares
-- one with nobody.
newtype Teams = MkTeams
  { unwrap :: Map.Map PlayerId.PlayerId TeamId.TeamId
  }
  deriving (Eq, Ord, Show)

-- | CR 102.4: a game that isn't played between teams.
none :: Teams
none = MkTeams Map.empty

-- | CR 102.3: is @candidate@ an opponent of @you@, a player not on your team?
--
-- The ONE definition of the relation, so that a new reader cannot answer it as
-- "not me" by accident, which is right only while no player has a teammate.
-- Parun.Types.PlayerRelation.holds and Parun.Engine.Game.opponentsOf are both
-- this function.
areOpponents :: Teams -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
areOpponents teams you candidate =
  candidate /= you && not (sameTeam teams you candidate)

-- | CR 102.3: are these two players teammates? False for a player asked about
-- themself, and false whenever either is on no team -- CR 102.4's game has no
-- teammates in it at all.
sameTeam :: Teams -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
sameTeam teams you candidate = case (teamOf teams you, teamOf teams candidate) of
  (Just yours, Just theirs) -> candidate /= you && yours == theirs
  _ -> False

-- | Which team a player is on, or Nothing for one on no team.
teamOf :: Teams -> PlayerId.PlayerId -> Maybe TeamId.TeamId
teamOf teams pid = Map.lookup pid (unwrap teams)
