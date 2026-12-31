{-# LANGUAGE Safe #-}

module Parun.Types.Conjure where

import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.ConjurePart as ConjurePart
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | Alchemy's conjure keyword action: create a card that was in nobody's deck
-- and put it into a zone. Digital-only, so there is no rule to cite. The result
-- is no token (CR 111.1) but an ordinary card, backed by
-- 'Parun.Types.Source.OfCard'.
--
-- A card the sentence names is carried inline, since no @Parun.Engine@ module
-- imports @Parun.Registry@. A reference pick asks the interpreter, which holds
-- the registry ('Parun.Types.Prompt.ReferenceCards').
data Conjure card = MkConjure
  { -- | How many copies of the card; a printed "a card" is one.
    quantity :: Quantity.Quantity,
    -- | What is conjured: written-out candidates, duplicates of objects, or a reference pick.
    cards :: ConjureCards.ConjureCards card,
    -- | Whether randomness or choice picks among `cards`; unobservable for one, or a duplicate.
    selection :: CardSelection.CardSelection,
    -- | Whether that pick is over three distinct random candidates: Alchemy's draft.
    drafted :: Bool,
    -- | The zone it arrives in.
    destination :: ConjureDestination.ConjureDestination,
    -- | The slot the conjured cards are bound to, for a later clause to name (CR 603.7c).
    slot :: Maybe SlotName.SlotName,
    -- | Who conjures; "you" by default.
    conjurer :: PlayerRef.PlayerRef,
    -- | Who owns the cards and controls their permanents, each the whole count; Nothing for the conjurer.
    owner :: Maybe PlayerRef.PlayerRef,
    -- | CR 608.2f: further cards of the same instruction, conjured with the first as one action.
    also :: [ConjurePart.ConjurePart card]
  }
  deriving (Eq, Ord, Show)

-- | Each kind of card the instruction conjures, the first beside its `also`.
parts :: Conjure card -> [ConjurePart.ConjurePart card]
parts conjure = ConjurePart.MkConjurePart {ConjurePart.quantity = quantity conjure, ConjurePart.cards = cards conjure} : also conjure

-- | What a card conjuring one card writes, and the value the codec elides.
defaultQuantity :: Quantity.Quantity
defaultQuantity = Quantity.Literal 1

-- | What a card naming one card outright writes, and the value the codec elides.
defaultSelection :: CardSelection.CardSelection
defaultSelection = CardSelection.AtRandom
