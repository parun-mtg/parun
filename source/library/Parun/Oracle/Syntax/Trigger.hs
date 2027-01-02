{-# LANGUAGE Safe #-}

-- Trigger conditions (CR 603.1): "When ~ enters", "At the beginning of your
-- upkeep", "Whenever you cast a noncreature spell".
module Parun.Oracle.Syntax.Trigger where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Befalling as Befalling
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Condition as Condition.Syntax
import qualified Parun.Oracle.Syntax.Conduct as Conduct
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Syntax.Count
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Event as Event
import qualified Parun.Oracle.Syntax.Fighting as Fighting
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.KeywordAction as KeywordAction
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Past as Past
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.Record as Record
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Retargeting as Retargeting
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Syntax.Verb as Verb
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.ActedCards as ActedCards
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.Actor as Actor
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AttachDirection as AttachDirection
import qualified Parun.Types.AttachmentEnd as AttachmentEnd
import qualified Parun.Types.AttachmentTrigger as AttachmentTrigger
import qualified Parun.Types.AttackCompany as AttackCompany
import qualified Parun.Types.AttackCount as AttackCount
import qualified Parun.Types.AttackMeasure as AttackMeasure
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.AttackedSubject as AttackedSubject
import qualified Parun.Types.AttackedTrigger as AttackedTrigger
import qualified Parun.Types.AttackerTarget as AttackerTarget
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BecomesTapState as BecomesTapState
import qualified Parun.Types.BecomesTargetedTrigger as BecomesTargetedTrigger
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFrom as CastFrom
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.CausedBy as CausedBy
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.CoinFlipTrigger as CoinFlipTrigger
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControlDirection as ControlDirection
import qualified Parun.Types.ControlMargin as ControlMargin
import qualified Parun.Types.ControlSubject as ControlSubject
import qualified Parun.Types.ControlTrigger as ControlTrigger
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Copies as Copies
import qualified Parun.Types.Count as Count
import qualified Parun.Types.CounterGrouping as CounterGrouping
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.CrewRole as CrewRole
import qualified Parun.Types.CrewerTrigger as CrewerTrigger
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DamagedParty as DamagedParty
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DealtDamageTo as DealtDamageTo
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.ExploitTrigger as ExploitTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FlipOutcome as FlipOutcome
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavesZoneTrigger as LeavesZoneTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Lookback as Lookback
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.MillTrigger as MillTrigger
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermanentBecomesDesignated as PermanentBecomesDesignated
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.PermanentsDealDamageToPlayer as PermanentsDealDamageToPlayer
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlacesSticker as PlacesSticker
import qualified Parun.Types.PlanarDieFace as PlanarDieFace
import qualified Parun.Types.PlanarDieTrigger as PlanarDieTrigger
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerDrawsNthCard as PlayerDrawsNthCard
import qualified Parun.Types.PlayerExpends as PlayerExpends
import qualified Parun.Types.PlayerIsDealtDamage as PlayerIsDealtDamage
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlaysLand as PlaysLand
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.PutIntoZoneTrigger as PutIntoZoneTrigger
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RolledNumber as RolledNumber
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StateTrigger as StateTrigger
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.StepOrdinal as StepOrdinal
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TappedForManaTrigger as TappedForManaTrigger
import qualified Parun.Types.TappedPermanent as TappedPermanent
import qualified Parun.Types.TargetedSubject as TargetedSubject
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TransformTrigger as TransformTrigger
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnedFaceUpTrigger as TurnedFaceUpTrigger
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.WhileLimit as WhileLimit
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

-- | A trigger condition with its "when", "whenever" or "at", up to the comma.
condition :: Grammar TriggerCondition.TriggerCondition
condition =
  Reference.noting (const calling) . conjoined . flip Grammar.rather (Befalling.opening "When " "Whenever " PhraseBook.events) . Grammar.choice $
    [ Befalling.opening "When " "Whenever " once,
      Befalling.opening "Whenever " "When " recurring,
      Grammar.before "At the beginning of " step,
      Grammar.exactly "At the beginning of the game" TriggerCondition.GameBegins,
      -- Fruitcake Elemental's, which no Oracle text says.
      Scope.rarely (Grammar.exactly "At the end of your turn" (stepAt (Phase.Ending EndingStep.EndStep) PlayerRelation.You)),
      Grammar.exactly "At end of combat" Time.endOfCombat,
      Grammar.exactly "At end of combat on your turn" (stepAt (Phase.Combat CombatStep.EndOfCombat) PlayerRelation.You),
      Grammar.before "When " lacking,
      Grammar.before "When " filled,
      Grammar.before "When " standing,
      Befalling.opening "Whenever " "When " overfull,
      exerting,
      Befalling.befalling (Befalling.noting (\s -> s {Scope.befallen = [Target.hostSlot]}) (Grammar.before "At the beginning of " hosted))
    ]

-- | "That land", of what the event befell, whatever is named after it.
calling :: Scope.Scope -> Scope.Scope
calling s = case (Scope.called s, Scope.antecedent s) of
  ([noun], [slot]) | noun /= Text.pack "creature", slot /= Target.selfSlot, Foldable.elem noun (fmap (Oracle.Filter.cardType Oracle.Filter.Singular) [minBound .. maxBound]) -> s {Scope.worded = ([Text.pack "that " <> noun], slot) : Scope.worded s}
  _ -> s

-- | Two events said in full, either of which triggers the ability (CR 603.1b):
-- "When ~ enters and whenever you expend 4". What the words after them may refer
-- to is what both name.
conjoined :: Grammar TriggerCondition.TriggerCondition -> Grammar TriggerCondition.TriggerCondition
conjoined g =
  let events c = case c of
        TriggerCondition.AnyOf cs -> cs
        _ -> [c]
      whole cs = case cs of
        [c] -> c
        _ -> TriggerCondition.AnyOf cs
      state c = case c of
        TriggerCondition.StateIs _ -> True
        _ -> False
      -- "And whenever it attacks", of the source.
      its = [("whenever it ", "whenever ~ "), ("when it ", "when ~ "), ("when you sacrifice it", "when you sacrifice ~")]
      named t = t : foldMap (\(a, b) -> foldMap (\rest -> [Text.pack b <> rest]) (Text.stripPrefix (Text.pack a) t)) its
      unnamed t = foldMap (\(a, b) -> foldMap (\rest -> [Text.pack a <> rest]) (Text.stripPrefix (Text.pack b) t)) its <> [t]
      joint s a b =
        let itself :: [SlotName.SlotName] -> Bool
            itself = Foldable.elem Target.selfSlot
            silent = Scope.antecedent b == Scope.antecedent s
            same :: (Eq x) => (Scope.Scope -> Maybe x) -> Maybe x
            same f = if f a == f b then f a else Nothing
            -- One object in a slot of each event's own: "enchanted creature
            -- becomes tapped or is dealt damage, destroy it".
            whichever = case (Scope.antecedent a, Scope.antecedent b) of
              ([x], [y]) | x /= y, not (itself [x, y]) -> [x, y]
              _ -> []
            antecedent
              | itself (Scope.antecedent a) && (silent || itself (Scope.antecedent b)) = [Target.selfSlot]
              | otherwise = filter (\slot -> Foldable.elem slot (Scope.antecedent b)) (Scope.antecedent a)
         in s
              { Scope.antecedent = antecedent,
                Scope.befallen = filter (\slot -> Foldable.elem slot (Scope.befallen b)) (Scope.befallen a),
                Scope.person = same Scope.person,
                Scope.whom = same Scope.whom,
                Scope.defending = same Scope.defending,
                Scope.much = same Scope.much,
                Scope.called = filter (\noun -> Foldable.elem noun (Scope.called b)) (Scope.called a),
                Scope.worded = filter (\w -> Foldable.elem w (Scope.worded b)) (Scope.worded a),
                Scope.joint = whichever,
                -- What left, the source or another, is known by what it became.
                Scope.departed = case (Scope.departed a, Scope.departed b) of
                  (Just x, Just y) | x /= y && antecedent == [Target.becameSlot] -> Just Target.becameSlot
                  _ -> Scope.departed s
              }
      lowered t = Text.toLower (Text.take 1 t) <> Text.drop 1 t
      -- "~ or another creature enters" says both, one verb being of each.
      likewise a b = case Text.words b of
        _ : article : _ | article == Text.pack "another" -> Text.isSuffixOf (Text.unwords (drop 2 (Text.words a))) b
        _ -> False
      also = Text.pack " and "
      -- Whom an event is of, which the second need not say again: "an opponent
      -- discards a card or mills one or more cards".
      subjects s = fmap (<> Text.pack " ") (fmap Text.pack [Reference.self, "you", "an opponent", "a player", "another player", "enchanted player"] <> Scope.host s)
      openers = [Text.pack "whenever ", Text.pack "when "]
      -- Not "~ or another creature".
      alone rest = not (Foldable.any (\w -> Text.isPrefixOf (Text.pack w) rest) ["or ", "and "])
      subjectOf s t = Maybe.listToMaybe (Maybe.mapMaybe (\who -> foldMap (\w -> fmap ((,) who) (Monad.mfilter alone (Text.stripPrefix (w <> who) t))) openers) (subjects s))
      -- Not where an event read whole takes in as many of the words: "~ blocks or
      -- becomes blocked by a creature".
      fewer :: [(Bool, (TriggerCondition.TriggerCondition, Scope.Scope, Text.Text))] -> [(TriggerCondition.TriggerCondition, Scope.Scope, Text.Text)]
      fewer found =
        let whole_ = Maybe.mapMaybe (\(short, (_, _, rest)) -> if short then Nothing else Just (Text.length rest)) found
         in Maybe.mapMaybe (\(short, r@(_, _, rest)) -> if short && Foldable.any (<= Text.length rest) whole_ then Nothing else Just r) found
      -- "You cast a black spell or a Swamp you control enters", the second event
      -- with no "whenever" of its own.
      or_ = Text.pack " or "
      opener = Text.pack "whenever "
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> Attempt.among fewer $ do
            (a, s1, t1) <- Grammar.parse g s t
            pure (False, (a, s1, t1)) <> do
              (short, told) <-
                fmap ((,) False) (Attempt.strip also t1 >>= \t2 -> Attempt.each (if Foldable.elem Target.selfSlot (Scope.antecedent s1) then named t2 else [t2]))
                  <> fmap ((,) False . (opener <>)) (Attempt.strip or_ t1)
                  <> foldMap (\(who, _) -> fmap (\t2 -> (True, opener <> who <> t2)) (Attempt.strip or_ t1)) (subjectOf s t)
              (b, s2, t3) <- Grammar.parse g s told
              Monad.guard (not (state a || state b))
              pure (short, (TriggerCondition.AnyOf (events a <> events b), joint s s1 s2, t3)),
          Grammar.render = \s c ->
            Grammar.render g s c <> do
              n <- [1 .. Foldable.length (events c) - 1]
              let (first, second) = splitAt n (events c)
                  -- The subject said once, the first opening as the second would.
                  short = do
                    (t2, s2) <- Grammar.render g s (whole second)
                    (t1, s1) <- Grammar.render g s (whole first)
                    (who, rest) <- foldMap pure (subjectOf s (lowered t2))
                    Monad.guard (Text.takeWhile (/= ' ') t1 == Text.takeWhile (/= ' ') t2 && fmap fst (subjectOf s (lowered t1)) == Just who)
                    pure (t1 <> or_ <> rest, joint s s1 s2)
              short <> do
                (t1, s1) <- Grammar.render g s (whole first)
                (t2, s2) <- Grammar.render g s (whole second)
                Monad.guard (not (likewise t1 t2))
                let apart = if Foldable.elem Target.selfSlot (Scope.antecedent s1) then unnamed (lowered t2) else [lowered t2]
                t3 <- fmap (also <>) apart <> foldMap (pure . (or_ <>)) (Text.stripPrefix opener (lowered t2))
                pure (t1 <> t3, joint s s1 s2)
        }

-- | A step of the turn of players so related to you.
stepAt :: Phase.Phase -> PlayerRelation.PlayerRelation -> TriggerCondition.TriggerCondition
stepAt phase relation = TriggerCondition.StepBegins (StepBegins.MkStepBegins phase Nothing (TurnScope.PlayersTurn (PlayerRef.Relative relation)))

-- | What opens a triggered ability, up to its instructions: the event, the
-- condition checked with it (CR 603.4), and the zones the ability triggers from
-- where that is not the battlefield alone (CR 113.6).
header :: Grammar (Maybe Condition.Condition) -> Grammar ((TriggerCondition.TriggerCondition, Maybe Condition.Condition), Set.Set Zone.Zone)
header intervening =
  let within_ (c, gate) = do
        (bare, Just turn) <- bounded c During
        g <- gate
        Just (bare, Just (Condition.All [turn, g]))
      apart (c, gate) = case gate of
        Just (Condition.All [turn, g]) | turn == Condition.Syntax.yourTurn, gateable c -> Just (c, Just g)
        _ -> Nothing
   in Grammar.choice
        [ Grammar.partial (Just . flip (,) Set.empty) (\(c, zones) -> Monad.guard (Set.null zones) *> Just c) $
            Grammar.choice
              [ Grammar.partials
                  [ (\(c, final) -> either (const Nothing) (\gate -> Monad.guard (not (moving c && Foldable.any qualifies gate)) *> Just (c, gate)) final, \(c, gate) -> Just (c, Right gate)),
                    (\(c, final) -> either (bounded c) (const Nothing) final, unbounded First),
                    (const Nothing, unbounded During),
                    (const Nothing, unbounded Fighting),
                    (const Nothing, unbounded Main),
                    (const Nothing, unbounded Theirs)
                  ]
                  ( Grammar.both (Reference.wanting (Grammar.choice [qualified, condition])) $
                      Grammar.choice
                        [ Grammar.before ", " (Grammar.embed Right (either (const Nothing) Just) (Reference.wanting intervening)),
                          Grammar.exactly " during your turn, " (Left During),
                          Grammar.exactly " during combat, " (Left Fighting),
                          Grammar.exactly " during your main phase, " (Left Main),
                          Grammar.exactly " for the first time each turn, " (Left First),
                          Grammar.exactly " for the first time during each of their turns, " (Left Theirs)
                        ]
                  ),
                Grammar.after gated ", ",
                -- "Becomes tapped during your turn, if it's the first time ...".
                Grammar.mentioning " during your turn, if " . Grammar.partial within_ apart $
                  Grammar.both (Grammar.after condition " during your turn, ") intervening
              ],
          Grammar.after exiled ", ",
          Grammar.after specializedFrom ", "
        ]

-- | Whether the event is an entering or a leaving, whose filter says what the
-- object was ('qualified').
moving :: TriggerCondition.TriggerCondition -> Bool
moving c = case c of
  TriggerCondition.Enters _ -> True
  TriggerCondition.Leaves _ -> True
  _ -> False

-- | Whether it asks if what the event befell was a token or uncast, which
-- 'qualified' says.
qualifies :: Condition.Condition -> Bool
qualifies c = case c of
  Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot q)) comparison _) | slot == Target.becameSlot -> case q of
    Quantity.WasToken -> True
    Quantity.WasCastFrom from -> comparison == Comparison.Exactly && Maybe.isNothing (CastFrom.from from)
    _ -> False
  Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> Foldable.elem (Count.filter n) [Filter.IsToken, Filter.Not Filter.IsToken] && Count.scope n == Scope.Type.OverBound BoundReading.AsBound Target.selfSlot
  _ -> False

-- | What the source or another object was as the event befell it, which card
-- data says of the object itself: "when ~ dies, if it was a creature", "whenever
-- another creature you control enters, if it wasn't cast" (CR 603.4, CR 603.10a).
qualified :: Grammar TriggerCondition.TriggerCondition
qualified =
  let uncast = Filter.Not (Filter.WasCastFrom Nothing)
      own_ f = Filter.And [Filter.IsSource, f]
      ofOwn f = case f of
        Filter.And [Filter.IsSource, g] -> Just g
        _ -> Nothing
      make (c, f) = case c of
        TriggerCondition.Enters t | EntersTrigger.permanent t == ActingPermanent.Self, f /= uncast -> Just (TriggerCondition.Enters t {EntersTrigger.permanent = ActingPermanent.Matching (own_ f)})
        TriggerCondition.Leaves t | LeavesTrigger.permanent t == LeavingPermanent.Self -> Just (TriggerCondition.Leaves t {LeavesTrigger.permanent = LeavingPermanent.Matching (own_ f)})
        TriggerCondition.Enters t | f == uncast, ActingPermanent.Matching g <- EntersTrigger.permanent t -> Just (TriggerCondition.Enters t {EntersTrigger.permanent = ActingPermanent.Matching (Noun.conjunction (Noun.conjuncts g <> [f]))})
        _ -> Nothing
      match c = case c of
        TriggerCondition.Enters t | ActingPermanent.Matching g <- EntersTrigger.permanent t -> case ofOwn g of
          Just f -> Just (TriggerCondition.Enters t {EntersTrigger.permanent = ActingPermanent.Self}, f)
          Nothing -> Monad.guard (Foldable.elem uncast (Noun.conjuncts g)) *> Just (TriggerCondition.Enters t {EntersTrigger.permanent = ActingPermanent.Matching (Noun.conjunction (List.delete uncast (Noun.conjuncts g)))}, uncast)
        TriggerCondition.Leaves t | LeavingPermanent.Matching g <- LeavesTrigger.permanent t -> fmap ((,) (TriggerCondition.Leaves t {LeavesTrigger.permanent = LeavingPermanent.Self})) (ofOwn g)
        _ -> Nothing
      wearing words_ kinds = Grammar.exactly words_ (Filter.HasAttached kinds)
      aura = Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)
      equipment = Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment)
      kind = Cost.single Noun.Permanent
      denied :: Grammar Noun.Conjunct -> Grammar Noun.Conjunct
      denied = Grammar.embed Filter.Not (\f -> case f of Filter.Not g -> Just g; _ -> Nothing)
      being =
        Grammar.choice
          [ Grammar.exactly "'s not a token" (Filter.Not Filter.IsToken),
            Scope.rarely (Grammar.exactly " isn't a token" (Filter.Not Filter.IsToken)),
            Grammar.exactly " wasn't cast" uncast,
            wearing " was enchanted" aura,
            wearing " was equipped" equipment,
            wearing " was enchanted or equipped" (Filter.Or [aura, equipment]),
            Grammar.before " was " (Grammar.admitting (const (\f -> f /= Filter.And [])) kind),
            Grammar.before " wasn't " (denied (Grammar.admitting (const (\f -> f /= Filter.And [])) kind))
          ]
   in Grammar.mentioning ", if it" (Grammar.partial make match (Grammar.both condition (Grammar.before ", if it" being)))

-- | What an event says of when it counts.
data Bound
  = During
  | Fighting
  | Main
  | First
  | -- | The first in each turn of the player it befell.
    Theirs
  deriving (Eq, Show)

-- | An event that counts only so, which card data says in the event where it has
-- a field for it, and otherwise as a condition.
bounded :: TriggerCondition.TriggerCondition -> Bound -> Maybe (TriggerCondition.TriggerCondition, Maybe Condition.Condition)
bounded c bound = case bound of
  During -> case scoped (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)) c of
    Just t -> Just (t, Nothing)
    Nothing -> Monad.guard (gateable c) *> Just (c, Just Condition.Syntax.yourTurn)
  Fighting -> case c of
    TriggerCondition.SpellCast t -> Just (TriggerCondition.SpellCast t {SpellCast.phase = Just PhaseSelector.CombatPhase}, Nothing)
    _ -> Monad.guard (gateable c) *> Just (c, Just duringCombat)
  Main -> Monad.guard (Foldable.all gateable (case c of TriggerCondition.AnyOf cs -> cs; _ -> [c])) *> Just (c, Just duringMain)
  First -> fmap (flip (,) Nothing) (counting TriggerFrequency.FirstTimeEachTurn c)
  Theirs -> fmap (flip (,) (Just theirTurn)) (counting TriggerFrequency.FirstTimeEachTurn c)

-- | The event before 'bounded' made it so, if it did.
unbounded :: Bound -> (TriggerCondition.TriggerCondition, Maybe Condition.Condition) -> Maybe (TriggerCondition.TriggerCondition, Either Bound (Maybe Condition.Condition))
unbounded bound whole@(c, gate) =
  let plain = case bound of
        During -> scoped (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) c
        Fighting -> case c of
          TriggerCondition.SpellCast t -> Just (TriggerCondition.SpellCast t {SpellCast.phase = Nothing})
          _ -> Nothing
        Main -> Nothing
        First -> counting TriggerFrequency.EveryTime c
        Theirs -> counting TriggerFrequency.EveryTime c
      before = if Maybe.isJust gate && bound /= Theirs then Just c else plain
   in fmap (\b -> (b, Left bound)) (Monad.mfilter ((== Just whole) . flip bounded bound) before)

-- | Whether a condition may be asked of when an event happened, which one event
-- in particular has.
gateable :: TriggerCondition.TriggerCondition -> Bool
gateable c = case c of
  TriggerCondition.StepBegins _ -> False
  TriggerCondition.AnyOf _ -> False
  TriggerCondition.StateIs _ -> False
  -- 'casting' says it.
  TriggerCondition.SpellCast _ -> False
  _ -> True

theirTurn :: Condition.Condition
theirTurn = Condition.Compares (Compares.MkCompares (Quantity.IsActivePlayer (PlayerRef.InSlot Trigger.thatPlayer)) Comparison.Exactly (Quantity.Literal 1))

duringCombat :: Condition.Condition
duringCombat = Condition.During (DuringPhase.MkDuringPhase PhaseSelector.CombatPhase (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))

-- | "During your main phase", either of them (CR 505.1).
duringMain :: Condition.Condition
duringMain = Condition.Any (fmap (\p -> Condition.During (DuringPhase.MkDuringPhase (PhaseSelector.Step p) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)))) [Phase.PrecombatMain, Phase.PostcombatMain])

-- | An event's turns, where it has a field for them.
scoped :: TurnScope.TurnScope -> TriggerCondition.TriggerCondition -> Maybe TriggerCondition.TriggerCondition
scoped turns c = case c of
  TriggerCondition.LeavesZone t -> Just (TriggerCondition.LeavesZone t {LeavesZoneTrigger.scope = turns})
  TriggerCondition.PutIntoZone t -> Just (TriggerCondition.PutIntoZone t {PutIntoZoneTrigger.scope = turns})
  TriggerCondition.CountersChange t -> Just (TriggerCondition.CountersChange t {CounterTrigger.scope = turns})
  TriggerCondition.LifeChanges t -> Just (TriggerCondition.LifeChanges t {LifeTrigger.scope = turns})
  TriggerCondition.PlayerIsDealtDamage t -> Just (TriggerCondition.PlayerIsDealtDamage t {PlayerIsDealtDamage.scope = turns})
  _ -> Nothing

