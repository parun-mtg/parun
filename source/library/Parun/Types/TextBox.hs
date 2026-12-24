{-# LANGUAGE Safe #-}

module Parun.Types.TextBox where

import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics

-- | CR 612.5: a text box as an exchange took it, held in
-- ContinuousEffect.textBoxes. Exchange of Words' ruling of 2022-10-07 is why it
-- is stored: "further changes to either creature's text box won't change the
-- other's text box."
data TextBox = MkTextBox
  { -- | The object the text box is printed on, through any earlier exchange.
    holder :: ObjectId.ObjectId,
    -- | CR 607.5: the acquisition its abilities had on the holder.
    acquisition :: Acquisition.Acquisition,
    -- | The characteristics its rules text gave, before any word in it was
    -- changed; nothing outside the text box is read.
    text :: ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 612.1: the word swaps it had taken, in the order they applied.
    wordChanges :: [ChangeWord.ChangeWord]
  }
  deriving (Eq, Ord, Show)
