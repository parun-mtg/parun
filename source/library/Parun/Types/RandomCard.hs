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

-- The player is both the zone's owner and the seat carrying the instruction
-- out.
--
-- The filter narrows the candidates BEFORE the pick, so the pick never misses.
-- The count is of DISTINCT cards per seat, CR 609.3 covering a shortfall.
--
-- Seek is digital-only, so Arena's text is its authority: nobody looks at the
-- library, nothing is revealed and nothing is shuffled. Its reminder text makes
-- any 'Parun.Types.MoveToZone.MoveToZone' of these from a library into a hand
-- one, so a card that puts a random card there without seeking it binds the
-- card first (Higure, the Still Wind Avatar). Heist looks at the cards
-- named through 'Parun.Types.LookAt.LookAt'.
data RandomCard = MkRandomCard
  { zone :: HiddenZone.HiddenZone,
    player :: PlayerRef.PlayerRef,
    filter :: Filter.Filter Keyword.Keyword,
    count :: Quantity.Quantity
  }
  deriving (Eq, Ord, Show)
