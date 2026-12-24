{-# LANGUAGE Safe #-}

-- Reflexive triggered abilities (CR 603.12), "when you do, ...", as the text
-- holds them: inside the instruction that creates them, where a face keeps them
-- by name in Face.delayedAbilities.
module Parun.Oracle.Reflexive where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Exert as Exert
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

type Ability = GrantedAbility.GrantedAbility Card.Card

type Payload = Modal.Modal Card.Card Ability

type Triggered = TriggeredAbility.TriggeredAbility Card.Card Ability

type Named = Map.Map AbilityName.AbilityName Triggered

type Arm = ArmDelayedTrigger.ArmDelayedTrigger Ability

-- | The name of a reflexive ability held inside its instruction, which means
-- nothing.
held :: AbilityName.AbilityName
held = AbilityName.MkAbilityName (Text.pack "when you do")

-- | 'held', numbered past the names taken.
fresh :: Set.Set AbilityName.AbilityName -> AbilityName.AbilityName
fresh taken =
  let numbered n = AbilityName.MkAbilityName (AbilityName.unwrap held <> Text.pack (' ' : show n))
   in Maybe.fromMaybe held (Foldable.find (\n -> Set.notMember n taken) (held : fmap numbered [2 :: Integer ..]))

-- | The instruction creating a reflexive ability with this payload.
arm :: Payload -> Effect.Effect Card.Card Ability
arm m =
  Effect.ArmDelayedTrigger (holding held) {ArmDelayedTrigger.ability = Just (GrantedAbility.Triggered (triggered m))}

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
      clause c = fmap (\es -> c {Clause.effects = es}) (Traversable.traverse effect (Clause.effects c))
      mode x = fmap (\cs -> x {Mode.clauses = cs}) (Traversable.traverse clause (Mode.clauses x))
   in fmap (\ms -> m {Modal.modes = ms}) (Traversable.traverse mode (Modal.modes m))

-- | A payload with each reflexive ability it creates by name held inside it, and
-- the names.
inlined :: Named -> Payload -> (Payload, Set.Set AbilityName.AbilityName)
inlined named m =
  let one a = case Map.lookup (ArmDelayedTrigger.name a) named of
        Just t
          | TriggeredAbility.condition t == TriggerCondition.Reflexive,
            a == holding (ArmDelayedTrigger.name a) -> do
              -- No ability creates itself, whatever a file says.
              let (inner, names) = inlined (Map.delete (ArmDelayedTrigger.name a) named) (TriggeredAbility.modal t)
              State.modify' (Set.insert (ArmDelayedTrigger.name a) . Set.union names)
              pure a {ArmDelayedTrigger.name = held, ArmDelayedTrigger.ability = Just (GrantedAbility.Triggered t {TriggeredAbility.modal = inner})}
        _ -> pure a
   in State.runState (arms one m) Set.empty

-- | A payload with each reflexive ability held inside it moved to the face's
-- abilities by name.
outlined :: Named -> Payload -> (Payload, Named)
outlined named m =
  let one a = case ArmDelayedTrigger.ability a of
        Just (GrantedAbility.Triggered t)
          | ArmDelayedTrigger.name a == held,
            TriggeredAbility.condition t == TriggerCondition.Reflexive -> do
              inner <- arms one (TriggeredAbility.modal t)
              taken <- State.get
              let name = fresh (Map.keysSet taken)
              State.put (Map.insert name t {TriggeredAbility.modal = inner} taken)
              pure (holding name)
        _ -> pure a
   in State.runState (arms one m) named

-- | A trigger's condition with the exert paragraph it is linked to, if any,
-- renamed (CR 607.2h).
relinked :: (AbilityName.AbilityName -> AbilityName.AbilityName) -> TriggerCondition.TriggerCondition -> TriggerCondition.TriggerCondition
relinked f c = case c of
  TriggerCondition.PermanentActs watched ->
    let acted = PermanentActsTrigger.acted watched
     in TriggerCondition.PermanentActs watched {PermanentActsTrigger.acted = acted {PermanentActed.linked = fmap f (PermanentActed.linked acted)}}
  _ -> c

-- | A face with each reflexive ability it names held inside what creates it, and
-- each exert paragraph's name dropped, as its text has them.
inlinedFace :: Face.Face Card.Card -> Face.Face Card.Card
inlinedFace face =
  let within = inlined (Face.delayedAbilities face)
      (spell, spelled) = within (Face.spell face)
      each get set = foldMap (\a -> let (m, names) = within (get a) in ([set m a], names))
      (activated, activating) = each ActivatedAbility.modal (\m a -> a {ActivatedAbility.modal = m}) (Face.activatedAbilities face)
      (triggers, triggering) = each TriggeredAbility.modal (\m t -> t {TriggeredAbility.modal = m, TriggeredAbility.condition = relinked (const held) (TriggeredAbility.condition t)}) (Face.triggeredAbilities face)
      unlinked keyword = case keyword of
        Keyword.Exert exert -> Keyword.Exert exert {Exert.linked = Nothing}
        _ -> keyword
   in face
        { Face.keywords = Map.mapKeysWith (+) unlinked (Face.keywords face),
          Face.spell = spell,
          Face.activatedAbilities = activated,
          Face.triggeredAbilities = triggers,
          Face.delayedAbilities = Map.withoutKeys (Face.delayedAbilities face) (Set.unions [spelled, activating, triggering])
        }
