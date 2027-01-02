{-# LANGUAGE Safe #-}

-- | What players do that a trigger watches for
module Parun.Oracle.Syntax.Conduct where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Befalling as Befalling
import qualified Parun.Oracle.Syntax.Condition as Condition.Syntax
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Subject as Subject
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityWatch as AbilityWatch
import qualified Parun.Types.ActedCards as ActedCards
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.CausingEntry as CausingEntry
import qualified Parun.Types.ChapterMoment as ChapterMoment
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControlDirection as ControlDirection
import qualified Parun.Types.ControlSubject as ControlSubject
import qualified Parun.Types.ControlTrigger as ControlTrigger
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Copies as Copies
import qualified Parun.Types.Count as Count
import qualified Parun.Types.CounteringTrigger as CounteringTrigger
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntryBearer as EntryBearer
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.NameChooser as NameChooser
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerDrawsNthCard as PlayerDrawsNthCard
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlaysLand as PlaysLand
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RemovalIs as RemovalIs
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.SpellTally as SpellTally
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TappedForManaTrigger as TappedForManaTrigger
import qualified Parun.Types.TappedPermanent as TappedPermanent
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.WatchedAbility as WatchedAbility
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

-- | What players do, what causes an event, abilities activated, and spells cast
-- with more said of them than 'Trigger' reads.
event :: Grammar TriggerCondition.TriggerCondition
event = Grammar.choice [doing, losing, causing, countered, activating, tapping, casting, playing, watching, putting]

-- | An event the words of which say it all.
fixed :: [(String, TriggerCondition.TriggerCondition)] -> Grammar TriggerCondition.TriggerCondition
fixed = Subject.nothing . Grammar.choice . fmap (uncurry Grammar.exactly)

-- | 'fixed', of a player who is "that player" after it.
befalling :: [(String, TriggerCondition.TriggerCondition)] -> Grammar TriggerCondition.TriggerCondition
befalling = Befalling.befalling . fixed

acts :: PlayerRelation.PlayerRelation -> PlayerAction.PlayerAction -> TriggerCondition.TriggerCondition
acts relation action = TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed {PlayerActed.action = action, PlayerActed.player = relation, PlayerActed.causedBy = ()}) TriggerFrequency.EveryTime ActedCards.Any)

draws :: PlayerScope.PlayerScope -> Maybe Natural.Natural -> Maybe StepBegins.StepBegins -> TriggerCondition.TriggerCondition
draws who n within = TriggerCondition.PlayerDrawsNthCard PlayerDrawsNthCard.MkPlayerDrawsNthCard {PlayerDrawsNthCard.player = who, PlayerDrawsNthCard.nth = n, PlayerDrawsNthCard.within = within, PlayerDrawsNthCard.exceptFirstInDrawStep = False, PlayerDrawsNthCard.playerWho = Nothing, PlayerDrawsNthCard.card = Nothing}

doing :: Grammar TriggerCondition.TriggerCondition
doing =
  let you = PlayerScope.Related PlayerRelation.You
      yourTurn = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)
      drawStep = StepBegins.MkStepBegins (Phase.Beginning BeginningStep.DrawStep) Nothing yourTurn
      life direction relation scope batching frequency exactly_ = TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger direction relation scope batching frequency exactly_ Nothing Nothing)
      amounting = Befalling.amounting
   in Grammar.choice
        [ fixed
            [ -- CR 111.2: a token is created under its owner's control.
              ("you create one or more tokens for the first time each turn", TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Battlefield) {PutIntoZoneTrigger.card = ActingPermanent.Matching (Filter.And [Filter.IsToken, Subject.owned]), PutIntoZoneTrigger.from = Set.singleton Zone.Battlefield, PutIntoZoneTrigger.batching = Batching.OneOrMore, PutIntoZoneTrigger.frequency = TriggerFrequency.FirstTimeEachTurn}),
              ("you clash and win", acts PlayerRelation.You PlayerAction.WinClash),
              ("you draw your first or second card each turn", TriggerCondition.AnyOf (fmap (\n -> draws you (Just n) Nothing) [1, 2])),
              ("you draw your first card during each of your draw steps", draws you (Just 1) (Just drawStep)),
              ("one or more players discard one or more cards", TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger (DiscardSubject.Discarder (PlayerActsOn.MkPlayerActsOn PlayerRelation.AnyPlayer (Filter.And []))) DiscardWay.AnyDiscard Batching.OneOrMore TriggerFrequency.EveryTime))
            ],
          befalling
            [ ("an opponent commits a crime", TriggerCondition.PlayerCommitsCrime PlayerRelation.Opponent),
              ("a player commits a crime", TriggerCondition.PlayerCommitsCrime PlayerRelation.AnyPlayer),
              ("an opponent gains control of a permanent from you", TriggerCondition.ControlChanges (ControlTrigger.MkControlTrigger ControlDirection.Loses (ControlSubject.Matching (PlayerActsOn.MkPlayerActsOn PlayerRelation.Opponent (Filter.And []))))),
              ("enchanted opponent draws a card", draws (PlayerScope.NamedBySource SourcePlayer.Enchanted) Nothing Nothing)
            ],
          amounting . befalling $
            [("an opponent is dealt 3 or more damage by a single source", TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger (ActingPermanent.Matching (Filter.And [])) Nothing (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.Opponent))) Comparison.AtLeast 3 False TriggerFrequency.EveryTime Batching.EachOccurrence False False))],
          amounting . fixed $
            [ ("damage that would be dealt to you is prevented", TriggerCondition.DamageToPlayerPrevented PlayerRelation.You),
              ("you gain life for the first time during each of your turns", life LifeDirection.Gained PlayerRelation.You yourTurn Batching.EachOccurrence TriggerFrequency.FirstTimeEachTurn Nothing),
              ("one or more opponents lose life", life LifeDirection.Lost PlayerRelation.Opponent Subject.everyTurn Batching.OneOrMore TriggerFrequency.EveryTime Nothing),
              ("one or more opponents each lose exactly 1 life", life LifeDirection.Lost PlayerRelation.Opponent Subject.everyTurn Batching.OneOrMore TriggerFrequency.EveryTime (Just 1))
            ],
          Subject.nothing $
            Subject.shaped
              []
              (\f -> TriggerCondition.PermanentSacrificed (Befalling.sacrificing PlayerRelation.AnyPlayer f) {SacrificeTrigger.batching = Batching.OneOrMore})
              (Grammar.before "one or more players sacrifice one or more " (Noun.filtered Subject.plural))
        ]

