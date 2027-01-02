{-# LANGUAGE Safe #-}

-- Keeping the ability names of two cards apart as they become one object.
module Parun.Engine.NamesApart where

import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Engine.Children as Children
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Exert as Exert
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.WhenSpent as WhenSpent

-- | CR 603.7 / 607.2h: `donor` with each name `base` also uses for a delayed
-- ability or an exert's "when you do" replaced by a fresh one, so each side's
-- abilities go on meaning their own.
-- (data/scenarios/combined-creatures' cr-607-2h-* and the delayed-abilities
-- case)
namesApart :: PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
namesApart base donor =
  let used = namesOf base
      every = Set.union used (namesOf donor)
      fresh name = Maybe.fromMaybe name (Foldable.find (\x -> Set.notMember x every) (fmap (suffixed name) [2 :: Int ..]))
      suffixed name n = AbilityName.MkAbilityName (AbilityName.unwrap name <> Text.pack (" (" <> show n <> ")"))
      renames = Map.fromSet fresh (Set.intersection used (namesOf donor))
   in if Map.null renames then donor else renamed (\name -> Map.findWithDefault name name renames) donor

-- The names `namesApart` keeps apart.
namesOf :: PC.ProjectedCharacteristics -> Set.Set AbilityName.AbilityName
namesOf pc =
  let exerts keyword = case keyword of
        Keyword.Exert exert -> Exert.linked exert
        _ -> Nothing
   in Set.union (Map.keysSet (PC.delayedAbilities pc)) (Set.fromList (Maybe.mapMaybe exerts (Map.keys (PC.keywords pc))))

renamed :: (AbilityName.AbilityName -> AbilityName.AbilityName) -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics
renamed rename pc =
  let keyword x = case x of
        Keyword.Exert exert -> Keyword.Exert exert {Exert.linked = fmap rename (Exert.linked exert)}
        _ -> x
      leaves =
        Children.abilityLeaves
          { Children.abilityModal = Identity.Identity . renamedModal rename,
            Children.abilityTrigger = Identity.Identity . renamedTrigger rename,
            Children.abilityReplacement = Children.replacementEffectChildren Children.replacementLeaves {Children.replacementEffect = Identity.Identity . renamedEffect rename}
          }
      triggered :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
      triggered = Identity.runIdentity . Children.triggeredAbilityChildren leaves
   in pc
        { PC.keywords = Map.mapKeysWith (+) keyword (PC.keywords pc),
          PC.triggeredAbilities = fmap triggered (PC.triggeredAbilities pc),
          PC.delayedAbilities = Map.mapKeys rename (fmap triggered (PC.delayedAbilities pc)),
          PC.activatedAbilities = fmap (Identity.runIdentity . Children.activatedAbilityChildren leaves) (PC.activatedAbilities pc),
          PC.replacementEffects = fmap (Identity.runIdentity . Children.printedReplacementChildren leaves) (PC.replacementEffects pc),
          PC.specialActions = fmap (Identity.runIdentity . Children.specialActionChildren (Identity.Identity . renamedEffect rename)) (PC.specialActions pc)
        }

renamedTrigger :: (AbilityName.AbilityName -> AbilityName.AbilityName) -> TriggerCondition.TriggerCondition -> TriggerCondition.TriggerCondition
renamedTrigger rename condition = case condition of
  TriggerCondition.PermanentActs trigger ->
    let acted = PermanentActsTrigger.acted trigger
     in TriggerCondition.PermanentActs trigger {PermanentActsTrigger.acted = acted {PermanentActed.linked = fmap rename (PermanentActed.linked acted)}}
  _ -> Identity.runIdentity (Children.triggerConditionChildren Children.triggerLeaves {Children.triggerNested = Identity.Identity . renamedTrigger rename} condition)

renamedModal :: (AbilityName.AbilityName -> AbilityName.AbilityName) -> Modal.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Modal.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card)
renamedModal rename = Identity.runIdentity . Children.modalChildren Children.modalLeaves {Children.modalEffect = Identity.Identity . renamedEffect rename}

-- An ability an arm carries names its own, so only the arm's name goes.
renamedEffect :: (AbilityName.AbilityName -> AbilityName.AbilityName) -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
renamedEffect rename effect = case effect of
  Effect.ArmDelayedTrigger arm | Maybe.isNothing (ArmDelayedTrigger.ability arm) -> Effect.ArmDelayedTrigger arm {ArmDelayedTrigger.name = rename (ArmDelayedTrigger.name arm)}
  _ ->
    Identity.runIdentity
      ( Children.effectChildren
          Children.effectLeaves
            { Children.onEffect = Identity.Identity . renamedEffect rename,
              Children.onReplacement = Children.replacementEffectChildren Children.replacementLeaves {Children.replacementEffect = Identity.Identity . renamedEffect rename},
              Children.onManaAddition = \addition -> Identity.Identity addition {ManaAddition.whenSpent = fmap (\spent -> spent {WhenSpent.ability = rename (WhenSpent.ability spent)}) (ManaAddition.whenSpent addition)}
            }
          effect
      )
