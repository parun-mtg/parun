{-# LANGUAGE Safe #-}

module Parun.Types.PrintingIdentity where

import qualified Data.Text as Text

-- | Which printing of a card a physical card is, as a deck list's
-- "(LEA) 161" names it. Not a characteristic (CR 109.3) and not copiable (CR
-- 707.2), so no rule reads it.
data PrintingIdentity = MkPrintingIdentity
  { -- | As MTGJSON writes it, upper case.
    set :: Text.Text,
    -- | The collector number.
    number :: Text.Text
  }
  deriving (Eq, Ord, Show)
