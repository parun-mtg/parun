{-# LANGUAGE Safe #-}

module Parun.Types.SpendManaAsThough where

import qualified Data.Set as Set
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.SpendScope as SpendScope

-- | CR 609.4b: one clause of "spend [this] mana as though it were mana of [these types]".
--
-- Parun.Engine.Mana applies it to the supply one unit offers, all but a
-- `manaCost` clause. Parun.Types.ManaSpending is applied to a cost's demands
-- and can't depend on which unit is spent.
data SpendManaAsThough = MkSpendManaAsThough
  { -- | Which of this player's mana the clause speaks about.
    which :: ManaFilter.ManaFilter,
    -- | CR 106.1b: the types it may be spent as. "Any color" is five, so can't pay {C} (CR 107.4c).
    asThough :: Set.Set ManaType.ManaType,
    -- | Whether the mana loses its own type too, "only as though"; if not, the types are added.
    --
    -- (data/scenarios/mana-symbol's "under Sunglasses of Urza")
    only :: Bool,
    -- | The payments this clause speaks about, matched against each one's subject (CR 118.14).
    scope :: SpendScope.SpendScope,
    -- | CR 601.2f / 609.4b: only the cast spell's mana cost, and none of its additional costs.
    --
    -- Unprinted: such a clause outside a SpendScope.Casting scope, over a
    -- ManaFilter other than Any, as other than every type or as `only`; the
    -- lint "no card writes a mana-cost clause North Star does not" keeps it out
    -- of card data.
    manaCost :: Bool
  }
  deriving (Eq, Ord, Show)
