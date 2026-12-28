{-# LANGUAGE Safe #-}

module Parun.Types.PlayedDecision where

import qualified Data.Word as Word
import qualified Parun.Types.Action as Action
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ShortcutAnswer as ShortcutAnswer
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
    answers :: ![ShortcutAnswer.ShortcutAnswer],
    -- | The next object id to be handed out as it began (CR 400.7).
    nextObject :: !ObjectId.ObjectId,
    -- | How many object ids were handed out from there to the next decision's
    -- beginning, by its own turn (CR 807.4b).
    made :: !Word.Word64,
    -- | The group the first event after it began was logged in.
    logged :: !EventGroup.EventGroup,
    -- | The steps begun between it and the next decision, in order.
    entered :: ![StepBegan.StepBegan]
  }
  deriving (Eq, Ord, Show)