-- | "A player loses the game" (CR 104.3).
losing :: Grammar TriggerCondition.TriggerCondition
losing = Grammar.choice (fmap (\(who, player) -> befalling [(who <> " loses the game", TriggerCondition.PlayerLosesGame player)]) (("enchanted player", PlayerRef.PlayerHostOfBound Target.selfSlot) : fmap (fmap PlayerRef.Relative) Subject.players))

-- | "A spell or ability an opponent controls causes a land to be put into your
-- graveyard from the battlefield": an event with a cause.
causing :: Grammar TriggerCondition.TriggerCondition
causing =
  let caused relation c = TriggerCondition.CausedBy CausedBy.MkCausedBy {CausedBy.controller = relation, CausedBy.toController = False, CausedBy.sourceKeyword = Nothing, CausedBy.sourceKind = Nothing, CausedBy.sourceFilter = Nothing, CausedBy.condition = c}
      controllers = [("a spell or ability an opponent controls ", PlayerRelation.Opponent), ("a spell or ability you control ", PlayerRelation.You)]
      gone zone owner = LeavesTrigger.defaultValue {LeavesTrigger.destinations = Set.singleton OwnedZone.MkOwnedZone {OwnedZone.zone = zone, OwnedZone.owner = owner}}
      -- "That opponent", whose spell or ability it was.
      culprit = Befalling.noting (\s -> s {Scope.person = Just (SlotName.MkSlotName (Text.pack "thatCausingController"))})
      departs = Befalling.departing Trigger.departedPermanent . Befalling.describing [Target.becameSlot]
      by (literal, relation) =
        [ (if relation == PlayerRelation.Opponent then culprit else id) $ Subject.shaped [] (\f -> caused relation (TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Matching f, LeavesTrigger.removal = RemovalIs.Destroyed})) (Grammar.before (literal <> "destroys ") (departs (Cost.articled Noun.Permanent))),
          Subject.shaped [Subject.owned] (\f -> caused relation (TriggerCondition.Leaves (gone Zone.Graveyard PlayerRelation.AnyPlayer) {LeavesTrigger.permanent = LeavingPermanent.Matching f})) (Grammar.before (literal <> "causes ") (Grammar.after (departs (Cost.articled Noun.Permanent)) " to be put into your graveyard from the battlefield")),
          Subject.numbering (Grammar.exactly (literal <> "causes one or more cards to be exiled from an opponent's library") (caused relation (TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Exile) {PutIntoZoneTrigger.card = ActingPermanent.Matching (Filter.And [Filter.IsCard, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.Opponent)]), PutIntoZoneTrigger.from = Set.singleton Zone.Library, PutIntoZoneTrigger.batching = Batching.OneOrMore}))),
          Befalling.noting (\s -> s {Scope.antecedent = [Target.becameSlot], Scope.befallen = [Target.becameSlot], Scope.called = [Text.pack "card"], Scope.plural = True}) . Subject.numbering $ Grammar.exactly (literal <> "causes you to discard cards") (caused relation (TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger (DiscardSubject.Discarder (PlayerActsOn.MkPlayerActsOn PlayerRelation.You (Filter.And []))) DiscardWay.AnyDiscard Batching.OneOrMore TriggerFrequency.EveryTime))),
          Subject.nothing (Grammar.exactly (literal <> "causes you to discard a card") (caused relation (Befalling.discarding (DiscardSubject.Discarder (PlayerActsOn.MkPlayerActsOn PlayerRelation.You (Filter.And []))))))
        ]
      anyone = caused PlayerRelation.AnyPlayer (acts PlayerRelation.AnyPlayer PlayerAction.Shuffle)
      itself c = case c of
        TriggerCondition.CausedBy t -> TriggerCondition.CausedBy t {CausedBy.toController = True}
        _ -> c
   in Grammar.choice $
        foldMap by controllers
          <> [ befalling [("a spell or ability causes a player to shuffle their library", anyone), ("a spell or ability causes its controller to shuffle their library", itself anyone)]
             ]

