{-# LANGUAGE Safe #-}

module Parun.Types.UntapRewrite where

import qualified Data.Sequence as Seq
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword

-- | CR 614.1a / 122.1d: how a replacement rewrites a would-become-untapped
-- event.
data UntapRewrite effect
  = -- | CR 122.1d: "instead remove a stun counter from it". Engine-minted from
    -- the counters (Parun.Engine.Projection.stunOf), never authored -- the card
    -- that puts the counter on says nothing about the effect it creates, rule
    -- 122.1d does. Parun.EffectLintSpec's engineOnlyOffends rejects it.
    RemoveStunCounter
  | -- | CR 614.1a: "remove a +1/+1 counter from it instead. If you do, untap it"
    -- (Bewitching Leechcraft). With none of the kind to remove it stays tapped.
    RemoveCounterToUntap (CounterKind.CounterKind Keyword.Keyword)
  | -- | CR 614.1a: "[do something] instead" (Edge of Malacol).
    RunEffects (Seq.Seq effect)
  deriving (Eq, Ord, Show)
