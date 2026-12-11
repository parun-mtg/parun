{-# LANGUAGE Safe #-}

module Parun.Types.Crown where

-- | A designation one player at a time holds, with CR 726.2's two inherent
-- triggers: the monarch, and the head chef that is "like the monarch" but for
-- its end-step reward (Ms. Bumbleflower, No Longer Kind's reminder text). A
-- payload rather than a field, opcode and trigger apiece, by
-- Parun.Types.Scaling's argument: what separates them is WHICH crown.
--
-- Only the monarch's own wording reaches the rest of CR 726: Palace Jailer's
-- watch, "whenever you become the monarch" and "can't become the monarch" name
-- it alone, and read the Monarch crown.
data Crown
  = -- | CR 726.1: the monarch, who draws a card at their end step.
    Monarch
  | -- | The head chef, who creates a Food token at their end step.
    HeadChef
  deriving (Bounded, Enum, Eq, Ord, Show)
