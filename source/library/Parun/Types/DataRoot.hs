{-# LANGUAGE Safe #-}

module Parun.Types.DataRoot where

-- | The directory holding the data parun reads: cards, decks, formats,
-- scenarios and the rest, each at a fixed name beneath it. Chosen with
-- `--data` (Parun.CommandLine.dataOption) and passed down, never found.
newtype DataRoot = MkDataRoot
  { unwrap :: FilePath
  }
  deriving (Eq, Show)
