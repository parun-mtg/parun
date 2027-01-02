{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- | What a prompt offers, in the one spelling both the line protocol and a
-- scenario's Prompt view read: the line protocol names objects by id, a
-- scenario by label, each through its own 'Reply.Namer'.
module Parun.Scenario.PromptOffer where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Codec.AbilityName as Codec.AbilityName
import qualified Parun.Codec.Card as Codec.Card
import qualified Parun.Codec.CardName as Codec.CardName
import qualified Parun.Codec.CardType as Codec.CardType
import qualified Parun.Codec.CombatDamageOption as Codec.CombatDamageOption
import qualified Parun.Codec.Cost as Codec.Cost
import qualified Parun.Codec.CostComponent as Codec.CostComponent
import qualified Parun.Codec.EntryOption as Codec.EntryOption
import qualified Parun.Codec.Filter as Codec.Filter
import qualified Parun.Codec.GameEvent as Codec.GameEvent
import qualified Parun.Codec.GrantedAbility as Codec.GrantedAbility
import qualified Parun.Codec.Keyword as Codec.Keyword
import qualified Parun.Codec.LibraryPosition as Codec.LibraryPosition
import qualified Parun.Codec.ManaCost as Codec.ManaCost
import qualified Parun.Codec.ManaSymbol as Codec.ManaSymbol
import qualified Parun.Codec.ManaType as Codec.ManaType
import qualified Parun.Codec.ManaUnit as Codec.ManaUnit
import qualified Parun.Codec.Measure as Codec.Measure
import qualified Parun.Codec.NumberFloor as Codec.NumberFloor
import qualified Parun.Codec.OptionalDecision as Codec.OptionalDecision
import qualified Parun.Codec.OutsideCard as Codec.OutsideCard
import qualified Parun.Codec.Phase as Codec.Phase
import qualified Parun.Codec.Pile as Codec.Pile
import qualified Parun.Codec.PlayerEffect as Codec.PlayerEffect
import qualified Parun.Codec.Reference as Codec.Reference
import qualified Parun.Codec.SlotName as Codec.SlotName
import qualified Parun.Codec.WordFamily as Codec.WordFamily
import qualified Parun.Codec.Zone as Codec.Zone
import qualified Parun.Engine.Action as Engine.Action
import qualified Parun.Engine.AskedOf as AskedOf
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Exile as Exile
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.ObjectIds as ObjectIds
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Resolve as Resolve
import qualified Parun.Engine.Resolve.Slots as Resolve.Slots
import qualified Parun.Engine.Subtype as Subtype
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Extra.Natural as Natural
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Oracle as Oracle
import qualified Parun.Oracle.Effect as Oracle.Effect
import qualified Parun.Oracle.Face as Oracle.Face
import qualified Parun.Oracle.Keyword as Oracle.Keyword
import qualified Parun.Oracle.Replacement as Oracle.Replacement
import qualified Parun.Oracle.Target as Oracle.Target
import qualified Parun.Scenario.Chosen as Chosen
import qualified Parun.Scenario.Offer as Offer
import qualified Parun.Scenario.Prompt as Scenario.Prompt
import qualified Parun.Scenario.Reply as Reply
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Action as Action
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.BallotChoice as BallotChoice
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.BuybackDecision as BuybackDecision
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardTally as CardTally
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CheckAnswer as CheckAnswer
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.CommandZoneDecision as CommandZoneDecision
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CounterSpread as CounterSpread
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.Dividing as Dividing
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.EntwineDecision as EntwineDecision
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.ForageMode as ForageMode
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HandActionIndex as HandActionIndex
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.KnownPrintings as KnownPrintings
import qualified Parun.Types.LandOrNonland as LandOrNonland
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.MoveSpread as MoveSpread
import qualified Parun.Types.MulliganOffer as MulliganOffer
import qualified Parun.Types.MutateSide as MutateSide
import qualified Parun.Types.NewWord as NewWord
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OpenThrow as OpenThrow
import qualified Parun.Types.OpponentPurpose as OpponentPurpose
import qualified Parun.Types.OptionalCostSource as OptionalCostSource
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.OutsideObject as OutsideObject
import qualified Parun.Types.Parity as Parity
import qualified Parun.Types.PayOffer as PayOffer
import qualified Parun.Types.PayerAnswer as PayerAnswer
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PileDraw as PileDraw
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementEntry as ReplacementEntry
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SearchPlace as SearchPlace
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.ShortcutAnswer as ShortcutAnswer
import qualified Parun.Types.ShortcutPass as ShortcutPass
import qualified Parun.Types.ShortcutPick as ShortcutPick
import qualified Parun.Types.ShortcutPoint as ShortcutPoint
import qualified Parun.Types.ShortcutProposal as ShortcutProposal
import qualified Parun.Types.ShortcutStep as ShortcutStep
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.StackTop as StackTop
import qualified Parun.Types.StatedEffect as StatedEffect
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.Subtype as Subtype.Type
import qualified Parun.Types.TallyShare as TallyShare
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.ThrowResult as ThrowResult
import qualified Parun.Types.ThrownBeside as ThrownBeside
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerEntry as TriggerEntry
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Visibility as Visibility.Type
import qualified Parun.Types.Zone as Zone

-- | What a prompt offers, in its answer's vocabulary, with what the game
-- tells the seat about each option.
--
-- Every prompt not listed here sends null: Concede, which the client answers
-- from its seat's standing choice, and the random prompts no seat answers,
-- which are never sent. RollDie, RandomNumber and RandomClause are never sent
-- either; a scenario reads them.
offerOf :: Reply.Namer -> GameState.GameState -> Prompt.Prompt r -> R.Reply
offerOf namer gs prompt = case prompt of
  -- What passing gives up is marked, for a client's reminder.
  Prompt.ChooseAction _ pid offered ->
    let lapsing = Engine.Action.lapsing pid gs offered
        marked action = case Offer.offer namer gs action of
          R.Object pairs | Set.member action lapsing -> R.Object (pairs <> [(Text.pack "lapses", R.Boolean True)])
          shown -> shown
     in R.Array (fmap marked offered)
  Prompt.DeclareMulligan _ _ offer ->
    fields [("taken", natural (MulliganOffer.taken offer)), ("bottom", natural (MulliganOffer.bottomCount offer))]
  Prompt.Bottom _ _ from count -> fields [("from", objects namer from), ("count", natural count)]
  Prompt.ChooseDiscard _ _ from count earlier -> fields [("from", objects namer from), ("count", natural count), ("earlier", Reply.encode (Reply.seqOf (Reply.pairOf Reply.player (Reply.setOf Reply.object))) namer earlier)]
  -- CR 404.3: the batch, from the top down as it would land.
  Prompt.ArrangeGraveyardCards _ _ batch -> fields [("from", objects namer batch)]
  -- CR 508.1d / 509.1c: the creatures a requirement of their own names that
  -- every declaration the rules let stand holds, for a client's warning,
  -- listed only where there is one.
  Prompt.DeclareAttackers _ pid attackers -> fields ([("attackers", objects namer attackers)] <> requiredOf namer attackers (Combat.attackersRequired pid gs))
  -- CR 509.1b: each blocker beside the attackers it may block.
  Prompt.DeclareBlockers _ pid blockers attackers -> fields ([("blockers", Reply.encode (Reply.list (Reply.pairOf Reply.object (Reply.list Reply.object))) namer blockers), ("attackers", objects namer attackers)] <> requiredOf namer (fmap fst blockers) (Combat.blockersRequired pid gs))
  Prompt.DividePiles _ _ creatures count -> fields [("from", objects namer creatures), ("count", natural count)]
  Prompt.ChooseTargets _ _ source slots ->
    fields
      ( [ ("source", object namer source),
          ("slots", Reply.encode (Reply.mapOf (Reply.viaCodec Codec.SlotName.codec) (Reply.pairOf Reply.natural (Reply.setOf Reply.recipient))) namer slots)
        ]
          -- The slots whose "may" is asked as the object resolves.
          <> do
            let optional = optionalSlots gs source (Map.keys slots)
            Monad.guard (not (Foldable.null optional))
            [("optional", Reply.encode (Reply.list (Reply.viaCodec Codec.SlotName.codec)) namer optional)]
          -- CR 406.4: each pile offered, by the number the seats' views give it
          -- (ObjectView.faceDownPile).
          <> do
            let offered = Set.fromList (do (_, legal) <- Map.elems slots; Recipient.ToPile draw <- Set.toList legal; pure (PileDraw.pile draw))
                piles = Map.toList (Map.restrictKeys (Exile.pileNumbers gs) offered)
            Monad.guard (not (Foldable.null piles))
            [("piles", Reply.encode (Reply.list (Reply.pairOf (Reply.viaCodec Codec.Pile.codec) Reply.natural)) namer piles)]
      )
  Prompt.ChooseManaSource _ payer cost sources _ ->
    fields
      ( [("payer", Reply.encode Reply.player namer payer), ("cost", Reply.encode (Reply.viaCodec Codec.ManaCost.codec) namer cost), ("sources", manaSources namer gs sources)]
          <> do
            let keywords = substitutingKeywords gs payer cost
            Monad.guard (not (Foldable.null keywords))
            [("substitutes", Reply.encode (Reply.list (Reply.viaCodec Codec.Keyword.codec)) namer keywords)]
      )
  Prompt.ChooseExtraManaSource _ _ sources -> fields [("sources", manaSources namer gs sources)]
  -- CR 734.1: the sources of the one activation asked about.
  Prompt.ReverseManaAbilities _ _ sources -> fields [("sources", objects namer (NonEmpty.toList sources))]
  -- CR 601.2b / 702.51a: each candidate's cost and, beside it, the keyword
  -- that offered it (CR 702.152a) or null; CR 101.4b: what earlier payers
  -- answered. CR 603.7g: the delayed ability the card's own permission has each create or
  -- null, where one does. CR 118.9: the object whose budgeted grant each spends or null, where
  -- one does. CR 719.3: whether each casts the card prototyped, where some
  -- keyword but prototype offers a prototyped one. CR 702.152b: the object whose effect granted the keyword instance
  -- offering each or null, where only that tells two apart.
  Prompt.ChooseCost _ _ source candidates earlier _ ->
    fields
      ( [ ("source", object namer source),
          ("costs", Reply.encode (Reply.list (Reply.viaCodec (Codec.Cost.codec Codec.Keyword.codec))) namer (fmap CandidateCost.cost candidates)),
          ("keywords", Reply.encode (Reply.list (Reply.maybeOf (Reply.viaCodec Codec.Keyword.codec))) namer (fmap CandidateCost.keyword candidates)),
          ("earlier", payerAnswers namer earlier)
        ]
          <> ( do
                 Monad.guard (Foldable.any (Maybe.isJust . CandidateCost.arms) candidates)
                 [("arming", Reply.encode (Reply.list (Reply.maybeOf (Reply.viaCodec Codec.AbilityName.codec))) namer (fmap CandidateCost.arms candidates))]
             )
          <> (Monad.guard (Foldable.any (Maybe.isJust . CandidateCost.spends) candidates) *> [("spending", Reply.encode (Reply.list (Reply.maybeOf Reply.object)) namer (fmap (fmap fst . CandidateCost.spends) candidates))])
          <> ( let apart candidate = Foldable.any (\prototype -> CandidateCost.keyword candidate /= Just (Keyword.Type.Prototype prototype)) (CandidateCost.prototyped candidate)
                in Monad.guard (Foldable.any apart candidates) *> [("prototyped", Reply.encode (Reply.list (Reply.viaCodec Common.boolean)) namer (fmap (Maybe.isJust . CandidateCost.prototyped) candidates))]
             )
          <> ( let granter which = case which of
                     KeywordInstance.Granted src _ _ -> Just src
                     KeywordInstance.Own _ -> Nothing
                   alike = fmap (\candidate -> candidate {CandidateCost.instanced = Nothing}) candidates
                in Monad.guard (Foldable.length (ListUtils.nubOrd alike) < Foldable.length alike)
                     *> [("granters", Reply.encode (Reply.list (Reply.maybeOf Reply.object)) namer (fmap (granter Monad.<=< CandidateCost.instanced) candidates))]
             )
      )
  Prompt.PayLifeForMana _ _ life mana -> fields [("life", natural life), ("mana", Reply.encode (Reply.viaCodec Codec.ManaType.codec) namer mana)]
  Prompt.ChooseManaYield _ _ source options -> fields [("source", object namer source), ("yields", Reply.encode (Reply.list (Reply.list (Reply.viaCodec Codec.ManaType.codec))) namer (fmap (fmap ManaUnit.manaType . Production.yieldUnits) (Foldable.toList options)))]
  Prompt.ChooseManaSpentOnX _ _ source shares -> fields [("source", object namer source), ("shares", Reply.encode (Reply.list (Reply.list (Reply.viaCodec Codec.ManaType.codec))) namer (fmap (fmap ManaUnit.manaType . Mana.Type.unwrap) (Foldable.toList shares)))]
  Prompt.ChooseX _ _ source variable least greatest ->
    fields
      ( [("source", object namer source), ("variable", Reply.encode (Reply.viaCodec Codec.SlotName.codec) namer variable), ("least", natural least)] <> do
          Just most <- [greatest]
          pure ("greatest", natural most)
      )
  Prompt.ChooseNumber _ _ source least meaning most except ->
    fields
      ( [("source", object namer source), ("least", natural least), ("floor", Reply.encode (Reply.viaCodec Codec.NumberFloor.codec) namer meaning)]
          <> do
            Just greatest <- [most]
            pure ("greatest", natural greatest)
          <> (Monad.guard (not (Set.null except)) *> [("except", Reply.encode (Reply.list Reply.natural) namer (Set.toAscList except))])
      )
  -- CR 601.2b / 702.33a / 118.8b: the keyword paid, or the index of the
  -- face's printed optional cost, from none to its limit where it has one.
  Prompt.ChooseKicker _ _ source offered _ limit ->
    fields
      ( [("source", object namer source), costNamed namer offered, ("least", natural 0)] <> do
          Just most <- [limit]
          pure ("greatest", natural most)
      )
  -- CR 702.132a / 118.3: from none to what the assisting player's pool pays.
  Prompt.ChooseAssistAmount _ _ source most -> fields [("source", object namer source), ("least", natural 0), ("greatest", natural most)]
  -- CR 107.14 / 118.3: from none to the player's energy.
  Prompt.ChoosePaidEnergy _ _ source most -> fields [("source", object namer source), ("least", natural 0), ("greatest", natural most)]
  -- CR 715.3b: from one to the final chapter.
  Prompt.ChooseReadAheadChapter _ _ source final -> fields [("source", object namer source), ("least", natural 1), ("greatest", natural final)]
  -- CR 706.2b: the results in roll order and the amount, each die moved
  -- each way offered, then none; each option but none as its result, way and amount.
  Prompt.AdjustDieRoll _ _ results amount ways cost ->
    let shown = either (snd . thrown . ThrowResult.PlanarDieCameUp) R.Number
        adjustments = NonEmpty.toList ways
     in choosing
          namer
          prompt
          "options"
          Nothing
          ( [("results", R.Array (fmap shown (NonEmpty.toList results))), ("amount", natural amount), ("entries", R.Array (do result <- NonEmpty.toList results; adjustment <- adjustments; pure (fields [("result", shown result), ("adjustment", R.Text (Text.pack (show adjustment))), ("amount", natural amount)])))] <> thrownBeside namer gs <> do
              Just c <- [cost]
              pure ("cost", payment namer c)
          )
          ( fmap
              Just
              ( do
                  index <- zipWith const [0 ..] (NonEmpty.toList results)
                  adjustment <- adjustments
                  pure (index, adjustment)
              )
              <> [Nothing]
          )
  -- CR 706.2: the results in roll order, each given each number, then none; a
  -- number by the characteristic it is, or null for a stored result.
  Prompt.SwapDieRoll _ _ source results numbers ->
    let pairs = (,) <$> zip [0 ..] (NonEmpty.toList results) <*> zip [0 ..] (NonEmpty.toList numbers)
        entry ((_, result), (_, (measure, number))) = fields [("result", R.Number result), ("number", R.Number number), ("of", maybe R.Null (Reply.encode (Reply.viaCodec Codec.Measure.codec) namer) measure)]
     in choosing
          namer
          prompt
          "options"
          Nothing
          ([("source", object namer source), ("results", R.Array (fmap R.Number (NonEmpty.toList results))), ("entries", R.Array (fmap entry pairs))] <> thrownBeside namer gs)
          (fmap (\((index, _), (which, _)) -> Just (index, which)) pairs <> [Nothing])
  -- CR 101.4b: what earlier seats answered to the same "may".
  Prompt.ChooseOptional _ _ source _ _ earlier -> fields [("source", object namer source), ("earlier", Reply.encode (Reply.seqOf (Reply.pairOf Reply.player (Reply.viaCodec Codec.OptionalDecision.codec))) namer earlier)]
  Prompt.ChooseGuess _ _ source proposition -> fields [("source", object namer source), ("proposition", Reply.encode (Reply.viaCodec (Codec.Filter.codec Codec.Keyword.codec)) namer proposition)]
  Prompt.AssignCombatDamage _ _ source lethal paid hint total ->
    fields [("source", object namer source), ("lethal", Reply.encode (Reply.mapOf Reply.recipient Reply.natural) namer lethal), ("paid", Reply.encode (Reply.mapOf Reply.recipient Reply.natural) namer paid), ("hint", Reply.encode (Reply.mapOf Reply.recipient Reply.natural) namer hint), ("total", natural total)]
  Prompt.ChooseCombatDamageOption _ _ source option -> fields [("source", object namer source), ("option", Reply.encode (Reply.viaCodec Codec.CombatDamageOption.codec) namer option)]
  -- CR 118.12 / 101.4b: the cost, and what earlier payers answered; CR
  -- 608.2f / 608.2c: the member or number a loop's offer is for, where it is
  -- one.
  Prompt.ChooseToPay _ _ source offer cost earlier ->
    fields
      ( [("source", object namer source), ("cost", payment namer cost), ("earlier", payerAnswers namer earlier)] <> case offer of
          PayOffer.ForMember member -> [("member", Reply.encode Reply.recipient namer member)]
          PayOffer.ForNumber number -> [("number", natural number)]
          _ -> []
      )
  Prompt.ChooseDivision _ _ source dividing targets ->
    fields
      ( [("source", object namer source), ("targets", Reply.encode (Reply.list Reply.recipient) namer (NonEmpty.toList targets))]
          <> case dividing of
            Dividing.Total total -> [("total", natural total)]
            Dividing.UpTo total -> [("most", natural total)]
            Dividing.Parts parts -> [("parts", Reply.encode (Reply.list Reply.natural) namer (NonEmpty.toList parts))]
      )
  -- CR 615.7: each event's own amount, the points divided whole among them.
  Prompt.AllocateDamage _ _ source events share -> amounts namer prompt (Just source) [("entries", R.Array (fmap (damageEvent namer) events))] (Just share, Just share) (fmap DamageEvent.amount events)
  -- CR 601.2c: each slot's count up to what the board supplies, from its least
  -- where that is above none, beside its legal recipients.
  Prompt.AnnounceTargets _ _ source offers ->
    amounts
      namer
      prompt
      (Just source)
      ( [("recipients", Reply.encode (Reply.mapOf (Reply.viaCodec Codec.SlotName.codec) (Reply.setOf Reply.recipient)) namer (fmap snd offers))]
          <> do
            let floors = Map.filter (> 0) (fmap (TargetCount.least . fst) offers)
            Monad.guard (not (Map.null floors))
            [("floors", Reply.encode (Reply.shapeOf prompt) namer floors)]
      )
      (Nothing, Nothing)
      (fmap (\(count, recipients) -> TargetCount.ceilingOn (Natural.length recipients) count) offers)
  -- CR 118.1 / 601.2h / 608.2d: what each permanent carries, exactly the
  -- count, at least it, or at most it.
  Prompt.ChooseCounterRemovalAmong _ _ source n carried -> amounts namer prompt (Just source) [] (Just n, Just n) carried
  Prompt.ChooseCounterRemovalAtLeast _ _ source n carried -> amounts namer prompt (Just source) [] (Just n, Nothing) carried
  Prompt.ChooseCounterRemovalUpTo _ _ source n carried -> amounts namer prompt (Just source) [] (Nothing, Just n) carried
  -- CR 122.1 / 601.2h: each kind each permanent carries, off one permanent
  -- where the cost says a permanent.
  Prompt.ChooseMixedCounterRemoval _ _ source spread n carried earlier ->
    let told = Monad.guard (not (Seq.null earlier)) *> [("earlier", Reply.encode (Reply.seqOf (Reply.pairOf Reply.player (Reply.shapeOf prompt))) namer earlier)]
     in case spread of
          CounterSpread.FromOne -> amounts namer prompt (Just source) (("fromOne", R.Boolean True) : told) (Just n, Just n) carried
          CounterSpread.FromAmong -> amounts namer prompt (Just source) told (Just n, Just n) carried
          CounterSpread.FromAmongAtLeast -> amounts namer prompt (Just source) told (Just n, Nothing) carried
          CounterSpread.FromAmongAtMost -> amounts namer prompt (Just source) told (Nothing, Just n) carried
  -- CR 122.1 / 608.2d: the same for each kind each player carries.
  Prompt.ChoosePlayerCounterRemoval _ _ source spread n carried -> case spread of
    CounterSpread.FromOne -> amounts namer prompt (Just source) [("fromOne", R.Boolean True)] (Just n, Just n) carried
    CounterSpread.FromAmong -> amounts namer prompt (Just source) [] (Just n, Just n) carried
    CounterSpread.FromAmongAtLeast -> amounts namer prompt (Just source) [] (Just n, Nothing) carried
    CounterSpread.FromAmongAtMost -> amounts namer prompt (Just source) [] (Nothing, Just n) carried
  -- CR 122.5: the object the counters move off and onto, and each kind's tally,
  -- at least one in all where the card says one or more.
  Prompt.ChooseMovedCounters _ _ off onto kinds -> amounts namer prompt Nothing [("off", object namer off), ("onto", object namer onto)] (Nothing, Nothing) kinds
  Prompt.ChooseMovedCountersAtLeastOne _ _ off onto kinds -> amounts namer prompt Nothing [("off", object namer off), ("onto", object namer onto)] (Just 1, Nothing) kinds
  -- CR 122.5: each destination may take each kind's whole tally, and under
  -- @"counters"@ the tallies, which each kind's amounts in all stay within.
  Prompt.ChooseDistributedMovedCounters _ _ off spread kinds destinations ->
    let told = [("off", object namer off), ("counters", Reply.encode (Reply.mapOf Reply.counterKind Reply.natural) namer kinds)]
        whole = Foldable.sum kinds
        caps = Map.fromList (fmap (\destination -> (destination, kinds)) (NonEmpty.toList destinations))
     in case spread of
          MoveSpread.AnyNumber -> amounts namer prompt Nothing told (Nothing, Nothing) caps
          MoveSpread.AtLeastOne -> amounts namer prompt Nothing told (Just 1, Nothing) caps
          MoveSpread.Exactly -> amounts namer prompt Nothing told (Just whole, Just whole) caps
          -- CR 609.3: that many of one kind, or its whole tally where fewer.
          MoveSpread.OneKind n -> amounts namer prompt Nothing (told <> [("oneKind", natural n)]) (Nothing, Just n) caps
          MoveSpread.UpToOne -> amounts namer prompt Nothing told (Nothing, Just 1) caps
  -- CR 608.2d: the whole count on any candidate, divided exactly, or CR
  -- 107.1c's none.
  Prompt.ChooseDistribution _ _ source fewest n candidates -> amounts namer prompt (Just source) (Monad.guard (fewest == 0) *> [("orNone", R.Boolean True)]) (Just n, Just n) (Map.fromList (fmap (\candidate -> (candidate, n)) (NonEmpty.toList candidates)))
  -- CR 706.8b: each stored result the object holds, by how many.
  Prompt.ChooseStoredRerolls _ _ source stored -> amounts namer prompt (Just source) [] (Nothing, Nothing) stored
  -- CR 119.7: each candidate beside its life total.
  Prompt.ChooseRedistribution _ _ totals -> fields [("totals", R.Array (fmap (\(pid, life) -> R.Array [Reply.encode Reply.player namer pid, R.Number life]) totals))]
  -- CR 603.3b / 101.4c: each entry as its source and its Oracle text.
  Prompt.OrderTriggers _ _ entries -> R.Array (fmap (triggerEntry namer gs) entries)
  -- CR 601.2h: each pool unit whole, as the answer names it.
  Prompt.ChooseManaToSpend _ _ units -> Reply.encode (Reply.list (Reply.viaCodec Codec.ManaUnit.codec)) namer (NonEmpty.toList units)
  -- CR 701.23a: the searcher looks at the cards searched, so each is named.
  Prompt.Search _ _ cards count -> fields [("from", objects namer cards), ("names", R.Array (fmap (R.Text . snapshotName . (\x -> Projection.project x gs)) cards)), ("count", natural count)]
  Prompt.ChooseConjuredCard _ _ names -> choosing namer prompt "options" Nothing [] (NonEmpty.toList names)
  -- CR 807.5b: the turn markers, by number, whose stacks the seat holds priority for.
  Prompt.ChooseTurnMarker _ _ markers -> choosing namer prompt "options" Nothing [] (NonEmpty.toList markers)
  -- CR 733.2a: each pass, the later step it ends in, if any,
  -- and the most times it may be repeated.
  Prompt.ProposeShortcut _ _ passes ->
    let shown pass = fields (("steps", steps namer gs (ShortcutPass.steps pass)) : foldMap (upTo namer) (ShortcutPass.upTo pass) <> [("most", natural (ShortcutPass.most pass)), ("exhausted", R.Boolean (ShortcutPass.exhausted pass))])
     in fields [("passes", R.Array (fmap shown (NonEmpty.toList passes)))]
  -- CR 733.2b: accepting, then each point it may be stopped at, by its repeat,
  -- counted from one, and how many of that repeat's steps come before it.
  Prompt.ReviewShortcut _ _ proposal points ->
    let place point = [("repeat", natural (ShortcutPoint.lap point)), ("step", natural (ShortcutPoint.step point))]
        stopped (pid, point) = [("stopped", fields (("player", Reply.encode Reply.player namer pid) : place point))]
     in choosing
          namer
          prompt
          "options"
          Nothing
          ( [("proposer", Reply.encode Reply.player namer (ShortcutProposal.proposer proposal)), ("steps", steps namer gs (ShortcutProposal.steps proposal)), ("times", natural (ShortcutProposal.times proposal))]
              <> foldMap (upTo namer) (ShortcutProposal.upTo proposal)
              <> foldMap stopped (ShortcutProposal.stopped proposal)
              <> [("entries", R.Array (R.Null : fmap (fields . place) points))]
          )
          (Nothing : fmap Just points)
  -- CR 608.2f: the flips made at once, and which of them this one is, where
  -- there is more than one.
  Prompt.ChooseCoinResult _ _ faces flips place ->
    let together = if Foldable.length flips > 1 then [("flips", R.Array (fmap (R.Array . fmap (snd . thrown . ThrowResult.CoinCameUp) . snd) flips)), ("place", natural place)] else []
     in choosing namer prompt "options" Nothing (together <> thrownWith namer gs place (fmap fst flips)) (NonEmpty.toList faces)
  Prompt.ChooseDefender _ _ players -> choosing namer prompt "players" Nothing [] (NonEmpty.toList players)
  Prompt.ChooseRingBearer _ _ candidates -> choosing namer prompt "options" Nothing [] (NonEmpty.toList candidates)
  Prompt.ChooseBolster _ _ source candidates -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList candidates)
  Prompt.ChooseAmass _ _ source candidates -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList candidates)
  Prompt.ChooseBlight _ _ source candidates -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList candidates)
  Prompt.ChooseBehold _ _ source candidates -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList candidates)
  -- Every choice of one vote is of one kind (Parun.Types.VoteChoices); then
  -- no ballot where it is offered. The voter is named where another
  -- player chooses their vote (Illusion of Choice, CR 724.1).
  Prompt.ChooseVote _ voter source choices abstain ->
    choosing
      namer
      prompt
      (case NonEmpty.head choices of BallotChoice.ForPlayer _ -> "players"; _ -> "options")
      (Just source)
      (Monad.guard (AskedOf.deciderOf prompt /= Just voter) *> [("voter", Reply.encode Reply.player namer voter)])
      (fmap Just (NonEmpty.toList choices) <> (Monad.guard abstain *> [Nothing]))
  Prompt.ChooseCounterKind _ _ _ kinds -> choosing namer prompt "options" Nothing [] (NonEmpty.toList kinds)
  -- CR 122.5: the object the counters move off, and the one they move onto.
  Prompt.ChooseCounterOrNone _ _ off onto kinds -> choosing namer prompt "options" Nothing (foldMap (\from -> [("off", object namer from)]) off <> [("onto", object namer onto)]) (orNone kinds)
  Prompt.ChooseDamageSource _ _ source candidates -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList candidates)
  -- CR 101.4b: the cards earlier choosers took, beside who took each.
  Prompt.ChooseCardInGraveyard _ _ source cards earlier -> choosing namer prompt "options" (Just source) [("earlier", Reply.encode (Reply.seqOf (Reply.pairOf Reply.player Reply.object)) namer earlier)] (NonEmpty.toList cards)
  Prompt.ChooseCardInHand _ _ source cards -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList cards)
  Prompt.ChooseCardFromAmong _ _ source cards -> choosing namer prompt "options" (Just source) (departed namer gs (NonEmpty.toList cards)) (NonEmpty.toList cards)
  -- CR 309.2a: each dungeon by its printing, and under @"entries"@ its name.
  Prompt.ChooseDungeon _ _ dungeons -> choosing namer prompt "options" Nothing [("entries", R.Array (fmap (R.Text . printingName gs) (NonEmpty.toList dungeons)))] (NonEmpty.toList dungeons)
  Prompt.ChooseSticker _ _ source stickers -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList stickers)
  Prompt.ChooseStickerOrNone _ _ source stickers -> choosing namer prompt "options" (Just source) [] (orNone stickers)
  Prompt.ChooseNamePosition _ _ source positions -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList positions)
  Prompt.ChooseHostAbility _ _ source places -> choosing namer prompt "options" (Just source) (hostTexts gs source) (NonEmpty.toList places)
  -- CR 702.139a: each companion by its card, and under @"entries"@ its name,
  -- then none.
  Prompt.ChooseCompanion _ _ companions -> choosing namer prompt "options" Nothing [("entries", R.Array (fmap (R.Text . outsideName gs) (NonEmpty.toList companions) <> [R.Text (Text.pack "No companion")]))] (orNone companions)
  Prompt.ChooseRoom _ _ source rooms -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList rooms)
  Prompt.ChooseHalf _ _ source names -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList names)
  Prompt.ChooseLegend _ _ source candidates earlier -> choosing namer prompt "options" source [("earlier", checkAnswers namer earlier)] (NonEmpty.toList candidates)
  Prompt.ChooseAttackTarget _ _ attacker targets -> choosing namer prompt "options" (Just attacker) [] (NonEmpty.toList targets)
  -- CR 702.52a: each card beside how many it mills.
  Prompt.ChooseDredge _ _ offers -> choosing namer prompt "options" Nothing [] (orNone offers)
  Prompt.ChooseEnlist _ _ source candidates -> choosing namer prompt "options" (Just source) [] (orNone candidates)
  Prompt.ChooseEncode _ _ source candidates -> choosing namer prompt "options" (Just source) [] (orNone candidates)
  -- CR 608.2d: the throws further out, nearest first, which an option names one
  -- of by its place and that of its die or coin.
  Prompt.ChooseRerolledDie _ _ source candidates ->
    let outer = fmap OpenThrow.showing (drop 1 (Scratch.throwing (GameState.scratch gs)))
     in choosing namer prompt "options" (Just source) ((Monad.guard (not (Foldable.null outer)) *> [("throws", R.Array (fmap (throwShown namer) outer))]) <> departed namer gs (Foldable.concatMap (Maybe.mapMaybe (Recipient.objectOf Monad.<=< fst) . ThrownBeside.results) outer)) (orNone candidates)
  Prompt.ChooseAssistant _ _ source players -> choosing namer prompt "players" (Just source) [] (orNone players)
  Prompt.ChooseCopyTarget _ _ source candidates -> choosing namer prompt "options" (Just source) [] (fmap Just candidates <> [Nothing])
  Prompt.ChooseRevealOnEntry _ _ source cards -> choosing namer prompt "options" (Just source) [] (orNone cards)
  Prompt.ChooseColor _ _ source colors -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList colors)
  Prompt.ChooseDesignation _ _ source designations -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList designations)
  Prompt.ChooseManaType _ _ source types -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList types)
  Prompt.ChooseCombatDamageMeasure _ _ source measures -> choosing namer prompt "options" (Just source) [("entries", R.Array (fmap (\(measure, amount) -> fields [("measure", Reply.encode (Reply.viaCodec Codec.Measure.codec) namer measure), ("amount", natural amount)]) (NonEmpty.toList measures)))] (fmap fst (NonEmpty.toList measures))
  Prompt.ChooseCardType _ _ source types -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList types)
  Prompt.ChooseKeyword _ _ source keywords -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList keywords)
  -- Under @"slot"@, the target slot the opponent will announce (CR 601.7a).
  Prompt.ChooseOpponent _ _ source purpose players ->
    let slotOf x = case x of
          OpponentPurpose.Announces slot -> [("slot", Reply.encode (Reply.viaCodec Codec.SlotName.codec) namer slot)]
          OpponentPurpose.Records _ -> []
     in choosing namer prompt "players" (Just source) (foldMap slotOf purpose) (NonEmpty.toList players)
  Prompt.ChooseProtector _ _ source players earlier -> choosing namer prompt "players" (Just source) [("earlier", checkAnswers namer earlier)] (NonEmpty.toList players)
  Prompt.ChoosePlayer _ _ source players -> choosing namer prompt "players" (Just source) [] (NonEmpty.toList players)
  Prompt.ChooseActivePlayer _ _ players -> choosing namer prompt "players" Nothing [] (NonEmpty.toList players)
  -- CR 101.4b: the objects earlier choosers chose, beside who chose them.
  -- Under @"counterKind"@, where there is one, the kind the pick puts a counter
  -- of (CR 122.6, Exotic Pets).
  Prompt.ChoosePermanent _ _ source candidates earlier forKind -> choosing namer prompt "options" (Just source) ([("earlier", Reply.encode (Reply.seqOf (Reply.pairOf Reply.player (Reply.setOf Reply.object))) namer earlier)] <> fmap (\kind -> ("counterKind", Reply.encode Reply.counterKind namer kind)) (Maybe.maybeToList forKind)) (NonEmpty.toList candidates)
  Prompt.ChooseCounterRemoval _ _ source candidates -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList candidates)
  Prompt.ChooseAttachment _ _ source candidates -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList candidates)
  Prompt.ChooseOfferedCastSpell _ _ offers -> choosing namer prompt "options" Nothing [] (NonEmpty.toList offers)
  Prompt.ChoosePlayPermission _ _ source permissions -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList permissions)
  Prompt.ChooseHeldPermission _ _ source permissions -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList permissions)
  -- CR 601.2b: the symbol announced for, beside each way to pay it.
  Prompt.AnnouncePhyrexianPayment _ _ source symbol payments -> choosing namer prompt "options" (Just source) [("symbol", Reply.encode (Reply.viaCodec Codec.ManaSymbol.codec) namer symbol)] (NonEmpty.toList payments)
  Prompt.AnnounceHybridPayment _ _ source mana payments -> choosing namer prompt "options" (Just source) [("mana", Reply.encode (Reply.viaCodec Codec.ManaType.codec) namer mana)] (NonEmpty.toList payments)
  Prompt.AnnounceHybridHalf _ _ source symbol halves -> choosing namer prompt "options" (Just source) [("symbol", Reply.encode (Reply.viaCodec Codec.ManaSymbol.codec) namer symbol)] (NonEmpty.toList halves)
  Prompt.ChooseHybridHalf _ _ source symbol halves -> choosing namer prompt "options" (Just source) [("symbol", Reply.encode (Reply.viaCodec Codec.ManaSymbol.codec) namer symbol)] (NonEmpty.toList halves)
  Prompt.ChooseReducedCost _ _ source costs -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList costs)
  -- CR 401.4 / 608.2c: from the top inward.
  Prompt.ArrangeLibraryCards _ _ cards -> listing namer "order" Nothing [] (fmap (object namer) cards)
  Prompt.ArrangeHandCards _ _ cards -> listing namer "order" Nothing [] (fmap (object namer) cards)
  -- CR 401.4 / 608.2c: from the end they arrive at inward.
  Prompt.ArrangeLibraryArrivals _ _ end cards -> listing namer "order" Nothing [("end", Reply.encode (Reply.viaCodec Codec.LibraryPosition.codec) namer end)] (fmap (object namer) cards)
  -- CR 613.7m: the first named stamped earliest.
  Prompt.OrderTimestamps _ _ permanents -> listing namer "order" Nothing [] (fmap (object namer) permanents)
  -- CR 605.3: the first named activated first.
  Prompt.OrderActivations _ _ permanents -> listing namer "order" Nothing [] (fmap (object namer) permanents)
  -- CR 616.1 / 101.4c: the first named applies its as-enters replacements first.
  Prompt.OrderEntries _ _ permanents -> listing namer "order" Nothing [] (fmap (object namer) permanents)
  -- CR 713.8a / 731.3a: each component card by name, the first named put into
  -- the zone first.
  Prompt.OrderComponentCards _ _ zone printings -> listing namer "order" Nothing [("zone", Reply.encode (Reply.viaCodec Codec.Zone.codec) namer zone)] (fmap (R.Text . printingName gs) printings)
  -- CR 601.2h: each non-mana instruction, the first named paid first; one
  -- written as several components is the array of them. Where one object's cost
  -- is all of it, that is its source; a combat toll's (CR 508.1j / 509.1f) may
  -- be several permanents', and names each instruction's in turn.
  Prompt.OrderCostComponents _ _ parts ->
    let part = Reply.encode (Reply.viaCodec (Codec.CostComponent.codec Codec.Keyword.codec)) namer
        spelled instruction = case instruction of
          alone NonEmpty.:| [] -> part alone
          several -> R.Array (fmap part (NonEmpty.toList several))
        (source, paidFor) = case Set.toList (Set.fromList (fmap fst parts)) of
          [only] -> (Just only, [])
          _ -> (Nothing, [("paidFor", R.Array (fmap (object namer . fst) parts))])
     in listing namer "order" source paidFor (fmap (spelled . snd) parts)
  -- CR 608.2f / 701.44d / 707.10d: the first named handled first.
  Prompt.OrderForEach _ _ source recipients -> listing namer "order" (Just source) [] (fmap (Reply.encode Reply.recipient namer) recipients)
  -- CR 705.2.
  Prompt.CallCoin _ _ -> choosing namer prompt "options" Nothing (thrownFor namer gs) [CoinFace.Heads, CoinFace.Tails]
  -- CR 701.30c: the seat's own card, every card revealed beside who revealed
  -- it, and (CR 101.4b) where earlier clashers put theirs.
  Prompt.ChooseClash _ _ source card revealed earlier ->
    choosing namer prompt "options" (Just source) [("card", object namer card), ("revealed", Reply.encode (Reply.list (Reply.pairOf Reply.player Reply.object)) namer (NonEmpty.toList revealed)), ("earlier", Reply.encode (Reply.seqOf (Reply.pairOf Reply.player (Reply.viaCodec Codec.LibraryPosition.codec))) namer earlier)] [LibraryPosition.Top, LibraryPosition.Bottom]
  -- CR 608.2d: how many cards stay above the upper option.
  Prompt.ChooseLibraryEnd _ _ source above -> choosing namer prompt "options" (Just source) [("above", natural above)] [LibraryPosition.Top, LibraryPosition.Bottom]
  Prompt.ChooseForage _ _ source -> choosing namer prompt "options" (Just source) [] [ForageMode.ExileCards, ForageMode.SacrificeFood]
  Prompt.ChooseParity _ _ source -> choosing namer prompt "options" (Just source) [] [Parity.Odd, Parity.Even]
  Prompt.ChooseWord _ _ source offered -> choosing namer prompt "options" (Just source) [] (NonEmpty.toList offered)
  -- CR 702.140c: the creature it merges with.
  Prompt.ChooseMutateSide _ _ source onto -> choosing namer prompt "options" (Just source) [("onto", object namer onto)] [MutateSide.Over, MutateSide.Under]
  Prompt.ChooseSide _ _ source onto -> choosing namer prompt "options" (Just source) [("onto", object namer onto)] [SeatSide.Leftward, SeatSide.Rightward]
  Prompt.ChooseBuyback _ _ source cost -> choosing namer prompt "options" (Just source) [("cost", payment namer cost)] [BuybackDecision.BuysBack, BuybackDecision.Declines]
  Prompt.ChooseEntwine _ _ source cost -> choosing namer prompt "options" (Just source) [("cost", payment namer cost)] [EntwineDecision.Entwines, EntwineDecision.Declines]
  Prompt.ReturnCommander _ _ source earlier -> choosing namer prompt "options" (Just source) [("earlier", checkAnswers namer earlier)] [CommandZoneDecision.Returns, CommandZoneDecision.Leaves]
  Prompt.ChooseLandOrNonland _ _ source -> choosing namer prompt "options" (Just source) [] [Just LandOrNonland.Land, Just LandOrNonland.Nonland, Nothing]
  -- Each a yes or no, with what the seat decides about.
  Prompt.ChooseCommandZoneOfferFirst _ _ source -> choosing namer prompt "options" (Just source) [] yesOrNo
  Prompt.ChooseExert _ _ source linked -> choosing namer prompt "options" (Just source) (exertText gs source =<< Maybe.maybeToList linked) yesOrNo
  Prompt.ChooseExplore _ _ source card -> choosing namer prompt "options" (Just source) [("card", object namer card)] yesOrNo
  Prompt.ChoosePayLifeOnEntry _ _ source life -> choosing namer prompt "options" (Just source) [("life", natural life)] yesOrNo
  Prompt.ChoosePutExiledOnEntry _ _ source count -> choosing namer prompt "options" (Just source) [("count", natural count)] yesOrNo
  Prompt.ChooseRedirect _ _ source card -> choosing namer prompt "options" (Just source) [("card", object namer card)] yesOrNo
  -- How many times the body has run.
  Prompt.ChooseRepeat _ _ source times -> choosing namer prompt "options" (Just source) [("times", natural times)] yesOrNo
  Prompt.ChoosePreventionRider _ _ source damagers amount -> choosing namer prompt "options" (Just source) [("damageSources", objects namer (Set.toAscList damagers)), ("amount", natural amount)] yesOrNo
  Prompt.ChoosePrevention _ _ source damager recipient amount -> choosing namer prompt "options" (Just source) [("damageSource", object namer damager), ("recipient", Reply.encode Reply.recipient namer recipient), ("amount", natural amount)] yesOrNo
  Prompt.ChooseRiot _ _ source -> choosing namer prompt "options" (Just source) [] yesOrNo
  Prompt.ChooseSubstitute _ _ source -> choosing namer prompt "options" (Just source) (thrownFor namer gs) yesOrNo
  Prompt.ChooseTribute _ _ source count -> choosing namer prompt "options" (Just source) [("count", natural count)] yesOrNo
  Prompt.ChooseTurnUpAttachment _ _ source -> choosing namer prompt "options" (Just source) [] yesOrNo
  Prompt.ChooseUnleash _ _ source -> choosing namer prompt "options" (Just source) [] yesOrNo
  Prompt.OfferedCast _ _ source name facing -> choosing namer prompt "options" (Just source) (("name", R.Text (CardName.unwrap name)) : Offer.faceDown namer facing) yesOrNo
  Prompt.OfferedTokenCopy _ _ source name -> choosing namer prompt "options" (Just source) [("name", R.Text (CardName.unwrap name))] yesOrNo
  Prompt.OfferedMiracleReveal _ _ source name cost -> choosing namer prompt "options" (Just source) [("name", R.Text (CardName.unwrap name)), keywordCost namer cost] yesOrNo
  Prompt.OfferedExtra _ _ source effect -> choosing namer prompt "options" (Just source) [("effect", Reply.encode (Reply.viaCodec Codec.PlayerEffect.codec) namer effect)] yesOrNo
  -- CR 706.2b: the results in roll order, each spelled as its index, and the
  -- one cost; none picked declines.
  Prompt.RerollDice _ _ results cost ->
    subset
      namer
      Nothing
      ( [("results", R.Array (fmap (snd . thrown) (NonEmpty.toList results)))] <> thrownBeside namer gs <> do
          Just c <- [cost]
          pure ("cost", payment namer c)
      )
      (Nothing, Nothing)
      (zipWith (\index _ -> natural index) [0 ..] (NonEmpty.toList results))
  -- CR 706.2a: the result rerolled, every die of the roll in roll order and
  -- its place among them, and what rerolling costs where it costs.
  Prompt.Rethrow _ _ dice index cost ->
    let landed = snd . Maybe.fromMaybe (NonEmpty.head dice) $ Maybe.listToMaybe (List.genericDrop index (NonEmpty.toList dice))
     in choosing
          namer
          prompt
          "options"
          Nothing
          ( [thrown landed, ("results", R.Array (fmap (snd . thrown . snd) (NonEmpty.toList dice))), ("place", natural index)] <> thrownWith namer gs index (fmap fst (NonEmpty.toList dice)) <> do
              Just c <- [cost]
              pure ("cost", payment namer c)
          )
          yesOrNo
  -- CR 616.1: each entry as its source and, where it renders, its Oracle text,
  -- for a throw replaced beside whom it is for.
  Prompt.ChooseReplacement _ _ entries -> indexing namer prompt Nothing (thrownFor namer gs) (fmap (replacementEntry namer gs) entries)
  -- CR 208.2b / 614.1c: each shape's power, toughness, keywords and subtypes.
  Prompt.ChooseEntryOption _ _ source options -> indexing namer prompt (Just source) [] (fmap (Reply.encode (Reply.viaCodec (Codec.EntryOption.codec (Codec.GrantedAbility.codec Codec.Card.codec))) namer) options)
  -- CR 603.7b: each event, or null for one the seat did not witness.
  Prompt.ChooseDelayedTriggerEvent _ _ source events -> indexing namer prompt (Just source) [] (fmap (delayedEvent namer (AskedOf.deciderOf prompt)) (NonEmpty.toList events))
  -- CR 611.2: each effect by its source and what it applies to.
  Prompt.ChooseTurnEffect _ _ source effects -> indexing namer prompt (Just source) [] (fmap (statedEffect namer gs) (NonEmpty.toList effects))
  -- CR 603.1: each ability as an ordering of triggers lists it.
  Prompt.ChooseTriggeredAbility _ _ source entries -> indexing namer prompt (Just source) [] (fmap (triggerEntry namer gs) (NonEmpty.toList entries))
  Prompt.ChooseActivatedAbility _ _ source bearer abilities -> indexing namer prompt (Just source) [] (fmap (activatedEntry namer gs bearer) (NonEmpty.toList abilities))
  -- CR 706.2b: each modifier by the object stating it and the die it
  -- reaches, its natural result and its place in the roll as Rethrow's
  -- `result` and `place`, null for none and for the whole roll.
  Prompt.ChooseRollModifier _ _ modifiers -> indexing namer prompt Nothing (thrownBeside namer gs) (fmap (\(stated, die) -> fields [("source", maybe R.Null (object namer) stated), ("result", maybe R.Null (snd . thrown . snd) die), ("place", maybe R.Null (natural . fst) die)]) (NonEmpty.toList modifiers))
  -- CR 123.5c: each object by its card's name.
  Prompt.KeepHand _ _ hands -> indexing namer prompt Nothing [] (fmap (objects namer) (NonEmpty.toList hands))
  Prompt.ChooseStickerKeeper _ _ printings -> indexing namer prompt Nothing [] (fmap (R.Text . printingName gs) (NonEmpty.toList printings))
  -- CR 614.1a / 608.2d: each token kind by its card's name.
  Prompt.ChooseTokenKind _ _ source kinds -> indexing namer prompt (Just source) [] (fmap R.Text (tokenLabels (NonEmpty.toList kinds)))
  -- CR 706.1a: the die by its sides.
  Prompt.RollDie sides -> fields [("sides", natural sides)]
  -- The range randomness draws from, both ends included.
  Prompt.RandomNumber low high -> fields [("least", natural low), ("greatest", natural high)]
  -- The branches randomness draws among, by ordinal.
  Prompt.RandomClause clauses -> R.Array (fmap (natural . ClauseIndex.unwrap) (NonEmpty.toList clauses))
  -- CR 706.4: each result as its number and, where any was thrown by another
  -- player or carries events, each one's thrower and events under "carries",
  -- in the same order, with the places of the rerolls it carries under
  -- "rerolls" where it carries any; "ignored" where the result chosen is the
  -- one ignored (CR 706.6).
  Prompt.ChooseDieResult _ roller source ignored results ->
    indexing
      namer
      prompt
      source
      ( ( do
            Monad.guard (Foldable.any (\(_, thrower, events, _) -> not (Foldable.null events) || thrower /= roller) results)
            List.singleton
              ( "carries",
                R.Array
                  (fmap (\(_, thrower, events, rerolls) -> fields ([("thrower", Reply.encode Reply.player namer thrower), ("events", R.Array (fmap (delayedEvent namer (AskedOf.deciderOf prompt)) events))] <> (Monad.guard (not (Foldable.null rerolls)) *> [("rerolls", R.Array (fmap natural rerolls))]))) (NonEmpty.toList results))
              )
        )
          <> (Monad.guard ignored *> [("ignored", R.Boolean True)])
          <> thrownBeside namer gs
      )
      (fmap (\(n, _, _, _) -> natural n) (NonEmpty.toList results))
  -- CR 701.48a: each branch, then neither.
  Prompt.ChooseLearn _ _ source modes -> choosing namer prompt "options" (Just source) [("entries", R.Array (fmap (R.Text . Text.pack . show) (NonEmpty.toList modes)))] (orNone modes)
  -- CR 608.2d / 701.55a: each branch by its Oracle text, then neither where it
  -- is offered; CR 101.4b: the branches earlier choosers announced, likewise,
  -- and what they chose for them;
  -- CR 608.2f: the member a choice made per member is for.
  Prompt.ChooseClause _ _ source idx member clauses neither earlier ->
    let branch = branchEntry gs source idx
     in choosing
          namer
          prompt
          "options"
          (Just source)
          ( [("earlier", R.Array (fmap (\(pid, announced, chosen) -> R.Array [Reply.encode Reply.player namer pid, maybe R.Null branch announced, Reply.encode (Reply.setOf Reply.object) namer chosen]) (Foldable.toList earlier))), ("entries", R.Array (fmap branch (NonEmpty.toList clauses)))]
              <> foldMap (\one -> [("member", Reply.encode Reply.recipient namer one)]) member
          )
          (fmap Just (NonEmpty.toList clauses) <> (Monad.guard neither *> [Nothing]))
  -- CR 700.3 / 101.4b: each pile, and what earlier choosers took.
  Prompt.ChoosePile _ _ source piles earlier -> choosing namer prompt "options" (Just source) [("earlier", Reply.encode (Reply.seqOf (Reply.pairOf Reply.player (Reply.setOf Reply.object))) namer earlier)] (NonEmpty.toList piles)
  -- CR 103.5b / 103.6: each card's action, then none.
  Prompt.MulliganAction _ _ actions -> choosing namer prompt "options" Nothing [("entries", handActions namer actions)] (fmap Just actions <> [Nothing])
  Prompt.OpeningHandAction _ _ actions -> choosing namer prompt "options" Nothing [("entries", handActions namer actions)] (fmap Just actions <> [Nothing])
  Prompt.DeckAction _ _ actions -> choosing namer prompt "options" Nothing [("entries", handActions namer actions)] (fmap Just actions <> [Nothing])
  -- CR 608.2g: each castable half and facing as a Cast action, then none.
  Prompt.CastWhileSearching _ _ casts -> choosing namer prompt "options" Nothing [("entries", R.Array (fmap (\(oid, name, facing) -> Offer.offer namer gs (Action.Cast oid name facing)) casts))] (fmap Just casts <> [Nothing])
  Prompt.ActivateWhileSearching _ _ candidates -> choosing namer prompt "options" Nothing [] (orNone candidates)
  -- Exactly the count, as many as there are where fewer (CR 701.21a).
  Prompt.ChooseSacrifices _ _ source candidates count earlier -> subset namer (Just source) [("earlier", Reply.encode (Reply.seqOf (Reply.pairOf Reply.player (Reply.setOf Reply.object))) namer earlier)] (exactly count candidates) (fmap (object namer) candidates)
  -- CR 118.1 / 406.2.
  Prompt.ChooseExiles _ _ source candidates count -> subset namer (Just source) [] (exactly count candidates) (fmap (object namer) candidates)
  Prompt.ChooseExilesFromGraveyard _ _ source candidates count -> subset namer (Just source) [] (exactly count candidates) (fmap (object namer) candidates)
  -- CR 118.1.
  Prompt.ChooseReturns _ _ source candidates count -> subset namer (Just source) [] (exactly count candidates) (fmap (object namer) candidates)
  -- CR 601.2f.
  Prompt.ChooseTaps _ _ source _ candidates count -> subset namer (Just source) [] (exactly count candidates) (fmap (object namer) candidates)
  -- CR 702.167a: "one or more" makes the count a least.
  Prompt.ChooseMaterials _ _ source candidates count orMore -> subset namer (Just source) [] (if orMore then (Just count, Nothing) else exactly count candidates) (fmap (object namer) candidates)
  -- CR 702.122a / 702.171a: any of them, whose total power the engine judges,
  -- and under @"counts"@ the power each counts as, a Pilot's "as though" raised.
  Prompt.ChooseForTotalPower _ _ source _ candidates power -> subset namer (Just source) [("power", natural power), counts (fmap (R.Number . snd) candidates)] (Nothing, Nothing) (fmap (object namer . fst) candidates)
  -- CR 701.59a / 406.2: any of them, whose total tally the engine judges, and
  -- under @"counts"@ each one's tally; how the total compares where it is not
  -- a floor, and the fewest where there is one (Fabrication Foundry's).
  Prompt.ChooseExilesTotalling _ _ source tally candidates comparison total fewest ->
    subset
      namer
      (Just source)
      ( [(tallyKey tally, natural total)]
          <> ( do
                 Monad.guard (comparison /= Comparison.AtLeast)
                 [("comparison", R.Text (Text.pack (show comparison)))]
             )
          <> [counts (fmap (tallyShare namer . snd) candidates)]
      )
      (if fewest > 0 then Just fewest else Nothing, Nothing)
      (fmap (object namer . fst) candidates)
  -- CR 608.2d: up to the most where there is one; CR 101.4b: what earlier
  -- choosers picked.
  Prompt.ChooseAnyNumber _ _ source purpose candidates most earlier ->
    subset namer (Just source) [("purpose", R.Text (Text.pack (show purpose))), ("earlier", Reply.encode (Reply.seqOf (Reply.pairOf Reply.player (Reply.setOf Reply.object))) namer earlier)] (Just 0, most) (fmap (object namer) candidates)
  -- CR 608.2d.
  Prompt.ChooseLoopMembers _ _ source howMany members -> subset namer (Just source) [] (case howMany of LoopMembers.One -> exactly 1 members; _ -> (Just 0, Nothing)) (fmap (Reply.encode Reply.recipient namer) members)
  -- CR 700.2a: the legal modes by index, each named, as many as the selection
  -- takes, under @"sizes"@ the sizes it allows where they leave a gap ("you
  -- may choose two": zero or two), (CR 700.2d) whether one may be chosen
  -- again, and (CR 700.2i) each one's pawprints, the selection's `most` being
  -- their budget and the modes past it an effect allows, and its `least` that
  -- budget too where they must total it.
  Prompt.ChooseModes _ _ source legal selection ->
    subset
      namer
      (Just source)
      ( ("names", R.Array (fmap (modeName gs source) (Set.toList legal)))
          : ( do
                Just most <- [Modal.mostOf selection]
                let sizes = Modal.selectionSizes most selection
                Monad.guard (sizes /= [Modal.leastOf selection .. most])
                pure ("sizes", R.Array (fmap natural sizes))
            )
            <> ( do
                   Monad.guard (Modal.allowsRepeatsIn selection)
                   [("repeats", R.Boolean True)]
               )
            <> do
              Just weights <- [traverse (Modal.pawprintsOf selection) (Set.toList legal)]
              pure ("pawprints", R.Array (fmap natural weights))
      )
      (Just (if Modal.leastWorth selection > 0 then Modal.leastWorth selection else Modal.leastOf selection), Modal.mostOf selection)
      (fmap (natural . ModeIndex.unwrap) (Set.toList legal))
  -- CR 702.47b: the cards in the order the answer names them, the first
  -- happening first, and under @"costs"@ the splice cost each adds.
  Prompt.ChooseSplice _ _ source offers -> subset namer (Just source) [("costs", R.Array (fmap (payment namer . snd) offers))] (Just 0, Nothing) (fmap (object namer . fst) offers)
  -- CR 701.23a / 701.23j: at least one place, each named.
  Prompt.ChooseSearchZones _ _ places ->
    subset namer Nothing [("names", R.Array (fmap (R.Text . placeName) (Set.toList places)))] (Just 1, Nothing) (fmap (Reply.encode Reply.searchPlace namer) (Set.toList places))
  -- CR 701.34a: the permanents, then the players as recipients.
  Prompt.ChooseProliferate _ _ permanents players -> subset namer Nothing [] (Just 0, Nothing) (fmap (object namer) permanents <> fmap (Reply.encode Reply.recipient namer . Recipient.ToPlayer) players)
  -- CR 400.11c: each card once per copy, named.
  Prompt.ChooseFromOutsideTheGame _ _ candidates least most ->
    let copies = Foldable.concatMap (\(card, n) -> List.genericReplicate n card) (NonEmpty.toList candidates)
     in subset namer Nothing [("names", R.Array (fmap (R.Text . outsideName gs) copies))] (Just least, Just most) (fmap (Reply.encode (Reply.viaCodec Codec.OutsideCard.codec) namer) copies)
  -- CR 702.22c: the attackers, each in at most one band.
  Prompt.DeclareBands _ _ attackers -> listing namer "among" Nothing [] (fmap (object namer . fst) attackers)
  -- CR 701.56a: the candidates, each added to, removed from or left alone.
  Prompt.ChooseTimeTravel _ _ source candidates -> listing namer "among" (Just source) [] (fmap (object namer) candidates)
  -- CR 701.22a / 701.25a / 701.29a: the cards looked at, top first, each
  -- named, and for a fateseal whose library they are.
  Prompt.ChooseScry _ _ cards -> looked namer gs [] cards
  Prompt.ChooseSurveil _ _ cards -> looked namer gs [] cards
  Prompt.ChooseFateseal _ _ owner cards -> looked namer gs [("owner", Reply.encode Reply.player namer owner)] cards
  -- CR 201.4 / 201.4a / 101.4b: no list, as the card reference is not one the
  -- engine holds; the restriction and the names earlier choosers chose.
  Prompt.ChooseCardName _ _ source restriction earlier ->
    fields
      [ ("source", object namer source),
        ("filter", Reply.encode (Reply.viaCodec (Codec.Filter.codec Codec.Keyword.codec)) namer restriction),
        ("earlier", Reply.encode (Reply.seqOf (Reply.pairOf Reply.player (Reply.viaCodec Codec.CardName.codec))) namer earlier)
      ]
  -- Any name, of no more than "letters" letters and nothing else where there is
  -- such a limit, and one to fall back on.
  Prompt.NameToken _ _ source letters suggested ->
    fields $
      [("source", object namer source), ("suggested", Reply.encode (Reply.viaCodec Codec.CardName.codec) namer suggested)]
        <> foldMap (\n -> [("letters", R.Number (toInteger n))]) letters
  -- CR 205.3: every member of the family, or of the card's list of them.
  Prompt.ChooseSubtype _ _ source family among -> choosing namer prompt "options" (Just source) [] (filter (Subtype.offered family among) Subtype.Type.every)
  -- CR 612.2: the families the swap is drawn from and the words the new one
  -- may not be, or the one it is; not the pairs, which number in the tens of thousands for
  -- creature types.
  Prompt.ChooseWordSwap _ _ source slot families newWord ->
    fields
      [ ("source", object namer source),
        ("slot", Reply.encode (Reply.viaCodec Codec.SlotName.codec) namer slot),
        ("families", Reply.encode (Reply.setOf (Reply.viaCodec Codec.WordFamily.codec)) namer families),
        case newWord of
          NewWord.Another forbidden -> ("forbidden", Reply.encode (Reply.setOf Reply.textWord) namer forbidden)
          NewWord.Exactly word -> ("newWord", Reply.encode Reply.textWord namer word)
      ]
  _ -> R.Null

-- | A search place as the seat reads it.
placeName :: SearchPlace.SearchPlace -> Text.Text
placeName place = case place of
  SearchPlace.InZone zone -> zoneName zone
  SearchPlace.OutsideTheGame -> Text.pack "outside the game"

-- | CR 730.4a: a card outside the game by its name, and where it waits.
outsideName :: GameState.GameState -> OutsideCard.OutsideCard -> Text.Text
outsideName gs card = case card of
  OutsideCard.InPool printing -> printingName gs printing <> Text.pack " (sideboard)"
  OutsideCard.InAnotherGame oid -> foldMap (printingName gs . OutsideObject.printing) (Map.lookup oid (GameState.outsideObjects gs)) <> Text.pack " (game on hold)"

-- | Cards a seat looks at and splits into two piles: what else it is told,
-- each card under @"from"@ top first, and under @"names"@ each card's name.
looked :: Reply.Namer -> GameState.GameState -> [(String, R.Reply)] -> [ObjectId.ObjectId] -> R.Reply
looked namer gs told cards = fields (told <> [("from", objects namer cards), ("names", R.Array (fmap (R.Text . snapshotName . (\x -> Projection.project x gs)) cards))])

-- | A prompt answered by a set of what it lists: its source, what else the
-- seat is told, the least and most it may pick where the rules bound them, and
-- under @"among"@ each candidate spelled as an element of the answer.
subset :: Reply.Namer -> Maybe ObjectId.ObjectId -> [(String, R.Reply)] -> (Maybe Natural.Type.Natural, Maybe Natural.Type.Natural) -> [R.Reply] -> R.Reply
subset namer source told (least, most) =
  listing
    namer
    "among"
    source
    ( told
        <> ( do
               Just n <- [least]
               pure ("least", natural n)
           )
        <> do
          Just n <- [most]
          pure ("most", natural n)
    )

-- | A prompt answered by an amount per item: its source where it has one,
-- what else the seat is told, the least and most the amounts add up to where
-- the rules bound them, and under @"amounts"@ the answer it would be were each
-- item to take the most it may, so a key is spelled as the answer spells it.
amounts :: Reply.Namer -> Prompt.Prompt r -> Maybe ObjectId.ObjectId -> [(String, R.Reply)] -> (Maybe Natural.Type.Natural, Maybe Natural.Type.Natural) -> r -> R.Reply
amounts namer prompt source told (least, most) caps =
  fields
    ( ( do
          Just s <- [source]
          pure ("source", object namer s)
      )
        <> told
        <> ( do
               Just n <- [least]
               pure ("least", natural n)
           )
        <> ( do
               Just n <- [most]
               pure ("most", natural n)
           )
        <> [("amounts", Reply.encode (Reply.shapeOf prompt) namer caps)]
    )

-- | Exactly a count, or every candidate where there are fewer.
exactly :: Natural.Type.Natural -> [a] -> (Maybe Natural.Type.Natural, Maybe Natural.Type.Natural)
exactly count candidates = let n = min count (Natural.length candidates) in (Just n, Just n)

-- | A yes or no, yes first.
yesOrNo :: [OptionalDecision.OptionalDecision]
yesOrNo = [OptionalDecision.Exercises, OptionalDecision.Declines]

-- | A keyword's cost: the one it states, or what it takes off the mana cost of
-- the face being cast (CR 118.7).
keywordCost :: Reply.Namer -> KeywordCost.KeywordCost Keyword.Type.Keyword -> (String, R.Reply)
keywordCost namer cost = case cost of
  KeywordCost.Stated stated -> ("cost", payment namer stated)
  KeywordCost.ManaCostReducedBy amount -> ("manaCostReducedBy", Reply.encode (Reply.viaCodec Codec.ManaCost.codec) namer amount)

-- | A cost in ChooseToPay's spelling.
payment :: Reply.Namer -> Cost.Type.Cost Keyword.Type.Keyword -> R.Reply
payment = Reply.encode (Reply.viaCodec (Codec.Cost.codec Codec.Keyword.codec))

-- | CR 101.4b: each earlier payer of one offer beside what they answered:
-- null for declining, or the option paid and the objects it took, no option
-- beside the objects a player who declined chose for what follows.
payerAnswers :: Reply.Namer -> Seq.Seq (PlayerId.PlayerId, PayerAnswer.PayerAnswer) -> R.Reply
payerAnswers namer =
  let paid answer = case answer of
        PayerAnswer.Declined chosen -> if Set.null chosen then Nothing else Just (Nothing, chosen)
        PayerAnswer.Paid cost taken -> Just (Just cost, taken)
   in Reply.encode (Reply.seqOf (Reply.pairOf Reply.player (Reply.maybeOf (Reply.pairOf (Reply.maybeOf (Reply.viaCodec (Codec.Cost.codec Codec.Keyword.codec))) (Reply.setOf Reply.object))))) namer . fmap (fmap paid)

-- | CR 101.4b: each earlier answer of one state-based action check beside who
-- gave it.
checkAnswers :: Reply.Namer -> Seq.Seq (PlayerId.PlayerId, CheckAnswer.CheckAnswer) -> R.Reply
checkAnswers namer =
  let player = Reply.encode Reply.player namer
      spelled answer = case answer of
        CheckAnswer.KeptLegend kept lost -> [("kept", object namer kept), ("lost", Reply.encode (Reply.setOf Reply.object) namer lost)]
        CheckAnswer.ChoseProtector battle protector -> [("battle", object namer battle), ("protector", player protector)]
        CheckAnswer.AnsweredCommander commander decision -> [("commander", object namer commander), ("decision", R.Text (Text.pack (show decision)))]
   in R.Array . fmap (\(pid, answer) -> R.Array [player pid, fields (spelled answer)]) . Foldable.toList

-- | A prompt's source where it has one, what else the seat is told, and
-- under @key@ its items: the options `choosing` spells, or under @"order"@
-- what a prompt answered by a permutation of their indices orders
-- (Parun.Engine.Game.permute), each as the client names it.
listing :: Reply.Namer -> String -> Maybe ObjectId.ObjectId -> [(String, R.Reply)] -> [R.Reply] -> R.Reply
listing namer key source told items =
  fields
    ( ( do
          Just s <- [source]
          pure ("source", object namer s)
      )
        <> told
        <> [(key, R.Array items)]
    )

-- | CR 111.4: each token by its name, and one sharing its name with another of
-- them as the instruction creating it describes it ('Oracle.Face.token'), or
-- where that has no wording by its name and size.
tokenLabels :: [Card.Card] -> [Text.Text]
tokenLabels cards =
  let front = NonEmpty.head . Card.faces
      name = Face.name . front
      size face = case (fmap Power.unwrap (Face.power face), fmap Toughness.unwrap (Face.toughness face)) of
        (Just (Quantity.Literal p), Just (Quantity.Literal t)) -> Text.pack (" (" <> show p <> "/" <> show t <> ")")
        _ -> Text.empty
      described card = Maybe.fromMaybe (CardName.unwrap (name card) <> size (front card)) (Maybe.listToMaybe (fmap fst (Oracle.Face.token (Oracle.Target.keyword (Oracle.contextOf Text.empty [])) card)))
      shared card = Foldable.length (filter ((== name card) . name) cards) > 1
   in fmap (\card -> if shared card then described card else CardName.unwrap (name card)) cards

-- | A printing by its front face's name (Game.frontFaceOfPrinting), or empty
-- where the game knows no such printing.
printingName :: GameState.GameState -> PrintingId.PrintingId -> Text.Text
printingName gs = foldMap (CardName.unwrap . Face.name) . Seq.take 1 . Game.frontFaceOfPrinting gs

-- | A damage event as its source, recipient and amount; its riders say
-- nothing the seat orders by.
damageEvent :: Reply.Namer -> DamageEvent.DamageEvent -> R.Reply
damageEvent namer event = fields [("source", object namer (DamageEvent.source event)), ("target", Reply.encode Reply.recipient namer (DamageEvent.target event)), ("amount", natural (DamageEvent.amount event))]

-- | A prompt answered by one of what it lists: its source where it has one,
-- what else the seat is told, and under @key@ each option spelled as the
-- answer that picks it, @"players"@ for seats (which the line spells as bare
-- ids) and @"options"@ for anything else.
-- CR 706.2b's natural result, or CR 901.3a's face of the planar die, as the
-- die's "result", CR 705.1's face as the coin's "face".
thrown :: ThrowResult.ThrowResult -> (String, R.Reply)
thrown landed = case landed of
  ThrowResult.DieCameUp result -> ("result", natural result)
  ThrowResult.PlanarDieCameUp face -> ("result", R.Text (Text.pack (show face)))
  ThrowResult.CoinCameUp face -> ("face", R.Text (Text.pack (show face)))

-- | CR 608.2f: what was thrown at the same time as the throw a question is
-- over, and whom that throw is for (`thrownWith`), where the prompt doesn't
-- say.
thrownBeside :: Reply.Namer -> GameState.GameState -> [(String, R.Reply)]
thrownBeside namer gs = thrownWith namer gs 0 [Scratch.thrownFor (GameState.scratch gs)]

-- | CR 608.2d: under @"member"@, the object or player the one throw a question
-- is over is for, where it is for one.
thrownFor :: Reply.Namer -> GameState.GameState -> [(String, R.Reply)]
thrownFor namer gs = foldMap (\one -> ("member", Reply.encode Reply.recipient namer one) : departed namer gs (Foldable.toList (Recipient.objectOf one))) (Scratch.thrownFor (GameState.scratch gs))

-- | CR 608.2d / 608.2f: of the throws a question lists, the object or player
-- the one at this place is for under @"member"@, and, where they differ, each
-- one's under @"members"@; then what others threw at the same time under
-- @"beside"@, each throw's results beside its thrower, and whom each is for
-- where any is for more than its thrower. No field where there is nothing to
-- say.
thrownWith :: Reply.Namer -> GameState.GameState -> Natural.Type.Natural -> [Maybe Recipient.Recipient] -> [(String, R.Reply)]
thrownWith namer gs place owners =
  let throws = Foldable.toList (Scratch.thrownBeside (GameState.scratch gs))
   in foldMap (\one -> [("member", Reply.encode Reply.recipient namer one)]) (Monad.join (Maybe.listToMaybe (List.genericDrop place owners)))
        <> (Monad.guard (Foldable.any (/= take 1 owners) (fmap List.singleton owners)) *> membersOf namer owners)
        <> (Monad.guard (not (Foldable.null throws)) *> [("beside", R.Array (fmap (throwShown namer) throws))])
        <> departed namer gs (Maybe.mapMaybe (>>= Recipient.objectOf) (owners <> Foldable.concatMap (fmap fst . ThrownBeside.results) throws))

-- | Whom each die or coin of a throw is for, null for no one thing.
membersOf :: Reply.Namer -> [Maybe Recipient.Recipient] -> [(String, R.Reply)]
membersOf namer ms = [("members", R.Array (fmap (maybe R.Null (Reply.encode Reply.recipient namer)) ms))]

-- | One throw's results beside its thrower, and whom each is for where any is
-- for more than its thrower.
throwShown :: Reply.Namer -> ThrownBeside.ThrownBeside -> R.Reply
throwShown namer throw =
  let ms = fmap fst (ThrownBeside.results throw)
      others = Monad.guard (Foldable.any (Foldable.any (/= Recipient.ToPlayer (ThrownBeside.thrower throw))) ms) *> membersOf namer ms
   in fields ([("thrower", Reply.encode Reply.player namer (ThrownBeside.thrower throw)), ("results", R.Array (fmap (snd . thrown . snd) (ThrownBeside.results throw)))] <> others)

choosing :: Reply.Namer -> Prompt.Prompt r -> String -> Maybe ObjectId.ObjectId -> [(String, R.Reply)] -> [r] -> R.Reply
choosing namer prompt key source told = listing namer key source told . fmap (Reply.encode (Reply.shapeOf prompt) namer)

-- | CR 733.2a: the later step a shortcut ends in.
upTo :: Reply.Namer -> StepBegan.StepBegan -> [(String, R.Reply)]
upTo namer reached = [("upTo", during namer reached)]

-- | A step, and whose turn it is.
during :: Reply.Namer -> StepBegan.StepBegan -> R.Reply
during namer at = fields [("phase", Reply.encode (Reply.viaCodec Codec.Phase.codec) namer (StepBegan.phase at)), ("player", Reply.encode Reply.player namer (StepBegan.player at))]

-- | CR 733.2a: a pass's steps: who acts, what they do (Offer.offer), and what
-- is on top of the stack then, a spell or an ability's source, each with the
-- name of a permanent gone since; then who chose what before the next, where
-- every player sees what they chose. A card cast face down goes unnamed (CR
-- 708.4), since a seat other than its caster's reads this.
steps :: Reply.Namer -> GameState.GameState -> NonEmpty.NonEmpty ShortcutStep.ShortcutStep -> R.Reply
steps namer gs =
  let secret action = case action of
        Action.Cast _ _ (Facing.FaceDown _) -> True
        _ -> False
      gone oid = do
        known <- Maybe.maybeToList (Game.lastKnownOf oid gs)
        Monad.guard (LastKnown.zone known == Zone.Battlefield)
        [(Text.pack "name", R.Text (snapshotName (LastKnown.characteristics known)))]
      topped top = case top of
        StackTop.Spell oid -> R.Object ((Text.pack "spell", object namer oid) : gone oid)
        StackTop.Ability source -> R.Object (foldMap (\oid -> (Text.pack "source", object namer oid) : gone oid) source)
      chose oid
        | Maybe.isJust (Game.zoneOf oid gs) = object namer oid <$ Monad.guard (Visibility.sees Viewpoint.Public oid gs == Visibility.Type.Visible)
        | otherwise = case gone oid of
            [] -> Nothing
            named -> Just (R.Object ((Text.pack "object", object namer oid) : named))
      picked pick = case pick of
        ShortcutPick.Triggers entries ->
          fmap R.Array . Traversable.for entries $ \entry -> case (TriggerEntry.source entry, triggerEntry namer gs entry) of
            (TriggerSource.OfObject oid, R.Object pairs) -> fmap (\x -> R.Object ((Text.pack "source", x) : filter ((/= Text.pack "source") . fst) pairs)) (chose oid)
            (_, other) -> Just other
        ShortcutPick.Replacement entry -> case replacementEntry namer gs entry of
          R.Object pairs -> fmap (\x -> R.Object ((Text.pack "source", x) : filter ((/= Text.pack "source") . fst) pairs)) (chose (ReplacementEntry.source entry))
          other -> Just other
        ShortcutPick.Modes names modes ->
          R.Array <$> traverse (fmap R.Text . Foldable.find (not . Text.null) . Oracle.Effect.mode (Oracle.contextOf (namesText names) [])) modes
        ShortcutPick.Branch names mode branch -> fmap R.Text (branchText (namesText names) mode branch)
        ShortcutPick.Recipients xs -> Chosen.recipients namer chose xs
        ShortcutPick.Objects xs -> fmap R.Array (traverse chose xs)
        ShortcutPick.CostParts parts -> Just (R.Array (fmap (\part -> fields [("components", R.Array (fmap (Reply.encode (Reply.viaCodec (Codec.CostComponent.codec Codec.Keyword.codec)) namer) (NonEmpty.toList part)))]) parts))
        ShortcutPick.Shape option -> Just (R.Text (shapeName option))
        ShortcutPick.TokenKind name -> Just (R.Text (CardName.unwrap name))
        ShortcutPick.Printings printings -> Just (R.Array (fmap (R.Text . printingName gs) printings))
      -- By name, not id.
      printed response = case response of
        Response.ChoseDungeon printing -> Just (R.Text (printingName gs printing))
        _ -> Chosen.chosen namer chose response
      choice given =
        R.Object
          ( [(Text.pack "player", Reply.encode Reply.player namer (ShortcutAnswer.player given)), (Text.pack "kind", R.Text (Scenario.Prompt.nameOf (ShortcutAnswer.kind given)))]
              <> foldMap (\x -> [(Text.pack "answer", x)]) (maybe (printed (ShortcutAnswer.response given)) picked (ShortcutAnswer.pick given))
          )
      shown (ShortcutStep.MkShortcutStep pid action at top choices) = case Offer.offer namer gs action of
        R.Object pairs ->
          let kept = if secret action then filter ((/= Text.pack "name") . fst) pairs else pairs
           in R.Object ((Text.pack "player", Reply.encode Reply.player namer pid) : (Text.pack "during", during namer at) : kept <> filter (\(k, _) -> Maybe.isNothing (lookup k kept)) (foldMap gone (take 1 (fst (ObjectIds.action (\oid -> ([oid], oid)) action)))) <> foldMap (\x -> [(Text.pack "top", topped x)]) top <> foldMap (\some -> [(Text.pack "choices", R.Array (NonEmpty.toList (fmap choice some)))]) (NonEmpty.nonEmpty choices))
        other -> other
   in R.Array . fmap shown . NonEmpty.toList

-- | A prompt answered by an index into what it lists: its source where it
-- has one, what else the seat is told, each index under @"options"@, and under
-- @"entries"@ the entry each one picks, as the client names it.
indexing :: Reply.Namer -> Prompt.Prompt Natural.Type.Natural -> Maybe ObjectId.ObjectId -> [(String, R.Reply)] -> [R.Reply] -> R.Reply
indexing namer prompt source told entries = choosing namer prompt "options" source (told <> [("entries", R.Array entries)]) (zipWith const [0 ..] entries)

-- | CR 616.1: a replacement entry as its source and, where it renders, the
-- Oracle text of its effect, which tells apart two effects of one source, or
-- the rule exiling a resolving spell (CR 702.88a / 716.3d).
replacementEntry :: Reply.Namer -> GameState.GameState -> ReplacementEntry.ReplacementEntry -> R.Reply
replacementEntry namer gs entry =
  let source = ReplacementEntry.source entry
      self = snapshotName (Projection.project source gs)
      printed = PrintedReplacement.MkPrintedReplacement Nothing (ReplacementEntry.effect entry) Set.empty Nothing
   in fields (("source", object namer source) : fmap (\text -> ("text", R.Text text)) (take 1 (fmap (Text.pack . show) (Foldable.toList (ReplacementEntry.spellExile entry)) <> foldMap (Oracle.Keyword.printed self . Keyword.Type.Dredge . snd) (Replacement.dredgeOf entry) <> Oracle.Replacement.replacement (Oracle.contextOf self []) printed)))

-- | CR 700.2a: a mode as its Oracle text (Resolve.offeredMode); where that does
-- not render, its bullet in the Oracle text of the card printing its modal
-- ('printedBullet'); else null. An ability's own name is its source's (CR 201.5).
modeName :: GameState.GameState -> ObjectId.ObjectId -> ModeIndex.ModeIndex -> R.Reply
modeName gs source idx =
  let self = snapshotName (Projection.project (Maybe.fromMaybe source (Game.abilitySourceOf source gs)) gs)
      texts = foldMap (Oracle.Effect.mode (Oracle.contextOf self [])) (Resolve.offeredMode source idx gs) <> Foldable.toList (printedBullet gs idx =<< Projection.View.stackModal gs source)
   in maybe R.Null R.Text (Foldable.find (not . Text.null) texts)

-- | CR 603.5 / 608.2d: the offered target slots whose every reading clause is
-- optional, so whether to act on the target is decided as the object
-- resolves, not now (Seasoned Marshal's "you may tap target creature"). A
-- per-player copy or a repeated mode's slot answers as its printed slot; a
-- spliced card's slot is never listed.
optionalSlots :: GameState.GameState -> ObjectId.ObjectId -> [SlotName.SlotName] -> [SlotName.SlotName]
optionalSlots gs source =
  let modal = Projection.View.stackModal gs source
      optional slot = case Modal.instanceOf (maybe slot fst (Modal.perPlayerOf slot)) of
        (printed, 0, _) ->
          let readers =
                do
                  mode <- foldMap (Foldable.toList . Modal.Type.modes) modal
                  Monad.guard (Map.member printed (Mode.targetSlots mode))
                  clause <- Foldable.toList (Mode.clauses mode) <> foldMap (Foldable.toList . Modal.Type.shared) modal
                  Monad.guard (Foldable.any (Map.member printed . Resolve.Slots.slotsOf) (Clause.effects clause))
                  pure clause
           in not (Foldable.null readers) && Foldable.all (isOptional . Clause.optionality) readers
        _ -> False
      isOptional optionality = case optionality of
        Optionality.Optional {} -> True
        Optionality.Mandatory -> False
   in filter optional

-- | A mode as the Oracle text of a card in the game prints it: the bullet at
-- its index, on the face holding that very modal and no other of several
-- modes, whose bullets number its modes.
printedBullet :: GameState.GameState -> ModeIndex.ModeIndex -> Modal.Type.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Maybe Text.Text
printedBullet gs idx modal = Maybe.listToMaybe $ do
  printing <- Map.elems (KnownPrintings.byId (Bookkeeping.printings (GameState.bookkeeping gs)))
  face <- NonEmpty.toList (Card.faces (Printing.card printing))
  Maybe.maybeToList (bulletOf (Face.spell face : fmap ActivatedAbility.modal (Face.activatedAbilities face) <> fmap TriggeredAbility.modal (Face.triggeredAbilities face)) (foldMap Text.lines (Face.oracleText face)) idx modal)

-- | The bullet at a mode's index in an object's Oracle text, a line each,
-- where of the object's modals only the one given has several modes.
bulletOf :: [Modal.Type.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> [Text.Text] -> ModeIndex.ModeIndex -> Modal.Type.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Maybe Text.Text
bulletOf modals written idx modal =
  let bullets = Maybe.mapMaybe (Text.stripPrefix (Text.pack "\8226 ")) written
   in do
        Monad.guard (filter ((> 1) . Seq.length . Modal.Type.modes) modals == [modal] && Foldable.length bullets == Seq.length (Modal.Type.modes modal))
        Maybe.listToMaybe (drop (Natural.toIntSaturating (ModeIndex.unwrap idx)) bullets)

-- | CR 608.2d: a branch as the Oracle text of its clause, its riders aside,
-- in the resolving object's mode as it reads now (Resolve.resolvingMode), or
-- as its index where the clause does not render. CR 701.55a's facing player
-- is "that player", as The Dalek Emperor prints it.
branchEntry :: GameState.GameState -> ObjectId.ObjectId -> ModeIndex.ModeIndex -> ClauseIndex.ClauseIndex -> R.Reply
branchEntry gs source idx branch =
  let self = snapshotName (Projection.project source gs)
   in maybe (natural (ClauseIndex.unwrap branch)) R.Text (Resolve.resolvingMode source idx gs >>= \mode -> branchText self mode branch)

-- | One instruction of a mode in words, of an object so named.
branchText :: Text.Text -> Mode.Mode Card.Card (GrantedAbility.GrantedAbility Card.Card) -> ClauseIndex.ClauseIndex -> Maybe Text.Text
branchText self mode branch = Maybe.listToMaybe $ do
  limb <- Foldable.toList (Seq.lookup (Natural.toIntSaturating (ClauseIndex.unwrap branch)) (Mode.clauses mode))
  let context = (Oracle.contextOf self []) {Oracle.Target.slots = Mode.targetSlots mode, Oracle.Target.bound = Map.singleton Binding.facingPlayers (Text.pack "that player")}
  fmap fst (Oracle.Effect.clause context limb {Clause.orElse = Nothing})

-- | CR 603.7b: an event the seat witnessed (Visibility.witnessed), or null.
delayedEvent :: Reply.Namer -> Maybe PlayerId.PlayerId -> GameEvent.GameEvent -> R.Reply
delayedEvent namer seat event
  | Just pid <- seat,
    Visibility.witnessed (Viewpoint.Seat pid) (LoggedEvent.logged (EventGroup.MkEventGroup 0) event) == Visibility.Type.Visible =
      Reply.encode (Reply.viaCodec Codec.GameEvent.codec) namer event
  | otherwise = R.Null

-- | Each card's hand action by the card, and by its place among the card's
-- where the card offers more than one.
handActions :: Reply.Namer -> [(ObjectId.ObjectId, HandActionIndex.HandActionIndex)] -> R.Reply
handActions namer actions =
  R.Array
    (fmap (\(oid, i) -> fields (("source", object namer oid) : (Monad.guard (Foldable.length (filter ((== oid) . fst) actions) > 1) *> [("ability", natural (HandActionIndex.unwrap i))]))) actions)

-- | Each of a "may" prompt's options, then declining, spelled null.
orNone :: NonEmpty.NonEmpty a -> [Maybe a]
orNone options = fmap Just (NonEmpty.toList options) <> [Nothing]

-- | CR 603.3b: an entry of a trigger ordering as its source (null for none, CR
-- 113.7) and, where it renders, its ability's Oracle text, which tells apart
-- two abilities of one source.
-- | CR 208.2b: an entering shape (Parun.Types.EntryOption) by its power and
-- toughness, keywords, subtypes and abilities, those it states.
shapeName :: EntryOption.EntryOption (GrantedAbility.GrantedAbility Card.Card) -> Text.Text
shapeName shape =
  Text.intercalate (Text.pack ", ") . Foldable.concat $
    [ foldMap (\pt -> [Text.pack (show (SetPowerToughness.power pt) <> "/" <> show (SetPowerToughness.toughness pt))]) (EntryOption.size shape),
      Foldable.concatMap (take 1 . Oracle.Keyword.keywordWord Text.empty) (Set.toList (EntryOption.keywords shape)),
      fmap Subtype.Type.subtypeWord (Set.toList (EntryOption.subtypes shape)),
      fmap abilityName (EntryOption.abilities shape)
    ]

-- | An ability an entering shape gives (CR 614.1c), in Oracle's words where it
-- has some: every printed one is triggered.
abilityName :: GrantedAbility.GrantedAbility Card.Card -> Text.Text
abilityName ability =
  let context = Oracle.contextOf (Text.pack "this creature") []
      worded = case ability of
        GrantedAbility.Triggered triggered -> Oracle.triggered context True triggered
        _ -> Oracle.grantedText context ability
   in Maybe.fromMaybe (Text.pack "another ability") (Maybe.listToMaybe worded)

triggerEntry :: Reply.Namer -> GameState.GameState -> TriggerEntry.TriggerEntry -> R.Reply
triggerEntry namer gs entry =
  let ability = TriggerEntry.ability entry
      (source, texts) = case TriggerEntry.source entry of
        TriggerSource.OfObject oid
          | Maybe.isJust (Game.lookupObject oid gs) ->
              let c = Projection.project oid gs
               in (object namer oid, Oracle.triggered (Oracle.contextOf (snapshotName c) []) (Set.member CardType.Creature (ProjectedCharacteristics.cardTypes c)) ability)
          | otherwise -> (object namer oid, [])
        TriggerSource.Sourceless -> (R.Null, Oracle.triggered (Oracle.contextOf Text.empty []) False ability)
   in fields (("source", source) : fmap (\text -> ("text", R.Text text)) (take 1 texts))

-- | CR 608.2d: a permanent's activated ability as its source and, where it
-- renders, its Oracle text.
activatedEntry :: Reply.Namer -> GameState.GameState -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> R.Reply
activatedEntry namer gs oid ability =
  let context = Oracle.contextOf (snapshotName (Projection.project oid gs)) []
   in fields (("source", object namer oid) : fmap (\text -> ("text", R.Text text)) (take 1 (Oracle.activated context context ability)))

-- | CR 611.2: a stored effect as its source, by name too where that has left
-- (CR 113.7a), and the objects and players it names under @"appliesTo"@.
statedEffect :: Reply.Namer -> GameState.GameState -> StatedEffect.StatedEffect -> R.Reply
statedEffect namer gs effect =
  let source = StatedEffect.source effect
      known = case Game.lookupObject source gs of
        Just _ -> Nothing
        Nothing -> fmap (snapshotName . LastKnown.characteristics) (Game.lastKnownOf source gs)
   in fields
        ( ("source", object namer source)
            : foldMap (\name -> [("name", R.Text name)]) known
              <> [("appliesTo", R.Array (fmap (object namer) (Set.toList (StatedEffect.objects effect)) <> fmap (Reply.encode Reply.player namer) (Set.toList (StatedEffect.players effect))))]
        )

-- | CR 607.2h: the Oracle text of what exerting through the paragraph of that
-- name triggers, where it renders, which tells apart two paragraphs of one
-- creature.
exertText :: GameState.GameState -> ObjectId.ObjectId -> AbilityName.AbilityName -> [(String, R.Reply)]
exertText gs source name =
  let c = Projection.project source gs
      watches ability = case TriggeredAbility.condition ability of
        TriggerCondition.PermanentActs watched -> PermanentActed.linked (PermanentActsTrigger.acted watched) == Just name
        _ -> False
      worded = Oracle.triggered (Oracle.contextOf (snapshotName c) []) (Set.member CardType.Creature (ProjectedCharacteristics.cardTypes c))
      texts = Foldable.concatMap (take 1 . worded) (filter watches (ProjectedCharacteristics.triggeredAbilities c))
   in Monad.guard (not (Foldable.null texts)) *> [("text", R.Text (Text.unwords texts))]

-- | The Oracle text of each "When this creature enters" ability of a combined
-- host, numbered as Prompt.ChooseHostAbility's places are.
hostTexts :: GameState.GameState -> ObjectId.ObjectId -> [(String, R.Reply)]
hostTexts gs source =
  let c = Projection.project source gs
      worded = Text.unwords . take 1 . Oracle.triggered (Oracle.contextOf (snapshotName c) []) (Set.member CardType.Creature (ProjectedCharacteristics.cardTypes c))
      numbered n ability = Text.pack (show n <> ". ") <> worded ability
   in [("text", R.Text (Text.unwords (zipWith numbered [1 :: Int ..] (fmap snd (Projection.View.hostAbilities c)))))]

-- | CR 702.51a / 702.66a / 702.126a: the keywords of the spell `payer` is
-- casting that let part of this cost be paid other than with mana, which
-- Cost.announceSubstitutions asks about once CR 601.2g's window closes. None
-- for a payment that is not a cast's: CR 601.2a put the spell on top of the
-- stack, and CR 601.2i has not yet logged it cast.
substitutingKeywords :: GameState.GameState -> PlayerId.PlayerId -> ManaCost.ManaCost -> [Keyword.Type.Keyword]
substitutingKeywords gs payer cost =
  let castAs top e = case e of
        GameEvent.SpellCast cast -> SpellWasCast.spell cast == top
        _ -> False
   in case TurnRegisters.stack (GameState.turn gs) of
        top : _
          | Game.isSpell top gs,
            Projection.View.controllerOf top gs == Just payer,
            not (Foldable.any (castAs top . LoggedEvent.event) (TurnRegisters.events (GameState.turn gs))) ->
              ListUtils.nubOrd
                ( do
                    k <- Map.keys (Cost.spellKeywords payer top gs)
                    symbol <- ManaCost.unwrap cost
                    Monad.guard (not (Foldable.null (Keyword.manaSubstitutesFor symbol (Set.singleton k))))
                    pure k
                )
        _ -> []

-- | Each mana source beside the mana it could make, one list of mana types
-- per yield (Mana.manaYieldsOf).
manaSources :: Reply.Namer -> GameState.GameState -> NonEmpty.NonEmpty ObjectId.ObjectId -> R.Reply
manaSources namer gs sources =
  R.Array
    (fmap (\oid -> fields [("source", object namer oid), ("makes", Reply.encode (Reply.list (Reply.list (Reply.viaCodec Codec.ManaType.codec))) namer (fmap (fmap ManaUnit.manaType . Mana.Type.unwrap) (Mana.manaYieldsOf oid gs)))]) (Foldable.toList sources))

-- | CR 608.2h: under @"departed"@, each of these whose id no longer names an
-- object (CR 400.7), which no view shows, as its id and its last known name.
-- Only one that left a public zone (CR 400.2), where every seat could see it;
-- one that left a hand or a library stays unnamed. Proved by
-- Parun.ProtocolSpec's "CR 608.2h a departed option".
departed :: Reply.Namer -> GameState.GameState -> [ObjectId.ObjectId] -> [(String, R.Reply)]
departed namer gs oids =
  do
    let names =
          do
            oid <- oids
            Monad.guard (Map.notMember oid (GameState.objects gs))
            Just known <- [Map.lookup oid (Snapshots.lastKnown (GameState.snapshots gs))]
            Monad.guard (Foldable.notElem (LastKnown.zone known) [Zone.Hand, Zone.Library])
            pure (Codec.Reference.toText (Reply.nameObject namer oid), R.Text (snapshotName (LastKnown.characteristics known)))
    Monad.guard (not (Foldable.null names))
    [("departed", R.Object names)]

fields :: [(String, R.Reply)] -> R.Reply
fields = R.Object . fmap (Bifunctor.first Text.pack)

object :: Reply.Namer -> ObjectId.ObjectId -> R.Reply
object = Reply.encode Reply.object

objects :: Reply.Namer -> [ObjectId.ObjectId] -> R.Reply
objects = Reply.encode (Reply.list Reply.object)

-- | The offered creatures among `required`, in the offer's order, as a
-- "required" field where there is one.
requiredOf :: Reply.Namer -> [ObjectId.ObjectId] -> Set.Set ObjectId.ObjectId -> [(String, R.Reply)]
requiredOf namer offered required = case filter (\oid -> Set.member oid required) offered of
  [] -> []
  named -> [("required", objects namer named)]

natural :: Natural.Type.Natural -> R.Reply
natural = R.Number . toInteger

-- | The optional cost a ChooseKicker asks about: a "keyword" field for a
-- keyword's, a "printed" index for one the face prints.
costNamed :: Reply.Namer -> OptionalCostSource.OptionalCostSource -> (String, R.Reply)
costNamed namer offered = case offered of
  OptionalCostSource.OfKeyword keyword -> ("keyword", Reply.encode (Reply.viaCodec Codec.Keyword.codec) namer keyword)
  OptionalCostSource.Printed index -> ("printed", natural index)

-- | What each candidate of a threshold prompt brings to its total, in the
-- order @"among"@ lists them.
counts :: [R.Reply] -> (String, R.Reply)
counts brought = ("counts", R.Array brought)

-- | A number, or the card types held, each counted once over the group (CR
-- 205.2a).
tallyShare :: Reply.Namer -> TallyShare.TallyShare -> R.Reply
tallyShare namer brought = case brought of
  TallyShare.Amount n -> R.Number n
  TallyShare.Holds types -> Reply.encode (Reply.setOf (Reply.viaCodec Codec.CardType.codec)) namer types

-- | The field a threshold exile's total is told under: "manaValue", or
-- "blackManaSymbols" for Baron Helmut Zemo's boast, "cardTypes" for Nethergoyf's
-- escape.
tallyKey :: CardTally.CardTally -> String
tallyKey tally = case tally of
  CardTally.ManaValue -> "manaValue"
  CardTally.ManaSymbolsOf color -> fmap Char.toLower (show color) <> "ManaSymbols"
  CardTally.CardTypes -> "cardTypes"

zoneName :: Zone.Zone -> Text.Text
zoneName z = Text.pack $ case z of
  Zone.Library -> "a library"
  Zone.Hand -> "a hand"
  Zone.Graveyard -> "a graveyard"
  Zone.Battlefield -> "the battlefield"
  Zone.Stack -> "the stack"
  Zone.Exile -> "exile"
  Zone.Command -> "the command zone"
  Zone.Ante -> "the ante"

-- | The most names a reader shows an object by. CR 612.7's Spy Kit gives one
-- every nonlegendary creature card's name, thousands, which past this bound a
-- reader counts (namesText) and reads no card by (Parun.Play.Wording.cardNames).
nameLimit :: Int
nameLimit = 8

-- | An object's names as a reader says them: joined by " // ", or counted
-- past nameLimit.
namesText :: Set.Set CardName.CardName -> Text.Text
namesText names
  | Set.size names > nameLimit = Text.pack (show (Set.size names) <> " names")
  | otherwise = Text.intercalate (Text.pack " // ") (fmap CardName.unwrap (Set.toList names))

-- | An object by its characteristics, by namesText; CR 708.2a: a face-down
-- object has no name.
snapshotName :: ProjectedCharacteristics.ProjectedCharacteristics -> Text.Text
snapshotName c
  | not (Set.null (ProjectedCharacteristics.names c)) = namesText (ProjectedCharacteristics.names c)
  -- A Room with both doors locked has neither half's name (CR 709.5).
  | Just whole <- ProjectedCharacteristics.halves c = Text.intercalate (Text.pack " // ") (fmap (CardName.unwrap . Face.name) (Foldable.toList (Card.faces whole))) <> Text.pack " (locked)"
  | otherwise = Text.pack "a face-down card"