-- | "A spell or ability you control counters a spell" (CR 701.6a).
countered :: Grammar TriggerCondition.TriggerCondition
countered =
  let counters = TriggerCondition.Countered
   in Grammar.choice
        [ fixed [("a spell or ability you control counters a spell", counters CounteringTrigger.defaultValue {CounteringTrigger.counterer = PlayerRelation.You})],
          fixed [("a spell an opponent controls is countered by a spell or ability you control", counters CounteringTrigger.defaultValue {CounteringTrigger.counterer = PlayerRelation.You, CounteringTrigger.holder = PlayerRelation.Opponent})],
          fixed [("a spell you've cast is countered", counters CounteringTrigger.defaultValue {CounteringTrigger.caster = PlayerRelation.You})]
        ]

-- | An ability activated, by its kind, its cost or its source (CR 602.2).
activating :: Grammar TriggerCondition.TriggerCondition
activating =
  let plainly = ActivationCriteria.MkActivationCriteria {ActivationCriteria.grantedBy = Nothing, ActivationCriteria.whichKind = Nothing, ActivationCriteria.whichLoyalty = Nothing, ActivationCriteria.whichAbility = Nothing, ActivationCriteria.whichCost = ProhibitedCost.EveryCost, ActivationCriteria.thisAbility = False}
      by designator = Filter.IsActivatedAbility plainly {ActivationCriteria.grantedBy = Just designator}
      manaless = Filter.IsActivatedAbility plainly {ActivationCriteria.whichKind = Just AbilityKind.NonManaAbility}
      tapless = Filter.IsActivatedAbility plainly {ActivationCriteria.whichCost = ProhibitedCost.WithoutTapSymbol}
      activated = TriggerCondition.AbilityActivated . Noun.conjunction
      loyal = activated [Subject.yours, Filter.IsActivatedAbility plainly {ActivationCriteria.whichLoyalty = Just LoyaltyKind.LoyaltyAbility}, source Subject.host]
      about = Befalling.about [Trigger.thatAbility]
      whose relation = Filter.HeldBy Holder.Controller (ControllerRelation.Related relation)
      named = [("a boast", KeywordDesignator.OfKeyword Keyword.Boast), ("a ninjutsu", KeywordDesignator.OfFamily KeywordFamily.Ninjutsu), ("a power-up", KeywordDesignator.OfKeyword Keyword.PowerUp)]
      tapped f = TriggerCondition.BecomesTapState BecomesTapState.MkBecomesTapState {BecomesTapState.status = TapState.Tapped, BecomesTapState.actor = ActingPermanent.Matching f, BecomesTapState.batching = Batching.EachOccurrence, BecomesTapState.paying = Nothing, BecomesTapState.tapper = Nothing, BecomesTapState.cause = Nothing, BecomesTapState.while = Nothing}
      artifact = Filter.HasCardType CardType.Artifact
      source f = Filter.FromSource (Filter.And [f, Subject.battlefield])
      without = " without {T} in its activation cost"
      -- CR 602.2a: whoever activates it controls its source, or did.
      own = Filter.FromSource (Filter.And [artifact, Subject.battlefield, Filter.HeldByBound Holder.Controller Trigger.thatPlayer])
   in Grammar.choice
        [ about . Grammar.choice $
            fmap (\(literal, designator) -> Grammar.exactly ("you activate " <> literal <> " ability") (activated [Subject.yours, by designator])) named
              <> [ Grammar.exactly "you activate an ability of a card in your graveyard" (activated [Subject.yours, Filter.FromSource (Filter.And [Filter.IsInZone Zone.Graveyard, Subject.owned])]),
                   Noun.having (Set.member Scope.CardName) (Befalling.befalling (Grammar.exactly "an opponent activates an ability of a source with the chosen name" (activated [Subject.theirs, Filter.FromSource (Filter.HasChosenName NameChooser.AnyChooser)]))),
                   Grammar.exactly "an ability of equipped creature is activated, if it isn't a mana ability" (activated [Filter.FromSource (Filter.And [Filter.HasCardType CardType.Creature, Subject.host]), manaless]),
                   Befalling.befalling (Grammar.exactly "a player activates an ability that isn't a mana ability" (activated [manaless])),
                   Grammar.exactly ("you activate " <> Reference.self <> "'s outlast ability") (activated [Subject.yours, Filter.FromSource Filter.IsSource, by (KeywordDesignator.OfFamily KeywordFamily.Outlast)]),
                   Befalling.befalling (Grammar.exactly "an opponent activates an ability of an artifact they control" (activated [whose PlayerRelation.Opponent, own])),
                   Grammar.exactly "you activate an ability with {X} in its activation cost that isn't a mana ability" (activated [Subject.yours, Filter.ManaCostHasSymbol ManaSymbolKind.VariableSymbol, manaless]),
                   Grammar.exactly "you activate an ability that targets a creature or player" (activated [Subject.yours, Filter.TargetsMatching (Filter.Or [Filter.And [Subject.battlefield, Filter.HasCardType CardType.Creature], Filter.IsPlayer (ControllerRelation.Related PlayerRelation.AnyPlayer)])])
                 ],
          -- CR 606.2.
          about (Grammar.partial (const (Just loyal)) (\c -> Monad.guard (c == loyal) *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)) (Grammar.before "you activate a loyalty ability of " Reference.host)),
          -- "That artifact", whichever event it was.
          Befalling.noting (\s -> s {Scope.joint = [Trigger.tappedPermanent, Target.becameSlot], Scope.called = [Text.pack "artifact"]}) . Befalling.befalling . fixed $
            [ ("an artifact becomes tapped or a player activates an artifact's ability" <> without, TriggerCondition.AnyOf [tapped artifact, activated [source artifact, tapless]]),
              ("an artifact an opponent controls becomes tapped or an opponent activates an artifact's ability" <> without, TriggerCondition.AnyOf [tapped (Filter.And [artifact, Subject.theirs]), activated [Subject.theirs, source artifact, tapless]]),
              ("enchanted artifact becomes tapped or a player activates an ability of enchanted artifact" <> without, TriggerCondition.AnyOf [tapped Subject.host, activated [Filter.FromSource Subject.host, tapless]])
            ],
          Subject.nothing (fixed [("you cast an instant or sorcery spell that targets only " <> Reference.self <> " or activate an ability that targets only " <> Reference.self, TriggerCondition.AnyOf [TriggerCondition.SpellCast (SpellCast.matching (Filter.And [Subject.yours, instantOrSorcery, Filter.TargetsOnlyOne Filter.IsSource])), activated [Subject.yours, Filter.TargetsOnlyOne Filter.IsSource]])])
        ]

