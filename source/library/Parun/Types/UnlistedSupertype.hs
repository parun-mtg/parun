{-# LANGUAGE Safe #-}

module Parun.Types.UnlistedSupertype where

-- | A supertype CR 205.4a's list leaves out.
data UnlistedSupertype
  = -- | While it's tapped, it has no abilities; Alpha's Continuous Artifact (Orb of Origin).
    Continuous
  | -- | Printed on Unstable's cards.
    Host
  | -- | Its activated abilities without {T} cost an additional {T}; Alpha's Mono Artifact (Orb of Origin).
    Mono
  | -- | Its activated abilities need no {T}, as any do; Alpha's Poly Artifact.
    Poly
  deriving (Bounded, Enum, Eq, Ord, Show)
