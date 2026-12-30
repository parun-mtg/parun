{-# LANGUAGE Safe #-}

module Parun.Types.ManaSpending where

import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter

-- | CR 118.14: how one player may spend mana toward one cost. It changes
-- neither the cost nor what mana was spent (CR 609.4b): Parun.Engine.Mana
-- applies AnyType to the demands a cost resolves into and AnyColor to the
-- supply each unit offers.
--
-- A permission for all a player's costs is Parun.Types.SpendManaAsThough
-- instead.
data ManaSpending
  = -- | The default: as the mana is, red for a demand for red.
    AsProduced
  | -- | CR 118.14: as mana of any type (CR 106.1b); {S} still wants a snow source (CR 107.4h).
    AnyType
  | -- | CR 609.4b: the mana the filter names, as though it were mana of any color.
    AnyColor ManaFilter.ManaFilter
  | -- | CR 609.4b: AnyType over the symbols this mana cost accounts for, AnyColor over the rest.
    --
    -- Made by Parun.Engine.Cast for one cast; no card writes it.
    AnyTypeOn ManaCost.ManaCost (Maybe ManaFilter.ManaFilter)
  deriving (Eq, Ord, Show)
