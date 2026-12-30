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

-- | CR 608.2d's choice in a shared zone: what may be picked, who picks, how many, and where.
--
-- The Filter is read from the ability's perspective whoever chooses (CR 109.5).
--
-- The chooser is one seat, @Relative You@ by default (CR 608.2c). @Relative
-- Opponent@ is the seat the controller names (CR 801.5c's hand-off included). A
-- seat a trigger bound can depart before the resolution (CR 800.4g), and a ref
-- naming no seat picks nothing (CR 101.3).
data ChosenPermanents = MkChosenPermanents
  { filter :: Filter.Filter Keyword.Keyword,
    chooser :: PlayerRef.PlayerRef,
    count :: HowMany.HowMany,
    -- | CR 608.2d: the most the picks may sum to; UpTo counts only (Parun.EffectLintSpec).
    total :: Maybe TotalCap.TotalCap,
    -- | CR 400.1: the candidates' shared zone, battlefield or exile (Parun.Codec.ChosenPermanents).
    zone :: Zone.Zone,
    -- | CR 400.1: the chooser's own zones whose cards are candidates beside the shared zone's.
    --
    -- (data/scenarios/lichs-mastery-*.json)
    ownZones :: Set.Set Zone.Zone,
    -- | Whether the chooser or randomness picks, AtRandom leaving the chooser unasked.
    --
    -- (data/scenarios/vanguard/karona-false-god-avatar-exchanges-random-permanents-with-the-targeted-opponent.json)
    selection :: CardSelection.CardSelection,
    -- | CR 608.2d: the characteristics no two picks may share.
    --
    -- (data/scenarios/archenemy/running-is-useless-*.json,
    -- data/scenarios/celestial-judgment-*.json)
    differentIn :: Set.Set DifferentIn.DifferentIn
  }
  deriving (Eq, Ord, Show)
