{-# LANGUAGE Safe #-}

module Parun.Types.QualityChooser where

import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.PlayerRef as PlayerRef

-- | Who makes a Parun.Types.ChooseQuality's choice.
data QualityChooser
  = -- | CR 608.2d: the one seat the reference names, the resolving controller's "you" (Persecute) or "its controller" (Pale Wayfarer).
    Player PlayerRef.PlayerRef
  | -- | CR 101.4: each player in APNAP order, each word or number written under its chooser (Object.chosenNumberBy), each subtype after the last (Object.chosenSubtype, Harsh Mercy); Distinct asks only a player who chose before, offering every word but their last (Two Streams Facility, Menacing Ogre).
    EachPlayer ChoiceDistinct.ChoiceDistinct
  deriving (Eq, Ord, Show)
