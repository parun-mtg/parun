{-# LANGUAGE Safe #-}

module Parun.Types.ChooseNumber where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's ChooseNumber arm: where the number is
-- bound, and the most it may be, read as the choice is asked (CR 608.2h); "any
-- number" is unbounded (CR 107.1c).
--
-- The chooser is a PlayerRef naming one seat, by default the resolving
-- controller (CR 608.2c). A ref naming no seat names no number, and the
-- instruction is ignored (CR 101.3).
data ChooseNumber = MkChooseNumber
  { slot :: SlotName.SlotName,
    -- | The least number the chooser may name (CR 608.2d): Mindblaze's "a
    -- number greater than 0" is 1, "any number" 0.
    least :: Natural.Natural,
    upTo :: Maybe Quantity.Quantity,
    chooser :: PlayerRef.PlayerRef,
    -- | Whether the chooser picks the number or randomness does, each number
    -- from zero to the bound equally likely (Jaya Ballard Avatar); at random
    -- the chooser is unread.
    --
    -- Unprinted: a random number with no bound, with a chooser, or with a
    -- floor; Parun.FilterPositionLintSpec's "no card writes a random
    -- ChooseNumber with no bound, a chooser or a floor" keeps all three out of
    -- card data.
    selection :: CardSelection.CardSelection
  }
  deriving (Eq, Ord, Show)
