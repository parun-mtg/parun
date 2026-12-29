{-# LANGUAGE Safe #-}

module Parun.Types.ActivateManaAbilities where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The payload of Parun.Types.Effect's ActivateManaAbilities arm: each player
-- the reference names activates a mana ability of every permanent they
-- control that matches the filter (Drain Power; CR 608.2c, 605.3).
--
-- The player activating chooses which ability of each (CR 602.2, 602.2a).
--
-- Control is not in the filter, which is read in the SPELL's context, where CR
-- 109.5's "you" is its controller; the arm scopes the candidates to what the
-- activating player controls.
data ActivateManaAbilities = MkActivateManaAbilities
  { player :: PlayerRef.PlayerRef,
    filter :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
