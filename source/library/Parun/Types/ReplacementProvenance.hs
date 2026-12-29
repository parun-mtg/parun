{-# LANGUAGE Safe #-}

module Parun.Types.ReplacementProvenance where

-- | Where a permanent's replacement effect came from: its card's own text, or a
-- rule that mints one onto the permanent.
--
-- Marked where the row is built (Parun.Engine.Projection.replacementsOf),
-- because CR 702.16e's protection prevention is the identical value Phyrexian
-- Vindicator prints, so no reading of the effect can tell the two apart.
--
-- For CR 615.13's "prevented this way" (Parun.Engine.Replacement.printedBy): a
-- trigger phrased that way is about the prevention its own card's text set up,
-- and a rule minting one onto the permanent is not that text, whether it read a
-- counter (CR 122.1c) or a keyword the card prints.
data ReplacementProvenance
  = -- | The card's own rules text -- printed on a face, copied onto it (CR
    -- 707.2), or granted to it by another object's ability.
    Printed
  | -- | Minted onto the permanent by a rule: CR 122.1c's shield pair, CR 122.1d's
    -- and CR 122.1h's counter rows, CR 306.5b's and CR 310.4b's intrinsic entry
    -- replacements, CR 715.3a's lore counter, and every row rule 702 gives a
    -- keyword (Parun.Engine.Keyword.mintedReplacementsOf).
    Minted
  deriving (Bounded, Enum, Eq, Ord, Show)
