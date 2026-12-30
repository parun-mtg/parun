{-# LANGUAGE Safe #-}

module Parun.Types.Activation where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Choices as Choices
import qualified Parun.Types.Reference as Reference

-- | CR 602.2: activating one ability of one object, and the choices it asks.
data Activation = MkActivation
  { object :: Reference.Reference,
    -- | Its index among the object's activated abilities; Nothing is any, two being ambiguous.
    ability :: Maybe Natural.Natural,
    choices :: Choices.Choices
  }
  deriving (Eq, Ord, Show)