-- | How often an event counts, where it has a field for it.
counting :: TriggerFrequency.TriggerFrequency -> TriggerCondition.TriggerCondition -> Maybe TriggerCondition.TriggerCondition
counting frequency c = case c of
  TriggerCondition.DealsDamage t -> Just (TriggerCondition.DealsDamage t {DamageTrigger.frequency = frequency})
  TriggerCondition.IsDealtDamage t -> Just (TriggerCondition.IsDealtDamage t {PermanentIsDealtDamage.frequency = frequency})
  TriggerCondition.PutIntoZone t -> Just (TriggerCondition.PutIntoZone t {PutIntoZoneTrigger.frequency = frequency})
  TriggerCondition.Discards t -> Just (TriggerCondition.Discards t {DiscardTrigger.frequency = frequency})
  TriggerCondition.PlayerActs t -> Just (TriggerCondition.PlayerActs t {PlayerActsTrigger.frequency = frequency})
  TriggerCondition.LifeChanges t -> Just (TriggerCondition.LifeChanges t {LifeTrigger.frequency = frequency})
  _ -> Nothing

-- | An event of which part is a condition to card data.
gated :: Grammar (TriggerCondition.TriggerCondition, Maybe Condition.Condition)
gated =
  let compares q n = Condition.Compares (Compares.MkCompares q Comparison.AtLeast (Quantity.Literal n))
      attacks = TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue)
      -- CR 508.1: the source is one of those declared.
      banded n =
        Befalling.attacking . Befalling.about [Target.selfSlot] $
          Grammar.exactly
            (Reference.self <> " and at least " <> Text.unpack (Prose.cardinal n) <> " other creature" <> (if n == 1 then "" else "s") <> " attack")
            (attacks, Just (compares Quantity.AttackersDeclaredThisCombat (n + 1)))
      entered literal gate = Befalling.about [Target.selfSlot] (Grammar.exactly (Reference.self <> " enters " <> literal) (enters, Just gate))
      from relation = compares (Quantity.EnteredFrom (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative relation))) 1
      declaring = Condition.During (DuringPhase.MkDuringPhase (PhaseSelector.Step (Phase.Combat CombatStep.DeclareAttackers)) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))
      -- CR 608.2i: the source, which may have left, dealt the damage.
      damaged = compares (Quantity.Count (Count.MkCount (Scope.Type.OverBound BoundReading.AsBound Target.selfSlot) (Filter.DealtDamageTo (DealtDamageTo.MkDealtDamageTo {DealtDamageTo.party = DamagedParty.InSlot Trigger.departedPermanent, DealtDamageTo.kind = Nothing, DealtDamageTo.window = Lookback.ThisTurn, DealtDamageTo.dealer = Actor.Candidate})) Aggregation.Members)) 1
      dying =
        Befalling.departing Trigger.departedPermanent . Befalling.describing [Target.becameSlot] $
          Grammar.after (Cost.articled Noun.Permanent) (" dealt damage by " <> Reference.self <> " this turn dies")
      died = TriggerCondition.Leaves . LeavesTrigger.dies . LeavingPermanent.Matching
      -- CR 508.1: what the source is attached to and any other.
      escorted =
        let attacker = TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.creature = Filter.HasAttached Filter.IsSource})
            both_ = (attacker, Just (compares Quantity.AttackersDeclaredThisCombat 2))
         in Befalling.attacking . Befalling.about [Trigger.attackingCreature] $
              Grammar.partial (const (Just both_)) (\x -> Monad.guard (x == both_) *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)) (Grammar.after Reference.host " and at least one other creature attack")
      -- CR 508.3d: so many attack, and no more were declared.
      numbered n =
        ( Befalling.attackersOf PlayerRelation.You Batching.EachOccurrence n (Filter.HasCardType CardType.Creature),
          Just (Condition.Compares (Compares.MkCompares (Quantity.Count (Record.inHistory (EventShape.AttackerDeclared AttackWindow.ThisCombat) (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)))) Comparison.Exactly (Quantity.Literal n)))
        )
      exactly_ =
        Befalling.massing $
          Grammar.embed
            numbered
            (\(c, _) -> case c of TriggerCondition.Attacks (AttackTrigger.Declaration t) -> fmap (toInteger . AttackCount.floor) (DeclarationTrigger.attackers t); _ -> Nothing)
            (Grammar.before "you attack with exactly " (Grammar.after Number.several " creatures"))
      -- "A creature enters from your graveyard", of what entered (CR 603.6a).
      exhumed_ (literal, relation) =
        let whence = compares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Target.becameSlot (Quantity.EnteredFrom (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative relation))))) 1
            any_ = Filter.Or [Filter.IsSource, Filter.And []]
            arriving f = (TriggerCondition.Enters (EntersTrigger.matching (if f == any_ then Filter.And [] else f)), Just whence)
         in Grammar.partial
              (Just . arriving)
              (\(c, gate) -> case c of TriggerCondition.Enters t | ActingPermanent.Matching f <- EntersTrigger.permanent t, arriving f == (c, gate) -> Just (if f == Filter.And [] then any_ else f); _ -> Nothing)
              (Befalling.describing [Target.becameSlot] (Grammar.after (Grammar.choice [Cost.articled Noun.Permanent, Befalling.included]) (" enters from " <> literal)))
      -- The source's own (CR 603.6a), and what "if" asks of it besides.
      fromHand = compares (Quantity.EnteredFrom (InZone.MkInZone Zone.Hand (PlayerRef.Relative PlayerRelation.You))) 1
      assailant = compares (Quantity.Count (Count.MkCount (Scope.Type.OverBound BoundReading.AsBound Target.selfSlot) (Filter.IsAttacking Nothing) Aggregation.Members)) 1
   in Grammar.choice
        [ Befalling.opening "Whenever " "When " (Grammar.choice (fmap banded [1 .. 4])),
          Befalling.opening "Whenever " "When " (Grammar.embed (\f -> (died f, Just damaged)) (\(c, _) -> case c of TriggerCondition.Leaves t | LeavingPermanent.Matching f <- LeavesTrigger.permanent t -> Just f; _ -> Nothing) dying),
          Befalling.opening "Whenever " "When " (Grammar.choice (escorted : exactly_ : fmap exhumed_ [("your graveyard", PlayerRelation.You), ("a graveyard", PlayerRelation.AnyPlayer)])),
          Befalling.opening "When " "Whenever " (Grammar.choice [entered "from your hand" fromHand, entered "from your hand, if it's attacking" (Condition.All [fromHand, assailant]), entered "during the declare attackers step" declaring, entered "from a graveyard" (from PlayerRelation.AnyPlayer), entered "from your graveyard" (from PlayerRelation.You)])
        ]

-- | An event of which something is asked as it happens and not again.
whilst :: Grammar (TriggerCondition.TriggerCondition, Maybe Condition.Condition)
whilst = Grammar.choice [holding, Grammar.after momentary ", "]

-- | An event whose own words ask it, and which may no longer be so as the ability
-- resolves: "the fourth spell of a turn is cast".
momentary :: Grammar (TriggerCondition.TriggerCondition, Maybe Condition.Condition)
momentary =
  let nthOfTurn (n, f) =
        ( TriggerCondition.SpellCast (SpellCast.matching f),
          Just (Condition.Compares (Compares.MkCompares (Quantity.Count (Record.inHistory (EventShape.SpellCast CastWindow.ThisTurn) f)) Comparison.Exactly (Quantity.Literal n)))
        )
      found (c, gate) = case (c, gate) of
        (TriggerCondition.SpellCast t, Just (Condition.Compares (Compares.MkCompares _ _ (Quantity.Literal n)))) | ActingPermanent.Matching f <- SpellCast.spell t -> Just (n, f)
        _ -> Nothing
      cast =
        Befalling.noting (\s -> s {Scope.called = [Text.pack "spell"]}) . Befalling.about [Trigger.castSpell] . Grammar.embed nthOfTurn found $
          Grammar.before "the " (Grammar.both (Grammar.after (Grammar.partial (Just . toInteger) (Just . Integer.toNaturalSaturating) nth) " ") (Grammar.after (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Singular)) " of a turn is cast"))
      struck = Befalling.deals ActingPermanent.Self (Just DamageKind.Combat) (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer)))
      -- CR 510.2: how many lands each has as the damage is dealt.
      landed = Condition.Compares (Compares.MkCompares (Quantity.Count (Count.MkCount (Scope.Type.OverPlayers (PlayerRef.InSlot Trigger.thatPlayer)) (Filter.Controls (ControlMargin.MoreThanYou 1) (Filter.HasCardType CardType.Land)) Aggregation.Members)) Comparison.AtLeast (Quantity.Literal 1))
      -- "An opponent casts a creature spell with the same name as a card in their
      -- graveyard".
      namesake f =
        let shares = Filter.Shares Trait.Name (Anchor.Bound Nothing Trigger.castSpell)
            graveyard = Count.MkCount (Scope.Type.InZone (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.And [Filter.HeldByBound Holder.Owner Trigger.thatPlayer, shares]) Aggregation.Members
         in (TriggerCondition.SpellCast (SpellCast.matching (Noun.conjunction (Noun.conjuncts f <> [theirs]))), Just (Condition.Compares (Compares.MkCompares (Quantity.Count graveyard) Comparison.AtLeast (Quantity.Literal 1))))
      theirs = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)
      echoed =
        Befalling.befalling . Befalling.noting (\s -> s {Scope.called = [Text.pack "spell"]}) . Befalling.about [Trigger.castSpell] $
          Grammar.embed
            namesake
            (\(c, _) -> case c of TriggerCondition.SpellCast t | ActingPermanent.Matching f <- SpellCast.spell t -> Just (Noun.conjunction (List.delete theirs (Noun.conjuncts f))); _ -> Nothing)
            (Grammar.before "an opponent casts " (Grammar.after (Cost.articled Noun.Spell) " with the same name as a card in their graveyard"))
   in Grammar.choice
        [ Befalling.opening "Whenever " "When " cast,
          Befalling.opening "Whenever " "When " echoed,
          Befalling.opening "Whenever " "When " (Befalling.befalling (Befalling.about [Target.selfSlot] (Grammar.exactly (Reference.self <> " deals combat damage to a player who controls more lands than you") (struck, Just landed))))
        ]

-- | An event with "while" and a condition after it, which is asked as the event
-- happens and not again (CR 603.4), and which card data says in the event where
-- it has a field for it.
holding :: Grammar (TriggerCondition.TriggerCondition, Maybe Condition.Condition)
holding =
  let build (c, gate) = case c of
        TriggerCondition.SpellCast t -> (TriggerCondition.SpellCast t {SpellCast.while = Just gate}, Nothing)
        TriggerCondition.PermanentsDealDamageToPlayer t -> (TriggerCondition.PermanentsDealDamageToPlayer t {PermanentsDealDamageToPlayer.while = Just gate}, Nothing)
        TriggerCondition.BecomesTapState t -> (TriggerCondition.BecomesTapState t {BecomesTapState.while = Just gate}, Nothing)
        _ -> (c, Just gate)
      find (c, gate) = case c of
        TriggerCondition.SpellCast t -> fmap ((,) (TriggerCondition.SpellCast t {SpellCast.while = Nothing})) (SpellCast.while t)
        TriggerCondition.PermanentsDealDamageToPlayer t -> fmap ((,) (TriggerCondition.PermanentsDealDamageToPlayer t {PermanentsDealDamageToPlayer.while = Nothing})) (PermanentsDealDamageToPlayer.while t)
        TriggerCondition.BecomesTapState t -> fmap ((,) (TriggerCondition.BecomesTapState t {BecomesTapState.while = Nothing})) (BecomesTapState.while t)
        _ -> fmap ((,) c) gate
      -- 'attacking' and 'acting' say it of an attack.
      sound :: TriggerCondition.TriggerCondition -> Bool
      sound c = case c of
        TriggerCondition.Attacks _ -> False
        -- "You cycle ~ or cycle another card while ~ is on the battlefield" says it
        -- of the last alone.
        TriggerCondition.Discards t -> DiscardTrigger.subject t /= DiscardSubject.Self
        TriggerCondition.AnyOf cs -> Foldable.all sound cs
        _ -> True
   in Grammar.mentioning " while " . Grammar.embed build find . Grammar.admitting (const (sound . fst)) $
        Grammar.both condition (Grammar.before " while " (Grammar.after Condition.Syntax.condition ", "))

-- | An event of a permanent, watched for from a graveyard (CR 113.6b).
interred :: Grammar TriggerCondition.TriggerCondition
interred = Grammar.after condition (" while " <> Reference.self <> " is in your graveyard, ")

-- | An event of a card in exile: "a time counter is removed from ~ while it's
-- exiled" (CR 702.62a).
exiled :: Grammar ((TriggerCondition.TriggerCondition, Maybe Condition.Condition), Set.Set Zone.Zone)
exiled =
  let removed grouping threshold =
        TriggerCondition.CountersChange
          CounterTrigger.MkCounterTrigger
            { CounterTrigger.kind = Right (WhichCounters.OfKind CounterKind.Time),
              CounterTrigger.motion = CounterMotion.Removed Nothing,
              CounterTrigger.holder = CounterHolder.Self,
              CounterTrigger.threshold = threshold,
              CounterTrigger.grouping = grouping,
              CounterTrigger.frequency = TriggerFrequency.EveryTime,
              CounterTrigger.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)
            }
      yours = case removed CounterGrouping.EachCounter Nothing of
        TriggerCondition.CountersChange t -> TriggerCondition.CountersChange t {CounterTrigger.motion = CounterMotion.Removed (Just PlayerRelation.You)}
        c -> c
      leaving literal c = Befalling.about [Target.selfSlot] (Grammar.exactly (literal <> " time counter is removed from " <> Reference.self <> " while it's exiled") ((c, Nothing), Set.singleton Zone.Exile))
   in Grammar.choice
        [ Befalling.opening "Whenever " "When " (leaving "a" (removed CounterGrouping.EachCounter Nothing)),
          Befalling.opening "Whenever " "When " (Befalling.about [Target.selfSlot] (Grammar.exactly ("you remove a time counter from " <> Reference.self <> " while it's exiled") ((yours, Nothing), Set.singleton Zone.Exile))),
          Befalling.opening "When " "Whenever " (leaving "the last" (removed CounterGrouping.EachPermanent (Just 0)))
        ]

-- | Karlach's specializing by where she is as she does: "from your graveyard",
-- "from any zone". The zone is where the ability functions (CR 113.6b), her
-- specializing moving nothing.
specializedFrom :: Grammar ((TriggerCondition.TriggerCondition, Maybe Condition.Condition), Set.Set Zone.Zone)
specializedFrom =
  let specializes = TriggerCondition.PermanentActs (performing PermanentAction.Specialize ActingPermanent.Self)
      from said zones = Befalling.about [Target.selfSlot] (Grammar.exactly (Reference.self <> " specializes from " <> said) ((specializes, Nothing), Set.fromList zones))
   in Befalling.opening "When " "Whenever " (Grammar.choice [from "your graveyard" [Zone.Graveyard], from "any zone" [Zone.Battlefield, Zone.Graveyard]])

-- | "You control no Islands", "your opponents control no creatures": a state (CR
-- 603.8).
lacking :: Grammar TriggerCondition.TriggerCondition
lacking =
  let theirs = Filter.HeldBy Holder.Controller . ControllerRelation.Related
      none relation f = TriggerCondition.StateIs (StateTrigger.ofSelf (Condition.Compares (Compares.MkCompares (Quantity.Count Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)), Count.filter = Noun.conjunction (Noun.conjuncts f <> [theirs relation]), Count.aggregation = Aggregation.Members}) Comparison.Exactly (Quantity.Literal 0))))
      match relation c = case c of
        TriggerCondition.StateIs t | Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) <- StateTrigger.condition t -> Just (Noun.conjunction (List.delete (theirs relation) (Noun.conjuncts (Count.filter n))))
        _ -> Nothing
      of_ literal relation = Grammar.embed (none relation) (match relation) (Grammar.before literal (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)))
   in Grammar.choice [of_ "you control no " PlayerRelation.You, of_ "your opponents control no " PlayerRelation.Opponent]

-- | "~ has no ice counters on it", "there are five or more plot counters on ~":
-- a state (CR 603.8).
filled :: Grammar TriggerCondition.TriggerCondition
filled =
  let ofSource c = case c of
        Condition.Compares (Compares.MkCompares (Quantity.ObjectCounters _) _ _) -> True
        Condition.Compares (Compares.MkCompares Quantity.ObjectCountersOfAnyKind _ _) -> True
        _ -> False
   in Grammar.embed
        (TriggerCondition.StateIs . StateTrigger.ofSelf)
        (\c -> case c of TriggerCondition.StateIs t | c == TriggerCondition.StateIs (StateTrigger.ofSelf (StateTrigger.condition t)) -> Just (StateTrigger.condition t); _ -> Nothing)
        (Reference.noting (\_ s -> s {Scope.antecedent = [Target.selfSlot], Scope.plural = False}) (Grammar.admitting (const ofSource) (Condition.Syntax.bearing True)))

-- | "You control a Dwarf", "you have 10 or less life", "no creatures are on the
-- battlefield": another state (CR 603.8).
standing :: Grammar TriggerCondition.TriggerCondition
standing =
  let everywhere = Scope.Type.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))
      yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      theirs = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)
      lasting c = case c of
        Condition.Compares (Compares.MkCompares (Quantity.Count n) Comparison.AtLeast (Quantity.Literal _)) -> case Count.scope n of
          Scope.Type.OverPlayers _ -> True
          whence -> whence == everywhere && Foldable.any (\f -> Foldable.elem f [yours, theirs, Filter.IsSource]) (Noun.conjuncts (Count.filter n))
        Condition.Compares (Compares.MkCompares (Quantity.LifeTotal _) _ (Quantity.Literal _)) -> True
        _ -> False
      none f = Condition.Compares (Compares.MkCompares (Quantity.Count (Count.MkCount everywhere f Aggregation.Members)) Comparison.Exactly (Quantity.Literal 0))
      absent =
        Grammar.embed
          none
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | c == none (Count.filter n) -> Just (Count.filter n); _ -> Nothing)
          ( Grammar.choice
              [ Grammar.before "no " (Grammar.after plural " are on the battlefield"),
                Scope.rarely (Grammar.before "there are no " (Grammar.after plural " on the battlefield")),
                Grammar.partial
                  (\f -> Just (Noun.conjunction (Noun.conjuncts f <> alone)))
                  (\f -> let fs = Noun.conjuncts f in Monad.guard (Foldable.all (\g -> Foldable.elem g fs) alone) *> Just (Noun.conjunction (fs List.\\ alone)))
                  (Grammar.before "you control no other " plural)
              ]
          )
      alone = [yours, Filter.Not Filter.IsSource]
      aloft = Befalling.about [Target.selfSlot] (Grammar.exactly (Reference.self <> " has flying") (Condition.Compares (Compares.MkCompares (Quantity.Count (Count.MkCount everywhere (Filter.And [Filter.IsSource, Filter.HasKeyword Keyword.Flying]) Aggregation.Members)) Comparison.AtLeast (Quantity.Literal 1))))
      plural = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
   in Grammar.embed
        (TriggerCondition.StateIs . StateTrigger.ofSelf)
        (\c -> case c of TriggerCondition.StateIs t | c == TriggerCondition.StateIs (StateTrigger.ofSelf (StateTrigger.condition t)) -> Just (StateTrigger.condition t); _ -> Nothing)
        (Grammar.choice [Grammar.admitting (const lasting) Condition.Syntax.condition, absent, aloft])

-- | "A creature has four or more fuse counters on it": a state of any such
-- permanent (CR 603.8).
overfull :: Grammar TriggerCondition.TriggerCondition
overfull =
  let kinds = Grammar.embed Quantity.ObjectCounters (\q -> case q of Quantity.ObjectCounters k -> Just k; _ -> Nothing) CounterWord.counterKind
      make (f, ((comparison, n), q)) = TriggerCondition.StateIs (StateTrigger.MkStateTrigger (ActingPermanent.Matching f) (Condition.Compares (Compares.MkCompares q comparison (Quantity.Literal n))))
      match c = case c of
        TriggerCondition.StateIs (StateTrigger.MkStateTrigger (ActingPermanent.Matching f) (Condition.Compares (Compares.MkCompares q comparison (Quantity.Literal n)))) -> Just (f, ((comparison, n), q))
        _ -> Nothing
   in Grammar.embed make match (Grammar.both (Befalling.describing [Target.becameSlot] (Cost.articled Noun.Permanent)) (Grammar.before " has " (Grammar.after (Grammar.both (Grammar.after CounterWord.quantifier " ") (Grammar.after kinds " counters")) " on it")))

-- | The opening of a permanent's own ability.
speaking :: Grammar a -> Grammar a
speaking g =
  let opened s = s {Scope.permanent = True}
   in g {Grammar.parse = Grammar.parse g . opened, Grammar.render = Grammar.render g . opened}

