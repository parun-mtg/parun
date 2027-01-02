{-# LANGUAGE Safe #-}

module Parun.Types.PrintingIdentity where

import qualified Data.Char as Char
import qualified Data.Text as Text
import qualified Data.Text.Read as Read
import qualified Numeric.Natural as Natural

-- | Which printing of a card a physical card is, as a deck list's "(LEA) 161"
-- names it. Not a characteristic (CR 109.3) and not copiable (CR 707.2).
data PrintingIdentity = MkPrintingIdentity
  { -- | As MTGJSON writes it, upper case.
    set :: Text.Text,
    -- | The collector number.
    number :: Text.Text
  }
  deriving (Eq, Ord, Show)

-- | The collector number as a number: its last run of digits, 64 for "64★" and
-- 5 for The List's "10E-5"; Nothing for none
-- (docs/decisions/what-the-lowest-collector-number-is.md).
numeral :: PrintingIdentity -> Maybe Natural.Natural
numeral = either (const Nothing) (Just . fst) . Read.decimal . Text.takeWhileEnd Char.isDigit . Text.dropWhileEnd (not . Char.isDigit) . number
