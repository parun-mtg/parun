{-# LANGUAGE Safe #-}

module Parun.Types.ObjectCount where

import qualified Parun.Types.CostAmount as CostAmount

-- | How many matching objects a cost takes: Parun.Types.Sacrifice's
-- permanents, Parun.Types.DiscardCards', Parun.Types.CardsFromHand's and
-- Parun.Types.MoveCardsFromGraveyard's cards, or
-- Parun.Types.CountersFromPermanents' counters.
data ObjectCount
  = -- | This many: Cathartic Reunion's "Discard two cards".
    Exactly CostAmount.CostAmount
  | -- | Every matching object, so nothing is chosen and none is needed: Slate of
    -- Ancestry's "Discard your hand" (CR 701.9a), Sasaya, Orochi Ascendant's
    -- "Reveal your hand" (CR 701.20a), Soulblast's "sacrifice all
    -- creatures you control" (CR 701.21a), Grip of Amnesia's "exiles all cards
    -- from their graveyard" (CR 406.2).
    Every
  deriving (Eq, Ord, Show)
