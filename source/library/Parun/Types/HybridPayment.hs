{-# LANGUAGE Safe #-}

module Parun.Types.HybridPayment where

-- | CR 107.4e: WHICH of a monocolored hybrid symbol's two ways it is paid,
-- announced one symbol at a time as the spell or ability is proposed (CR
-- 118.13a, 601.2b), or immediately before a resolution-time, special action's,
-- attack or block cost is paid (CR 118.13b, 118.13c).
--
-- Neither way needs a payload: the type is the symbol's own and the {2} is
-- fixed by CR 107.4e. The colour/colour hybrid {W/U} is not this type: its
-- announcement answers with the mana type itself
-- (Parun.Types.Prompt.AnnounceHybridHalf).
data HybridPayment
  = -- | CR 107.4e: one mana of the symbol's stated type.
    PaysTyped
  | -- | CR 107.4e: two mana of any type, which CR 601.2b's nonhybrid equivalent
    -- writes as {2} -- generic mana, and so the component CR 118.7a's reductions
    -- come off.
    PaysGeneric
  deriving (Eq, Ord, Show)
