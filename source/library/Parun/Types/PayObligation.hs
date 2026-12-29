{-# LANGUAGE Safe #-}

module Parun.Types.PayObligation where

-- | CR 118.12's two limbs: whether the cost a clause states is one its payer
-- may decline, or one they must pay if able.
--
-- @Optional@ is the unmarked case and covers CR 118.12a's whole rewriting: "[Do
-- something] unless [a player does something else]" reads as a "may", so Mana
-- Leak and ward (CR 702.21a) are optional. @Mandatory@ is Standstill's
-- "sacrifice this enchantment. If you do".
--
-- NOT Parun.Types.Optionality, which is CR 603.5's printed "may" over the
-- clause's own instructions. The two sit on one clause, and a card writes
-- exactly one of them: setting both would ask twice.
data PayObligation
  = -- | The payer is asked (Prompt.ChooseToPay) and may decline.
    Optional
  | -- | The payer is not asked. CR 118.3 still governs: a payer who cannot pay
    -- fully has not paid, and the "can't" branch runs.
    Mandatory
  deriving (Bounded, Enum, Eq, Ord, Show)
