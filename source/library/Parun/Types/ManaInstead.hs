{-# LANGUAGE Safe #-}

module Parun.Types.ManaInstead where

import qualified Parun.Types.ColorWording as ColorWording
import qualified Parun.Types.ManaType as ManaType

-- | CR 106.12b / 614.1a: the type a ManaR row makes the production it watches
-- produce instead of any other type.
data ManaInstead
  = -- | CR 106.1b: this type (Naked Singularity's "Plains produce {R}"), stated as the wording says.
    OfType ManaType.ManaType ColorWording.ColorWording
  | -- | CR 105.4: one color, chosen by the row's controller (Pulse of Llanowar).
    AnyColor
  | -- | CR 608.2h: the color the row's source chose, as the row began (Hall of Gemstone).
    ChosenColor
  deriving (Eq, Ord, Show)
