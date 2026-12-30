{-# LANGUAGE Safe #-}

module Parun.Types.CardTypeOffer where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ExiledPile as ExiledPile

-- | The card types Parun.Types.ChosenQuality's CardType arm has its chooser
-- pick one of (CR 205.2a).
data CardTypeOffer
  = -- | Every card type (Umori, the Collector).
    Every
  | -- | The types the card lists (Archon of Valor's Reach).
    Listed (NonEmpty.NonEmpty CardType.CardType)
  | -- | CR 607.2a / 702.167c: each type at least this many cards of the pile have as it is chosen.
    --
    -- The craft link needs EntryRewrite.RunEffects and not ChooseQuality (Apex
    -- Observatory).
    SharedIn Natural.Natural ExiledPile.ExiledPile
  deriving (Eq, Ord, Show)
