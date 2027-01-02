{-# LANGUAGE Safe #-}

module Parun.Types.RollCause where

import qualified Parun.Types.ObjectId as ObjectId

-- | CR 706.1: what told a player to roll a die.
data RollCause
  = -- | CR 608.2c: an instruction of this spell or ability, on the stack as it resolved.
    Resolving ObjectId.ObjectId
  | -- | CR 701.52a: a roll to visit Attractions, whatever called for it.
    Visiting
  deriving (Eq, Ord, Show)