-- | An event that can befall the source once: entering, leaving, being cast.
once :: Grammar TriggerCondition.TriggerCondition
once =
  let left verb = Befalling.departing Target.selfSlot . Befalling.about [Target.becameSlot, Target.selfSlot] . Grammar.exactly (Reference.self <> " " <> verb) . TriggerCondition.Leaves
      dying = LeavesTrigger.dies LeavingPermanent.Self
      -- Cast by the player whose zone it was cast from.
      ownPile = Comparing.least 1 (Quantity.Count (Syntax.Count.members Zone.Stack Syntax.Count.anyone (Filter.And [Filter.IsSource, Filter.ControllerIs Holder.CastFromPile])))
      -- The source is a card in your graveyard by then.
      lying = Befalling.noting (\s -> s {Scope.interred = Just (Target.selfSlot, True)})
      turnedUp verb rest = Grammar.exactly ("you " <> verb <> Reference.self <> rest) (TriggerCondition.TurnedUpOffDeck ActingPermanent.Self)
      -- Any permanent "dies" (CR 700.4), but of a source's own death Oracle
      -- text says so only for a creature or a Vehicle.
      said wanted g = g {Grammar.render = \s a -> Monad.guard (Foldable.any (\f -> Set.member f (Scope.kinds s)) [Filter.HasCardType CardType.Creature, Filter.HasSubtype (Subtype.Listed ListedSubtype.Vehicle)] == wanted) *> Grammar.render g s a}
   in Grammar.choice
        [ Befalling.own "enters" enters,
          -- What an Aura enters attached to is one anyway (CR 303.4g).
          Grammar.admitting (\scope _ -> Set.member (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)) (Scope.kinds scope)) (Befalling.about [Target.hostSlot] (Befalling.own "enters attached to a creature" enters)),
          Scope.rarely (Befalling.own "enter" enters),
          said True (left "dies" dying),
          said False (left "is put into a graveyard from the battlefield" dying),
          left "leaves the battlefield" LeavesTrigger.defaultValue,
          -- CR 701.37c.
          Befalling.noting (\s -> s {Scope.variable = Just (Quantity.DesignationValue Designation.Monstrous)}) $ Befalling.own "becomes monstrous" (TriggerCondition.PermanentBecomesDesignated (PermanentBecomesDesignated.MkPermanentBecomesDesignated Designation.Monstrous Filter.IsSource)),
          -- CR 717.2b.
          Befalling.about [Target.selfSlot] $ Grammar.embed (TriggerCondition.SelfBecomesClassLevel . ClassLevel.MkClassLevel . Integer.toNaturalSaturating) (\c -> case c of TriggerCondition.SelfBecomesClassLevel n -> Just (toInteger (ClassLevel.unwrap n)); _ -> Nothing) (Grammar.before (Reference.self <> " becomes level ") Grammar.digits),
          Befalling.own "is turned face up" (TriggerCondition.TurnedFaceUp TurnedFaceUpTrigger.defaultValue),
          -- CR 701.27f.
          Befalling.own ("transforms into " <> Reference.self) transforms,
          Befalling.own ("enters or transforms into " <> Reference.self) (TriggerCondition.AnyOf [enters, transforms]),
          unlocking,
          Befalling.own "enters untapped" (TriggerCondition.Enters (EntersTrigger.matching (Filter.And [Filter.IsSource, Filter.Not Filter.IsTapped]))),
          Befalling.own "becomes plotted" TriggerCondition.SelfBecomesPlotted,
          Befalling.own "is put into a graveyard from anywhere" (TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Graveyard)),
          -- An owner's graveyard is the only one it goes to (CR 400.3).
          Scope.rarely . lying $ Befalling.own "is put into your graveyard from anywhere" (TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Graveyard)),
          lying $ Befalling.own "is put into your graveyard from your library" (TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Graveyard) {PutIntoZoneTrigger.from = Set.singleton Zone.Library}),
          -- Whichever it was, a card in a graveyard by then.
          Befalling.own "dies or is put into your graveyard from your hand or library" (TriggerCondition.AnyOf [TriggerCondition.Leaves dying, TriggerCondition.PutIntoZone (PutIntoZoneTrigger.self Zone.Graveyard) {PutIntoZoneTrigger.from = Set.fromList [Zone.Hand, Zone.Library]}]),
          Befalling.departing Target.selfSlot $ Befalling.about [Target.becameSlot, Target.selfSlot] (Grammar.exactly ("you sacrifice " <> Reference.self) (TriggerCondition.PermanentSacrificed (Befalling.sacrificing PlayerRelation.You Filter.IsSource))),
          Befalling.about [Target.selfSlot] (Grammar.exactly ("you lose control of " <> Reference.self) (TriggerCondition.ControlChanges (ControlTrigger.MkControlTrigger ControlDirection.Loses ControlSubject.Self))),
          lying $ Befalling.about [Target.selfSlot] (Grammar.exactly ("you discard " <> Reference.self) (Befalling.discarding DiscardSubject.Self)),
          lying $ Befalling.about [Target.selfSlot] (Grammar.exactly ("a spell or ability an opponent controls causes you to discard " <> Reference.self) (TriggerCondition.CausedBy (CausedBy.MkCausedBy {CausedBy.controller = PlayerRelation.Opponent, CausedBy.toController = False, CausedBy.sourceKeyword = Nothing, CausedBy.sourceKind = Nothing, CausedBy.sourceFilter = Nothing, CausedBy.condition = Befalling.discarding DiscardSubject.Self}))),
          -- CR 702.55b.
          Grammar.exactly ("the creature " <> Reference.self <> " haunts dies") (TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Haunted)),
          Grammar.exactly (Reference.self <> " enters or the creature it haunts dies") (TriggerCondition.AnyOf [enters, TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Haunted)]),
          Befalling.about [Target.selfSlot] $ Grammar.exactly ("you cycle " <> Reference.self) (TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self DiscardWay.Cycled Batching.EachOccurrence TriggerFrequency.EveryTime)),
          Befalling.about [Target.selfSlot] $ Grammar.exactly ("you cast " <> Reference.self) (TriggerCondition.SpellCast SpellCast.self),
          Befalling.about [Target.selfSlot] $ Grammar.exactly ("you cast " <> Reference.self <> " from your graveyard") (TriggerCondition.SpellCast SpellCast.self {SpellCast.zone = Just Zone.Graveyard, SpellCast.while = Just ownPile}),
          -- CR 904.9, CR 701.31d, CR 312.5.
          turnedUp "set " " in motion",
          turnedUp "planeswalk to " "",
          turnedUp "encounter " "",
          Grammar.exactly "you planeswalk here" (TriggerCondition.TurnedUpOffDeck ActingPermanent.Self),
          Grammar.exactly "you planeswalk to this plane" (TriggerCondition.TurnedUpOffDeck ActingPermanent.Self),
          Grammar.exactly "you encounter this phenomenon" (TriggerCondition.TurnedUpOffDeck ActingPermanent.Self),
          Grammar.exactly ("you planeswalk away from " <> Reference.self) TriggerCondition.SelfPlaneswalkedAwayFrom,
          Grammar.exactly "you planeswalk away from here" TriggerCondition.SelfPlaneswalkedAwayFrom
        ]

-- | "You unlock this door": the half whose text this is (CR 709.5h).
unlocking :: Grammar TriggerCondition.TriggerCondition
unlocking =
  let door s = TriggerCondition.SelfHalfUnlocked (CardName.MkCardName (Scope.title s))
      g = Grammar.word "you unlock this door"
   in Befalling.about [Target.selfSlot] $
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens g,
            Grammar.parse = \s t -> fmap (\((), after, rest) -> (door s, after, rest)) (Grammar.parse g s t),
            Grammar.render = \s c -> Monad.guard (c == door s) *> Grammar.render g s ()
          }

transforms :: TriggerCondition.TriggerCondition
transforms = TriggerCondition.Transforms TransformTrigger.defaultValue {TransformTrigger.intoItself = True}

enters :: TriggerCondition.TriggerCondition
enters = TriggerCondition.Enters EntersTrigger.defaultValue

-- | An event that can recur.
recurring :: Grammar TriggerCondition.TriggerCondition
recurring =
  let attacks = TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue)
      blocking role = TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger role Filter.IsSource BlockCount.Once PairwiseFrame.Source Batching.EachOccurrence Nothing)
      fighting role f = TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger role Filter.IsSource (BlockCount.EachCreature f) PairwiseFrame.Source Batching.EachOccurrence Nothing)
      fought c = case c of
        TriggerCondition.Blocks t | BlockCount.EachCreature f <- BlockTrigger.count t -> Just f
        _ -> Nothing
      -- "That creature" is the other one, and "it" is taken for the source.
      against role other verb =
        Befalling.noting (\s -> s {Scope.antecedent = [Target.selfSlot], Scope.joint = [other]}) $
          Grammar.embed (fighting role) fought (Grammar.before (Reference.self <> verb) (Cost.articled Noun.Permanent))
      thronged role f = TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger role Filter.IsSource (BlockCount.AtLeast 1 f) PairwiseFrame.Source Batching.EachOccurrence Nothing)
      thronging c = case c of
        TriggerCondition.Blocks t | BlockCount.AtLeast 1 f <- BlockTrigger.count t -> Just f
        _ -> Nothing
      throng = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
      massed_ role verb = Grammar.embed (thronged role) thronging (Grammar.before (Reference.self <> verb) throng)
      life direction who = TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger direction who (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.EachOccurrence TriggerFrequency.EveryTime Nothing Nothing Nothing)
      -- Of one that entered, whoever controls it now (CR 603.2).
      under = Befalling.noting (\s -> if Maybe.isJust (Scope.whom s) then s {Scope.whom = Nothing, Scope.person = Just Trigger.thatPlayer} else s)
      -- The same as two events, the source's own and any other's.
      apart verb event make match =
        Reference.laxly . Befalling.about [Target.becameSlot] $
          Grammar.embed
            (\f -> TriggerCondition.AnyOf [event, make (Noun.conjunction (Filter.Not Filter.IsSource : Noun.conjuncts f))])
            ( \c -> case c of
                TriggerCondition.AnyOf [_, t] -> fmap (Noun.conjunction . List.delete (Filter.Not Filter.IsSource) . Noun.conjuncts) (match t)
                _ -> Nothing
            )
            (Grammar.after Befalling.another (" " <> verb))
      entering = (TriggerCondition.Enters . EntersTrigger.matching, \c -> case c of TriggerCondition.Enters t | ActingPermanent.Matching f <- EntersTrigger.permanent t -> Just f; _ -> Nothing)
      -- A "face-down" permanent is face up once the event is looked at.
      turning = (TriggerCondition.TurnedFaceUp . TurnedFaceUpTrigger.matching . Noun.conjunction . List.delete Filter.IsFaceDown . Noun.conjuncts, \c -> case c of TriggerCondition.TurnedFaceUp t | ActingPermanent.Matching f <- TurnedFaceUpTrigger.permanent t, t == TurnedFaceUpTrigger.matching f -> Just f; _ -> Nothing)
      dying = (TriggerCondition.Leaves . LeavesTrigger.dies . Befalling.leaver, \c -> case c of TriggerCondition.Leaves t -> left (LeavesTrigger.permanent t); _ -> Nothing)
      left p = case p of
        LeavingPermanent.Matching f -> Just f
        LeavingPermanent.Bound slot -> Just (Filter.IsBound slot)
        _ -> Nothing
      leaving = (\f -> TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = Befalling.leaver f}, snd dying)
      -- "That creature" is then what the source is attached to, named last.
      harmed = Reference.noting $ \c s -> case snd dying c of
        Just f | Foldable.elem (Past.damaged Nothing (Just Filter.IsHostOfSource) False) (Noun.conjuncts f) -> s {Scope.antecedent = Target.hostSlot : Scope.antecedent s, Scope.befallen = [Target.hostSlot]}
        _ -> s
      -- CR 702.171b.
      saddled = TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.creature = Filter.And [Filter.IsSource, Filter.HasDesignation Designation.Saddled]})
   in Grammar.choice
        [ Befalling.attacking (Befalling.own "attacks" attacks),
          Befalling.attacking (Befalling.own "attacks while saddled" saddled),
          Befalling.attacking (Befalling.own "enters and whenever it attacks while saddled" (TriggerCondition.AnyOf [enters, saddled])),
          Befalling.attacking (Befalling.own "attacks and isn't blocked" (TriggerCondition.Attacks (AttackTrigger.Unblocked UnblockedTrigger.defaultValue))),
          Befalling.attacking . Befalling.about [Trigger.attackingCreature] $
            Grammar.embed
              (\f -> TriggerCondition.Attacks (AttackTrigger.Unblocked UnblockedTrigger.defaultValue {UnblockedTrigger.creature = f}))
              (\c -> case c of TriggerCondition.Attacks (AttackTrigger.Unblocked t) -> Just (UnblockedTrigger.creature t); _ -> Nothing)
              (Grammar.after (Cost.articled Noun.Permanent) " attacks and isn't blocked"),
          against BlockRole.Blocker Trigger.thatAttacker " blocks ",
          against BlockRole.Attacker Trigger.thatBlocker " becomes blocked by ",
          Befalling.noting (\s -> s {Scope.antecedent = [Target.selfSlot], Scope.joint = [Trigger.thatAttacker, Trigger.thatBlocker]}) $
            Grammar.embed
              (\f -> TriggerCondition.AnyOf [fighting BlockRole.Blocker f, fighting BlockRole.Attacker f])
              (\c -> case c of TriggerCondition.AnyOf [a, _] -> fought a; _ -> Nothing)
              (Grammar.before (Reference.self <> " blocks or becomes blocked by ") (Cost.articled Noun.Permanent)),
          -- Once however many there are (CR 509.3e).
          Befalling.about [Target.selfSlot] $
            Grammar.choice
              [ massed_ BlockRole.Blocker " blocks one or more ",
                massed_ BlockRole.Attacker " becomes blocked by one or more ",
                Grammar.embed
                  (\f -> TriggerCondition.AnyOf [thronged BlockRole.Blocker f, thronged BlockRole.Attacker f])
                  (\c -> case c of TriggerCondition.AnyOf [a, _] -> thronging a; _ -> Nothing)
                  (Grammar.before (Reference.self <> " blocks or becomes blocked by one or more ") throng)
              ],
          Befalling.attacking (Befalling.own "blocks or becomes blocked" (TriggerCondition.AnyOf [blocking BlockRole.Blocker, blocking BlockRole.Attacker])),
          Grammar.exactly "chaos ensues" TriggerCondition.ChaosEnsues,
          -- CR 705.2.
          Grammar.exactly "you win a coin flip" (TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger PlayerRelation.You FlipOutcome.Won)),
          Grammar.exactly "you lose a coin flip" (TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger PlayerRelation.You FlipOutcome.Lost)),
          Grammar.exactly "a player wins a coin flip" (TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger PlayerRelation.AnyPlayer FlipOutcome.Won)),
          -- The Unstable FAQ.
          Befalling.about [Target.selfSlot] (Grammar.exactly ("you crank " <> Reference.self) (TriggerCondition.PermanentActs (performing PermanentAction.Crank ActingPermanent.Self))),
          -- CR 706.1, "the result" being the total of them.
          Befalling.noting (\s -> s {Scope.chance = Just (Scope.Die rollTotal)}) (Grammar.exactly "you roll one or more dice" (TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed PlayerAction.RollDice PlayerRelation.You ()) TriggerFrequency.EveryTime ActedCards.Any))),
          -- CR 706.2.
          Befalling.noting (\s -> s {Scope.chance = Just (Scope.Die Target.thatMuchSlot)}) $
            Grammar.embed
              (\((comparison, n), reading) -> TriggerCondition.PlayerRollsResult RollTrigger.MkRollTrigger {RollTrigger.roller = PlayerRelation.You, RollTrigger.comparison = comparison, RollTrigger.result = RolledNumber.Stated (Integer.toNaturalSaturating n), RollTrigger.roll = RollKind.AnyRoll, RollTrigger.sides = Nothing, RollTrigger.reading = reading, RollTrigger.nth = Nothing})
              (\c -> case c of TriggerCondition.PlayerRollsResult t | RolledNumber.Stated n <- RollTrigger.result t, Maybe.isNothing (RollTrigger.nth t) -> Just ((RollTrigger.comparison t, toInteger n), RollTrigger.reading t); _ -> Nothing)
              rolling,
          Befalling.noting (\s -> s {Scope.chance = Just (Scope.Die Target.thatMuchSlot)}) $
            Grammar.embed
              rolledNth
              (\c -> case c of TriggerCondition.PlayerRollsResult t | c == rolledNth (RollTrigger.nth t) -> Just (RollTrigger.nth t); _ -> Nothing)
              (Grammar.choice [Grammar.exactly "you roll a die" Nothing, Grammar.partial (Just . Just) id (Grammar.before "you roll your " (Grammar.after nth " die each turn"))]),
          -- One die shows one of them.
          Befalling.noting (\s -> s {Scope.chance = Just (Scope.Die Target.thatMuchSlot)}) . Befalling.amounting $
            Grammar.embed
              (\(a, b) -> TriggerCondition.AnyOf (fmap cameUp [a, b]))
              (\c -> case c of TriggerCondition.AnyOf cs | Just [a, b] <- traverse shown cs -> Just (a, b); _ -> Nothing)
              (Grammar.both (Grammar.after (Grammar.before "you roll a " Grammar.digits) " or ") Grammar.digits),
          Grammar.exactly "you roll the planar die" (TriggerCondition.PlayerRollsPlanarDie (PlanarDieTrigger.MkPlanarDieTrigger PlayerRelation.You Nothing)),
          Grammar.exactly "you roll a blank on the planar die" (TriggerCondition.PlayerRollsPlanarDie (PlanarDieTrigger.MkPlanarDieTrigger PlayerRelation.You (Just PlanarDieFace.Blank))),
          Befalling.befalling . Befalling.about [Trigger.combatDamager] $
            Grammar.embed
              (\f -> TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger (ActingPermanent.Matching (Noun.conjunction (Noun.conjuncts f <> [Filter.IsInZone Zone.Battlefield]))) Nothing (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer))) Comparison.AtLeast 0 False TriggerFrequency.FirstTimeEachTurn Batching.EachOccurrence False False))
              (\c -> case c of TriggerCondition.DealsDamage t | ActingPermanent.Matching f <- DamageTrigger.actor t -> Just (Noun.conjunction (List.delete (Filter.IsInZone Zone.Battlefield) (Noun.conjuncts f))); _ -> Nothing)
              (Grammar.after (Cost.articled Noun.Permanent) " deals damage to one or more players for the first time each turn"),
          Befalling.befalling (Grammar.before "a player mills " (milled (Just PlayerRelation.AnyPlayer))),
          Befalling.befalling (Grammar.before "an opponent mills " (milled (Just PlayerRelation.Opponent))),
          Grammar.after (milled Nothing) " are milled",
          Befalling.befalling (Grammar.before "a player casts " (castBy (ControllerRelation.Related PlayerRelation.AnyPlayer))),
          Befalling.befalling (Grammar.before "an opponent casts " (castBy (ControllerRelation.Related PlayerRelation.Opponent))),
          Befalling.befalling (Grammar.before "enchanted player casts " (castBy (ControllerRelation.NamedBySource SourcePlayer.Enchanted))),
          Befalling.befalling (Noun.having (Set.member Scope.Player) (Grammar.before "the chosen player casts " (castBy (ControllerRelation.NamedBySource SourcePlayer.Chosen)))),
          Befalling.own "blocks" (blocking BlockRole.Blocker),
          Befalling.own "attacks or blocks" (TriggerCondition.AnyOf [attacks, blocking BlockRole.Blocker]),
          Befalling.own "enters or attacks" (TriggerCondition.AnyOf [enters, attacks]),
          Befalling.own "attacks or becomes the target of a spell" (TriggerCondition.AnyOf [attacks, aimedAt [StackObjectKind.Spell] PlayerRelation.AnyPlayer]),
          Befalling.own "attacks or becomes the target of a spell an opponent controls" (TriggerCondition.AnyOf [attacks, aimedAt [StackObjectKind.Spell] PlayerRelation.Opponent]),
          Befalling.own "attacks, blocks, or becomes the target of a spell" (TriggerCondition.AnyOf [attacks, blocking BlockRole.Blocker, aimedAt [StackObjectKind.Spell] PlayerRelation.AnyPlayer]),
          Befalling.own "enters or becomes the target of a spell or ability an opponent controls" (TriggerCondition.AnyOf [enters, aimedAt [minBound .. maxBound] PlayerRelation.Opponent]),
          Befalling.attacking (Befalling.own "becomes blocked" (blocking BlockRole.Attacker)),
          Befalling.attacking $
            Befalling.permanent
              Trigger.attackingCreature
              "becomes blocked"
              (\f -> TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker f BlockCount.Once PairwiseFrame.Source Batching.EachOccurrence Nothing))
              (\c -> case c of TriggerCondition.Blocks t | BlockTrigger.count t == BlockCount.Once -> Just (BlockTrigger.creature t); _ -> Nothing),
          Befalling.own "enters or deals combat damage to a player" (TriggerCondition.AnyOf [enters, Befalling.deals ActingPermanent.Self (Just DamageKind.Combat) (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer)))]),
          damaging,
          suffering,
          Befalling.bringing (lived LifeDirection.Gained) (Grammar.exactly "you gain life" (life LifeDirection.Gained PlayerRelation.You)),
          Befalling.bringing (lived LifeDirection.Lost) (Grammar.exactly "you lose life" (life LifeDirection.Lost PlayerRelation.You)),
          Befalling.amounting (Befalling.befalling (Grammar.exactly "an opponent gains life" (life LifeDirection.Gained PlayerRelation.Opponent))),
          Befalling.amounting (Befalling.befalling (Grammar.exactly "an opponent loses life" (life LifeDirection.Lost PlayerRelation.Opponent))),
          Grammar.exactly "you attack" (TriggerCondition.Attacks (AttackTrigger.Declaration (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.You Nothing TriggerFrequency.EveryTime Nothing Batching.EachOccurrence))),
          under (uncurry (Befalling.permanent Target.becameSlot "enters") entering),
          uncurry (apart "enters" enters) entering,
          Befalling.about [Target.becameSlot] (Grammar.exactly "your commander enters" (TriggerCondition.Enters (EntersTrigger.matching Noun.commander))),
          Befalling.about [Trigger.castSpell] (Grammar.exactly "you cast your commander" (TriggerCondition.SpellCast (SpellCast.matching (Filter.And [Filter.IsCommander, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You), Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)])))),
          uncurry (Befalling.permanent Target.becameSlot "is turned face up") turning,
          harmed . Befalling.departing Trigger.departedPermanent $ uncurry (Befalling.permanent Target.becameSlot "dies") (fmap (\match c -> Monad.mfilter aboutCreatures (match c)) dying),
          Befalling.departing Trigger.departedPermanent $ uncurry (apart "dies" (TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self))) dying,
          Befalling.departing Trigger.departedPermanent $ uncurry (Befalling.permanent Target.becameSlot "is put into a graveyard from the battlefield") dying,
          Befalling.attacking $
            Befalling.permanent
              Trigger.attackingCreature
              "attacks"
              (\f -> TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.creature = f}))
              (\c -> case c of TriggerCondition.Attacks (AttackTrigger.Attacker t) -> Just (AttackerTrigger.creature t); _ -> Nothing),
          Grammar.before "you cast " (castBy (ControllerRelation.Related PlayerRelation.You)),
          Grammar.before "you cast your " (castNth (ControllerRelation.Related PlayerRelation.You)),
          Befalling.befalling (Grammar.before "an opponent casts their " (castNth (ControllerRelation.Related PlayerRelation.Opponent))),
          Befalling.befalling (Grammar.before "a player casts their " (castNth (ControllerRelation.Related PlayerRelation.AnyPlayer))),
          draws "you draw" "your" (PlayerScope.Related PlayerRelation.You),
          Befalling.befalling (draws "an opponent draws" "their" (PlayerScope.Related PlayerRelation.Opponent)),
          Befalling.befalling (draws "a player draws" "their" (PlayerScope.Related PlayerRelation.AnyPlayer)),
          Befalling.befalling (draws "enchanted player draws" "their" (PlayerScope.NamedBySource SourcePlayer.Enchanted)),
          sacrificed "you sacrifice " PlayerRelation.You,
          Befalling.befalling (sacrificed "an opponent sacrifices " PlayerRelation.Opponent),
          Befalling.befalling (sacrificed "a player sacrifices " PlayerRelation.AnyPlayer),
          massed,
          discarded DiscardWay.AnyDiscard "you discard " PlayerRelation.You,
          Befalling.befalling (discarded DiscardWay.AnyDiscard "an opponent discards " PlayerRelation.Opponent),
          Befalling.befalling (discarded DiscardWay.AnyDiscard "a player discards " PlayerRelation.AnyPlayer),
          -- CR 702.29d: cycling a card discards it, once.
          discarded DiscardWay.AnyDiscard "you cycle or discard " PlayerRelation.You,
          discarded DiscardWay.Cycled "you cycle " PlayerRelation.You,
          Befalling.befalling (discarded DiscardWay.Cycled "an opponent cycles " PlayerRelation.Opponent),
          Befalling.befalling (discarded DiscardWay.Cycled "a player cycles " PlayerRelation.AnyPlayer),
          turned "becomes tapped" TapState.Tapped,
          turned "becomes untapped" TapState.Untapped,
          exhumed,
          Befalling.departing Trigger.departedPermanent $ uncurry (Befalling.permanent Target.becameSlot "leaves the battlefield") leaving,
          Befalling.departing Trigger.departedPermanent $ uncurry (apart "leaves the battlefield" (TriggerCondition.Leaves LeavesTrigger.defaultValue)) leaving,
          Befalling.about [Target.becameSlot, Target.selfSlot] (Grammar.exactly (Reference.self <> " enters or dies") (TriggerCondition.AnyOf [enters, TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self)])),
          Befalling.about [Target.becameSlot, Target.selfSlot] (Grammar.exactly (Reference.self <> " enters or leaves the battlefield") (TriggerCondition.AnyOf [enters, TriggerCondition.Leaves LeavesTrigger.defaultValue])),
          acting,
          grouped,
          declared,
          placed,
          deeds,
          attaching,
          casting,
          happening,
          doing,
          Event.event,
          Fighting.event,
          Conduct.event
        ]

