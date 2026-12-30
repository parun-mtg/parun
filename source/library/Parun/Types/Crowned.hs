{-# LANGUAGE Safe #-}

module Parun.Types.Crowned where

-- | A player paired with a Parun.Types.Crown or, where the question is only who
-- holds it, a Parun.Types.SoleDesignation.
data Crowned crown player = MkCrowned
  { crown :: crown,
    player :: player
  }
  deriving (Eq, Ord, Show)
