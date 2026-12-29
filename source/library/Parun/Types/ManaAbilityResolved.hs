{-# LANGUAGE Safe #-}

module Parun.Types.ManaAbilityResolved where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ObjectId as ObjectId

-- | CR 605.3b / CR 605.4a: a mana ability resolved, which permanent's it was,
-- and how much mana it produced. The PERMANENT, both rules leaving an
-- ability object uncreated.
--
-- The AMOUNT is here because nothing on the board can answer for it
-- afterwards. The WHOLE yield, not the activating player's share: CR 106.4 may
-- split an activation's mana between pools (Yurlok of Scorch Thrash), and "the
-- amount of mana this creature produced" (Tyvar the Bellicose) asks what the
-- permanent made.
data ManaAbilityResolved = MkManaAbilityResolved
  { permanent :: ObjectId.ObjectId,
    amount :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