-- | "You next activate an exhaust ability that isn't a mana ability", of the one
-- time a delayed ability triggers (CR 603.7b).
soonest :: Grammar TriggerCondition.TriggerCondition
soonest =
  let activated = TriggerCondition.AbilityActivated . Noun.conjunction . (Subject.yours :)
      exhausting = Filter.IsActivatedAbility ActivationCriteria.MkActivationCriteria {ActivationCriteria.grantedBy = Just (KeywordDesignator.OfKeyword Keyword.Exhaust), ActivationCriteria.whichKind = Just AbilityKind.NonManaAbility, ActivationCriteria.whichLoyalty = Nothing, ActivationCriteria.whichAbility = Nothing, ActivationCriteria.whichCost = ProhibitedCost.EveryCost, ActivationCriteria.thisAbility = False}
      variable = Filter.ManaCostHasSymbol ManaSymbolKind.VariableSymbol
   in Grammar.choice
        [ Befalling.noting (\s -> s {Scope.called = [Text.pack "ability"]}) (Befalling.about [Trigger.thatAbility] (Grammar.exactly "you next activate an exhaust ability that isn't a mana ability" (activated [exhausting]))),
          -- "That spell or ability", whichever it was.
          Befalling.noting (\s -> s {Scope.joint = [Trigger.castSpell, Trigger.thatAbility]}) . Subject.nothing $
            Grammar.exactly
              "you next cast a spell with {X} in its mana cost or activate an ability with {X} in its activation cost"
              (TriggerCondition.AnyOf [TriggerCondition.SpellCast (SpellCast.matching (Noun.conjunction [Subject.yours, variable])), activated [variable]])
        ]

