{-# LANGUAGE Safe #-}

module Parun.Types.Teams where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.TeamId as TeamId

-- | CR 808.1: which team each player is on. Empty is a game not played between
-- teams (CR 102.4). A player with no entry shares a team with nobody.
newtype Teams = MkTeams
  { unwrap :: Map.Map PlayerId.PlayerId TeamId.TeamId
  }
  deriving (Eq, Ord, Show)

-- | CR 102.4: a game that isn't played between teams.
none :: Teams
none = MkTeams Map.empty

-- | CR 102.3: is @candidate@ an opponent of @you@, a player not on your team?
--
-- Ask this rather than "not me", which is right only while no player has a
-- teammate.
areOpponents :: Teams -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
areOpponents teams you candidate =
  candidate /= you && not (sameTeam teams you candidate)

-- | CR 102.3: are these two players teammates? False for a player asked about
-- themself, and whenever either is on no team (CR 102.4).
sameTeam :: Teams -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
sameTeam teams you candidate = case (teamOf teams you, teamOf teams candidate) of
  (Just yours, Just theirs) -> candidate /= you && yours == theirs
  _ -> False

-- | Which team a player is on, or Nothing for one on no team.
teamOf :: Teams -> PlayerId.PlayerId -> Maybe TeamId.TeamId
teamOf teams pid = Map.lookup pid (unwrap teams)
