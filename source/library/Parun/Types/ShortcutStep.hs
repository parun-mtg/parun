{-# LANGUAGE Safe #-}

module Parun.Types.ShortcutStep where

import qualified Parun.Types.Action as Action
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ShortcutAnswer as ShortcutAnswer
import qualified Parun.Types.StackTop as StackTop
import qualified Parun.Types.StepBegan as StepBegan

-- | CR 733.2a: one choice at priority of the sequence a shortcut repeats, and
-- those made before the next, their objects as they are when it is proposed.
data ShortcutStep = MkShortcutStep
  { player :: PlayerId.PlayerId,
    action :: Action.Action,
    -- | The step they make it in, and whose turn.
    during :: StepBegan.StepBegan,
    -- | What is on top of the stack as they make it, if anything.
    top :: Maybe StackTop.StackTop,
    -- | What each player then chose, in order.
    choices :: [ShortcutAnswer.ShortcutAnswer]
  }
  deriving (Eq, Ord, Show)
