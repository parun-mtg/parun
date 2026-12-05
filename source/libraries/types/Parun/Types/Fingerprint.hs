{-# LANGUAGE Safe #-}

module Parun.Types.Fingerprint where

import qualified Data.Word as Word

-- | A hash of a game state that two states CR 733.3 compares as equal always
-- share (Parun.Engine.Fragmented.fingerprint), so a mismatch settles a
-- comparison without rendering either state.
newtype Fingerprint = MkFingerprint
  { unwrap :: Word.Word64
  }
  deriving (Eq, Ord, Show)
