{-# LANGUAGE Safe #-}

module Parun.Types.XConfinement where

import qualified Parun.Types.ManaSymbol as ManaSymbol

-- | CR 601.2h: which mana a printed "spend only ... mana on X" lets pay a
-- spell's X (Parun.Types.CastingRestriction.SpendOnlyOnX) or an activation's
-- (Parun.Types.ActivationRestriction.SpendOnlyOnX).
data XConfinement
  = -- | Each mana on X pays as this symbol: Consume Spirit's {B}, Soul Burn's {B/R}.
    EachAs ManaSymbol.ManaSymbol
  | -- | Colored mana, no two of one color: Emblazoned Golem.
    OneOfEachColor
  deriving (Eq, Ord, Show)
