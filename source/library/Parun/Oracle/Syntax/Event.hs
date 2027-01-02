{-# LANGUAGE Safe #-}

-- | What befalls permanents: entering, leaving, changing (CR 603.2)
module Parun.Oracle.Syntax.Event where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Befalling as Befalling
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Subject as Subject
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.AttachDirection as AttachDirection
import qualified Parun.Types.AttachmentEnd as AttachmentEnd
import qualified Parun.Types.AttachmentTrigger as AttachmentTrigger
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.BecomesTargetedTrigger as BecomesTargetedTrigger
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CounterGrouping as CounterGrouping
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.CrewRole as CrewRole
import qualified Parun.Types.CrewerTrigger as CrewerTrigger
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.ExploitTrigger as ExploitTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermanentBecomesDesignated as PermanentBecomesDesignated
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.RemovalIs as RemovalIs
import qualified Parun.Types.SacrificeCause as SacrificeCause
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceLink as SourceLink
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetedSubject as TargetedSubject
import qualified Parun.Types.TransformTrigger as TransformTrigger
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnedFaceUpTrigger as TurnedFaceUpTrigger
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

-- | What befalls permanents, beyond "~ enters", "~ dies" and their like.
event :: Grammar TriggerCondition.TriggerCondition
event = Grammar.choice [leaving, entering, becoming, countering]

-- | Leaving the battlefield for somewhere (CR 603.6c).
leaving :: Grammar TriggerCondition.TriggerCondition
leaving =
  let to zone owner = OwnedZone.MkOwnedZone {OwnedZone.zone = zone, OwnedZone.owner = owner}
      anyones zone = to zone PlayerRelation.AnyPlayer
      graveyard = anyones Zone.Graveyard
      exile = anyones Zone.Exile
      hand = anyones Zone.Hand
      leaves batching to_ except p = TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = p, LeavesTrigger.destinations = Set.fromList to_, LeavesTrigger.excluded = Set.fromList except, LeavesTrigger.batching = batching}
      each = leaves Batching.EachOccurrence
      gone = Befalling.departing Trigger.departedPermanent
      -- "A creature you control", of what only you could do it with.
      yoursOnly = Grammar.partial (\f -> Monad.guard (Foldable.elem Subject.yours (Noun.conjuncts f)) *> Just (Noun.conjunction (List.delete Subject.yours (Noun.conjuncts f)))) (\f -> Just (Noun.conjunction (Noun.conjuncts f <> [Subject.yours])))
      -- One of a description.
      single extra literal to_ except = gone (Subject.shaped extra (each to_ except . Befalling.leaver) (Befalling.describing [Target.becameSlot] (Grammar.after Subject.one literal)))
      -- The source's own and any other's are two events to some card data.
      apart literal to_ except =
        Reference.laxly . gone . Befalling.about [Target.becameSlot] $
          Subject.shaped [Filter.Not Filter.IsSource] (\f -> TriggerCondition.AnyOf [each to_ except LeavingPermanent.Self, each to_ except (LeavingPermanent.Matching f)]) (Grammar.after Befalling.another literal)
      ofHost literal to_ = Befalling.departing Trigger.departedPermanent (Befalling.about [Trigger.departedCard] (Grammar.choice (fmap (\p -> attached (each to_ [] p) literal) [LeavingPermanent.Attached, LeavingPermanent.Matching Subject.host])))
      batched literal to_ except = Subject.numbering (Subject.shaped [] (leaves Batching.OneOrMore to_ except . LeavingPermanent.Matching) (Grammar.after Subject.many literal))
      -- CR 111.6: no token is a card, wherever it goes.
      whose literal to_ = Befalling.befalling (single [] literal to_ [])
      own literal to_ except = gone (Befalling.about [Target.becameSlot, Target.selfSlot] (Grammar.exactly (Reference.self <> literal) (each to_ except LeavingPermanent.Self)))
      -- Of what was dealt damage so, by what this ability or its source did.
      deadOwned = Scope.rarely (single [] " dies under your control" [graveyard] [])
      -- What an earlier instruction names ('Parun.Oracle.Syntax.Dealing.harming').
      damaged = Filter.IsBound (SlotName.MkSlotName (Text.pack "damaged"))
      -- CR 607.2c: what this source's other ability put there.
      put = Filter.LinkedToSource SourceLink.EnteredWith
      with = " put onto the battlefield with " <> Reference.self
      -- "The creature", the one there is, is described no further.
      lone literal to_ f = gone (Befalling.about [Target.becameSlot] (Grammar.exactly ("the creature" <> with <> literal) (each to_ [] (LeavingPermanent.Matching f))))
      -- A card, no permanent, moving between zones.
      shed extra make literal = Befalling.about [Target.becameSlot] (Subject.shaped extra make (Grammar.after (Cost.articled Noun.Card) literal))
      -- Drawn or not, once for each card.
      handed from literal =
        Befalling.noting (\s -> s {Scope.called = [Text.pack "card"]}) . Befalling.about [Trigger.handArrival] $
          Subject.shaped [Subject.owned] (\f -> TriggerCondition.LeavesZone (LeavesZoneTrigger.self from) {LeavesZoneTrigger.card = ActingPermanent.Matching f, LeavesZoneTrigger.to = Just Zone.Hand, LeavesZoneTrigger.whose = Just PlayerRelation.You}) (Grammar.after (Cost.articled Noun.Card) literal)
      -- CR 701.8a, CR 701.21a: two ways to be put into a graveyard.
      undone =
        Subject.nothing $
          Subject.shaped
            []
            (\f -> TriggerCondition.AnyOf [TriggerCondition.PermanentSacrificed (Befalling.sacrificing PlayerRelation.AnyPlayer f), TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Matching f, LeavesTrigger.removal = RemovalIs.Destroyed}])
            (Grammar.after (Cost.articled Noun.Permanent) " is sacrificed or destroyed")
      -- What it last was is asked as it leaves (CR 603.10a).
      weighed =
        let strong n = Filter.And [Filter.IsSource, Filter.Measures (Measures.MkMeasures Measure.Power Comparison.AtLeast (Operand.Literal n))]
         in gone . Befalling.about [Target.becameSlot, Target.selfSlot] $
              Grammar.embed
                (each [graveyard, exile] [] . LeavingPermanent.Matching . strong)
                (\c -> case c of TriggerCondition.Leaves t | LeavingPermanent.Matching (Filter.And [_, Filter.Measures (Measures.MkMeasures _ _ (Operand.Literal n))]) <- LeavesTrigger.permanent t -> Just n; _ -> Nothing)
                (Grammar.before (Reference.self <> " dies or is put into exile while its power is ") (Grammar.after Grammar.digits " or greater"))
      -- "Enchanted creature or another modified creature you control".
      modified =
        gone . Befalling.about [Target.becameSlot] $
          Grammar.embed
            (\(h, f) -> each [graveyard] [] (LeavingPermanent.Matching (Filter.Or [h, f])))
            (\c -> case c of TriggerCondition.Leaves t | LeavingPermanent.Matching (Filter.Or [h, f]) <- LeavesTrigger.permanent t -> Just (h, f); _ -> Nothing)
            (Grammar.both Subject.hosted (Grammar.before " or another " (Grammar.after (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Singular)) " dies")))
      -- CR 702.167a, CR 702.119a.
      paying =
        Grammar.choice
          [ gone (Befalling.about [Target.becameSlot, Target.selfSlot] (Grammar.exactly (Reference.self <> " is exiled from the battlefield while you're activating a craft ability") (TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.destinations = Set.singleton exile, LeavesTrigger.whileActivating = Just (KeywordDesignator.OfFamily KeywordFamily.Craft)}))),
            Befalling.about [Target.selfSlot] (Grammar.exactly ("you sacrifice " <> Reference.self <> " while casting a spell with emerge") (TriggerCondition.PermanentSacrificed (Befalling.sacrificing PlayerRelation.You Filter.IsSource) {SacrificeTrigger.whileCasting = Just (KeywordDesignator.OfFamily KeywordFamily.Emerge)}))
          ]
   in Grammar.choice
        [ single [] " leaves the battlefield without dying" [] [graveyard],
          apart " leaves the battlefield without dying" [] [graveyard],
          batched " leave the battlefield without dying" [] [graveyard],
          single [] " is exiled from the battlefield" [exile] [],
          Scope.rarely (single [] " is put into exile from the battlefield" [exile] []),
          own " is exiled from the battlefield" [exile] [],
          Scope.rarely (own " is put into exile from the battlefield" [exile] []),
          single [Filter.Not Subject.owned] " owned by another player is put into a graveyard from the battlefield" [graveyard] [],
          undone,
          weighed,
          modified,
          -- CR 702.82a.
          Befalling.departing Trigger.departedPermanent . Befalling.noting (\s -> s {Scope.antecedent = [], Scope.befallen = [], Scope.worded = [([Text.pack "the devoured creature"], Trigger.departedPermanent)]}) $
            Subject.shaped [] (\f -> TriggerCondition.PermanentSacrificed (Befalling.sacrificing PlayerRelation.You f) {SacrificeTrigger.cause = Just SacrificeCause.Devour}) (Grammar.after (yoursOnly (Cost.articled Noun.Permanent)) " is devoured"),
          Befalling.about [Target.selfSlot] (Grammar.exactly (Reference.self <> " is put into your hand from your graveyard") (TriggerCondition.LeavesZone (LeavesZoneTrigger.self Zone.Graveyard) {LeavesZoneTrigger.to = Just Zone.Hand})),
          shed [] (\f -> TriggerCondition.LeavesZone (LeavesZoneTrigger.self Zone.Graveyard) {LeavesZoneTrigger.card = ActingPermanent.Matching f, LeavesZoneTrigger.whose = Just PlayerRelation.Opponent}) " leaves an opponent's graveyard",
          handed Zone.Library " is put into your hand from your library",
          handed Zone.Graveyard " in your graveyard is put into your hand",
          shed [] (\f -> TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Graveyard) {PutIntoZoneTrigger.card = ActingPermanent.Matching f, PutIntoZoneTrigger.from = Set.singleton Zone.Library}) " is put into a graveyard from a library",
          Befalling.noting (\s -> s {Scope.whom = Just (PlayerRef.HolderOfBound Holder.Owner Hop.Itself Target.becameSlot)}) (shed [Filter.IsCard] (\f -> TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Graveyard) {PutIntoZoneTrigger.card = ActingPermanent.Matching f}) " is put into a player's graveyard from anywhere"),
          single [] " dies or is put into exile" [graveyard, exile] [],
          ofHost " dies or is put into exile" [graveyard, exile],
          single [] " is put into a graveyard from the battlefield or is put into exile from the battlefield" [graveyard, exile] [],
          single [] " dies or is put into the command zone" [graveyard, anyones Zone.Command] [],
          single [] " is put into a graveyard" [graveyard] [],
          whose " is put into a player's graveyard from the battlefield" [graveyard],
          whose " is put into an opponent's graveyard" [to Zone.Graveyard PlayerRelation.Opponent],
          batched " are put into a graveyard from the battlefield" [graveyard] [],
          single [Subject.owned] " is returned to your hand" [hand] [],
          single [] " is returned to your hand from the battlefield" [to Zone.Hand PlayerRelation.You] [],
          single [] " is returned to its owner's hand" [hand] [],
          whose " is returned to a player's hand" [hand],
          batched " are returned to hand" [hand] [],
          deadOwned,
          single [damaged] " dealt damage this way dies" [graveyard] [],
          single [put] (with <> " dies") [graveyard] [],
          single [put] (with <> " leaves the battlefield") [] [],
          lone " dies" [graveyard] (Filter.And [Filter.HasCardType CardType.Creature, put]),
          lone " leaves the battlefield" [] put,
          paying
        ]

