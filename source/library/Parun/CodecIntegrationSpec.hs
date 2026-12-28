{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Integration coverage for the codec layer: the per-type Parun.Codec.XSpec
-- modules beside each codec are the codec's own spec, each proving its shape
-- against literals with no registry. What remains here needs one -- these
-- cases load real cards through S.printingOf (Cancel, Rending Volley,
-- Typhoid Rats, Branchblight Stalker) to prove codec shapes against actual
-- card data, which a synthetic fixture could not stand in for.
module Parun.CodecIntegrationSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.GameEvent as GameEvent.Codec
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

roundTrip :: (Stack.HasCallStack, Applicative m, Eq a, Show a) => Spec.Spec m n -> String -> (a -> Value.Value) -> (Value.Value -> Either Text.Text a) -> a -> m ()
roundTrip s label enc dec x = Spec.assertEqWith s label (dec (enc x)) (Right x)

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> Registry.Registry IO -> n ()
spec s registry = Spec.describe s "Parun.Codec (integration)" $ do
  -- Keyword's own per-constructor coverage, including the payload-bearing
  -- Landwalk/Cycling/Flashback/Entwine/Poisonous/Toxic arms, lives in
  -- Parun.Codec.KeywordSpec now. CounterKind's own per-constructor coverage,
  -- including the keyword-carrying arm, lives in Parun.Codec.CounterKindSpec.
  -- Quantity's own per-constructor coverage (including the tagged-object shape
  -- and the InSlot-nested-under-Plus payload check) lives in
  -- Parun.Codec.QuantitySpec now; ManaCost's lives in Parun.Codec.ManaCostSpec;
  -- Power's (and Toughness's) delegating codec lives in Parun.Codec.PowerSpec
  -- and Parun.Codec.ToughnessSpec. Modification's own per-constructor coverage
  -- lives in Parun.Codec.ModificationSpec now.
  -- Effect's own per-constructor coverage, including the length-discriminated
  -- ArmDelayedTrigger/Create/MoveToZone shapes and their elision assertions,
  -- lives in Parun.Codec.EffectSpec now.
  -- Duration's own per-constructor coverage lives in Parun.Codec.DurationSpec
  -- now; Condition's own per-constructor coverage lives in
  -- Parun.Codec.ConditionSpec.
  -- PlayerEffect's own per-constructor coverage, including the Edgewalker
  -- typed-mana reduction, lives in Parun.Codec.CostChangeSpec now.
  -- StaticAbility's own per-constructor coverage, including the CR 613.6
  -- empty-modifications-array rejection, lives in Parun.Codec.StaticAbilitySpec
  -- now. PlayerStaticAbility's own per-constructor coverage lives in
  -- Parun.Codec.PlayerStaticAbilitySpec now. The playerAbilities/mulliganActions/
  -- openingHandActions round-trip-plus-byte-stability pairs formerly here needed
  -- no registry fixture -- a synthetic Card proves them just as well -- so they
  -- moved to Parun.Codec.FaceSpec with the rest of a face's own coverage.
  -- TargetSlot's own per-constructor coverage (a bare pool, a filtered pool,
  -- and the Not IsSource conjunct that carries the printed "another", #163)
  -- lives in Parun.Codec.TargetSlotSpec now; Filter's own per-constructor and
  -- nested-And/Or/Not coverage lives in Parun.Codec.FilterSpec.
  -- EntryRewrite's own per-constructor coverage lives in
  -- Parun.Codec.EntryRewriteSpec now. GameEvent's own per-constructor
  -- coverage -- including AbilityActivated's CR 606.3 record --
  -- lives in Parun.Codec.GameEventSpec now.
  -- Cost's own per-constructor coverage, including the CR 118.6 absent-mana
  -- and CR 118.5a {0} behavior, lives in Parun.Codec.CostSpec now. The
  -- additionalCosts/alternativeCosts round-trip-plus-byte-stability pairs
  -- formerly here (as "cost (P8)") needed no registry fixture -- a synthetic
  -- Card proves them just as well -- so they moved to Parun.Codec.FaceSpec
  -- with the rest of a face's own coverage.
  -- ReplacementEffect's own per-constructor coverage -- including the
  -- ZoneChangeR Opponents/Anyones distinction, the CounterR/DamageR/TokenR
  -- "pattern and scaling/rewrite are data" shapes, the CounterR explicit
  -- JSON null, and the PhaseR whosePhase axis -- lives in
  -- Parun.Codec.ReplacementEffectSpec now.
  -- Mode's own per-constructor coverage, including the CR 603.5 optionality
  -- elision in both directions, lives in Parun.Codec.ModeSpec now; Modal's own
  -- coverage, including the empty-modes decode failure, lives in
  -- Parun.Codec.ModalSpec.
  Spec.it s "M4e Cancel loads as a single Counter effect targeting a spell" $ do
    cancel <- S.printingOf s registry "Cancel"
    let card = S.combinedFace cancel
    Spec.assertEqWith
      s
      "effects"
      (Card.allEffects card)
      [Effect.Counter (Counter.MkCounter (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "spell"))) Nothing Nothing Nothing)]
    Spec.assertEqWith
      s
      "target slot"
      (Card.allTargetSlots card)
      (Map.singleton (SlotName.MkSlotName (Text.pack "spell")) (TargetSlot.required Pool.Spells Nothing))
  -- Stifle beside it, and the pair is the point: ONE Counter opcode, TWO
  -- pools. CR 113.9 -- "activated and triggered abilities on the stack aren't
  -- spells, and therefore can't be countered by anything that counters only
  -- spells" -- is carried entirely by which Pool the slot names, so a card
  -- file that reached for Pool.Spells here would let Stifle counter a spell.
  --
  -- Stifle's parenthetical is reminder text and decodes to nothing: CR 605.3b
  -- and CR 605.4a keep a mana ability off the stack, so there is no filter for
  -- it to become (hence the Nothing beside Pool.Abilities).
  Spec.it s "CR 113.9 Stifle loads as the same Counter effect over Pool.Abilities" $ do
    stifle <- S.printingOf s registry "Stifle"
    let card = S.combinedFace stifle
    Spec.assertEqWith
      s
      "effects"
      (Card.allEffects card)
      [Effect.Counter (Counter.MkCounter (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "ability"))) Nothing Nothing Nothing)]
    Spec.assertEqWith
      s
      "target slot"
      (Card.allTargetSlots card)
      (Map.singleton (SlotName.MkSlotName (Text.pack "ability")) (TargetSlot.required Pool.Abilities Nothing))
  -- The key is omitted when Counterable, so this pins BOTH directions of
  -- that default: the one card that prints the clause decodes as
  -- CantBeCountered, and a card that says nothing decodes as Counterable
  -- rather than as whatever a missing key might otherwise become.
  Spec.it s "CR 113.6g counterability decodes from the card, and defaults when the key is absent" $ do
    rendingVolley <- S.printingOf s registry "Rending Volley"
    cancel <- S.printingOf s registry "Cancel"
    Spec.assertEqWith
      s
      "Rending Volley says it"
      (Face.counterability (S.combinedFace rendingVolley))
      (Counterability.CantBeCountered Nothing)
    Spec.assertEqWith
      s
      "Cancel does not, and its file has no counterability key"
      (Face.counterability (S.combinedFace cancel))
      Counterability.Counterable
  Spec.describe s "P4 runtime types" $ do
    -- A real permanent, not a projection of a nonexistent object: Typhoid
    -- Rats (1/1 deathtouch) populates keywords, colors, power, toughness,
    -- cardTypes and subtypes all at once, so a swapped field or a wrong
    -- JSON key would fail this round-trip instead of surviving it on an
    -- all-Nothing/all-empty value.
    Spec.it s "GameEvent.Moved round-trips with its snapshot" $ do
      typhoidRats <- S.printingOf s registry "Typhoid Rats"
      let (ratId, gs) = S.addPermanent typhoidRats S.alice (Setup.emptyGame S.bothPlayers)
          zc = ZoneChange.MkZoneChange ratId ratId Zone.Battlefield Zone.Graveyard
          snapshot = Projection.project ratId gs
      roundTrip s "moved" (Codec.encode GameEvent.Codec.codec) (Codec.decode GameEvent.Codec.codec) (GameEvent.Moved (Moved.moved zc snapshot))
    -- The snapshot's keywords are counted per keyword (CR 702.164b), so a
    -- COUNT has to survive the wire and not just a membership: the
    -- array-with-repeats encoding is what carries it. A Set-shaped encoder
    -- would pass every OTHER round-trip test in this group and still halve
    -- the Stalker's total toxic value on replay, which is why the count is
    -- asserted here before the round-trip rather than left to Eq alone.
    Spec.it s "a doubled keyword survives the Moved snapshot round-trip" $ do
      stalker <- S.printingOf s registry "Branchblight Stalker"
      let (oid, gs0) = S.addPermanent stalker S.alice (Setup.emptyGame S.bothPlayers)
          grant ts = S.withEffectAt oid (Timestamp.MkTimestamp ts) (Modification.GainKeyword (Keyword.Toxic 1))
          snapshot = Projection.project oid (grant 101 (grant 100 gs0))
          zc = ZoneChange.MkZoneChange oid oid Zone.Battlefield Zone.Graveyard
      Spec.assertEqWith s "the fixture really does carry toxic 1 twice" (Map.lookup (Keyword.Toxic 1) (PC.keywords snapshot)) (Just 2)
      roundTrip s "moved" (Codec.encode GameEvent.Codec.codec) (Codec.decode GameEvent.Codec.codec) (GameEvent.Moved (Moved.moved zc snapshot))
    -- GameEvent's own per-constructor coverage (DamageDealt, both a player
    -- and a CR 120.3c planeswalker Recipient; StepBegan; SpellCast;
    -- BecameMonarch; Discarded, both causes; AttackerDeclared;
    -- BecameBlocking; AttackerBlocked;
    -- SpellCountered; AbilityActivated) needed no registry fixture --
    -- a synthetic stand-in snapshot proves Moved/Revealed/SpellCast just as
    -- well as a real one proves the shape -- so it moved to
    -- Parun.Codec.GameEventSpec.
    -- CR 701.20a: the reveal's whole payload IS the snapshot, so it is the
    -- one GameEvent whose round-trip failing would silently erase what the
    -- players were shown rather than merely mislabel it. Typhoid Rats for
    -- the reason the Moved case gives -- every snapshot field populated.
    Spec.it s "GameEvent.Revealed round-trips with its snapshot" $ do
      typhoidRats <- S.printingOf s registry "Typhoid Rats"
      let (ratId, gs) = S.addLibraryCard typhoidRats S.alice (Setup.emptyGame S.bothPlayers)
      roundTrip s "revealed" (Codec.encode GameEvent.Codec.codec) (Codec.decode GameEvent.Codec.codec) (GameEvent.Revealed (Revealed.MkRevealed S.alice ratId (RevealCause.ForMiracle (KeywordCost.ManaCostReducedBy (ManaCost.MkManaCost []))) (Projection.project ratId gs)))
    -- TriggerCondition's own per-constructor coverage lives in
    -- Parun.Codec.TriggerConditionSpec now.
    Spec.it s "Barbarian Outcast / Sarcomancy shaped Conditions round-trip" $
      Foldable.traverse_
        (roundTrip s "condition" (Codec.encode Condition.codec) (Codec.decode Condition.codec))
        [S.youControlNoSwamps, noZombiesOnBattlefield]

