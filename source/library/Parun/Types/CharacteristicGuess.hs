{-# LANGUAGE Safe #-}

module Parun.Types.CharacteristicGuess where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.ObjectRef as ObjectRef

-- | The payload of Parun.Types.GuessSubject's Characteristic arm.
data CharacteristicGuess = MkCharacteristicGuess
  { -- | The one card guessed about, whose names its controller says first (CR 201.1).
    card :: ObjectRef.ObjectRef,
    -- | The numbers a guess may be at, by the word its controller chooses one by, of those the
    -- card has (CR 202.3, 208.1).
    categories :: Map.Map Text.Text Measure.Measure
  }
  deriving (Eq, Ord, Show)
