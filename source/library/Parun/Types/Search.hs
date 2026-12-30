{-# LANGUAGE Safe #-}

module Parun.Types.Search where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SearchPortion as SearchPortion
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Zone as Zone

-- | CR 701.23's search: who looks, whose zones are looked through, how many
-- cards, which cards, and where they go.

-- CR 701.23a's looking and CR 400.1's ownership are independent, so a card file
-- that swapped `searcher` and `owner` would still decode.
--
-- "Each player may search THEIR library" is an `owner` of PlayerRef.Candidate:
-- whichever searcher the resolution has reached.
data Search = MkSearch
  { searcher :: PlayerRef.PlayerRef,
    owner :: PlayerRef.PlayerRef,
    -- | CR 701.23a: every zone the card NAMES, all `owner`'s; with `andOr` the searcher picks.
    zones :: Set.Set Zone.Zone,
    -- | CR 701.23j: whether `owner`'s cards outside the game, no zone (CR 400.11), count too.
    outsideTheGame :: Bool,
    -- | CR 701.23a: how many cards may be found, read once per searcher; Nothing states no count.
    quantity :: Maybe Quantity.Quantity,
    filter :: Filter.Filter Keyword.Keyword,
    -- | CR 701.23h: one description per found card, each also matching `filter`; empty for one.
    descriptions :: Seq.Seq (Filter.Filter Keyword.Keyword),
    -- | "Up to": `quantity` is a ceiling (CR 701.23d), or with none, "any number of", not "all".
    upTo :: Bool,
    destination :: SearchDestination.SearchDestination,
    -- | CR 122.6: counters a card found for the battlefield enters with, read once (CR 608.2h).
    counters :: Map.Map (CounterKind.CounterKind Keyword.Keyword) Quantity.Quantity,
    -- | CR 110.2a: whose control a find enters under; Nothing is the SEARCHER, not the resolver.
    under :: Maybe EntryController.EntryController,
    -- | CR 701.3a: the slot of the one host a find attaches to; Nothing is the source (CR 113.7).
    subject :: Maybe SlotName.SlotName,
    -- | CR 608.2c: the slot the found cards are bound to, as their new incarnations (CR 400.7).
    slot :: Maybe SlotName.SlotName,
    -- | CR 608.2c: the slot just the cards found in a hand are bound to.
    handSlot :: Maybe SlotName.SlotName,
    -- | CR 608.2c: the slot bound to each player whose library was really searched (CR 101.2).
    librarySlot :: Maybe SlotName.SlotName,
    -- | CR 201.2b: what no two found cards may share, which no per-card filter can state.
    differentIn :: Set.Set DifferentIn.DifferentIn,
    -- | "Exactly", denying CR 701.23b's permission to find fewer (CR 101.1); never with `upTo`.
    exactly :: Bool,
    -- | Whether "and/or" joins the places, the searcher picking; "and" is all (CR 701.23a).
    andOr :: Bool,
    -- | CR 701.23a: the part of the library searched; Nothing is all. It narrows no other zone.
    portion :: Maybe SearchPortion.SearchPortion,
    -- | Who picks the found cards; at random, the searcher still says how many (CR 701.23b).
    --
    -- Unprinted: a random find beside descriptions, differentIn, exactly or
    -- outsideTheGame. Parun.Codec.Search refuses it.
    selection :: CardSelection.CardSelection,
    -- | The most the found cards' weights may sum to (CR 608.2d), each weighed where it is found.
    --
    -- Unprinted: a total beside a random selection, `exactly`,
    -- `outsideTheGame`, `descriptions` or `differentIn`, or without `upTo`.
    -- Parun.Codec.Search refuses it.
    total :: Maybe TotalCap.TotalCap,
    -- | What the found cards must hold in common, if anything; one card found alone stands.
    --
    -- Unprinted: a sharing beside a random selection, `exactly`,
    -- `outsideTheGame`, `descriptions`, `differentIn` or `total`, or without
    -- `upTo`. Parun.Codec.Search refuses it.
    sharing :: Maybe Trait.Trait
  }
  deriving (Eq, Ord, Show)
