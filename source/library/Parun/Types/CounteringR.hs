{-# LANGUAGE Safe #-}

module Parun.Types.CounteringR where

import qualified Data.Sequence as Seq
import qualified Parun.Types.ControllerRelation as ControllerRelation

-- | The payload of Parun.Types.ReplacementEffect's CounteringR arm: whose
-- spells and abilities' countering of a spell is intercepted (CR 701.6a /
-- 614.1a), and the effects that happen instead -- Guile's exile and free play.
--
-- Parametric in the effect for Parun.Types.DamageR's reason.
data CounteringR effect = MkCounteringR
  { -- | CR 109.5: who controls the countering spell or ability -- Guile's "a
    -- spell or ability you control".
    whose :: ControllerRelation.ControllerRelation,
    instead :: Seq.Seq effect
  }
  deriving (Eq, Ord, Show)
