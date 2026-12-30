{-# LANGUAGE Safe #-}

module Parun.Types.Instructed where

import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 608.2i: a spell or ability had a player do something an effect may count
-- this turn.
data Instructed = MkInstructed
  { act :: InstructedAct.InstructedAct,
    -- | Who did it, not necessarily the controller (CR 700.2e).
    --
    -- Nothing where one of several players did and nobody was asked which,
    -- there being only one way to do it.
    player :: Maybe PlayerId.PlayerId,
    -- | The spell or ability, as it was on the stack.
    object :: ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
