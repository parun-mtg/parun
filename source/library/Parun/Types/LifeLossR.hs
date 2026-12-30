{-# LANGUAGE Safe #-}

module Parun.Types.LifeLossR where

import qualified Parun.Types.LifeLossPattern as LifeLossPattern
import qualified Parun.Types.LifeLossRewrite as LifeLossRewrite

-- | Which life losses a replacement intercepts, and what happens instead.
data LifeLossR = MkLifeLossR
  { matching :: LifeLossPattern.LifeLossPattern,
    rewrite :: LifeLossRewrite.LifeLossRewrite
  }
  deriving (Eq, Ord, Show)
