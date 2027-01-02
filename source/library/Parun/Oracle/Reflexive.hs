{-# LANGUAGE Safe #-}

-- Delayed triggered abilities (CR 603.7), the reflexive "when you do, ..." (CR
-- 603.12) among them, as the text holds them: inside the instruction that
-- creates them, where a face keeps them by name in Face.delayedAbilities.
module Parun.Oracle.Reflexive where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Functor as Functor
import qualified Data.Functor.Identity as Identity
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CreateEmblem as CreateEmblem
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Exert as Exert
import qualified Parun.Types.Face as Face
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeListing as ModeListing
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.WhenSpent as WhenSpent

type Ability = GrantedAbility.GrantedAbility Card.Card

type Payload = Modal.Modal Card.Card Ability

type Triggered = TriggeredAbility.TriggeredAbility Card.Card Ability

type Named = Map.Map AbilityName.AbilityName Triggered

-- | From when and for how long an ability watches, and for what (CR 603.7).
type Moment = ((Onset.Onset, Maybe Duration.Duration), TriggerCondition.TriggerCondition)

type Arm = ArmDelayedTrigger.ArmDelayedTrigger Ability

-- | The name of a reflexive ability held inside its instruction, which means
-- nothing.
held :: AbilityName.AbilityName
held = AbilityName.MkAbilityName (Text.pack "when you do")

-- | The name of any other delayed ability held inside its instruction.
postponed :: AbilityName.AbilityName
postponed = AbilityName.MkAbilityName (Text.pack "later")

-- | The name of an ability that spending mana triggers (CR 106.6), held in an
-- instruction before the one adding the mana.
spent :: AbilityName.AbilityName
spent = AbilityName.MkAbilityName (Text.pack "when spent")

-- | An addition of mana that names 'spent', and what holds the ability.
spending :: ManaAddition.ManaAddition -> Payload -> [Effect.Effect Card.Card Ability]
spending a m = [Effect.ArmDelayedTrigger (holding spent) {ArmDelayedTrigger.ability = Just (GrantedAbility.Triggered (triggered m))}, Effect.AddMana a]

-- | The payload 'spending' was given, if it wrote these.
unspent :: [Effect.Effect Card.Card Ability] -> Maybe Payload
unspent es = case es of
  [Effect.ArmDelayedTrigger a, Effect.AddMana b]
    | Just (GrantedAbility.Triggered t) <- ArmDelayedTrigger.ability a, es == spending b (TriggeredAbility.modal t) -> Just (TriggeredAbility.modal t)
  _ -> Nothing

-- | The name an ability held inside its instruction goes by.
heldName :: Triggered -> AbilityName.AbilityName
heldName t = if TriggeredAbility.condition t == TriggerCondition.Reflexive then held else postponed

-- | 'held', numbered past the names taken.
fresh :: Set.Set AbilityName.AbilityName -> AbilityName.AbilityName
fresh = freshly held

-- | A name, numbered past the names taken.
freshly :: AbilityName.AbilityName -> Set.Set AbilityName.AbilityName -> AbilityName.AbilityName
freshly name taken =
  let numbered n = AbilityName.MkAbilityName (AbilityName.unwrap name <> Text.pack (' ' : show n))
   in Maybe.fromMaybe name (Foldable.find (\n -> Set.notMember n taken) (name : fmap numbered [2 :: Integer ..]))

-- | The instruction creating a reflexive ability with this payload.
arm :: Payload -> Effect.Effect Card.Card Ability
arm m =
  Effect.ArmDelayedTrigger (holding held) {ArmDelayedTrigger.ability = Just (GrantedAbility.Triggered (triggered m))}

-- | The instruction creating an ability that triggers at a later moment (CR
-- 603.7a), with the condition checked with its event, if any (CR 603.4).
delay :: Moment -> Maybe Condition.Condition -> Payload -> Effect.Effect Card.Card Ability
delay ((onset, duration), condition) gate m =
  Effect.ArmDelayedTrigger (holding postponed) {ArmDelayedTrigger.onset = onset, ArmDelayedTrigger.duration = duration, ArmDelayedTrigger.ability = Just (GrantedAbility.Triggered (triggered m) {TriggeredAbility.condition = condition, TriggeredAbility.intervening = gate})}

-- | What 'delay' was given, if it created the instruction and with no condition.
delayed :: Effect.Effect Card.Card Ability -> Maybe (Moment, Payload)
delayed e = case deferred e of
  Just (when_, Nothing, m) -> Just (when_, m)
  _ -> Nothing

-- | What 'delay' was given, if it created the instruction.
deferred :: Effect.Effect Card.Card Ability -> Maybe (Moment, Maybe Condition.Condition, Payload)
deferred e = case e of
  Effect.ArmDelayedTrigger a
    | Just (GrantedAbility.Triggered t) <- ArmDelayedTrigger.ability a,
      TriggeredAbility.condition t /= TriggerCondition.Reflexive,
      let (when_, gate, m) = (((ArmDelayedTrigger.onset a, ArmDelayedTrigger.duration a), TriggeredAbility.condition t), TriggeredAbility.intervening t, TriggeredAbility.modal t),
      e == delay when_ gate m ->
        Just (when_, gate, m)
  _ -> Nothing

holding :: AbilityName.AbilityName -> Arm
holding name =
  ArmDelayedTrigger.MkArmDelayedTrigger
    { ArmDelayedTrigger.name = name,
      ArmDelayedTrigger.onset = Onset.Immediately,
      ArmDelayedTrigger.duration = Nothing,
      ArmDelayedTrigger.ability = Nothing,
      ArmDelayedTrigger.boon = Nothing
    }

triggered :: Payload -> Triggered
triggered m =
  TriggeredAbility.MkTriggeredAbility
    { TriggeredAbility.condition = TriggerCondition.Reflexive,
      TriggeredAbility.modal = m,
      TriggeredAbility.intervening = Nothing,
      TriggeredAbility.checked = InterveningCheck.OnTriggerAndResolution,
      TriggeredAbility.name = Nothing,
      TriggeredAbility.limit = TriggerLimit.Unlimited,
      TriggeredAbility.functionsFrom = Set.empty,
      TriggeredAbility.keyword = Nothing,
      TriggeredAbility.fixed = []
    }

-- | The payload of the reflexive ability an instruction holds, if it is one
-- 'arm' creates.
payload :: Effect.Effect Card.Card Ability -> Maybe Payload
payload e = case e of
  Effect.ArmDelayedTrigger a | Just (GrantedAbility.Triggered t) <- ArmDelayedTrigger.ability a, e == arm (TriggeredAbility.modal t) -> Just (TriggeredAbility.modal t)
  _ -> Nothing

-- | Each instruction of the clauses that arms a delayed trigger.
arms :: (Applicative f) => (Arm -> f Arm) -> Payload -> f Payload
arms f m =
  let effect e = case e of
        Effect.ArmDelayedTrigger a -> fmap Effect.ArmDelayedTrigger (f a)
        _ -> pure e
   in effects effect m

-- | Each instruction of the clauses.
effects :: (Applicative f) => (Effect.Effect Card.Card Ability -> f (Effect.Effect Card.Card Ability)) -> Payload -> f Payload
effects effect = rewriting (fmap Seq.singleton . effect)

-- | Each instruction of the clauses, those done over for each of several among
-- them, as any number of them.
rewriting :: (Applicative f) => (Effect.Effect Card.Card Ability -> f (Seq.Seq (Effect.Effect Card.Card Ability))) -> Payload -> f Payload
rewriting effect m =
  let clause c = fmap (\es -> c {Clause.effects = es}) (each (Clause.effects c))
      each = fmap Monad.join . Traversable.traverse one
      one e = case e of
        Effect.ForEach x -> fmap (\es -> Seq.singleton (Effect.ForEach x {ForEach.body = es})) (each (ForEach.body x))
        Effect.ForEachNumber x -> fmap (\es -> Seq.singleton (Effect.ForEachNumber x {ForEachNumber.body = es})) (each (ForEachNumber.body x))
        _ -> effect e
      mode x = fmap (\cs -> x {Mode.clauses = cs}) (Traversable.traverse clause (Mode.clauses x))
   in fmap (\ms -> m {Modal.modes = ms}) (Traversable.traverse mode (Modal.modes m))

-- | What taking an action does, as a payload.
taking :: [Effect.Effect Card.Card Ability] -> Payload
taking es =
  Modal.MkModal
    { Modal.modes = Seq.singleton Mode.MkMode {Mode.clauses = Seq.singleton Clause.MkClause {Clause.optionality = Optionality.Mandatory, Clause.condition = Nothing, Clause.payGate = Nothing, Clause.orElse = Nothing, Clause.ifTaken = Nothing, Clause.simultaneous = False, Clause.effects = Seq.fromList es}, Mode.targetSlots = Map.empty},
      Modal.selection = ModeSelection.ChooseExactly 1,
      Modal.memory = ModeMemory.NoMemory,
      Modal.listing = ModeListing.Bulleted,
      Modal.shared = Seq.empty
    }

-- | The instructions of a payload, in order.
instructions :: Payload -> [Effect.Effect Card.Card Ability]
instructions = Foldable.concatMap (Foldable.toList . Mode.allEffects) . Modal.modes

-- | A payload with each delayed ability it creates by name held inside it, and
-- the names.
inlined :: Named -> Payload -> (Payload, Set.Set AbilityName.AbilityName)
inlined named m =
  let within without t a = do
        let (inner, names) = inlined without (TriggeredAbility.modal t)
        State.modify' (Set.union names)
        pure a {ArmDelayedTrigger.name = heldName t, ArmDelayedTrigger.ability = Just (GrantedAbility.Triggered t {TriggeredAbility.modal = inner})}
      one a = case (ArmDelayedTrigger.ability a, Map.lookup (ArmDelayedTrigger.name a) named) of
        (Just (GrantedAbility.Triggered t), _) -> within named t a
        (Nothing, Just t) -> do
          State.modify' (Set.insert (ArmDelayedTrigger.name a))
          -- No ability creates itself, whatever a file says.
          within (Map.delete (ArmDelayedTrigger.name a) named) t a
        _ -> pure a
      each e = case e of
        Effect.ArmDelayedTrigger a -> fmap (Seq.singleton . Effect.ArmDelayedTrigger) (one a)
        Effect.AddMana a
          | Just w <- ManaAddition.whenSpent a,
            Just t <- Map.lookup (WhenSpent.ability w) named -> do
              let (inner, names) = inlined (Map.delete (WhenSpent.ability w) named) (TriggeredAbility.modal t)
              State.modify' (Set.insert (WhenSpent.ability w) . Set.union names)
              pure (Seq.fromList [Effect.ArmDelayedTrigger (holding spent) {ArmDelayedTrigger.ability = Just (GrantedAbility.Triggered t {TriggeredAbility.modal = inner})}, Effect.AddMana a {ManaAddition.whenSpent = Just w {WhenSpent.ability = spent}}])
        _ -> pure (Seq.singleton e)
      -- An emblem's abilities name their own.
      emblem e = case e of
        Effect.CreateEmblem c -> Effect.CreateEmblem c {CreateEmblem.card = (CreateEmblem.card c) {Card.faces = fmap inlinedFace (Card.faces (CreateEmblem.card c))}}
        _ -> e
   in State.runState (rewriting each (Identity.runIdentity (effects (Identity.Identity . emblem) m))) Set.empty

-- | A payload with each delayed ability held inside it moved to the face's
-- abilities by name.
outlined :: Named -> Payload -> (Payload, Named)
outlined named m =
  let declare name t = do
        inner <- rewriting each (TriggeredAbility.modal t)
        (_, taken) <- State.get
        let unused = freshly name (Map.keysSet taken)
        State.put (unused, Map.insert unused t {TriggeredAbility.modal = inner} taken)
        pure unused
      -- The name declared last is that of the ability the mana after it triggers.
      each e = case e of
        Effect.ArmDelayedTrigger a | Just (GrantedAbility.Triggered t) <- ArmDelayedTrigger.ability a -> held_ e a t
        Effect.AddMana a
          | Just w <- ManaAddition.whenSpent a,
            WhenSpent.ability w == spent -> do
              (name, _) <- State.get
              pure (Seq.singleton (Effect.AddMana a {ManaAddition.whenSpent = Just w {WhenSpent.ability = name}}))
        _ -> pure (Seq.singleton e)
      held_ e a t
        | ArmDelayedTrigger.name a == spent = declare spent t Functor.$> Seq.empty
        | ArmDelayedTrigger.name a == heldName t = do
            name <- declare (heldName t) t
            pure (Seq.singleton (Effect.ArmDelayedTrigger a {ArmDelayedTrigger.name = name, ArmDelayedTrigger.ability = Nothing}))
        | otherwise = pure (Seq.singleton e)
   in fmap snd (State.runState (rewriting each m) (spent, named))

-- | A trigger's condition with the exert paragraph it is linked to, if any,
-- renamed (CR 607.2h).
relinked :: (AbilityName.AbilityName -> AbilityName.AbilityName) -> TriggerCondition.TriggerCondition -> TriggerCondition.TriggerCondition
relinked f c = case c of
  TriggerCondition.PermanentActs watched ->
    let acted = PermanentActsTrigger.acted watched
     in TriggerCondition.PermanentActs watched {PermanentActsTrigger.acted = acted {PermanentActed.linked = fmap f (PermanentActed.linked acted)}}
  _ -> c

-- | A face with each delayed ability it names held inside what creates it, and
-- each exert paragraph's name dropped, as its text has them.
inlinedFace :: Face.Face Card.Card -> Face.Face Card.Card
inlinedFace face =
  let within = inlined (Face.delayedAbilities face)
      (spell, spelled) = within (Face.spell face)
      each get set = foldMap (\a -> let (m, names) = within (get a) in ([set m a], names))
      (activated, activating) = each ActivatedAbility.modal (\m a -> a {ActivatedAbility.modal = m}) (Face.activatedAbilities face)
      (triggers, triggering) = each TriggeredAbility.modal (\m t -> t {TriggeredAbility.modal = m, TriggeredAbility.condition = relinked (const held) (TriggeredAbility.condition t)}) (Face.triggeredAbilities face)
      (actions, acting) = each (taking . HandAction.effects) (\m h -> h {HandAction.effects = instructions m}) (Face.openingHandActions face)
      unlinked keyword = case keyword of
        Keyword.Exert exert -> Keyword.Exert exert {Exert.linked = Nothing}
        _ -> keyword
   in face
        { Face.keywords = Map.mapKeysWith (+) unlinked (Face.keywords face),
          Face.spell = spell,
          Face.activatedAbilities = activated,
          Face.triggeredAbilities = triggers,
          Face.openingHandActions = actions,
          Face.delayedAbilities = Map.withoutKeys (Face.delayedAbilities face) (Set.unions [spelled, activating, triggering, acting])
        }
