{-# LANGUAGE Safe #-}

module Parun.Types.KickerDecision where

import qualified Numeric.Natural as Natural

-- | CR 702.33a / 702.33c: how many times a player declares they will pay one
-- kicker cost as they cast a spell (CR 601.2b), zero being the decline. A
-- declaration (CR 702.33d), not a report of a payment.
--
-- An answer past the limit Parun.Types.Prompt's ChooseKicker states rejects the
-- cast rather than being clamped.
--
-- Also the answer for CR 702.157a's squad, CR 702.175a's offspring and a face's
-- printed optional cost (CR 118.8b). Only a kicker answer makes a spell kicked.
data KickerDecision
  = -- | Declares paying the cost this many times.
    Pays Natural.Natural
  | -- | Takes the spell back: the cast rewinds (CR 734.1, 601.2e).
    Withdraws
  deriving (Eq, Ord, Show)
