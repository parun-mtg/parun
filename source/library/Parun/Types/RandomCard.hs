{-# LANGUAGE Safe #-}

module Parun.Types.RandomCard where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity

-- | CR 701.20a over CR 402.3, and Alchemy's seek over CR 401.2, with no choice
-- in either: which hidden zone randomness reaches, whose, what it may name
-- there, and how many cards it names.

-- ONE PlayerRef: the zone's owner and the seat carrying the instruction out are
-- one player, with randomness standing where Parun.Types.ChosenCardInHand's
-- chooser stands (CR 701.9b). Parun.Types.RandomCardInGraveyard stays its own
-- type because that zone is public (CR 400.2).
--
-- The FILTER narrows the candidates handed to Prompt.RandomObject: "seek a
-- nonland card" is one pick among the nonland cards, not a pick that may miss.
--
-- The COUNT is of DISTINCT cards per seat, so
-- Parun.Engine.Resolve.Common.randomCards drops each card it names from the
-- candidates before asking again. CR 609.3 covers the shortfall.
--
-- Seek is digital-only, so Arena's text is its authority: unlike CR 701.23's
-- search, nobody looks at the library, nothing is revealed and nothing is
-- shuffled.
data RandomCard = MkRandomCard
  { zone :: HiddenZone.HiddenZone,
    player :: PlayerRef.PlayerRef,
    filter :: Filter.Filter Keyword.Keyword,
    count :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
