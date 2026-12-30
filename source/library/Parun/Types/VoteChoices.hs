{-# LANGUAGE Safe #-}

module Parun.Types.VoteChoices where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.VoteObjects as VoteObjects
import qualified Parun.Types.VotePlayers as VotePlayers

-- | CR 701.38b: the listed choices, which differ in what a vote decides. A
-- colour is written as Words, since nothing reads a vote's choice as a colour.
data VoteChoices
  = -- | CR 701.38b: objects.
    Objects VoteObjects.VoteObjects
  | -- | CR 701.38b: words, in printed order, each one's tally bound under the slot of that name.
    Words (NonEmpty.NonEmpty SlotName.SlotName)
  | -- | CR 701.38b: players.
    Players VotePlayers.VotePlayers
  deriving (Eq, Ord, Show)
