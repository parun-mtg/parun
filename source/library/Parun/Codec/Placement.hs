{-# LANGUAGE Safe #-}

module Parun.Codec.Placement where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Designation as Designation
import qualified Parun.Codec.FaceDownReason as FaceDownReason
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Label as Label
import qualified Parun.Codec.PlacedSticker as PlacedSticker
import qualified Parun.Codec.PrintingIdentity as PrintingIdentity
import qualified Parun.Codec.Readiness as Readiness
import qualified Parun.Codec.TapState as TapState
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Placement as Placement
import qualified Parun.Types.Readiness as Readiness.Type
import qualified Parun.Types.TapState as TapState.Type

codec :: Codec.Codec Placement.Placement
codec = Fields.object fields

-- | A placement's keys, which a stack placement shares beside its owner's.
fields :: Fields.Fields Placement.Placement Placement.Placement
fields =
  Placement.MkPlacement
    <$> Fields.required "card" CardName.codec Placement.card
    <*> Fields.defaulted "label" Nothing (Common.maybe Label.codec) Placement.label
    <*> Fields.defaulted "tapped" TapState.Type.Untapped TapState.flag Placement.tapped
    <*> Fields.defaulted "ready" Readiness.Type.Sick Readiness.codec Placement.readiness
    <*> Fields.defaulted "damage" 0 Common.natural Placement.damage
    <*> Fields.defaulted "counters" Map.empty (Common.multiset (CounterKind.codec Keyword.codec)) Placement.counters
    <*> Fields.defaulted "token" False Common.boolean Placement.token
    <*> Fields.defaulted "controller" Nothing (Common.maybe Label.codec) Placement.controller
    <*> Fields.defaulted "attached" Nothing (Common.maybe Label.codec) Placement.attached
    <*> Fields.defaulted "commander" False Common.boolean Placement.commander
    <*> Fields.defaulted "face" Nothing (Common.maybe CardName.codec) Placement.face
    <*> Fields.defaulted "faceDown" Nothing (Common.maybe FaceDownReason.codec) Placement.faceDown
    <*> Fields.defaulted "protector" Nothing (Common.maybe Label.codec) Placement.protector
    <*> Fields.defaulted "lights" Set.empty (Common.set Common.natural) Placement.lights
    <*> Fields.defaulted "printing" Nothing (Common.maybe PrintingIdentity.codec) Placement.printing
    <*> Fields.defaulted "circled" Set.empty (Common.set Color.codec) Placement.circled
    <*> Fields.defaulted "options" Set.empty (Common.set Common.text) Placement.options
    <*> Fields.defaulted "newName" Nothing (Common.maybe CardName.codec) Placement.newName
    <*> Fields.defaulted "exiledWith" Nothing (Common.maybe CardName.codec) Placement.exiledWith
    <*> Fields.defaulted "designations" Set.empty (Common.set Designation.codec) Placement.designations
    <*> Fields.defaulted "stickers" [] (Common.list PlacedSticker.codec) Placement.stickers
