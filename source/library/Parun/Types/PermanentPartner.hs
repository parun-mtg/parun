{-# LANGUAGE Safe #-}

module Parun.Types.PermanentPartner where

-- | The other half of a Parun.Types.Pool.PermanentsAnd slot: what one target
-- ranges over beside the battlefield's permanents (CR 115.2).
data PermanentPartner
  = -- | CR 115.2 clause (a)'s "or a player" (ToPlayer).
    Players
  | -- | CR 115.2 clause (a)'s other zone, CR 406.1's exile (ToObject).
    ExiledCards
  deriving (Bounded, Enum, Eq, Ord, Show)
