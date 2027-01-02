{-# LANGUAGE Safe #-}

module Parun.Types.SetEntry where

import qualified Data.Text as Text
import qualified Data.Text.Read as Read
import qualified Numeric.Natural as Natural

-- | One set of data/printings.json, as MTGJSON records it.
data SetEntry = MkSetEntry
  { name :: Text.Text,
    -- | The day it was released, "2023-04-21".
    released :: Text.Text,
    -- | MTGJSON's kind of set, "expansion" or "funny", a list it adds to.
    kind :: Text.Text,
    -- | Was it released only online?
    digital :: Bool
  }
  deriving (Eq, Show)

-- | The year of `released`, Nothing where it doesn't begin with one.
year :: SetEntry -> Maybe Natural.Natural
year = either (const Nothing) (Just . fst) . Read.decimal . released
