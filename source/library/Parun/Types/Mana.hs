{-# LANGUAGE Safe #-}

module Parun.Types.Mana where

import qualified Parun.Types.ManaUnit as ManaUnit

-- | CR 106.4: a mana pool's contents, as units and not counts per type: {S}
-- (CR 107.4h) and spend restrictions care where each came from.
newtype Mana = MkMana
  { unwrap :: [ManaUnit.ManaUnit]
  }
  deriving (Eq, Ord, Show)