-- | An event asked for in the turns of players so related to you, where it says
-- whose turn it is in and does so for any.
within :: PlayerRelation.PlayerRelation -> TriggerCondition.TriggerCondition -> Maybe TriggerCondition.TriggerCondition
within = rescoped PlayerRelation.AnyPlayer

-- | 'within' undone.
without :: PlayerRelation.PlayerRelation -> TriggerCondition.TriggerCondition -> Maybe TriggerCondition.TriggerCondition
without relation = rescoped relation PlayerRelation.AnyPlayer

rescoped :: PlayerRelation.PlayerRelation -> PlayerRelation.PlayerRelation -> TriggerCondition.TriggerCondition -> Maybe TriggerCondition.TriggerCondition
rescoped from to c =
  let turns = TurnScope.PlayersTurn . PlayerRef.Relative
   in case c of
        TriggerCondition.SpellCast t | SpellCast.scope t == turns from, Maybe.isNothing (SpellCast.ordinal t) -> Just (TriggerCondition.SpellCast t {SpellCast.scope = turns to})
        TriggerCondition.LeavesZone t | LeavesZoneTrigger.scope t == turns from -> Just (TriggerCondition.LeavesZone t {LeavesZoneTrigger.scope = turns to})
        TriggerCondition.LifeChanges t | LifeTrigger.scope t == turns from -> Just (TriggerCondition.LifeChanges t {LifeTrigger.scope = turns to})
        _ -> Nothing

-- | Your life, gained or lost (CR 119.3).
lived :: LifeDirection.LifeDirection -> [(Scope.Counted, String)]
lived direction =
  let changed = case direction of
        LifeDirection.Gained -> "life you gained"
        LifeDirection.Lost -> "life you lost"
   in [(Scope.One, "1 " <> changed), (Scope.Whole, changed)]

-- | "~ deals combat damage to a player", "equipped creature deals damage"
-- (CR 120).
damaging :: Grammar TriggerCondition.TriggerCondition
damaging =
  let players = DamageRecipient.Player . PlayerRef.Relative
      permanents t = DamageRecipient.Permanent t (Filter.And [])
      -- Whom "that player" is, or that "that creature" is the one dealt damage.
      person = Befalling.noting (\s -> s {Scope.person = Just Trigger.thatPlayer, Scope.whom = Nothing})
      victim = Befalling.noting (\s -> s {Scope.antecedent = [], Scope.befallen = [Target.becameSlot], Scope.called = [], Scope.whom = Nothing, Scope.worded = [([Text.pack "the other creature"], Target.becameSlot)]})
      recipients =
        [ (" to a player", [players PlayerRelation.AnyPlayer], person),
          (" to an opponent", [players PlayerRelation.Opponent], person),
          (" to defending player", [players PlayerRelation.AnyPlayer], person . Befalling.attacking),
          (" to enchanted player", [DamageRecipient.Player (PlayerRef.PlayerHostOfBound Target.selfSlot)], person),
          (" to a player or planeswalker", [players PlayerRelation.AnyPlayer, permanents CardType.Planeswalker], id),
          (" to a player or battle", [players PlayerRelation.AnyPlayer, permanents CardType.Battle], id),
          (" to a creature", [permanents CardType.Creature], victim),
          ("", [], id)
        ]
      each (literal, whom, noted) (word, kind) =
        let verb = "deals " <> word <> literal
            event actor = Befalling.deals actor kind (Set.fromList whom)
            known c = case c of
              TriggerCondition.DealsDamage t | ActingPermanent.Matching f <- DamageTrigger.actor t -> kind == Just DamageKind.Combat || Maybe.isJust (Befalling.boundIn f)
              _ -> False
            -- Only what is on the battlefield deals combat damage (CR 510.1), and one
            -- named before is known.
            matching = [Befalling.permanent Trigger.combatDamager verb (event . ActingPermanent.Matching) (\c -> case c of TriggerCondition.DealsDamage t | ActingPermanent.Matching f <- DamageTrigger.actor t -> Just f; _ -> Nothing)]
            -- "The amount of damage it dealt to that player".
            harm
              | whom == [players PlayerRelation.AnyPlayer] = fmap ((,) Scope.Whole) ["damage it dealt to that player", "damage " <> Reference.self <> " dealt to that player", "damage"]
              | Foldable.null whom = [(Scope.Whole, "damage")]
              | otherwise = []
         in Befalling.bringing harm (noted (Grammar.choice (Befalling.own verb (event ActingPermanent.Self) : Befalling.about [Trigger.combatDamager] (Befalling.attached verb event) : fmap (Grammar.admitting (const known)) matching)))
   in Grammar.choice (each <$> recipients <*> [("combat damage", Just DamageKind.Combat), ("damage", Nothing)])

-- | "~ is dealt damage", "you're dealt damage" (CR 120).
suffering :: Grammar TriggerCondition.TriggerCondition
suffering =
  let dealt = inflicted False
      inflicted excess kind recipient = TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage recipient kind Nothing) Batching.OneOrMore False excess 0 TriggerFrequency.EveryTime)
      matched c = case c of
        TriggerCondition.IsDealtDamage t | ActingPermanent.Matching f <- DealtDamage.recipient (PermanentIsDealtDamage.dealt t) -> Just f
        _ -> Nothing
      player kind = TriggerCondition.PlayerIsDealtDamage (PlayerIsDealtDamage.watching (DealtDamage.MkDealtDamage (PlayerScope.Related PlayerRelation.You) kind Nothing))
      each (what, kind) =
        [ Befalling.own ("is dealt " <> what) (dealt kind ActingPermanent.Self),
          Befalling.about [Target.becameSlot] (Befalling.attached ("is dealt " <> what) (dealt kind)),
          Befalling.permanent Target.becameSlot ("is dealt " <> what) (dealt kind . ActingPermanent.Matching) matched,
          Grammar.exactly ("you're dealt " <> what) (player kind)
        ]
      -- CR 120.10.
      exceeding (what, kind) = Reference.noting (\_ s -> s {Scope.excess = Just Target.thatMuchSlot}) $ Befalling.permanent Target.becameSlot ("is dealt " <> what) (inflicted True kind . ActingPermanent.Matching) matched
   in Befalling.amounting (Grammar.choice (Foldable.concatMap each [("damage", Nothing), ("combat damage", Just DamageKind.Combat)] <> fmap exceeding [("excess damage", Nothing), ("excess noncombat damage", Just DamageKind.Noncombat)]))

-- | "When you do", after "you may exert ~ as it attacks" (CR 701.43d), which
-- 'Parun.Oracle.passages' leaves a passage of its own. Its paragraph's name means
-- nothing here, as 'Reflexive.held' says.
exerting :: Grammar TriggerCondition.TriggerCondition
exerting = Befalling.about [Target.selfSlot] (Grammar.exactly "When you do" exerted)

exerted :: TriggerCondition.TriggerCondition
exerted =
  TriggerCondition.PermanentActs
    PermanentActsTrigger.MkPermanentActsTrigger
      { PermanentActsTrigger.acted = PermanentActed.MkPermanentActed {PermanentActed.action = PermanentAction.Exert, PermanentActed.permanent = ActingPermanent.Self, PermanentActed.revealed = Nothing, PermanentActed.spent = (), PermanentActed.payer = Nothing, PermanentActed.linked = Just Reflexive.held},
        PermanentActsTrigger.batching = Batching.EachOccurrence
      }

-- | Whether a filter asks for a creature, which is what "dies" says (CR 700.4).
aboutCreatures :: Noun.Conjunct -> Bool
aboutCreatures =
  let creature f = case f of
        Filter.HasCardType t -> t == CardType.Creature
        Filter.HasSubtype s -> Maybe.isJust (Subtype.creatureTypeWord s)
        Filter.IsBound _ -> True
        Filter.IsCommander -> True
        Filter.Or fs -> Foldable.any creature fs
        Filter.And fs -> Foldable.any creature fs
        _ -> False
   in Foldable.any creature . Noun.conjuncts

-- | The slot the engine binds what was rolled to, which this layer cannot
-- import.
rollTotal :: SlotName.SlotName
rollTotal = SlotName.MkSlotName (Text.pack "thatResult")

-- | You roll exactly this number, and the number (CR 706.2).
cameUp :: Integer -> TriggerCondition.TriggerCondition
cameUp n = TriggerCondition.PlayerRollsResult RollTrigger.MkRollTrigger {RollTrigger.roller = PlayerRelation.You, RollTrigger.comparison = Comparison.Exactly, RollTrigger.result = RolledNumber.Stated (Integer.toNaturalSaturating n), RollTrigger.roll = RollKind.AnyRoll, RollTrigger.sides = Nothing, RollTrigger.reading = RollReading.FinalResult, RollTrigger.nth = Nothing}

-- | You roll a die, or your nth each turn, whatever it shows (CR 706.7).
rolledNth :: Maybe Natural.Natural -> TriggerCondition.TriggerCondition
rolledNth n = TriggerCondition.PlayerRollsResult RollTrigger.MkRollTrigger {RollTrigger.roller = PlayerRelation.You, RollTrigger.comparison = Comparison.Exactly, RollTrigger.result = RolledNumber.Unread, RollTrigger.roll = RollKind.AnyRoll, RollTrigger.sides = Nothing, RollTrigger.reading = RollReading.FinalResult, RollTrigger.nth = n}

shown :: TriggerCondition.TriggerCondition -> Maybe Integer
shown c = case c of
  TriggerCondition.PlayerRollsResult t | RolledNumber.Stated n <- RollTrigger.result t, c == cameUp (toInteger n) -> Just (toInteger n)
  _ -> Nothing

-- | "You roll a 6", "you roll a 4 or higher", "you roll a natural 20".
rolling :: Grammar ((Comparison.Comparison, Integer), RollReading.RollReading)
rolling =
  let as reading = Grammar.partial (\a -> Just (a, reading)) (\(a, r) -> Monad.guard (r == reading) *> Just a)
      to comparison = Grammar.partial (\n -> Just (comparison, n)) (\(c, n) -> Monad.guard (c == comparison) *> Just n)
   in Grammar.choice
        [ as RollReading.FinalResult (Grammar.before "you roll a " (Grammar.choice [to Comparison.Exactly Grammar.digits, to Comparison.AtLeast (Grammar.after Grammar.digits " or higher"), Scope.rarely (to Comparison.AtLeast (Grammar.after Grammar.digits " or higher on a die"))])),
          as RollReading.NaturalResult (Grammar.before "you roll a natural " (to Comparison.Exactly Grammar.digits))
        ]

-- | The cards of a mill by such a player, or by nobody named: "a nonland card"
-- (Glowing One), "one or more nonland cards" (The Wise Mothman).
milled :: Maybe PlayerRelation.PlayerRelation -> Grammar TriggerCondition.TriggerCondition
milled miller =
  let cards batching =
        Grammar.embed
          (\f -> TriggerCondition.Mills (MillTrigger.MkMillTrigger miller f batching))
          (\c -> case c of TriggerCondition.Mills (MillTrigger.MkMillTrigger who f how) | who == miller && how == batching -> Just f; _ -> Nothing)
      several = Befalling.amounting (cards Batching.OneOrMore (Grammar.before "one or more " (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural))))
   in case miller of
        Nothing -> several
        Just _ -> Grammar.choice [cards Batching.EachOccurrence (Cost.articled Noun.Card), several]

-- | "A noncreature spell": what a player so related to you casts (CR 601.2i),
-- who controls it (CR 112.2).
castBy :: ControllerRelation.ControllerRelation -> Grammar TriggerCondition.TriggerCondition
castBy relation =
  Befalling.noting (\s -> s {Scope.called = [Text.pack "spell"]}) (Befalling.about [Trigger.castSpell] (castingBy relation))

castingBy :: ControllerRelation.ControllerRelation -> Grammar TriggerCondition.TriggerCondition
castingBy relation =
  let theirs = Monad.guard (relation /= ControllerRelation.Related PlayerRelation.AnyPlayer) *> [Filter.HeldBy Holder.Controller relation]
   in Grammar.partial
        (\f -> Just (TriggerCondition.SpellCast (SpellCast.matching (Noun.conjunction (Noun.conjuncts f <> theirs)))))
        ( \c -> case c of
            TriggerCondition.SpellCast t
              | ActingPermanent.Matching f <- SpellCast.spell t,
                t == SpellCast.matching f,
                Foldable.all (\g -> Foldable.elem g (Noun.conjuncts f)) theirs ->
                  Just (Noun.conjunction (Noun.conjuncts f List.\\ theirs))
            _ -> Nothing
        )
        (Grammar.choice [Cost.articled Noun.Spell, Grammar.admitting (const Noun.ofCard) (Cost.articled Noun.Card)])

-- | "Second spell each turn", "first spell during each opponent's turn": what
-- such a player casts, by its place among the turn's casts of it.
castNth :: ControllerRelation.ControllerRelation -> Grammar TriggerCondition.TriggerCondition
castNth relation =
  let theirs = Monad.guard (relation /= ControllerRelation.Related PlayerRelation.AnyPlayer) *> [Filter.HeldBy Holder.Controller relation]
      make ((n, f), whose) = TriggerCondition.SpellCast (SpellCast.matching (Noun.conjunction (Noun.conjuncts f <> theirs))) {SpellCast.ordinal = Just n, SpellCast.scope = TurnScope.PlayersTurn (PlayerRef.Relative whose)}
      match c = case c of
        TriggerCondition.SpellCast t
          | Just n <- SpellCast.ordinal t,
            ActingPermanent.Matching f <- SpellCast.spell t,
            TurnScope.PlayersTurn (PlayerRef.Relative whose) <- SpellCast.scope t ->
              Just ((n, Noun.conjunction (Noun.conjuncts f List.\\ theirs)), whose)
        _ -> Nothing
      turns = Grammar.choice [Grammar.exactly " each turn" PlayerRelation.AnyPlayer, Grammar.exactly " during each opponent's turn" PlayerRelation.Opponent, Grammar.exactly " during each of your turns" PlayerRelation.You]
      -- Whose turn it is, where that is not who casts it.
      nextTo c s = case c of
        TriggerCondition.SpellCast t | SpellCast.scope t == TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.Opponent), relation == ControllerRelation.Related PlayerRelation.You -> s {Scope.whom = Just (PlayerRef.InRole PlayerRole.Active)}
        _ -> s
   in Reference.noting nextTo . Befalling.noting (\s -> s {Scope.called = [Text.pack "spell"]}) . Befalling.about [Trigger.castSpell] $
        Grammar.embed make match (Grammar.both (Grammar.both (Grammar.after nth " ") (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Singular))) turns)

-- | "First", "second".
nth :: Grammar Natural.Natural
nth = Grammar.spelled (Foldable.concatMap (\n -> fmap (\word -> (word, Integer.toNaturalSaturating n)) (Prose.ordinal n)) [1 .. 12])

-- | "You draw a card", "an opponent draws their second card each turn" (CR
-- 121.1).
draws :: String -> String -> PlayerScope.PlayerScope -> Grammar TriggerCondition.TriggerCondition
draws opened their relation =
  let make n = TriggerCondition.PlayerDrawsNthCard (PlayerDrawsNthCard.MkPlayerDrawsNthCard {PlayerDrawsNthCard.player = relation, PlayerDrawsNthCard.nth = n, PlayerDrawsNthCard.within = Nothing, PlayerDrawsNthCard.exceptFirstInDrawStep = False, PlayerDrawsNthCard.playerWho = Nothing, PlayerDrawsNthCard.card = Nothing})
      match c = case c of
        TriggerCondition.PlayerDrawsNthCard t -> Just (PlayerDrawsNthCard.nth t)
        _ -> Nothing
      counted = Grammar.embed Just id (Grammar.before (" " <> their <> " ") (Grammar.after nth " card each turn"))
      -- Said of one time, where "each turn" is said of many.
      once_ = Scope.rarely (Grammar.embed Just id (Grammar.before (" " <> their <> " ") (Grammar.after nth " card in a turn")))
      -- CR 504.1.
      excepting = case make Nothing of
        TriggerCondition.PlayerDrawsNthCard t -> Grammar.exactly (opened <> " a card except the first one " <> (if their == "your" then "you" else "they") <> " draw in each of " <> their <> " draw steps") (TriggerCondition.PlayerDrawsNthCard t {PlayerDrawsNthCard.exceptFirstInDrawStep = True})
        c -> Grammar.exactly (opened <> " a card") c
      unexcepted c = case c of
        TriggerCondition.PlayerDrawsNthCard t | PlayerDrawsNthCard.exceptFirstInDrawStep t || Maybe.isJust (PlayerDrawsNthCard.card t) -> Nothing
        _ -> match c
      -- "You draw a Dragon card", which is "it" after. Another player's is
      -- known only by its reveal (Sea of Sand).
      describing f = case make Nothing of
        TriggerCondition.PlayerDrawsNthCard t -> TriggerCondition.PlayerDrawsNthCard t {PlayerDrawsNthCard.card = Just f}
        c -> c
      described =
        Befalling.about [Trigger.handArrival] $
          Grammar.partial
            (\f -> describing f <$ Monad.guard (f /= Filter.And []))
            (\c -> case c of TriggerCondition.PlayerDrawsNthCard t | Just f <- PlayerDrawsNthCard.card t, describing f == c -> Just f; _ -> Nothing)
            (Grammar.before (opened <> " ") (Cost.articled Noun.Card))
   in Grammar.choice ([Befalling.noting (\s -> s {Scope.antecedent = [], Scope.befallen = []}) (Grammar.choice [Grammar.embed make unexcepted (Grammar.before opened (Grammar.choice [Grammar.exactly " a card" Nothing, counted, once_])), excepting])] <> (described <$ Monad.guard (relation == PlayerScope.Related PlayerRelation.You)))

-- | "An opponent sacrifices a creature" (CR 701.21a), after which no permanent
-- is "it".
sacrificed :: String -> PlayerRelation.PlayerRelation -> Grammar TriggerCondition.TriggerCondition
sacrificed opened relation =
  let make batching f = TriggerCondition.PermanentSacrificed (Befalling.sacrificing relation f) {SacrificeTrigger.batching = batching}
      several = Grammar.before "one or more " (Noun.filtered (Grammar.choice [Grammar.before "other " (Reference.other plurally), plurally]))
      plurally = Noun.phrase Noun.Permanent Oracle.Filter.Plural
      match c = case c of
        TriggerCondition.PermanentSacrificed t -> Just (PlayerActsOn.filter (SacrificeTrigger.acts t))
        _ -> Nothing
      -- "That card" is the one it became, and "its mana value" what it last was (CR
      -- 603.10a).
      card = Befalling.noting (\s -> s {Scope.worded = [([Text.pack "that card"], Target.becameSlot), ([Text.pack "its"], Trigger.departedPermanent)]})
   in Befalling.noting (\s -> s {Scope.antecedent = [], Scope.befallen = []}) (Grammar.before opened (Grammar.choice [card (Grammar.embed (make Batching.EachOccurrence) match (Grammar.choice [Cost.articled Noun.Permanent, Befalling.included])), Grammar.embed (make Batching.OneOrMore) match several]))

-- | "You discard a card" (CR 701.9a) or, in the way given, "you cycle a card",
-- after which no permanent is "it".
discarded :: DiscardWay.DiscardWay -> String -> PlayerRelation.PlayerRelation -> Grammar TriggerCondition.TriggerCondition
discarded way opened relation =
  let make batching f = TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger (DiscardSubject.Discarder (PlayerActsOn.MkPlayerActsOn relation f)) way batching TriggerFrequency.EveryTime)
      match c = case c of
        TriggerCondition.Discards t | DiscardSubject.Discarder acts <- DiscardTrigger.subject t -> Just (PlayerActsOn.filter acts)
        _ -> Nothing
      cards batching = Grammar.embed (make batching) match
      -- "That card", the one discarded.
      shed = Befalling.noting (\s -> s {Scope.antecedent = [], Scope.befallen = [Target.becameSlot], Scope.called = [Text.pack "card"], Scope.worded = [([Text.pack "that card"], Target.becameSlot)]})
   in Grammar.before opened $
        Grammar.choice
          [ shed (cards Batching.EachOccurrence (Cost.articled Noun.Card)),
            Befalling.noting (\s -> s {Scope.antecedent = [], Scope.befallen = []}) . Befalling.bringing [(Scope.One, "card discarded this way"), (Scope.Many, "cards discarded this way")] $ cards Batching.OneOrMore (Grammar.before "one or more " (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)))
          ]

-- | "~ becomes tapped" (CR 701.26a).
turned :: String -> TapState.TapState -> Grammar TriggerCondition.TriggerCondition
turned verb status =
  let make actor = TriggerCondition.BecomesTapState (BecomesTapState.MkBecomesTapState {BecomesTapState.status = status, BecomesTapState.actor = actor, BecomesTapState.batching = Batching.EachOccurrence, BecomesTapState.paying = Nothing, BecomesTapState.tapper = Nothing, BecomesTapState.cause = Nothing, BecomesTapState.while = Nothing})
      match c = case c of
        TriggerCondition.BecomesTapState t | ActingPermanent.Matching f <- BecomesTapState.actor t -> Just f
        _ -> Nothing
      slot = case status of
        TapState.Tapped -> Trigger.tappedPermanent
        TapState.Untapped -> Trigger.untappedPermanent
      -- "That land", the one enchanted.
      called s = s {Scope.called = fmap (Text.toLower . Text.takeWhileEnd (/= ' ')) (Scope.host s)}
   in Grammar.choice [Befalling.own verb (make ActingPermanent.Self), Befalling.noting called (Befalling.about [slot] (Befalling.attached verb make)), Befalling.permanent slot verb (make . ActingPermanent.Matching) match]

