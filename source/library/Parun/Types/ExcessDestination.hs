{-# LANGUAGE Safe #-}

module Parun.Types.ExcessDestination where

-- | CR 120.4a: where the excess damage an effect would deal to a permanent goes
-- instead. The instruction dealing the damage states it, so combat damage can
-- never carry it (CR 510.1).
data ExcessDestination
  = -- | The damaged permanent's controller, read off it.
    ToRecipientController
  deriving (Bounded, Enum, Eq, Ord, Show)
