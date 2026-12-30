{-# LANGUAGE Safe #-}

module Parun.Types.LibraryDepth where

import qualified Numeric.Natural as Natural

-- | How far down a library a conjured card lands. Conjure is digital-only and in no rule of the CR.
--
-- A depth past the bottom lands on the bottom (Approach of the Second Sun's
-- ruling).
data LibraryDepth
  = -- | This many cards down, 1 being the top (Calim, Djinn Emperor).
    FromTop Natural.Natural
  | -- | At random among the top this-many places (Mine Security).
    AtRandomInTop Natural.Natural
  deriving (Eq, Ord, Show)
