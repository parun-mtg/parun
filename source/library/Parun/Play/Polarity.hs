{-# LANGUAGE Safe #-}

-- | Which way an effect bears on what a target slot holds: the
-- classification the polar playout policy (Parun.Play.Search.polar) chooses
-- targets by. A heuristic, not a rule: nothing in the rules core reads it.
module Parun.Play.Polarity where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Polarity as Polarity
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.UntapRestriction as UntapRestriction
import qualified Parun.Types.Zone as Zone

-- | The polarity of the first of `effects` that names the slot and has one,
-- Nothing where none does.
slotPolarity :: (Foldable t) => SlotName.SlotName -> t (Effect.Effect card ability) -> Maybe Polarity.Polarity
slotPolarity slot = Maybe.listToMaybe . Maybe.mapMaybe (polarity slot) . Foldable.toList

-- | Whether `effect` harms or helps what `slot` holds, Nothing where it names
-- the slot otherwise or not at all. It reads the effect's kind and its
-- direction (a sign, a counter kind, a destination); every effect left out is
-- unclassified, which leaves its targets to the random pick. A move to a hand
-- reads as a bounce: a return from a graveyard targets its caster's own cards
-- alone (Raise Dead). Parun.SearchSpec's table names the card behind each arm.
polarity :: SlotName.SlotName -> Effect.Effect card ability -> Maybe Polarity.Polarity
polarity slot effect =
  let harms named = if named then Just Polarity.Harms else Nothing
      helps named = if named then Just Polarity.Helps else Nothing
      names ref = case ref of
        ObjectRef.InSlot s -> s == slot
        ObjectRef.AllOf refs -> Foldable.any names refs
        _ -> False
      player ref = case ref of
        PlayerRef.InSlot s -> s == slot
        PlayerRef.EachInSlot s -> s == slot
        _ -> False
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
  Modification.SetControllerToSource -> Just Polarity.Harms
  _ -> Nothing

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
