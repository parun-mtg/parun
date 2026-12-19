{-# LANGUAGE Safe #-}

module Parun.Types.PlayersActCost where

import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.PlayerCostAction as PlayerCostAction
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | The payload of Parun.Types.CostComponent's PlayersAct arm: which players
-- other than the payer act, and what each does.
data PlayersActCost = MkPlayersActCost
  { -- | What each of them does: gains life (Wall of Shards) or creates a token
    -- (Varchild's War-Riders).
    action :: PlayerCostAction.PlayerCostAction,
    -- | CR 109.5 / 102.1: the players, relative to the payer, they come from.
    players :: PlayerRelation.PlayerRelation,
    -- | One of them the payer chooses (Wall of Shards), or each of them
    -- (Reverent Silence).
    quantifier :: GroupQuantifier.GroupQuantifier
  }
  deriving (Eq, Ord, Show)
