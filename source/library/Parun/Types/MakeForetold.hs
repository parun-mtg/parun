{-# LANGUAGE Safe #-}

module Parun.Types.MakeForetold where

import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ObjectRef as ObjectRef

-- | CR 702.143d's two sentences: the cards the reference names become foretold
-- cards, and the effect may give them a foretell cost.
--
-- A record where Parun.Types.Effect's MakePlotted is a bare ObjectRef, and rule
-- 702.143d's second sentence is the whole difference: CR 702.170d's cast is
-- free, so plot has no cost to carry.
data MakeForetold = MkMakeForetold
  { -- | The cards that become foretold.
    cards :: ObjectRef.ObjectRef,
    -- | CR 702.143d's "that effect may give the card a foretell cost", as the
    -- amount that cost takes off the card's OWN mana cost (Ethereal Valkyrie),
    -- the only form printed (Scryfall, 2026-09-15). Nothing leaves the card
    -- whatever foretell cost its own keyword prints (The Foretold Soldier).
    manaCostReducedBy :: Maybe ManaCost.ManaCost
  }
  deriving (Eq, Ord, Show)
