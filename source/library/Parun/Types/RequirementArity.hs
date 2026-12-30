{-# LANGUAGE Safe #-}

module Parun.Types.RequirementArity where

-- | CR 508.1d / 509.1c: how many requirements one printed sentence states over
-- the creatures its subject clause names. The subject clause doesn't say which.
data RequirementArity
  = -- | One requirement per creature the subject names.
    EachSubject
  | -- | ONE requirement any member of the subject obeys; on an attack, one per controlling player.
    AnySubject
  deriving (Bounded, Enum, Eq, Ord, Show)
