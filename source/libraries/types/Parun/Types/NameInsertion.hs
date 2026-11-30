{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.NameInsertion where

import qualified Data.Data as Data
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural

-- | CR 123.6b-c: a name sticker's effect, its word after this many words.
data NameInsertion = MkNameInsertion
  { word :: Text.Text,
    after :: Natural.Natural
  }
  deriving (Data.Data, Eq, Ord, Show)
