{-# LANGUAGE Safe #-}

module Parun.Types.Augment where

import qualified Parun.Types.Cost as Cost

-- | "Augment [cost]", in no CR rule; the rest of the ability is in
-- Parun.Engine.Keyword.augment.
data Augment keyword = MkAugment
  { cost :: Cost.Cost keyword,
    -- | Whether its card lets it be activated any time its player could cast an instant (Ninja).
    instantSpeed :: Bool
  }
  deriving (Eq, Ord, Show)
