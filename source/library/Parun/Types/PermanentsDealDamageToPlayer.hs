{-# LANGUAGE Safe #-}

module Parun.Types.PermanentsDealDamageToPlayer where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | CR 603.2c: which permanents' damage fires the batch ability, of which kind,
-- and which player (or battle) it has to have been dealt to. Damagers and
-- recipient are read from the same CR 109.5 perspective.
data PermanentsDealDamageToPlayer = MkPermanentsDealDamageToPlayer
  { filter :: Filter.Filter Keyword.Keyword,
    -- | Nothing for damage of any kind (CR 120.2).
    kind :: Maybe DamageKind.DamageKind,
    recipient :: PlayerRelation.PlayerRelation,
    -- | CR 603.2c: one occurrence however many players the step damaged; False is one per player.
    oneOrMorePlayers :: Bool,
    -- | CR 603.2c: one occurrence whoever controls the damagers; False is one per controller.
    anyController :: Bool,
    -- | CR 120.1a: a battle recipient is admitted beside the player, one occurrence per battle hit.
    orBattle :: Bool,
    -- | CR 603.2: a state asked of the game the damage left, never re-checked; Nothing for none.
    while :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
