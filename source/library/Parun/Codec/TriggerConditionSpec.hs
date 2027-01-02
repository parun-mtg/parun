{-# LANGUAGE Safe #-}

module Parun.Codec.TriggerConditionSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TriggerCondition as TriggerCondition
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityAddsMana as AbilityAddsMana
import qualified Parun.Types.AbilityWatch as AbilityWatch
import qualified Parun.Types.ActedCards as ActedCards
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.AttachDirection as AttachDirection
import qualified Parun.Types.AttachmentEnd as AttachmentEnd
import qualified Parun.Types.AttachmentTrigger as AttachmentTrigger
import qualified Parun.Types.AttackCompany as AttackCompany
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackerTarget as AttackerTarget
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.BecomesTargetedTrigger as BecomesTargetedTrigger
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.ChapterMoment as ChapterMoment
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.CoinFlipTrigger as CoinFlipTrigger
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControlDirection as ControlDirection
import qualified Parun.Types.ControlSubject as ControlSubject
import qualified Parun.Types.ControlTrigger as ControlTrigger
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Copies as Copies
import qualified Parun.Types.CostAnsweredTrigger as CostAnsweredTrigger
import qualified Parun.Types.CounterGrouping as CounterGrouping
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.CounteredKind as CounteredKind
import qualified Parun.Types.CounteringTrigger as CounteringTrigger
import qualified Parun.Types.CrewRole as CrewRole
import qualified Parun.Types.CrewerTrigger as CrewerTrigger
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.ExploitTrigger as ExploitTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FlipOutcome as FlipOutcome
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.MillTrigger as MillTrigger
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermanentBecomesDesignated as PermanentBecomesDesignated
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.PermanentsDealDamageToPlayer as PermanentsDealDamageToPlayer
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlacesSticker as PlacesSticker
import qualified Parun.Types.PlanarDieFace as PlanarDieFace
import qualified Parun.Types.PlanarDieTrigger as PlanarDieTrigger
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerDrawsNthCard as PlayerDrawsNthCard
import qualified Parun.Types.PlayerExpends as PlayerExpends
import qualified Parun.Types.PlayerIsDealtDamage as PlayerIsDealtDamage
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlaysLand as PlaysLand
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RevealedThisWay as RevealedThisWay
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RolledNumber as RolledNumber
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StateTrigger as StateTrigger
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TappedForManaTrigger as TappedForManaTrigger
import qualified Parun.Types.TappedPermanent as TappedPermanent
import qualified Parun.Types.TargetedSubject as TargetedSubject
import qualified Parun.Types.TrackerPlace as TrackerPlace
import qualified Parun.Types.TrackerTrigger as TrackerTrigger
import qualified Parun.Types.TransformTrigger as TransformTrigger
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnedFaceUpTrigger as TurnedFaceUpTrigger
import qualified Parun.Types.WatchedAbility as WatchedAbility
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone

-- | At least one case per TriggerCondition constructor. RoomFullyUnlocked gets
-- two, one per PlayerRelation, since CR 109.5's "you" against "an opponent" is
-- the whole of that payload.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TriggerCondition" $ do
  -- CR 603.6a; Parun.Codec.EntersTriggerSpec has the fields.
  Spec.it s "Enters" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.Enters EntersTrigger.defaultValue)
      " {\"type\":\"Enters\",\"value\":{}} "
  -- CR 603.2b.
  Spec.it s "StepBegins round-trips" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Ending EndingStep.EndStep) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))))
      " {\"type\":\"StepBegins\",\"value\":{\"phase\":{\"type\":\"Ending\",\"value\":\"EndStep\"},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}}}} "
  -- CR 603.8: a STATE trigger, carrying its Condition.
  Spec.it s "StateIs round-trips" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.StateIs (StateTrigger.ofSelf (Condition.Compares (Compares.MkCompares (Quantity.Literal 0) Comparison.Exactly (Quantity.Literal 0)))))
      " {\"type\":\"StateIs\",\"value\":{\"condition\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"Literal\",\"value\":0},\"comparison\":\"Exactly\",\"threshold\":{\"type\":\"Literal\",\"value\":0}}}}} "
  -- And a bystander subject, which writes its key.
  Spec.it s "StateIs with a Matching subject round-trips" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.StateIs (StateTrigger.MkStateTrigger (ActingPermanent.Matching (Filter.HasCardType CardType.Creature)) (Condition.All [])))
      " {\"type\":\"StateIs\",\"value\":{\"subject\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"condition\":{\"type\":\"All\",\"value\":[]}}} "
  -- CR 603.2 / 120.1: the damage trigger, its record's own spec covering the
  -- fields (Parun.Codec.DamageTriggerSpec).
  Spec.it s "DealsDamage" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger ActingPermanent.Self (Just DamageKind.Combat) (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.Opponent))) Comparison.AtLeast 0 False TriggerFrequency.EveryTime Batching.EachOccurrence False False))
      " {\"type\":\"DealsDamage\",\"value\":{\"actor\":{\"type\":\"Self\"},\"kind\":\"Combat\",\"recipients\":[{\"type\":\"Player\",\"value\":{\"type\":\"Relative\",\"value\":\"Opponent\"}}]}} "
  -- CR 120.3: the same history read the other way round -- the permanent was
  -- DEALT damage.
  Spec.it s "IsDealtDamage round-trips both actors and a kind" $ do
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage ActingPermanent.Self Nothing Nothing) Batching.OneOrMore False False 0 TriggerFrequency.EveryTime))
      " {\"type\":\"IsDealtDamage\",\"value\":{\"dealt\":{\"recipient\":{\"type\":\"Self\"}}}} "
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage (ActingPermanent.Matching (Filter.HasCardType CardType.Creature)) Nothing Nothing) Batching.OneOrMore False False 0 TriggerFrequency.EveryTime))
      " {\"type\":\"IsDealtDamage\",\"value\":{\"dealt\":{\"recipient\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}}}} "
    -- Wall of Essence's "is dealt combat damage".
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage ActingPermanent.Self (Just DamageKind.Combat) Nothing) Batching.OneOrMore False False 0 TriggerFrequency.EveryTime))
      " {\"type\":\"IsDealtDamage\",\"value\":{\"dealt\":{\"recipient\":{\"type\":\"Self\"},\"kind\":\"Combat\"}}} "
  -- Lich's any damage, and Chandra's Spitfire's noncombat damage to an
  -- opponent.
  Spec.it s "PlayerIsDealtDamage round-trips both kinds" $ do
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerIsDealtDamage (PlayerIsDealtDamage.watching (DealtDamage.MkDealtDamage (PlayerScope.Related PlayerRelation.You) Nothing Nothing)))
      " {\"type\":\"PlayerIsDealtDamage\",\"value\":{\"dealt\":{\"recipient\":{\"type\":\"You\"}}}} "
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerIsDealtDamage (PlayerIsDealtDamage.watching (DealtDamage.MkDealtDamage (PlayerScope.Related PlayerRelation.Opponent) (Just DamageKind.Noncombat) Nothing)))
      " {\"type\":\"PlayerIsDealtDamage\",\"value\":{\"dealt\":{\"recipient\":{\"type\":\"Opponent\"},\"kind\":\"Noncombat\"}}} "
  -- CR 603.2c's batch reading of DealsDamage's damage to a player, so a
  -- separate tag is the only thing that keeps Pia Nalaar's once-per-step card and
  -- Tovolar's once-per-damager card apart on the wire.
  Spec.it s "PermanentsDealDamageToPlayer round-trips with its Filter, kind and recipient" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PermanentsDealDamageToPlayer (PermanentsDealDamageToPlayer.MkPermanentsDealDamageToPlayer (Filter.And [Filter.HasCardType CardType.Artifact, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]) (Just DamageKind.Combat) PlayerRelation.AnyPlayer False False False Nothing))
      " {\"type\":\"PermanentsDealDamageToPlayer\",\"value\":{\"filter\":{\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Artifact\"},{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}]},\"kind\":\"Combat\",\"recipient\":\"AnyPlayer\"}} "
  -- CR 726.2: a creature dealt combat damage to the monarch.
  Spec.it s "CreatureDealtCombatDamageToMonarch" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.CreatureDealtCombatDamageToMonarch Crown.HeadChef)
      " {\"type\":\"CreatureDealtCombatDamageToMonarch\",\"value\":\"HeadChef\"} "
  -- CR 727.2: one or more creatures dealt combat damage to the player who has the
  -- initiative, and a player took the initiative.
  Spec.it s "CreaturesDealtCombatDamageToInitiative" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      TriggerCondition.CreaturesDealtCombatDamageToInitiative
      " {\"type\":\"CreaturesDealtCombatDamageToInitiative\"} "
  Spec.it s "PlayerTookInitiative" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      TriggerCondition.PlayerTookInitiative
      " {\"type\":\"PlayerTookInitiative\"} "
  -- CR 702.29c's "when you cycle this card"; the payload's own cases are
  -- Parun.Codec.DiscardTriggerSpec's.
  Spec.it s "Discards" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self DiscardWay.Cycled Batching.EachOccurrence TriggerFrequency.EveryTime))
      " {\"type\":\"Discards\",\"value\":{\"subject\":{\"type\":\"Self\"},\"way\":\"Cycled\"}} "
  -- Glowing One's "whenever a player mills a nonland card"; the payload's own
  -- cases are Parun.Codec.MillTriggerSpec's.
  Spec.it s "Mills" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.Mills (MillTrigger.MkMillTrigger (Just PlayerRelation.AnyPlayer) (Filter.Not (Filter.HasCardType CardType.Land)) Batching.EachOccurrence))
      " {\"type\":\"Mills\",\"value\":{\"player\":\"AnyPlayer\",\"filter\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}}} "
  -- CR 702.94a's linked half.
  Spec.it s "SelfRevealedForMiracle" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      TriggerCondition.SelfRevealedForMiracle
      " {\"type\":\"SelfRevealedForMiracle\"} "
  -- CR 607.2h's linked half: Rowen's.
  Spec.it s "RevealedThisWay" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.RevealedThisWay (RevealedThisWay.MkRevealedThisWay (Filter.HasCardType CardType.Land) Nothing))
      " {\"type\":\"RevealedThisWay\",\"value\":{\"card\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
  -- CR 121.1's Nth draw of a turn. The relation and the ordinal are both content,
  -- and the ordinal is not 1, so a codec dropping it would fail rather than
  -- round-trip the default.
  Spec.it s "PlayerDrawsNthCard" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerDrawsNthCard (PlayerDrawsNthCard.MkPlayerDrawsNthCard (PlayerScope.Related PlayerRelation.You) (Just 2) Nothing False Nothing Nothing))
      " {\"type\":\"PlayerDrawsNthCard\",\"value\":{\"player\":{\"type\":\"You\"},\"nth\":2}} "
  -- CR 508.3a: the source's own "whenever this creature attacks", whose
  -- fields all default. Parun.Codec.AttackTriggerSpec has the other arms.
  Spec.it s "Attacks" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.Attacks (AttackTrigger.Attacker (AttackerTrigger.MkAttackerTrigger Filter.IsSource AttackerTarget.AnyTarget AttackCompany.AnyCompany TriggerFrequency.EveryTime Nothing)))
      " {\"type\":\"Attacks\",\"value\":{\"type\":\"Attacker\",\"value\":{}}} "
  -- CR 509.3e read by a bystander: Seifer, Balamb Rival's "a creature attacking
  -- one of your opponents becomes blocked by two or more creatures".
  Spec.it s "Blocks" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker (Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.Opponent)) (BlockCount.AtLeast 2 (Filter.And [])) PairwiseFrame.Source Batching.EachOccurrence Nothing))
      " {\"type\":\"Blocks\",\"value\":{\"role\":\"Attacker\",\"creature\":{\"type\":\"IsAttackingPlayer\",\"value\":{\"type\":\"Opponent\"}},\"count\":{\"type\":\"AtLeast\",\"value\":{\"floor\":2}}}} "
  Spec.it s "Leaves" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.Leaves LeavesTrigger.defaultValue)
      " {\"type\":\"Leaves\",\"value\":{}} "
  Spec.it s "LeavesZone" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.LeavesZone (LeavesZoneTrigger.self Zone.Graveyard))
      " {\"type\":\"LeavesZone\",\"value\":{\"from\":\"Graveyard\"}} "
  Spec.it s "PutIntoZone" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Graveyard))
      " {\"type\":\"PutIntoZone\",\"value\":{\"to\":\"Graveyard\"}} "
  -- CR 701.26a's tap, once per permanent, read off the bearer by id.
  Spec.it s "BecomesTapState round-trips the bearer itself" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.BecomesTapState (BecomesTapState.MkBecomesTapState TapState.Tapped ActingPermanent.Self Batching.EachOccurrence Nothing Nothing Nothing Nothing))
      " {\"type\":\"BecomesTapState\",\"value\":{\"actor\":{\"type\":\"Self\"},\"status\":\"Tapped\"}} "
  -- CR 701.26b's untap of a permanent the Filter admits.
  Spec.it s "BecomesTapState round-trips a Filter" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.BecomesTapState (BecomesTapState.MkBecomesTapState TapState.Untapped (ActingPermanent.Matching (Filter.HasSubtype (Subtype.Listed ListedSubtype.Island))) Batching.EachOccurrence Nothing Nothing Nothing Nothing))
      " {\"type\":\"BecomesTapState\",\"value\":{\"actor\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasSubtype\",\"value\":\"Island\"}},\"status\":\"Untapped\"}} "
  -- CR 701.26a's tap by a bystander, batch-read (CR 603.2c).
  Spec.it s "BecomesTapState round-trips a batch over a Filter" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.BecomesTapState (BecomesTapState.MkBecomesTapState TapState.Tapped (ActingPermanent.Matching (Filter.Not Filter.IsToken)) Batching.OneOrMore Nothing Nothing Nothing Nothing))
      " {\"type\":\"BecomesTapState\",\"value\":{\"actor\":{\"type\":\"Matching\",\"value\":{\"type\":\"Not\",\"value\":{\"type\":\"IsToken\"}}},\"status\":\"Tapped\",\"batching\":\"OneOrMore\"}} "
  -- CR 106.12a's tap for mana read off the attachment link, Wild Growth's: that
  -- link is board state, so the subject alone names it.
  Spec.it s "TappedForMana round-trips an Attached subject" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.TappedForMana (TappedForManaTrigger.MkTappedForManaTrigger TappedPermanent.Attached PlayerRelation.AnyPlayer ManaSpecification.AnyMana))
      " {\"type\":\"TappedForMana\",\"value\":{\"permanent\":{\"type\":\"Attached\"},\"player\":\"AnyPlayer\",\"mana\":{\"type\":\"AnyMana\"}}} "
  -- CR 605.1b's other alternative, self-scoped and so carrying nothing:
  -- Tyvar the Bellicose's granted "whenever a mana ability of this creature
  -- resolves".
  Spec.it s "SelfManaAbilityResolves" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      TriggerCondition.SelfManaAbilityResolves
      " {\"type\":\"SelfManaAbilityResolves\"} "
  -- The same event read by a bystander, so every part of the printed sentence
  -- rides the condition -- Autumn Willow, Harmony's "whenever YOU tap a LAND
  -- CREATURE for mana", which narrows the mana not at all.
  Spec.it s "TappedForMana round-trips a Matching subject" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.TappedForMana (TappedForManaTrigger.MkTappedForManaTrigger (TappedPermanent.Matching (Filter.HasCardType CardType.Land)) PlayerRelation.You ManaSpecification.AnyMana))
      " {\"type\":\"TappedForMana\",\"value\":{\"permanent\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}},\"player\":\"You\",\"mana\":{\"type\":\"AnyMana\"}}} "
  -- CR 605.1b's mana-added watch, Caged Sun's: you, a land's ability, the
  -- chosen color.
  Spec.it s "AbilityAddsMana round-trips every half" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.AbilityAddsMana (AbilityAddsMana.MkAbilityAddsMana PlayerRelation.You (Filter.HasCardType CardType.Land) ManaSpecification.ChosenColor))
      " {\"type\":\"AbilityAddsMana\",\"value\":{\"player\":\"You\",\"source\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"mana\":{\"type\":\"ChosenColor\"}}} "
  -- CR 701.6a's countering, Baral, Chief of Compliance's fields.
  -- Parun.Codec.CounteringTriggerSpec has the payload.
  Spec.it s "Countered" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.Countered (CounteringTrigger.MkCounteringTrigger CounteredKind.Spell PlayerRelation.You PlayerRelation.AnyPlayer PlayerRelation.AnyPlayer))
      " {\"type\":\"Countered\",\"value\":{\"counterer\":\"You\"}} "
  -- CR 615.13's prevention trigger. Both relations, for the same reason.
  Spec.it s "DamageToPlayerPrevented round-trips both relations" $ do
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.DamageToPlayerPrevented PlayerRelation.You)
      " {\"type\":\"DamageToPlayerPrevented\",\"value\":\"You\"} "
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.DamageToPlayerPrevented PlayerRelation.Opponent)
      " {\"type\":\"DamageToPlayerPrevented\",\"value\":\"Opponent\"} "
  -- Rule 615.13's other reading, "prevented this way". No relation -- its subject
  -- is the bearer's own prevention effect -- but a Filter over the damage's
  -- source, which Samite Ministration's "black or red" carries and Phyrexian
  -- Vindicator leaves trivial.
  Spec.it s "SelfPreventsDamage round-trips with its Filter" $ do
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.SelfPreventsDamage (Filter.And []))
      " {\"type\":\"SelfPreventsDamage\",\"value\":{\"type\":\"And\",\"value\":[]}} "
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.SelfPreventsDamage (Filter.Or [Filter.HasColor Color.Black, Filter.HasColor Color.Red]))
      " {\"type\":\"SelfPreventsDamage\",\"value\":{\"type\":\"Or\",\"value\":[{\"type\":\"HasColor\",\"value\":\"Black\"},{\"type\":\"HasColor\",\"value\":\"Red\"}]}} "
  Spec.it s "SelfRegenerates" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      TriggerCondition.SelfRegenerates
      " {\"type\":\"SelfRegenerates\"} "
  -- CR 119.9's life-gain trigger, every defaulted key elided.
  Spec.it s "LifeChanges round-trips a bare gain" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger LifeDirection.Gained PlayerRelation.You (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.EachOccurrence TriggerFrequency.EveryTime Nothing Nothing Nothing))
      " {\"type\":\"LifeChanges\",\"value\":{\"direction\":\"Gained\",\"player\":\"You\"}} "
  -- Vengeful Warchief.
  Spec.it s "LifeChanges carries a frequency" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger LifeDirection.Lost PlayerRelation.You (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.EachOccurrence TriggerFrequency.FirstTimeEachTurn Nothing Nothing Nothing))
      " {\"type\":\"LifeChanges\",\"value\":{\"direction\":\"Lost\",\"player\":\"You\",\"frequency\":\"FirstTimeEachTurn\"}} "
  -- CR 702.179d's speed trigger: a batch, on the controller's turn.
  Spec.it s "LifeChanges carries a scope and a batching" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger LifeDirection.Lost PlayerRelation.Opponent (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)) Batching.OneOrMore TriggerFrequency.EveryTime Nothing Nothing Nothing))
      " {\"type\":\"LifeChanges\",\"value\":{\"direction\":\"Lost\",\"player\":\"Opponent\",\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"batching\":\"OneOrMore\"}} "
  -- CR 715.2b's chapter III; Parun.Codec.CounterTriggerSpec covers the
  -- payload's other keys.
  Spec.it s "CountersChange round-trips its payload" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind CounterKind.Lore)) (CounterMotion.Put PlayerRelation.AnyPlayer) CounterHolder.Self (Just 3) CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))))
      " {\"type\":\"CountersChange\",\"value\":{\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"Lore\"}},\"motion\":{\"type\":\"Put\",\"value\":\"AnyPlayer\"},\"threshold\":3}} "
  -- CR 717.2a. The payload is the bar's printed level number and nothing else:
  -- the ability is printed on the Class whose level changes, so there is nothing
  -- to select among.
  Spec.it s "SelfBecomesClassLevel round-trips its level" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.SelfBecomesClassLevel (ClassLevel.MkClassLevel 2))
      " {\"type\":\"SelfBecomesClassLevel\",\"value\":2} "
  Spec.it s "TrackerChanges round-trips its place" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.TrackerChanges (TrackerTrigger.MkTrackerTrigger (TrackerPlace.Worded (Text.pack "doom")) (Just 1) Nothing))
      " {\"type\":\"TrackerChanges\",\"value\":{\"place\":{\"type\":\"Worded\",\"value\":\"doom\"},\"from\":1}} "
  -- CR 601.2i. A PAIR: a Filter over the SPELL, holding Young Pyromancer's two
  -- printed narrowings -- who cast it and what it was -- plus the TurnScope,
  -- which is the axis the Filter cannot carry. Young Pyromancer prints no turn,
  -- so @Relative AnyPlayer@ is its half.
  Spec.it s "SpellCast round-trips with its Filter" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.SpellCast (SpellCast.MkSpellCast (ActingPermanent.Matching (Filter.And [Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You), Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery]])) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Nothing Nothing Comparison.Exactly Nothing Copies.NoCopies Nothing False False))
      " {\"type\":\"SpellCast\",\"value\":{\"spell\":{\"type\":\"Matching\",\"value\":{\"type\":\"And\",\"value\":[{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}},{\"type\":\"Or\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Instant\"},{\"type\":\"HasCardType\",\"value\":\"Sorcery\"}]}]}},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}}}} "
  -- The other half moved on its own, over the plainest Filter there is: Brineborn
  -- Cutthroat's "during an opponent's turn", which no Filter could have said.
  Spec.it s "SpellCast round-trips an opponent's-turn scope" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.SpellCast (SpellCast.MkSpellCast (ActingPermanent.Matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You))) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.Opponent)) Nothing Nothing Comparison.Exactly Nothing Copies.NoCopies Nothing False False))
      " {\"type\":\"SpellCast\",\"value\":{\"spell\":{\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"Opponent\"}}}} "
  -- CR 702.21a's ward: a Self subject, the relation on the TARGETING side.
  -- Parun.Codec.BecomesTargetedTriggerSpec has the fields.
  Spec.it s "BecomesTargeted round-trips ward's opponent relation" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.BecomesTargeted BecomesTargetedTrigger.defaultValue {BecomesTargetedTrigger.relation = PlayerRelation.Opponent})
      " {\"type\":\"BecomesTargeted\",\"value\":{\"relation\":\"Opponent\"}} "
  -- The same rule from the PLAYER's side, a Player subject: Amulet of
  -- Safekeeping's "a spell or ability an opponent controls" and Dormant
  -- Gomazoa's "a spell".
  Spec.it s "BecomesTargeted round-trips a Player subject, a spell or ability alike" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.BecomesTargeted BecomesTargetedTrigger.defaultValue {BecomesTargetedTrigger.subject = TargetedSubject.Player PlayerRelation.You, BecomesTargetedTrigger.relation = PlayerRelation.Opponent})
      " {\"type\":\"BecomesTargeted\",\"value\":{\"subject\":{\"type\":\"Player\",\"value\":\"You\"},\"relation\":\"Opponent\"}} "
  Spec.it s "BecomesTargeted round-trips a Player subject, a spell only" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.BecomesTargeted BecomesTargetedTrigger.defaultValue {BecomesTargetedTrigger.subject = TargetedSubject.Player PlayerRelation.You, BecomesTargetedTrigger.kinds = Set.singleton StackObjectKind.Spell})
      " {\"type\":\"BecomesTargeted\",\"value\":{\"subject\":{\"type\":\"Player\",\"value\":\"You\"},\"kinds\":[\"Spell\"]}} "
  -- CR 603.2c's batch reading with a Filter over the targeted permanents:
  -- Professor Hojo's.
  Spec.it s "BecomesTargeted round-trips a batch over a Matching subject and its kind" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.BecomesTargeted (BecomesTargetedTrigger.matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You))) {BecomesTargetedTrigger.kinds = Set.singleton StackObjectKind.ActivatedAbility, BecomesTargetedTrigger.batching = Batching.OneOrMore})
      " {\"type\":\"BecomesTargeted\",\"value\":{\"subject\":{\"type\":\"Permanent\",\"value\":{\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}}},\"kinds\":[\"ActivatedAbility\"],\"batching\":\"OneOrMore\"}} "
  -- Venerated Rotpriest's per-permanent reading, an opponent's spell.
  Spec.it s "BecomesTargeted round-trips a Matching subject per permanent" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.BecomesTargeted (BecomesTargetedTrigger.matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You))) {BecomesTargetedTrigger.relation = PlayerRelation.Opponent, BecomesTargetedTrigger.kinds = Set.singleton StackObjectKind.Spell})
      " {\"type\":\"BecomesTargeted\",\"value\":{\"subject\":{\"type\":\"Permanent\",\"value\":{\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}}},\"relation\":\"Opponent\",\"kinds\":[\"Spell\"]}} "
  -- CR 601.2i read off the spell itself, Desolation Twin's "when you cast this
  -- spell": a Self subject, every other field at SpellCast.self's value.
  Spec.it s "SpellCast round-trips a Self subject" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.SpellCast SpellCast.self)
      " {\"type\":\"SpellCast\",\"value\":{\"spell\":{\"type\":\"Self\"},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}}}} "
  Spec.it s "AbilityActivated round-trips its payload" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.AbilityActivated (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)))
      " {\"type\":\"AbilityActivated\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}} "
  Spec.it s "PutOntoStack round-trips its payload" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PutOntoStack Filter.TargetsSource)
      " {\"type\":\"PutOntoStack\",\"value\":{\"type\":\"TargetsSource\"}} "
  -- CR 709.5h. The payload is the DOOR's own name (CR 709.4a), which is what
  -- separates two unlock triggers printed on one Room.
  Spec.it s "SelfHalfUnlocked round-trips its door" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.SelfHalfUnlocked (CardName.MkCardName (Text.pack "Steaming Sauna")))
      " {\"type\":\"SelfHalfUnlocked\",\"value\":\"Steaming Sauna\"} "
  -- CR 701.27f: Blightreaper Thallid's Self subject, into its own name.
  -- Parun.Codec.TransformTriggerSpec has the fields.
  Spec.it s "Transforms round-trips a Self subject into itself" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.Transforms TransformTrigger.defaultValue {TransformTrigger.intoItself = True})
      " {\"type\":\"Transforms\",\"value\":{\"intoItself\":true}} "
  -- The same rule read by a bystander, Cult of the Waxing Moon's Filter.
  Spec.it s "Transforms round-trips a Matching subject" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.Transforms TransformTrigger.defaultValue {TransformTrigger.permanent = ActingPermanent.Matching (Filter.Not (Filter.HasSubtype (Subtype.Listed ListedSubtype.Human)))})
      " {\"type\":\"Transforms\",\"value\":{\"permanent\":{\"type\":\"Matching\",\"value\":{\"type\":\"Not\",\"value\":{\"type\":\"HasSubtype\",\"value\":\"Human\"}}}}} "
  -- CR 709.5i. The payload is a PlayerRelation, read against the player who
  -- unlocked the permanent. BOTH relations, since the two are what
  -- separate "you fully unlock" from an opponent doing it.
  Spec.it s "RoomFullyUnlocked round-trips its relation" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.RoomFullyUnlocked PlayerRelation.You)
      " {\"type\":\"RoomFullyUnlocked\",\"value\":\"You\"} "
  Spec.it s "RoomFullyUnlocked round-trips the opponent relation too" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.RoomFullyUnlocked PlayerRelation.Opponent)
      " {\"type\":\"RoomFullyUnlocked\",\"value\":\"Opponent\"} "
  -- CR 609.1's narrowing, which holds the condition it narrows.
  Spec.it s "CausedBy round-trips its relation, its toController, its keyword, its kind, its filter and its condition" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.CausedBy CausedBy.MkCausedBy {CausedBy.controller = PlayerRelation.Opponent, CausedBy.toController = True, CausedBy.sourceKeyword = Just KeywordFamily.Champion, CausedBy.sourceKind = Just StackObjectKind.Spell, CausedBy.sourceFilter = Just (Filter.HasCardType CardType.Instant), CausedBy.condition = TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger (DiscardSubject.Discarder (PlayerActsOn.MkPlayerActsOn PlayerRelation.You (Filter.And []))) DiscardWay.AnyDiscard Batching.EachOccurrence TriggerFrequency.EveryTime)})
      " {\"type\":\"CausedBy\",\"value\":{\"controller\":\"Opponent\",\"toController\":true,\"sourceKeyword\":\"Champion\",\"sourceKind\":\"Spell\",\"sourceFilter\":{\"type\":\"HasCardType\",\"value\":\"Instant\"},\"condition\":{\"type\":\"Discards\",\"value\":{\"subject\":{\"type\":\"Discarder\",\"value\":{\"player\":\"You\",\"filter\":{\"type\":\"And\",\"value\":[]}}}}}}} "
  -- CR 603.1b's "more than one trigger condition": one ability, two clauses.
  -- Balemurk Leech's own pair, neither empty nor a singleton on purpose: a
  -- codec that kept only the first branch would round-trip a one-element list
  -- unchanged and pass.
  Spec.it s "AnyOf round-trips both of its branches" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.AnyOf [TriggerCondition.Enters (EntersTrigger.matching (Filter.HasCardType CardType.Enchantment)), TriggerCondition.RoomFullyUnlocked PlayerRelation.You])
      " {\"type\":\"AnyOf\",\"value\":[{\"type\":\"Enters\",\"value\":{\"permanent\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Enchantment\"}}}},{\"type\":\"RoomFullyUnlocked\",\"value\":\"You\"}]} "
  -- CR 708.7 through CR 603.2: Skirk Marauder's "this creature", the bearer.
  Spec.it s "TurnedFaceUp round-trips a Self subject" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.TurnedFaceUp TurnedFaceUpTrigger.defaultValue)
      " {\"type\":\"TurnedFaceUp\",\"value\":{}} "
  -- Aven Farseer's "a permanent", the trivial Filter.
  Spec.it s "TurnedFaceUp round-trips a Matching subject with the trivial Filter" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.TurnedFaceUp (TurnedFaceUpTrigger.matching (Filter.And [])))
      " {\"type\":\"TurnedFaceUp\",\"value\":{\"permanent\":{\"type\":\"Matching\",\"value\":{\"type\":\"And\",\"value\":[]}}}} "
  -- Deathmist Raptor's "a permanent you control": the Filter survives the trip.
  Spec.it s "TurnedFaceUp round-trips a Matching subject with a narrowing Filter" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.TurnedFaceUp (TurnedFaceUpTrigger.matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You))))
      " {\"type\":\"TurnedFaceUp\",\"value\":{\"permanent\":{\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}}}} "
  -- CR 603.2: both fields ride on the wire. Renegade Krasis' self-scoped
  -- "whenever this creature evolves", and Wildgrowth Walker's bystander "whenever
  -- a creature you control explores", whose Filter must survive the trip.
  Spec.it s "PermanentActs round-trips the action and the subject" $ do
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PermanentActs (PermanentActsTrigger.MkPermanentActsTrigger (PermanentActed.MkPermanentActed PermanentAction.Evolve ActingPermanent.Self Nothing () Nothing Nothing) Batching.EachOccurrence))
      " {\"type\":\"PermanentActs\",\"value\":{\"action\":\"Evolve\",\"permanent\":{\"type\":\"Self\"}}} "
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PermanentActs (PermanentActsTrigger.MkPermanentActsTrigger (PermanentActed.MkPermanentActed PermanentAction.Explore (ActingPermanent.Matching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You))) Nothing () Nothing Nothing) Batching.EachOccurrence))
      " {\"type\":\"PermanentActs\",\"value\":{\"action\":\"Explore\",\"permanent\":{\"type\":\"Matching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}}}} "
  -- CR 708.9: Synthetic Unmasking Witness's condition.
  Spec.it s "FaceDownPermanentLeavesRevealed round-trips" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      TriggerCondition.FaceDownPermanentLeavesRevealed
      " {\"type\":\"FaceDownPermanentLeavesRevealed\"} "
  -- CR 702.112b's designation, carrying Valeron Wardens' own narrowing: the pair of
  -- designation and Filter is the whole payload, so both have to survive both
  -- directions -- a dropped designation would make this condition match Arbor
  -- Colossus' monstrous event too.
  Spec.it s "PermanentBecomesDesignated round-trips with its designation and Filter" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PermanentBecomesDesignated (PermanentBecomesDesignated.MkPermanentBecomesDesignated Designation.Renowned (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You))))
      " {\"type\":\"PermanentBecomesDesignated\",\"value\":{\"designation\":\"Renowned\",\"filter\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}}} "
  -- CR 701.37b through the same constructor: Arbor Colossus' "when this creature
  -- becomes monstrous", which is Filter.IsSource beside the other designation.
  Spec.it s "PermanentBecomesDesignated carries Monstrous" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PermanentBecomesDesignated (PermanentBecomesDesignated.MkPermanentBecomesDesignated Designation.Monstrous Filter.IsSource))
      " {\"type\":\"PermanentBecomesDesignated\",\"value\":{\"designation\":\"Monstrous\",\"filter\":{\"type\":\"IsSource\"}}} "
  -- CR 702.134c's marker, read through the source's attachment, so nullary:
  -- neither the mentor nor the mentored creature is named by the condition.
  Spec.it s "AttachedCreatureMentors" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      TriggerCondition.AttachedCreatureMentors
      " {\"type\":\"AttachedCreatureMentors\"} "
  -- CR 702.110b; Parun.Codec.ExploitTriggerSpec has the fields.
  Spec.it s "Exploits" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.Exploits ExploitTrigger.defaultValue)
      " {\"type\":\"Exploits\",\"value\":{}} "
  -- CR 702.122e's Vehicle side, carrying a frequency -- Mighty Servant of
  -- Leuk-o prints "for the first time each turn" -- and CR 702.122b's crewer
  -- side, naming crew or (CR 702.171c) saddle. Parun.Codec.CrewRoleSpec has
  -- the payload.
  Spec.it s "Crews round-trips the Vehicle side" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.Crews (CrewRole.Vehicle TriggerFrequency.EveryTime))
      " {\"type\":\"Crews\",\"value\":{\"type\":\"Vehicle\",\"value\":\"EveryTime\"}} "
  Spec.it s "Crews round-trips the crewer side" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.Crews (CrewRole.Crewer (CrewerTrigger.self TapKeyword.Saddle)))
      " {\"type\":\"Crews\",\"value\":{\"type\":\"Crewer\",\"value\":{\"keyword\":\"Saddle\"}}} "
  -- CR 603.10a's sacrifice family, narrowed both ways: Vengeful Tracker's
  -- "whenever an opponent sacrifices an artifact".
  Spec.it s "PermanentSacrificed round-trips both halves" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PermanentSacrificed (SacrificeTrigger.MkSacrificeTrigger (PlayerActsOn.MkPlayerActsOn PlayerRelation.Opponent (Filter.HasCardType CardType.Artifact)) Batching.EachOccurrence Nothing Nothing))
      " {\"type\":\"PermanentSacrificed\",\"value\":{\"player\":\"Opponent\",\"filter\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}}} "
  -- CR 715.2d's watcher: which Saga and which chapter are read off the event
  -- and the source's projection.
  Spec.it s "AbilityWatch round-trips its watched ability and relation" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.AbilityWatch (AbilityWatch.MkAbilityWatch (WatchedAbility.SagaFinalChapter ChapterMoment.Triggers) PlayerRelation.Opponent))
      " {\"type\":\"AbilityWatch\",\"value\":{\"ability\":{\"type\":\"SagaFinalChapter\",\"value\":\"Triggers\"},\"controller\":\"Opponent\"}} "
  -- CR 726.1's crowning. Both relations, since the PlayerRelation is the whole
  -- payload and the whole difference between "whenever you become the monarch"
  -- and "whenever an opponent becomes the monarch", so a codec that dropped it
  -- would silently turn one printing into the other.
  Spec.it s "PlayerBecomesMonarch round-trips both relations" $ do
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerBecomesMonarch PlayerRelation.You)
      " {\"type\":\"PlayerBecomesMonarch\",\"value\":\"You\"} "
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerBecomesMonarch PlayerRelation.Opponent)
      " {\"type\":\"PlayerBecomesMonarch\",\"value\":\"Opponent\"} "
  -- CR 603.7's slot-named condition. The slot is a bare string, as every other
  -- SlotName in card data is, and it is the whole payload: a codec that dropped it
  -- would leave the condition asking about no creature at all.
  Spec.it s "ControlChanges round-trips a Bound subject" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.ControlChanges (ControlTrigger.MkControlTrigger ControlDirection.Loses (ControlSubject.Bound (SlotName.MkSlotName (Text.pack "target")))))
      " {\"type\":\"ControlChanges\",\"value\":{\"direction\":\"Loses\",\"subject\":{\"type\":\"Bound\",\"value\":\"target\"}}} "
  -- CR 603.10d's self-scoped twin.
  Spec.it s "ControlChanges round-trips a Self subject" $
    CommonSpec.assertCodec s TriggerCondition.codec (TriggerCondition.ControlChanges (ControlTrigger.MkControlTrigger ControlDirection.Loses ControlSubject.Self)) " {\"type\":\"ControlChanges\",\"value\":{\"direction\":\"Loses\",\"subject\":{\"type\":\"Self\"}}} "
  -- CR 603.10's gaining side (Risky Move).
  Spec.it s "ControlChanges round-trips a Gains direction" $
    CommonSpec.assertCodec s TriggerCondition.codec (TriggerCondition.ControlChanges (ControlTrigger.MkControlTrigger ControlDirection.Gains ControlSubject.Self)) " {\"type\":\"ControlChanges\",\"value\":{\"direction\":\"Gains\",\"subject\":{\"type\":\"Self\"}}} "
  -- CR 309.4c. No dungeon card prints this condition -- Parun.Engine.Dungeon mints
  -- one per room -- but it round-trips like every other arm.
  Spec.it s "RoomEntered round-trips its room" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.RoomEntered (RoomIndex.MkRoomIndex 3))
      " {\"type\":\"RoomEntered\",\"value\":3} "
  -- CR 603.2: both fields ride on the wire, so a codec that dropped the action
  -- would fold Matoya, Archon Elder's AnyOf of a scry and a surveil into one
  -- condition that fires twice on a scry. Two relations, for
  -- PlayerBecomesMonarch's reason.
  Spec.it s "PlayerActs round-trips the action and the relation" $ do
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed PlayerAction.Scry PlayerRelation.You ()) TriggerFrequency.EveryTime ActedCards.Any))
      " {\"type\":\"PlayerActs\",\"value\":{\"action\":\"Scry\",\"player\":\"You\"}} "
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed PlayerAction.Firebend PlayerRelation.AnyPlayer ()) TriggerFrequency.EveryTime ActedCards.Any))
      " {\"type\":\"PlayerActs\",\"value\":{\"action\":\"Firebend\",\"player\":\"AnyPlayer\"}} "
  -- CR 305.1: Urianger Augurelt's "whenever you play a land from exile".
  Spec.it s "PlayerPlaysLand" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerPlaysLand (PlaysLand.MkPlaysLand PlayerRelation.You (Just Zone.Exile) (Filter.And []) False))
      " {\"type\":\"PlayerPlaysLand\",\"value\":{\"player\":\"You\",\"from\":\"Exile\",\"filter\":{\"type\":\"And\",\"value\":[]}}} "
  -- CR 603.9. Withengar Unbound's "a player" and Shinryu, Transcendent Rival's
  -- "the chosen player".
  Spec.it s "PlayerLosesGame round-trips a relation and the chosen player" $ do
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerLosesGame (PlayerRef.Relative PlayerRelation.AnyPlayer))
      " {\"type\":\"PlayerLosesGame\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}} "
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerLosesGame (PlayerRef.ChosenPlayerOfBound (SlotName.MkSlotName (Text.pack "self")) (PlayerChoice.ChosenPlayer ChoiceOrdinal.First)))
      " {\"type\":\"PlayerLosesGame\",\"value\":{\"type\":\"ChosenPlayerOfBound\",\"value\":[\"self\",{\"type\":\"ChosenPlayer\"}]}} "
  Spec.it s "PlayerManifestsDread" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerManifestsDread PlayerRelation.You)
      " {\"type\":\"PlayerManifestsDread\",\"value\":\"You\"} "
  -- CR 700.17: Seven of Nine's "whenever you face a dilemma".
  Spec.it s "PlayerFacesDilemma" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerFacesDilemma PlayerRelation.You)
      " {\"type\":\"PlayerFacesDilemma\",\"value\":\"You\"} "
  -- CR 700.13: Vadmir, New Blood's "whenever you commit a crime".
  Spec.it s "PlayerCommitsCrime" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerCommitsCrime PlayerRelation.You)
      " {\"type\":\"PlayerCommitsCrime\",\"value\":\"You\"} "
  -- CR 700.14: Bark-Knuckle Boxer's "whenever you expend 4".
  Spec.it s "PlayerExpends" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerExpends (PlayerExpends.MkPlayerExpends PlayerRelation.You 4))
      " {\"type\":\"PlayerExpends\",\"value\":{\"player\":\"You\",\"amount\":4}} "
  -- Tax Taker's "whenever an opponent pays a tax".
  Spec.it s "CostAnswered" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.CostAnswered (CostAnsweredTrigger.MkCostAnsweredTrigger PlayerRelation.Opponent PlayerRelation.You Nothing))
      " {\"type\":\"CostAnswered\",\"value\":{\"payer\":\"Opponent\",\"controller\":\"You\"}} "
  -- CR 706.2: Night Shift of the Living Dead's "whenever you roll a 6".
  Spec.it s "PlayerRollsResult" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerRollsResult (RollTrigger.MkRollTrigger PlayerRelation.You Comparison.Exactly (RolledNumber.Stated 6) RollKind.AnyRoll Nothing RollReading.FinalResult Nothing))
      " {\"type\":\"PlayerRollsResult\",\"value\":{\"roller\":\"You\",\"result\":{\"type\":\"Stated\",\"value\":6}}} "
  -- CR 702.159a: nullary, the lights being the printing's.
  Spec.it s "Visit" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      TriggerCondition.Visit
      " {\"type\":\"Visit\"} "
  -- CR 701.32: the scheme being the ability's own.
  Spec.it s "TurnedUpOffDeck Self" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.TurnedUpOffDeck ActingPermanent.Self)
      " {\"type\":\"TurnedUpOffDeck\",\"value\":{\"type\":\"Self\"}} "
  -- CR 701.32b: a scheme the Filter admits, My Laughter Echoes' reading.
  Spec.it s "TurnedUpOffDeck Matching" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.TurnedUpOffDeck (ActingPermanent.Matching (Filter.And [])))
      " {\"type\":\"TurnedUpOffDeck\",\"value\":{\"type\":\"Matching\",\"value\":{\"type\":\"And\",\"value\":[]}}} "
  -- CR 701.31d: nullary, the plane being the ability's own.
  Spec.it s "SelfPlaneswalkedAwayFrom" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      TriggerCondition.SelfPlaneswalkedAwayFrom
      " {\"type\":\"SelfPlaneswalkedAwayFrom\"} "
  -- CR 311.7: nullary, chaos ensuing for the whole table.
  Spec.it s "ChaosEnsues" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      TriggerCondition.ChaosEnsues
      " {\"type\":\"ChaosEnsues\"} "
  -- CR 732.1a: either direction, unless one is named.
  Spec.it s "DaytimeChanges, one way" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.DaytimeChanges (Just Daytime.Day))
      " {\"type\":\"DaytimeChanges\",\"value\":\"Day\"} "

  Spec.it s "DaytimeChanges" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.DaytimeChanges Nothing)
      " {\"type\":\"DaytimeChanges\"} "
  -- CR 701.38a: nullary, any vote.
  Spec.it s "PlayersFinishVoting" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      TriggerCondition.PlayersFinishVoting
      " {\"type\":\"PlayersFinishVoting\"} "
  -- Nullary, either direction.
  Spec.it s "GameBegins" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      TriggerCondition.GameBegins
      " {\"type\":\"GameBegins\"} "
  -- CR 901.8: the planeswalking ability's condition.
  -- Parun.Codec.PlanarDieTriggerSpec has the fields.
  Spec.it s "PlayerRollsPlanarDie round-trips" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlayerRollsPlanarDie (PlanarDieTrigger.MkPlanarDieTrigger PlayerRelation.You (Just PlanarDieFace.Planeswalker)))
      " {\"type\":\"PlayerRollsPlanarDie\",\"value\":{\"player\":\"You\",\"face\":\"Planeswalker\"}} "
  -- CR 705.2: Tavern Scoundrel's "you win", then the other relation and the
  -- other outcome together. Parun.Codec.CoinFlipTriggerSpec has the fields.
  Spec.it s "FlipsCoin round-trips your won flip" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger PlayerRelation.You FlipOutcome.Won))
      " {\"type\":\"FlipsCoin\",\"value\":{\"player\":\"You\",\"outcome\":\"Won\"}} "
  Spec.it s "FlipsCoin round-trips an opponent's lost flip" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger PlayerRelation.Opponent FlipOutcome.Lost))
      " {\"type\":\"FlipsCoin\",\"value\":{\"player\":\"Opponent\",\"outcome\":\"Lost\"}} "
  -- CR 702.170a. Nullary, SelfRevealedForMiracle's shape: the ability is
  -- printed on the card that becomes plotted, so there is nothing to select
  -- among.
  Spec.it s "SelfBecomesPlotted round-trips" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      TriggerCondition.SelfBecomesPlotted
      " {\"type\":\"SelfBecomesPlotted\"} "
  -- CR 603.12's reflexive, nullary: the whole condition is the word "when you
  -- do", and what it says about is the entry's existence.
  Spec.it s "Reflexive round-trips" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      TriggerCondition.Reflexive
      " {\"type\":\"Reflexive\"} "
  -- CR 701.3a read from the host, Bramble Elemental's: the Filter is over the
  -- ATTACHMENT. Parun.Codec.AttachmentTriggerSpec has the fields.
  Spec.it s "AttachmentChanges round-trips a host's attach" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger AttachmentEnd.Host AttachDirection.Attaches (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura))))
      " {\"type\":\"AttachmentChanges\",\"value\":{\"end\":{\"type\":\"Host\"},\"direction\":\"Attaches\",\"other\":{\"type\":\"HasSubtype\",\"value\":\"Aura\"}}} "
  -- CR 701.3a read from the ATTACHMENT, Enormous Energy Blade's: the Filter is
  -- over the host.
  Spec.it s "AttachmentChanges round-trips an attachment's attach" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger AttachmentEnd.Attachment AttachDirection.Attaches (Filter.HasCardType CardType.Creature)))
      " {\"type\":\"AttachmentChanges\",\"value\":{\"end\":{\"type\":\"Attachment\"},\"direction\":\"Attaches\",\"other\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- CR 701.3d, Grafted Wargear's "from a permanent": the trivial `And []`.
  Spec.it s "AttachmentChanges round-trips an attachment's unattach" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger AttachmentEnd.Attachment AttachDirection.Unattaches (Filter.And [])))
      " {\"type\":\"AttachmentChanges\",\"value\":{\"end\":{\"type\":\"Attachment\"},\"direction\":\"Unattaches\",\"other\":{\"type\":\"And\",\"value\":[]}}} "
  Spec.it s "PlacesSticker round-trips" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlacesSticker (PlacesSticker.MkPlacesSticker PlayerRelation.You (Set.singleton StickerKind.Art) (Filter.And [])))
      " {\"type\":\"PlacesSticker\",\"value\":{\"placer\":\"You\",\"kinds\":[\"Art\"]}} "
  Spec.it s "PlacesSticker carries the object it went on" $
    CommonSpec.assertCodec
      s
      TriggerCondition.codec
      (TriggerCondition.PlacesSticker (PlacesSticker.MkPlacesSticker PlayerRelation.You (Set.singleton StickerKind.Art) Filter.IsSource))
      " {\"type\":\"PlacesSticker\",\"value\":{\"placer\":\"You\",\"kinds\":[\"Art\"],\"object\":{\"type\":\"IsSource\"}}} "
