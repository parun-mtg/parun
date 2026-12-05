{-# LANGUAGE Safe #-}

module Parun.Types.CastUnderWay where

import qualified Data.Set as Set
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 601.2: a spell being cast as something happened -- its caster, and the
-- keywords it had then (Scratch.casting).
data CastUnderWay = MkCastUnderWay
  { player :: PlayerId.PlayerId,
    keywords :: Set.Set Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
