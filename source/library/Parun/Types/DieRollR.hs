{-# LANGUAGE Safe #-}

module Parun.Types.DieRollR where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DieRollRewrite as DieRollRewrite

-- | The payload of Parun.Types.ReplacementEffect's DieRollR arm: whose die
-- rolls are intercepted (CR 706.1 / 614.1a), and what happens instead.
data DieRollR = MkDieRollR
  { whose :: ControllerRelation.ControllerRelation,
    rewrite :: DieRollRewrite.DieRollRewrite
  }
  deriving (Eq, Ord, Show)
