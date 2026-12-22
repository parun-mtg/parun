{-# LANGUAGE Safe #-}

module Parun.Types.BlockCompany where

-- | Which other creatures may be blocking beside a blocking creature.
data BlockCompany
  = -- | CR 509.1g: any, or none.
    AnyCompany
  | -- | CR 506.5: no other creature is blocking.
    Alone
  deriving (Bounded, Enum, Eq, Ord, Show)