instantOrSorcery :: Noun.Conjunct
instantOrSorcery = Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery]

-- | "A basic land is tapped for mana of the chosen color" (CR 106.12a).
tapping :: Grammar TriggerCondition.TriggerCondition
tapping =
  let tapped player mana f = TriggerCondition.TappedForMana TappedForManaTrigger.MkTappedForManaTrigger {TappedForManaTrigger.permanent = TappedPermanent.Matching f, TappedForManaTrigger.player = player, TappedForManaTrigger.mana = mana}
      tappedOf c = case c of
        TriggerCondition.TappedForMana t | TappedPermanent.Matching f <- TappedForManaTrigger.permanent t -> Just f
        _ -> Nothing
      it = Befalling.about [Trigger.manaSource]
   in Grammar.choice
        [ it (Noun.having (Set.member Scope.Color) (Grammar.embed (tapped PlayerRelation.AnyPlayer ManaSpecification.ChosenColor) tappedOf (Grammar.after (Cost.articled Noun.Permanent) " is tapped for mana of the chosen color"))),
          it (Grammar.embed (tapped PlayerRelation.You (ManaSpecification.OfType ManaType.Colorless)) tappedOf (Grammar.before "you tap " (Grammar.after (Cost.articled Noun.Permanent) " for {C}")))
        ]

