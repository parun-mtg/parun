{-# LANGUAGE Safe #-}

-- | Which way an effect bears on what a target slot holds: the classification
-- the polar playout policy (Parun.Play.Search.Policy.polar) chooses targets by.
-- A heuristic, not a rule: nothing in the rules core reads it.
module Parun.Play.Polarity where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.NextDamageInstance as NextDamageInstance
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Polarity as Polarity
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.UntapRestriction as UntapRestriction
import qualified Parun.Types.Visibility as Visibility
import qualified Parun.Types.Zone as Zone

-- | The polarity of the first of `effects` that names the slot and has one,
-- Nothing where none does.
slotPolarity :: (Foldable t) => SlotName.SlotName -> t (Effect.Effect card ability) -> Maybe Polarity.Polarity
slotPolarity slot =
  let objects ref = case ref of
        ObjectRef.InSlot s -> s == slot
        ObjectRef.AllOf refs -> Foldable.any objects refs
        _ -> False
      players ref = case ref of
        PlayerRef.InSlot s -> s == slot
        PlayerRef.EachInSlot s -> s == slot
        _ -> False
   in Maybe.listToMaybe . Maybe.mapMaybe (polarity objects players) . Foldable.toList

-- | The polarity of the first of `effects` that has one toward the permanents
-- a player chooses as they run (CR 608.2d): those it names itself, or those an
-- earlier choice among them bound.
choicePolarity :: (Foldable t) => t (Effect.Effect card ability) -> Maybe Polarity.Polarity
choicePolarity effects =
  let bound = do
        Effect.ChoosePermanents choice <- Foldable.toList effects
        pure (ChoosePermanents.slot choice)
      objects ref = case ref of
        ObjectRef.ChosenPermanents _ -> True
        ObjectRef.AllOf refs -> Foldable.any objects refs
        _ -> False
   in Foldable.asum (Maybe.listToMaybe (Maybe.mapMaybe (polarity objects (const False)) (Foldable.toList effects)) : fmap (\slot -> slotPolarity slot effects) bound)

-- | Whether an effect adds an object or a card its later effects may reach: a
-- token, a permanent put onto the battlefield or a draw.
adds :: Effect.Effect card ability -> Bool
adds effect = case effect of
  Effect.Create _ -> True
  Effect.MoveToZone m -> MoveToZone.zone m == Zone.Battlefield
  Effect.Draw _ -> True
  _ -> False

-- | Whether an effect may better the card a library's owner draws next (CR
-- 121.1), `top` saying whether they know it: it reorders a library, or moves
-- cards out of the top of one or into it. One that only shuffles, as a search
-- finding a card for elsewhere does (CR 701.23), trades one unknown card for
-- another unless that card is known.
arranges :: Visibility.Visibility -> Effect.Effect card ability -> Bool
arranges top effect = case effect of
  Effect.Arrange _ -> True
  Effect.Explore _ -> True
  Effect.Fateseal _ -> True
  Effect.Mill _ -> True
  Effect.MoveToZone m -> MoveToZone.zone m == Zone.Library
  Effect.Scry _ -> True
  Effect.Search search -> case Search.destination search of
    SearchDestination.RevealThenTop -> True
    SearchDestination.Top _ -> True
    _ -> top == Visibility.Visible
  Effect.Shuffle _ -> top == Visibility.Visible
  Effect.ShuffleIntoLibrary _ -> True
  Effect.Surveil _ -> True
  _ -> False

-- | Whether `effect` harms or helps the objects or players it acts on where
-- `names` or `player` holds of the reference to them, Nothing where it refers
-- to them otherwise or not at all. It reads the effect's kind and its direction
-- (a sign, a counter kind, a destination); every effect left out is
-- unclassified, which leaves its targets to the random pick. A move to a hand
-- reads as a bounce: a return from a graveyard targets its caster's own cards
-- alone (Raise Dead). Parun.SearchPolicySpec's table names the card behind each
-- arm.
polarity :: (ObjectRef.ObjectRef -> Bool) -> (PlayerRef.PlayerRef -> Bool) -> Effect.Effect card ability -> Maybe Polarity.Polarity
polarity names player effect =
  let harms named = if named then Just Polarity.Harms else Nothing
      helps named = if named then Just Polarity.Helps else Nothing
   in case effect of
        Effect.DealDamage d -> harms (Foldable.any (names . DamagePart.ref) (DealDamage.parts d))
        Effect.Destroy d -> harms (names (Destroy.ref d))
        Effect.Counter c -> harms (names (Counter.ref c))
        Effect.Tap t -> harms (names (Tap.ref t))
        Effect.GainControl g -> harms (names (GainControl.ref g))
        Effect.MoveToZone m
          | names (MoveToZone.ref m) -> Just (if MoveToZone.zone m == Zone.Battlefield then Polarity.Helps else Polarity.Harms)
        Effect.ModifyTarget m
          | names (ModifyTarget.ref m) -> modification (ModifyTarget.modification m)
        Effect.PutCounters p
          | Just part <- Foldable.find (names . PutCountersPart.ref) (PutCounters.parts p) -> counterKind (PutCountersPart.kind part)
        Effect.Draw d -> helps (player (Draw.player d))
        Effect.GainLife q -> helps (player (PlayerQuantity.player q))
        Effect.LoseLife l -> harms (player (LifeLoss.player l))
        Effect.Mill m -> harms (player (Mill.player m))
        Effect.Discard (Discard.Counted d) -> harms (player (CountedDiscard.player d))
        _ -> Nothing

