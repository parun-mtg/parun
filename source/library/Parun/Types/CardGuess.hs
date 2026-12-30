{-# LANGUAGE Safe #-}

module Parun.Types.CardGuess where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GuessOver as GuessOver
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.GuessSubject's Cards arm: whether a proposition
-- holds of a card hidden from the guesser (CR 400.2), or of any of several. The
-- guesser is offered the two answers and nothing else:
-- Parun.Types.Prompt.ChooseGuess carries the proposition, never the cards.
data CardGuess = MkCardGuess
  { -- | The cards guessed about; a choice of one is this ref's (CR 608.2d).
    cards :: ObjectRef.ObjectRef,
    -- | Whether the proposition is matched against the ref's one card or against any of them.
    over :: GuessOver.GuessOver,
    -- | Where the cards are bound, for a later clause's "the card".
    slot :: SlotName.SlotName,
    -- | What is guessed, matched in the effect's context (CR 109.5).
    proposition :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
