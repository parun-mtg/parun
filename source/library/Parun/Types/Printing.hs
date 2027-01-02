{-# LANGUAGE Safe #-}

module Parun.Types.Printing where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.PrintingFacts as PrintingFacts
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

data Printing = MkPrinting
  { card :: Card.Card,
    -- | CR 718.1: the numbers lit up on an Attraction, empty for every other card.
    --
    -- Not a characteristic (CR 109.3): two printings of one Attraction light
    -- different numbers.
    lights :: Set.Set Natural.Natural,
    -- | CR 207.5: the colours circled on this copy of a card that says to circle some.
    --
    -- Printed rules text (CR 613.1), so a copy takes it.
    circled :: Set.Set Color.Color,
    -- | The options chosen for this copy as its deck was built (Parun.Types.DeckOption.name).
    --
    -- `card` already has what they add, all but a colour identity
    -- (Parun.Engine.Commander.colorIdentity). It is what a deck list writes
    -- back.
    options :: Set.Set Text.Text,
    -- | The name its card is printed with, where a choice made in deck building gave it another.
    --
    -- A deck holds it under that name
    -- (docs/decisions/which-name-a-deck-holds-a-renamed-card-under.md); in a
    -- game only `card` has a name.
    filedAs :: Maybe CardName.CardName,
    -- | CR 903.4b: the colour chosen for this copy as its deck's commander, Nothing for all others.
    --
    -- Not copiable (CR 607.5a), so Parun.Engine.Commander.chosenColorOf reads
    -- it off the commander alone.
    chosenColor :: Maybe Color.Color,
    -- | The year chosen for this copy as its deck's commander, likewise (The Generational Historian).
    --
    -- Not copiable either: Parun.Engine.Commander.chosenYearOf.
    chosenYear :: Maybe Natural.Natural,
    -- | Which printing it is, Nothing for a token, an emblem or a card made by name alone.
    --
    -- Not a characteristic (CR 109.3) nor copiable (CR 707.2), and two
    -- printings are two options to a player
    -- (docs/decisions/whether-two-printings-of-a-card-are-one-option.md).
    identity :: Maybe PrintingIdentity.PrintingIdentity,
    -- | What Filter.Printed and Trait.Artist read of it beside `identity`, Nothing where that is.
    facts :: Maybe PrintingFacts.PrintingFacts
  }
  deriving (Eq, Ord, Show)

-- | A card made by name alone.
ofCard :: Card.Card -> Printing
ofCard c = MkPrinting {card = c, lights = Set.empty, circled = Set.empty, options = Set.empty, filedAs = Nothing, chosenColor = Nothing, chosenYear = Nothing, identity = Nothing, facts = Nothing}
