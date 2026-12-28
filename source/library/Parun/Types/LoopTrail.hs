{-# LANGUAGE Safe #-}

module Parun.Types.LoopTrail where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Completion as Completion
import qualified Parun.Types.PlayedDecision as PlayedDecision
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.StateDigest as StateDigest

-- | CR 733: the priority choices one priority loop has seen, where each game
-- state recurred among them (CR 733.3), and what a shortcut can repeat (CR
-- 733.2), which alone goes on to the next loop. No codec: a decoded turn's
-- trail is empty, which sees no loop (Parun.Engine.Fragmented).
data LoopTrail = MkLoopTrail
  { -- | Each choice taken at a prompt that offered one, oldest first, with
    -- the state it was taken in and, for an activation, what it was completed
    -- with.
    choices :: Seq.Seq (StateDigest.StateDigest, PlayerId.PlayerId, Action.Action, Maybe Completion.Completion),
    -- | Each digested state's positions in `choices`, newest first.
    seen :: Map.Map StateDigest.StateDigest [Int],
    -- | The latest choice and the state it was made in, held until the next
    -- prompt shows whether it changed anything: CR 734.1 reverses an illegal
    -- action, which then never happened.
    pending :: Maybe (StateDigest.StateDigest, PlayerId.PlayerId, Action.Action, Maybe Completion.Completion),
    -- | CR 733.2a: the decisions a shortcut can repeat, oldest first, in this
    -- step and those before it: those since the last nobody could
    -- (Parun.Engine.Shortcut.record).
    played :: Seq.Seq PlayedDecision.PlayedDecision,
    -- | CR 733.2c: the player who shortened a shortcut to here, until they
    -- take an action, and the one it proposed for them, which they may not.
    stopping :: Maybe (PlayerId.PlayerId, Action.Action),
    -- | CR 733.2a: whether the next decision was found to be one no shortcut
    -- passes, so none is offered at it.
    impassable :: Bool
  }
  deriving (Eq, Ord, Show)

-- | A loop that has seen nothing yet.
empty :: LoopTrail
empty = MkLoopTrail {choices = Seq.empty, seen = Map.empty, pending = Nothing, played = Seq.empty, stopping = Nothing, impassable = False}