-- | More of the spells cast: "your first spell with {X} in its mana cost each
-- turn", "a modal spell", "~ while you control a creature".
casting :: Grammar TriggerCondition.TriggerCondition
casting =
  let spell_ = Befalling.noting (\s -> s {Scope.called = [Text.pack "spell"], Scope.antecedent = [Trigger.castSpell], Scope.befallen = [Trigger.castSpell]})
      cast = SpellCast.matching
      with = TriggerCondition.SpellCast
      nth n f = with (cast (Noun.conjunction f)) {SpellCast.ordinal = Just n}
      symbol = Filter.ManaCostHasSymbol
      variable = Befalling.noting (\s -> s {Scope.variable = Just (Quantity.InSlot Trigger.castSpellX)})
      paid = Filter.Paid . KeywordDesignator.OfFamily
      pile = Filter.HeldBy Holder.CastFromPile (ControllerRelation.Related PlayerRelation.You)
      -- What is said after a spell's description that card data asks of the spell.
      also (words_, extra) = Subject.shaped (Subject.yours : extra) (with . cast) (Grammar.before "you cast " (Grammar.after (Cost.articled Noun.Spell) words_))
      -- Each stands for a description of its own.
      alone words_ extra = Grammar.exactly ("you cast " <> words_) (with (cast (Noun.conjunction (Subject.yours : extra))))
      either_ (literal, f) = Subject.shaped [Subject.yours] (with . cast) (Grammar.before literal (Grammar.partial (\g -> Just (Filter.Or [f, g])) (\g -> case g of Filter.Or [h, k] | f == h -> Just k; _ -> Nothing) (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Singular))))
      gated literal extra change =
        Befalling.about [Target.selfSlot] $
          Grammar.embed
            (\c -> with (change SpellCast.self) {SpellCast.while = Just c})
            (\c -> case c of TriggerCondition.SpellCast t -> SpellCast.while t; _ -> Nothing)
            (Grammar.before ("you cast " <> Reference.self <> literal) extra)
      ownPile = Condition.Compares (Compares.MkCompares (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Stack (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.And [Filter.IsSource, Filter.ControllerIs Holder.CastFromPile]) Aggregation.Members)) Comparison.AtLeast (Quantity.Literal 1))
      during = Condition.Any (fmap (\p -> Condition.During (DuringPhase.MkDuringPhase (PhaseSelector.Step p) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)))) [Phase.PrecombatMain, Phase.PostcombatMain])
      mine = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)
      creature = Filter.HasCardType CardType.Creature
      onStack f = Subject.least (Quantity.Count (Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Stack (PlayerRef.Relative PlayerRelation.AnyPlayer))) f Aggregation.Members)) 1
      unexiled = onStack (Filter.And [Filter.IsSource, Filter.Not (Filter.WasCastFrom (Just Zone.Exile))])
      -- CR 601.2a: from any other zone, or another player's hand.
      afar = Filter.Not (Filter.And [Filter.WasCastFrom (Just Zone.Hand), Filter.ControllerIs Holder.CastFromPile])
      enchanteds = Filter.HeldBy Holder.Controller (ControllerRelation.NamedBySource SourcePlayer.Enchanted)
      word = Noun.nounWord Oracle.Filter.Singular
      kindred = Noun.subtyped Oracle.Filter.Singular
      -- CR 110.4b.
      permanent = Filter.Or (fmap Filter.HasCardType [CardType.Artifact, CardType.Battle, CardType.Creature, CardType.Enchantment, CardType.Planeswalker])
      typed = Grammar.admitting (const (\f -> case f of Filter.HasCardType _ -> True; _ -> False)) word
      any_ :: Grammar Noun.Conjunct -> Grammar Noun.Conjunct
      any_ g = Grammar.partial (\fs -> Monad.guard (1 < Foldable.length fs) *> Just (Filter.Or fs)) (\f -> case f of Filter.Or fs -> Just fs; _ -> Nothing) (Grammar.listedBy ["or"] g)
      joined :: Grammar (Noun.Conjunct, Noun.Conjunct) -> Grammar Noun.Conjunct
      joined = Grammar.partial (\(f, g) -> Just (Filter.And [f, g])) (\f -> case f of Filter.And [g, h] -> Just (g, h); _ -> Nothing)
      mingled =
        Grammar.choice
          [ joined (Grammar.both (Grammar.after (any_ kindred) " ") (Grammar.choice [Grammar.exactly "permanent" permanent, typed])),
            joined (Grammar.both (Grammar.after kindred " ") (any_ typed))
          ]
      compound = any_ (joined (Grammar.both (Grammar.after word " ") typed))
   in Grammar.choice
        [ spell_ (variable (Grammar.exactly "you cast your first spell with {X} in its mana cost each turn" (nth 1 [Subject.yours, symbol ManaSymbolKind.VariableSymbol]))),
          spell_ . Grammar.choice $
            fmap
              also
              [ (" with {H} in its mana cost", [symbol ManaSymbolKind.PhyrexianSymbol]),
                (" with one or more blue mana symbols in its mana cost", [symbol (ManaSymbolKind.ColoredSymbol (Just Color.Blue))]),
                (" using teamwork", [paid KeywordFamily.Teamwork])
              ]
              <> [ alone "a modal spell" [Filter.IsModal],
                   Noun.having (Set.member Scope.CardName) (also (" with the chosen name", [Filter.HasChosenName NameChooser.AnyChooser])),
                   Scope.rarely (also (" with one of the chosen names", [Filter.HasChosenName NameChooser.AnyChooser])),
                   either_ ("you cast a noncreature or ", Filter.Not (Filter.HasCardType CardType.Creature)),
                   Scope.rarely (Grammar.exactly "you cast your third spell in a turn" (nth 3 [Subject.yours])),
                   Grammar.exactly "you cast your first instant or sorcery spell from your graveyard each turn" (with (cast (Filter.And [instantOrSorcery, Subject.yours, pile])) {SpellCast.ordinal = Just 1, SpellCast.zone = Just Zone.Graveyard}),
                   Subject.shaped [Subject.yours] (\f -> with (cast f) {SpellCast.scope = mine, SpellCast.while = Just during}) (Grammar.before "you cast " (Grammar.after (Cost.articled Noun.Spell) " during your main phase")),
                   Subject.shaped [] (\f -> with (cast f) {SpellCast.scope = mine}) (Grammar.after (Cost.articled Noun.Spell) " is cast during your turn"),
                   Subject.shaped [Subject.yours] (\f -> with (cast f) {SpellCast.copies = Copies.OnlyCopies}) (Grammar.before "you copy " (Cost.articled Noun.Spell)),
                   Befalling.befalling (Grammar.exactly "a player kicks a spell" (with (cast (paid KeywordFamily.Kicker))))
                 ],
          spell_ . Grammar.choice $
            [ -- "A Faerie or Wizard permanent spell", "an Adventure instant or sorcery spell".
              Subject.shaped [Subject.yours] (with . cast) (Grammar.before "you cast " (Subject.articled (Grammar.after mingled " spell"))),
              -- "A Phyrexian creature or artifact creature spell".
              Subject.shaped [Subject.yours] (with . cast) (Grammar.before "you cast " (Subject.articled (Grammar.after compound " spell"))),
              alone "a Doctor spell or creature spell with doctor's companion" [Filter.Or [Filter.HasSubtype (Subtype.Listed ListedSubtype.Doctor), Filter.And [creature, Filter.HasKeyword Keyword.DoctorsCompanion]]],
              alone "an Equipment spell or a spell that targets a creature you control" [Filter.Or [Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment), Filter.TargetsMatching (Filter.And [Subject.battlefield, creature, Subject.yours])]],
              Grammar.exactly "you cast a spell other than your first spell each turn" (with (cast Subject.yours) {SpellCast.while = Just (Subject.least (Quantity.SpellsCast (SpellTally.MkSpellTally {SpellTally.player = PlayerRef.Relative PlayerRelation.You, SpellTally.turn = WhichTurn.ThisTurn})) 2)}),
              Grammar.exactly "you cast a spell during your turn other than your first spell that turn" (with (cast Subject.yours) {SpellCast.scope = mine, SpellCast.while = Just (Subject.least (Quantity.SpellsCast (SpellTally.MkSpellTally {SpellTally.player = PlayerRef.Relative PlayerRelation.You, SpellTally.turn = WhichTurn.ThisTurn})) 2)}),
              Befalling.befalling (Grammar.exactly "an opponent casts an instant spell other than the first instant spell that player casts each turn" (with (cast (Filter.And [Subject.theirs, Filter.HasCardType CardType.Instant])) {SpellCast.ordinal = Just 2, SpellCast.comparison = Comparison.AtLeast})),
              Befalling.befalling (Grammar.exactly "another player casts a spell from anywhere other than their hand" (with (cast (Filter.And [Filter.Not Subject.yours, afar])))),
              Befalling.befalling (Grammar.exactly "enchanted player casts a spell other than the first spell they cast each turn" (with (cast enchanteds) {SpellCast.while = Just (Subject.least (Quantity.Count (Count.MkCount (Scope.Type.InHistory (EventShape.SpellCast CastWindow.ThisTurn)) enchanteds Aggregation.Members)) 2)})),
              Befalling.befalling (Grammar.exactly "enchanted player copies a spell" (with (cast enchanteds) {SpellCast.copies = Copies.OnlyCopies}))
            ],
          Befalling.about [Target.selfSlot] (Grammar.exactly ("you cast " <> Reference.self <> " from anywhere other than exile") (with SpellCast.self {SpellCast.while = Just unexiled})),
          gated " while " Condition.Syntax.condition id,
          Befalling.about [Target.selfSlot] (Grammar.exactly ("you cast " <> Reference.self <> " from your hand") (with SpellCast.self {SpellCast.zone = Just Zone.Hand, SpellCast.while = Just ownPile}))
        ]

