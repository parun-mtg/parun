{-# LANGUAGE Safe #-}

module Parun.Codec.SearchSpec where

import qualified Data.Either as Either
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Search as Search
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SearchPortion as SearchPortion
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Search" $ do
  -- CR 701.23. Extract's shape, which is the one that needs the keys: the
  -- CONTROLLER looks and the TARGET owns the library, so the two PlayerRefs
  -- differ. Every other producer in the pool says the same ref twice, and a
  -- codec that swapped them would round-trip those unnoticed.
  Spec.it s "MkSearch, every key but selection" $
    CommonSpec.assertCodec
      s
      Search.codec
      ( Search.MkSearch
          { Search.searcher = PlayerRef.Relative PlayerRelation.You,
            Search.owner = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "player")),
            Search.zones = Set.fromList [Zone.Library, Zone.Graveyard],
            Search.outsideTheGame = True,
            Search.quantity = Just (Quantity.Literal 1),
            Search.filter = Filter.HasCardType CardType.Land,
            Search.descriptions = Seq.fromList [Filter.HasCardType CardType.Creature, Filter.HasCardType CardType.Artifact],
            Search.upTo = True,
            Search.destination = SearchDestination.BattlefieldTapped,
            Search.counters = Map.singleton CounterKind.PlusOnePlusOne (Quantity.Literal 2),
            Search.under = Just (EntryController.Instructed (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")))),
            Search.subject = Nothing,
            Search.slot = Just (SlotName.MkSlotName (Text.pack "found")),
            Search.handSlot = Just (SlotName.MkSlotName (Text.pack "hand")),
            Search.librarySlot = Just (SlotName.MkSlotName (Text.pack "library")),
            Search.differentIn = Set.fromList [DifferentIn.Names, DifferentIn.Powers],
            Search.exactly = True,
            Search.andOr = True,
            Search.portion = Just (SearchPortion.Top (Quantity.Literal 3)),
            Search.selection = CardSelection.ByChoice,
            Search.total = Nothing,
            Search.sharing = Nothing
          }
      )
      " {\"searcher\":{\"type\":\"Relative\",\"value\":\"You\"},\"owner\":{\"type\":\"InSlot\",\"value\":\"player\"},\"zones\":[\"Library\",\"Graveyard\"],\"outsideTheGame\":true,\"andOr\":true,\"quantity\":{\"type\":\"Literal\",\"value\":1},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"descriptions\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"},{\"type\":\"HasCardType\",\"value\":\"Artifact\"}],\"upTo\":true,\"destination\":\"BattlefieldTapped\",\"counters\":[{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"count\":{\"type\":\"Literal\",\"value\":2}}],\"under\":{\"type\":\"Instructed\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}},\"slot\":\"found\",\"handSlot\":\"hand\",\"librarySlot\":\"library\",\"differentIn\":[\"Names\",\"Powers\"],\"exactly\":true,\"portion\":{\"type\":\"Top\",\"value\":{\"type\":\"Literal\",\"value\":3}}} "
  -- The other reading of the same count: no "upTo" key means the quantity is a
  -- quota. Paired with the case above so each key's absence is asserted, not
  -- just its presence -- a required key would have made every card file
  -- rewrite. "zones" is the same shape: absent means the library alone, which is
  -- what every card file written before Delivery Moogle says.
  Spec.it s "an absent upTo, zones, outsideTheGame, andOr, descriptions, counters, differentIn, exactly and selection take their defaults and are not written back" $
    CommonSpec.assertCodec
      s
      Search.codec
      ( Search.MkSearch
          { Search.searcher = PlayerRef.Relative PlayerRelation.You,
            Search.owner = PlayerRef.Relative PlayerRelation.You,
            Search.zones = Set.singleton Zone.Library,
            Search.outsideTheGame = False,
            Search.quantity = Just (Quantity.Literal 1),
            Search.filter = Filter.HasCardType CardType.Land,
            Search.descriptions = Seq.empty,
            Search.upTo = False,
            Search.destination = SearchDestination.BattlefieldTapped,
            Search.counters = Map.empty,
            Search.under = Nothing,
            Search.subject = Nothing,
            Search.slot = Nothing,
            Search.handSlot = Nothing,
            Search.librarySlot = Nothing,
            Search.differentIn = Set.empty,
            Search.exactly = False,
            Search.andOr = False,
            Search.portion = Nothing,
            Search.selection = CardSelection.ByChoice,
            Search.total = Nothing,
            Search.sharing = Nothing
          }
      )
      " {\"searcher\":{\"type\":\"Relative\",\"value\":\"You\"},\"owner\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"destination\":\"BattlefieldTapped\"} "
  -- CR 701.23a's other reading of the count: Haunting Echoes' "all cards"
  -- states none at all, which is a null on the wire rather than an absent key.
  -- Round-tripped explicitly because nothing else forces a case for it.
  Spec.it s "a null quantity is \"all\", and round-trips as null" $
    CommonSpec.assertCodec
      s
      Search.codec
      ( Search.MkSearch
          { Search.searcher = PlayerRef.Relative PlayerRelation.You,
            Search.owner = PlayerRef.Relative PlayerRelation.You,
            Search.zones = Set.singleton Zone.Library,
            Search.outsideTheGame = False,
            Search.quantity = Nothing,
            Search.filter = Filter.HasCardType CardType.Land,
            Search.descriptions = Seq.empty,
            Search.upTo = False,
            Search.destination = SearchDestination.Exile,
            Search.counters = Map.empty,
            Search.under = Nothing,
            Search.subject = Nothing,
            Search.slot = Nothing,
            Search.handSlot = Nothing,
            Search.librarySlot = Nothing,
            Search.differentIn = Set.empty,
            Search.exactly = False,
            Search.andOr = False,
            Search.portion = Nothing,
            Search.selection = CardSelection.ByChoice,
            Search.total = Nothing,
            Search.sharing = Nothing
          }
      )
      " {\"searcher\":{\"type\":\"Relative\",\"value\":\"You\"},\"owner\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":null,\"filter\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"destination\":\"Exile\"} "
  -- Enigma Sphinx Avatar's "chosen at random", the one non-default selection.
  Spec.it s "a random selection round-trips" $
    CommonSpec.assertCodec
      s
      Search.codec
      ( Search.MkSearch
          { Search.searcher = PlayerRef.Relative PlayerRelation.You,
            Search.owner = PlayerRef.Relative PlayerRelation.You,
            Search.zones = Set.singleton Zone.Library,
            Search.outsideTheGame = False,
            Search.quantity = Just (Quantity.Literal 1),
            Search.filter = Filter.HasCardType CardType.Artifact,
            Search.descriptions = Seq.empty,
            Search.upTo = False,
            Search.destination = SearchDestination.Stay,
            Search.counters = Map.empty,
            Search.under = Nothing,
            Search.subject = Nothing,
            Search.slot = Nothing,
            Search.handSlot = Nothing,
            Search.librarySlot = Nothing,
            Search.differentIn = Set.empty,
            Search.exactly = False,
            Search.andOr = False,
            Search.portion = Nothing,
            Search.selection = CardSelection.AtRandom,
            Search.total = Nothing,
            Search.sharing = Nothing
          }
      )
      " {\"searcher\":{\"type\":\"Relative\",\"value\":\"You\"},\"owner\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"},\"destination\":\"Stay\",\"selection\":\"AtRandom\"} "
  Spec.it s "rejects a random find beside descriptions, differentIn, exactly or outsideTheGame" $
    Spec.assertEqWith
      s
      "each doctored search is refused"
      (fmap (\extra -> Either.isLeft (Codec.decode Search.codec =<< Common.parse (Text.pack ("{\"searcher\":{\"type\":\"Relative\",\"value\":\"You\"},\"owner\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"},\"destination\":\"Stay\",\"selection\":\"AtRandom\"," <> extra <> "}")))) ["\"descriptions\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"}]", "\"differentIn\":[\"Names\"]", "\"exactly\":true", "\"outsideTheGame\":true"])
      [True, True, True, True]
  -- Protean Hulk's "any number of creature cards with total mana value 6 or
  -- less" (CR 608.2d).
  Spec.it s "a total round-trips" $
    CommonSpec.assertCodec
      s
      Search.codec
      ( Search.MkSearch
          { Search.searcher = PlayerRef.Relative PlayerRelation.You,
            Search.owner = PlayerRef.Relative PlayerRelation.You,
            Search.zones = Set.singleton Zone.Library,
            Search.outsideTheGame = False,
            Search.quantity = Nothing,
            Search.filter = Filter.HasCardType CardType.Creature,
            Search.descriptions = Seq.empty,
            Search.upTo = True,
            Search.destination = SearchDestination.Battlefield,
            Search.counters = Map.empty,
            Search.under = Nothing,
            Search.subject = Nothing,
            Search.slot = Nothing,
            Search.handSlot = Nothing,
            Search.librarySlot = Nothing,
            Search.differentIn = Set.empty,
            Search.exactly = False,
            Search.andOr = False,
            Search.portion = Nothing,
            Search.selection = CardSelection.ByChoice,
            Search.total = Just TotalCap.MkTotalCap {TotalCap.weight = Quantity.Measure Measure.ManaValue, TotalCap.most = Quantity.Literal 6},
            Search.sharing = Nothing
          }
      )
      " {\"searcher\":{\"type\":\"Relative\",\"value\":\"You\"},\"owner\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":null,\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"upTo\":true,\"destination\":\"Battlefield\",\"total\":{\"weight\":{\"type\":\"Measure\",\"value\":\"ManaValue\"},\"most\":{\"type\":\"Literal\",\"value\":6}}} "
  Spec.it s "rejects a total beside a random selection, exactly, outsideTheGame, descriptions or differentIn, or without upTo" $
    Spec.assertEqWith
      s
      "each doctored search is refused"
      (fmap (\extra -> Either.isLeft (Codec.decode Search.codec =<< Common.parse (Text.pack ("{\"searcher\":{\"type\":\"Relative\",\"value\":\"You\"},\"owner\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"destination\":\"Hand\",\"total\":{\"weight\":{\"type\":\"Measure\",\"value\":\"ManaValue\"},\"most\":{\"type\":\"Literal\",\"value\":6}}," <> extra <> "}")))) ["\"upTo\":true,\"selection\":\"AtRandom\"", "\"upTo\":true,\"exactly\":true", "\"upTo\":true,\"outsideTheGame\":true", "\"upTo\":true,\"descriptions\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"}]", "\"upTo\":true,\"differentIn\":[\"Names\"]", "\"upTo\":false", "\"upTo\":true"])
      [True, True, True, True, True, True, False]
  -- Myriad Landscape's "that share a land type" (CR 205.3i).
  Spec.it s "a sharing round-trips" $
    CommonSpec.assertCodec
      s
      Search.codec
      ( Search.MkSearch
          { Search.searcher = PlayerRef.Relative PlayerRelation.You,
            Search.owner = PlayerRef.Relative PlayerRelation.You,
            Search.zones = Set.singleton Zone.Library,
            Search.outsideTheGame = False,
            Search.quantity = Nothing,
            Search.filter = Filter.HasCardType CardType.Land,
            Search.descriptions = Seq.empty,
            Search.upTo = True,
            Search.destination = SearchDestination.Battlefield,
            Search.counters = Map.empty,
            Search.under = Nothing,
            Search.subject = Nothing,
            Search.slot = Nothing,
            Search.handSlot = Nothing,
            Search.librarySlot = Nothing,
            Search.differentIn = Set.empty,
            Search.exactly = False,
            Search.andOr = False,
            Search.portion = Nothing,
            Search.selection = CardSelection.ByChoice,
            Search.total = Nothing,
            Search.sharing = Just Trait.LandType
          }
      )
      " {\"searcher\":{\"type\":\"Relative\",\"value\":\"You\"},\"owner\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":null,\"filter\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"upTo\":true,\"destination\":\"Battlefield\",\"sharing\":{\"type\":\"LandType\"}} "
  Spec.it s "rejects a sharing beside a random selection, exactly, outsideTheGame, descriptions, differentIn or total, or without upTo" $
    Spec.assertEqWith
      s
      "each doctored search is refused"
      (fmap (\extra -> Either.isLeft (Codec.decode Search.codec =<< Common.parse (Text.pack ("{\"searcher\":{\"type\":\"Relative\",\"value\":\"You\"},\"owner\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"destination\":\"Hand\",\"sharing\":{\"type\":\"LandType\"}," <> extra <> "}")))) ["\"upTo\":true,\"selection\":\"AtRandom\"", "\"upTo\":true,\"exactly\":true", "\"upTo\":true,\"outsideTheGame\":true", "\"upTo\":true,\"descriptions\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"}]", "\"upTo\":true,\"differentIn\":[\"Names\"]", "\"upTo\":true,\"total\":{\"weight\":{\"type\":\"Measure\",\"value\":\"ManaValue\"},\"most\":{\"type\":\"Literal\",\"value\":6}}", "\"upTo\":false", "\"upTo\":true"])
      [True, True, True, True, True, True, True, False]
  Spec.it s "rejects a depth beside any quantity but one card" $
    Spec.assertEqWith
      s
      "each doctored search is refused"
      (fmap (\(quantity, destination) -> Either.isLeft (Codec.decode Search.codec =<< Common.parse (Text.pack ("{\"searcher\":{\"type\":\"Relative\",\"value\":\"You\"},\"owner\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":" <> quantity <> ",\"filter\":{\"type\":\"And\",\"value\":[]},\"destination\":" <> destination <> "}")))) [("{\"type\":\"Literal\",\"value\":2}", "{\"Beneath\":2}"), ("null", "{\"Beneath\":2}"), ("{\"type\":\"Literal\",\"value\":2}", "\"Top\""), ("{\"type\":\"Literal\",\"value\":1}", "{\"Beneath\":2}")])
      [True, True, False, False]
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s Search.codec
