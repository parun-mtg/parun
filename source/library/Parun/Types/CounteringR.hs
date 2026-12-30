{-# LANGUAGE Safe #-}

module Parun.Types.CounteringR where

import qualified Data.Sequence as Seq
import qualified Parun.Types.ControllerRelation as ControllerRelation

-- | Whose spells and abilities' countering of a spell is intercepted (CR 701.6a
-- / 614.1a), and the effects that happen instead.
data CounteringR effect = MkCounteringR
  { -- | CR 109.5: who controls the countering spell or ability.
    whose :: ControllerRelation.ControllerRelation,
    instead :: Seq.Seq effect
  }
  deriving (Eq, Ord, Show)
