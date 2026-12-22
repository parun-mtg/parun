{-# LANGUAGE Safe #-}

module Parun.Types.CardGuess where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GuessOver as GuessOver
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.GuessSubject's Cards arm: whether a
-- proposition holds of a card hidden from the guesser (CR 400.2), Master of
-- Predicaments' "That player guesses whether the card's mana value is greater
-- than 4", or whether any of several cards matches it, Liar's Pendulum's
-- "whether a card with that name is in your hand". The guesser is offered the
-- two answers and nothing else: Parun.Types.Prompt.ChooseGuess carries the
-- proposition, never the cards.
data CardGuess = MkCardGuess
  { -- | The cards guessed about, asked through
    -- Parun.Engine.Resolve.Common.askingObjects, so Master of Predicaments'
    -- "choose a card in your hand" is this ref's CR 608.2d choice; Liar's
    -- Pendulum's is every card in your hand.
    cards :: ObjectRef.ObjectRef,
    -- | Whether the proposition is matched against the one card the ref
    -- names or against any of them.
    over :: GuessOver.GuessOver,
    -- | Where the cards are bound, for a later clause's "the card".
    slot :: SlotName.SlotName,
    -- | What is guessed, matched against the cards as `over` says, in the
    -- effect's context (CR 109.5's "you" is the ability's controller).
    proposition :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
