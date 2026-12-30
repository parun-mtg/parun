{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

module Parun.Engine.Script where

import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Types.Action as Action
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.Prompt as Prompt

-- Deterministic scripted answerers: whole games played without a person, for
-- callers that want a game to happen rather than a particular decision made.
-- The test suite answers its own prompts, because a fixture's answer is what
-- makes its assertion discriminating.
--
-- Each is a handful of arms over 'Replay.defaultAnswer', the total
-- least-eventful answer to every prompt, so a new 'Prompt' constructor breaks
-- none of them.

-- CR 514.1 cleanup discard, answered from the end of the hand.
--
-- Not interchangeable with taking the front. The hand is oldest-first, and a
-- player may play only one land per turn (CR 305.2), so surplus lands pile up as
-- the oldest cards held. Discarding from the front pitches precisely the lands a
-- script needs, and the board never develops.
discardNewest :: [a] -> Natural.Natural -> [a]
discardNewest ids n = List.genericTake n (reverse ids)

-- 'Replay.defaultAnswer', but sacrificing nothing: that one takes the maximal
-- subset, which is right for a replay degrading gracefully and wrong for
-- anything meant to develop a board.
declining :: Prompt.Prompt r -> r
declining p = case p of
  Prompt.ChooseAnyNumber _ _ _ AnyNumberOf.ToSacrifice _ _ _ -> Set.empty
  _ -> Replay.defaultAnswer p

-- What the whole-game scripts below share.
scripted :: Prompt.Prompt r -> r
scripted p = case p of
  Prompt.ChooseDiscard _ _ ids n _ -> discardNewest ids n
  _ -> declining p

castElsePlay :: [Action.Action] -> Action.Action
castElsePlay actions =
  let isCast a = case a of
        Action.Cast {} -> True
        _ -> False
      isPlay a = case a of
        Action.Play {} -> True
        _ -> False
   in case filter isCast actions of
        h : _ -> h
        [] -> case filter isPlay actions of
          h : _ -> h
          [] -> Action.Pass

-- Never takes an action. Overrides 'Replay.defaultAnswer', which takes the FIRST
-- legal action rather than passing.
passing :: Prompt.Prompt r -> r
passing p = case p of
  Prompt.ChooseAction {} -> Action.Pass
  _ -> scripted p

-- The land fallback is load-bearing: without it no land ever reaches the
-- battlefield, so 'Action.legalActions' never offers a Cast.
casting :: Prompt.Prompt r -> r
casting p = case p of
  Prompt.ChooseAction _ _ actions -> castElsePlay actions
  _ -> scripted p

fighting :: Prompt.Prompt r -> r
fighting p = case p of
  Prompt.DeclareAttackers _ _ ids -> ids
  Prompt.DeclareBlockers _ _ mine attackers -> case attackers of
    [] -> Map.empty
    a : _ -> Map.fromList (fmap (\(b, _) -> (b, Set.singleton a)) mine)
  _ -> casting p
