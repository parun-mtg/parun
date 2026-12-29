{-# LANGUAGE Safe #-}

module Parun.Types.DieRollR where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DieRollRewrite as DieRollRewrite

-- | The payload of Parun.Types.ReplacementEffect's DieRollR arm: whose die
-- rolls are intercepted (CR 706.1 / 614.1a), and what happens instead.
--
-- A bare ControllerRelation: the die's size and the count belong to the
-- instruction. Pokey, the Scallywagg's "a d20" is part of its rewrite's own
-- meaning (DieRollRewrite.FlipCoinInstead).
data DieRollR = MkDieRollR
  { whose :: ControllerRelation.ControllerRelation,
    rewrite :: DieRollRewrite.DieRollRewrite
  }
  deriving (Eq, Ord, Show)
