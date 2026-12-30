{-# LANGUAGE Safe #-}

module Parun.Types.Discard where

import qualified Parun.Types.AnyNumberDiscard as AnyNumberDiscard
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.TheseDiscard as TheseDiscard

-- | The payload of Parun.Types.Effect's Discard arm: which cards CR 701.9a
-- moves from their owner's hand to their graveyard.
--
-- CR 701.9b's choice only arises where the effect states a number. A card that
-- names the set leaves nothing to choose, so the engine must not prompt there.
data Discard
  = -- | CR 701.9b: each player named picks, capped at the hand (CR 609.3), a whole hand unasked.
    Counted CountedDiscard.CountedDiscard
  | -- | CR 701.9a: the ref names the cards, perhaps several players', each discarded by its owner.
    These TheseDiscard.TheseDiscard
  | -- | CR 701.9b / 107.1c: each player named picks any number of matching cards, none included.
    AnyNumber AnyNumberDiscard.AnyNumberDiscard
  deriving (Eq, Ord, Show)
