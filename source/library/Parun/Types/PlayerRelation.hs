{-# LANGUAGE Safe #-}

module Parun.Types.PlayerRelation where

import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Teams as Teams

-- | How a player a card names stands to the perspective the evaluation carries
-- (the source's controller when targeting; the effect's controller for a
-- continuous effect). CR 109.5 fixes "you"; Opponent is CR 102.3's every player
-- not on the perspective's team, which with no teams is every other player
-- (CR 102.4, CR 806.1).
--
-- The ONE player-relation vocabulary: every judge of it goes through 'holds'
-- below.
data PlayerRelation
  = You
  | Opponent
  | -- | CR 102.1: every player in the game, the perspective INCLUDED.
    --
    -- Not a licence to name a DEPARTED seat: a caller folding a player SET
    -- answers off Game.stillPlaying.
    AnyPlayer
  | -- | CR 102.3's teammates: never the perspective itself, and nobody in a game without teams.
    Teammate
  | -- | CR 102.4's "your team": you and/or your teammates, just you in a game not between teams.
    --
    -- (data/scenarios/team/cr-102-4-a-your-team-replacement-reaches-a-teammate-s-permanent-and-not-an-opponent-s.json)
    YourTeam
  | -- | CR 102.1: every player other than the perspective, teammates among them.
    AnotherPlayer
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | Does @candidate@ stand in this relation to @you@, the perspective?
--
-- A departed candidate is judged like any other, since a trigger on "an
-- opponent loses the game" has to recognise the loser; narrowing to the players
-- still in the game is a set-folding caller's job.
holds :: Teams.Teams -> PlayerRelation -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
holds teams relation you candidate = case relation of
  You -> candidate == you
  Opponent -> Teams.areOpponents teams you candidate
  AnyPlayer -> True
  Teammate -> Teams.sameTeam teams you candidate
  YourTeam -> candidate == you || Teams.sameTeam teams you candidate
  AnotherPlayer -> candidate /= you

-- | CR 901.12c: the relation a planar ability's "you" reads as in a Two-Headed Giant game.
asPlanarTeam :: PlayerRelation -> PlayerRelation
asPlanarTeam relation = case relation of
  You -> YourTeam
  _ -> relation

-- | Does this relation hold whoever the perspective is, so that a reader with
-- no CR 109.5 "you" to supply can still answer it? (Parun.TargetSpec's "shroud
-- stops a casterless targeting")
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
-- then.
holdsFor :: Teams.Teams -> PlayerRelation -> Maybe PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> Bool
holdsFor teams relation you candidate = case (you, candidate) of
  (Just y, Just c) -> holds teams relation y c
  _ -> perspectiveFree relation