-- | A continuous effect's polarity: a printed change of power and toughness
-- by its sign, a keyword gained helping.
modification :: Modification.Modification ability -> Maybe Polarity.Polarity
modification m = case m of
  Modification.ModifyPowerToughness change -> case (ModifyPowerToughness.power change, ModifyPowerToughness.toughness change) of
    (Quantity.Literal p, Quantity.Literal t)
      | p + t > 0 -> Just Polarity.Helps
      | p + t < 0 -> Just Polarity.Harms
    _ -> Nothing
  Modification.GainKeyword _ -> Just Polarity.Helps
  Modification.LoseAllAbilities _ -> Just Polarity.Harms
  Modification.CantHaveAbilities _ -> Just Polarity.Harms
  Modification.SetControllerToSource _ -> Just Polarity.Harms
  _ -> Nothing

-- | What an effect changes until end of turn (CR 514.2) in a way that matters
-- only in combat, or to an effect reading it: its power and toughness, lowering
-- no toughness, or a keyword of the 'striking' gained.
pumped :: Effect.Effect card ability -> Maybe ObjectRef.ObjectRef
pumped effect =
  let strengthens change = case change of
        Modification.ModifyPowerToughness m | Quantity.Literal toughness <- ModifyPowerToughness.toughness m -> toughness >= 0
        Modification.GainKeyword keyword -> striking keyword
        _ -> False
   in case effect of
        Effect.ModifyTarget m | Duration.UntilEndOfTurn <- ModifyTarget.duration m, strengthens (ModifyTarget.modification m) -> Just (ModifyTarget.ref m)
        _ -> Nothing

-- | Whether a keyword modifies combat damage alone: double strike (CR 702.4a),
-- first strike (CR 702.7a) and trample (CR 702.19a). One that changes what may
-- block, as flying, comes too late once blocks are made.
striking :: Keyword.Keyword -> Bool
striking keyword = case keyword of
  Keyword.DoubleStrike -> True
  Keyword.FirstStrike -> True
  Keyword.Trample -> True
  _ -> False

-- | Whether an Aura harms or helps what it enchants (CR 303.4), from the
-- static abilities that affect it: the modifications, and the restrictions on
-- attacking, blocking and untapping; Nothing where none has a polarity or two
-- differ.
enchantPolarity :: Face.Face card -> Maybe Polarity.Polarity
enchantPolarity face =
  let restricted affected = if enchanted affected then Just Polarity.Harms else Nothing
      statics = do
        static <- Face.staticAbilities face
        Monad.guard (enchanted (StaticAbility.affected static))
        Maybe.mapMaybe modification (Foldable.toList (StaticAbility.modifications static))
      combat = flip Maybe.mapMaybe (Face.combatRestrictions face) $ \restriction -> case restriction of
        CombatRestriction.CantAttack a -> restricted (AffectedUnless.affected a)
        CombatRestriction.CantBlock a -> restricted (AffectedUnless.affected a)
        _ -> Nothing
      untap = Maybe.mapMaybe (restricted . UntapRestriction.affected) (Face.untapRestrictions face)
   in case ListUtils.nubOrd (statics <> combat <> untap) of
        [one] -> Just one
        _ -> Nothing

-- | Whether what an ability affects is what its source enchants (CR 303.4m).
enchanted :: Affected.Affected -> Bool
enchanted affected =
  let hosting condition = case condition of
        Filter.HasAttached Filter.IsSource -> True
        Filter.And conditions -> Foldable.any hosting conditions
        _ -> False
   in case affected of
        Affected.Attached -> True
        Affected.Matching condition -> hosting condition
        -- Commander enchantment's, which follows its creature between zones.
        Affected.MatchingAnywhere condition -> hosting condition
        _ -> False

