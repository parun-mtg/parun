{-# LANGUAGE Safe #-}

module Parun.Types.QualityChooser where

import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.PlayerRef as PlayerRef

-- | Who makes a Parun.Types.ChooseQuality's choice.
data QualityChooser
  = -- | CR 608.2d: the one seat the reference names.
    Player PlayerRef.PlayerRef
  | -- | CR 101.4: each player named, in APNAP order, recorded apart; Distinct bars their own last.
    EachPlayer PlayerRef.PlayerRef ChoiceDistinct.ChoiceDistinct
  deriving (Eq, Ord, Show)