-- | Something named before leaving the battlefield, which only a delayed ability
-- watches for (CR 603.7c).
foretold :: Grammar TriggerCondition.TriggerCondition
foretold =
  let gone = Befalling.departing Trigger.departedPermanent
      it = Befalling.afresh [Target.becameSlot]
      yours = OwnedZone.MkOwnedZone {OwnedZone.zone = Zone.Graveyard, OwnedZone.owner = PlayerRelation.You}
      buried f = TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = Befalling.leaver f, LeavesTrigger.destinations = Set.singleton yours}
   in Grammar.choice
        [ gone (Subject.shaped [Subject.yours] (TriggerCondition.Leaves . LeavesTrigger.dies . LeavingPermanent.Matching) (Grammar.after it " dies under your control")),
          gone (Subject.shaped [] buried (Grammar.after it " is put into your graveyard"))
        ]

-- | What the source is attached to, as an event holds it.
attached :: TriggerCondition.TriggerCondition -> String -> Grammar TriggerCondition.TriggerCondition
attached c literal = Grammar.partial (const (Just c)) (\x -> Monad.guard (x == c) *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)) (Grammar.after Reference.host literal)

-- | Entering in some way (CR 603.6a).
entering :: Grammar TriggerCondition.TriggerCondition
entering =
  let enters = TriggerCondition.Enters . EntersTrigger.matching
      single extra literal = Subject.shaped extra enters (Befalling.describing [Target.becameSlot] (Grammar.after Subject.one literal))
      -- CR 603.6a: it enters under the control of whoever controls it.
      under = Befalling.befalling
      land = Filter.HasCardType CardType.Land
      -- "Puts a Forest onto the battlefield".
      putting = Scope.rarely . under . Subject.nothing $ Subject.shaped [] enters (Grammar.before "a player puts " (Grammar.after (Cost.articled Noun.Permanent) " onto the battlefield"))
      -- CR 110.2a.
      unplayed =
        Grammar.exactly
          "one or more lands enter under an opponent's control without being played"
          (TriggerCondition.Enters (EntersTrigger.matching (Filter.And [land, Subject.theirs, Filter.Not (Filter.HeldBy Holder.PlayedBy (ControllerRelation.Related PlayerRelation.AnyPlayer))])) {EntersTrigger.batching = Batching.OneOrMore})
      -- "~ and/or one or more other Vampires you control".
      andOr =
        Subject.numbering $
          Subject.shaped
            []
            (\f -> TriggerCondition.Enters (EntersTrigger.matching (Filter.Or [Filter.IsSource, f])) {EntersTrigger.batching = Batching.OneOrMore})
            (Grammar.before (Reference.self <> " and/or one or more other ") (Grammar.after (Noun.filtered Subject.plural) " enter"))
   in Grammar.choice
        [ Befalling.about [Target.becameSlot] (Subject.shaped [] enters (Grammar.after Subject.alongside " enters")),
          single [Filter.IsTapped] " enters tapped",
          single [Filter.Not Filter.IsTapped] " enters untapped",
          single [Filter.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.from = Set.singleton Zone.Exile, EnteredZone.to = Zone.Battlefield, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False}] " enters from exile",
          single [Filter.HasCountersOfAnyKind] " enters with a counter on it",
          under (single [Subject.theirs] " enters under an opponent's control"),
          -- As older text says "you control" (The Alright Henge).
          Scope.rarely (single [Subject.yours] " enters the battlefield under your control"),
          putting,
          unplayed,
          andOr,
          Befalling.about [Target.becameSlot] (Grammar.after (Subject.shaped [] (\f -> TriggerCondition.AnyOf [enters f, TriggerCondition.TurnedFaceUp (TurnedFaceUpTrigger.matching f)]) (Cost.articled Noun.Permanent)) " enters or is turned face up"),
          Befalling.about [Target.becameSlot] (Subject.shaped [] (\f -> TriggerCondition.AnyOf [enters f, TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Matching f}]) (Grammar.after (Cost.articled Noun.Permanent) " enters or leaves the battlefield"))
        ]

