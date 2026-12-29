{-# LANGUAGE Safe #-}

module Parun.Exceptions.InvalidCorpus where

import qualified Control.Exception as Exception
import qualified Data.List as List

-- | A file registry's lookup or enumeration reached files it could not use:
-- files that would not parse, or one name claimed by more than one card.
-- Every problem among the files reached rather than the first (#167).
--
-- Rendered `problems` because this layer sits above `types` and cannot speak
-- CardName.
data InvalidCorpus = MkInvalidCorpus
  { root :: FilePath,
    problems :: [String]
  }
  deriving (Eq, Ord, Show)

-- | The problems on one line, each already naming its file.
instance Exception.Exception InvalidCorpus where
  displayException corpus = "card files under " <> root corpus <> " cannot be used: " <> List.intercalate "; " (problems corpus)
