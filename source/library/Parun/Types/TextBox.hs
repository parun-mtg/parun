{-# LANGUAGE Safe #-}

module Parun.Types.TextBox where

import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics

-- | CR 612.5: a text box as an exchange took it, stored because a later change
-- to either object's text box doesn't change the other's (Exchange of Words'
-- ruling).
data TextBox = MkTextBox
  { -- | The object the text box is printed on, through any earlier exchange.
    holder :: ObjectId.ObjectId,
    -- | CR 607.5: the acquisition its abilities had on the holder.
    acquisition :: Acquisition.Acquisition,
    -- | The characteristics its rules text gave before any word changed; only the text box is read.
    text :: ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 612.1: the word swaps it had taken, in the order they applied.
    wordChanges :: [ChangeWord.ChangeWord]
  }
  deriving (Eq, Ord, Show)
