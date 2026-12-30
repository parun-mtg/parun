{-# LANGUAGE Safe #-}

module Parun.Types.AbilityAct where

-- | Which happening to an ability a Parun.Types.TimesHappened counts.
data AbilityAct
  = -- | CR 602.2: it was activated.
    Activated
  | -- | CR 608.2n: it resolved.
    Resolved
  deriving (Bounded, Enum, Eq, Ord, Show)
