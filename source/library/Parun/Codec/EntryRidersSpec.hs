{-# LANGUAGE Safe #-}

module Parun.Codec.EntryRidersSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntryRiders as EntryRiders
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryBlock as EntryBlock
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TypeLine as TypeLine

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryRiders" $ do
  Spec.it s "MkEntryRiders, tapped and attacking" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.MkEntryRiders {EntryRiders.tapped = TapState.Tapped, EntryRiders.attacking = Just EntryAttack.Chosen, EntryRiders.blocking = Nothing, EntryRiders.transformed = False, EntryRiders.counters = Map.empty, EntryRiders.under = EntryController.Instructed (PlayerRef.Relative PlayerRelation.You), EntryRiders.exiledFaceDown = False, EntryRiders.attachedTo = Nothing, EntryRiders.faceDown = Nothing, EntryRiders.flipped = False, EntryRiders.noted = False, EntryRiders.characteristics = Seq.empty, EntryRiders.admitsInstantOrSorcery = False, EntryRiders.countersOf = Nothing, EntryRiders.tappedIf = Nothing}
      " {\"tapped\":\"Tapped\",\"attacking\":{\"type\":\"Chosen\"}} "
  -- CR 702.49c's specified attack: whatever the slot's object was attacking.
  Spec.it s "MkEntryRiders, attacking what a slot's object attacked" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.defaultValue {EntryRiders.attacking = Just (EntryAttack.SameAs (SlotName.MkSlotName (Text.pack "returned")))}
      " {\"attacking\":{\"type\":\"SameAs\",\"value\":\"returned\"}} "
  -- CR 509.4's rider, which is not a flag: here the effect specifies which
  -- attacking creature the entering creature blocks (Flash Foliage's target),
  -- and it implies nothing about tapped-ness -- CR 509.4b exempts the creature
  -- from CR 509.1a's untapped condition either way.
  Spec.it s "MkEntryRiders, blocking names the attacker's slot" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.MkEntryRiders {EntryRiders.tapped = TapState.Untapped, EntryRiders.attacking = Nothing, EntryRiders.blocking = Just (EntryBlock.Specified (SlotName.MkSlotName (Text.pack "target"))), EntryRiders.transformed = False, EntryRiders.counters = Map.empty, EntryRiders.under = EntryController.Instructed (PlayerRef.Relative PlayerRelation.You), EntryRiders.exiledFaceDown = False, EntryRiders.attachedTo = Nothing, EntryRiders.faceDown = Nothing, EntryRiders.flipped = False, EntryRiders.noted = False, EntryRiders.characteristics = Seq.empty, EntryRiders.admitsInstantOrSorcery = False, EntryRiders.countersOf = Nothing, EntryRiders.tappedIf = Nothing}
      " {\"blocking\":{\"type\":\"Specified\",\"value\":\"target\"}} "
  -- CR 712.11a's rider, which no other rider implies: a card returned
  -- transformed is not tapped and not attacking by that fact.
  Spec.it s "MkEntryRiders, transformed alone" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.MkEntryRiders {EntryRiders.tapped = TapState.Untapped, EntryRiders.attacking = Nothing, EntryRiders.blocking = Nothing, EntryRiders.transformed = True, EntryRiders.counters = Map.empty, EntryRiders.under = EntryController.Instructed (PlayerRef.Relative PlayerRelation.You), EntryRiders.exiledFaceDown = False, EntryRiders.attachedTo = Nothing, EntryRiders.faceDown = Nothing, EntryRiders.flipped = False, EntryRiders.noted = False, EntryRiders.characteristics = Seq.empty, EntryRiders.admitsInstantOrSorcery = False, EntryRiders.countersOf = Nothing, EntryRiders.tappedIf = Nothing}
      " {\"transformed\":true} "
  -- CR 110.5b's flipped status.
  Spec.it s "MkEntryRiders, flipped alone" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.defaultValue {EntryRiders.flipped = True}
      " {\"flipped\":true} "
  -- CR 122.6's counters copied off a slot's object (Tawnos's Coffin).
  Spec.it s "MkEntryRiders, countersOf alone" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.defaultValue {EntryRiders.countersOf = Just (SlotName.MkSlotName (Text.pack "target"))}
      " {\"countersOf\":\"target\"} "
  -- CR 614.15: Silver Surfer, Cosmic Voyager's "if a land enters this way".
  Spec.it s "MkEntryRiders, tappedIf alone" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.defaultValue {EntryRiders.tappedIf = Just (Filter.HasCardType CardType.Land)}
      " {\"tappedIf\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "
  -- CR 101.1's override of CR 400.4a (Animate Spell).
  Spec.it s "MkEntryRiders, admitsInstantOrSorcery alone" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.defaultValue {EntryRiders.admitsInstantOrSorcery = True}
      " {\"admitsInstantOrSorcery\":true} "
  -- CR 110.5b's default written out means every key elided: an untapped,
  -- non-attacking, untransformed entry is what an EMPTY object means.
  Spec.it s "MkEntryRiders, the CR 110.5b default omits every key" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.defaultValue
      " {} "
  -- CR 122.6's counters: one entry per KIND, carrying that kind's count, where
  -- this used to be a multiset spelling the count as repeats.
  Spec.it s "MkEntryRiders, the counters an object enters with" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.MkEntryRiders {EntryRiders.tapped = TapState.Untapped, EntryRiders.attacking = Nothing, EntryRiders.blocking = Nothing, EntryRiders.transformed = False, EntryRiders.counters = Map.fromList [(EntryCounter.unconditional CounterKind.PlusOnePlusOne, Quantity.Literal 2), (EntryCounter.unconditional CounterKind.MinusOneMinusOne, Quantity.Literal 1)], EntryRiders.under = EntryController.Instructed (PlayerRef.Relative PlayerRelation.You), EntryRiders.exiledFaceDown = False, EntryRiders.attachedTo = Nothing, EntryRiders.faceDown = Nothing, EntryRiders.flipped = False, EntryRiders.noted = False, EntryRiders.characteristics = Seq.empty, EntryRiders.admitsInstantOrSorcery = False, EntryRiders.countersOf = Nothing, EntryRiders.tappedIf = Nothing}
      " {\"counters\":[{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"count\":{\"type\":\"Literal\",\"value\":2}},{\"kind\":{\"type\":\"MinusOneMinusOne\"},\"count\":{\"type\":\"Literal\",\"value\":1}}]} "
  -- CR 107.3: the count need not be a literal at all -- Printlifter Ooze's X,
  -- defined by the ability's own text, which is why this field is a Quantity.
  Spec.it s "MkEntryRiders, a counter count that is not a literal" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.MkEntryRiders {EntryRiders.tapped = TapState.Untapped, EntryRiders.attacking = Nothing, EntryRiders.blocking = Nothing, EntryRiders.transformed = False, EntryRiders.counters = Map.singleton (EntryCounter.unconditional CounterKind.PlusOnePlusOne) (Quantity.Measure Measure.Power), EntryRiders.under = EntryController.Instructed (PlayerRef.Relative PlayerRelation.You), EntryRiders.exiledFaceDown = False, EntryRiders.attachedTo = Nothing, EntryRiders.faceDown = Nothing, EntryRiders.flipped = False, EntryRiders.noted = False, EntryRiders.characteristics = Seq.empty, EntryRiders.admitsInstantOrSorcery = False, EntryRiders.countersOf = Nothing, EntryRiders.tappedIf = Nothing}
      " {\"counters\":[{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"count\":{\"type\":\"Measure\",\"value\":\"Power\"}}]} "
  -- CR 614.12: a kind conditioned on the entrant, Chief Montgomery Scott's "if
  -- it's a Spacecraft"; the same kind under another gate is another key.
  Spec.it s "MkEntryRiders, a counter kind conditioned on the entrant" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.defaultValue {EntryRiders.counters = Map.fromList [(EntryCounter.unconditional CounterKind.Time, Quantity.Literal 1), (EntryCounter.MkEntryCounter {EntryCounter.kind = CounterKind.Time, EntryCounter.onlyIf = Just (Filter.HasSubtype Subtype.Spacecraft)}, Quantity.Literal 2)]}
      " {\"counters\":[{\"kind\":{\"type\":\"Time\"},\"count\":{\"type\":\"Literal\",\"value\":1}},{\"kind\":{\"type\":\"Time\"},\"onlyIf\":{\"type\":\"HasSubtype\",\"value\":\"Spacecraft\"},\"count\":{\"type\":\"Literal\",\"value\":2}}]} "
  -- A repeated kind under one gate is rejected rather than combined, which the
  -- multiset could not do: there a repeat was how a count was written.
  Spec.it s "MkEntryRiders, a repeated counter kind is a decode error" $
    Spec.assertBool
      s
      ( case Codec.decode (EntryRiders.codec Common.text) =<< Common.parse (Text.pack "{\"counters\":[{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"count\":{\"type\":\"Literal\",\"value\":1}},{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"count\":{\"type\":\"Literal\",\"value\":2}}]}") of
          Left _ -> True
          Right _ -> False
      )
      "expected a decode failure for a repeated counter kind"
  -- CR 110.2a's exception, which is independent of every other rider: undying
  -- returns its bearer under its owner's control and untapped.
  Spec.it s "MkEntryRiders, under its owner alone" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.MkEntryRiders {EntryRiders.tapped = TapState.Untapped, EntryRiders.attacking = Nothing, EntryRiders.blocking = Nothing, EntryRiders.transformed = False, EntryRiders.counters = Map.empty, EntryRiders.under = EntryController.Stated Nothing, EntryRiders.exiledFaceDown = False, EntryRiders.attachedTo = Nothing, EntryRiders.faceDown = Nothing, EntryRiders.flipped = False, EntryRiders.noted = False, EntryRiders.characteristics = Seq.empty, EntryRiders.admitsInstantOrSorcery = False, EntryRiders.countersOf = Nothing, EntryRiders.tappedIf = Nothing}
      " {\"under\":{\"type\":\"Owner\"}} "
  -- CR 110.2a: the player the effect instructs, when it is not the controller --
  -- Endless Whispers' "that player puts".
  Spec.it s "MkEntryRiders, under an instructed player alone" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      (EntryRiders.defaultValue {EntryRiders.under = EntryController.Instructed (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")))})
      " {\"under\":{\"type\":\"Instructed\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}}} "
  -- CR 611.2e's effects, in the order the card writes them: Bronzehide Lion's
  -- type change before its subtype.
  Spec.it s "MkEntryRiders, characteristics alone" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.defaultValue {EntryRiders.characteristics = Seq.fromList [Modification.CardType ChangeMode.Replace CardType.Enchantment, Modification.Subtype ChangeMode.InAddition Subtype.Aura]}
      " {\"characteristics\":[{\"type\":\"CardType\",\"value\":{\"mode\":\"Replace\",\"cardType\":\"Enchantment\"}},{\"type\":\"Subtype\",\"value\":{\"mode\":\"InAddition\",\"subtype\":\"Aura\"}}]} "
  -- CR 406.3's rider, which is the one rider about a zone that is not the
  -- battlefield: Ignorant Bliss exiles face down and says nothing else.
  Spec.it s "MkEntryRiders, exiledFaceDown alone" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.MkEntryRiders {EntryRiders.tapped = TapState.Untapped, EntryRiders.attacking = Nothing, EntryRiders.blocking = Nothing, EntryRiders.transformed = False, EntryRiders.counters = Map.empty, EntryRiders.under = EntryController.Instructed (PlayerRef.Relative PlayerRelation.You), EntryRiders.exiledFaceDown = True, EntryRiders.attachedTo = Nothing, EntryRiders.faceDown = Nothing, EntryRiders.flipped = False, EntryRiders.noted = False, EntryRiders.characteristics = Seq.empty, EntryRiders.admitsInstantOrSorcery = False, EntryRiders.countersOf = Nothing, EntryRiders.tappedIf = Nothing}
      " {\"exiledFaceDown\":true} "
  -- CR 708.3's rider, and the one above it are two different keys because they
  -- are two different rules (CR 110.5d): Soul Summons manifests and says nothing
  -- else, so `exiledFaceDown` stays absent alongside it.
  Spec.it s "MkEntryRiders, faceDown alone" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.MkEntryRiders {EntryRiders.tapped = TapState.Untapped, EntryRiders.attacking = Nothing, EntryRiders.blocking = Nothing, EntryRiders.transformed = False, EntryRiders.counters = Map.empty, EntryRiders.under = EntryController.Instructed (PlayerRef.Relative PlayerRelation.You), EntryRiders.exiledFaceDown = False, EntryRiders.attachedTo = Nothing, EntryRiders.flipped = False, EntryRiders.noted = False, EntryRiders.characteristics = Seq.empty, EntryRiders.admitsInstantOrSorcery = False, EntryRiders.countersOf = Nothing, EntryRiders.tappedIf = Nothing, EntryRiders.faceDown = Just FaceDownState.MkFaceDownState {FaceDownState.reason = FaceDownReason.Manifested, FaceDownState.listed = FaceDownCharacteristics.defaultValue, FaceDownState.turnsUpBefore = Set.empty}}
      " {\"faceDown\":{\"reason\":\"Manifested\",\"listed\":{}}} "
  -- CR 708.2a's "unless otherwise specified": Yedora, Grave Gardener's "It's a
  -- Forest land", whose listing has no power or toughness (CR 208.3) and whose
  -- reason is CR 708.3's rather than manifest's.
  Spec.it s "MkEntryRiders, faceDown with a listing of its own" $
    CommonSpec.assertCodec
      s
      (EntryRiders.codec Common.text)
      EntryRiders.MkEntryRiders {EntryRiders.tapped = TapState.Untapped, EntryRiders.attacking = Nothing, EntryRiders.blocking = Nothing, EntryRiders.transformed = False, EntryRiders.counters = Map.empty, EntryRiders.under = EntryController.Instructed (PlayerRef.Relative PlayerRelation.You), EntryRiders.exiledFaceDown = False, EntryRiders.attachedTo = Nothing, EntryRiders.flipped = False, EntryRiders.noted = False, EntryRiders.characteristics = Seq.empty, EntryRiders.admitsInstantOrSorcery = False, EntryRiders.countersOf = Nothing, EntryRiders.tappedIf = Nothing, EntryRiders.faceDown = Just FaceDownState.MkFaceDownState {FaceDownState.reason = FaceDownReason.EnteredFaceDown, FaceDownState.listed = FaceDownCharacteristics.defaultValue {FaceDownCharacteristics.typeLine = TypeLine.MkTypeLine {TypeLine.supertypes = Set.empty, TypeLine.types = Set.singleton CardType.Land, TypeLine.subtypes = [Subtype.Forest]}, FaceDownCharacteristics.power = Nothing, FaceDownCharacteristics.toughness = Nothing}, FaceDownState.turnsUpBefore = Set.empty}}
      " {\"faceDown\":{\"reason\":\"EnteredFaceDown\",\"listed\":{\"power\":null,\"toughness\":null,\"typeLine\":{\"subtypes\":[\"Forest\"],\"types\":[\"Land\"]}}}} "
  Spec.describe s "defaultValue" $ do
    Spec.it s "is untapped, not attacking and not transformed" $
      Spec.assertEq s (EntryRiders.defaultValue :: EntryRiders.EntryRiders Quantity.Quantity Text.Text) EntryRiders.MkEntryRiders {EntryRiders.tapped = TapState.Untapped, EntryRiders.attacking = Nothing, EntryRiders.blocking = Nothing, EntryRiders.transformed = False, EntryRiders.counters = Map.empty, EntryRiders.under = EntryController.Instructed (PlayerRef.Relative PlayerRelation.You), EntryRiders.exiledFaceDown = False, EntryRiders.attachedTo = Nothing, EntryRiders.faceDown = Nothing, EntryRiders.flipped = False, EntryRiders.noted = False, EntryRiders.characteristics = Seq.empty, EntryRiders.admitsInstantOrSorcery = False, EntryRiders.countersOf = Nothing, EntryRiders.tappedIf = Nothing}
    Spec.it s "a missing tapped key decodes as Untapped" $
      CommonSpec.assertFromJson s (Codec.decode (EntryRiders.codec Common.text)) "{\"attacking\":null}" EntryRiders.defaultValue
    Spec.it s "a missing attacking key decodes as Nothing" $
      CommonSpec.assertFromJson s (Codec.decode (EntryRiders.codec Common.text)) "{\"tapped\":\"Untapped\"}" EntryRiders.defaultValue
    -- CR 712.11: the front face is the default, so a card file that says nothing
    -- about transforming is saying the card enters showing its front face.
    Spec.it s "a missing transformed key decodes as False" $
      CommonSpec.assertFromJson s (Codec.decode (EntryRiders.codec Common.text)) "{\"tapped\":\"Untapped\",\"attacking\":null}" EntryRiders.defaultValue
    -- An explicit null is tolerated only for a Maybe field, composed with
    -- Common.maybe. `tapped` isn't one, so a null is a decode error
    -- rather than a second spelling of the default.
    Spec.it s "an explicit null tapped is now a decode error" $
      Spec.assertBool
        s
        ( case Codec.decode (EntryRiders.codec Common.text) (Value.object [Value.pair "tapped" Value.null, Value.pair "attacking" (Value.boolean False)]) of
            Left _ -> True
            Right _ -> False
        )
        "expected a decode failure for an explicit null tapped"
