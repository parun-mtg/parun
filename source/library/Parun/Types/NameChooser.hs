{-# LANGUAGE Safe #-}

module Parun.Types.NameChooser where

-- | Whose CR 201.4 chosen name Filter.HasChosenName compares against, where
-- several players each chose one.
data NameChooser
  = -- | Any chooser's (Null Chamber).
    AnyChooser
  | -- | The name the candidate's owner chose (Conundrum Sphinx).
    CandidateOwner
  deriving (Bounded, Enum, Eq, Ord, Show)
