{-# LANGUAGE Safe #-}

module Parun.Types.MayScope where

-- | CR 118.12 / 603.5: where a clause's printed "may" stands relative to the
-- cost its gate offers on resolution, which decides which question is asked
-- first.
data MayScope
  = -- | The "may" is the "[effect]" after the payment, asked only on the branch the answer admits: Wandering Archaic's "If they don't, you may copy that spell" (CR 118.12).
    AfterOffer
  | -- | The "may" covers the whole instruction, the offer included, so it is asked first and a decline offers nothing: Complicate's "you may counter target spell unless its controller pays {1}" (CR 118.12a).
    OverOffer
  deriving (Bounded, Enum, Eq, Ord, Show)
