{-# LANGUAGE Safe #-}

module Parun.Types.DamageSources where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SourceDealtDamage as SourceDealtDamage
import qualified Parun.Types.WhichTurn as WhichTurn

-- | CR 120.1 / 608.2i: which of a turn's damage events
-- Parun.Types.ObjectRef's DamageSources takes the sources of.
data DamageSources = MkDamageSources
  { -- | Which damage counts: its kind and its recipients.
    dealt :: SourceDealtDamage.SourceDealtDamage Keyword.Keyword,
    -- | The source as it dealt the damage (CR 608.2h), read off the event's deal-time riders.
    by :: Filter.Filter Keyword.Keyword,
    -- | Which turn's damage.
    --
    -- Unprinted: any but this turn and last turn; Parun.EffectLintSpec's "no
    -- card writes a tally window nothing prints" keeps it out of card data.
    turn :: WhichTurn.WhichTurn
  }
  deriving (Eq, Ord, Show)
