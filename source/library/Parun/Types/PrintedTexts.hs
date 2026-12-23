{-# LANGUAGE Safe #-}

module Parun.Types.PrintedTexts where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural

-- | What MTGJSON records as printed on the pool's cards' printings, as
-- data/printed-texts.json holds it.
data PrintedTexts = MkPrintedTexts
  { -- | The day MTGJSON's data was built.
    date :: Text.Text,
    -- | By set code, then collector number, as PrintingTable.printings is: for
    -- each face of the card, in order, where in `texts` its text is, Nothing
    -- for one with none recorded. A printing with none for any face is absent.
    printings :: Map.Map Text.Text (Map.Map Text.Text [Maybe Natural.Natural]),
    -- | Each distinct text once.
    texts :: Seq.Seq Text.Text
  }
  deriving (Eq, Show)
