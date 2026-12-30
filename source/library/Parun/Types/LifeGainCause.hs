{-# LANGUAGE Safe #-}

module Parun.Types.LifeGainCause where

-- | CR 119.10 / 609.1: which life gains a Parun.Types.LifeGainR row admits, by what caused them.
data LifeGainCause
  = -- | CR 119.10: any gain, whatever caused it.
    AnyCause
  | -- | CR 609.1: a gain caused by a spell or ability the gainer controls, never combat lifelink.
    ByOwnSpellOrAbility
  deriving (Bounded, Enum, Eq, Ord, Show)
