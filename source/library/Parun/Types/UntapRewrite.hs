{-# LANGUAGE Safe #-}

module Parun.Types.UntapRewrite where

import qualified Data.Sequence as Seq
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword

-- | CR 614.1a / 122.1d: how a replacement rewrites a would-become-untapped
-- event.
data UntapRewrite effect
  = -- | CR 122.1d: remove a stun counter instead. Engine-minted; Parun.EffectLintSpec rejects it.
    RemoveStunCounter
  | -- | CR 614.1a: remove a counter of this kind to untap; with none to remove it stays tapped.
    RemoveCounterToUntap (CounterKind.CounterKind Keyword.Keyword)
  | -- | CR 614.1a: do these effects instead.
    RunEffects (Seq.Seq effect)
  deriving (Eq, Ord, Show)