-- | Being tapped, transforming, taking on a designation, fighting and the rest
-- (CR 701.27, CR 702.112b).
becoming :: Grammar TriggerCondition.TriggerCondition
becoming =
  let transforms f = TriggerCondition.Transforms TransformTrigger.defaultValue {TransformTrigger.permanent = ActingPermanent.Matching f, TransformTrigger.intoItself = False}
      creature = Filter.HasCardType CardType.Creature
      it = Befalling.describing [Target.becameSlot]
      one_ = Grammar.choice [it Subject.one, it Subject.hosted]
      designated designation f = TriggerCondition.PermanentBecomesDesignated (PermanentBecomesDesignated.MkPermanentBecomesDesignated designation f)
      tapped batching status actor = BecomesTapState.MkBecomesTapState {BecomesTapState.status = status, BecomesTapState.actor = actor, BecomesTapState.batching = batching, BecomesTapState.paying = Nothing, BecomesTapState.tapper = Nothing, BecomesTapState.cause = Nothing, BecomesTapState.while = Nothing}
      acts batching action f =
        TriggerCondition.PermanentActs
          PermanentActsTrigger.MkPermanentActsTrigger
            { PermanentActsTrigger.acted = PermanentActed.MkPermanentActed {PermanentActed.action = action, PermanentActed.permanent = f, PermanentActed.revealed = Nothing, PermanentActed.spent = (), PermanentActed.payer = Nothing, PermanentActed.linked = Nothing},
              PermanentActsTrigger.batching = batching
            }
      doing verb action = Subject.shaped [] (acts Batching.EachOccurrence action . ActingPermanent.Matching) (Grammar.after one_ (" " <> verb))
      enters = TriggerCondition.Enters EntersTrigger.defaultValue
      -- "A permanent you control transforms or a permanent you control enters
      -- transformed" (CR 701.27f).
      transformed =
        Subject.shaped
          []
          (\f -> TriggerCondition.AnyOf [transforms f, TriggerCondition.Enters (EntersTrigger.matching f) {EntersTrigger.transformed = True}])
          (Grammar.partial (\(f, g) -> Monad.guard (f == g) *> Just f) (\f -> Just (f, f)) (Grammar.both (Grammar.after (Cost.articled Noun.Permanent) " transforms or ") (Grammar.after (Cost.articled Noun.Permanent) " enters transformed")))
      own = Befalling.own
      its literal = Befalling.about [Target.selfSlot] . Grammar.exactly (Reference.self <> literal)
      -- "That Mount or Vehicle".
      ridden = Befalling.noting (\s -> s {Scope.worded = [([Text.pack "that Mount or Vehicle"], SlotName.MkSlotName (Text.pack "thatCrewedOrSaddled"))]})
      -- CR 115.1.
      targeted relation kinds subject = TriggerCondition.BecomesTargeted BecomesTargetedTrigger.defaultValue {BecomesTargetedTrigger.subject = subject, BecomesTargetedTrigger.relation = relation, BecomesTargetedTrigger.kinds = kinds}
      -- "A creature you control or a creature spell you control".
      eitherZone =
        Subject.nothing $
          Grammar.exactly
            "a creature you control or a creature spell you control becomes the target of a spell or ability an opponent controls"
            ( case targeted PlayerRelation.Opponent (Set.fromList [minBound .. maxBound]) (TargetedSubject.Permanent (ActingPermanent.Matching (Filter.And [creature, Subject.yours]))) of
                TriggerCondition.BecomesTargeted t -> TriggerCondition.BecomesTargeted t {BecomesTargetedTrigger.zones = Set.fromList [Zone.Battlefield, Zone.Stack]}
                c -> c
            )
      mentored = SlotName.MkSlotName (Text.pack "thatMentoredCreature")
      allTogether c = case c of
        TriggerCondition.BecomesTargeted t -> TriggerCondition.BecomesTargeted t {BecomesTargetedTrigger.batching = Batching.OneOrMore}
        _ -> c
      abilities = Set.fromList [StackObjectKind.ActivatedAbility, StackObjectKind.TriggeredAbility]
      -- "That ability", the one targeting it.
      aiming = Befalling.noting (\s -> s {Scope.worded = [([Text.pack "that ability"], Trigger.targetingObject)]})
      targetedBy change subject kinds = case targeted PlayerRelation.AnyPlayer kinds subject of
        TriggerCondition.BecomesTargeted t -> TriggerCondition.BecomesTargeted (change t)
        c -> c
      solely = aiming (its " becomes the target of an ability that targets only it" (targetedBy (\t -> t {BecomesTargetedTrigger.sourceFilter = Just (Filter.TargetsOnlyOne Filter.IsSource)}) (TargetedSubject.Permanent ActingPermanent.Self) abilities))
      victim c = case c of
        TriggerCondition.BecomesTargeted t | TargetedSubject.Permanent (ActingPermanent.Matching f) <- BecomesTargetedTrigger.subject t -> Just (f, t)
        _ -> Nothing
      -- CR 113.7: whose source is the permanent so named.
      landed =
        let whole ((f, g), name) = targetedBy (\t -> t {BecomesTargetedTrigger.sourceFilter = Just (Filter.FromSource (Noun.conjunction (Noun.conjuncts g <> [Filter.HasName name])))}) (TargetedSubject.Permanent (ActingPermanent.Matching f)) abilities
            parts (f, t) = case fmap (List.partition isName . Noun.conjuncts) (BecomesTargetedTrigger.sourceFilter t Monad.>>= source) of
              Just ([Filter.HasName name], gs) -> Just ((f, Noun.conjunction gs), name)
              _ -> Nothing
            source f = case f of
              Filter.FromSource g -> Just g
              _ -> Nothing
            isName f = case f of
              Filter.HasName _ -> True
              _ -> False
         in aiming $
              Grammar.embed
                whole
                (victim Monad.>=> parts)
                (Grammar.both (Grammar.both (Grammar.after (it Subject.one) " becomes the target of an ability of ") (Cost.articled Noun.Permanent)) (Grammar.before " named " Noun.title))
      copied =
        aiming . Befalling.noting (\s -> s {Scope.called = [Text.pack "ability"]}) . Befalling.about [Trigger.targetingObject] $
          Grammar.embed
            (\f -> targetedBy (\t -> t {BecomesTargetedTrigger.sourceKeyword = Just KeywordFamily.Backup}) (TargetedSubject.Permanent (ActingPermanent.Matching f)) (Set.fromList [minBound .. maxBound]))
            (fmap fst . victim)
            (Grammar.after (it Subject.one) " becomes the target of a backup ability")
      attaching end f g = TriggerCondition.AttachmentChanges (AttachmentTrigger.MkAttachmentTrigger (end f) AttachDirection.Attaches g)
   in Grammar.choice
        [ Subject.numbering (Subject.shaped [] (TriggerCondition.BecomesTapState . tapped Batching.OneOrMore TapState.Tapped . ActingPermanent.Matching) (Grammar.after Subject.many " become tapped")),
          own "enters or becomes tapped" (TriggerCondition.AnyOf [enters, TriggerCondition.BecomesTapState (tapped Batching.EachOccurrence TapState.Tapped ActingPermanent.Self)]),
          own "becomes tapped to pay a teamwork cost" (TriggerCondition.BecomesTapState (tapped Batching.EachOccurrence TapState.Tapped ActingPermanent.Self) {BecomesTapState.paying = Just KeywordFamily.Teamwork}),
          own "becomes untapped during your untap step" (TriggerCondition.BecomesTapState (tapped Batching.EachOccurrence TapState.Untapped ActingPermanent.Self) {BecomesTapState.while = Just (Condition.During (DuringPhase.MkDuringPhase (PhaseSelector.Step (Phase.Beginning BeginningStep.Untap)) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))))}),
          Subject.shaped [] transforms (Grammar.after one_ " transforms"),
          -- What it became is what card data asks of it.
          Grammar.partial
            (\(f, g) -> Just (transforms (Noun.conjunction (Noun.conjuncts f <> Noun.conjuncts g))))
            ( \c -> case c of
                TriggerCondition.Transforms t | ActingPermanent.Matching f <- TransformTrigger.permanent t, (whose, what) <- List.span (== Subject.yours) (Noun.conjuncts f), c == transforms f -> Just (Noun.conjunction whose, Noun.conjunction what)
                _ -> Nothing
            )
            (Grammar.both (Grammar.after (it Subject.one) " transforms into ") (Cost.articled Noun.Permanent)),
          transformed,
          own ("transforms into " <> Reference.self <> " or dies") (TriggerCondition.AnyOf [TriggerCondition.Transforms TransformTrigger.defaultValue {TransformTrigger.intoItself = True}, TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self)]),
          own "becomes renowned" (designated Designation.Renowned Filter.IsSource),
          Subject.shaped [] (designated Designation.Renowned) (Grammar.after (it Subject.one) " becomes renowned"),
          own "becomes saddled for the first time each turn" (designated Designation.Saddled Filter.IsSource),
          -- "That creature" is the one mentored.
          Befalling.about [mentored] (attached TriggerCondition.AttachedCreatureMentors " mentors a creature"),
          own "enlists a creature" (TriggerCondition.Crews (CrewRole.Enlister (Filter.And []))),
          -- "That creature" is the one enlisted.
          Befalling.about [Trigger.tappedPermanent] . Subject.shaped [] (TriggerCondition.Crews . CrewRole.Enlister) $
            Grammar.before (Reference.self <> " enlists ") (Grammar.admitting (const (/= creature)) (Cost.articled Noun.Permanent)),
          -- CR 702.184a. "That creature" is the one tapped for it.
          Subject.shaped [] (\f -> TriggerCondition.Crews (CrewRole.Crewer (CrewerTrigger.by TapKeyword.Station (ActingPermanent.Matching f)) {CrewerTrigger.crewed = Filter.IsSource})) (Grammar.after (Befalling.describing [Trigger.tappedPermanent] Subject.one) (" stations " <> Reference.self)),
          eitherZone,
          solely,
          landed,
          copied,
          Befalling.befalling (Subject.nothing (Grammar.exactly "you and/or at least one permanent you control becomes the target of a spell or ability an opponent controls" (allTogether (targeted PlayerRelation.Opponent (Set.fromList [minBound .. maxBound]) (TargetedSubject.PlayerOrPermanent PlayerRelation.You (ActingPermanent.Matching Subject.yours)))))),
          Subject.nothing (Grammar.exactly "a player or permanent becomes the target of an ability you control" (targeted PlayerRelation.You (Set.fromList [StackObjectKind.ActivatedAbility, StackObjectKind.TriggeredAbility]) (TargetedSubject.PlayerOrPermanent PlayerRelation.AnyPlayer (ActingPermanent.Matching (Filter.And []))))),
          ridden $ own "saddles a Mount or crews a Vehicle" (TriggerCondition.AnyOf (fmap (TriggerCondition.Crews . CrewRole.Crewer . CrewerTrigger.self) [TapKeyword.Saddle, TapKeyword.Crew])),
          doing "fights" PermanentAction.Fight,
          doing "mutates" PermanentAction.Mutate,
          doing "phases in" PermanentAction.PhaseIn,
          Subject.numbering (Subject.shaped [] (acts Batching.OneOrMore PermanentAction.PhaseOut . ActingPermanent.Matching) (Grammar.after Subject.many " phase out")),
          its "'s cumulative upkeep is paid" (acts Batching.EachOccurrence PermanentAction.PayCumulativeUpkeep ActingPermanent.Self),
          its "'s echo cost is paid" (acts Batching.EachOccurrence PermanentAction.PayEcho ActingPermanent.Self),
          Befalling.about [Target.selfSlot] (Grammar.exactly ("a player doesn't pay " <> Reference.self <> "'s cumulative upkeep") (acts Batching.EachOccurrence PermanentAction.DeclineCumulativeUpkeep ActingPermanent.Self)),
          Subject.shaped [] (TriggerCondition.TurnedFaceUp . TurnedFaceUpTrigger.matching) (Grammar.after (it Subject.hosted) " is turned face up"),
          Subject.nothing (Subject.paired (\f g -> TriggerCondition.Exploits ExploitTrigger.MkExploitTrigger {ExploitTrigger.exploiter = ActingPermanent.Matching f, ExploitTrigger.exploited = g}) (Grammar.both (Grammar.after Subject.one " exploits ") (Grammar.admitting (const (/= creature)) (Cost.articled Noun.Permanent)))),
          Befalling.about [Target.selfSlot] (Grammar.embed (attaching (const AttachmentEnd.Host) (Filter.And [])) (\c -> case c of TriggerCondition.AttachmentChanges t -> Just (AttachmentTrigger.other t); _ -> Nothing) (Grammar.after (Cost.articled Noun.Permanent) (" becomes attached to " <> Reference.self))),
          Subject.nothing (Subject.paired (attaching AttachmentEnd.Neither) (Grammar.both (Cost.articled Noun.Permanent) (Grammar.before " becomes attached to " (Cost.articled Noun.Permanent))))
        ]

