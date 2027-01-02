{-# LANGUAGE Safe #-}

module Parun.Codec.PlacementSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Placement as Placement
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName.Type
import qualified Parun.Types.Color as Color.Type
import qualified Parun.Types.CounterKind as CounterKind.Type
import qualified Parun.Types.Designation as Designation.Type
import qualified Parun.Types.FaceDownReason as FaceDownReason.Type
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.PlacedSticker as PlacedSticker.Type
import qualified Parun.Types.Placement as Placement.Type
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.Readiness as Readiness.Type
import qualified Parun.Types.StickerKind as StickerKind.Type
import qualified Parun.Types.TapState as TapState.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Placement" $ do
  Spec.it s "only a card is required" $
    CommonSpec.assertCodec s Placement.codec (plain "Goblin Piker") " {\"card\":\"Goblin Piker\"} "
  Spec.it s "every field" $
    CommonSpec.assertCodec
      s
      Placement.codec
      (plain "Goblin Piker")
        { Placement.Type.label = Just (Label.Type.MkLabel (Text.pack "piker")),
          Placement.Type.tapped = TapState.Type.Tapped,
          Placement.Type.readiness = Readiness.Type.Ready,
          Placement.Type.damage = 1,
          Placement.Type.counters = Map.singleton CounterKind.Type.PlusOnePlusOne 2,
          Placement.Type.token = True,
          Placement.Type.controller = Just (Label.Type.MkLabel (Text.pack "bob")),
          Placement.Type.attached = Just (Label.Type.MkLabel (Text.pack "bear")),
          Placement.Type.commander = True,
          Placement.Type.face = Just (CardName.Type.MkCardName (Text.pack "Nightfall Predator")),
          Placement.Type.faceDown = Just FaceDownReason.Type.Manifested,
          Placement.Type.protector = Just (Label.Type.MkLabel (Text.pack "carol")),
          Placement.Type.lights = Set.fromList [2, 3, 6],
          Placement.Type.circled = Set.fromList [Color.Type.Blue, Color.Type.Black],
          Placement.Type.options = Set.fromList [Text.pack "reach", Text.pack "ward"],
          Placement.Type.exiledWith = Just (CardName.Type.MkCardName (Text.pack "Arcane Savant")),
          Placement.Type.designations = Set.singleton Designation.Type.Sprocket2,
          Placement.Type.printing = Just (PrintingIdentity.MkPrintingIdentity (Text.pack "M10") (Text.pack "142")),
          Placement.Type.stickers = [PlacedSticker.Type.MkPlacedSticker {PlacedSticker.Type.owner = Label.Type.MkLabel (Text.pack "alice"), PlacedSticker.Type.sheet = 1, PlacedSticker.Type.kind = StickerKind.Type.Name, PlacedSticker.Type.index = 0, PlacedSticker.Type.position = Just 2}]
        }
      " {\"card\":\"Goblin Piker\",\"label\":\"piker\",\"tapped\":true,\"ready\":true,\"damage\":1,\"counters\":[{\"key\":{\"type\":\"PlusOnePlusOne\"},\"value\":2}],\"token\":true,\"controller\":\"bob\",\"attached\":\"bear\",\"commander\":true,\"face\":\"Nightfall Predator\",\"faceDown\":\"Manifested\",\"protector\":\"carol\",\"lights\":[2,3,6],\"printing\":{\"set\":\"M10\",\"number\":\"142\"},\"circled\":[\"Blue\",\"Black\"],\"options\":[\"reach\",\"ward\"],\"exiledWith\":\"Arcane Savant\",\"designations\":[\"Sprocket2\"],\"stickers\":[{\"owner\":\"alice\",\"sheet\":1,\"kind\":\"Name\",\"index\":0,\"position\":2}]} "

plain :: String -> Placement.Type.Placement
plain name =
  Placement.Type.MkPlacement
    { Placement.Type.card = CardName.Type.MkCardName (Text.pack name),
      Placement.Type.label = Nothing,
      Placement.Type.tapped = TapState.Type.Untapped,
      Placement.Type.readiness = Readiness.Type.Sick,
      Placement.Type.damage = 0,
      Placement.Type.counters = Map.empty,
      Placement.Type.token = False,
      Placement.Type.controller = Nothing,
      Placement.Type.attached = Nothing,
      Placement.Type.commander = False,
      Placement.Type.face = Nothing,
      Placement.Type.faceDown = Nothing,
      Placement.Type.protector = Nothing,
      Placement.Type.lights = Set.empty,
      Placement.Type.printing = Nothing,
      Placement.Type.circled = Set.empty,
      Placement.Type.options = Set.empty,
      Placement.Type.newName = Nothing,
      Placement.Type.exiledWith = Nothing,
      Placement.Type.designations = Set.empty,
      Placement.Type.stickers = []
    }