-- | Every effect a face's spell, activated and triggered abilities carry out.
faceEffects :: Face.Face card -> [Effect.Effect card (GrantedAbility.GrantedAbility card)]
faceEffects face = Modal.allEffects (Face.spell face) <> foldMap (Modal.allEffects . ActivatedAbility.modal) (Face.activatedAbilities face) <> foldMap (Modal.allEffects . TriggeredAbility.modal) (Face.triggeredAbilities face)

-- | Whether a face adds mana of the colour chosen for it (CR 607.2d).
addsChosen :: Face.Face card -> Bool
addsChosen =
  let chosen effect = case effect of
        Effect.AddMana addition -> ManaAddition.production addition == ManaProduction.Chosen
        _ -> False
   in Foldable.any chosen . faceEffects

-- | Whether a face harms or helps what has the colour or subtype chosen for it
-- (CR 607.2d): protection or hexproof from it, its destruction, its discard, a
-- shield against its damage or a bar on casting it harms; a trigger on its
-- controller's own spells helps; and a static ability affecting it does as
-- 'modification' says; Nothing where none of these reads the choice.
chosenPolarity :: Face.Face card -> Maybe Polarity.Polarity
chosenPolarity face =
  let harms named = if named then Just Polarity.Harms else Nothing
      granting m = case m of
        Modification.GainKeyword keyword -> wards keyword
        _ -> False
      ofEffect effect = case effect of
        Effect.ModifyTarget m -> harms (granting (ModifyTarget.modification m))
        Effect.Destroy d | ObjectRef.EachMatching condition <- Destroy.ref d -> harms (readsChosen condition)
        Effect.Discard (Discard.These d) | ObjectRef.EachCardInHiddenZone cards <- TheseDiscard.cards d -> harms (Foldable.any readsChosen (EachCardInHiddenZone.filter cards))
        Effect.NextDamageInstance shield -> harms (Foldable.any readsChosen (NextDamageInstance.chosenSource shield))
        _ -> Nothing
      barring ability = case PlayerStaticAbility.effect ability of
        PlayerEffect.CantCastMatching condition _ -> readsChosen condition
        _ -> False
      ofTrigger ability = case TriggeredAbility.condition ability of
        TriggerCondition.SpellCast watched
          | ActingPermanent.Matching (Filter.And conditions) <- SpellCast.spell watched,
            Foldable.any readsChosen conditions,
            Foldable.elem (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)) conditions ->
              Just Polarity.Helps
        _ -> Nothing
      ofStatic static = case StaticAbility.affected static of
        _ | Foldable.any granting (StaticAbility.modifications static) -> Just Polarity.Harms
        Affected.Matching condition | readsChosen condition -> Foldable.asum (fmap modification (StaticAbility.modifications static))
        _ -> Nothing
   in Foldable.asum
        ( harms (Foldable.any wards (Map.keys (Face.keywords face)))
            : harms (Foldable.any barring (Face.playerAbilities face))
            : fmap ofEffect (faceEffects face)
              <> fmap ofStatic (Face.staticAbilities face)
              <> fmap ofTrigger (Face.triggeredAbilities face)
        )

-- | Whether a keyword is protection or hexproof from what a choice names (CR
-- 702.16a, 702.11d).
wards :: Keyword.Keyword -> Bool
wards keyword = case keyword of
  Keyword.Protection protection -> readsChosen (Protection.quality protection)
  Keyword.Hexproof quality -> Foldable.any readsChosen quality
  _ -> False

-- | Whether a filter asks for the colour or subtype chosen, alone or beside
-- other conditions.
readsChosen :: Filter.Filter keyword -> Bool
readsChosen condition = case condition of
  Filter.HasChosenColor _ -> True
  Filter.HasChosenSubtype _ -> True
  Filter.HasChosenPrinted _ -> True
  Filter.And conditions -> Foldable.any readsChosen conditions
  _ -> False

-- | The damage `effects` deal what `slot` holds, where they state it as a
-- number, else none.
damageTo :: (Foldable t) => SlotName.SlotName -> t (Effect.Effect card ability) -> Integer
damageTo slot effects =
  Foldable.sum
    ( do
        Effect.DealDamage d <- Foldable.toList effects
        part <- Foldable.toList (DealDamage.parts d)
        ObjectRef.InSlot named <- [DamagePart.ref part]
        Monad.guard (named == slot)
        Quantity.Literal amount <- [DamagePart.quantity part]
        pure amount
    )

-- | A counter's polarity: +1/+1 counters help, -1/-1 counters harm (CR
-- 122.1a).
counterKind :: CounterKind.CounterKind keyword -> Maybe Polarity.Polarity
counterKind kind = case kind of
  CounterKind.PlusOnePlusOne -> Just Polarity.Helps
  CounterKind.MinusOneMinusOne -> Just Polarity.Harms
  _ -> Nothing