-- | Cards played, which are cast or are lands (CR 701.18a).
playing :: Grammar TriggerCondition.TriggerCondition
playing =
  let played relation from f = TriggerCondition.PlayerPlaysLand PlaysLand.MkPlaysLand {PlaysLand.player = relation, PlaysLand.from = from, PlaysLand.filter = f, PlaysLand.thisWay = False}
      cast zone fs = TriggerCondition.SpellCast (SpellCast.matching (Noun.conjunction fs)) {SpellCast.zone = zone}
      -- What the source exiled (CR 607.2a).
      pile = Filter.IsExiledWithSource ExiledPile.OwnAbilities
      exiled relation whose = TriggerCondition.AnyOf [played relation (Just Zone.Exile) pile, cast (Just Zone.Exile) (pile : whose)]
      types = Filter.Measures (Measures.MkMeasures Measure.CardTypeCount Comparison.AtLeast (Operand.Literal 2))
      afar = Filter.Not (Filter.And [Filter.WasCastFrom (Just Zone.Hand), Filter.ControllerIs Holder.CastFromPile])
      fromAfar = Filter.Not (Filter.And [Filter.EnteredThisTurn (EnteredZone.MkEnteredZone {EnteredZone.from = Set.singleton Zone.Hand, EnteredZone.to = Zone.Battlefield, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = Nothing, EnteredZone.discarded = False}), Filter.ControllerIs Holder.Owner])
      any_ = Filter.And []
      -- "It" is whichever of the two was played.
      whichever = Befalling.noting (\s -> s {Scope.called = [Text.pack "spell"]}) . Befalling.about [Trigger.castSpell]
   in Grammar.choice
        [ whichever $
            befalling
              [("a player plays a land or casts a spell", TriggerCondition.AnyOf [played PlayerRelation.AnyPlayer Nothing any_, cast Nothing []])],
          whichever $
            fixed
              [("you play a land or cast a spell", TriggerCondition.AnyOf [played PlayerRelation.You Nothing any_, cast Nothing [Subject.yours]])],
          fixed
            [ ("you play a card exiled with " <> Reference.self, exiled PlayerRelation.You [Subject.yours]),
              ("you play a land or cast a spell from among cards exiled with " <> Reference.self, exiled PlayerRelation.You [Subject.yours]),
              ("you play a card with two or more card types", TriggerCondition.AnyOf [played PlayerRelation.You Nothing types, cast Nothing [Filter.IsCard, Subject.yours, types]]),
              ("you play a land or cast a spell from anywhere other than your hand", TriggerCondition.AnyOf [played PlayerRelation.You Nothing fromAfar, cast Nothing [Subject.yours, afar]])
            ],
          befalling
            [ ("a player plays a card exiled with " <> Reference.self, exiled PlayerRelation.AnyPlayer []),
              ("an opponent plays a nonbasic land", played PlayerRelation.Opponent Nothing (Filter.Not (Filter.HasSupertype (Supertype.Listed ListedSupertype.Basic))))
            ]
        ]

