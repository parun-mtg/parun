{-# LANGUAGE Safe #-}

module Parun.Types.MergeComponent where

import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.MeldSource as MeldSource
import qualified Parun.Types.PrintingId as PrintingId

-- | CR 731.2: one component of a merged permanent: what represents it, and
-- which kind it is, for CR 731.2d and for CR 731.3's departure, where a token
-- ceases to exist (CR 111.7).
data MergeComponent
  = -- | CR 108.2: a card component, with the identity it keeps (CR 108.3).
    OfCard ComponentCard.ComponentCard
  | -- | CR 111.3 / 111.13: a token or a merged copy of a spell, by its printing and Object.identity.
    OfToken PrintingId.PrintingId (Maybe CardIdentity.CardIdentity)
  | -- | CR 701.42a: a melded permanent, as one component that two cards represent.
    --
    -- That it is one and not two:
    -- docs/decisions/whether-a-melded-permanent-is-one-mutate-component-or-two.md.
    -- CR 731.3's departure still puts down both cards
    -- (Parun.Engine.Game.componentsOf).
    OfMeld MeldSource.MeldSource
  deriving (Eq, Ord, Show)
