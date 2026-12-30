{-# LANGUAGE Safe #-}

module Parun.Types.ChooseGroup where

import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.Grouping as Grouping
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | A player or randomness picks one of the groups, and its members are bound
-- as a group into the slot.
data ChooseGroup = MkChooseGroup
  { among :: Grouping.Grouping,
    slot :: SlotName.SlotName,
    -- | The object the choice is made for, which the prompt names in place of the source.
    about :: Maybe ObjectRef.ObjectRef,
    -- | CR 608.2d: who chooses, You by default.
    chooser :: PlayerRef.PlayerRef,
    -- | Whether the chooser or randomness picks; at random, `chooser` and `about` are unread.
    --
    -- Unprinted: a random sector, or a random pick written with a chooser or
    -- an `about`; Parun.FilterPositionLintSpec's "no card writes a random
    -- ChooseGroup over sectors, with a chooser or about an object" keeps them
    -- out of card data.
    selection :: CardSelection.CardSelection
  }
  deriving (Eq, Ord, Show)
