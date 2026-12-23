{-# LANGUAGE Safe #-}

module Parun.Types.ChangeCount where

-- | How many of a stack object's targets Parun.Types.ChangeTargets changes (CR
-- 115.7).
data ChangeCount
  = -- | Every target or none of them: CR 115.7a's "change the target(s)".
    Every
  | -- | Every target or none of them, each to the same new target: "change the
    -- target" of a spell that targets only one object or player (CR 115.9c).
    EveryAlike
  | -- | Exactly one, of the chooser's choosing: CR 115.7b's "change a target".
    One
  deriving (Bounded, Enum, Eq, Ord, Show)
