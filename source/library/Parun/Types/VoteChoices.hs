{-# LANGUAGE Safe #-}

module Parun.Types.VoteChoices where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.VoteObjects as VoteObjects
import qualified Parun.Types.VotePlayers as VotePlayers

-- | CR 701.38b's listed choices, which differ in what a vote decides. A sum
-- rather than two opcodes: CR 701.38a's tally and CR 701.38d's extra votes
-- reach each.
--
-- A colour (Council Guardian) is written as Words, since nothing reads a vote's
-- choice as a colour.
data VoteChoices
  = -- | CR 701.38b's objects (Council's Judgment); see Parun.Types.VoteObjects.
    Objects VoteObjects.VoteObjects
  | -- | CR 701.38b's "words with no rules meaning that are each connected to a
    -- different effect". Each word's tally is bound as an amount under the slot
    -- of that name, and the clause connected to it reads the tally as
    -- Parun.Types.Quantity's InSlot; a printed tie-break is a Condition
    -- comparing two tallies.
    --
    -- A NonEmpty and not a Set: the wire order is the printed order, in which
    -- Prompt.ChooseVote offers them. Parun.CardSpec holds a card to distinct
    -- words.
    Words (NonEmpty.NonEmpty SlotName.SlotName)
  | -- | CR 701.38b's "other variables": players (Mob Verdict); see Parun.Types.VotePlayers.
    Players VotePlayers.VotePlayers
  deriving (Eq, Ord, Show)
