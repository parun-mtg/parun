{-# LANGUAGE Safe #-}

-- | CR 609.7a: which of the objects around an ability its text refers to, asked
-- as it goes on the stack. An object bound for an ability that never mentions it
-- would be a source of damage a player could choose
-- (Parun.Engine.Resolve.Common.referredToSources).
module Parun.Engine.Referent where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Map.Strict as Map
import qualified Data.Monoid as Monoid
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Interchangeable.Mentions as Mentions
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

-- | CR 303.4b / 301.5a: does this activated or triggered ability, or a delayed
-- ability it arms, refer to what its source is attached to? Bonesplitter's equip
-- names the Equipment and its target alone (CR 702.6a); Armor of Faith says
-- "enchanted creature". A trigger condition naming it is enough, the ability on
-- the stack having the whole text (CR 603.3): Stab Wound's "enchanted creature's
-- controller". `delayed` is the declarations its arms name. The scenarios
-- cr-609-7a-an-equip-ability-does-not-refer-to-the-creature-it-would-leave,
-- cr-609-7a-a-delayed-trigger-does-not-refer-to-the-creature-its-equipment-was-on
-- and cr-609-7a-an-aura-s-trigger-refers-to-the-departed-creature-it-enchanted
-- prove it.
hostReferredTo :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> Either (ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> Bool
hostReferredTo delayed = Monoid.getAny . either (activatedAnswer Mentions.refersToHost delayed) (triggeredAnswer Mentions.refersToHost delayed)

-- | CR 603.3 / 609.7a: which of the targets of the spell it triggered on this
-- triggered ability, its condition included, or a delayed ability it arms,
-- refers to: Nothing for them all, else those one of the filters matches.
-- Guttersnipe never mentions a target and Akroan Skyguard names itself alone;
-- Forum Necroscribe says "that targets a creature", Spinerock Tyrant "a single
-- target" and Orvar, the All-Form "one of those permanents". `delayed` is the
-- declarations its arms name. The scenarios
-- cr-609-7a-a-cast-trigger-refers-to-the-spells-targets-only-if-its-text-does
-- prove it; a condition alone is enough by
-- docs/decisions/whether-a-cast-trigger-refers-to-the-targets-its-condition-names.md.
--
-- "A spell that targets a creature" describes the creatures alone, and a slot
-- read beside it, Storm, Windrider's "those creatures", refers back to them. The
-- scenarios
-- cr-609-7a-a-cast-trigger-refers-to-only-the-targets-its-condition-describes
-- prove it.
--
-- Not implemented: telling the targets an effect describes from the spell's
-- others, so Orvar refers to them all (#15797).
spellTargetsReferredTo :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Maybe [Filter.Filter Keyword.Keyword]
spellTargetsReferredTo delayed ability =
  let (described, condition) = targetsDescribed (TriggeredAbility.condition ability)
      asking
        | Foldable.null described = Mentions.refersToSpellTargets
        | otherwise = Mentions.refersToSpellTargets {Mentions.slotRead = const mempty}
      answer = triggeredAnswer asking delayed ability {TriggeredAbility.condition = condition}
   in if Monoid.getAny answer then Nothing else Just described

-- The filters a condition describes targets by (Filter.TargetsMatching), and the
-- condition without them.
targetsDescribed :: TriggerCondition.TriggerCondition -> ([Filter.Filter Keyword.Keyword], TriggerCondition.TriggerCondition)
targetsDescribed =
  let taken criterion = case criterion of
        Filter.TargetsMatching described -> ([described], Filter.And [])
        _ -> Children.filterChildren (Children.descending taken) criterion
   in Children.triggerConditionChildren Children.triggerLeaves {Children.triggerFilter = taken, Children.triggerNested = targetsDescribed}

-- | CR 201.5a: the object that granted this activated or triggered ability,
-- where the ability or a delayed ability it arms refers to it. Compulsory
-- Rest's "{2}, Sacrifice this creature: You gain 2 life" names no Aura;
-- Archery Training's and Trusty Boomerang's name theirs. The scenarios
-- cr-609-7a-a-granted-ability-does-not-refer-to-the-aura-that-granted-it and
-- cr-609-7a-a-granted-trigger-does-not-refer-to-the-aura-that-granted-it prove
-- it.
granterReferredTo :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> Either (ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> Maybe ObjectId.ObjectId
granterReferredTo delayed ability =
  let asked granter = either (activatedAnswer (Mentions.refersToGranter granter) delayed) (triggeredAnswer (Mentions.refersToGranter granter) delayed) ability
   in Monad.mfilter (Monoid.getAny . asked) (Binding.firstGranter (either ActivatedAbility.name TriggeredAbility.name ability))

-- | CR 603.7c / 609.7a: does the delayed ability `armed`, which `arm` creates,
-- or one it arms in turn, refer to what `slot` holds? The arm's own words count,
-- how long it waits among them, and so does naming the host by the attachment
-- (hostReferredTo). `delayed` is the declarations its arms name. The scenario
-- cr-609-7a-a-waiting-delayed-trigger-refers-to-the-attacker-only-if-it-names-it
-- proves it.
slotReferredTo :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> ArmDelayedTrigger.ArmDelayedTrigger (GrantedAbility.GrantedAbility Card.Card) -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> SlotName.SlotName -> Bool
slotReferredTo delayed arm armed slot =
  let asking = if slot == Binding.attachedHost then Mentions.refersToHost else Mentions.refersToSlot slot
   in Monoid.getAny (Mentions.effectNames asking (const mempty) (const mempty) (Effect.ArmDelayedTrigger arm) <> triggeredAnswer asking delayed armed)

-- An activated ability's own text, and the delayed abilities it arms. Not an
-- ability or a card it quotes, whose words are another object's.
activatedAnswer :: Mentions.Asking Monoid.Any -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Monoid.Any
activatedAnswer asking delayed ability =
  Mentions.activatedAbilityNames asking (const mempty) (const mempty) ability
    <> armedAnswer asking delayed Set.empty (ActivatedAbility.name ability) (ActivatedAbility.modal ability)

-- activatedAnswer over a triggered ability.
triggeredAnswer :: Mentions.Asking Monoid.Any -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Monoid.Any
triggeredAnswer asking delayed ability =
  Mentions.triggeredAbilityNames asking (const mempty) (const mempty) ability
    <> armedAnswer asking delayed Set.empty (TriggeredAbility.name ability) (TriggeredAbility.modal ability)

-- CR 603.7c: what the delayed abilities a payload arms answer, those they arm in
-- turn included, since each captures the bindings of the ability arming it. A
-- name `reader` cannot resolve among `delayed` answers yes, the reference being
-- untold; one in `seen` is an ability that arms itself again.
armedAnswer :: Mentions.Asking Monoid.Any -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> Set.Set AbilityName.AbilityName -> Maybe AbilityName.AbilityName -> Modal.Type.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Monoid.Any
armedAnswer asking delayed seen reader modal =
  let answer arm
        | Set.member (ArmDelayedTrigger.name arm) seen = mempty
        | otherwise = case Foldable.asum [Game.carriedDelayedAbility arm, Map.lookup (ArmDelayedTrigger.name arm) (Binding.delayedAsRead reader delayed)] of
            Nothing -> Monoid.Any True
            Just armed ->
              Mentions.triggeredAbilityNames asking (const mempty) (const mempty) armed
                <> armedAnswer asking delayed (Set.insert (ArmDelayedTrigger.name arm) seen) (TriggeredAbility.name armed) (TriggeredAbility.modal armed)
   in foldMap (foldMap answer . armsOf) (Modal.allEffects modal)

-- Every arming instruction in an effect, however deep.
armsOf :: Effect.Effect card ability -> [ArmDelayedTrigger.ArmDelayedTrigger ability]
armsOf effect = case effect of
  Effect.ArmDelayedTrigger arm -> [arm]
  _ -> Const.getConst (Children.effectChildren Children.effectLeaves {Children.onEffect = Const.Const . armsOf} effect)
