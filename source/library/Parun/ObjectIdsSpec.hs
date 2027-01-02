{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.ObjectIds: the object ids an answer names, against the
-- ones its Show text holds (Parun.Engine.Fragmented's reading of it).
module Parun.ObjectIdsSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified Parun.Engine.Fragmented as Fragmented
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.ObjectIds as ObjectIds
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Action as Action
import qualified Parun.Types.AfterObjectTurn as AfterObjectTurn
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BallotChoice as BallotChoice
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.EventExpiry as EventExpiry
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FreeCast as FreeCast
import qualified Parun.Types.HandActionIndex as HandActionIndex
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaOption as ManaOption
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.MoveSpread as MoveSpread
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.PaidExpiry as PaidExpiry
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PermissionPool as PermissionPool
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayAllowance as PlayAllowance
import qualified Parun.Types.PlayBudget as PlayBudget
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RerolledDie as RerolledDie
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SpendTrigger as SpendTrigger
import qualified Parun.Types.StepOfControllerOf as StepOfControllerOf
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TimeTravelChoice as TimeTravelChoice
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure
import qualified Parun.Types.While as While
import qualified Parun.Types.WhileLimit as WhileLimit
import qualified Parun.Types.Zone as Zone

spec :: (Applicative m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "ObjectIds" $ do
  Spec.it s "CR 400.7 finds exactly the object ids an answer holds" $
    Spec.assertEqWith s "samples whose ids are not their Show text's" (filter (\x -> List.sort (fst (named x)) /= List.sort (shown x)) samples) []
  Spec.it s "every sample holds an object id" $
    Spec.assertEqWith s "samples naming none" (filter (Foldable.null . shown) samples) []
  Spec.it s "renaming each object to itself leaves the answer as it was" $
    Spec.assertEqWith s "samples changed" (filter (\x -> Identity.runIdentity (ObjectIds.response pure x) /= x) samples) []
  Spec.it s "CR 400.7 renames each object id an answer holds" $
    Spec.assertEqWith s "samples with an id not 100 on" (filter (\x -> List.sort (shown (Identity.runIdentity (ObjectIds.response (Identity.Identity . later) x))) /= fmap later (List.sort (shown x))) samples) []
  Spec.it s "an answer naming no object is left whole" $
    Spec.assertEqWith s "no ids" (fmap named nameless) (fmap ((,) []) nameless)

-- The ids the traversal visits, in order, beside the answer it rebuilds.
named :: Response.Response -> ([ObjectId.ObjectId], Response.Response)
named = ObjectIds.response (\oid -> ([oid], oid))

-- The ids the answer's Show text holds, found without the traversal.
shown :: Response.Response -> [ObjectId.ObjectId]
shown = fmap ObjectId.MkObjectId . Maybe.mapMaybe Natural.toWord64 . Fragmented.tagged Fragmented.objectIdTag . show

later :: ObjectId.ObjectId -> ObjectId.ObjectId
later (ObjectId.MkObjectId n) = ObjectId.MkObjectId (n + 100)

o1 :: ObjectId.ObjectId
o1 = ObjectId.MkObjectId 1

o2 :: ObjectId.ObjectId
o2 = ObjectId.MkObjectId 2

o3 :: ObjectId.ObjectId
o3 = ObjectId.MkObjectId 3

name :: CardName.CardName
name = CardName.MkCardName (Text.pack "Grizzly Bears")

-- Every answer that can name an object, each payload holding an id wherever
-- it can.
samples :: [Response.Response]
samples =
  fmap Response.ChoseAction actions
    <> fmap Response.SelectedTargetAtRandom (filter (/= Recipient.ToPlayer S.alice) recipients)
    <> fmap Response.ChoseAttackTarget [AttackTarget.OfPlaneswalker o1, AttackTarget.OfBattle o1]
    <> fmap (\duration -> Response.ChoseHeldPermission (Just permission {ExilePlayPermission.expiry = duration})) expiries
    <> [ Response.Shuffled [o2, o1],
         Response.SelectedAtRandom o1,
         Response.ChoseDiscard [o2, o1],
         Response.ChoseScry ([o2, o1], [o3]),
         Response.ChoseSurveil ([o2, o1], [o3]),
         Response.ChoseFateseal ([o2, o1], [o3]),
         Response.ChoseManaSource (Just o1),
         Response.ChoseExtraManaSource (Just o1),
         Response.ChoseManaYield manaOption,
         Response.ChoseManaToSpend manaUnit,
         Response.ChoseManaSpentOnX (Mana.MkMana [manaUnit]),
         Response.ChoseProliferation (Set.fromList [o1, o2], Set.singleton S.alice),
         Response.ChoseRingBearer o1,
         Response.ChoseBolster o1,
         Response.ChoseAmass o1,
         Response.ChoseBlight o1,
         Response.ChoseBehold o1,
         Response.ChoseCounterRemoval o1,
         Response.ChoseCounterRemovalAmong (Map.fromList [(o1, 9), (o2, 9)]),
         Response.ChoseCounterRemovalAtLeast (Map.fromList [(o1, 9), (o2, 9)]),
         Response.ChoseCounterRemovalUpTo (Map.fromList [(o1, 9), (o2, 9)]),
         Response.ChoseDistribution (Map.fromList [(o1, 9), (o2, 9)]),
         Response.ChoseDivision (Map.fromList (fmap (\x -> (x, 1)) recipients)),
         Response.ChoseMixedCounterRemoval (Map.fromList [(o1, Map.singleton CounterKind.Lore 9), (o2, Map.empty)]),
         Response.ChoseVote (Just (BallotChoice.ForObject o1)),
         Response.ChoseDamageSource o1,
         Response.ChoseDistributedMovedCounters MoveSpread.AnyNumber (Map.fromList [(o1, Map.singleton CounterKind.Lore 9), (o2, Map.empty)]),
         Response.ChoseCardInGraveyard o1,
         Response.ChoseCardInHand o1,
         Response.ChoseCardFromAmong o1,
         Response.ChoseCardsFromAmong (Set.fromList [o1, o2]),
         Response.ChoseCardsInHand (Set.fromList [o1, o2]),
         Response.ChoseCardsInGraveyards (Set.fromList [o1, o2]),
         Response.ChoseCompanion (Just (OutsideCard.InAnotherGame o1)),
         Response.ChoseFromOutsideTheGame [OutsideCard.InPool (PrintingId.MkPrintingId 9), OutsideCard.InAnotherGame o1],
         Response.ChoseLegend o1,
         Response.DeclaredAttackers [o2, o1],
         Response.DeclaredBands [Set.fromList [o1, o2], Set.singleton o3],
         Response.DeclaredBlockers (Map.fromList [(o1, Set.fromList [o2, o3])]),
         Response.DividedPiles [Set.fromList [o1, o2], Set.singleton o3],
         Response.AssignedCombatDamage (Map.fromList (fmap (\x -> (x, 1)) recipients)),
         Response.ChoseTargets (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (Set.fromList recipients)),
         Response.Searched [o2, o1],
         Response.CastWhileSearched (Just (o1, name, Facing.FaceUp)),
         Response.ActivatedWhileSearching (Just o1),
         Response.ChoseCopyTarget (Just o1),
         Response.ChoseRevealOnEntry (Just o1),
         Response.ChoseDredge (Just (o1, 2)),
         Response.ChoseEnlist (Just o1),
         Response.ChoseEncode (Just o1),
         Response.ChoseRerolledDie (Just (RerolledDie.Shown o1)),
         Response.ChoseLoopMembers (Set.fromList recipients),
         Response.ChoseSacrifices (Set.fromList [o1, o2]),
         Response.ChoseExilesFromGraveyard (Set.fromList [o1, o2]),
         Response.ChoseMaterials (Set.fromList [o1, o2]),
         Response.ChoseTaps (Set.fromList [o1, o2]),
         Response.ChoseReturns (Set.fromList [o1, o2]),
         Response.ChoseExiles (Set.fromList [o1, o2]),
         Response.ChoseAnyNumberOfPermanents (Set.fromList [o1, o2]),
         Response.ChoseAnyNumberToDiscard (Set.fromList [o1, o2]),
         Response.ChoseCranks (Set.fromList [o1, o2]),
         Response.ChosePileSplit (Set.fromList [o1, o2]),
         Response.ChoseUntaps (Set.fromList [o1, o2]),
         Response.ChosePile (Set.fromList [o1, o2]),
         Response.ChoseReveals (Set.fromList [o1, o2]),
         Response.ChosePermanent o1,
         Response.ChoseAttachment o1,
         Response.ChoseCost candidateCost,
         Response.ChosePlayPermission (Just (o1, castFromZone)),
         Response.ChoseHeldPermission (Just permission),
         Response.PutOnBottom [o2, o1],
         Response.TookMulliganAction (Just (o1, HandActionIndex.MkHandActionIndex 9)),
         Response.TookOpeningHandAction (Just (o1, HandActionIndex.MkHandActionIndex 9)),
         Response.TookDeckAction (Just (o1, HandActionIndex.MkHandActionIndex 9)),
         Response.ChoseOfferedCastSpell (o1, name, Facing.FaceUp),
         Response.AnnouncedSplice [o2, o1],
         Response.ChoseTimeTravel (Map.fromList [(o1, TimeTravelChoice.Add), (o2, TimeTravelChoice.Remove)])
       ]

-- Answers near those that name none.
nameless :: [Response.Response]
nameless =
  [ Response.ChoseAction Action.Pass,
    Response.ChoseAction (Action.PayLifeForMana 9 ManaType.Colorless),
    Response.SelectedTargetAtRandom (Recipient.ToPlayer S.alice),
    Response.ChoseAttackTarget (AttackTarget.OfPlayer S.alice),
    Response.ChoseCompanion (Just (OutsideCard.InPool (PrintingId.MkPrintingId 9))),
    Response.ChoseVote (Just (BallotChoice.ForPlayer S.alice)),
    Response.OrderedTriggers [1, 0]
  ]

actions :: [Action.Action]
actions =
  [ Action.Play o1 (Just name),
    Action.Cast o1 name Facing.FaceUp,
    Action.Activate o1 (Mint.intrinsicManaAbility ManaType.Colorless),
    Action.ActivateManaAbility o1,
    Action.TurnFaceUp o1 TurnUpProcedure.Manifest,
    Action.TurnConspiracyFaceUp o1,
    Action.Unlock o1 name,
    Action.DiscardFromHand o1,
    Action.Ignore o1 (AbilityName.MkAbilityName (Text.pack "ignored")),
    Action.Plot o1 (Cost.MkCost Nothing []),
    Action.Foretell o1,
    Action.Suspend o1,
    Action.EndEffect o1 o2,
    Action.MakeLaterPayment o1 (Timestamp.MkTimestamp 9),
    Action.PerformAsASorcery o1,
    Action.CastAsAnother o1 o2,
    Action.Motivate o1,
    Action.SuperHaste o1,
    Action.RerollShownDie o1 o2
  ]

recipients :: [Recipient.Recipient]
recipients = [Recipient.ToCreature o1, Recipient.ToPlaneswalker o2, Recipient.ToBattle o3, Recipient.ToPlayer S.alice, Recipient.ToObject (ObjectId.MkObjectId 4)]

-- A filter naming an object outright, bare, nested, and inside a keyword.
criterion :: Word.Word64 -> Filter.Filter Keyword.Keyword
criterion n = Filter.And [Filter.IsObject (ObjectId.MkObjectId n), Filter.Not (Filter.AttachedTo (Filter.HasKeyword (Keyword.Hexproof (Just (Filter.IsObject (ObjectId.MkObjectId (n + 1)))))))]

-- CR 702.119c's sacrifice of the creature chosen, and a counter kind's keyword.
sacrifice :: Word.Word64 -> CostComponent.CostComponent Keyword.Keyword
sacrifice n = CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 1)) (criterion n) Set.empty)

