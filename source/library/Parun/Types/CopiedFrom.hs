{-# LANGUAGE Safe #-}

module Parun.Types.CopiedFrom where

-- | Where the card a Parun.Types.PlayAsCopy names is found.
data CopiedFrom
  = -- | CR 108.1: the Oracle reference, each card as printed.
    OracleReference
  | -- | CR 109.1: the game's own objects, in any zone, each with the copiable values it has now (CR 707.2).
    TheGame
  deriving (Bounded, Enum, Eq, Ord, Show)
