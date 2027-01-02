{-# LANGUAGE Safe #-}

module Parun.Types.ExileMark where

-- | A status of an exiled card, stamped by what exiled it, which a Filter reads
-- (Filter.HasExileMark).
data ExileMark
  = -- | CR 702.185b: a warped card in exile, read off Object.warped.
    Warped
  | -- | CR 702.143c: a foretold card, or a spell that was one, read off Object.foretold.
    Foretold
  | -- | CR 716.3d: a card on an adventure, read off its permission's origin.
    OnAdventure
  deriving (Bounded, Enum, Eq, Ord, Show)
