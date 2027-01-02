{-# LANGUAGE Safe #-}

module Parun.Types.ChooseCardName where

import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.EarlierChoices as EarlierChoices
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.NameLikeness as NameLikeness
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's ChooseCardName arm: who chooses
-- CR 201.4's name, and CR 201.4a's restriction on what may be chosen.
--
-- @among@ confines the offer to the names of the cards bound in that slot;
-- Nothing offers every name.
data ChooseCardName = MkChooseCardName
  { player :: PlayerRef.PlayerRef,
    restriction :: Filter.Filter Keyword.Keyword,
    among :: Maybe SlotName.SlotName,
    -- | Whether the chooser picks the name or one of the offered names is drawn at random.
    selection :: CardSelection.CardSelection,
    -- | CR 607.2d: whether the names already chosen for the source stay chosen.
    earlier :: EarlierChoices.EarlierChoices,
    -- | CR 201.4a: what the card named must share with an object in the game.
    likeness :: Maybe NameLikeness.NameLikeness,
    -- | CR 608.2c: the slot that holds the names, the source's own choices left standing.
    bound :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
