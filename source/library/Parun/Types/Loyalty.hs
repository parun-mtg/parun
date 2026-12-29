{-# LANGUAGE Safe #-}

module Parun.Types.Loyalty where

import qualified Numeric.Natural as Natural

-- | CR 306.5a: the PRINTED loyalty number, a copiable characteristic (CR 109.3,
-- 707.2) and so projected. On the battlefield loyalty is instead the count of
-- loyalty counters in Object.counters (CR 306.5c).
--
-- Not a Quantity: the only non-numeral a planeswalker prints there is CR
-- 107.3's X.
data Loyalty
  = -- | CR 306.5a: the printed numeral, which is every planeswalker but one.
    Literal Natural.Natural
  | -- | CR 107.3's X printed as the loyalty (Nissa, Steward of Elements). A
    -- SNAPSHOT of the spell's announcement (CR 107.3m, 601.2b), read once as
    -- the permanent enters off Object.announcedX, and never a live read. Zero
    -- wherever no announcement stands behind the object: a token copy, one
    -- put onto the battlefield by an effect, a card in any zone but the stack
    -- (CR 107.3g). On the stack it is the spell's X (CR 107.3i,
    -- Projection.View.withAnnouncedX).
    Variable
  deriving (Eq, Ord, Show)