-- | "One or more creature cards leave your graveyard" (CR 404.1), or "a card
-- leaves", once for each.
exhumed :: Grammar TriggerCondition.TriggerCondition
exhumed =
  let -- A token is no card (CR 111.6), which a card type leaves unsaid.
      make f = TriggerCondition.LeavesZone (LeavesZoneTrigger.self Zone.Graveyard) {LeavesZoneTrigger.card = ActingPermanent.Matching (if f == Filter.And [] then token else f), LeavesZoneTrigger.whose = Just PlayerRelation.You, LeavesZoneTrigger.batching = Batching.OneOrMore}
      match c = case c of
        TriggerCondition.LeavesZone t | ActingPermanent.Matching f <- LeavesZoneTrigger.card t -> Just (if f == token then Filter.And [] else f)
        _ -> Nothing
      token = Filter.Not Filter.IsToken
      leaving batching = Grammar.embed (\f -> case make f of TriggerCondition.LeavesZone t -> TriggerCondition.LeavesZone t {LeavesZoneTrigger.batching = batching}; c -> c) match
   in Befalling.about [] $
        Grammar.choice
          [ leaving Batching.OneOrMore (Grammar.before "one or more " (Grammar.after (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)) " leave your graveyard")),
            leaving Batching.EachOccurrence (Grammar.after (Cost.articled Noun.Card) " leaves your graveyard")
          ]

-- | "One or more creatures you control deal combat damage to a player", once for
-- each player dealt it, or "to one or more players", once for them all.
massed :: Grammar TriggerCondition.TriggerCondition
massed =
  let make (f, (whom, several)) = TriggerCondition.PermanentsDealDamageToPlayer (PermanentsDealDamageToPlayer.MkPermanentsDealDamageToPlayer {PermanentsDealDamageToPlayer.filter = f, PermanentsDealDamageToPlayer.kind = Just DamageKind.Combat, PermanentsDealDamageToPlayer.recipient = whom, PermanentsDealDamageToPlayer.oneOrMorePlayers = several, PermanentsDealDamageToPlayer.anyController = False, PermanentsDealDamageToPlayer.orBattle = False, PermanentsDealDamageToPlayer.while = Nothing})
      match c = case c of
        TriggerCondition.PermanentsDealDamageToPlayer t -> Just (PermanentsDealDamageToPlayer.filter t, (PermanentsDealDamageToPlayer.recipient t, PermanentsDealDamageToPlayer.oneOrMorePlayers t))
        _ -> Nothing
      whoever = Grammar.choice [Befalling.befalling (Grammar.exactly "a player" (PlayerRelation.AnyPlayer, False)), Befalling.befalling (Grammar.exactly "an opponent" (PlayerRelation.Opponent, False)), Grammar.exactly "one or more players" (PlayerRelation.AnyPlayer, True)]
   in Befalling.noting (\s -> s {Scope.brought = [(Scope.Whole, Text.pack "damage those creatures dealt to that player")]}) . Befalling.about [] $
        Grammar.embed make match (Grammar.before "one or more " (Grammar.both (Grammar.after (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)) " deal combat damage to ") whoever))

-- | A step of the turn of the player controlling the source's host.
hosted :: Grammar TriggerCondition.TriggerCondition
hosted =
  let begins phase = TriggerCondition.StepBegins (StepBegins.MkStepBegins phase Nothing (TurnScope.PlayersTurn (PlayerRef.HolderOfBound Holder.Controller Hop.Host Target.selfSlot)))
      steps = [("upkeep", Phase.Beginning BeginningStep.Upkeep), ("draw step", Phase.Beginning BeginningStep.DrawStep), ("end step", Phase.Ending EndingStep.EndStep)]
      one (literal, phase) = Grammar.partial (const (Just (begins phase))) (\c -> Monad.guard (c == begins phase) *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)) (Grammar.before ("the " <> literal <> " of ") (Grammar.after Reference.host "'s controller"))
   in Grammar.choice (fmap one steps)

-- | The step after "At the beginning of" (CR 603.2b): "your upkeep".
step :: Grammar TriggerCondition.TriggerCondition
step =
  let begins phase ordinal = beginsFor phase ordinal . PlayerRef.Relative
      beginsFor phase ordinal who = TriggerCondition.StepBegins (StepBegins.MkStepBegins phase ordinal (TurnScope.PlayersTurn who))
      ofChosen (literal, phase) =
        Grammar.embed
          (beginsFor phase Nothing)
          (\c -> case c of TriggerCondition.StepBegins (StepBegins.MkStepBegins _ _ (TurnScope.PlayersTurn who)) -> Just who; _ -> Nothing)
          (Grammar.after (Reference.possessed Reference.choosing) (" " <> literal))
      upkeep = Phase.Beginning BeginningStep.Upkeep
      draw = Phase.Beginning BeginningStep.DrawStep
      end = Phase.Ending EndingStep.EndStep
      combat = Phase.Combat CombatStep.BeginningOfCombat
      each phase (literal, relation) = (if relation == PlayerRelation.You then id else Befalling.befalling) $ Grammar.exactly literal (begins phase Nothing relation)
   in Grammar.choice
        ( fmap
            (each upkeep)
            [("your upkeep", PlayerRelation.You), ("each player's upkeep", PlayerRelation.AnyPlayer), ("each upkeep", PlayerRelation.AnyPlayer), ("each opponent's upkeep", PlayerRelation.Opponent)]
            <> fmap (each draw) [("your draw step", PlayerRelation.You), ("each player's draw step", PlayerRelation.AnyPlayer), ("each other player's draw step", PlayerRelation.AnotherPlayer), ("each opponent's draw step", PlayerRelation.Opponent)]
            <> fmap (each end) [("your end step", PlayerRelation.You), ("each end step", PlayerRelation.AnyPlayer), ("the end step", PlayerRelation.AnyPlayer), ("each player's end step", PlayerRelation.AnyPlayer), ("each opponent's end step", PlayerRelation.Opponent), ("your opponents' end step", PlayerRelation.Opponent)]
            <> fmap (each combat) [("combat on your turn", PlayerRelation.You), ("each combat", PlayerRelation.AnyPlayer), ("combat on each player's turn", PlayerRelation.AnyPlayer), ("combat on each opponent's turn", PlayerRelation.Opponent)]
            -- Aggressive Crag.
            <> [Scope.rarely (each combat ("your combat step", PlayerRelation.You))]
            <> fmap ofChosen [("upkeep", upkeep), ("draw step", draw), ("end step", end)]
            <> [ Grammar.exactly "your first main phase" (begins Phase.PrecombatMain (Just (StepOrdinal.OfTurn 1)) PlayerRelation.You),
                 Befalling.befalling (Grammar.exactly "each player's first main phase" (begins Phase.PrecombatMain (Just (StepOrdinal.OfTurn 1)) PlayerRelation.AnyPlayer)),
                 -- CR 505.1b: the turn's second, whichever phases those are.
                 Grammar.exactly "your second main phase" (begins Phase.PostcombatMain (Just (StepOrdinal.OfTurn 2)) PlayerRelation.You),
                 Grammar.exactly "each of your postcombat main phases" (begins Phase.PostcombatMain Nothing PlayerRelation.You),
                 -- Hold the Perimeter.
                 Grammar.exactly "your first upkeep" (begins upkeep (Just StepOrdinal.FirstOfGame) PlayerRelation.You),
                 Befalling.befalling (Grammar.exactly "each other player's first upkeep" (begins upkeep (Just StepOrdinal.FirstOfGame) PlayerRelation.AnotherPlayer)),
                 Grammar.exactly "your precombat main phase" (begins Phase.PrecombatMain Nothing PlayerRelation.You),
                 Befalling.befalling (Grammar.exactly "each postcombat main phase" (begins Phase.PostcombatMain Nothing PlayerRelation.AnyPlayer)),
                 -- CR 505.1.
                 Grammar.exactly "each of your main phases" Time.mainPhase,
                 -- CR 303.4b.
                 Befalling.befalling (Grammar.exactly "enchanted player's upkeep" (beginsFor upkeep Nothing (PlayerRef.PlayerHostOfBound Target.selfSlot))),
                 Befalling.befalling (Grammar.exactly "enchanted player's first upkeep each turn" (beginsFor upkeep (Just (StepOrdinal.OfTurn 1)) (PlayerRef.PlayerHostOfBound Target.selfSlot))),
                 Befalling.befalling (Grammar.exactly "each of enchanted player's postcombat main phases" (beginsFor Phase.PostcombatMain Nothing (PlayerRef.PlayerHostOfBound Target.selfSlot))),
                 Befalling.befalling (Grammar.exactly "enchanted player's draw step" (beginsFor draw Nothing (PlayerRef.PlayerHostOfBound Target.selfSlot))),
                 Befalling.befalling (Grammar.exactly "enchanted player's end step" (beginsFor end Nothing (PlayerRef.PlayerHostOfBound Target.selfSlot)))
               ]
        )

-- | The source becomes the target of such things (CR 115.1).
aimedAt :: [StackObjectKind.StackObjectKind] -> PlayerRelation.PlayerRelation -> TriggerCondition.TriggerCondition
aimedAt kinds relation = TriggerCondition.BecomesTargeted BecomesTargetedTrigger.defaultValue {BecomesTargetedTrigger.kinds = Set.fromList kinds, BecomesTargetedTrigger.relation = relation}

-- | Either of two verbs of one object, "it" being the source or nothing.
either_ :: [Verb.Actor] -> Verb.Verb -> Verb.Verb -> Verb.Verb
either_ kinds a b =
  let gone = Foldable.elem Target.becameSlot (Verb.slots a <> Verb.slots b)
      -- Which of the two holds it, the event says.
      held = ListUtils.nubOrd (Verb.slots a <> Verb.slots b)
      whichever = if Foldable.elem Verb.Itself kinds || Foldable.length held < 2 then [] else held
   in Verb.MkVerb
        { Verb.said = Verb.said a <> " or" <> Verb.said b,
          Verb.of_ = kinds,
          Verb.slots = Monad.guard (gone && kinds == [Verb.Itself]) *> [Target.becameSlot],
          Verb.noted = \s -> s {Scope.joint = whichever},
          Verb.make = \x -> TriggerCondition.AnyOf [Verb.make a x, Verb.make b x],
          Verb.match = \c -> case c of
            TriggerCondition.AnyOf (x : _) -> Verb.match a x
            _ -> Nothing
        }

-- | What permanents do and what befalls them.
acting :: Grammar TriggerCondition.TriggerCondition
acting =
  let every = [Verb.Itself, Verb.Attached, Verb.Described]
      others = [Verb.Attached, Verb.Described]
      attacked words_ kinds change =
        Befalling.filtering
          words_
          kinds
          [Trigger.attackingCreature]
          (\s -> s {Scope.defending = Just Trigger.thatPlayer})
          (\f -> TriggerCondition.Attacks (AttackTrigger.Attacker (change AttackerTrigger.defaultValue {AttackerTrigger.creature = f})))
          (\c -> case c of TriggerCondition.Attacks (AttackTrigger.Attacker t) -> Just (AttackerTrigger.creature t); _ -> Nothing)
      attacks = attacked " attacks" [Verb.Attached] id
      fought words_ kinds role slot =
        Befalling.filtering
          words_
          kinds
          [slot]
          (\s -> s {Scope.defending = Just Trigger.thatPlayer})
          (\f -> TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger role f BlockCount.Once PairwiseFrame.Source Batching.EachOccurrence Nothing))
          (\c -> case c of TriggerCondition.Blocks t -> Just (BlockTrigger.creature t); _ -> Nothing)
      blocks = fought " blocks" others BlockRole.Blocker Trigger.thatBlocker
      unblocked =
        Befalling.filtering
          " attacks and isn't blocked"
          [Verb.Attached]
          [Trigger.attackingCreature]
          (\s -> s {Scope.defending = Just Trigger.thatPlayer})
          (\f -> TriggerCondition.Attacks (AttackTrigger.Unblocked UnblockedTrigger.defaultValue {UnblockedTrigger.creature = f}))
          (\c -> case c of TriggerCondition.Attacks (AttackTrigger.Unblocked t) -> Just (UnblockedTrigger.creature t); _ -> Nothing)
      -- CR 603.10a: gone, and known as it last existed.
      left words_ kinds destinations =
        Verb.MkVerb
          { Verb.said = words_,
            Verb.of_ = kinds,
            Verb.slots = [Target.becameSlot],
            Verb.noted = \s -> s {Scope.departed = Just (if Foldable.elem Target.selfSlot (Scope.antecedent s) then Target.selfSlot else Trigger.departedPermanent), Scope.whom = fmap last_ (Scope.whom s), Scope.much = fmap (Befalling.laden Trigger.departedPermanent) (Scope.much s)},
            Verb.make = \a -> TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = goer a, LeavesTrigger.destinations = Set.fromList destinations},
            Verb.match = \c -> case c of
              TriggerCondition.Leaves t -> case LeavesTrigger.permanent t of
                LeavingPermanent.Self -> Just ActingPermanent.Self
                LeavingPermanent.Attached -> Just (ActingPermanent.Matching host)
                LeavingPermanent.Matching f -> Just (ActingPermanent.Matching f)
                LeavingPermanent.Bound slot -> Just (ActingPermanent.Matching (Filter.IsBound slot))
                _ -> Nothing
              _ -> Nothing
          }
      host = Filter.HasAttached Filter.IsSource
      goer a = case a of
        ActingPermanent.Self -> LeavingPermanent.Self
        ActingPermanent.Matching f -> if f == host then LeavingPermanent.Attached else Befalling.leaver f
      last_ p = case p of
        PlayerRef.HolderOfBound role hop _ -> PlayerRef.HolderOfBound role hop Trigger.departedPermanent
        _ -> p
      to zone relation = OwnedZone.MkOwnedZone {OwnedZone.zone = zone, OwnedZone.owner = relation}
      graveyard = to Zone.Graveyard
      -- The source is attached to nothing now.
      loosed v = v {Verb.noted = \s -> (Verb.noted v s) {Scope.host = []}}
      -- What the source is attached to, whose card is in a slot of its own, or in
      -- the event's where card data describes the host as any permanent.
      bereft words_ destinations = (loosed (left words_ [Verb.Attached] destinations)) {Verb.slots = [Trigger.departedCard]}
      bereftly words_ destinations =
        (loosed (left words_ [Verb.Attached] destinations))
          { Verb.make = \a -> TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = case a of ActingPermanent.Self -> LeavingPermanent.Self; ActingPermanent.Matching f -> LeavingPermanent.Matching f, LeavesTrigger.destinations = Set.fromList destinations},
            Verb.match = \c -> case c of
              TriggerCondition.Leaves t | LeavingPermanent.Matching f <- LeavesTrigger.permanent t -> Just (ActingPermanent.Matching f)
              _ -> Nothing
          }
      losses =
        [ (" dies", [graveyard PlayerRelation.AnyPlayer]),
          (" is put into a graveyard", [graveyard PlayerRelation.AnyPlayer]),
          (" is put into a graveyard from the battlefield", [graveyard PlayerRelation.AnyPlayer]),
          (" dies or is put into exile from the battlefield", [graveyard PlayerRelation.AnyPlayer, to Zone.Exile PlayerRelation.AnyPlayer]),
          (" leaves the battlefield", [])
        ]
      dies = left " dies" [] [graveyard PlayerRelation.AnyPlayer]
      buried = left " is put into a graveyard from the battlefield" [] [graveyard PlayerRelation.AnyPlayer]
      arrives = Verb.MkVerb " enters" [] [] id (\a -> TriggerCondition.Enters EntersTrigger.defaultValue {EntersTrigger.permanent = a}) (\c -> case c of TriggerCondition.Enters t -> Just (EntersTrigger.permanent t); _ -> Nothing)
      turnedUp = Verb.MkVerb " is turned face up" [] [] id (const (TriggerCondition.TurnedFaceUp TurnedFaceUpTrigger.defaultValue)) (const (Just ActingPermanent.Self))
      monstrous = Verb.MkVerb " becomes monstrous" [] [] id (const (TriggerCondition.PermanentBecomesDesignated (PermanentBecomesDesignated.MkPermanentBecomesDesignated Designation.Monstrous Filter.IsSource))) (const (Just ActingPermanent.Self))
      acts words_ kinds action =
        Verb.MkVerb
          { Verb.said = words_,
            Verb.of_ = kinds,
            Verb.slots = [Target.becameSlot],
            Verb.noted = \s -> if Foldable.elem Target.selfSlot (Scope.antecedent s) then s {Scope.antecedent = [Target.selfSlot], Scope.befallen = []} else s,
            Verb.make = TriggerCondition.PermanentActs . performing action,
            Verb.match = \c -> case c of TriggerCondition.PermanentActs t -> Just (PermanentActed.permanent (PermanentActsTrigger.acted t)); _ -> Nothing
          }
      targeted = do
        (what, stackKinds, only) <-
          [ (" a spell or ability", [minBound .. maxBound], Nothing),
            (" a spell", [StackObjectKind.Spell], Nothing),
            (" an ability", [StackObjectKind.ActivatedAbility, StackObjectKind.TriggeredAbility], Nothing),
            (" an instant or sorcery spell", [StackObjectKind.Spell], Just (Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery])),
            (" an Aura spell", [StackObjectKind.Spell], Just (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)))
          ]
        (whose, relation) <- [("", PlayerRelation.AnyPlayer), (" you control", PlayerRelation.You), (" an opponent controls", PlayerRelation.Opponent)]
        (often, frequency) <- [("", TriggerFrequency.EveryTime), (" for the first time each turn", TriggerFrequency.FirstTimeEachTurn)]
        pure
          Verb.MkVerb
            { Verb.said = " becomes the target of" <> what <> whose <> often,
              Verb.of_ = every,
              Verb.slots = [Target.becameSlot],
              Verb.noted = (\s -> (if relation == PlayerRelation.Opponent then s {Scope.person = Just Trigger.thatPlayer, Scope.whom = Nothing} else s) {Scope.worded = [([Text.pack ("that" <> dropWhile (/= ' ') (drop 1 what))], Trigger.targetingObject)]}) . (\s -> if Foldable.elem Target.selfSlot (Scope.antecedent s) then s {Scope.antecedent = [Target.selfSlot], Scope.befallen = []} else s),
              Verb.make = \a -> TriggerCondition.BecomesTargeted BecomesTargetedTrigger.defaultValue {BecomesTargetedTrigger.subject = TargetedSubject.Permanent a, BecomesTargetedTrigger.relation = relation, BecomesTargetedTrigger.kinds = Set.fromList stackKinds, BecomesTargetedTrigger.sourceFilter = only, BecomesTargetedTrigger.frequency = frequency},
              Verb.match = \c -> case c of
                TriggerCondition.BecomesTargeted t | TargetedSubject.Permanent a <- BecomesTargetedTrigger.subject t -> Just a
                _ -> Nothing
            }
      -- A description is of a permanent (CR 109.2), where any source of damage may
      -- be a spell (CR 120.1). Only combat damage says so itself (CR 510.1).
      dealing kinds slotted note words_ kind recipients =
        let onto a = case a of
              ActingPermanent.Matching f | kinds /= [Verb.Damager], kind /= Just DamageKind.Combat, Maybe.isNothing (Befalling.boundIn f) -> ActingPermanent.Matching (Noun.conjunction (Noun.conjuncts f <> [battlefield]))
              _ -> a
            off a = case a of
              ActingPermanent.Matching f | kinds /= [Verb.Damager], kind /= Just DamageKind.Combat -> ActingPermanent.Matching (Noun.conjunction (List.delete battlefield (Noun.conjuncts f)))
              _ -> a
         in Verb.MkVerb
              { Verb.said = " deals " <> words_,
                Verb.of_ = kinds,
                Verb.slots = slotted,
                Verb.noted = \s -> (note s) {Scope.much = Just (Quantity.InSlot Target.thatMuchSlot)},
                Verb.make = \a -> Befalling.deals (onto a) kind (Set.fromList recipients),
                Verb.match = \c -> case c of TriggerCondition.DealsDamage t -> Just (off (DamageTrigger.actor t)); _ -> Nothing
              }
      battlefield = Filter.IsInZone Zone.Battlefield
      players = DamageRecipient.Player . PlayerRef.Relative
      person s = s {Scope.person = Just Trigger.thatPlayer, Scope.whom = Nothing}
      dealt = do
        (word, kind) <- [("damage", Nothing), ("combat damage", Just DamageKind.Combat), ("noncombat damage", Just DamageKind.Noncombat)]
        (whom, recipients, note) <- [(" to you", [players PlayerRelation.You], id), (" to an opponent", [players PlayerRelation.Opponent], person), (" to a player", [players PlayerRelation.AnyPlayer], person), (" to one of your opponents", [players PlayerRelation.Opponent], person)]
        -- What 'damaging' says already.
        let known = kind == Just DamageKind.Combat && Foldable.elem whom [" to an opponent", " to a player"]
        (Monad.guard (not known) *> [dealing [Verb.Described] [Trigger.combatDamager] note (word <> whom) kind recipients])
          <> (Monad.guard (kind /= Just DamageKind.Combat) *> [dealing [Verb.Damager] [Trigger.combatDamager] note (word <> whom) kind recipients])
      mana =
        Verb.MkVerb
          { Verb.said = " is tapped for mana",
            Verb.of_ = every,
            Verb.slots = [Trigger.manaSource],
            Verb.noted = \s -> s {Scope.called = fmap Text.pack ["land", "permanent"] <> Scope.called s, Scope.befallen = [Trigger.manaSource]},
            Verb.make = \a -> tappedForMana PlayerRelation.AnyPlayer (case a of ActingPermanent.Self -> Filter.IsSource; ActingPermanent.Matching f -> f),
            Verb.match = fmap (\f -> if f == Filter.IsSource then ActingPermanent.Self else ActingPermanent.Matching f) . manaTapped
          }
      exploits =
        Verb.MkVerb
          { Verb.said = " exploits a creature",
            Verb.of_ = every,
            Verb.slots = [],
            Verb.noted = \s -> s {Scope.worded = [([Text.pack "the exploited creature"], SlotName.MkSlotName (Text.pack "thatExploitedCreature"))]},
            Verb.make = \a -> TriggerCondition.Exploits ExploitTrigger.defaultValue {ExploitTrigger.exploiter = a},
            Verb.match = \c -> case c of TriggerCondition.Exploits t -> Just (ExploitTrigger.exploiter t); _ -> Nothing
          }
      crews =
        Verb.MkVerb
          { Verb.said = " crews a Vehicle",
            Verb.of_ = every,
            Verb.slots = [],
            Verb.noted = \s -> s {Scope.worded = [([Text.pack "that Vehicle"], SlotName.MkSlotName (Text.pack "thatCrewedOrSaddled"))]},
            Verb.make = TriggerCondition.Crews . CrewRole.Crewer . CrewerTrigger.by TapKeyword.Crew,
            Verb.match = \c -> case c of TriggerCondition.Crews (CrewRole.Crewer t) | t == CrewerTrigger.by TapKeyword.Crew (CrewerTrigger.crewer t) -> Just (CrewerTrigger.crewer t); _ -> Nothing
          }
      becomesCrewed words_ role = Verb.MkVerb words_ [Verb.Itself] [] id (const (TriggerCondition.Crews role)) (const (Just ActingPermanent.Self))
      attackingYou = Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.You)
      attackingYours = Filter.Or [attackingYou, Filter.IsAttackingPlaneswalker PlayerRelation.You]
      -- CR 508.7a: whom it was declared attacking, not whom it attacks by now.
      against relation t =
        let among = Quantity.Count (Count.MkCount (Scope.Type.OverPlayers PlayerRef.Candidate) (Filter.IsPlayer (ControllerRelation.Related relation)) Aggregation.Members)
         in t {AttackerTrigger.target = AttackerTarget.PlayerWho (Condition.Compares (Compares.MkCompares among Comparison.AtLeast (Quantity.Literal 1)))}
      alone t = t {AttackerTrigger.company = AttackCompany.Alone AloneAmong.EveryAttacker}
   in Grammar.choice
        [ Befalling.befell
            ( [ attacks,
                attacked " attacks alone" every alone,
                attacked " attacks for the first time each turn" every (\t -> t {AttackerTrigger.frequency = TriggerFrequency.FirstTimeEachTurn}),
                Befalling.narrowed " attacks while saddled" [Verb.Itself] (Filter.HasDesignation Designation.Saddled) attacks,
                Befalling.narrowed " attacks you" [Verb.Described] attackingYou attacks,
                Befalling.narrowed " attacks enchanted player" [Verb.Described] (Filter.IsAttackingPlayer (ControllerRelation.NamedBySource SourcePlayer.Enchanted)) attacks,
                Befalling.narrowed " attacks you or a planeswalker you control" [Verb.Described] attackingYours attacks,
                (attacked " attacks one of your opponents" every (against PlayerRelation.Opponent)) {Verb.noted = \s -> (Verb.noted attacks s) {Scope.person = Just Trigger.thatPlayer}},
                (attacked " attacks a player" every (against PlayerRelation.AnyPlayer)) {Verb.noted = \s -> (Verb.noted attacks s) {Scope.person = Just Trigger.thatPlayer}},
                blocks,
                fought " becomes blocked" [Verb.Attached] BlockRole.Attacker Trigger.attackingCreature,
                unblocked,
                left " is put into your graveyard from the battlefield" [Verb.Itself, Verb.Described] [graveyard PlayerRelation.You],
                left " is put into an opponent's graveyard from the battlefield" [Verb.Described] [graveyard PlayerRelation.Opponent],
                left " dies or is put into exile from the battlefield" [Verb.Itself, Verb.Described] [graveyard PlayerRelation.AnyPlayer, to Zone.Exile PlayerRelation.AnyPlayer],
                either_ others attacks blocks,
                either_ others blocks {Verb.said = " blocks"} (fought " becomes blocked" [] BlockRole.Attacker Trigger.attackingCreature),
                either_ others arrives attacks,
                either_ others arrives dies,
                either_ [Verb.Itself] arrives turnedUp,
                either_ [Verb.Itself] arrives buried,
                either_ [Verb.Itself] arrives monstrous,
                either_ every attacks dies,
                acts " explores" every PermanentAction.Explore,
                acts " connives" every PermanentAction.Connive,
                acts " specializes" [Verb.Itself] PermanentAction.Specialize,
                acts " evolves" [Verb.Itself] PermanentAction.Evolve,
                acts " mutates" [Verb.Itself] PermanentAction.Mutate,
                acts " trains" [Verb.Itself] PermanentAction.Train,
                acts " phases in" [Verb.Itself] PermanentAction.PhaseIn,
                acts " phases out" [Verb.Itself] PermanentAction.PhaseOut,
                mana,
                exploits,
                crews,
                becomesCrewed " becomes crewed" (CrewRole.Vehicle TriggerFrequency.EveryTime),
                becomesCrewed " becomes crewed for the first time each turn" (CrewRole.Vehicle TriggerFrequency.FirstTimeEachTurn)
              ]
                <> fmap (uncurry bereft) losses
                <> targeted
                <> dealt
            ),
          Reference.laxly (Befalling.befell (fmap (uncurry bereftly) losses)),
          Befalling.noting (\s -> s {Scope.called = [Text.pack "source"]}) . Befalling.amounting . Befalling.about [Trigger.combatDamager] $
            Grammar.exactly ("a source deals damage to " <> Reference.self) (TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage ActingPermanent.Self Nothing Nothing) Batching.EachOccurrence False False 0 TriggerFrequency.EveryTime)),
          -- What a name of two people or more says of itself.
          Scope.rarely (Befalling.own "enters the battlefield" enters),
          Scope.rarely (Befalling.own "enter the battlefield" enters),
          Scope.rarely (Befalling.attacking (Befalling.own "attack" (TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue)))),
          Scope.rarely (Befalling.attacking (Befalling.own "enter or attack" (TriggerCondition.AnyOf [enters, TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue)]))),
          Scope.rarely (Befalling.departing Target.selfSlot (Befalling.about [Target.becameSlot, Target.selfSlot] (Grammar.exactly (Reference.self <> " die") (TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self))))),
          Scope.rarely (Befalling.amounting (Befalling.befalling (Befalling.own "deal combat damage to a player" (Befalling.deals ActingPermanent.Self (Just DamageKind.Combat) (Set.singleton (players PlayerRelation.AnyPlayer)))))),
          Befalling.attacking . Befalling.about [Target.selfSlot] $
            Grammar.embed
              (\c -> TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue {AttackerTrigger.while = Just c}))
              (\c -> case c of TriggerCondition.Attacks (AttackTrigger.Attacker t) -> AttackerTrigger.while t; _ -> Nothing)
              (Grammar.before (Reference.self <> " attacks while ") Condition.Syntax.condition),
          Befalling.noting (\s -> s {Scope.worded = [([Text.pack "that spell or ability"], Trigger.targetingObject)]}) . Befalling.about [] $
            Grammar.embed
              (\f -> TriggerCondition.BecomesTargeted BecomesTargetedTrigger.defaultValue {BecomesTargetedTrigger.subject = TargetedSubject.PlayerOrPermanent PlayerRelation.You (ActingPermanent.Matching f), BecomesTargetedTrigger.relation = PlayerRelation.Opponent})
              (\c -> case c of TriggerCondition.BecomesTargeted t | TargetedSubject.PlayerOrPermanent _ (ActingPermanent.Matching f) <- BecomesTargetedTrigger.subject t -> Just f; _ -> Nothing)
              (Grammar.before "you or " (Grammar.after (Cost.articled Noun.Permanent) " becomes the target of a spell or ability an opponent controls"))
        ]

