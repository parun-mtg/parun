{-# LANGUAGE Safe #-}

module Parun.Types.ActivateManaAbilities where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The payload of Parun.Types.Effect's ActivateManaAbilities arm: each player
-- the reference names activates a mana ability of every permanent they control
-- that matches the filter (CR 608.2c, 605.3), or taps some for mana.
--
-- The filter is read in the SPELL's context, where CR 109.5's "you" is its
-- controller; the arm scopes the candidates to what the activating player
-- controls, unless `tapping` says whose they are is the filter's alone.
data ActivateManaAbilities = MkActivateManaAbilities
  { player :: PlayerRef.PlayerRef,
    filter :: Filter.Filter Keyword.Keyword,
    -- | CR 106.12: tap up to this many for mana, whoever controls them, in place of every one.
    tapping :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
