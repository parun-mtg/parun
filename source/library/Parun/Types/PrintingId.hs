{-# LANGUAGE Safe #-}

module Parun.Types.PrintingId where

import qualified Numeric.Natural as Natural

-- | Which printing, within one game: an index into Bookkeeping.printings.
-- Minted only by Parun.Engine.Game.intern, so an id naming nothing is
-- unconstructible. Game-local because the registry cannot cover a token or an
-- emblem (CR 111.3, 114.3).
newtype PrintingId = MkPrintingId
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