performing :: PermanentAction.PermanentAction -> ActingPermanent.ActingPermanent -> PermanentActsTrigger.PermanentActsTrigger
performing action a =
  PermanentActsTrigger.MkPermanentActsTrigger
    { PermanentActsTrigger.acted = PermanentActed.MkPermanentActed {PermanentActed.action = action, PermanentActed.permanent = a, PermanentActed.revealed = Nothing, PermanentActed.spent = (), PermanentActed.payer = Nothing, PermanentActed.linked = Nothing},
      PermanentActsTrigger.batching = Batching.EachOccurrence
    }

-- | A permanent tapped for mana (CR 106.12a) by such a player.
tappedForMana :: PlayerRelation.PlayerRelation -> Noun.Conjunct -> TriggerCondition.TriggerCondition
tappedForMana relation f =
  TriggerCondition.TappedForMana
    TappedForManaTrigger.MkTappedForManaTrigger
      { TappedForManaTrigger.permanent = if f == Filter.HasAttached Filter.IsSource then TappedPermanent.Attached else TappedPermanent.Matching f,
        TappedForManaTrigger.player = relation,
        TappedForManaTrigger.mana = ManaSpecification.AnyMana
      }

manaTapped :: TriggerCondition.TriggerCondition -> Maybe Noun.Conjunct
manaTapped c = case c of
  TriggerCondition.TappedForMana t -> Just $ case TappedForManaTrigger.permanent t of
    TappedPermanent.Attached -> Filter.HasAttached Filter.IsSource
    TappedPermanent.Matching f -> f
  _ -> Nothing

-- | What several permanents or cards do at once, for which the ability triggers
-- once (CR 603.2c): "one or more tokens you control enter". A card put into a
-- graveyard from anywhere is no token, and one from a library or hand never is.
grouped :: Grammar TriggerCondition.TriggerCondition
grouped =
  let -- "That many" is how many of them did.
      numbering = Befalling.noting (\s -> s {Scope.much = Just (Quantity.BoundCount Target.becameSlot)}) . Befalling.about []
      phrase kind = Noun.phrase kind Oracle.Filter.Plural
      many = Grammar.before "one or more " (Noun.filtered (Grammar.choice [Grammar.before "other " (Reference.other (phrase Noun.Permanent)), phrase Noun.Permanent]))
      several literal build find = Grammar.embed build find (Grammar.after many literal)
      gone literal destinations =
        several
          literal
          (\f -> TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.permanent = LeavingPermanent.Matching f, LeavesTrigger.destinations = Set.fromList destinations, LeavesTrigger.batching = Batching.OneOrMore})
          (\c -> case c of TriggerCondition.Leaves t | LeavingPermanent.Matching f <- LeavesTrigger.permanent t -> Just f; _ -> Nothing)
      yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      attack f =
        let fs = Noun.conjuncts f
            mine = Foldable.elem yours fs
         in Befalling.attackersOf (if mine then PlayerRelation.You else PlayerRelation.AnyPlayer) (if mine then Batching.EachOccurrence else Batching.OneOrMore) 1 (Noun.conjunction (List.delete yours fs))
      onPlayer = Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.AnyPlayer)
      attackers c = case c of
        TriggerCondition.Attacks (AttackTrigger.Declaration t) -> do
          n <- DeclarationTrigger.attackers t
          Just (Noun.conjunction (Noun.conjuncts (AttackCount.filter n) <> (Monad.guard (DeclarationTrigger.player t == PlayerRelation.You) *> [yours])))
        _ -> Nothing
      buried =
        let owned relation = Filter.HeldBy Holder.Owner (ControllerRelation.Related relation)
            put batching (_, whose) (_, from) f =
              TriggerCondition.PutIntoZone
                (PutIntoZoneTrigger.self Zone.Graveyard)
                  { PutIntoZoneTrigger.card = ActingPermanent.Matching (Noun.conjunction (Noun.conjuncts f <> extra whose from)),
                    PutIntoZoneTrigger.from = from,
                    PutIntoZoneTrigger.batching = batching
                  }
            extra whose from = (Monad.guard (Foldable.notElem from [library, unseen]) *> [Filter.IsCard]) <> foldMap (pure . owned) whose
            found (_, whose) (_, from) c = case c of
              TriggerCondition.PutIntoZone t
                | ActingPermanent.Matching f <- PutIntoZoneTrigger.card t,
                  Foldable.all (\g -> Foldable.elem g (Noun.conjuncts f)) (extra whose from) ->
                    Just (Noun.conjunction (Noun.conjuncts f List.\\ extra whose from))
              _ -> Nothing
            places = (,) <$> [("your graveyard", Just PlayerRelation.You), ("an opponent's graveyard", Just PlayerRelation.Opponent), ("a graveyard", Nothing)] <*> [("anywhere", Set.empty), ("anywhere other than the battlefield", Set.fromList [Zone.Library, Zone.Hand, Zone.Stack, Zone.Exile, Zone.Command, Zone.Ante]), ("your library", library), ("your library or hand", unseen)]
            library = Set.singleton Zone.Library
            unseen = Set.fromList [Zone.Library, Zone.Hand]
            -- "That player" is whose graveyard it is.
            owner p = Befalling.noting (\s -> if snd (fst p) == Just PlayerRelation.Opponent then s {Scope.whom = Just (PlayerRef.HolderOfBound Holder.Owner Hop.Itself Target.becameSlot)} else s)
            tail_ (whose, from) = fst whose <> " from " <> fst from
            placed_ batching verb cards = Grammar.choice (fmap (\p -> (if batching == Batching.EachOccurrence then owner p else id) $ Grammar.embed (uncurry (put batching) p) (uncurry found p) (Grammar.after cards (verb <> tail_ p))) places)
         in Grammar.choice
              [ numbering (placed_ Batching.OneOrMore " are put into " (Grammar.before "one or more " (Noun.filtered (phrase Noun.Card)))),
                Befalling.noting (\s -> s {Scope.called = [Text.pack "card"]}) (Befalling.about [Target.becameSlot] (placed_ Batching.EachOccurrence " is put into " (Cost.articled Noun.Card)))
              ]
   in Grammar.choice
        [ numbering $
            Grammar.choice
              [ several
                  " enter"
                  (\f -> TriggerCondition.Enters (EntersTrigger.matching f) {EntersTrigger.batching = Batching.OneOrMore})
                  (\c -> case c of TriggerCondition.Enters t | ActingPermanent.Matching f <- EntersTrigger.permanent t -> Just f; _ -> Nothing),
                gone " die" [OwnedZone.MkOwnedZone {OwnedZone.zone = Zone.Graveyard, OwnedZone.owner = PlayerRelation.AnyPlayer}],
                gone " leave the battlefield" []
              ],
          Befalling.massing (several " attack" attack attackers),
          Befalling.massing (several " attack one or more players" (attack . Noun.conjunction . (<> [onPlayer]) . Noun.conjuncts) (fmap (Noun.conjunction . List.delete onPlayer . Noun.conjuncts) . attackers)),
          Befalling.massing . Befalling.befalling $
            several
              " attack a player"
              (TriggerCondition.Attacks . AttackTrigger.Attacked . AttackedTrigger.MkAttackedTrigger (Just PlayerRelation.You) (AttackedSubject.Related PlayerRelation.AnyPlayer (Set.singleton AttackTargetKind.OfPlayer)) . Just . AttackCount.MkAttackCount AttackMeasure.Creatures 1 . Noun.conjunction . List.delete yours . Noun.conjuncts)
              (\c -> case c of TriggerCondition.Attacks (AttackTrigger.Attacked t) -> fmap (\n -> Noun.conjunction (Noun.conjuncts (AttackCount.filter n) <> [yours])) (AttackedTrigger.attackers t); _ -> Nothing),
          buried
        ]

-- | What a player attacks with, and whom (CR 508.3).
declared :: Grammar TriggerCondition.TriggerCondition
declared =
  let phrase = Noun.phrase Noun.Permanent Oracle.Filter.Plural
      least = Grammar.after (Grammar.choice [Grammar.exactly "one" 1, Number.several]) " or more "
      subject = Noun.filtered (Grammar.choice [Grammar.before "other " (Reference.other phrase), phrase])
      whom attacker attacked = TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger attacker attacked Nothing))
      onPlayer = Set.singleton AttackTargetKind.OfPlayer
      related relation = AttackedSubject.Related relation onPlayer
      enchanted = AttackedSubject.NamedBySource SourcePlayer.Enchanted onPlayer
   in Grammar.choice
        [ Befalling.massing (Grammar.exactly "you attack with your commander" (Befalling.attackersOf PlayerRelation.You Batching.EachOccurrence 1 Noun.commander)),
          Befalling.massing $
            Grammar.embed
              (uncurry (Befalling.attackersOf PlayerRelation.You Batching.EachOccurrence))
              (\c -> case c of TriggerCondition.Attacks (AttackTrigger.Declaration t) | Just n <- DeclarationTrigger.attackers t -> Just (toInteger (AttackCount.floor n), AttackCount.filter n); _ -> Nothing)
              (Grammar.before "you attack with " (Grammar.both least subject)),
          Grammar.embed
            (\c -> TriggerCondition.Attacks (AttackTrigger.Declaration (DeclarationTrigger.MkDeclarationTrigger PlayerRelation.You Nothing TriggerFrequency.EveryTime (Just c) Batching.EachOccurrence)))
            (\c -> case c of TriggerCondition.Attacks (AttackTrigger.Declaration t) -> DeclarationTrigger.while t; _ -> Nothing)
            (Grammar.before "you attack while " Condition.Syntax.condition),
          Befalling.befalling (Grammar.exactly "you attack a player" (whom (Just PlayerRelation.You) (related PlayerRelation.AnyPlayer))),
          Grammar.exactly "one or more creatures attack you" (whom Nothing (related PlayerRelation.You)),
          Befalling.befalling (Grammar.exactly "enchanted player is attacked" (whom Nothing enchanted)),
          Befalling.assailed (Grammar.exactly "a player attacks enchanted player with one or more creatures" (whom (Just PlayerRelation.AnyPlayer) enchanted)),
          Befalling.assailed (Befalling.befalling (Grammar.exactly "a player attacks one of your opponents" (whom (Just PlayerRelation.AnyPlayer) (related PlayerRelation.Opponent))))
        ]

-- | Counters put on a permanent (CR 122.6).
placed :: Grammar TriggerCondition.TriggerCondition
placed =
  let kinds = Grammar.embed WhichCounters.OfKind (\k -> case k of WhichCounters.OfKind x -> Just x; WhichCounters.OfAnyKind -> Nothing) CounterWord.counterKind
      several = Grammar.choice [Grammar.after kinds " counters", Grammar.exactly "counters" WhichCounters.OfAnyKind]
      holder f = CounterHolder.Permanent f Nothing
      itself :: Grammar Noun.Conjunct
      itself = Befalling.noting (\s -> s {Scope.antecedent = [Target.selfSlot], Scope.befallen = []}) (Grammar.exactly Reference.self Filter.IsSource)
      other = Befalling.describing [Target.becameSlot] (Grammar.admitting (\_ f -> f /= Filter.IsSource) (Cost.articled Noun.Permanent))
      often = Grammar.choice [Grammar.exactly "" TriggerFrequency.EveryTime, Grammar.exactly " for the first time each turn" TriggerFrequency.FirstTimeEachTurn]
      -- The first counters put on it in the turn, which no later ones change.
      initial kind f =
        TriggerCondition.CountersChange
          CounterTrigger.MkCounterTrigger
            { CounterTrigger.kind = Right kind,
              CounterTrigger.motion = CounterMotion.Put PlayerRelation.AnyPlayer,
              CounterTrigger.holder = holder f,
              CounterTrigger.threshold = Nothing,
              CounterTrigger.grouping = CounterGrouping.EachPermanent,
              CounterTrigger.frequency = TriggerFrequency.FirstTimeEachTurn,
              CounterTrigger.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)
            }
      put grouping relation headed =
        Grammar.embed
          ( \((kind, f), frequency) ->
              TriggerCondition.CountersChange
                CounterTrigger.MkCounterTrigger
                  { CounterTrigger.kind = Right kind,
                    CounterTrigger.motion = CounterMotion.Put relation,
                    CounterTrigger.holder = holder f,
                    CounterTrigger.threshold = Nothing,
                    CounterTrigger.grouping = grouping,
                    CounterTrigger.frequency = frequency,
                    CounterTrigger.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)
                  }
          )
          ( \c -> case c of
              TriggerCondition.CountersChange t
                | Right kind <- CounterTrigger.kind t,
                  CounterHolder.Permanent f _ <- CounterTrigger.holder t ->
                    Just ((kind, f), CounterTrigger.frequency t)
              _ -> Nothing
          )
          (Grammar.both (Grammar.both headed (Grammar.choice [itself, other])) often)
   in Grammar.choice
        [ Befalling.amounting (put CounterGrouping.EachPermanent PlayerRelation.AnyPlayer (Grammar.before "one or more " (Grammar.after several " are put on "))),
          Befalling.amounting (put CounterGrouping.EachPermanent PlayerRelation.You (Grammar.before "you put one or more " (Grammar.after several " on "))),
          -- CR 122.6: the one that brings them to so many.
          Befalling.about [Target.selfSlot] $
            Grammar.embed
              ( \(n, kind) ->
                  TriggerCondition.CountersChange
                    CounterTrigger.MkCounterTrigger
                      { CounterTrigger.kind = Right kind,
                        CounterTrigger.motion = CounterMotion.Put PlayerRelation.AnyPlayer,
                        CounterTrigger.holder = CounterHolder.Self,
                        CounterTrigger.threshold = Just n,
                        CounterTrigger.grouping = CounterGrouping.EachPermanent,
                        CounterTrigger.frequency = TriggerFrequency.EveryTime,
                        CounterTrigger.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)
                      }
              )
              (\c -> case c of TriggerCondition.CountersChange t | Right kind <- CounterTrigger.kind t -> fmap (flip (,) kind) (CounterTrigger.threshold t); _ -> Nothing)
              -- Lore counters are chapters' (CR 715.2b), said by their numbers.
              (Grammar.admitting (const ((/= WhichCounters.OfKind CounterKind.Lore) . snd)) (Grammar.before "the " (Grammar.both (Grammar.after nth " ") (Grammar.after kinds (" counter is put on " <> Reference.self))))),
          put CounterGrouping.EachCounter PlayerRelation.AnyPlayer (Grammar.before "a " (Grammar.after kinds " counter is put on ")),
          Scope.rarely . Grammar.mentioning ", if it's the first time " . Befalling.amounting . Grammar.choice $ do
            (words_, kind) <- [("counters", WhichCounters.OfAnyKind), ("+1/+1 counters", WhichCounters.OfKind CounterKind.PlusOnePlusOne)]
            (noun, isCreature) <- [("creature", True), ("permanent", False)]
            [ Grammar.embed
                (initial kind)
                (\c -> case c of TriggerCondition.CountersChange t | CounterHolder.Permanent f _ <- CounterTrigger.holder t -> Just f; _ -> Nothing)
                (Grammar.before ("one or more " <> words_ <> " are put on ") (Grammar.after (Grammar.admitting (\_ f -> isCreature == Foldable.elem (Filter.HasCardType CardType.Creature) (Noun.conjuncts f)) other) (", if it's the first time " <> words_ <> " have been put on that " <> noun <> " this turn")))
              ],
          put CounterGrouping.EachCounter PlayerRelation.You (Grammar.before "you put a " (Grammar.choice [Grammar.after kinds " counter on ", Grammar.exactly "counter on " WhichCounters.OfAnyKind]))
        ]

