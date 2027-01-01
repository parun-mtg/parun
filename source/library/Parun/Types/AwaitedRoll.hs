{-# LANGUAGE Safe #-}

module Parun.Types.AwaitedRoll where

import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RollTrigger as RollTrigger

-- | CR 706.2: a die roll awaited, and the player it is read against.
data AwaitedRoll = MkAwaitedRoll
  { controller :: PlayerId.PlayerId,
    roll :: RollTrigger.RollTrigger
  }
  deriving (Eq, Ord, Show)
