{-# LANGUAGE Safe #-}

module Parun.Types.Concession where

-- | CR 104.3a: a player's answer when asked whether they concede.
data Concession
  = Concedes
  | Continues
  deriving (Eq, Ord, Show)
