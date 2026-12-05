{-# LANGUAGE Safe #-}

module Parun.Types.ObjectId where

import qualified Data.Word as Word

-- | Fixed-width rather than 'Numeric.Natural.Natural': every map keyed on an
-- id compares it, and a 'Word.Word64' compares in one instruction.
newtype ObjectId = MkObjectId
  { unwrap :: Word.Word64
  }
  deriving (Eq, Ord, Show)
