{-# LANGUAGE Safe #-}

module Parun.Types.QualityChooser where

import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.PlayerRef as PlayerRef

-- | Who makes a Parun.Types.ChooseQuality's choice.
data QualityChooser
  = -- | CR 608.2d: the one seat the reference names, the resolving controller's "you" (Persecute) or "its controller" (Pale Wayfarer).
    Player PlayerRef.PlayerRef
  | -- | CR 101.4: each player the reference names, in APNAP order (each player, or Expert-Level Safe's "you and target opponent each"), each word or number written under its chooser (ObjectChoices.numberBy), each subtype after the last with its chooser (ObjectChoices.subtype, Harsh Mercy); Distinct asks only a player who chose before, offering every word but their last (Two Streams Facility, Menacing Ogre).
    EachPlayer PlayerRef.PlayerRef ChoiceDistinct.ChoiceDistinct
  deriving (Eq, Ord, Show)
