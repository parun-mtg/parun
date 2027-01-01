{-# LANGUAGE Safe #-}

module Parun.Types.Played where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Parun.Types.Label as Label
import qualified Parun.Types.Sitting as Sitting

-- | What a recorded game was played with, which its replay does not read.
data Played = MkPlayed
  { -- | The version of Parun that played it.
    version :: Text.Text,
    -- | Who played each seat, earliest first.
    seats :: Map.Map Label.Label (NonEmpty.NonEmpty Sitting.Sitting)
  }
  deriving (Eq, Ord, Show)
