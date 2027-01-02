{-# LANGUAGE Safe #-}

module Parun.Types.Loyalty where

import qualified Numeric.Natural as Natural

-- | CR 306.5a: the printed loyalty, a copiable characteristic (CR 109.3,
-- 707.2). On the battlefield loyalty is the count of loyalty counters instead
-- (CR 306.5c).
data Loyalty
  = -- | CR 306.5a: a printed numeral.
    Literal Natural.Natural
  | -- | CR 107.3: the spell's X, read once as the permanent enters (CR 107.3m); 0 if none was.
    Variable
  | -- | A printed "*", which an ability of the card says; 0 off the battlefield.
    Star
  deriving (Eq, Ord, Show)
