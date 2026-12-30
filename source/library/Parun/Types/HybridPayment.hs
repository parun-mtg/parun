{-# LANGUAGE Safe #-}

module Parun.Types.HybridPayment where

-- | CR 107.4e: WHICH of a monocolored hybrid symbol's two ways it is paid,
-- announced one symbol at a time (CR 118.13a, 118.13b, 118.13c). The
-- colour/colour hybrid {W/U} is announced as the mana type itself
-- (Parun.Types.Prompt.AnnounceHybridHalf).
data HybridPayment
  = -- | CR 107.4e: one mana of the symbol's stated type.
    PaysTyped
  | -- | CR 107.4e: two generic mana, which CR 118.7a's reductions come off (CR 601.2b).
    PaysGeneric
  deriving (Eq, Ord, Show)