-- Each expiry that names an object.
expiries :: [Expiry.Expiry]
expiries =
  [ Expiry.While (While.MkWhile S.alice (Condition.All []) (Just o1) WhileLimit.Unlimited),
    Expiry.AtStepOfControllerOf (StepOfControllerOf.MkStepOfControllerOf (Phase.Beginning BeginningStep.Upkeep) o1),
    Expiry.DuringTurnOfControllerOf (AfterObjectTurn.MkAfterObjectTurn o1 9),
    Expiry.DuringCombatPhaseOfControllerOf o1,
    Expiry.WhenPaid (PaidExpiry.MkPaidExpiry S.alice (Just (Cost.MkCost Nothing [sacrifice 1])) o3 Nothing),
    Expiry.OnEvent (EventExpiry.MkEventExpiry S.alice (DurationEvent.CardCast o1) WhileLimit.Unlimited),
    Expiry.OnEvent (EventExpiry.MkEventExpiry S.alice (DurationEvent.SpellCast (criterion 1)) WhileLimit.Unlimited)
  ]

manaUnit :: ManaUnit.ManaUnit
manaUnit =
  (ManaUnit.plain ManaType.Colorless)
    { ManaUnit.spendTrigger =
        Just
          SpendTrigger.MkSpendTrigger
            { SpendTrigger.casts = criterion 1,
              SpendTrigger.activations = False,
              SpendTrigger.spender = PlayerRelation.AnyPlayer,
              SpendTrigger.ability = Mint.trigger Mint.yourUpkeep Seq.empty,
              SpendTrigger.source = o3,
              SpendTrigger.controller = S.alice,
              SpendTrigger.expiry = Just (Expiry.DuringCombatPhaseOfControllerOf (ObjectId.MkObjectId 4))
            },
      ManaUnit.sourceChoices =
        Just
          SourceChoices.MkSourceChoices
            { SourceChoices.names = Map.empty,
              SourceChoices.colors = Set.empty,
              SourceChoices.subtype = Nothing,
              SourceChoices.cardType = Nothing,
              SourceChoices.number = Nothing,
              SourceChoices.printed = Map.empty,
              SourceChoices.acquisition = Acquisition.Lent (ObjectId.MkObjectId 5 :| [ObjectId.MkObjectId 6]),
              SourceChoices.resolution = Just (ObjectId.MkObjectId 7)
            },
      ManaUnit.sourceLastExiled = Just (ObjectId.MkObjectId 8),
      ManaUnit.sourceWatermarks = Set.empty,
      ManaUnit.producer = Just (ObjectId.MkObjectId 9)
    }