-- | Counters put on or removed (CR 122).
countering :: Grammar TriggerCondition.TriggerCondition
countering =
  let kinds = Grammar.embed WhichCounters.OfKind (\k -> case k of WhichCounters.OfKind x -> Just x; WhichCounters.OfAnyKind -> Nothing) CounterWord.counterKind
      change kind motion holder grouping threshold =
        TriggerCondition.CountersChange
          CounterTrigger.MkCounterTrigger
            { CounterTrigger.kind = Right kind,
              CounterTrigger.motion = motion,
              CounterTrigger.holder = holder,
              CounterTrigger.threshold = threshold,
              CounterTrigger.grouping = grouping,
              CounterTrigger.frequency = TriggerFrequency.EveryTime,
              CounterTrigger.scope = Subject.everyTurn
            }
      kindOf c = case c of
        TriggerCondition.CountersChange t | Right k@(WhichCounters.OfKind _) <- CounterTrigger.kind t -> Just k
        _ -> Nothing
      own make = Befalling.about [Target.selfSlot] . Grammar.embed make kindOf
      removed = CounterMotion.Removed
      -- However many there are, on however many permanents (CR 603.2c).
      whole (literal, relation) =
        Befalling.amounting . Subject.nothing $
          Grammar.embed
            (\(k, f) -> change k (CounterMotion.Put relation) (CounterHolder.Permanent f Nothing) CounterGrouping.EachBatch Nothing)
            (\c -> case c of TriggerCondition.CountersChange t | CounterHolder.Permanent f _ <- CounterTrigger.holder t -> fmap (flip (,) f) (kindOf c); _ -> Nothing)
            (Grammar.before (fst literal <> "one or more ") (Grammar.both (Grammar.after kinds (" counters" <> snd literal)) (Grammar.choice [Grammar.before "one or more " Subject.several, Scope.rarely Subject.several])))
      -- "That many" is how many there were.
      several literal motion threshold = Befalling.amounting (own (\k -> change k motion CounterHolder.Self CounterGrouping.EachPermanent threshold) (Grammar.before (fst literal) (Grammar.after kinds (snd literal <> Reference.self))))
   in Grammar.choice
        [ own (\k -> change k (removed Nothing) CounterHolder.Self CounterGrouping.EachCounter Nothing) (Grammar.before "a " (Grammar.after kinds (" counter is removed from " <> Reference.self))),
          whole (("", " are put on "), PlayerRelation.AnyPlayer),
          whole (("you put ", " on "), PlayerRelation.You),
          several ("one or more ", " counters are removed from ") (removed Nothing) Nothing,
          several ("the last ", " counter is removed from ") (removed Nothing) (Just 0),
          several ("you remove the last ", " counter from ") (removed (Just PlayerRelation.You)) (Just 0),
          Befalling.amounting $
            Subject.shaped
              []
              (\f -> change WhichCounters.OfAnyKind (removed Nothing) (CounterHolder.Permanent f Nothing) CounterGrouping.EachPermanent Nothing)
              (Grammar.before "one or more counters are removed from " (Befalling.describing [Target.becameSlot] Subject.one)),
          Befalling.amounting (Subject.nothing (Grammar.exactly "you put one or more counters on a permanent or player" (change WhichCounters.OfAnyKind (CounterMotion.Put PlayerRelation.You) (CounterHolder.Permanent (Filter.And []) (Just PlayerRelation.AnyPlayer)) CounterGrouping.EachPermanent Nothing)))
        ]
