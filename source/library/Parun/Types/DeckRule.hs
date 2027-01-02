{-# LANGUAGE Safe #-}

module Parun.Types.DeckRule where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.AlsoCommander as AlsoCommander
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | A deck-construction rule a card changes for one player's deck: the one it
-- is the commander of (CR 903.5e), the one it is the companion of (CR 702.139a;
-- AnyColorIdentity alone), or the one its owner starts the game with it as a
-- conspiracy (CR 315.5a) or a vanguard (CR 902.3) beside.
data DeckRule
  = -- | "A deck with this commander has no maximum deck size." (CR 903.5a)
    NoMaximumDeckSize
  | -- | Matching cards are exempt from CR 903.5c and 903.5d (CR 903.5e).
    AnyColorIdentity (Filter.Filter Keyword.Keyword)
  | -- | Matching cards' identity may add one colour the deck chooses (CR 903.5e).
    ChosenExtraColor (Filter.Filter Keyword.Keyword)
  | -- | "Your minimum deck size is reduced by" this many, each copy again (CR 100.2b).
    MinimumReducedBy Natural.Natural
  | -- | "If this is your commander, your minimum deck size is" this (CR 101.1, 903.5a, 903.5e).
    MinimumSetTo Natural.Natural
  | -- | "[Quality] cards in your deck have 'Your deck may contain any number of this card.'" (CR 101.1)
    AnyNumberOf (Filter.Filter Keyword.Keyword)
  | -- | "Your starting deck can't have" matching cards, or contains only others (CR 101.1).
    NoneMatching (Filter.Filter Keyword.Keyword)
  | -- | "If this is your commander, a [quality] card can also be your commander" (CR 101.1, 903.3).
    AlsoCommander AlsoCommander.AlsoCommander
  | -- | "If this is one of two partner commanders, it's a copy of your other commander except it
    -- retains its name." (CR 101.1, 707.2, 707.9c; Parun.Engine.Commander.Designation.designations)
    CopiesPartner
  | -- | "If this is your commander, choose a year. Your deck can contain only cards released in that year."
    --
    -- Printing.chosenYear (docs/decisions/whether-the-generational-historian-must-be-released-in-its-year.md).
    ReleasedInChosenYear
  deriving (Eq, Ord, Show)
