{-# LANGUAGE Safe #-}

module Parun.Types.Companion where

import qualified Parun.Types.OutsideCard as OutsideCard

-- | CR 702.139a: one card a player may use once as their companion (Parun.Types.CompanionUse).
data Companion = MkCompanion
  { -- | Where it is outside the game; a made one is named by its printing alone.
    card :: OutsideCard.OutsideCard,
    -- | Whether an effect made it, so that it is in no sideboard and no wish finds it.
    made :: Bool,
    -- | CR 116.2g: whether it has been used this game, by the special action or its cast.
    --
    -- Kept once taken, so that what has been chosen or added this game can be read.
    taken :: Bool
  }
  deriving (Eq, Ord, Show)
