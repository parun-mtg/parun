{-# LANGUAGE Safe #-}

module Parun.Types.ExilePermanents where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Zone as Zone

-- | The payload of Parun.Types.CostComponent's ExilePermanents arm: CR 118.1's
-- cost written as an exile (CR 406.2), spent by exiling exactly this many
-- objects the payer chooses out of the ones the Filter admits in the zone.
-- Food Chain's "Exile a creature you control" is the battlefield printing,
-- Nivmagus Elemental's "Exile an instant or sorcery spell you control" the
-- stack one, whose pool is the spells there (CR 112.1, 112.1a).
--
-- PARAMETRIC in the keyword for the Filter it carries, exactly as
-- Parun.Types.CostComponent is. Parun.Types.ReturnPermanents' fields, the count
-- printed rather than announced, a record of its own because the action differs.
data ExilePermanents keyword = MkExilePermanents
  { count :: Natural.Natural,
    whichPermanents :: Filter.Filter keyword,
    zone :: Zone.Zone
  }
  deriving (Eq, Ord, Show)
