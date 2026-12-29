{-# LANGUAGE Safe #-}

module Parun.Types.PlayerRelation where

import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Teams as Teams

-- | How a player a card names stands to the perspective the evaluation carries
-- (the source's controller when targeting; the effect's controller for a
-- continuous effect). CR 109.5 fixes "you"; Opponent is CR 102.3's every
-- player not on the perspective's team, which is every other player in a
-- game with no teams (CR 102.4, CR 806.1).
--
-- The ONE player-relation vocabulary: Parun.Types.ControllerRelation and
-- Parun.Types.PlayerScope carry it as their Related arm, and every judge of
-- either goes through 'holds' below.
data PlayerRelation
  = You
  | Opponent
  | -- | CR 102.1's bare "a player" -- every player in the game, the
    -- perspective INCLUDED (The Master of Lake-town). The only arm that is
    -- 'perspectiveFree'.
    --
    -- Not a licence to name a DEPARTED seat: a caller folding a player SET
    -- answers off Game.stillPlaying.
    AnyPlayer
  | -- | CR 102.3's teammates: the OTHER players on the perspective's team, so
    -- never the perspective itself and nobody in CR 102.4's game without teams.
    -- CR 804.2's "target teammate" (Parun.Engine.Deploy).
    Teammate
  | -- | CR 102.4's "your team": you and/or your teammates, which in a game not
    -- played between teams is just you. Pir, Imaginative Rascal's "a permanent
    -- your team controls"; the scenario
    -- data/scenarios/team/cr-102-4-a-your-team-replacement-reaches-a-teammate-s-permanent-and-not-an-opponent-s.json
    -- proves it.
    YourTeam
  | -- | CR 102.1's players other than the perspective, teammates among them: Run
    -- Away Together's "controlled by different players".
    AnotherPlayer
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | Does @candidate@ stand in this relation to @you@, the perspective? Beside
-- the type because it reads no game state beyond the roster of teams (CR
-- 808.1), and callers on both sides of the module graph need it.
--
-- A departed candidate is judged like any other -- a trigger on "an opponent
-- loses the game" has to recognise the loser -- so narrowing to the players
-- still in the game is a set-folding caller's job.
holds :: Teams.Teams -> PlayerRelation -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
holds teams relation you candidate = case relation of
  You -> candidate == you
  Opponent -> Teams.areOpponents teams you candidate
  AnyPlayer -> True
  Teammate -> Teams.sameTeam teams you candidate
  YourTeam -> candidate == you || Teams.sameTeam teams you candidate
  AnotherPlayer -> candidate /= you

-- | CR 901.12c: the relation a planar ability's "you" reads as in a
-- Two-Headed Giant game -- YourTeam for You, every other arm as it is.
asPlanarTeam :: PlayerRelation -> PlayerRelation
asPlanarTeam relation = case relation of
  You -> YourTeam
  _ -> relation

-- | Does this relation hold whoever the perspective is -- so that a reader with
-- no CR 109.5 "you" to supply can still answer it? Only AnyPlayer, which asks
-- the perspective nothing. Parun.TargetSpec's "CR 702.18a shroud stops a
-- casterless targeting and CR 702.11c hexproof does not" proves it.
perspectiveFree :: PlayerRelation -> Bool
perspectiveFree relation = case relation of
  You -> False
  Opponent -> False
  AnyPlayer -> True
  Teammate -> False
  YourTeam -> False
  AnotherPlayer -> False

-- | 'holds' where either player may be absent: CR 109.5's "you" with nobody to
-- be, or a candidate naming no player. Only a 'perspectiveFree' relation holds
-- then; every other arm compares the two and has nothing to compare.
holdsFor :: Teams.Teams -> PlayerRelation -> Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> Bool
holdsFor teams relation you candidate = case (you, candidate) of
  (Just y, Just c) -> holds teams relation y c
  _ -> perspectiveFree relation