manaOption :: ManaOption.ManaOption
manaOption =
  ManaOption.MkManaOption
    { ManaOption.cost = Cost.MkCost Nothing [sacrifice 10],
      ManaOption.restrictions = [],
      ManaOption.ability = Just (Mint.intrinsicManaAbility ManaType.Colorless),
      ManaOption.yield = Map.singleton (PlayerRef.Relative PlayerRelation.You) (Mana.MkMana [manaUnit]),
      ManaOption.steps = [(Mint.mandatory Seq.empty, Map.singleton (PlayerRef.Relative PlayerRelation.You) (Mana.MkMana [manaUnit {ManaUnit.producer = Just (ObjectId.MkObjectId 12)}]))],
      ManaOption.chooser = Just S.alice
    }

candidateCost :: CandidateCost.CandidateCost
candidateCost =
  (CandidateCost.plain (Just (Keyword.Hexproof (Just (criterion 1)))) (Cost.MkCost Nothing [sacrifice 3]))
    { CandidateCost.granted = Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost []), [sacrifice 5], Just (ObjectId.MkObjectId 7, freeCast), True),
      CandidateCost.instanced = Just (KeywordInstance.Granted (ObjectId.MkObjectId 12) (Timestamp.MkTimestamp 99) 1),
      CandidateCost.permittedBy = Just (Keyword.Hexproof (Just (criterion 13))),
      CandidateCost.stated = [sacrifice 15]
    }

