{-# LANGUAGE Safe #-}

module Parun.Types.Replace where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.Uses as Uses

-- | CR 614: install a floating replacement effect.
data Replace card ability effect = MkReplace
  { duration :: Duration.Duration,
    uses :: Uses.Uses,
    origin :: ReplacementOrigin.ReplacementOrigin,
    -- | The clause's "if", asked as the event would happen (CR 614.1), never at installation.
    condition :: Maybe Condition.Condition,
    effect :: ReplacementEffect.ReplacementEffect card ability effect
  }
  deriving (Eq, Ord, Show)