-- | An ability triggering or resolving (CR 603.2).
watching :: Grammar TriggerCondition.TriggerCondition
watching =
  let watch relation ability = TriggerCondition.AbilityWatch AbilityWatch.MkAbilityWatch {AbilityWatch.ability = ability, AbilityWatch.controller = relation}
      final literal moment = ("the final chapter ability of a Saga you control " <> literal, watch PlayerRelation.You (WatchedAbility.SagaFinalChapter moment))
      -- CR 603.2: an ability, which "that ability" is.
      caused :: [(String, TriggerCondition.TriggerCondition)] -> Grammar TriggerCondition.TriggerCondition
      caused = Befalling.noting (\s -> s {Scope.called = [Text.pack "ability"], Scope.worded = [([Text.pack "that ability"], Trigger.thatAbility)]}) . Befalling.about [Trigger.thatAbility] . Grammar.choice . fmap (uncurry Grammar.exactly)
      entry bearer entrant = WatchedAbility.CausedByEntry CausingEntry.MkCausingEntry {CausingEntry.entrant = entrant, CausingEntry.bearer = bearer}
   in Grammar.choice
        [ fixed
            [ final "triggers" ChapterMoment.Triggers,
              final "resolves" ChapterMoment.Resolves
            ],
          caused
            [ ("a creature entering under an opponent's control causes a triggered ability of that creature to trigger", watch PlayerRelation.Opponent (entry EntryBearer.TheEntrant (Filter.HasCardType CardType.Creature))),
              ("a permanent entering causes a triggered ability to trigger", watch PlayerRelation.AnyPlayer (entry EntryBearer.AnyObject (Filter.And []))),
              ("a creature you control attacking causes a triggered ability of that creature to trigger", watch PlayerRelation.You WatchedAbility.CausedByOwnAttack)
            ]
        ]

-- | Cards put into exile or a library from somewhere.
putting :: Grammar TriggerCondition.TriggerCondition
putting =
  let puts to from extra = (PutIntoZoneTrigger.self to) {PutIntoZoneTrigger.card = ActingPermanent.Matching (Noun.conjunction (Filter.IsCard : extra)), PutIntoZoneTrigger.from = Set.fromList from, PutIntoZoneTrigger.batching = Batching.OneOrMore}
      -- CR 701.13a: from your hand, or off the battlefield by what is yours.
      banished =
        TriggerCondition.AnyOf
          [ TriggerCondition.PutIntoZone (puts Zone.Exile [Zone.Hand] [Subject.owned]),
            TriggerCondition.CausedBy CausedBy.MkCausedBy {CausedBy.controller = PlayerRelation.You, CausedBy.toController = False, CausedBy.sourceKeyword = Nothing, CausedBy.sourceKind = Nothing, CausedBy.sourceFilter = Nothing, CausedBy.condition = TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Matching (Filter.And []), LeavesTrigger.destinations = Set.singleton OwnedZone.MkOwnedZone {OwnedZone.zone = Zone.Exile, OwnedZone.owner = PlayerRelation.AnyPlayer}, LeavesTrigger.batching = Batching.OneOrMore}}
          ]
      counted = Quantity.Count (Count.MkCount (Scope.Type.OverBound BoundReading.AsBound Target.becameSlot) (Filter.IsBound Target.becameSlot) Aggregation.Members)
      leaves from = TriggerCondition.LeavesZone (LeavesZoneTrigger.self from) {LeavesZoneTrigger.card = ActingPermanent.Matching (Filter.Not Filter.IsToken), LeavesZoneTrigger.to = Just Zone.Exile, LeavesZoneTrigger.whose = Just PlayerRelation.You, LeavesZoneTrigger.batching = Batching.OneOrMore}
      numbering = Befalling.noting (\s -> s {Scope.much = Just counted, Scope.antecedent = [], Scope.befallen = []})
   in Grammar.choice . ([Befalling.amounting (Grammar.exactly "one or more cards are put into exile from your graveyard" (leaves Zone.Graveyard)), numbering (Grammar.exactly "one or more cards are put into exile from your hand or a spell or ability you control exiles one or more permanents from the battlefield" banished)] <>) . pure . fixed $
        [ ("one or more cards are put into a library from anywhere", TriggerCondition.PutIntoZone (puts Zone.Library [] [])),
          ("one or more cards are put into exile from your library and/or your graveyard", TriggerCondition.AnyOf (fmap leaves [Zone.Library, Zone.Graveyard])),
          ("one or more cards are put into exile during your turn", TriggerCondition.PutIntoZone (puts Zone.Exile [] []) {PutIntoZoneTrigger.orFromNothing = True, PutIntoZoneTrigger.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)})
        ]
