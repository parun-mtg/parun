{-# LANGUAGE Safe #-}

module Parun.Types.ChangeText where

import qualified Data.Set as Set
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.NewWord as NewWord
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.WordFamily as WordFamily

-- | The payload of Parun.Types.Effect's ChangeText arm (#1305): CR 612's text
-- change over the slot's object, replacing one word of any of these families
-- with a word of the same family -- Mind Bend's "one color word with another or
-- one basic land type with another" names two.
data ChangeText = MkChangeText
  { families :: Set.Set WordFamily.WordFamily,
    newWord :: NewWord.NewWord,
    slot :: SlotName.SlotName,
    -- | CR 611.2a's Indefinite unless the card states one (Crystal Spray's
    -- "until end of turn").
    duration :: Duration.Duration
  }
  deriving (Eq, Ord, Show)