-- | What a player does to a permanent: "you exert a creature", "a player taps a
-- land for mana".
deeds :: Grammar TriggerCondition.TriggerCondition
deeds =
  let yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      tapping relation verb =
        Reference.noting (\c s -> s {Scope.called = Text.pack "permanent" : foldMap Noun.callings (manaTapped c)}) . Befalling.about [Trigger.manaSource] $
          Grammar.embed (tappedForMana relation) manaTapped (Grammar.before verb (Grammar.after (Cost.articled Noun.Permanent) " for mana"))
      -- What you exert or visit is yours.
      mine verb action =
        Grammar.embed
          (\f -> TriggerCondition.PermanentActs (performing action (ActingPermanent.Matching (Noun.conjunction (Noun.conjuncts f <> [yours])))))
          (\c -> case c of TriggerCondition.PermanentActs t | ActingPermanent.Matching f <- PermanentActed.permanent (PermanentActsTrigger.acted t) -> Just (Noun.conjunction (List.delete yours (Noun.conjuncts f))); _ -> Nothing)
          (Befalling.describing [Target.becameSlot] (Grammar.before verb (Cost.articled Noun.Permanent)))
   in Grammar.choice
        [ tapping PlayerRelation.You "you tap ",
          Befalling.befalling (tapping PlayerRelation.AnyPlayer "a player taps "),
          Befalling.befalling (tapping PlayerRelation.Opponent "an opponent taps "),
          Befalling.about [Target.selfSlot] (Grammar.exactly ("you tap " <> Reference.self <> " for mana") (tappedForMana PlayerRelation.You Filter.IsSource)),
          mine "you exert " PermanentAction.Exert,
          mine "you visit " PermanentAction.Visit
        ]

-- | The source becoming attached or unattached (CR 701.3).
attaching :: Grammar TriggerCondition.TriggerCondition
attaching =
  let changes direction = TriggerCondition.AttachmentChanges . AttachmentTrigger.MkAttachmentTrigger AttachmentEnd.Attachment direction
   in Grammar.choice
        [ Grammar.embed
            (changes AttachDirection.Attaches)
            (\c -> case c of TriggerCondition.AttachmentChanges t -> Just (AttachmentTrigger.other t); _ -> Nothing)
            (Grammar.before (Reference.self <> " becomes attached to ") (Befalling.describing [Target.hostSlot] (Cost.articled Noun.Permanent))),
          Befalling.noting (\s -> s {Scope.called = [Text.pack "permanent"]}) . Befalling.about [Trigger.formerHost] $ Grammar.exactly (Reference.self <> " becomes unattached from a permanent") (changes AttachDirection.Unattaches (Filter.And []))
        ]

-- | A spell cast with something said of it after its description, or cast or
-- copied (CR 707.10).
casting :: Grammar TriggerCondition.TriggerCondition
casting = castingAs False

-- | "You next cast an instant or sorcery spell", of the one time a delayed ability
-- triggers (CR 603.7b).
nextCast :: Grammar TriggerCondition.TriggerCondition
nextCast = castingAs True

-- | "When you next cast an instant or sorcery spell this turn" (CR 603.7b).
next_ :: Grammar Time.Moment
next_ =
  let next = (Onset.Immediately, Just (Duration.UntilUsed Nothing WhileLimit.UntilEndOfTurn))
   in Grammar.embed ((,) next) (\(when_, c) -> Monad.guard (when_ == next) *> Just c) (Grammar.before "when " (Grammar.after (Grammar.choice [nextCast, Conduct.soonest]) " this turn, "))

-- | "Whenever a creature dies this turn", "until your next turn, whenever a
-- creature attacks you": an event watched for so long (CR 603.7b).
watching :: Grammar Time.Moment
watching =
  let event = Grammar.choice [Befalling.opening "whenever " "when " (Grammar.choice [recurring, Fighting.foretold]), Befalling.opening "when " "whenever " (Grammar.choice [once, Event.foretold])]
      -- The first such spell of the turn, whenever it began to be watched for.
      foremost c = case c of
        TriggerCondition.SpellCast t | Maybe.isNothing (SpellCast.ordinal t) -> Just (TriggerCondition.SpellCast t {SpellCast.ordinal = Just 1})
        _ -> Nothing
      whichever c = case c of
        TriggerCondition.SpellCast t | SpellCast.ordinal t == Just 1 -> Just (TriggerCondition.SpellCast t {SpellCast.ordinal = Nothing})
        _ -> Nothing
      lasting duration = Grammar.embed ((,) (Onset.Immediately, Just duration)) (\(when_, c) -> Monad.guard (when_ == (Onset.Immediately, Just duration)) *> Just c)
   in Grammar.choice
        [ lasting Duration.UntilEndOfTurn (Grammar.after event " this turn, "),
          lasting Duration.UntilEndOfTurn (Grammar.before "until end of turn, " (Grammar.after event ", ")),
          Scope.rarely (lasting Duration.UntilEndOfTurn (Grammar.before "this turn, " (Grammar.after event ", "))),
          lasting Duration.UntilEndOfTurn (Grammar.partial foremost whichever (Grammar.after event " for the first time this turn, ")),
          lasting Duration.UntilEndOfCombat (Grammar.after event " this combat, "),
          lasting (Duration.UntilNextTurnOf (PlayerRef.Relative PlayerRelation.You)) (Grammar.before "until your next turn, " (Grammar.after event ", ")),
          Grammar.embed ((,) (Onset.Immediately, Nothing)) (\(when_, c) -> Monad.guard (when_ == (Onset.Immediately, Nothing)) *> Just c) (Grammar.before "when " (Grammar.after playedSo ", ")),
          lasting Duration.UntilEndOfTurn (Grammar.exactly "at the beginning of each combat this turn, " (TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Combat CombatStep.BeginningOfCombat) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))))),
          -- CR 701.19a.
          lasting Duration.UntilEndOfTurn (Grammar.before "when " (Grammar.admitting (\s _ -> Scope.antecedent s == [Target.selfSlot]) (Grammar.exactly "it regenerates this way, " TriggerCondition.SelfRegenerates))),
          -- What the words before prevent this turn.
          lasting Duration.UntilEndOfTurn (Grammar.after prevented " this turn, "),
          lasting Duration.UntilEndOfTurn (Grammar.after prevented ", ")
        ]

-- | "When you play a card this way", of one exiled that you may play (CR 701.18a).
playedSo :: Grammar TriggerCondition.TriggerCondition
playedSo =
  let played slot =
        TriggerCondition.AnyOf
          [ TriggerCondition.SpellCast (SpellCast.matching (Filter.And [Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You), Filter.IsBound slot])),
            TriggerCondition.PlayerPlaysLand PlaysLand.MkPlaysLand {PlaysLand.player = PlayerRelation.You, PlaysLand.from = Just Zone.Exile, PlaysLand.filter = Filter.IsBound slot, PlaysLand.thisWay = False}
          ]
      named s = Grammar.choice (foldMap (\pile -> Monad.guard (Scope.act pile == Scope.Exiled) *> [Grammar.exactly "you play a card this way" (played (Scope.cards pile))]) (Scope.pile s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["you play a card this way"], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s c -> Grammar.render (named s) s c}

-- | "Whenever damage from a creature is prevented this way" (CR 615.13).
prevented :: Grammar TriggerCondition.TriggerCondition
prevented =
  let match c = case c of
        TriggerCondition.SelfPreventsDamage f -> Just f
        _ -> Nothing
      battlefield = Filter.IsInZone Zone.Battlefield
      from g = Grammar.before "damage from " (Grammar.after g " is prevented this way")
      onto f = Noun.conjunction (Noun.conjuncts f <> [battlefield])
      off f = Monad.guard (Foldable.elem battlefield (Noun.conjuncts f)) *> Just (Noun.conjunction (List.delete battlefield (Noun.conjuncts f)))
      dealt nouns = Befalling.noting (\s -> s {Scope.antecedent = [], Scope.befallen = [damageSource], Scope.called = fmap Text.pack nouns})
      event =
        Befalling.amounting . Grammar.embed TriggerCondition.SelfPreventsDamage match . Grammar.choice $
          [ dealt ["source"] (Grammar.exactly "damage is prevented this way" (Filter.And [])),
            dealt [] (Grammar.partial (Just . onto) off (from (Cost.articled Noun.Permanent))),
            dealt ["source"] (from (Cost.articled Noun.Source))
          ]
   in Grammar.choice [Befalling.opening "whenever " "when " event]

-- | The slot the engine binds the source of damage prevented to, which this layer
-- cannot import.
damageSource :: SlotName.SlotName
damageSource = SlotName.MkSlotName (Text.pack "thatDamageSource")

castingAs :: Bool -> Grammar TriggerCondition.TriggerCondition
castingAs soonest =
  let everyTurn = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)
      battlefield = Filter.IsInZone Zone.Battlefield
      pile = Filter.HeldBy Holder.CastFromPile (ControllerRelation.Related PlayerRelation.You)
      onto f = Noun.conjunction (battlefield : Noun.conjuncts f)
      off f = Monad.guard (Foldable.elem battlefield (Noun.conjuncts f)) *> Just (Noun.conjunction (List.delete battlefield (Noun.conjuncts f)))
      asking literal f = Grammar.exactly literal ([f], (everyTurn, Nothing))
      -- "It" is then the source, or no one thing, and "that spell" the spell.
      -- "Those creatures", the ones the spell targets.
      onThose f s = s {Scope.gathered = Just (Noun.conjunction (Filter.IsBound (SlotName.MkSlotName (Text.pack "thatSpellsTargets")) : Noun.conjuncts f))}
      aimed it = Befalling.noting (\s -> s {Scope.antecedent = it, Scope.befallen = [Trigger.castSpell]})
      during literal relation = Grammar.exactly literal ([], (TurnScope.PlayersTurn (PlayerRef.Relative relation), Nothing))
      from literal extra zone = Grammar.exactly literal (extra, (everyTurn, Just zone))
      -- What a description of the spell does not say.
      isExtra f = case f of
        Filter.TargetsSource -> True
        Filter.TargetsMatching _ -> True
        Filter.TargetsOnlyOne _ -> True
        Filter.Or _ -> Reference.isAim f
        Filter.ManaCostHasSymbol _ -> True
        Filter.HasInsetFrame _ -> True
        Filter.Paid _ -> True
        Filter.HasKeywordFamily KeywordFamily.Convoke -> True
        Filter.HasKeyword Keyword.Flash -> True
        _ -> Foldable.elem f [pile, theirs_, elsewhere, stolen, targeting Comparison.AtLeast, targeting Comparison.Exactly]
      -- Cast by the player whose zone it was cast from.
      theirs_ = Filter.ControllerIs Holder.CastFromPile
      targeting comparison = Filter.Measures (Measures.MkMeasures Measure.TargetCount comparison (Operand.Literal 1))
      color = Grammar.spelled [(Text.pack "white", Color.White), (Text.pack "blue", Color.Blue), (Text.pack "black", Color.Black), (Text.pack "red", Color.Red), (Text.pack "green", Color.Green)]
      -- CR 601.2a: from any other zone, or another player's hand.
      elsewhere = Filter.Not (Filter.And [Filter.WasCastFrom (Just Zone.Hand), Filter.ControllerIs Holder.CastFromPile])
      stolen = Filter.Not (Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You))
      zoned :: PlayerRelation.PlayerRelation -> Grammar ([Noun.Conjunct], (TurnScope.TurnScope, Maybe Zone.Zone))
      zoned relation =
        Grammar.choice $
          [ aimed [Target.selfSlot] (asking (" that targets " <> Reference.self) Filter.TargetsSource),
            aimed [Target.selfSlot] (asking (" that targets only " <> Reference.self) (Filter.TargetsOnlyOne Filter.IsSource)),
            aimed [] $
              Grammar.partial
                (\f -> Just ([Filter.TargetsMatching (onto f)], (everyTurn, Nothing)))
                (\(fs, rest) -> case fs of [Filter.TargetsMatching f] | rest == (everyTurn, Nothing) -> off f; _ -> Nothing)
                (Grammar.before " that targets " (Grammar.choice [Cost.articled Noun.Permanent, Reference.noting onThose (Grammar.before "one or more " (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)))])),
            aimed [] $
              Grammar.partial
                (\f -> Just ([f], (everyTurn, Nothing)))
                (\(fs, rest) -> case fs of [f] | rest == (everyTurn, Nothing) -> Just f; _ -> Nothing)
                (Grammar.before " that targets " Retargeting.aimedAtEither),
            aimed [] $
              Grammar.partial
                (\f -> Just ([Filter.TargetsOnlyOne (onto f)], (everyTurn, Nothing)))
                (\(fs, rest) -> case fs of [Filter.TargetsOnlyOne f] | rest == (everyTurn, Nothing) -> off f; _ -> Nothing)
                (Grammar.before " that targets only a single " (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Singular))),
            Befalling.noting (\s -> s {Scope.variable = Just (Quantity.InSlot Trigger.castSpellX)}) (asking " with {X} in its mana cost" (Filter.ManaCostHasSymbol ManaSymbolKind.VariableSymbol)),
            asking " with hybrid mana in its mana cost" (Filter.ManaCostHasSymbol ManaSymbolKind.HybridSymbol),
            asking " that has an Adventure" (Filter.HasInsetFrame Layout.Adventure),
            asking " that has convoke" (Filter.HasKeywordFamily KeywordFamily.Convoke),
            asking " that has flash" (Filter.HasKeyword Keyword.Flash),
            -- CR 115.1.
            asking " with one or more targets" (targeting Comparison.AtLeast),
            asking " with a single target" (targeting Comparison.Exactly),
            Grammar.partial
              (\(a, b) -> Monad.guard (a /= b) *> Just ([Filter.HasColor a, Filter.HasColor b], (everyTurn, Nothing)))
              (\(fs, rest) -> case fs of [Filter.HasColor a, Filter.HasColor b] | rest == (everyTurn, Nothing) -> Just (a, b); _ -> Nothing)
              (Grammar.before " that's both " (Grammar.both (Grammar.after color " and ") color)),
            during " during an opponent's turn" PlayerRelation.Opponent,
            during " during your turn" PlayerRelation.You,
            from " from exile" [] Zone.Exile
          ]
            <> ( Monad.guard (relation == PlayerRelation.You)
                   *> [ asking " you don't own" stolen,
                        -- CR 702.185a.
                        asking " for its warp cost" (Filter.Paid (KeywordDesignator.OfFamily KeywordFamily.Warp)),
                        asking " from anywhere other than your hand" elsewhere,
                        from " from your hand" [pile] Zone.Hand,
                        from " from your library" [pile] Zone.Library,
                        from " from your graveyard" [pile] Zone.Graveyard
                      ]
               )
            <> (Monad.guard (relation == PlayerRelation.AnyPlayer) *> [from " from a graveyard" [] Zone.Graveyard])
            <> (Monad.guard (relation /= PlayerRelation.You) *> [from " from their hand" [theirs_] Zone.Hand])
            <> (Monad.guard (relation == PlayerRelation.Opponent) *> [asking " from anywhere other than their hand" elsewhere])
      kicked = Filter.Paid (KeywordDesignator.OfFamily KeywordFamily.Kicker)
      cast relation copies g =
        let theirs = Monad.guard (relation /= PlayerRelation.AnyPlayer) *> [Filter.HeldBy Holder.Controller (ControllerRelation.Related relation)]
            build (f, (fs, (scope, zone))) = TriggerCondition.SpellCast (SpellCast.matching (Noun.conjunction (Noun.conjuncts f <> theirs <> fs))) {SpellCast.scope = scope, SpellCast.zone = zone, SpellCast.copies = copies}
            find c = case c of
              TriggerCondition.SpellCast t
                | ActingPermanent.Matching f <- SpellCast.spell t,
                  (extra, plain) <- List.partition (\h -> isExtra h || (isColor h && 1 < Foldable.length (filter isColor (Noun.conjuncts f)))) (Noun.conjuncts f List.\\ theirs) ->
                    Just (Noun.conjunction plain, (extra, (SpellCast.scope t, SpellCast.zone t)))
              _ -> Nothing
            isColor h = case h of Filter.HasColor _ -> True; _ -> False
            -- The same conjuncts, in whatever order the data has them.
            same a b = case (a, b) of
              (TriggerCondition.SpellCast x, TriggerCondition.SpellCast y)
                | ActingPermanent.Matching f <- SpellCast.spell x,
                  ActingPermanent.Matching h <- SpellCast.spell y ->
                    x {SpellCast.spell = ActingPermanent.Self} == y {SpellCast.spell = ActingPermanent.Self} && Foldable.null (Noun.conjuncts f List.\\ Noun.conjuncts h) && Foldable.null (Noun.conjuncts h List.\\ Noun.conjuncts f)
              _ -> False
            -- What the words after the description made of it stands.
            settled s = s {Scope.called = [Text.pack "spell"], Scope.antecedent = if Scope.befallen s == [Trigger.castSpell] then Scope.antecedent s else [Trigger.castSpell], Scope.befallen = [Trigger.castSpell]}
         in Befalling.noting settled $
              Grammar.partial (Just . build) (\c -> Monad.mfilter (same c . build) (find c)) g
      plainly :: Grammar Noun.Conjunct -> Grammar (Noun.Conjunct, ([Noun.Conjunct], (TurnScope.TurnScope, Maybe Zone.Zone)))
      plainly = Grammar.partial (\f -> Just (f, ([], (everyTurn, Nothing)))) (\(f, rest) -> Monad.guard (rest == ([], (everyTurn, Nothing))) *> Just f)
      -- "An Equipment spell or a spell that targets ~" says it of the last alone.
      spell = Cost.single Noun.Spell
      soon = Grammar.before "you next cast " (cast PlayerRelation.You Copies.NoCopies (Grammar.choice [plainly spell, Grammar.both spell (zoned PlayerRelation.You)]))
   in if soonest
        then soon
        else
          Grammar.choice
            [ Grammar.before "you cast " (cast PlayerRelation.You Copies.NoCopies (Grammar.both spell (zoned PlayerRelation.You))),
              Befalling.befalling (Grammar.before "an opponent casts " (cast PlayerRelation.Opponent Copies.NoCopies (Grammar.both spell (zoned PlayerRelation.Opponent)))),
              Befalling.befalling (Grammar.before "a player casts " (cast PlayerRelation.AnyPlayer Copies.NoCopies (Grammar.both spell (zoned PlayerRelation.AnyPlayer)))),
              -- CR 702.33d.
              cast PlayerRelation.You Copies.NoCopies (Grammar.exactly "you cast a kicked spell" (Filter.And [], ([kicked], (everyTurn, Nothing)))),
              Grammar.before "you cast or copy " (cast PlayerRelation.You Copies.AlsoCopies (plainly spell)),
              Befalling.befalling (Grammar.before "an opponent casts or copies " (cast PlayerRelation.Opponent Copies.AlsoCopies (plainly spell)))
            ]