freeCast :: FreeCast.FreeCast
freeCast =
  FreeCast.MkFreeCast
    { FreeCast.spells = criterion 8,
      FreeCast.price = PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost []),
      FreeCast.instead = [sacrifice 10],
      FreeCast.amount = Nothing,
      FreeCast.from = Nothing,
      FreeCast.onlyNth = Nothing,
      FreeCast.limit = PermissionLimit.Unlimited,
      FreeCast.asThoughFlash = False
    }

castFromZone :: CastFromZone.CastFromZone
castFromZone = CastFromZone.MkCastFromZone (Just (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You))) (criterion 2) PermissionLimit.Unlimited PermissionVerb.Play PermissionPool.EveryCard [sacrifice 4] 0 ManaSpending.AsProduced Nothing Nothing TapState.Untapped Nothing Nothing Set.empty False False Nothing False

permission :: ExilePlayPermission.ExilePlayPermission
permission =
  (ExilePlayPermission.defaultValue S.alice o1)
    { ExilePlayPermission.increaseUnless = Just (criterion 2),
      ExilePlayPermission.budget = Just (PlayBudget.MkPlayBudget (PlayAllowance.Plays 2) (Set.fromList [ObjectId.MkObjectId 4, ObjectId.MkObjectId 5]) (Timestamp.MkTimestamp 99)),
      ExilePlayPermission.keywords = [Keyword.Hexproof (Just (criterion 6))],
      ExilePlayPermission.resolution = Just (ObjectId.MkObjectId 8),
      ExilePlayPermission.matching = criterion 9
    }
