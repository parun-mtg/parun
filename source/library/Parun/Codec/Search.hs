{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.Search where

import qualified Control.Monad as Monad
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Codec.CardSelection as CardSelection
import qualified Parun.Codec.DifferentIn as DifferentIn
import qualified Parun.Codec.EntryController as EntryController
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SearchDestination as SearchDestination
import qualified Parun.Codec.SearchPortion as SearchPortion
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.TotalCap as TotalCap
import qualified Parun.Codec.WithCounters as WithCounters
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardSelection as CardSelection.Type
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination.Type
import qualified Parun.Types.Zone as Zone.Type

-- | A bare object keyed by the record's field names. Naming them is the point:
-- 'Search.searcher' and 'Search.owner' are both a PlayerRef, so a positional
-- payload let a card file swap who looks with whose zones are looked at.
--
-- Unprinted: a random @selection@ beside @descriptions@, @differentIn@,
-- @exactly@ or @outsideTheGame@, and a @total@ beside a random @selection@,
-- @exactly@, @outsideTheGame@, @descriptions@ or @differentIn@, or without
-- @upTo@, and a @destination@ beneath the top (Long-Term Plans' "third from
-- the top") for any quantity but one card. All three are refused, and
-- Parun.Codec.SearchSpec's "rejects a random find beside", "rejects a total
-- beside" and "rejects a depth beside" cases prove it.
codec :: Codec.Codec Search.Search
codec = Fields.objectWith (randomFindIsPrinted Monad.>=> totalIsPrinted Monad.>=> depthIsPrinted) $ do
  searcher <- Fields.required "searcher" PlayerRef.codec Search.searcher
  owner <- Fields.required "owner" PlayerRef.codec Search.owner
  -- Defaulted rather than required, for upTo's reason: an absent key is a card
  -- that names no zone, which every card file already written means as a
  -- library.
  zones <- Fields.defaulted "zones" (Set.singleton Zone.Type.Library) (Common.set Zone.codec) Search.zones
  -- Defaulted: an absent key is a search that does not reach outside the game,
  -- which is every card file already written.
  outsideTheGame <- Fields.defaulted "outsideTheGame" False Common.boolean Search.outsideTheGame
  -- Defaulted: an absent key is a card whose places are joined by "and", or
  -- that names only one.
  andOr <- Fields.defaulted "andOr" False Common.boolean Search.andOr
  -- Required but nullable, rather than defaulted-absent: a null is a card
  -- printing "all" or, beside upTo, "any number of", and an absent key is a
  -- card file that forgot the count. Defaulting would read the second as the
  -- first.
  quantity <- Fields.required "quantity" (Common.maybe Quantity.codec) Search.quantity
  filter_ <- Fields.required "filter" (Filter.codec Keyword.codec) Search.filter
  -- Defaulted: an absent key is an instruction of one description, which is
  -- nearly every card file.
  descriptions <- Fields.defaulted "descriptions" Seq.empty (Common.seq (Filter.codec Keyword.codec)) Search.descriptions
  -- Defaulted rather than required: an absent key is a card that does not print
  -- "up to", which is the ordinary case, and the reading every card file already
  -- written gets.
  upTo <- Fields.defaulted "upTo" False Common.boolean Search.upTo
  destination <- Fields.required "destination" SearchDestination.codec Search.destination
  -- Defaulted: an absent key is a search whose find enters with no counters.
  counters <- Fields.defaulted "counters" Map.empty (Common.keyedList WithCounters.counter) Search.counters
  -- Defaulted: an absent key is a find entering under its searcher.
  under <- Fields.defaulted "under" Nothing (Common.maybe EntryController.codec) Search.under
  -- Defaulted rather than required: an absent key is a card whose "it" is its own
  -- source, which is every card file already written and the reading CR 113.7
  -- gives a search that names no slot.
  subject <- Fields.defaulted "subject" Nothing (Common.maybe SlotName.codec) Search.subject
  -- Defaulted: an absent key is a search whose finds no later clause names.
  slot <- Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) Search.slot
  -- Defaulted: an absent key is a search that counts nothing by the hand.
  handSlot <- Fields.defaulted "handSlot" Nothing (Common.maybe SlotName.codec) Search.handSlot
  -- Defaulted: an absent key is a search no later clause asks the library of.
  librarySlot <- Fields.defaulted "librarySlot" Nothing (Common.maybe SlotName.codec) Search.librarySlot
  -- Defaulted: an absent key is a search that prints no "with different ...",
  -- which is most card files.
  differentIn <- Fields.defaulted "differentIn" Set.empty (Common.set DifferentIn.codec) Search.differentIn
  -- Defaulted: an absent key is a search that does not print "exactly",
  -- which is nearly every card file.
  exactly <- Fields.defaulted "exactly" False Common.boolean Search.exactly
  -- Defaulted: an absent key is a search of the whole library, which is
  -- nearly every card file.
  portion <- Fields.defaulted "portion" Nothing (Common.maybe SearchPortion.codec) Search.portion
  -- Defaulted: an absent key is a search whose searcher chooses the find,
  -- which is every card file but one.
  selection <- Fields.defaulted "selection" CardSelection.Type.ByChoice CardSelection.codec Search.selection
  -- Defaulted: an absent key is a search that caps no total, which is every
  -- card file but one.
  total <- Fields.defaulted "total" Nothing (Common.maybe TotalCap.codec) Search.total
  pure
    Search.MkSearch
      { Search.searcher = searcher,
        Search.owner = owner,
        Search.zones = zones,
        Search.outsideTheGame = outsideTheGame,
        Search.quantity = quantity,
        Search.filter = filter_,
        Search.descriptions = descriptions,
        Search.upTo = upTo,
        Search.destination = destination,
        Search.counters = counters,
        Search.under = under,
        Search.subject = subject,
        Search.slot = slot,
        Search.handSlot = handSlot,
        Search.librarySlot = librarySlot,
        Search.differentIn = differentIn,
        Search.exactly = exactly,
        Search.andOr = andOr,
        Search.portion = portion,
        Search.selection = selection,
        Search.total = total
      }

randomFindIsPrinted :: Search.Search -> Either Text.Text Search.Search
randomFindIsPrinted search
  | Search.selection search == CardSelection.Type.AtRandom
      && (not (Seq.null (Search.descriptions search)) || not (Set.null (Search.differentIn search)) || Search.exactly search || Search.outsideTheGame search) =
      Left (Text.pack "Search: a random selection beside descriptions, differentIn, exactly or outsideTheGame is unprinted and not supported")
  | otherwise = Right search

totalIsPrinted :: Search.Search -> Either Text.Text Search.Search
totalIsPrinted search
  | Maybe.isJust (Search.total search)
      && (Search.selection search == CardSelection.Type.AtRandom || Search.exactly search || Search.outsideTheGame search || not (Seq.null (Search.descriptions search)) || not (Set.null (Search.differentIn search)) || not (Search.upTo search)) =
      Left (Text.pack "Search: a total beside a random selection, exactly, outsideTheGame, descriptions or differentIn, or without upTo, is unprinted and not supported")
  | otherwise = Right search

depthIsPrinted :: Search.Search -> Either Text.Text Search.Search
depthIsPrinted search = case Search.destination search of
  SearchDestination.Type.Top beneath
    | beneath > 0,
      Search.quantity search /= Just (Quantity.Type.Literal 1) ->
        Left (Text.pack "Search: a destination beneath the top for any quantity but one card is unprinted and not supported")
  _ -> Right search
