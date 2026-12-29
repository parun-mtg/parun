{-# LANGUAGE Safe #-}

module Parun.Types.CounterName where

import qualified Data.Text as Text

-- | The NAME a card prints for a counter kind no rule in the CR reads (Gemstone
-- Caverns' luck counter). Counters with the same name are interchangeable (CR
-- 122.1), so the name IS the kind's identity: exact equality, with no case
-- folding or slugging.
--
-- 'UnsafeMkCounterName' because the bare constructor sidesteps an invariant.
-- Parun.Codec.CounterName.make maintains it, there rather than here because it
-- must consult every Parun.Types.CounterKind constructor's spelling, and that
-- module imports this one. Parun.Engine.Keyword.chargeCounter is the one
-- spelling the ENGINE mints (CR 702.184a, 702.44a).
--
-- Ord is load-bearing: this ends up inside a Map key.
newtype CounterName = UnsafeMkCounterName
  { unwrap :: Text.Text
  }
  deriving (Eq, Ord, Show)
