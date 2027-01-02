{-# LANGUAGE Safe #-}

-- The object ids an answer to a prompt names, each visited in order through an
-- applicative function: collected with a constant functor, or replaced by the
-- objects standing in their place (CR 400.7).
--
-- Every payload is matched positionally, so a new field is a build error here.
-- An answer naming no object falls to a wildcard, so a new one that names one
-- owes an arm here.
--
-- Unprinted: a chosen activated or mana ability granted with an object baked
-- into its text (Parun.Types.ObjectRef's Specific) would need that text
-- visited. So an ability, a condition, a plot cost, a face-down listing or a
-- card an answer carries is left whole.
module Parun.Engine.ObjectIds where

import qualified Data.Bitraversable as Bitraversable
import qualified Data.Map.Strict as Map
import qualified Parun.Engine.Children as Children
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Action as Action
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FreeCast as FreeCast
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaOption as ManaOption
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.PlayBudget as PlayBudget
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementEntry as ReplacementEntry
import qualified Parun.Types.RerolledDie as RerolledDie
import qualified Parun.Types.Response as Response
import qualified Parun.Types.ShortcutPick as ShortcutPick
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SpendTrigger as SpendTrigger
import qualified Parun.Types.TriggerEntry as TriggerEntry
import qualified Parun.Types.TriggerSource as TriggerSource

-- | Each object an action names, in order, through `f`.
action :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> Action.Action -> f Action.Action
action f chosen = case chosen of
  Action.Play oid face -> (\x -> Action.Play x face) <$> f oid
  Action.Cast oid face facing -> (\x -> Action.Cast x face facing) <$> f oid
  Action.Activate oid ability -> (\x -> Action.Activate x ability) <$> f oid
  Action.ActivateManaAbility oid -> Action.ActivateManaAbility <$> f oid
  Action.TurnFaceUp oid procedure -> (\x -> Action.TurnFaceUp x procedure) <$> f oid
  Action.TurnConspiracyFaceUp oid -> Action.TurnConspiracyFaceUp <$> f oid
  Action.Unlock oid door -> (\x -> Action.Unlock x door) <$> f oid
  Action.DiscardFromHand oid -> Action.DiscardFromHand <$> f oid
  Action.Ignore oid ability -> (\x -> Action.Ignore x ability) <$> f oid
  Action.Plot oid price -> (\x -> Action.Plot x price) <$> f oid
  Action.Foretell oid -> Action.Foretell <$> f oid
  Action.Suspend oid -> Action.Suspend <$> f oid
  Action.PutCompanionIntoHand card -> Action.PutCompanionIntoHand <$> outsideCard f card
  Action.EndEffect paid ended -> Action.EndEffect <$> f paid <*> f ended
  Action.MakeLaterPayment oid stamp -> (\x -> Action.MakeLaterPayment x stamp) <$> f oid
  Action.Perform oid -> Action.Perform <$> f oid
  Action.CastAsAnother oid src -> Action.CastAsAnother <$> f oid <*> f src
  Action.Motivate oid -> Action.Motivate <$> f oid
  Action.SuperHaste oid -> Action.SuperHaste <$> f oid
  Action.RerollShownDie die modifier -> Action.RerollShownDie <$> f die <*> f modifier
  _ -> pure chosen

-- | Each object an answer names, in order, through `f`.
response :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> Response.Response -> f Response.Response
response f answer = case answer of
  Response.ChoseAction x -> fmap Response.ChoseAction (action f x)
  Response.Shuffled x -> fmap Response.Shuffled (traverse f x)
  Response.SelectedAtRandom x -> fmap Response.SelectedAtRandom (f x)
  Response.SelectedTargetAtRandom x -> fmap Response.SelectedTargetAtRandom (recipient f x)
  Response.ChoseDiscard x -> fmap Response.ChoseDiscard (traverse f x)
  Response.ChoseScry x -> fmap Response.ChoseScry (Bitraversable.bitraverse (traverse f) (traverse f) x)
  Response.ChoseSurveil x -> fmap Response.ChoseSurveil (Bitraversable.bitraverse (traverse f) (traverse f) x)
  Response.ChoseFateseal x -> fmap Response.ChoseFateseal (Bitraversable.bitraverse (traverse f) (traverse f) x)
  Response.ChoseManaSource x -> fmap Response.ChoseManaSource (traverse f x)
  Response.ChoseExtraManaSource x -> fmap Response.ChoseExtraManaSource (traverse f x)
  Response.ChoseManaYield x -> fmap Response.ChoseManaYield (manaOption f x)
  Response.ChoseManaToSpend x -> fmap Response.ChoseManaToSpend (manaUnit f x)
  Response.ChoseManaSpentOnX x -> fmap Response.ChoseManaSpentOnX (mana f x)
  Response.ChoseProliferation x -> fmap Response.ChoseProliferation (Bitraversable.bitraverse (Children.traverseSet f) pure x)
  Response.ChoseRingBearer x -> fmap Response.ChoseRingBearer (f x)
  Response.ChoseBolster x -> fmap Response.ChoseBolster (f x)
  Response.ChoseAmass x -> fmap Response.ChoseAmass (f x)
  Response.ChoseBlight x -> fmap Response.ChoseBlight (f x)
  Response.ChoseBehold x -> fmap Response.ChoseBehold (f x)
  Response.ChoseCounterRemoval x -> fmap Response.ChoseCounterRemoval (f x)
  Response.ChoseCounterRemovalAmong x -> fmap Response.ChoseCounterRemovalAmong (entries f pure x)
  Response.ChoseCounterRemovalAtLeast x -> fmap Response.ChoseCounterRemovalAtLeast (entries f pure x)
  Response.ChoseCounterRemovalUpTo x -> fmap Response.ChoseCounterRemovalUpTo (entries f pure x)
  Response.ChoseDistribution x -> fmap Response.ChoseDistribution (entries f pure x)
  Response.ChoseDivision x -> fmap Response.ChoseDivision (entries (recipient f) pure x)
  Response.ChoseMixedCounterRemoval x -> fmap Response.ChoseMixedCounterRemoval (entries f pure x)
  Response.ChoseVote x -> fmap Response.ChoseVote (traverse (traverse f) x)
  Response.ChoseDamageSource x -> fmap Response.ChoseDamageSource (f x)
  Response.ChoseDistributedMovedCounters spread x -> fmap (Response.ChoseDistributedMovedCounters spread) (entries f pure x)
  Response.ChoseCardInGraveyard x -> fmap Response.ChoseCardInGraveyard (f x)
  Response.ChoseCardInHand x -> fmap Response.ChoseCardInHand (f x)
  Response.ChoseCardFromAmong x -> fmap Response.ChoseCardFromAmong (f x)
  Response.ChoseCardsFromAmong x -> fmap Response.ChoseCardsFromAmong (Children.traverseSet f x)
  Response.ChoseCardsInHand x -> fmap Response.ChoseCardsInHand (Children.traverseSet f x)
  Response.ChoseCardsInGraveyards x -> fmap Response.ChoseCardsInGraveyards (Children.traverseSet f x)
  Response.ChoseCompanion x -> fmap Response.ChoseCompanion (traverse (outsideCard f) x)
  Response.ChoseFromOutsideTheGame x -> fmap Response.ChoseFromOutsideTheGame (traverse (outsideCard f) x)
  Response.ChoseLegend x -> fmap Response.ChoseLegend (f x)
  Response.DeclaredAttackers x -> fmap Response.DeclaredAttackers (traverse f x)
  Response.ChoseAttackTarget x -> fmap Response.ChoseAttackTarget (attackTarget f x)
  Response.DeclaredBands x -> fmap Response.DeclaredBands (traverse (Children.traverseSet f) x)
  Response.DeclaredBlockers x -> fmap Response.DeclaredBlockers (entries f (Children.traverseSet f) x)
  Response.DividedPiles x -> fmap Response.DividedPiles (traverse (Children.traverseSet f) x)
  Response.AssignedCombatDamage x -> fmap Response.AssignedCombatDamage (entries (recipient f) pure x)
  Response.ChoseTargets x -> fmap Response.ChoseTargets (traverse (Children.traverseSet (recipient f)) x)
  Response.Searched x -> fmap Response.Searched (traverse f x)
  Response.CastWhileSearched x -> fmap Response.CastWhileSearched (traverse (offer f) x)
  Response.ActivatedWhileSearching x -> fmap Response.ActivatedWhileSearching (traverse f x)
  Response.ChoseCopyTarget x -> fmap Response.ChoseCopyTarget (traverse f x)
  Response.ChoseDredge x -> fmap Response.ChoseDredge (traverse (Bitraversable.bitraverse f pure) x)
  Response.ChoseRevealOnEntry x -> fmap Response.ChoseRevealOnEntry (traverse f x)
  Response.ChoseEnlist x -> fmap Response.ChoseEnlist (traverse f x)
  Response.ChoseEncode x -> fmap Response.ChoseEncode (traverse f x)
  Response.ChoseRerolledDie x ->
    let within die = case die of
          RerolledDie.Shown oid -> fmap RerolledDie.Shown (f oid)
          RerolledDie.FurtherOut _ _ -> pure die
     in fmap Response.ChoseRerolledDie (traverse within x)
  Response.ChoseLoopMembers x -> fmap Response.ChoseLoopMembers (Children.traverseSet (recipient f) x)
  Response.ChoseSacrifices x -> fmap Response.ChoseSacrifices (Children.traverseSet f x)
  Response.ChoseExilesFromGraveyard x -> fmap Response.ChoseExilesFromGraveyard (Children.traverseSet f x)
  Response.ChoseMaterials x -> fmap Response.ChoseMaterials (Children.traverseSet f x)
  Response.ChoseTaps x -> fmap Response.ChoseTaps (Children.traverseSet f x)
  Response.ChoseReturns x -> fmap Response.ChoseReturns (Children.traverseSet f x)
  Response.ChoseExiles x -> fmap Response.ChoseExiles (Children.traverseSet f x)
  Response.ChoseAnyNumberOfPermanents x -> fmap Response.ChoseAnyNumberOfPermanents (Children.traverseSet f x)
  Response.ChoseAnyNumberToDiscard x -> fmap Response.ChoseAnyNumberToDiscard (Children.traverseSet f x)
  Response.ChoseCranks x -> fmap Response.ChoseCranks (Children.traverseSet f x)
  Response.ChosePileSplit x -> fmap Response.ChosePileSplit (Children.traverseSet f x)
  Response.ChoseUntaps x -> fmap Response.ChoseUntaps (Children.traverseSet f x)
  Response.ChosePile x -> fmap Response.ChosePile (Children.traverseSet f x)
  Response.ChoseReveals x -> fmap Response.ChoseReveals (Children.traverseSet f x)
  Response.ChosePermanent x -> fmap Response.ChosePermanent (f x)
  Response.ChoseAttachment x -> fmap Response.ChoseAttachment (f x)
  Response.ChoseCost x -> fmap Response.ChoseCost (candidateCost f x)
  Response.ChosePlayPermission x -> fmap Response.ChosePlayPermission (traverse (Bitraversable.bitraverse f (castFromZone f)) x)
  Response.ChoseHeldPermission x -> fmap Response.ChoseHeldPermission (traverse (permission f) x)
  Response.PutOnBottom x -> fmap Response.PutOnBottom (traverse f x)
  Response.TookMulliganAction x -> fmap Response.TookMulliganAction (traverse (Bitraversable.bitraverse f pure) x)
  Response.TookOpeningHandAction x -> fmap Response.TookOpeningHandAction (traverse (Bitraversable.bitraverse f pure) x)
  Response.TookDeckAction x -> fmap Response.TookDeckAction (traverse (Bitraversable.bitraverse f pure) x)
  Response.ChoseOfferedCastSpell x -> fmap Response.ChoseOfferedCastSpell (offer f x)
  Response.AnnouncedSplice x -> fmap Response.AnnouncedSplice (traverse f x)
  Response.ChoseTimeTravel x -> fmap Response.ChoseTimeTravel (entries f pure x)
  _ -> pure answer

pick :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> ShortcutPick.ShortcutPick -> f ShortcutPick.ShortcutPick
pick f chosen =
  let triggerSource source = case source of
        TriggerSource.OfObject oid -> fmap TriggerSource.OfObject (f oid)
        TriggerSource.Sourceless -> pure source
   in case chosen of
        ShortcutPick.Triggers triggers -> fmap ShortcutPick.Triggers (traverse (\entry -> fmap (\x -> entry {TriggerEntry.source = x}) (triggerSource (TriggerEntry.source entry))) triggers)
        ShortcutPick.Replacement entry -> fmap (\x -> ShortcutPick.Replacement entry {ReplacementEntry.source = x}) (f (ReplacementEntry.source entry))
        ShortcutPick.Recipients xs -> fmap ShortcutPick.Recipients (traverse (recipient f) xs)
        ShortcutPick.Objects xs -> fmap ShortcutPick.Objects (traverse f xs)
        _ -> pure chosen

-- | A map's keys and values, each through a visitor; entries whose keys are
-- mapped together keep the last.
entries :: (Applicative f, Ord k) => (k -> f k) -> (a -> f a) -> Map.Map k a -> f (Map.Map k a)
entries onKey onValue = fmap Map.fromList . traverse (Bitraversable.bitraverse onKey onValue) . Map.toList

recipient :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> Recipient.Recipient -> f Recipient.Recipient
recipient f chosen = case chosen of
  Recipient.ToCreature oid -> Recipient.ToCreature <$> f oid
  Recipient.ToPlaneswalker oid -> Recipient.ToPlaneswalker <$> f oid
  Recipient.ToBattle oid -> Recipient.ToBattle <$> f oid
  Recipient.ToObject oid -> Recipient.ToObject <$> f oid
  _ -> pure chosen

attackTarget :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> AttackTarget.AttackTarget -> f AttackTarget.AttackTarget
attackTarget f target = case target of
  AttackTarget.OfPlayer _ -> pure target
  AttackTarget.OfPlaneswalker oid -> AttackTarget.OfPlaneswalker <$> f oid
  AttackTarget.OfBattle oid -> AttackTarget.OfBattle <$> f oid

outsideCard :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> OutsideCard.OutsideCard -> f OutsideCard.OutsideCard
outsideCard f card = case card of
  OutsideCard.InPool _ -> pure card
  OutsideCard.InAnotherGame oid -> OutsideCard.InAnotherGame <$> f oid

offer :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> (ObjectId.ObjectId, CardName.CardName, Facing.Facing) -> f (ObjectId.ObjectId, CardName.CardName, Facing.Facing)
offer f (oid, face, facing) = (\x -> (x, face, facing)) <$> f oid

candidateCost :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> CandidateCost.CandidateCost -> f CandidateCost.CandidateCost
candidateCost f (CandidateCost.MkCandidateCost named price reductions instantSpeed arms printedAlternative granted windowIf spendOnly entersWith instanced printedChoices prototyped permittedBy stated additionArms alternative additional) =
  (\named' price' granted' instanced' permittedBy' -> CandidateCost.MkCandidateCost named' price' reductions instantSpeed arms printedAlternative granted' windowIf spendOnly entersWith instanced' printedChoices prototyped permittedBy')
    <$> traverse (keyword f) named
    <*> cost f price
    <*> traverse (\(permitted, components, spent, once) -> (\components' spent' -> (permitted, components', spent', once)) <$> traverse (component f) components <*> traverse (Bitraversable.bitraverse f (freeCast f)) spent) granted
    <*> traverse (keywordInstance f) instanced
    <*> traverse (keyword f) permittedBy
    <*> traverse (component f) stated
    <*> traverse (\(source, controller, name) -> (\source' -> (source', controller, name)) <$> f source) additionArms
    <*> pure alternative
    <*> pure additional

freeCast :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> FreeCast.FreeCast -> f FreeCast.FreeCast
freeCast f (FreeCast.MkFreeCast spells price instead amount from onlyNth limit asThoughFlash) =
  (\spells' instead' -> FreeCast.MkFreeCast spells' price instead' amount from onlyNth limit asThoughFlash) <$> criterion f spells <*> traverse (component f) instead

castFromZone :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> CastFromZone.CastFromZone -> f CastFromZone.CastFromZone
castFromZone f (CastFromZone.MkCastFromZone from matching limit verb pool additionalCosts reduction spending alternativeCost entersWith spellEnters exiledInstead amount creatureTypes outsideTheGame asThoughYours spendOnly intoCommanderGames) =
  (\matching' additionalCosts' -> CastFromZone.MkCastFromZone from matching' limit verb pool additionalCosts' reduction spending alternativeCost entersWith spellEnters exiledInstead amount creatureTypes outsideTheGame asThoughYours spendOnly intoCommanderGames)
    <$> criterion f matching
    <*> traverse (component f) additionalCosts

permission :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> ExilePlayPermission.ExilePlayPermission -> f ExilePlayPermission.ExilePlayPermission
permission f (ExilePlayPermission.MkExilePlayPermission player source duration spending alternativeCost condition origin verb increase increaseUnless landEnters spellEnters budget keywords resolution matching) =
  (\source' until' increaseUnless' budget' keywords' -> ExilePlayPermission.MkExilePlayPermission player source' until' spending alternativeCost condition origin verb increase increaseUnless' landEnters spellEnters budget' keywords')
    <$> f source
    <*> expiry f duration
    <*> traverse (criterion f) increaseUnless
    <*> traverse (playBudget f) budget
    <*> traverse (keyword f) keywords
    <*> traverse f resolution
    <*> criterion f matching

playBudget :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> PlayBudget.PlayBudget -> f PlayBudget.PlayBudget
playBudget f (PlayBudget.MkPlayBudget remaining covers granted) = (\covers' -> PlayBudget.MkPlayBudget remaining covers' granted) <$> Children.traverseSet f covers

manaOption :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> ManaOption.ManaOption -> f ManaOption.ManaOption
manaOption f (ManaOption.MkManaOption price restrictions ability yield steps chooser) =
  (\price' yield' steps' -> ManaOption.MkManaOption price' restrictions ability yield' steps' chooser)
    <$> cost f price
    <*> traverse (mana f) yield
    <*> traverse (traverse (traverse (mana f))) steps

mana :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> Mana.Mana -> f Mana.Mana
mana f (Mana.MkMana units) = Mana.MkMana <$> traverse (manaUnit f) units

manaUnit :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> ManaUnit.ManaUnit -> f ManaUnit.ManaUnit
manaUnit f (ManaUnit.MkManaUnit manaType tags retention restrictions rider spendTrigger sourceChoices sourceLastExiled sourceWatermarks producer undecided) =
  (\spendTrigger' sourceChoices' sourceLastExiled' producer' -> ManaUnit.MkManaUnit manaType tags retention restrictions rider spendTrigger' sourceChoices' sourceLastExiled' sourceWatermarks producer' undecided)
    <$> traverse (spendTriggered f) spendTrigger
    <*> traverse (chosenBySource f) sourceChoices
    <*> traverse f sourceLastExiled
    <*> traverse f producer

spendTriggered :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> SpendTrigger.SpendTrigger -> f SpendTrigger.SpendTrigger
spendTriggered f (SpendTrigger.MkSpendTrigger casts activations spender ability source controller duration) =
  (\casts' source' -> SpendTrigger.MkSpendTrigger casts' activations spender ability source' controller) <$> criterion f casts <*> f source <*> traverse (expiry f) duration

chosenBySource :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> SourceChoices.SourceChoices -> f SourceChoices.SourceChoices
chosenBySource f (SourceChoices.MkSourceChoices names colors subtype cardType number printed acquired resolution) =
  SourceChoices.MkSourceChoices names colors subtype cardType number printed <$> acquisition f acquired <*> traverse f resolution

acquisition :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> Acquisition.Acquisition -> f Acquisition.Acquisition
acquisition f acquired = case acquired of
  Acquisition.Own -> pure acquired
  Acquisition.Copied _ -> pure acquired
  Acquisition.Lent lenders -> Acquisition.Lent <$> traverse f lenders

expiry :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> Expiry.Expiry -> f Expiry.Expiry
expiry f =
  Children.expiryChildren
    Children.storedLeaves
      { Children.storedCost = cost f,
        Children.storedDurationEvent = Children.durationEventChildren Children.durationLeaves {Children.durationFilter = criterion f, Children.durationObject = f},
        Children.storedObject = f
      }

keywordInstance :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> KeywordInstance.KeywordInstance -> f KeywordInstance.KeywordInstance
keywordInstance f instanced = case instanced of
  KeywordInstance.Own _ -> pure instanced
  KeywordInstance.Granted source stamp n -> (\x -> KeywordInstance.Granted x stamp n) <$> f source

-- | CR 702.119c's chosen creature among them: emerge's candidate names it in
-- its sacrifice.
cost :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> Cost.Cost Keyword.Keyword -> f (Cost.Cost Keyword.Keyword)
cost f = Children.costChildren (costVisitors f)

component :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> CostComponent.CostComponent Keyword.Keyword -> f (CostComponent.CostComponent Keyword.Keyword)
component f = Children.costComponentChildren (costVisitors f)

costVisitors :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> Children.CostChildren Keyword.Keyword f
costVisitors f = Children.costLeaves {Children.costFilter = criterion f, Children.costCounterKind = counterKind f}

keyword :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> Keyword.Keyword -> f Keyword.Keyword
keyword f =
  Children.keywordChildren
    Children.keywordLeaves
      { Children.keywordFilter = criterion f,
        Children.keywordCost = cost f,
        Children.keywordNested = keyword f,
        Children.keywordCounterKind = counterKind f
      }

counterKind :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> CounterKind.CounterKind Keyword.Keyword -> f (CounterKind.CounterKind Keyword.Keyword)
counterKind f = Children.counterKindChildren Children.leaves {Children.keyword = keyword f}

-- | The objects a filter names outright (Parun.Types.Filter's IsObject).
criterion :: (Applicative f) => (ObjectId.ObjectId -> f ObjectId.ObjectId) -> Filter.Filter Keyword.Keyword -> f (Filter.Filter Keyword.Keyword)
criterion f = Children.filterChildren (Children.descending (criterion f)) {Children.keyword = keyword f, Children.object = f}