-- | More that you do, and what you become.
doing :: Grammar TriggerCondition.TriggerCondition
doing =
  let you = ControllerRelation.Related PlayerRelation.You
      everyTurn = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)
      nothing = Befalling.noting (\s -> s {Scope.antecedent = [], Scope.befallen = []})
      -- "It" is the land or the spell, which one slot holds.
      played_ = Befalling.noting (\s -> s {Scope.called = [Text.pack "card"]}) . Befalling.about [Trigger.castSpell]
      land = Filter.HasCardType CardType.Land
      -- "An Island" is a land (CR 205.3i).
      landed = Foldable.any (\g -> case g of Filter.HasSubtype t -> Foldable.elem t [Subtype.Listed ListedSubtype.Plains, Subtype.Listed ListedSubtype.Island, Subtype.Listed ListedSubtype.Swamp, Subtype.Listed ListedSubtype.Mountain, Subtype.Listed ListedSubtype.Forest, Subtype.Listed ListedSubtype.Desert]; _ -> False) . Noun.conjuncts
      played = playedBy PlayerRelation.You
      playedBy relation from f = TriggerCondition.PlayerPlaysLand PlaysLand.MkPlaysLand {PlaysLand.player = relation, PlaysLand.from = from, PlaysLand.filter = f, PlaysLand.thisWay = False}
      cast zone f = TriggerCondition.SpellCast (SpellCast.matching f) {SpellCast.zone = zone}
      yours = Filter.HeldBy Holder.Controller you
      -- "An Island", "another land"; "a land" is said with the rest.
      lands = Grammar.choice [nothing (landing PlayerRelation.You "you play "), Befalling.befalling (landing PlayerRelation.AnyPlayer "a player plays ")]
      landing relation who =
        Grammar.partial
          (\f -> let fs = Noun.conjuncts f in Monad.guard (fs /= [land] && (Foldable.elem land fs || landed f)) *> Just (playedBy relation Nothing (Noun.conjunction (List.delete land fs))))
          ( \c -> case c of
              TriggerCondition.PlayerPlaysLand t | c == playedBy relation Nothing (PlaysLand.filter t), PlaysLand.filter t /= Filter.And [] -> let f = PlaysLand.filter t in Just (if landed f then f else Noun.conjunction (Noun.conjuncts f <> [land]))
              _ -> Nothing
          )
          (Grammar.before who (Cost.articled Noun.Permanent))
      -- CR 601.1a: played or cast, a card and no copy of one.
      card zone = TriggerCondition.AnyOf [played zone (Filter.And []), cast zone (Filter.And [Filter.IsCard, yours])]
      legendary = Filter.HasSupertype (Supertype.Listed ListedSupertype.Legendary)
      -- CR 111.2: a token is created under its owner's control.
      created batching f = TriggerCondition.Enters (EntersTrigger.matching (Noun.conjunction (Noun.conjuncts f <> [owned]))) {EntersTrigger.created = True, EntersTrigger.batching = batching}
      owned = Filter.HeldBy Holder.Owner you
      creating batching g =
        Grammar.partial
          (\f -> Monad.guard (Foldable.elem Filter.IsToken (Noun.conjuncts f)) *> Just (created batching f))
          (\c -> case c of TriggerCondition.Enters t | ActingPermanent.Matching f <- EntersTrigger.permanent t -> Monad.mfilter ((== c) . created batching) (Just (Noun.conjunction (List.delete owned (Noun.conjuncts f)))); _ -> Nothing)
          (Grammar.before "you create " g)
      paying t = t {PermanentActsTrigger.acted = (PermanentActsTrigger.acted t) {PermanentActed.payer = Just PlayerRelation.You}}
      tapping batching g =
        Grammar.embed
          (TriggerCondition.BecomesTapState . tapped batching)
          (\c -> case c of TriggerCondition.BecomesTapState t | ActingPermanent.Matching f <- BecomesTapState.actor t -> Monad.mfilter ((== t) . tapped batching) (Just f); _ -> Nothing)
          (Grammar.before "you tap " g)
      tapped batching f = BecomesTapState.MkBecomesTapState {BecomesTapState.status = TapState.Tapped, BecomesTapState.actor = ActingPermanent.Matching f, BecomesTapState.batching = batching, BecomesTapState.paying = Nothing, BecomesTapState.tapper = Just PlayerRelation.You, BecomesTapState.cause = Nothing, BecomesTapState.while = Nothing}
      energized turn = TriggerCondition.CountersChange CounterTrigger.MkCounterTrigger {CounterTrigger.kind = Left PlayerCounterKind.Energy, CounterTrigger.motion = CounterMotion.Put PlayerRelation.AnyPlayer, CounterTrigger.holder = CounterHolder.Permanent (Filter.Or []) (Just PlayerRelation.You), CounterTrigger.threshold = Nothing, CounterTrigger.grouping = CounterGrouping.EachPermanent, CounterTrigger.frequency = TriggerFrequency.EveryTime, CounterTrigger.scope = turn}
      -- What targets you, which "that spell or ability" then is.
      targeted = do
        (what, kinds) <- [("spell or ability", [minBound .. maxBound]), ("spell", [StackObjectKind.Spell])]
        (whose, relation) <- [("", PlayerRelation.AnyPlayer), (" an opponent controls", PlayerRelation.Opponent)]
        [ Befalling.noting (\s -> s {Scope.antecedent = [], Scope.befallen = [], Scope.person = if relation == PlayerRelation.Opponent then Just Trigger.thatPlayer else Nothing, Scope.whom = Nothing, Scope.worded = [([Text.pack ("that " <> what)], Trigger.targetingObject)]}) $
            Grammar.exactly ("you become the target of a " <> what <> whose) (TriggerCondition.BecomesTargeted BecomesTargetedTrigger.defaultValue {BecomesTargetedTrigger.subject = TargetedSubject.Player PlayerRelation.You, BecomesTargetedTrigger.relation = relation, BecomesTargetedTrigger.kinds = Set.fromList kinds})
          ]
      -- CR 123.3.
      placing kinds f = TriggerCondition.PlacesSticker PlacesSticker.MkPlacesSticker {PlacesSticker.placer = PlayerRelation.You, PlacesSticker.kinds = Set.fromList kinds, PlacesSticker.object = f}
      battlefield = Filter.IsInZone Zone.Battlefield
      stuck (literal, kinds) =
        Grammar.embed
          (\f -> placing kinds (Noun.conjunction (Noun.conjuncts f <> [battlefield])))
          (\c -> case c of TriggerCondition.PlacesSticker t | Foldable.elem battlefield (Noun.conjuncts (PlacesSticker.object t)), PlacesSticker.kinds t == Set.fromList kinds -> Just (Noun.conjunction (List.delete battlefield (Noun.conjuncts (PlacesSticker.object t)))); _ -> Nothing)
          (Grammar.before ("you put " <> literal <> " on ") (Befalling.describing [Target.becameSlot] (Cost.articled Noun.Permanent)))
      -- "Two or more creatures you control attack", of a number and not "one or
      -- more", which is said with the rest.
      plural = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
      whoseMany = [(PlayerRelation.You, Batching.EachOccurrence), (PlayerRelation.Opponent, Batching.OneOrMore), (PlayerRelation.AnyPlayer, Batching.OneOrMore)]
      held relation = Monad.guard (relation /= PlayerRelation.AnyPlayer) *> [Filter.HeldBy Holder.Controller (ControllerRelation.Related relation)]
      split f = Maybe.listToMaybe $ do
        (relation, batching) <- whoseMany
        let whose = held relation
        Monad.guard (Foldable.all (\g -> Foldable.elem g (Noun.conjuncts f)) whose)
        [(relation, batching, Noun.conjunction (Noun.conjuncts f List.\\ whose))]
      many = Grammar.both (Grammar.after Number.several " or more ") plural
      forced frequency n = case Befalling.attackersOf PlayerRelation.You Batching.EachOccurrence n (Filter.And []) of
        TriggerCondition.Attacks (AttackTrigger.Declaration t) -> TriggerCondition.Attacks (AttackTrigger.Declaration t {DeclarationTrigger.attackers = fmap (\a -> a {AttackCount.measure = AttackMeasure.TotalPower}) (DeclarationTrigger.attackers t), DeclarationTrigger.frequency = frequency})
        c -> c
      powered frequency often =
        Grammar.embed
          (forced frequency)
          (\c -> case c of TriggerCondition.Attacks (AttackTrigger.Declaration t) | Just n <- DeclarationTrigger.attackers t -> Just (toInteger (AttackCount.floor n)); _ -> Nothing)
          (Grammar.before "you attack with creatures with total power " (Grammar.after Grammar.digits (" or greater" <> often)))
      attackers (n, f) = fmap (\(relation, batching, g) -> Befalling.attackersOf relation batching n g) (split f)
      attacked c = case c of
        TriggerCondition.Attacks (AttackTrigger.Declaration t) | Just n <- DeclarationTrigger.attackers t -> Just (toInteger (AttackCount.floor n), Noun.conjunction (Noun.conjuncts (AttackCount.filter n) <> held (DeclarationTrigger.player t)))
        _ -> Nothing
      ontoPlayer n f = TriggerCondition.Attacks (AttackTrigger.Attacked (AttackedTrigger.MkAttackedTrigger (Just PlayerRelation.You) (AttackedSubject.Related PlayerRelation.AnyPlayer (Set.singleton AttackTargetKind.OfPlayer)) (Just AttackCount.MkAttackCount {AttackCount.measure = AttackMeasure.Creatures, AttackCount.floor = Integer.toNaturalSaturating n, AttackCount.filter = f})))
   in Grammar.choice $
        targeted
          <> fmap stuck KeywordAction.stickers
          <> [ lands,
               played_ (Grammar.exactly "you play a card" (card Nothing)),
               played_ (Grammar.exactly "you play a card from exile" (card (Just Zone.Exile))),
               nothing (Grammar.exactly "you play a legendary land or cast a legendary spell" (TriggerCondition.AnyOf [played Nothing legendary, cast Nothing (Filter.And [yours, legendary])])),
               Befalling.about [Target.becameSlot] (creating Batching.EachOccurrence (Cost.articled Noun.Permanent)),
               nothing (creating Batching.OneOrMore (Grammar.before "one or more " plural)),
               nothing (Grammar.exactly "you create or sacrifice a token" (TriggerCondition.AnyOf [created Batching.EachOccurrence Filter.IsToken, TriggerCondition.PermanentSacrificed (Befalling.sacrificing PlayerRelation.You Filter.IsToken)])),
               nothing (Grammar.exactly "you play a land from exile or cast a spell from exile" (TriggerCondition.AnyOf [played (Just Zone.Exile) (Filter.And []), cast (Just Zone.Exile) yours])),
               Befalling.about [Target.selfSlot] (Grammar.exactly ("you cast or cycle " <> Reference.self) (TriggerCondition.AnyOf [TriggerCondition.SpellCast SpellCast.self, TriggerCondition.Discards (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self DiscardWay.Cycled Batching.EachOccurrence TriggerFrequency.EveryTime)])),
               -- CR 701.26a.
               Befalling.about [Trigger.tappedPermanent] (tapping Batching.EachOccurrence (Grammar.before "an untapped " (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Singular)))),
               nothing (tapping Batching.OneOrMore (Grammar.before "one or more untapped " plural)),
               Befalling.amounting (Grammar.exactly "you get one or more {E}" (energized everyTurn)),
               Befalling.amounting (Grammar.exactly "you get one or more {E} during your turn" (energized (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)))),
               -- CR 119.4.
               Befalling.amounting (Grammar.exactly "you pay life" (TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger LifeDirection.Lost PlayerRelation.You everyTurn Batching.EachOccurrence TriggerFrequency.EveryTime Nothing (Just LifeLossCause.ByPayment) Nothing))),
               Grammar.exactly "you become the monarch" (TriggerCondition.PlayerBecomesMonarch PlayerRelation.You),
               Befalling.befalling (Grammar.exactly "an opponent becomes the monarch" (TriggerCondition.PlayerBecomesMonarch PlayerRelation.Opponent)),
               Grammar.exactly "you manifest dread" (TriggerCondition.PlayerManifestsDread PlayerRelation.You),
               Grammar.embed
                 (\f -> TriggerCondition.TurnedFaceUp (TurnedFaceUpTrigger.matching f) {TurnedFaceUpTrigger.player = PlayerRelation.You})
                 (\c -> case c of TriggerCondition.TurnedFaceUp t | ActingPermanent.Matching f <- TurnedFaceUpTrigger.permanent t, TurnedFaceUpTrigger.player t == PlayerRelation.You -> Just f; _ -> Nothing)
                 (Grammar.before "you turn " (Grammar.after (Befalling.describing [Target.becameSlot] (Cost.articled Noun.Permanent)) " face up")),
               -- CR 701.54a.
               Befalling.about [Target.becameSlot] (Grammar.exactly "you choose a creature as your Ring-bearer" (TriggerCondition.PermanentActs (performing PermanentAction.ChosenAsRingBearer (ActingPermanent.Matching yours)))),
               Befalling.about [Target.selfSlot] (Grammar.exactly ("you gain control of " <> Reference.self <> " from another player") (TriggerCondition.ControlChanges (ControlTrigger.MkControlTrigger ControlDirection.Gains ControlSubject.Self))),
               -- CR 702.24a.
               Befalling.about [Target.selfSlot] (Grammar.exactly ("you pay " <> Reference.self <> "'s cumulative upkeep") (TriggerCondition.PermanentActs (paying (performing PermanentAction.PayCumulativeUpkeep ActingPermanent.Self)))),
               nothing (Grammar.exactly "you place a sticker" (placing [minBound .. maxBound] (Filter.And []))),
               Befalling.about [Target.selfSlot] (Grammar.exactly ("you put a sticker on " <> Reference.self) (placing [minBound .. maxBound] Filter.IsSource)),
               Befalling.massing (Grammar.partial attackers attacked (Grammar.after many " attack")),
               Befalling.massing (powered TriggerFrequency.EveryTime ""),
               Befalling.massing (powered TriggerFrequency.FirstTimeEachTurn " for the first time each turn"),
               Befalling.befalling . Befalling.massing $
                 Grammar.partial
                   (\(n, f) -> split f >>= \(relation, _, g) -> Monad.guard (relation == PlayerRelation.You) *> Just (ontoPlayer n g))
                   (\c -> case c of TriggerCondition.Attacks (AttackTrigger.Attacked t) | Just n <- AttackedTrigger.attackers t, c == ontoPlayer (toInteger (AttackCount.floor n)) (AttackCount.filter n) -> Just (toInteger (AttackCount.floor n), Noun.conjunction (Noun.conjuncts (AttackCount.filter n) <> [yours])); _ -> Nothing)
                   (Grammar.after many " attack a player")
             ]

-- | What a player does with no object the words name, and what no one does.
happening :: Grammar TriggerCondition.TriggerCondition
happening =
  let acts relation action = TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed {PlayerActed.action = action, PlayerActed.player = relation, PlayerActed.causedBy = ()}) TriggerFrequency.EveryTime ActedCards.Any)
      actions =
        [ (PlayerAction.Investigate, "investigate", "investigates"),
          (PlayerAction.Foretell, "foretell a card", "foretells a card"),
          (PlayerAction.Forage, "forage", "forages"),
          (PlayerAction.GiveGift, "give a gift", "gives a gift"),
          (PlayerAction.OpenAttraction, "open an Attraction", "opens an Attraction"),
          (PlayerAction.ClaimPrize, "claim the prize of an Attraction", "claims the prize of an Attraction"),
          (PlayerAction.Scry, "scry", "scries"),
          (PlayerAction.Surveil, "surveil", "surveils"),
          (PlayerAction.Proliferate, "proliferate", "proliferates"),
          (PlayerAction.RollDice, "roll one or more dice", "rolls one or more dice"),
          (PlayerAction.CompleteDungeon, "complete a dungeon", "completes a dungeon"),
          (PlayerAction.CollectEvidence, "collect evidence", "collects evidence"),
          (PlayerAction.Discover, "discover", "discovers"),
          (PlayerAction.Seek, "seek one or more cards", "seeks one or more cards"),
          (PlayerAction.Clash, "clash", "clashes"),
          (PlayerAction.LoseUnspentMana, "lose one or more unspent mana", "loses one or more unspent mana"),
          (PlayerAction.SearchLibrary, "search your library", "searches their library"),
          (PlayerAction.Shuffle, "shuffle your library", "shuffles their library")
        ]
      nobody = Befalling.noting (\s -> s {Scope.antecedent = [], Scope.befallen = []})
      -- The cards sought are "those cards".
      soughtBy action = if action == PlayerAction.Seek then Befalling.noting (\s -> s {Scope.antecedent = [Target.becameSlot], Scope.befallen = [Target.becameSlot], Scope.called = [Text.pack "card"], Scope.plural = True}) else nobody
      conjuring cards = TriggerCondition.PlayerActs (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed {PlayerActed.action = PlayerAction.Conjure, PlayerActed.player = PlayerRelation.You, PlayerActed.causedBy = ()}) TriggerFrequency.EveryTime cards)
      -- CR 701.22a.
      looking action = Befalling.noting (\s -> s {Scope.brought = Monad.guard (action == PlayerAction.Scry) *> [(Scope.One, Text.pack "card looked at while scrying this way"), (Scope.Many, Text.pack "cards looked at while scrying this way")]})
      firstly action = case acts PlayerRelation.You action of
        TriggerCondition.PlayerActs t -> TriggerCondition.PlayerActs t {PlayerActsTrigger.frequency = TriggerFrequency.FirstTimeEachTurn}
        c -> c
      plays relation = TriggerCondition.PlayerPlaysLand (PlaysLand.MkPlaysLand {PlaysLand.player = relation, PlaysLand.from = Nothing, PlaysLand.filter = Filter.And [], PlaysLand.thisWay = False})
      life direction turn frequency = TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger direction PlayerRelation.You (TurnScope.PlayersTurn (PlayerRef.Relative turn)) Batching.EachOccurrence frequency Nothing Nothing Nothing)
      gaining verb direction =
        Befalling.bringing (lived direction) . Grammar.choice $
          [ Grammar.exactly ("you " <> verb <> " life for the first time each turn") (life direction PlayerRelation.AnyPlayer TriggerFrequency.FirstTimeEachTurn),
            Grammar.exactly ("you " <> verb <> " life during your turn") (life direction PlayerRelation.You TriggerFrequency.EveryTime)
          ]
      hurt = do
        (whom, relation) <- [("an opponent", PlayerScope.Related PlayerRelation.Opponent), ("a player", PlayerScope.Related PlayerRelation.AnyPlayer), ("enchanted player", PlayerScope.NamedBySource SourcePlayer.Enchanted)]
        (word, kind) <- [("damage", Nothing), ("combat damage", Just DamageKind.Combat), ("noncombat damage", Just DamageKind.Noncombat)]
        pure (Befalling.amounting (Befalling.befalling (Grammar.exactly (whom <> " is dealt " <> word) (TriggerCondition.PlayerIsDealtDamage (PlayerIsDealtDamage.watching (DealtDamage.MkDealtDamage relation kind Nothing))))))
      plainly = ActivationCriteria.MkActivationCriteria {ActivationCriteria.grantedBy = Nothing, ActivationCriteria.whichKind = Nothing, ActivationCriteria.whichLoyalty = Nothing, ActivationCriteria.whichAbility = Nothing, ActivationCriteria.whichCost = ProhibitedCost.EveryCost, ActivationCriteria.thisAbility = False}
      -- CR 602.2a: an ability of a permanent.
      activated literal relation =
        let whose = Filter.HeldBy Holder.Controller (ControllerRelation.Related relation)
            battlefield = Filter.IsInZone Zone.Battlefield
            source f = Filter.FromSource (Noun.conjunction (Noun.conjuncts f <> [battlefield]))
            manaless = Filter.IsActivatedAbility plainly {ActivationCriteria.whichKind = Just AbilityKind.NonManaAbility}
            loyal = Filter.IsActivatedAbility plainly {ActivationCriteria.whichLoyalty = Just LoyaltyKind.LoyaltyAbility}
            build ((loyalty, f), other) = TriggerCondition.AbilityActivated (Noun.conjunction ([whose] <> foldMap (pure . source) f <> (Monad.guard loyalty *> [loyal]) <> (Monad.guard other *> [manaless])))
            find c = case c of
              TriggerCondition.AbilityActivated g ->
                let fs = Noun.conjuncts g
                    of_ x = case x of
                      Filter.FromSource y | Foldable.elem battlefield (Noun.conjuncts y) -> Just (Noun.conjunction (List.delete battlefield (Noun.conjuncts y)))
                      _ -> Nothing
                 in Just ((Foldable.elem loyal fs, Maybe.listToMaybe (Maybe.mapMaybe of_ fs)), Foldable.elem manaless fs)
              _ -> Nothing
            same a b = case (a, b) of
              (TriggerCondition.AbilityActivated f, TriggerCondition.AbilityActivated h) -> Set.fromList (Noun.conjuncts f) == Set.fromList (Noun.conjuncts h)
              _ -> False
            what = Grammar.choice [Grammar.exactly "an ability" False, Grammar.exactly "a loyalty ability" True]
            sources = Grammar.choice [Grammar.embed Just id (Grammar.before " of " (Cost.articled Noun.Permanent)), Grammar.exactly "" Nothing, Scope.rarely (Grammar.embed Just id (Grammar.before " of " (Grammar.after (Cost.articled Noun.Permanent) " on the battlefield")))]
            -- An ability is no mana ability or is one for good, so that an "if" asks
            -- nothing the event does not (CR 605.1a).
            others = Grammar.choice [Grammar.exactly " that isn't a mana ability" True, Grammar.exactly "" False, Scope.rarely (Grammar.exactly ", if it isn't a mana ability" True)]
         in Befalling.about [Trigger.thatAbility] $
              Grammar.partial (Just . build) (\c -> Monad.mfilter (same c . build) (find c)) (Grammar.before literal (Grammar.both (Grammar.both what sources) others))
      exhausting which = TriggerCondition.AbilityActivated (Filter.And [Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You), Filter.IsActivatedAbility plainly {ActivationCriteria.grantedBy = Just (KeywordDesignator.OfKeyword Keyword.Exhaust), ActivationCriteria.whichKind = which}])
   in Grammar.choice $
        [nobody (Grammar.exactly "you conjure one or more other cards" (conjuring ActedCards.Others)), nobody (Grammar.exactly "you conjure one or more cards" (conjuring ActedCards.Any))]
          <> fmap (\(action, verb, _) -> looking action (soughtBy action (Grammar.exactly ("you " <> verb) (acts PlayerRelation.You action)))) actions
          <> fmap (\(action, _, verb) -> nobody (Befalling.befalling (Grammar.exactly ("an opponent " <> verb) (acts PlayerRelation.Opponent action)))) actions
          <> fmap (\(action, _, verb) -> nobody (Befalling.befalling (Grammar.exactly ("a player " <> verb) (acts PlayerRelation.AnyPlayer action)))) actions
          <> fmap (\(action, verb, _) -> nobody (Grammar.exactly ("you " <> verb <> " for the first time each turn") (firstly action))) actions
          <> [ -- CR 701.65b, CR 701.66b, CR 701.67c, CR 702.189b.
               nobody (Grammar.exactly "you waterbend, earthbend, firebend, or airbend" (TriggerCondition.AnyOf (fmap (acts PlayerRelation.You) [PlayerAction.Waterbend, PlayerAction.Earthbend, PlayerAction.Firebend, PlayerAction.Airbend]))),
               Befalling.amounting (Grammar.exactly "you choose to put one or more cards on the bottom of your library while scrying" (acts PlayerRelation.You PlayerAction.ScryToBottom)),
               -- "You scry or surveil".
               nobody . Grammar.partial (\as -> Monad.guard (Foldable.length as > 1) *> Just (TriggerCondition.AnyOf (fmap (acts PlayerRelation.You) as))) (\c -> case c of TriggerCondition.AnyOf cs -> traverse (\x -> Foldable.find ((== x) . acts PlayerRelation.You) (fmap (\(action, _, _) -> action) actions)) cs; _ -> Nothing) $
                 Grammar.before "you " (Grammar.listed "or" (Grammar.spelled (fmap (\(action, verb, _) -> (Text.pack verb, action)) actions))),
               Grammar.exactly "the Ring tempts you" (acts PlayerRelation.You PlayerAction.TemptedByRing),
               -- CR 701.54a: it is chosen as the Ring tempts you, and at no other time.
               Befalling.about [Target.selfSlot] (Grammar.exactly ("the Ring tempts you, if you chose a creature other than " <> Reference.self <> " as your Ring-bearer") (TriggerCondition.PermanentActs (performing PermanentAction.ChosenAsRingBearer (ActingPermanent.Matching (Filter.And [Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You), Filter.Not Filter.IsSource]))))),
               Grammar.exactly "you commit a crime" (TriggerCondition.PlayerCommitsCrime PlayerRelation.You),
               Grammar.exactly "you face a dilemma" (TriggerCondition.PlayerFacesDilemma PlayerRelation.You),
               Grammar.exactly "you fully unlock a Room" (TriggerCondition.RoomFullyUnlocked PlayerRelation.You),
               Grammar.exactly "you win a coin flip" (TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger PlayerRelation.You FlipOutcome.Won)),
               Grammar.exactly "you lose a coin flip" (TriggerCondition.FlipsCoin (CoinFlipTrigger.MkCoinFlipTrigger PlayerRelation.You FlipOutcome.Lost)),
               Grammar.exactly "day becomes night or night becomes day" (TriggerCondition.DaytimeChanges Nothing),
               Grammar.exactly "night becomes day" (TriggerCondition.DaytimeChanges (Just Daytime.Day)),
               Befalling.noting (\s -> s {Scope.poll = Just Scope.Finished}) (Grammar.exactly "players finish voting" TriggerCondition.PlayersFinishVoting),
               Grammar.exactly "you activate an exhaust ability" (exhausting Nothing),
               Befalling.noting (\s -> s {Scope.called = [Text.pack "ability"]}) (Befalling.about [Trigger.thatAbility] (Grammar.exactly "you activate an exhaust ability that isn't a mana ability" (exhausting (Just AbilityKind.NonManaAbility)))),
               activated "you activate " PlayerRelation.You,
               Befalling.befalling (activated "an opponent activates " PlayerRelation.Opponent),
               Grammar.embed
                 (TriggerCondition.PlayerExpends . PlayerExpends.MkPlayerExpends PlayerRelation.You . Integer.toNaturalSaturating)
                 (\c -> case c of TriggerCondition.PlayerExpends t -> Just (toInteger (PlayerExpends.amount t)); _ -> Nothing)
                 (Grammar.before "you expend " Grammar.digits),
               Grammar.exactly "you play a land" (plays PlayerRelation.You),
               Befalling.befalling (Grammar.exactly "an opponent plays a land" (plays PlayerRelation.Opponent)),
               Befalling.befalling (Grammar.exactly "a player plays a land" (plays PlayerRelation.AnyPlayer)),
               gaining "gain" LifeDirection.Gained,
               gaining "lose" LifeDirection.Lost,
               Befalling.amounting (Grammar.exactly "you gain or lose life during your turn" (TriggerCondition.AnyOf (fmap (\d -> life d PlayerRelation.You TriggerFrequency.EveryTime) [LifeDirection.Gained, LifeDirection.Lost])))
             ]
          <> hurt
