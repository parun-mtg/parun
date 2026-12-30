{-# LANGUAGE Safe #-}

module Parun.Types.PlayerIsDealtDamage where

import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.TurnScope as TurnScope

-- | CR 120.3 / 603.2c: which player's damage fires the batch ability, and
-- whether that player's planeswalkers count beside them.
data PlayerIsDealtDamage = MkPlayerIsDealtDamage
  { -- | The damaged players, read against CR 109.5's "you" and the bearer (CR 303.4b).
    dealt :: DealtDamage.DealtDamage PlayerScope.PlayerScope,
    -- | CR 120.3c: damage to a planeswalker they control matches too, once per planeswalker.
    orTheirPlaneswalkers :: Bool,
    -- | CR 603.2c: EachOccurrence, once per damaged player; OneOrMore, once for the whole batch.
    batching :: Batching.Batching,
    -- | CR 102.1: on whose turns the damage counts.
    scope :: TurnScope.TurnScope
  }
  deriving (Eq, Ord, Show)

-- | "Whenever [a player] is dealt damage": each turn, once per damaged player.
-- The codec's defaults but the required `dealt`.
watching :: DealtDamage.DealtDamage PlayerScope.PlayerScope -> PlayerIsDealtDamage
watching d =
  MkPlayerIsDealtDamage
    { dealt = d,
      orTheirPlaneswalkers = False,
      batching = Batching.EachOccurrence,
      scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)
    }
