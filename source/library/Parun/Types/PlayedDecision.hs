{-# LANGUAGE Safe #-}

module Parun.Types.PlayedDecision where

import qualified Data.Set as Set
import qualified Parun.Types.Action as Action
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Response as Response
import qualified Parun.Types.StackTop as StackTop
import qualified Parun.Types.StepBegan as StepBegan

-- | CR 733.2a: one decision made at priority and all that was answered until
-- the next, so that it can be made again (Parun.Engine.Shortcut). Strict, so
-- it holds on to no game state.
data PlayedDecision = MkPlayedDecision
  { -- | Who had priority.
    holder :: !PlayerId.PlayerId,
    -- | What they did with it.
    action :: !Action.Action,
    -- | The step it was made in, and whose turn.
    during :: !StepBegan.StepBegan,
    -- | What was on top of the stack as it began, if anything.
    top :: !(Maybe StackTop.StackTop),
    -- | Every answer given, `action`'s included, in order, less concessions.
    answers :: ![Response.Response],
    -- | Each player who answered a question besides that one.
    asked :: !(Set.Set PlayerId.PlayerId),
    -- | The next object id to be handed out as it began (CR 400.7).
    nextObject :: !ObjectId.ObjectId,
    -- | How many events the turn's log held as it began.
    logged :: !Int
  }
  deriving (Eq, Ord, Show)
