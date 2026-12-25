{-# LANGUAGE Safe #-}

module Parun.Types.PlayersActCost where

import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.PlayerCostAction as PlayerCostAction
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The payload of Parun.Types.CostComponent's PlayersAct arm: which players
-- other than the payer act, and what each does.
data PlayersActCost = MkPlayersActCost
  { -- | What each of them does: gains life (Wall of Shards), creates a token
    -- (Varchild's War-Riders) or draws (Tresserhorn's Lord, Returned).
    action :: PlayerCostAction.PlayerCostAction,
    -- | CR 109.5 / 102.1: the players they come from, relative to the payer, or
    -- the target a slot names (Tresserhorn's Lord, Returned), or the resolving
    -- controller under the slot "you" (Decoy Gambit).
    players :: PlayerRef.PlayerRef,
    -- | One of them the payer chooses (Wall of Shards), or each of them
    -- (Reverent Silence; a named target, who is not chosen again).
    quantifier :: GroupQuantifier.GroupQuantifier
  }
  deriving (Eq, Ord, Show)
