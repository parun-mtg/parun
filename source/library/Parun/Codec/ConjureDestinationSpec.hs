{-# LANGUAGE Safe #-}

module Parun.Codec.ConjureDestinationSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ConjureDestination as ConjureDestination
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.ConjureEntry as ConjureEntry
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.LibraryDepth as LibraryDepth
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState

-- | A case PER CONSTRUCTOR, where an 'Parun.JsonCodec.Arm.enum' codec needed
-- only a representative: 'Parun.JsonCodec.Arm.tagged' derives the tag from a
-- total function but not the arm, and a tag with no arm encodes as @{}@, so each
-- constructor owes its own round trip.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ConjureDestination" $ do
  Spec.it s "Hand" $
    CommonSpec.assertCodec
      s
      ConjureDestination.codec
      ConjureDestination.Hand
      " {\"type\":\"Hand\"} "
  Spec.it s "Library" $
    CommonSpec.assertCodec
      s
      ConjureDestination.codec
      (ConjureDestination.Library Nothing)
      " {\"type\":\"Library\"} "
  -- Calim, Djinn Emperor's "into your library seventh from the top".
  Spec.it s "Library seventh from the top" $
    CommonSpec.assertCodec
      s
      ConjureDestination.codec
      (ConjureDestination.Library (Just (LibraryDepth.FromTop 7)))
      " {\"type\":\"Library\",\"value\":{\"type\":\"FromTop\",\"value\":7}} "
  Spec.it s "Graveyard" $
    CommonSpec.assertCodec
      s
      ConjureDestination.codec
      ConjureDestination.Graveyard
      " {\"type\":\"Graveyard\"} "
  Spec.it s "Exile" $
    CommonSpec.assertCodec
      s
      ConjureDestination.codec
      (ConjureDestination.Exile False)
      " {\"type\":\"Exile\"} "
  -- The Mystical Archive's "exile it face down" (CR 406.3).
  Spec.it s "ExileFaceDown" $
    CommonSpec.assertCodec
      s
      ConjureDestination.codec
      (ConjureDestination.Exile True)
      " {\"type\":\"ExileFaceDown\"} "
  -- The Archenemy's Charm's scheme in no scheme deck.
  Spec.it s "Command" $
    CommonSpec.assertCodec
      s
      ConjureDestination.codec
      ConjureDestination.Command
      " {\"type\":\"Command\"} "
  -- CR 110.5b's untapped is the elided default, so the arm that states nothing
  -- writes the bare tag: "conjure a card named Monastery Mentor onto the
  -- battlefield" prints no status.
  Spec.it s "Battlefield" $
    CommonSpec.assertCodec
      s
      ConjureDestination.codec
      (ConjureDestination.Battlefield ConjureEntry.defaultValue)
      " {\"type\":\"Battlefield\"} "
  -- Foundry Groundbreaker's "onto the battlefield tapped", the arm's whole
  -- reason for carrying a payload at all.
  Spec.it s "Battlefield tapped" $
    CommonSpec.assertCodec
      s
      ConjureDestination.codec
      (ConjureDestination.Battlefield ConjureEntry.defaultValue {ConjureEntry.tapped = TapState.Tapped})
      " {\"type\":\"Battlefield\",\"value\":{\"tapped\":\"Tapped\"}} "
  -- Kari Zev, Crew of Two's "onto the battlefield tapped and attacking" (CR
  -- 508.4).
  Spec.it s "Battlefield tapped and attacking" $
    CommonSpec.assertCodec
      s
      ConjureDestination.codec
      (ConjureDestination.Battlefield ConjureEntry.defaultValue {ConjureEntry.tapped = TapState.Tapped, ConjureEntry.attacking = True})
      " {\"type\":\"Battlefield\",\"value\":{\"tapped\":\"Tapped\",\"attacking\":true}} "
  -- Perforator Crocodile's "onto the battlefield attached to that creature" (CR
  -- 303.4i).
  Spec.it s "Battlefield attached" $
    CommonSpec.assertCodec
      s
      ConjureDestination.codec
      (ConjureDestination.Battlefield ConjureEntry.defaultValue {ConjureEntry.attachedTo = Just (SlotName.MkSlotName (Text.pack "creature"))})
      " {\"type\":\"Battlefield\",\"value\":{\"attachedTo\":\"creature\"}} "
  -- Volatile Orbit's "with eight charge counters on it" (CR 122.6a).
  Spec.it s "Battlefield with counters" $
    CommonSpec.assertCodec
      s
      ConjureDestination.codec
      (ConjureDestination.Battlefield ConjureEntry.defaultValue {ConjureEntry.counters = Map.singleton CounterKind.PlusOnePlusOne (Quantity.Literal 8)})
      " {\"type\":\"Battlefield\",\"value\":{\"counters\":[{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"count\":{\"type\":\"Literal\",\"value\":8}}]}} "
  -- Decode-only, because it is the other spelling of the value above rather
  -- than a value of its own: Parun.JsonCodec.Arm.optionalPayload accepts a
  -- stated default and the encoder writes the bare tag back, which is what keeps
  -- one card file shape canonical.
  Spec.it s "Battlefield reads a stated untapped" $
    CommonSpec.assertFromJson
      s
      (Codec.decode ConjureDestination.codec)
      " {\"type\":\"Battlefield\",\"value\":{\"tapped\":\"Untapped\"}} "
      (ConjureDestination.Battlefield ConjureEntry.defaultValue)
