{-# LANGUAGE Safe #-}

module Parun.Codec.DurationEventSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.DurationEvent as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlaneswalkedFrom as PlaneswalkedFrom
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DurationEvent" $ do
  -- CR 701.27b (Vesuvan Shapeshifter).
  Spec.it s "SourceTurnedFaceDown" $
    Common.assertCodec
      s
      Codec.codec
      DurationEvent.SourceTurnedFaceDown
      " {\"type\":\"SourceTurnedFaceDown\"} "
  -- CR 601.2i (Soul Sculptor's "a creature spell").
  Spec.it s "SpellCast carries its filter" $
    Common.assertCodec
      s
      Codec.codec
      (DurationEvent.SpellCast (Filter.HasCardType CardType.Creature))
      " {\"type\":\"SpellCast\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- CR 901.11 (Chaotic Aether's "away from a plane").
  Spec.it s "Planeswalked carries what it walks away from" $
    Common.assertCodec
      s
      Codec.codec
      (DurationEvent.Planeswalked PlaneswalkedFrom.APlane)
      " {\"type\":\"Planeswalked\",\"value\":\"APlane\"} "
  -- CR 607.2a (Furious Rise).
  Spec.it s "SourceExiledCard" $
    Common.assertCodec
      s
      Codec.codec
      DurationEvent.SourceExiledCard
      " {\"type\":\"SourceExiledCard\"} "
  -- CR 611.2a / 702.26d (Gaea's Liege).
  Spec.it s "SourceLeftBattlefield" $
    Common.assertCodec
      s
      Codec.codec
      DurationEvent.SourceLeftBattlefield
      " {\"type\":\"SourceLeftBattlefield\"} "
  -- CR 601.2i / 400.7 (Emrakul, the Exigent Doom's "until this card is cast
  -- from exile").
  Spec.it s "BoundCardCast carries its slot" $
    Common.assertCodec
      s
      Codec.codec
      (DurationEvent.BoundCardCast (SlotName.MkSlotName (Text.pack "thatExiledCard")))
      " {\"type\":\"BoundCardCast\",\"value\":\"thatExiledCard\"} "
  -- The same, baked: runtime-only, stored in a GameState.
  Spec.it s "CardCast carries its object" $
    Common.assertCodec
      s
      Codec.codec
      (DurationEvent.CardCast (ObjectId.MkObjectId 7))
      " {\"type\":\"CardCast\",\"value\":7} "
  Spec.it s "has a schema" $ Common.assertHasSchema s Codec.codec
