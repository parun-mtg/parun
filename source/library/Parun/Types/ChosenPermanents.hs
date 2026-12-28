{-# LANGUAGE Safe #-}

module Parun.Types.ChosenPermanents where

import qualified Data.Set as Set
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.Zone as Zone

-- | CR 608.2d's choice in a shared zone: what may be picked, WHO picks, how
-- many, and where.
--
-- The Filter is read from the ABILITY's perspective whoever chooses (CR 109.5):
-- Wormfang Crab's "a permanent you control" keeps meaning the Crab's controller
-- when an opponent is the one naming it.
--
-- The CHOOSER is a PlayerRef naming ONE seat, @Relative You@ being CR 608.2c's
-- default; Wormfang Crab's is @Relative Opponent@, the seat the controller
-- names (CR 801.5c's hand-off included,
-- Parun.Engine.Resolve.Common.askedChooser). A seat a TRIGGER bound can depart
-- before the resolution, so CR 800.4g's departed chooser is reachable from
-- here.
--
-- A ref naming NO seat names no permanent either, and that share of the
-- instruction is ignored (CR 101.3), as
-- Parun.Engine.Resolve.Common.chooseCardFromAmong reads it.
data ChosenPermanents = MkChosenPermanents
  { filter :: Filter.Filter Keyword.Keyword,
    chooser :: PlayerRef.PlayerRef,
    count :: HowMany.HowMany,
    -- | CR 608.2d: the most the picks may sum to -- Destined Confrontation's
    -- "with total power 4 or less". Beside a count of UpTo only
    -- (Parun.EffectLintSpec).
    total :: Maybe TotalCap.TotalCap,
    -- | CR 400.1: the shared zone the candidates are in -- the battlefield, or
    -- Mirror of Fate's exile. Parun.Codec.ChosenPermanents refuses any other.
    zone :: Zone.Zone,
    -- | CR 400.1: per-player zones whose cards, the chooser's own, are
    -- candidates beside the shared zone's -- Lich's Mastery's "a card from
    -- your hand or graveyard". Proved by the Lich's Mastery scenarios.
    ownZones :: Set.Set Zone.Zone,
    -- | Whether the chooser picks or randomness does, AtRandom leaving the
    -- chooser unasked: Karona, False God Avatar's "a permanent you control
    -- chosen at random". Proved by its scenarios.
    selection :: CardSelection.CardSelection,
    -- | CR 608.2d: the characteristics no two picks may share -- Running Is
    -- Useless's "with different mana values". Proved by its scenario, and
    -- beside an exact count by Celestial Judgment's.
    differentIn :: Set.Set DifferentIn.DifferentIn
  }
  deriving (Eq, Ord, Show)
