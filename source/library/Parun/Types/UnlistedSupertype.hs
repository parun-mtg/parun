{-# LANGUAGE Safe #-}

module Parun.Types.UnlistedSupertype where

-- | A supertype CR 205.4a's list leaves out.
data UnlistedSupertype
  = -- | Printed on Unstable's cards.
    Host
  deriving (Bounded, Enum, Eq, Ord, Show)
