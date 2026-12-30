{-# LANGUAGE Safe #-}

module Parun.Types.PlayerCostAction where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.VanillaCreatureToken as VanillaCreatureToken

-- | What a player other than the payer does to pay a Parun.Types.PlayersActCost.
data PlayerCostAction
  = -- | CR 119.3: gains this much life.
    GainLife Natural.Natural
  | -- | CR 111.2: creates one such token, owning and controlling it.
    CreateToken VanillaCreatureToken.VanillaCreatureToken
  | -- | CR 121.2: draws this many cards.
    DrawCards Natural.Natural
  deriving (Eq, Ord, Show)