-- AbilityName's own per-constructor coverage used no registry -- a literal
-- string proves the codec just as well as one loaded from a card -- so the
-- "AbilityName round-trips" case that lived here moved to
-- Parun.Codec.AbilityNameSpec. Parun.Codec.AbilityNameSpec's "fromJson"/"toJson"
-- cases already pin both directions against a literal, which is strictly
-- stronger than this round-trip was (it also fixes the wire shape, not only
-- the composition), so nothing was ported: dropped as a subsumed duplicate.

-- TriggeredAbility's own per-constructor coverage, including both states of
-- the CR 603.4 intervening "if" and the CR 603.7 toJsonDelayed/fromJsonDelayed
-- sort order, lives in Parun.Codec.TriggeredAbilitySpec now.

-- Count's own per-constructor coverage (in a zone, over the event history,
-- and scoped to a slot) lives in Parun.Codec.CountSpec now; Quantity's Count
-- arm and its nested-Greatest recursion live in Parun.Codec.QuantitySpec;
-- Condition's own every-comparison coverage (including both sides
-- non-Count, which the Count-on-the-left shape this type replaced could not
-- say at all -- Deathknell Berserker's "if its power was 3 or greater", CR
-- 603.4) lives in Parun.Codec.ConditionSpec.

-- Parun.Types.Effect is parametric in `card` so that Parun.Types stays an
-- acyclic module graph, and the codec mirrors that: the encoder reaches its
-- card payload ONLY through the codec it is handed, which lets
-- Parun.Codec.Effect sit below Parun.Codec.Card rather than in a cycle with it
-- (#481). That parametricity's own proof -- two different `card` types
-- through the same constant codec -- lives in Parun.Codec.EffectSpec now.

-- Sarcomancy's migrated intervening "if" (retired
-- StateCondition.NoPermanentsOfSubtype Zombie -- CR 603.4): ANY player's
-- Zombies, unlike S.youControlNoSwamps's HeldBy Controller conjunct.
noZombiesOnBattlefield :: Condition.Type.Condition
noZombiesOnBattlefield =
  Condition.Type.Compares
    ( Compares.MkCompares
        ( Quantity.Count
            ( Count.Type.MkCount
                (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)))
                (Filter.Type.HasSubtype Subtype.Zombie)
                Aggregation.Members
            )
        )
        Comparison.Exactly
        (Quantity.Literal 0)
    )
