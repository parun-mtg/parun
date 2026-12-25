{-# LANGUAGE Safe #-}

module Parun.Types.PlayerCostAction where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.VanillaCreatureToken as VanillaCreatureToken

-- | What a player other than the payer does to pay a
-- Parun.Types.PlayersActCost.
data PlayerCostAction
  = -- | CR 119.3: gains this much life (Wall of Shards).
    GainLife Natural.Natural
  | -- | CR 111.2: creates one such token, owning and controlling it (Varchild's
    -- War-Riders).
    CreateToken VanillaCreatureToken.VanillaCreatureToken
  | -- | CR 121.2: draws this many cards (Tresserhorn's Lord, Returned).
    DrawCards Natural.Natural
  deriving (Eq, Ord, Show)
