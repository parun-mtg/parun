{-# LANGUAGE Safe #-}

module Parun.Types.Performance where

import qualified Data.Sequence as Seq
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword

-- | CR 116.2: what a special action printed as instructions does, and when its
-- controller may take it.
data Performance effect = MkPerformance
  { -- | When it may be taken, every clause holding: Talon Gates' "any time you could cast a sorcery" (CR 307.5).
    --
    -- Unprinted: a limit on how many times, which
    -- Parun.Engine.ActivationRestriction counts for an activated ability alone.
    -- Parun.EffectLintSpec's "only a plane or a conspiracy grants a special
    -- action of instructions" keeps it out of card data.
    restrictions :: [ActivationRestriction.ActivationRestriction],
    -- | What its controller pays to take it.
    cost :: Cost.Cost Keyword.Keyword,
    -- | What it does, in written order, without the stack (CR 116.1).
    effects :: Seq.Seq effect
  }
  deriving (Eq, Ord, Show)
