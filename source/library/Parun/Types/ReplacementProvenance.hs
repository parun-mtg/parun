{-# LANGUAGE Safe #-}

module Parun.Types.ReplacementProvenance where

-- | Where a permanent's replacement effect came from: its card's own text, or a
-- rule that mints one onto the permanent.
--
-- Marked where the row is built, because CR 702.16e's protection prevention is
-- the identical value a card prints. CR 615.13's "prevented this way" is about
-- the prevention the card's own text set up, never a minted one.
data ReplacementProvenance
  = -- | The card's text: printed, copied (CR 707.2), or granted by another object's ability.
    Printed
  | -- | Minted by a rule, as CR 122.1c's shield and every row rule 702 gives a keyword are.
    Minted
  deriving (Bounded, Enum, Eq, Ord, Show)
