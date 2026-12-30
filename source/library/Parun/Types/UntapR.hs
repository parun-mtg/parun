{-# LANGUAGE Safe #-}

module Parun.Types.UntapR where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.UntapRewrite as UntapRewrite

-- | When a permanent's untap is intercepted, and what happens instead.
data UntapR effect = MkUntapR
  { -- | CR 614.1a: the permanents it covers; Nothing is the row's own source.
    matching :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 502.3: the step of its controller's it must be; Nothing is every untap (CR 122.1d).
    during :: Maybe Phase.Phase,
    rewrite :: UntapRewrite.UntapRewrite effect
  }
  deriving (Eq, Ord, Show)
