{-# LANGUAGE Safe #-}

module Parun.Types.PermanentPartner where

-- | The other half of a Parun.Types.Pool.PermanentsAnd slot: what one target
-- ranges over beside the battlefield's permanents (CR 115.2).
data PermanentPartner
  = -- | CR 115.2 clause (a)'s "or a player" (ToPlayer) -- Powerful Broker's
    -- "target permanent or player".
    Players
  | -- | CR 115.2 clause (a)'s other zone, CR 406.1's exile (ToObject) -- Jhoira's
    -- Timebug's "target permanent you control or suspended card you own".
    ExiledCards
  deriving (Bounded, Enum, Eq, Ord, Show)
