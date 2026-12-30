{-# LANGUAGE Safe #-}

module Parun.Types.PayObligation where

-- | CR 118.12's two limbs: whether the cost a clause states is one its payer
-- may decline, or one they must pay if able. CR 118.12a's "unless" is
-- @Optional@.
--
-- Parun.Types.Optionality is CR 603.5's printed "may" over the clause's own
-- instructions. A card writes only one of the two: setting both would ask
-- twice.
data PayObligation
  = -- | The payer is asked (Prompt.ChooseToPay) and may decline.
    Optional
  | -- | The payer is not asked; one who cannot pay fully has not paid (CR 118.3).
    Mandatory
  deriving (Bounded, Enum, Eq, Ord, Show)
