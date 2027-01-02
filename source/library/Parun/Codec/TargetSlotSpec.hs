{-# LANGUAGE Safe #-}

module Parun.Codec.TargetSlotSpec where

import qualified Data.Either as Either
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TargetSlot as TargetSlot
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.DivisionBound as DivisionBound
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotChooser as SlotChooser
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSelection as TargetSelection
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.ZoneScope as ZoneScope

-- Filter's own coverage lives in Parun.Codec.FilterSpec, so these cases exercise
-- it only in its embedded position: a bare pool (Nothing filter, omitted key),
-- a filtered pool, and the Not IsSource conjunct carrying the printed "another"
-- (#163). The count key is omitted for every one-target slot, which is what
-- keeps the corpus unrewritten.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TargetSlot" $ do
  Spec.it s "a required spec: bare pool" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      (TargetSlot.required Pool.Creatures Nothing)
      " {\"pool\":{\"type\":\"Creatures\"}} "
  Spec.it s "a required spec: filtered pool" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      (TargetSlot.required Pool.Permanents (Just (Filter.HasCardType CardType.Artifact)))
      " {\"pool\":{\"type\":\"Permanents\"},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}} "
  Spec.it s "a slot narrowed only as the spell is cast" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      ((TargetSlot.required Pool.Creatures Nothing) {TargetSlot.asCast = Just (Filter.HasCardType CardType.Artifact)})
      " {\"pool\":{\"type\":\"Creatures\"},\"asCast\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}} "
  Spec.it s "a required spec: \"another\" (Not IsSource)" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      (TargetSlot.required Pool.Permanents (Just (Filter.And [Filter.Not (Filter.HasCardType CardType.Land), Filter.Not Filter.IsSource])))
      " {\"pool\":{\"type\":\"Permanents\"},\"filter\":{\"type\":\"And\",\"value\":[{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}},{\"type\":\"Not\",\"value\":{\"type\":\"IsSource\"}}]}} "
  -- CR 601.2c: a slot randomness fills (Furnace Layer).
  Spec.it s "a required spec: selected at random" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      ((TargetSlot.required Pool.Players Nothing) {TargetSlot.selection = TargetSelection.AtRandom})
      " {\"pool\":{\"type\":\"Players\"},\"selection\":\"AtRandom\"} "
  -- CR 601.2c / 601.2d: the random draws no card prints are refused.
  Spec.it s "refuses several targets of a random controller, and up to a total divided at random" $ do
    let refuses json = Spec.assertBool s (Either.isLeft (Common.parse (Text.pack json) >>= Codec.decode TargetSlot.codec)) json
    refuses "{\"pool\":{\"type\":\"Creatures\"},\"selection\":\"OfRandomController\",\"count\":{\"type\":\"Printed\",\"value\":{\"least\":2,\"most\":2}}}"
    refuses "{\"pool\":{\"type\":\"Creatures\"},\"selection\":\"WithNumberAtRandom\",\"divided\":{\"type\":\"Literal\",\"value\":2},\"dividedBound\":\"UpTo\"}"
  -- CR 115.1: a slot another player announces, its chooser binding no seat.
  Spec.it s "a required spec: chosen by an opponent" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      (TargetSlot.chosenBy (PlayerRef.Relative PlayerRelation.Opponent) (TargetSlot.required Pool.AnyTarget Nothing))
      " {\"pool\":{\"type\":\"AnyTarget\"},\"chooser\":{\"player\":{\"type\":\"Relative\",\"value\":\"Opponent\"}}} "
  -- CR 115.2 clause (a): a target slot over a graveyard, tagged with WHOSE.
  Spec.it s "a required spec: over a graveyard" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      (TargetSlot.required (Pool.CardsInGraveyard (ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You))) (Just (Filter.HasCardType CardType.Creature)))
      " {\"pool\":{\"type\":\"CardsInGraveyard\",\"value\":{\"type\":\"Scoped\",\"value\":{\"type\":\"You\"}}},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- CR 115.2 clause (a)'s other zone: no PlayerScope (CR 400.1's shared zone)
  -- and no Filter.
  Spec.it s "a required spec: over exile, scopeless and unfiltered" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      (TargetSlot.required Pool.CardsInExile Nothing)
      " {\"pool\":{\"type\":\"CardsInExile\"}} "
  -- CR 115.6's "up to one target", and CR 601.2c's larger count: the two cases
  -- that spend the count key.
  Spec.it s "an up-to-one spec" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      (TargetSlot.upTo 1 Pool.Creatures Nothing)
      " {\"pool\":{\"type\":\"Creatures\"},\"count\":{\"type\":\"Printed\",\"value\":{\"least\":0,\"most\":1}}} "
  Spec.it s "an up-to-two spec" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      (TargetSlot.upTo 2 Pool.Creatures Nothing)
      " {\"pool\":{\"type\":\"Creatures\"},\"count\":{\"type\":\"Printed\",\"value\":{\"least\":0,\"most\":2}}} "
  -- CR 601.2c's variable number of targets: the count is the X announced at CR
  -- 601.2b rather than anything printed (Rot-Curse Rakshasa).
  Spec.it s "a spec counting the announced X" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      (TargetSlot.announcedX Pool.Creatures Nothing)
      " {\"pool\":{\"type\":\"Creatures\"},\"count\":{\"type\":\"AnnouncedX\"}} "
  -- CR 601.2c's "for each opponent": the one case that spends the perPlayer key
  -- (Riptide Gearhulk).
  Spec.it s "a per-opponent spec" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      (TargetSlot.forEachPlayer PlayerRelation.Opponent (SlotName.MkSlotName (Text.pack "thatPlayer")) (TargetSlot.upTo 1 Pool.Permanents Nothing))
      " {\"pool\":{\"type\":\"Permanents\"},\"count\":{\"type\":\"Printed\",\"value\":{\"least\":0,\"most\":1}},\"perPlayer\":{\"players\":\"Opponent\",\"slot\":\"thatPlayer\"}} "
  -- CR 601.2c's seat bound for the slot's own Filter (Evangelize).
  Spec.it s "a spec binding its chooser" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      ((TargetSlot.required Pool.Creatures Nothing) {TargetSlot.chooser = Just (SlotChooser.MkSlotChooser (PlayerRef.Relative PlayerRelation.Opponent) (Just (SlotName.MkSlotName (Text.pack "chooser"))))})
      " {\"pool\":{\"type\":\"Creatures\"},\"chooser\":{\"player\":{\"type\":\"Relative\",\"value\":\"Opponent\"},\"slot\":\"chooser\"}} "
  -- CR 601.2d's divided slot: the one case that spends the divided key (Forked
  -- Lightning).
  Spec.it s "a divided spec" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      ((TargetSlot.required Pool.Creatures Nothing) {TargetSlot.count = SlotCount.Printed (TargetCount.MkTargetCount 1 (Just 3)), TargetSlot.divided = Just (Quantity.Literal 4)})
      " {\"pool\":{\"type\":\"Creatures\"},\"count\":{\"type\":\"Printed\",\"value\":{\"least\":1,\"most\":3}},\"divided\":{\"type\":\"Literal\",\"value\":4}} "
  -- CR 601.2d's division of up to a total (Lathiel, the Bounteous Dawn).
  Spec.it s "a spec dividing up to its total" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      ((TargetSlot.anyNumber Pool.Creatures Nothing) {TargetSlot.divided = Just (Quantity.Literal 4), TargetSlot.dividedBound = DivisionBound.UpTo})
      " {\"pool\":{\"type\":\"Creatures\"},\"count\":{\"type\":\"Printed\",\"value\":{\"least\":0}},\"divided\":{\"type\":\"Literal\",\"value\":4},\"dividedBound\":\"UpTo\"} "
  -- CR 601.2c's capped total: the one case that spends the total key (Fire
  -- Lord Sozin).
  Spec.it s "a total spec" $
    CommonSpec.assertCodec
      s
      TargetSlot.codec
      ((TargetSlot.anyNumber Pool.Creatures Nothing) {TargetSlot.total = Just TotalCap.MkTotalCap {TotalCap.weight = Quantity.Measure Measure.ManaValue, TotalCap.most = Quantity.Literal 6}})
      " {\"pool\":{\"type\":\"Creatures\"},\"count\":{\"type\":\"Printed\",\"value\":{\"least\":0}},\"total\":{\"weight\":{\"type\":\"Measure\",\"value\":\"ManaValue\"},\"most\":{\"type\":\"Literal\",\"value\":6}}} "
  -- The two entries are inserted in DESCENDING slot-name order, so a trip that
  -- emitted the map's incidental traversal order rather than Map.toAscList
  -- fails this case: Parun.Json.Object is a list of pairs, so the order written
  -- is the order rendered.
  Spec.it s "codecMap keys by slot name, in ascending order" $
    CommonSpec.assertCodec
      s
      TargetSlot.codecMap
      ( Map.fromList
          [ (SlotName.MkSlotName (Text.pack "z-slot"), TargetSlot.required Pool.Players Nothing),
            (SlotName.MkSlotName (Text.pack "a-slot"), TargetSlot.required Pool.Creatures Nothing)
          ]
      )
      " {\"a-slot\":{\"pool\":{\"type\":\"Creatures\"}},\"z-slot\":{\"pool\":{\"type\":\"Players\"}}} "
  Spec.it s "the map has a schema" $ CommonSpec.assertHasSchema s TargetSlot.codecMap
