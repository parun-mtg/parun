{-# LANGUAGE Safe #-}

module Parun.Types.TextBox where

import qualified Data.Set as Set
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PrintingMark as PrintingMark
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics

-- | CR 612.5: a text box as an effect moving it took it, stored because a later
-- change to either object's text box doesn't change the other's (Exchange of
-- Words' ruling), or a card's that an object has beside its own.
data TextBox = MkTextBox
  { -- | The object the text box is printed on, through any earlier exchange.
    holder :: ObjectId.ObjectId,
    -- | CR 607.5: the acquisition its abilities had on the holder.
    acquisition :: Acquisition.Acquisition,
    -- | The characteristics its rules text gave before any word changed; only the text box is read.
    text :: ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 612.1: the word swaps it had taken, in the order they applied.
    wordChanges :: [ChangeWord.ChangeWord],
    -- | CR 207.2: the printing's marks it bears, flavor and reminder text.
    marks :: Set.Set PrintingMark.PrintingMark,
    -- | Whether it joins the text box the object has (Parun.Types.TextBoxMove's Steal), or replaces it.
    beside :: Bool
  }
  deriving (Eq, Ord, Show)
