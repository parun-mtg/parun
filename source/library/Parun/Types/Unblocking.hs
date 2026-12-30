{-# LANGUAGE Safe #-}

module Parun.Types.Unblocking where

-- | What removing a blocking creature from combat leaves of the blocked status
-- of the attackers it was blocking (CR 509.1h).
data Unblocking
  = -- | CR 509.1h: they remain blocked.
    StayBlocked
  | -- | CR 509.1h: those only that creature had blocked this combat become unblocked.
    SoleBlockedUnblocked
  deriving (Bounded, Enum, Eq, Ord, Show)
