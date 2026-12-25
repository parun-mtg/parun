{-# LANGUAGE Safe #-}

module Parun.Types.ChoiceReading where

import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal

-- | CR 607.2d: which of the source's ordered choices of one quality a reader
-- compares the candidate against.
data ChoiceReading
  = -- | CR 607.2d: the choice at one ordinal (Kindred Judgment, Illusionary Terrain).
    At ChoiceOrdinal.ChoiceOrdinal
  | -- | CR 101.4: any of them, "a type chosen this way" when each player chose one (Harsh Mercy).
    AnyChoice
  | -- | CR 101.4: the ones the candidate's owner chose, NameChooser.CandidateOwner's twin: "that type from their graveyard" (Grave Sifter, CR 400.3).
    CandidateOwner
  deriving (Eq, Ord, Show)
