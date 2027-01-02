{-# LANGUAGE Safe #-}

module Parun.Types.TokenLot where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Card as Card
import qualified Parun.Types.ShownDie as ShownDie
import qualified Parun.Types.TokenCopy as TokenCopy

-- | CR 111.1: some number of tokens of one shape, as one creation event would
-- make them. The event has one lot per kind the instruction names, until a
-- replacement appends or swaps some (Parun.Types.TokenR.plus).
data TokenLot = MkTokenLot
  { card :: Card.Card,
    -- | CR 707.1: what a copy token copies; Nothing for a token whose text is given.
    copy :: Maybe TokenCopy.TokenCopy,
    count :: Natural.Natural,
    -- | CR 614.16: whether an effect makes this lot, not CR 118.12's cost unless a row changes it.
    byEffect :: Bool,
    -- | The die each token of this lot is; Nothing for a lot a replacement appended or swapped in.
    die :: Maybe (ShownDie.ShownDie Natural.Natural),
    -- | CR 903.3: whether each is its creator's commander, never so for a lot a replacement supplied.
    commander :: Bool
  }
  deriving (Eq, Ord, Show)
