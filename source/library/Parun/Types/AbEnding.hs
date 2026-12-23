{-# LANGUAGE Safe #-}

module Parun.Types.AbEnding where

import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerId as PlayerId

-- | How one of `parun ab`'s games ended.
data AbEnding
  = -- | This player won, on this turn.
    Won !PlayerId.PlayerId !Natural.Natural
  | -- | A draw, on this turn.
    Drawn !Natural.Natural
  | -- | No result, for this reason: not a draw.
    Failed !Text.Text
  deriving (Eq, Show)
