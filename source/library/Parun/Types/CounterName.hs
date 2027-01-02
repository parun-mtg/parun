{-# LANGUAGE Safe #-}

module Parun.Types.CounterName where

import qualified Data.Text as Text

-- | The NAME a card prints for a counter kind no rule in the CR reads. The name
-- IS the kind's identity (CR 122.1): exact equality, with no case folding or
-- slugging.
--
-- Build one with Parun.Codec.CounterName.make, which refuses every
-- Parun.Types.CounterKind constructor's spelling.
-- Parun.Engine.Keyword.chargeCounter is the one spelling the ENGINE mints
-- (CR 702.184a, 702.44a), and primevalCounter beside it the one it gives a
-- meaning.
--
-- Ord is load-bearing: this ends up inside a Map key.
newtype CounterName = UnsafeMkCounterName
  { unwrap :: Text.Text
  }
  deriving (Eq, Ord, Show)
