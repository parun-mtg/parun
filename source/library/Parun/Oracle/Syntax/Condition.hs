{-# LANGUAGE Safe #-}

-- Conditions of the game's state (CR 603.4, CR 611.3a): "you control an
-- artifact", "there are seven or more cards in your graveyard".
module Parun.Oracle.Syntax.Condition where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Keyword as Oracle.Keyword
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Exiled as Exiled
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Past as Past
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.PlayerCondition as PlayerCondition
import qualified Parun.Oracle.Syntax.Record as Record
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Syntax.Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AbilityAct as AbilityAct
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.AttackedDuring as AttackedDuring
import qualified Parun.Types.BlockStatus as BlockStatus
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.CardArrivedIn as CardArrivedIn
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFrom as CastFrom
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorWording as ColorWording
import qualified Parun.Types.CombatPart as CombatPart
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostPortion as CostPortion
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.CrownHeld as CrownHeld
import qualified Parun.Types.CrownMoment as CrownMoment
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageExtent as DamageExtent
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DistinctOf as DistinctOf
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Happening as Happening
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeStart as LifeStart
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.ObjectDamage as ObjectDamage
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerDesignation as PlayerDesignation
import qualified Parun.Types.PlayerDesignationTally as PlayerDesignationTally
import qualified Parun.Types.PlayerRecord as PlayerRecord
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Quotient as Quotient
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.SpellTally as SpellTally
import qualified Parun.Types.StartingLifeTotal as StartingLifeTotal
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TimesHappened as TimesHappened
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.TurnsSince as TurnsSince
import qualified Parun.Types.UnlistedSupertype as UnlistedSupertype
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

-- | It is your turn (CR 102.1).
yourTurn :: Condition.Condition
yourTurn = Comparing.compares (Quantity.IsActivePlayer Reference.you) Comparison.Exactly 1

-- | A condition a static ability or a replacement effect asks, whose source is
-- on the battlefield.
condition :: Grammar Condition.Condition
condition =
  Comparing.parting . Grammar.choice $
    [ conditionOver
        (\f -> Count.members Zone.Battlefield Count.anyone (Filter.And [Filter.IsSource, f]))
        (\n -> case Count.Type.filter n of Filter.And [Filter.IsSource, f] -> Just f; _ -> Nothing),
      laden Quantity.ObjectCounters (\q -> case q of Quantity.ObjectCounters kind -> Just kind; _ -> Nothing)
    ]

-- | A condition a triggered ability asks as it resolves, by which time its
-- source may have left (CR 603.4, CR 608.2h).
resolving :: Grammar Condition.Condition
resolving =
  let scope = Scope.OverBound BoundReading.AsBound Target.selfSlot
   in Grammar.choice
        [ conditionOver
            (\f -> Count.Type.MkCount scope f Aggregation.Members)
            (\n -> Monad.guard (Count.Type.scope n == scope) *> Just (Count.Type.filter n)),
          laden
            (Quantity.Count . Count.Type.MkCount scope (Filter.And []) . Aggregation.Total . Quantity.ObjectCounters)
            (\q -> case q of Quantity.Count n | Aggregation.Total (Quantity.ObjectCounters kind) <- Count.Type.aggregation n -> Just kind; _ -> Nothing),
          Reference.laxly (laden Quantity.ObjectCounters (\q -> case q of Quantity.ObjectCounters kind -> Just kind; _ -> Nothing)),
          paid,
          Reference.laxly bare
        ]

-- | "There are two or more ki counters on ~", the number of them written and
-- read as the two functions say.
laden :: (CounterKind.CounterKind Keyword.Keyword -> Quantity.Quantity) -> (Quantity.Quantity -> Maybe (CounterKind.CounterKind Keyword.Keyword)) -> Grammar Condition.Condition
laden held kindOf =
  Grammar.embed
    (\(((comparison, k), kind), _) -> Comparing.compares (held kind) comparison k)
    (\c -> case c of Condition.Compares (Compares.MkCompares q comparison (Quantity.Literal k)) -> fmap (\kind -> (((comparison, k), kind), Target.selfSlot)) (kindOf q); _ -> Nothing)
    (Grammar.before "there are " (Grammar.both (Grammar.after (Grammar.both (Grammar.after (Grammar.choice [CounterWord.quantifier, Grammar.exactly "one or more" (Comparison.AtLeast, 1)]) " ") CounterWord.counterKind) " counters on ") (Grammar.choice [Reference.source, Grammar.admitting (const (== Target.selfSlot)) (Reference.pronoun "it")])))

-- | "Its power is 4 or greater" as the source's own number.
bare :: Grammar Condition.Condition
bare =
  let whose = Grammar.choice [Grammar.word (Reference.self <> "'s "), Grammar.partial (\slot -> Monad.guard (slot == Target.selfSlot) *> Just ()) (const Nothing) (Grammar.after (Reference.pronoun "its") " ")]
      number f = case f of
        Filter.Measures (Measures.MkMeasures m comparison (Operand.Literal k)) -> Just (Comparing.compares (Quantity.Measure m) comparison k)
        _ -> Nothing
   in Grammar.partial (number . snd) (const Nothing) (Grammar.both whose (Noun.measuredBy " is "))

-- | "You have no other creature cards in hand or if the only other creature cards
-- in your hand are named ~", which is to say none by another name.
unmatched :: Grammar Condition.Condition
unmatched =
  let kindly = Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)
      held (f, n) = Comparing.compares (Quantity.Count (Count.members Zone.Hand (PlayerRef.Relative PlayerRelation.You) (Noun.conjunction (Noun.conjuncts f <> [Filter.Not Filter.IsSource, Filter.Not (Filter.HasName n)])))) Comparison.Exactly 0
      match c = case c of
        Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _)
          | Just (front, Filter.Not (Filter.HasName name)) <- List.unsnoc (Noun.conjuncts (Count.Type.filter n)) -> Just (Noun.conjunction (List.delete (Filter.Not Filter.IsSource) front), name)
        _ -> Nothing
   in Grammar.mentioning " in hand or if the only other " . Grammar.embed held match . Grammar.partial (\(f, (g, n)) -> Monad.guard (f == g) *> Just (f, n)) (\(f, n) -> Just (f, (f, n))) $
        Grammar.both (Grammar.before "you have no other " (Grammar.after kindly " in hand or if the only other ")) (Grammar.both (Grammar.after kindly " in your hand are named ") Reference.cardName)

-- | Conditions, a status of the source written and read as the two functions
-- say.
conditionOver :: (Noun.Conjunct -> Count.Count) -> (Count.Count -> Maybe Noun.Conjunct) -> Grammar Condition.Condition
conditionOver ofSource sourceStatus =
  let one = Grammar.rather (Grammar.choice [stated ofSource sourceStatus, happened, standing ofSource sourceStatus, ofHost, answering, unmatched]) PhraseBook.conditions
      -- "If you control a Desert or there is a Desert card in your graveyard".
      more = Grammar.choice [Grammar.exactly "" Nothing, second " or " False, second " or if " False, second " and " True]
      second :: String -> Bool -> Grammar (Maybe (Bool, Condition.Condition))
      second literal every = Grammar.partial (\c -> Just (Just (every, c))) (\m -> m >>= \(also, c) -> Monad.guard (also == every) *> Just c) (Grammar.before literal one)
      make (a, also) = case also of
        Nothing -> a
        Just (every, b) -> if every then Condition.All [a, b] else Condition.Any [a, b]
      matches c = case c of
        Condition.Any [a, b] -> [(a, Just (False, b)), (c, Nothing)]
        Condition.All [a, b] -> [(a, Just (True, b)), (c, Nothing)]
        _ -> [(c, Nothing)]
      whole = Grammar.both one more
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens whole,
          Grammar.parse = Grammar.parse (Grammar.partial (Just . make) (const Nothing) whole),
          Grammar.render = \s c -> Foldable.concatMap (Grammar.render whole s) (matches c)
        }

-- | One such condition of the first kinds learned.
stated :: (Noun.Conjunct -> Count.Count) -> (Count.Count -> Maybe Noun.Conjunct) -> Grammar Condition.Condition
stated ofSource sourceStatus =
  let held relation = Filter.HeldBy Holder.Controller (ControllerRelation.Related relation)
      permanents = Count.members Zone.Battlefield Count.anyone
      -- What you have cast this turn (CR 608.2i), of which "another" is any but
      -- the spell asking, never what a permanent was.
      casts f = Count.Type.MkCount (Scope.InHistory (EventShape.SpellCast CastWindow.ThisTurn)) f Aggregation.Members
      cast = Grammar.admitting (const ((Foldable.notElem (Filter.Not Filter.IsSource) . Noun.conjuncts) . snd)) (Grammar.choice [one Noun.Spell, many Noun.Spell])
      drawn = Grammar.partial (\(c, k) -> Just (Comparing.compares (Quantity.Tallied (TurnTally.CardsDrawn WhichTurn.ThisTurn) Reference.you) c k)) (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Tallied (TurnTally.CardsDrawn WhichTurn.ThisTurn) who) comparison (Quantity.Literal k)) | who == Reference.you -> Just (comparison, k); _ -> Nothing)
      -- CR 205.2a.
      delirium = typed (graveyard (Filter.And []))
      typed cards = Grammar.embed (uncurry (Comparing.compares (Quantity.Count (cards {Count.Type.aggregation = Aggregation.Distinct DistinctOf.CardTypes})))) (\c -> case c of Condition.Compares (Compares.MkCompares _ comparison (Quantity.Literal k)) -> Just (comparison, k); _ -> Nothing)
      -- "~'s power is 4 or greater".
      statistic =
        Grammar.embed
          (\f -> Comparing.compares (Quantity.Count (ofSource f)) Comparison.AtLeast 1)
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> sourceStatus n; _ -> Nothing)
          (Noun.measuredBy " is ")
      -- So much or more of what a rule counts.
      reaching :: Quantity.Quantity -> Grammar Integer -> Grammar Condition.Condition
      reaching q = Grammar.embed (Comparing.compares q Comparison.AtLeast) (\c -> case c of Condition.Compares (Compares.MkCompares _ _ (Quantity.Literal k)) -> Just k; _ -> Nothing)
      some literal q = Grammar.exactly literal (Comparing.compares q Comparison.AtLeast 1)
      gained = Quantity.LifeChanged (LifeTally.MkLifeTally Reference.you LifeDirection.Gained WhichTurn.ThisTurn)
      life = Grammar.embed (Comparing.compares (Quantity.LifeTotal Reference.you) Comparison.AtMost) (\c -> case c of Condition.Compares (Compares.MkCompares _ _ (Quantity.Literal k)) -> Just k; _ -> Nothing)
      -- CR 701.21a: only what you controlled.
      sacrificed f = Count.Type.MkCount (Scope.InHistory EventShape.Sacrificed) f Aggregation.Members
      hand = Count.members Zone.Hand Reference.you (Filter.And [])
      inanimate = Comparing.compares (Quantity.Count (ofSource (Filter.Not (Filter.HasCardType CardType.Creature)))) Comparison.AtLeast 1
      graveyard = Count.members Zone.Graveyard Reference.you
      -- Those of a description in any of three zones of yours, each once.
      owned f = Count.Type.MkCount Scope.Anywhere f Aggregation.Members
      zones = [Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You), Filter.Or (fmap Filter.IsInZone [Zone.Graveyard, Zone.Hand, Zone.Library])]
      everywhere f = Noun.conjunction (Noun.conjuncts f <> zones)
      elsewhere f = let fs = Noun.conjuncts f in Monad.guard (Foldable.null (zones List.\\ fs)) *> Just (Noun.conjunction (fs List.\\ zones))
      -- A comparison of a count with a number, from a filter.
      holding :: (Noun.Conjunct -> Count.Count) -> Grammar ((Comparison.Comparison, Integer), Noun.Conjunct) -> Grammar Condition.Condition
      holding count = Grammar.admitting (const (not . supreme)) . holds count
      -- What has the most of all is asked another way ('foremost').
      supreme c = case c of
        Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> Foldable.any (\f -> case f of Filter.Measures m | Operand.OfEachOtherCandidate _ <- Measures.operand m -> True; _ -> False) (Noun.conjuncts (Count.Type.filter n))
        _ -> False
      holds :: (Noun.Conjunct -> Count.Count) -> Grammar ((Comparison.Comparison, Integer), Noun.Conjunct) -> Grammar Condition.Condition
      holds count =
        Grammar.embed
          (\((comparison, k), f) -> Comparing.compares (Quantity.Count (count f)) comparison k)
          ( \c -> case c of
              Condition.Compares (Compares.MkCompares (Quantity.Count n) comparison (Quantity.Literal k)) -> Just ((comparison, k), Count.Type.filter n)
              _ -> Nothing
          )
      -- What a player controls, whose filter says so.
      controlling :: PlayerRelation.PlayerRelation -> Grammar ((Comparison.Comparison, Integer), Noun.Conjunct) -> Grammar ((Comparison.Comparison, Integer), Noun.Conjunct)
      controlling = besides . held
      -- What the words around a description say of it, as a last conjunct.
      besides :: Noun.Conjunct -> Grammar ((Comparison.Comparison, Integer), Noun.Conjunct) -> Grammar ((Comparison.Comparison, Integer), Noun.Conjunct)
      besides final =
        Grammar.partial
          (Just . fmap (\f -> Noun.conjunction (Noun.conjuncts f <> [final])))
          (traverse (\f -> let fs = Noun.conjuncts f in Monad.guard (Foldable.elem final fs) *> Just (Noun.conjunction (filter (/= final) fs))))
      one kind = Grammar.partial (\f -> Just ((Comparison.AtLeast, 1), f)) (\(n, f) -> Monad.guard (n == (Comparison.AtLeast, 1)) *> Just f) (Cost.articled kind)
      many kind =
        let phrase = Noun.phrase kind Oracle.Filter.Plural
            whole = Noun.filtered (Grammar.choice [Grammar.before "other " (Reference.other phrase), phrase])
         in Grammar.both (Grammar.after CounterWord.quantifier " ") whole
      yours = Grammar.choice [one Noun.Permanent, many Noun.Permanent, some_]
      -- "One or more Eggs", which "an Egg" says better.
      some_ :: Grammar ((Comparison.Comparison, Integer), Noun.Conjunct)
      some_ = Syntax.Scope.rarely (Grammar.partial (\f -> Just ((Comparison.AtLeast, 1), f)) (\(n, f) -> Monad.guard (n == (Comparison.AtLeast, 1)) *> Just f) (Grammar.before "one or more " (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural))))
      status =
        Grammar.embed
          (\f -> Comparing.compares (Quantity.Count (ofSource f)) Comparison.AtLeast 1)
          ( \c -> case c of
              Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> sourceStatus n
              _ -> Nothing
          )
          ( Grammar.spelled
              [ (Text.pack "attacking", Filter.IsAttacking Nothing),
                (Text.pack "blocking", Filter.IsBlocking Nothing),
                -- CR 509.1h.
                (Text.pack "unblocked", Filter.HasBlockStatus BlockStatus.Unblocked),
                (Text.pack "blocked", Filter.HasBlockStatus BlockStatus.Blocked),
                (Text.pack "untapped", Filter.Not Filter.IsTapped),
                (Text.pack "tapped", Filter.IsTapped),
                (Text.pack "equipped", Filter.HasAttached (Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment))),
                (Text.pack "enchanted or equipped", Filter.HasAttached (Filter.Or [Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura), Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment)])),
                (Text.pack "modified", Oracle.Filter.modifiedFilter),
                (Text.pack "attacking or blocking", Filter.Or [Filter.IsAttacking Nothing, Filter.IsBlocking Nothing])
              ]
          )
      itself literal = Grammar.partial (\slot -> Monad.guard (slot == Target.selfSlot) *> Just ()) (const (Just Target.selfSlot)) (Reference.pronoun literal)
      -- "~ is an enchantment", "it isn't a creature".
      kindred =
        Grammar.embed
          (\f -> Comparing.compares (Quantity.Count (ofSource f)) Comparison.AtLeast 1)
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> sourceStatus n; _ -> Nothing)
      described = Grammar.admitting (const (\f -> not (Foldable.any Noun.isHeld (Noun.conjuncts f)) && f /= Filter.And [] && not (isNot f))) (Cost.articled Noun.Permanent)
      isNot f = case f of
        Filter.Not _ -> True
        _ -> False
      denied :: Grammar Noun.Conjunct -> Grammar Noun.Conjunct
      denied = Grammar.embed Filter.Not (\f -> case f of Filter.Not g -> Just g; _ -> Nothing)
      about subject = Grammar.partial (Just . snd) (\c -> Just ((), c)) (Grammar.both subject (Grammar.choice [status, kindred described]))
      lacking subject = Grammar.partial (Just . snd) (\c -> Just ((), c)) (Grammar.both subject (Grammar.choice [kindred (denied described), kindred (denied (Grammar.exactly "all colors" (Noun.colorCount Comparison.AtLeast 5))), Syntax.Scope.rarely (kindred (Grammar.exactly "attacking or blocking" (Filter.Not (Filter.Or [Filter.IsAttacking Nothing, Filter.IsBlocking Nothing]))))]))
      unnamed = Grammar.partial (const (Just ())) (const (Just Target.selfSlot)) (Grammar.after Reference.source " isn't ")
      named = Grammar.partial (const (Just ())) (const (Just Target.selfSlot)) (Grammar.after Reference.source " is ")
      cardsInHand :: Grammar (Comparison.Comparison, Integer) -> Grammar ((Comparison.Comparison, Integer), Noun.Conjunct)
      cardsInHand = Grammar.partial (\n -> Just (n, Filter.And [])) (\(n, f) -> Monad.guard (f == Filter.And []) *> Just n)
      -- CR 601.2h: the mana that paid for the spell the event cast.
      castFor =
        Grammar.embed
          (\(k, slot) -> Comparing.compares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.ManaSpent ManaSpent.Total))) Comparison.AtLeast k)
          ( \c -> case c of
              Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot _)) _ (Quantity.Literal k)) -> Just (k, slot)
              _ -> Nothing
          )
          (Grammar.both (Grammar.after Number.several " mana was spent to cast ") (Grammar.admitting (const (== Trigger.castSpell)) (Reference.pronoun "it")))
      -- CR 726.1.
      monarch who = Comparing.compares (Quantity.IsMonarch (CrownHeld.MkCrownHeld (SoleDesignation.Crown Crown.Monarch) who CrownMoment.Now))
      -- CR 107.1: a life total is an integer, so rounding the half down loses none.
      halfLife = Condition.Compares (Compares.MkCompares (Quantity.LifeTotal Reference.you) Comparison.AtMost (Quantity.Arithmetic (Arithmetic.Quotient (Quotient.MkQuotient Rounding.Down (Quantity.StartingLifeTotal (StartingLifeTotal.MkStartingLifeTotal Reference.you LifeStart.AsGameBegan)) (Quantity.Literal 2)))))
      -- CR 601.2a: from where, or from anywhere.
      castFrom from = Comparing.compares (Quantity.WasCastFrom CastFrom.MkCastFrom {CastFrom.caster = Reference.you, CastFrom.from = fmap (\zone -> InZone.MkInZone zone Reference.you) from, CastFrom.ordinal = Nothing}) Comparison.AtLeast 1
      wasCast literal from = Grammar.partial (const (Just (castFrom from))) (\c -> Monad.guard (c == castFrom from) *> Just ()) (Grammar.before "you cast " (Grammar.after (itself "it") literal))
      unprepared = Comparing.compares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Target.selfSlot (Quantity.HasDesignation Designation.Prepared))) Comparison.AtMost 0
      -- The most any one player cast.
      lastCast = Quantity.Count (Count.Type.MkCount (Scope.OverPlayers Count.anyone) (Filter.And []) (Aggregation.Greatest (Quantity.SpellsCast SpellTally.MkSpellTally {SpellTally.player = PlayerRef.Candidate, SpellTally.turn = WhichTurn.LastTurn})))
      fought = Comparing.compares (Quantity.Count (ofSource (Filter.Or [Filter.DeclaredAttackerThisCombat, Filter.DeclaredThisTurn AttackWindow.ThisCombat (DeclaredRole.Blocked Nothing)]))) Comparison.AtLeast 1
      monstrous = Comparing.compares (Quantity.HasDesignation Designation.Monstrous) Comparison.AtLeast 1
      powers = Quantity.Count ((permanents (Filter.And [Filter.HasCardType CardType.Creature, held PlayerRelation.You])) {Count.Type.aggregation = Aggregation.Distinct DistinctOf.Powers})
      total = Quantity.Count ((permanents (Filter.And [Filter.HasCardType CardType.Creature, held PlayerRelation.You])) {Count.Type.aggregation = Aggregation.Total (Quantity.Measure Measure.Power)})
      coven = Grammar.embed (uncurry (Comparing.compares powers)) (\c -> case c of Condition.Compares (Compares.MkCompares _ comparison (Quantity.Literal k)) -> Just (comparison, k); _ -> Nothing)
      -- No other creature, whoever's, has more: "the creature with the greatest power
      -- or tied for the greatest power".
      foremost =
        let ruling (kind, m) =
              let mine = Filter.And [Filter.HasCardType kind, held PlayerRelation.You]
                  most f = Quantity.Count ((permanents f) {Count.Type.aggregation = Aggregation.Greatest (Quantity.Measure m)})
               in Condition.All [Comparing.compares (Quantity.Count (permanents mine)) Comparison.AtLeast 1, Condition.Compares (Compares.MkCompares (most mine) Comparison.AtLeast (most (Filter.HasCardType kind)))]
            choices = (,) <$> [CardType.Artifact, CardType.Creature] <*> [Measure.Power, Measure.Toughness, Measure.ManaValue]
            worded (kind, m) =
              let noun = Oracle.Filter.cardType Oracle.Filter.Singular kind
                  others = Text.unpack (Oracle.Filter.cardType Oracle.Filter.Plural kind) <> " on the battlefield"
                  best = "the greatest " <> case m of Measure.Power -> "power"; Measure.Toughness -> "toughness"; _ -> "mana value"
                  the_ = "you control the " <> Text.unpack noun <> " with " <> best <> " or tied for " <> best
               in fmap (\w -> Grammar.exactly w (ruling (kind, m))) ["you control " <> Text.unpack (Prose.article noun) <> " " <> Text.unpack noun <> " with " <> best <> " among " <> others, the_, the_ <> " among " <> others]
         in Grammar.whereSaid ["with the greatest "] (Grammar.choice (foldMap worded choices))
      -- "You control artifacts named Crown of Empires and Throne of Empires": some of
      -- each name, so as many names among them (CR 201.2b).
      together =
        let ruling (kind, names) = Comparing.least (List.genericLength names) (Quantity.Count ((permanents (Filter.And [Filter.HasCardType kind, Filter.Or (fmap Filter.HasName names), held PlayerRelation.You])) {Count.Type.aggregation = Aggregation.Distinct DistinctOf.Names}))
            nameOf f = case f of
              Filter.HasName name -> Just name
              _ -> Nothing
         in Grammar.mentioning " named " $
              Grammar.partial
                (\(kind, names) -> Monad.guard (Foldable.length names > 1) *> Just (ruling (kind, names)))
                ( \c -> case c of
                    Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | Filter.And [Filter.HasCardType kind, Filter.Or fs, _] <- Count.Type.filter n -> do
                      names <- traverse nameOf fs
                      Monad.guard (c == ruling (kind, names)) *> Just (kind, names)
                    _ -> Nothing
                )
                (Grammar.before "you control " (Grammar.both (Grammar.spelled (fmap (\t -> (Oracle.Filter.cardType Oracle.Filter.Plural t, t)) [minBound .. maxBound])) (Grammar.before " named " (Grammar.listed "and" Noun.title))))
      isDevotion q = case q of
        Quantity.Devotion _ -> True
        _ -> False
      -- CR 903.3: yours by ownership.
      commanding = Comparing.compares (Quantity.Count (permanents (Filter.And [Filter.IsCommander, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You), held PlayerRelation.You]))) Comparison.AtLeast 1
   in Grammar.choice
        [ Grammar.exactly "it's your turn" yourTurn,
          -- CR 500.7.
          Grammar.exactly "it's your first, second, or third turn of the game" (Condition.All [yourTurn, Comparing.compares (Quantity.TurnsBegun TurnKind.AnyTurn TurnsSince.GameBegan Reference.you) Comparison.AtMost 3]),
          wasCast "" Nothing,
          wasCast " from your hand" (Just Zone.Hand),
          Grammar.exactly "you control your commander" commanding,
          -- CR 903.3: whoever's.
          Grammar.exactly "you control a commander" (Comparing.compares (Quantity.Count (permanents (Filter.And [Filter.IsCommander, held PlayerRelation.You]))) Comparison.AtLeast 1),
          -- CR 701.37b.
          Grammar.partial (const (Just monstrous)) (\c -> Monad.guard (c == monstrous) *> Just Target.selfSlot) (Grammar.after Reference.source " is monstrous"),
          -- CR 723.3a.
          Grammar.partial (const (Just unprepared)) (\c -> Monad.guard (c == unprepared) *> Just Target.selfSlot) (Grammar.after Reference.source " isn't prepared"),
          reaching total (Grammar.before "creatures you control have total power " (Grammar.after Grammar.digits " or greater")),
          coven (Grammar.before "you control " (Grammar.after CounterWord.quantifier " creatures with different powers")),
          -- CR 102.4.
          holding permanents (controlling PlayerRelation.YourTeam (Grammar.before "your team controls " (one Noun.Permanent))),
          -- "It" is the source after this.
          Grammar.partial (const (Just inanimate)) (\c -> Monad.guard (c == inanimate) *> Just Target.selfSlot) (Grammar.after Reference.source " isn't a creature"),
          Grammar.exactly "it's not your turn" (Comparing.compares (Quantity.IsActivePlayer Reference.you) Comparison.Exactly 0),
          Grammar.exactly "you're the monarch" (monarch Reference.you Comparison.AtLeast 1),
          Grammar.exactly "you have the initiative" (Comparing.compares (Quantity.IsMonarch (CrownHeld.MkCrownHeld SoleDesignation.Initiative Reference.you CrownMoment.Now)) Comparison.AtLeast 1),
          Grammar.exactly "an opponent is the monarch" (monarch (PlayerRef.Relative PlayerRelation.Opponent) Comparison.AtLeast 1),
          Grammar.exactly "there is no monarch" (monarch (PlayerRef.Relative PlayerRelation.AnyPlayer) Comparison.AtMost 0),
          Grammar.exactly "your life total is less than or equal to half your starting life total" halfLife,
          holding permanents (controlling PlayerRelation.You (Grammar.before "you control " yours)),
          holding permanents (controlling PlayerRelation.Opponent (Grammar.before "an opponent controls " (one Noun.Permanent))),
          holding (const hand) (cardsInHand (Grammar.before "you have " (Grammar.after CounterWord.quantifier " cards in hand"))),
          -- "You have no land cards in your hand".
          holding (Count.members Zone.Hand Reference.you) (Grammar.before "you have " (Grammar.after (Grammar.admitting (const ((/= Filter.And []) . snd)) (many Noun.Card)) " in your hand")),
          holding graveyard (Grammar.before "there are " (Grammar.after (many Noun.Card) " in your graveyard")),
          holding owned (Grammar.partial (\(n, f) -> Just (n, everywhere f)) (traverse elsewhere) (Grammar.before "there are " (Grammar.closed (many Noun.Card) " among cards in your graveyard, hand, and library"))),
          holding graveyard (Grammar.before "there is " (Grammar.after (one Noun.Card) " in your graveyard")),
          holding (Count.members Zone.Library Reference.you) (Grammar.before "there are " (Grammar.after (Grammar.admitting (const ((/= Filter.And []) . snd)) (many Noun.Card)) " in your library")),
          Syntax.Scope.rarely (holding (Count.members Zone.Hand Reference.you) (Grammar.before "there are " (Grammar.after (many Noun.Card) " in your hand"))),
          holding (Count.members Zone.Exile (PlayerRef.Relative PlayerRelation.AnyPlayer)) (Grammar.before "there are " (Reference.noting (\_ s -> s {Syntax.Scope.antecedent = [Target.selfSlot], Syntax.Scope.plural = False}) (Grammar.both (Grammar.after CounterWord.quantifier " ") (Exiled.described Oracle.Filter.Plural)))),
          holding (Count.members Zone.Exile (PlayerRef.Relative PlayerRelation.AnyPlayer)) (Grammar.partial (\(q, f) -> Just (q, Exiled.among f)) (\(q, f) -> fmap ((,) q) (Exiled.apart f)) (Grammar.choice [Grammar.after (one Noun.Card) (" is exiled with " <> Reference.self), Syntax.Scope.rarely (Grammar.after (one Noun.Card) " is exiled with it")])),
          holding permanents (Grammar.before "there are " (Grammar.after (many Noun.Permanent) " on the battlefield")),
          holding permanents (Grammar.after (many Noun.Permanent) " are on the battlefield"),
          holding permanents (Grammar.before "there is " (Grammar.after (one Noun.Permanent) " on the battlefield")),
          Syntax.Scope.rarely (holding permanents (Grammar.after (one Noun.Permanent) " is on the battlefield")),
          -- "An Equipment named Groom's Finery is attached to a creature you control".
          holding permanents (besides (Filter.AttachedTo (Filter.And [Filter.HasCardType CardType.Creature, held PlayerRelation.You])) (Grammar.after (one Noun.Permanent) " is attached to a creature you control")),
          together,
          holding casts (controlling PlayerRelation.You (Grammar.before "you've cast " (Grammar.after cast " this turn"))),
          drawn (Grammar.before "you've drawn " (Grammar.after CounterWord.quantifier " cards this turn")),
          delirium (Grammar.before "there are " (Grammar.after CounterWord.quantifier " card types among cards in your graveyard")),
          typed (Count.members Zone.Exile Count.anyone Exiled.linked) . Reference.noting (\_ s -> s {Syntax.Scope.antecedent = [Target.selfSlot], Syntax.Scope.plural = False}) $ Grammar.before "there are " (Grammar.after CounterWord.quantifier (" card types among cards exiled with " <> Reference.self)),
          -- CR 700.4, CR 608.2i.
          holding Count.dying (Grammar.after (Grammar.partial (\f -> Just ((Comparison.AtLeast, 1), f)) (\(n, f) -> Monad.guard (n == (Comparison.AtLeast, 1) && not (Foldable.any Noun.isHeld (Noun.conjuncts f))) *> Just f) (Cost.articled Noun.Permanent)) " died this turn"),
          holding sacrificed (controlling PlayerRelation.You (Grammar.before "you've sacrificed " (Grammar.after (one Noun.Permanent) " this turn"))),
          some "you gained life this turn" gained,
          Syntax.Scope.rarely (some "you've gained life this turn" gained),
          reaching gained (Grammar.before "you've gained " (Grammar.after Grammar.digits " or more life this turn")),
          some "you attacked this turn" (Quantity.AttackersDeclaredThisTurn Reference.you),
          some "you've committed a crime this turn" (Quantity.Tallied TurnTally.CrimesCommitted Reference.you),
          Grammar.exactly "no spells were cast last turn" (Comparing.compares lastCast Comparison.Exactly 0),
          reaching lastCast (Grammar.before "a player cast " (Grammar.after Number.several " or more spells last turn")),
          some "it's night" (Quantity.HasDaytime Daytime.Night),
          some "it's day" (Quantity.HasDaytime Daytime.Day),
          matched (Grammar.choice [Grammar.exactly "your life total" (Quantity.LifeTotal Reference.you), Grammar.before "the number of " (Count.counting Oracle.Filter.Plural)]) (Grammar.choice [Count.amount, Grammar.exactly "your starting life total" (Quantity.StartingLifeTotal (StartingLifeTotal.MkStartingLifeTotal Reference.you LifeStart.AsGameBegan))]),
          Grammar.embed (Comparing.compares (Quantity.LifeTotal Reference.you) Comparison.LessThan) (\c -> case c of Condition.Compares (Compares.MkCompares _ _ (Quantity.Literal k)) -> Just k; _ -> Nothing) (Grammar.before "your life total is less than " Grammar.digits),
          foremost,
          -- CR 700.5.
          Grammar.partial (\(q, k) -> Monad.guard (isDevotion q) *> Just (Comparing.compares q Comparison.LessThan k)) (\c -> case c of Condition.Compares (Compares.MkCompares q Comparison.LessThan (Quantity.Literal k)) | isDevotion q -> Just (q, k); _ -> Nothing) (Grammar.both Count.term (Grammar.before " is less than " Number.several)),
          Grammar.partial (\(q, k) -> Monad.guard (isDevotion q) *> Just (Comparing.compares q Comparison.AtLeast k)) (\c -> case c of Condition.Compares (Compares.MkCompares q Comparison.AtLeast (Quantity.Literal k)) | isDevotion q -> Just (q, k); _ -> Nothing) (Grammar.both Count.term (Grammar.before " is " (Grammar.after Number.several " or greater"))),
          life (Grammar.before "your life total is " (Grammar.after Grammar.digits " or less")),
          life (Grammar.before "you have " (Grammar.after Grammar.digits " or less life")),
          holding permanents (besides (Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.You)) (Grammar.after (one Noun.Permanent) " is attacking you")),
          holding permanents (besides (Filter.IsAttacking Nothing) (Grammar.after (one Noun.Permanent) " is attacking")),
          holding permanents (besides (Filter.IsBlocking Nothing) (Grammar.after (one Noun.Permanent) " is blocking")),
          holding permanents (besides (Filter.IsAttacking Nothing) (Grammar.after (many Noun.Permanent) " are attacking")),
          holding casts (controlling PlayerRelation.Opponent (Grammar.before "an opponent cast " (Grammar.after (one Noun.Spell) " this turn"))),
          some "an opponent gained life this turn" (Quantity.LifeChanged (LifeTally.MkLifeTally (PlayerRef.Relative PlayerRelation.Opponent) LifeDirection.Gained WhichTurn.ThisTurn)),
          Grammar.before "at least " castFor,
          Grammar.partial (const (Just fought)) (\c -> Monad.guard (c == fought) *> Just Target.selfSlot) (Grammar.after Reference.source " attacked or blocked this combat"),
          Grammar.partial (Just . snd) (\c -> Just (Target.selfSlot, c)) (Grammar.both (Grammar.after (Reference.possessed Reference.source) " ") statistic),
          Grammar.partial (Just . snd) (\c -> Just ((), c)) (Grammar.both (itself "its ") statistic),
          about (itself "it's "),
          about (itself "it is "),
          about named,
          lacking (itself "it isn't "),
          lacking unnamed
        ]

-- | How often this ability has resolved this turn (CR 608.2i).
resolved :: Quantity.Quantity
resolved = Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot (SlotName.MkSlotName (Text.pack "thisAbility")) (Quantity.TimesHappened (TimesHappened.MkTimesHappened (Happening.ToAbility AbilityAct.Resolved) WhichTurn.ThisTurn)))

nth :: Grammar Integer
nth = Grammar.spelled (Foldable.concatMap (\n -> fmap (\w -> (w, n)) (Prose.ordinal n)) [1 .. 10])

-- | "This ability resolves for the third time this turn", as it does.
recurring :: Grammar Condition.Condition
recurring = Comparing.threshold (Comparing.compares resolved Comparison.Exactly) (Grammar.before "this ability resolves for the " (Grammar.closed nth " time this turn"))

-- | What happened this turn (CR 608.2i), or in the game.
happened :: Grammar Condition.Condition
happened =
  let yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      theirs = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)
      landfall :: ((Comparison.Comparison, Integer), Noun.Conjunct)
      landfall = ((Comparison.AtLeast, 1), Filter.HasCardType CardType.Land)
      arrivedIn zone = EventShape.CardArrivedIn CardArrivedIn.MkCardArrivedIn {CardArrivedIn.to = zone, CardArrivedIn.excluding = Set.empty, CardArrivedIn.turn = WhichTurn.ThisTurn}
      leftFrom = EventShape.MovedFrom
      died = Count.dying
      owned = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)
      changed direction who turn = Quantity.LifeChanged (LifeTally.MkLifeTally who direction turn)
      gained = changed LifeDirection.Gained Reference.you WhichTurn.ThisTurn
      lost = changed LifeDirection.Lost Reference.you WhichTurn.ThisTurn
      -- CR 702.185c.
      void = Condition.Any [Comparing.least 1 (Quantity.Count (Record.inHistory (leftFrom Zone.Battlefield) (Filter.Not (Filter.HasCardType CardType.Land)))), Comparing.least 1 (Quantity.SpellsCastUsingThisTurn KeywordFamily.Warp)]
      -- What was done at all, or never.
      ever :: Quantity.Quantity -> Condition.Condition
      ever = Comparing.least 1
      never q = Comparing.compares q Comparison.Exactly 0
      doing make = Grammar.embed (ever . make) (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Tallied _ player) _ _) | c == ever (make player) -> Just player; _ -> Nothing)
      uncast =
        Grammar.partial
          (Just . never . Quantity.Count)
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | c == never (Quantity.Count n) -> Just n; _ -> Nothing)
          (Record.cast CastWindow.ThisTurn (Grammar.partial (\(player, f) -> Just (f, player)) (\(f, player) -> Just (player, f)) (Grammar.both (Record.didn't "cast " "cast ") (Grammar.after (Cost.articled Noun.Spell) " this turn"))))
      parted player = changed LifeDirection.Lost player WhichTurn.ThisTurn
      attackers = Quantity.AttackersDeclaredThisTurn Reference.you
      acted acts = Quantity.Tallied (TurnTally.ActionsDone (Set.fromList acts)) Reference.you
      -- The most damage of a kind dealt to one of those players.
      worst relation kind = Comparing.mostOf relation (Quantity.DamageDealtToPlayersThisTurn DealtDamage.MkDealtDamage {DealtDamage.recipient = PlayerRef.Candidate, DealtDamage.kind = kind, DealtDamage.by = Nothing})
      harmed = do
        (noun, relation) <- [("an opponent", PlayerRelation.Opponent), ("a player", PlayerRelation.AnyPlayer)]
        (harm, kind) <- Record.kinds
        [ Grammar.exactly (noun <> " was dealt " <> harm <> " this turn") (ever (Record.dealtDamage relation kind)),
          Comparing.reached (worst relation kind) (Grammar.before (noun <> " was dealt ") (Grammar.closed Grammar.digits (" or more " <> harm <> " this turn")))
          ]
      loaded = Record.inHistory EventShape.CountersMoved
      put = Filter.CountersMovedThisTurn (CounterMotion.Put PlayerRelation.You)
      stormed = Quantity.Count ((Record.inHistory (EventShape.AttackerDeclared AttackWindow.ThisCombat) yours) {Count.Type.aggregation = Aggregation.Total (Quantity.Measure Measure.Power)})
      -- CR 508.1b, of the creatures a declaration was of.
      beset = Quantity.Count (Count.Type.MkCount (Scope.OverBound BoundReading.AsBound Trigger.attackingCreatures) (Filter.Or [Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.You), Filter.IsAttackingPlaneswalker PlayerRelation.You]) Aggregation.Members)
   in Grammar.choice
        [ Comparing.reached beset (Grammar.admitting (\s _ -> Syntax.Scope.antecedent s == [Trigger.attackingCreatures]) (Grammar.closed Number.several " or more of those creatures are attacking you and/or planeswalkers you control")),
          Comparing.tallying (Record.inHistory (arrivedIn Zone.Battlefield)) [yours] (Grammar.closed (Comparing.anySome Noun.Permanent) " entered the battlefield under your control this turn"),
          Grammar.exactly "you had a land enter the battlefield under your control this turn" (Comparing.least 1 (Quantity.Count (Record.inHistory (arrivedIn Zone.Battlefield) (Filter.And [Filter.HasCardType CardType.Land, yours])))),
          Comparing.tallying (Record.inHistory (arrivedIn Zone.Battlefield)) [theirs] (Grammar.closed (Comparing.anySome Noun.Permanent) " entered the battlefield under an opponent's control this turn"),
          -- "Another" is than the source.
          Comparing.tallying (Record.inHistory (arrivedIn Zone.Battlefield)) [yours] (Grammar.before "you had " (Grammar.closed (Grammar.admitting (const (/= landfall)) (Comparing.anySome Noun.Permanent)) " enter the battlefield under your control this turn")),
          Comparing.tallying (Record.inHistory (leftFrom Zone.Battlefield)) [yours] (Grammar.closed (Comparing.anySome Noun.Permanent) " left the battlefield under your control this turn"),
          Comparing.tallying died [theirs] (Grammar.closed (Comparing.anySome Noun.Permanent) " died under an opponent's control this turn"),
          Comparing.tallying died [owned] (Grammar.closed (Comparing.anySome Noun.Permanent) " was put into your graveyard from the battlefield this turn"),
          Comparing.tallying died [] (Grammar.closed (Comparing.anySome Noun.Permanent) " was put into a graveyard from the battlefield this turn"),
          Comparing.tallying (Record.inHistory (leftFrom Zone.Battlefield)) [yours] (Grammar.closed (Comparing.anySome Noun.Permanent) " you controlled left the battlefield this turn"),
          Comparing.tallying (Record.inHistory (leftFrom Zone.Battlefield)) [] (Grammar.closed (Comparing.anySome Noun.Permanent) " left the battlefield this turn"),
          Comparing.tallying (Record.inHistory (leftFrom Zone.Graveyard)) [owned] (Grammar.closed (Comparing.anySome Noun.Card) " left your graveyard this turn"),
          Comparing.tallying died [yours] (Grammar.closed (Comparing.anySome Noun.Permanent) " died under your control this turn"),
          Comparing.tallying died [yours] (Grammar.closed (Comparing.anySome Noun.Permanent) " you controlled died this turn"),
          Comparing.tallying died [] (Grammar.closed (Grammar.admitting (const ((/= (Comparison.AtLeast, 1)) . fst)) (Comparing.anySome Noun.Permanent)) " died this turn"),
          Grammar.exactly "a nonland permanent left the battlefield this turn or a spell was warped this turn" void,
          -- CR 700.11.
          Grammar.exactly "you descended this turn" (ever (Quantity.Count Record.descended)),
          uncast,
          Grammar.partial (Just . ever . Quantity.Count) (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | c == ever (Quantity.Count n) -> Just n; _ -> Nothing) Record.another,
          Grammar.embed (ever . parted) (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.LifeChanged t) _ _) | c == ever (parted (LifeTally.player t)) -> Just (LifeTally.player t); _ -> Nothing) (Grammar.admitting (const (/= Reference.you)) (Grammar.after (Record.did "lost" "lost") " life this turn")),
          doing Record.discarded (Grammar.after (Grammar.choice [Record.did "discarded" "discarded", Grammar.exactly "an opponent discarded" Record.opponent]) " a card this turn"),
          -- CR 508.1a.
          attacked " this turn",
          Grammar.exactly "you didn't attack with a creature this turn" (never attackers),
          Grammar.exactly "no creatures attacked this turn" (never (Quantity.Count (Record.attacked (Filter.And [])))),
          Comparing.tallying Record.sacrificed [yours] (Grammar.before "you sacrificed " (Grammar.closed (Comparing.anySome Noun.Permanent) " this turn")),
          Grammar.exactly "you created a token this turn" (ever (Quantity.Count Record.created)),
          -- CR 706.2.
          Grammar.embed
            (\n -> ever (Quantity.Tallied (TurnTally.DiceRolled (Just (Comparison.Exactly, Integer.toNaturalSaturating n))) Reference.you))
            (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Tallied (TurnTally.DiceRolled (Just (_, n))) _) _ _) -> Just (toInteger n); _ -> Nothing)
            (Grammar.before "you've rolled a " (Grammar.after Grammar.digits " this turn")),
          Comparing.reached (Quantity.Tallied (TurnTally.DiceRolled Nothing) Reference.you) (Grammar.before "you've rolled " (Grammar.closed Number.several " or more dice this turn")),
          -- CR 702.159a.
          Grammar.exactly "you've visited an Attraction this turn" (ever (Quantity.Tallied TurnTally.AttractionsVisited Reference.you)),
          Grammar.exactly "you've surveilled this turn" (ever (acted [PlayerAction.Surveil])),
          Grammar.exactly "you've scried or surveilled this turn" (ever (acted [PlayerAction.Scry, PlayerAction.Surveil])),
          -- CR 122.6.
          Grammar.exactly "you put a counter on a creature this turn" (ever (Quantity.Count (loaded (Filter.And [Filter.HasCardType CardType.Creature, put Nothing])))),
          Grammar.exactly "you've put one or more +1/+1 counters on a creature this turn" (ever (Quantity.Count (loaded (Filter.And [Filter.HasCardType CardType.Creature, put (Just CounterKind.PlusOnePlusOne)])))),
          Grammar.choice harmed,
          Comparing.reached gained (Grammar.before "you gained " (Grammar.closed Grammar.digits " or more life this turn")),
          Grammar.exactly "you lost life this turn" (Comparing.least 1 lost),
          Grammar.exactly "you've lost life this turn" (Comparing.least 1 lost),
          Grammar.exactly "you lost life last turn" (Comparing.least 1 (changed LifeDirection.Lost Reference.you WhichTurn.LastTurn)),
          Grammar.exactly "you gained or lost life this turn" (Condition.Any [Comparing.least 1 gained, Comparing.least 1 lost]),
          Grammar.exactly "an opponent lost life this turn" (Comparing.least 1 (Comparing.mostOf PlayerRelation.Opponent (changed LifeDirection.Lost PlayerRef.Candidate WhichTurn.ThisTurn))),
          -- CR 309.7.
          Grammar.exactly "you've completed a dungeon" (Comparing.least 1 (Quantity.Recorded PlayerRecord.DungeonsCompleted Reference.you)),
          Comparing.threshold (Comparing.compares resolved Comparison.Exactly) (Grammar.before "this is the " (Grammar.closed nth " time this ability has resolved this turn")),
          -- What a condition before it said in full.
          Syntax.Scope.rarely (Comparing.threshold (Comparing.compares resolved Comparison.Exactly) (Grammar.before "it's the " (Grammar.closed nth " time"))),
          -- CR 505.1.
          Grammar.exactly "it's your main phase" (Condition.Any [phase Phase.PrecombatMain, phase Phase.PostcombatMain]),
          Grammar.exactly "it's a main phase" (Condition.Any [phaseOf Count.anyone Phase.PrecombatMain, phaseOf Count.anyone Phase.PostcombatMain]),
          -- CR 508.1a: what attacked, with its power as the turn's record has it.
          Comparing.reached stormed (Grammar.before "you attacked with creatures with total power " (Grammar.closed Grammar.digits " or greater this combat")),
          Grammar.exactly "it's the first combat phase of the turn" (Comparing.compares (Quantity.PhasesBegunThisTurn PhaseSelector.CombatPhase) Comparison.Exactly 1)
        ]

-- | "You attacked with three or more creatures", what is said of when following
-- (CR 508.1a).
attacked :: String -> Grammar Condition.Condition
attacked ending =
  let yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      kind = Grammar.admitting (const ((/= Filter.HasCardType CardType.Creature) . snd)) (Comparing.anySome Noun.Permanent)
   in Grammar.before "you attacked with " $
        Grammar.choice
          [ Comparing.reached (Quantity.AttackersDeclaredThisTurn Reference.you) (Grammar.closed Number.several (" or more creatures" <> ending)),
            Comparing.tallying Record.attacked [yours] (Grammar.closed kind ending),
            Grammar.exactly (Reference.self <> ending) (Comparing.least 1 (Quantity.Count (Record.attacked Filter.IsSource)))
          ]

-- | A phase of your turn.
phase :: Phase.Phase -> Condition.Condition
phase = phaseOf Reference.you

-- | A phase of those players' turns.
phaseOf :: PlayerRef.PlayerRef -> Phase.Phase -> Condition.Condition
phaseOf who p = Condition.During (DuringPhase.MkDuringPhase (PhaseSelector.Step p) (TurnScope.PlayersTurn who))

-- | How players and the source stand now.
standing :: (Noun.Conjunct -> Count.Count) -> (Count.Count -> Maybe Noun.Conjunct) -> Grammar Condition.Condition
standing ofSource sourceStatus =
  let yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      theirs = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)
      permanents = Count.members Zone.Battlefield Count.anyone
      designated designation = Comparing.least 1 (Quantity.HasPlayerDesignation (PlayerDesignationTally.MkPlayerDesignationTally Reference.you designation))
      players relation f = Count.Type.MkCount (Scope.OverPlayers (PlayerRef.Relative relation)) f Aggregation.Members
      -- That player's life is at least the most any opponent has.
      unbeaten slot = Condition.Compares (Compares.MkCompares (Quantity.LifeTotal (PlayerRef.InSlot slot)) Comparison.AtLeast (Comparing.mostOf PlayerRelation.Opponent (Quantity.LifeTotal PlayerRef.Candidate)))
      totalled measure = Quantity.Count ((permanents (Filter.And [Filter.HasCardType CardType.Creature, yours])) {Count.Type.aggregation = Aggregation.Total (Quantity.Measure measure)})
      total literal measure = Comparing.reached (totalled measure) (Grammar.before ("creatures you control have total " <> literal <> " ") (Grammar.closed Grammar.digits " or greater"))
      hand = Count.members Zone.Hand
      fuller = Condition.Compares (Compares.MkCompares (Quantity.Count (hand Reference.you (Filter.And []))) Comparison.GreaterThan (Comparing.mostOf PlayerRelation.Opponent (Quantity.Count (hand Count.anyone (Filter.HeldByRecipient Holder.Owner)))))
      itself literal = Grammar.partial (\slot -> Monad.guard (slot == Target.selfSlot) *> Just ()) (const (Just Target.selfSlot)) (Reference.pronoun literal)
      about subject = Grammar.partial (Just . snd) (\c -> Just ((), c)) . Grammar.both subject
      -- The words saying what the source is, each with its verb.
      being literal = Grammar.choice (fmap (\subject -> about subject status) [named (" is " <> literal), itself ("it's " <> literal), Syntax.Scope.rarely (itself ("it is " <> literal))])
      named verb = Grammar.partial (const (Just ())) (const (Just Target.selfSlot)) (Grammar.closed Reference.source verb)
      status = Grammar.exactly "" ()
      sourced f = Comparing.least 1 (Quantity.Count (ofSource f))
      noted f literal = Grammar.partial (const (Just (sourced f))) (\c -> Monad.guard (c == sourced f) *> Just ()) (being literal)
      attached literal subtype = noted (Filter.HasAttached (Filter.HasSubtype subtype)) literal
      hosted = Filter.AttachedTo (Filter.HasCardType CardType.Creature)
      -- "~ is an enchantment".
      typed =
        Grammar.embed
          sourced
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> sourceStatus n; _ -> Nothing)
          (Grammar.admitting (const (\f -> case f of Filter.HasCardType _ -> True; Filter.HasSubtype _ -> True; _ -> False)) (Cost.articled Noun.Permanent))
      -- "~ is named ~", which a change of name may have made untrue.
      titled =
        Grammar.embed
          (sourced . Filter.HasName)
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | Just (Filter.HasName name) <- sourceStatus n -> Just name; _ -> Nothing)
          (Grammar.before (Reference.self <> " is named ") Reference.cardName)
      -- "It" is the source after this.
      intense = Reference.noting (\_ s -> s {Syntax.Scope.antecedent = [Target.selfSlot], Syntax.Scope.befallen = [], Syntax.Scope.gathered = Nothing, Syntax.Scope.plural = False})
      typedOf = Grammar.choice (fmap (\subject -> about subject typed) [named " is ", itself "it's "])
      entered = Comparing.least 1 Quantity.EnteredThisTurn
      before = Comparing.least 1 (Quantity.DeclaredDuring AttackedDuring.TheirLastTurn (Set.singleton CombatPart.Attacker) Reference.you)
      absent = Comparing.compares Quantity.EnteredThisTurn Comparison.Exactly 0
      suffered = Quantity.DamageDealtThisTurn ObjectDamage.MkObjectDamage {ObjectDamage.direction = DamageDirection.DealtTo, ObjectDamage.by = Nothing, ObjectDamage.kind = Nothing, ObjectDamage.to = Nothing, ObjectDamage.extent = DamageExtent.Overall, ObjectDamage.excess = False}
      -- What the source did this turn, its arrival being a number of its own.
      past =
        Grammar.embed
          (\f -> case f of Filter.Not g -> Comparing.compares (Quantity.Count (ofSource g)) Comparison.Exactly 0; _ -> sourced f)
          ( \c -> case c of
              Condition.Compares (Compares.MkCompares (Quantity.Count n) comparison (Quantity.Literal k)) -> do
                f <- Monad.mfilter Past.isPast (sourceStatus n)
                case (comparison, k) of
                  (Comparison.AtLeast, 1) -> Just f
                  (Comparison.Exactly, 0) -> Just (Filter.Not f)
                  _ -> Nothing
              _ -> Nothing
          )
          (Grammar.admitting (const (not . arrival)) (Grammar.choice [Past.did Oracle.Filter.Singular, Noun.fought Oracle.Filter.Singular]))
      arrival f = case f of
        Filter.Not g -> arrival g
        Filter.EnteredThisTurn _ -> True
        _ -> False
      -- CR 122.6a.
      loaded who = sourced . Filter.CountersMovedThisTurn (CounterMotion.Put who)
      manaValues = Quantity.Count ((Count.members Zone.Graveyard Reference.you (Filter.And [])) {Count.Type.aggregation = Aggregation.Distinct DistinctOf.ManaValues})
      singly :: Grammar Noun.Conjunct -> Grammar ((Comparison.Comparison, Integer), Noun.Conjunct)
      singly = Grammar.partial (\f -> Just ((Comparison.Exactly, 1), f)) (\(n, f) -> Monad.guard (n == (Comparison.Exactly, 1)) *> Just f)
      -- What the source is attached to, blocking one of those or blocked by one.
      contending f =
        let some = Comparing.least 1 . Quantity.Count . permanents . Filter.And
            host = Filter.HasAttached Filter.IsSource
         in Condition.Any [some [host, Filter.IsBlocking (Just f)], some [f, Filter.IsBlocking (Just host)]]
      -- "There are more cards in your library than your starting deck" (CR 103.2a).
      outweighs (pile, zone, other, size) = Grammar.exactly ("there are more cards in your " <> pile <> " than your " <> other) (Condition.Compares (Compares.MkCompares (held zone) Comparison.GreaterThan size))
      held zone = Quantity.Count (Count.members zone Reference.you (Filter.And []))
      facing = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.HasDaytime Daytime.Day) (Quantity.HasDaytime Daytime.Night)))
   in Grammar.choice
        [ -- CR 120.1, CR 608.2i.
          Comparing.reached suffered (Grammar.partial (Just . fst) (Just . flip (,) Target.selfSlot) (Grammar.both (Grammar.closed Grammar.digits " or more damage was dealt to ") (Grammar.after (Grammar.admitting (\s slot -> slot == Target.selfSlot || Syntax.Scope.departed s == Just Target.selfSlot) (Reference.pronoun "it")) " this turn"))),
          -- CR 702.179e.
          Grammar.exactly "you have max speed" maxSpeed,
          -- CR 702.131c.
          Grammar.exactly "you have the city's blessing" (designated PlayerDesignation.CitysBlessing),
          Grammar.exactly "you have an enduring story" (designated PlayerDesignation.EnduringStory),
          -- CR 700.8c.
          Grammar.exactly "you have a full party" (Comparing.least 4 (Quantity.PartySize Reference.you)),
          Grammar.exactly "you control a commander" (Comparing.least 1 (Quantity.Count (permanents (Filter.And [Filter.IsCommander, yours])))),
          Comparing.tallying permanents [yours] (singly (Grammar.before "you control exactly one " (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Singular)))),
          Comparing.tallying permanents [theirs] (Grammar.before "your opponents control " (Grammar.both (Grammar.closed CounterWord.quantifier " ") (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)))),
          Comparing.reached (Quantity.Count (players PlayerRelation.Opponent (Filter.And []))) (Grammar.before "you have " (Grammar.closed Number.several " or more opponents")),
          Comparing.reached (Quantity.LifeTotal Reference.you) (Grammar.before "you have " (Grammar.closed Grammar.digits " or more life")),
          Grammar.embed unbeaten (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.LifeTotal (PlayerRef.InSlot slot)) _ _) | unbeaten slot == c -> Just slot; _ -> Nothing) (Grammar.before "no opponent has more life than " Reference.thatPlayer),
          total "power" Measure.Power,
          total "toughness" Measure.Toughness,
          Grammar.exactly "you have more cards in hand than each opponent" fuller,
          Comparing.compared manaValues (Grammar.before "there are " (Grammar.closed CounterWord.quantifier " mana values among cards in your graveyard")),
          Grammar.partial
            (\((comparison, k), q) -> Just (Comparing.compares q comparison k))
            (\c -> case c of Condition.Compares (Compares.MkCompares q comparison (Quantity.Literal k)) -> Just ((comparison, k), q); _ -> Nothing)
            (Grammar.before "there are " (Grammar.both (Grammar.closed CounterWord.quantifier " ") Count.heaped)),
          attached "equipped" (Subtype.Listed ListedSubtype.Equipment),
          attached "enchanted" (Subtype.Listed ListedSubtype.Aura),
          noted hosted "attached to a creature",
          -- CR 702.171b.
          noted (Filter.HasDesignation Designation.Saddled) "saddled",
          typedOf,
          Grammar.choice (fmap (\subject -> about subject past) [named " ", itself "it "]),
          Grammar.exactly (Reference.self <> " didn't enter this turn") absent,
          Grammar.partial (const (Just before)) (\c -> Monad.guard (c == before) *> Just ()) (Grammar.choice [named " attacked during your last turn", itself "it attacked during your last turn"]),
          Syntax.Scope.rarely (Grammar.exactly (Reference.self <> " didn't enter the battlefield this turn") absent),
          Grammar.exactly ("you've put one or more +1/+1 counters on " <> Reference.self <> " this turn") (loaded PlayerRelation.You (Just CounterKind.PlusOnePlusOne)),
          Grammar.exactly ("you put a counter on " <> Reference.self <> " this turn") (loaded PlayerRelation.You Nothing),
          Grammar.exactly ("a counter was put on " <> Reference.self <> " this turn") (loaded PlayerRelation.AnyPlayer Nothing),
          -- CR 509.1h.
          Grammar.partial (const (Just (Comparing.least 1 Quantity.WasBlockedThisTurn))) (\c -> Monad.guard (c == Comparing.least 1 Quantity.WasBlockedThisTurn) *> Just ()) (Grammar.choice [named " was blocked this turn", itself "it was blocked this turn"]),
          Grammar.choice (fmap outweighs [("graveyard", Zone.Graveyard, "library", held Zone.Library), ("library", Zone.Library, "starting deck", Quantity.StartingDeckSize Reference.you)]),
          -- CR 103.1.
          Grammar.choice (fmap (\verb -> Grammar.exactly ("you " <> verb <> " the starting player") (Comparing.compares (Quantity.IsStartingPlayer Reference.you) Comparison.Exactly 0)) ["weren't", "aren't"]),
          Grammar.exactly "you were the starting player" (Comparing.least 1 (Quantity.IsStartingPlayer Reference.you)),
          Grammar.embed
            (\slot -> Comparing.compares (Quantity.IsActivePlayer (PlayerRef.InSlot slot)) Comparison.Exactly 0)
            (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.IsActivePlayer (PlayerRef.InSlot slot)) _ _) -> Just slot; _ -> Nothing)
            (Grammar.before "it's not " (Grammar.closed (Reference.they "their") " turn")),
          Grammar.exactly (Reference.self <> " entered this turn") entered,
          PlayerCondition.condition,
          Grammar.partial (const (Just entered)) (\c -> Monad.guard (c == entered) *> Just ()) (itself "it entered this turn"),
          Grammar.exactly (Reference.self <> " is on the battlefield") there,
          Grammar.partial (const (Just there)) (\c -> Monad.guard (c == there) *> Just ()) (itself "it's on the battlefield"),
          Grammar.exactly (Reference.self <> " is in the command zone or on the battlefield") eminent,
          intense (Comparing.threshold (Comparing.compares Quantity.Intensity Comparison.Exactly) (Grammar.before (Reference.self <> "'s intensity is ") Grammar.digits)),
          intense (Comparing.reached Quantity.Intensity (Grammar.before (Reference.self <> "'s intensity is ") (Grammar.closed Grammar.digits " or more"))),
          titled,
          Grammar.exactly "it's neither day nor night" (Comparing.compares facing Comparison.AtMost 0),
          -- CR 509.1h.
          Grammar.partial (Just . fst) (\c -> Just (c, ())) (Grammar.both (Comparing.tallying permanents [Filter.IsBlocking (Just Filter.IsSource)] (Grammar.closed (Comparing.anySome Noun.Permanent) " are blocking ")) (itself "it")),
          Grammar.embed contending (\c -> case c of Condition.Any (Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) : _) | Filter.And [_, Filter.IsBlocking (Just f)] <- Count.Type.filter n -> Just f; _ -> Nothing) (Grammar.partial (Just . snd) (Just . (,) ()) (Grammar.both (Reference.lodged (<> " is") ["it's"] ()) (Grammar.before " blocking or blocked by " (Cost.articled Noun.Permanent)))),
          bearing False
        ]

-- | "~ is on the battlefield", no matter what it was.
there :: Condition.Condition
there = Comparing.least 1 (Quantity.Count (Count.members Zone.Battlefield Count.anyone Filter.IsSource))

-- | "~ is in the command zone or on the battlefield" (CR 113.6b).
eminent :: Condition.Condition
eminent = Condition.Any [there, Comparing.least 1 (Quantity.Count (Count.members Zone.Command Count.anyone Filter.IsSource))]

-- | "~ is on the battlefield or in exile", "~ is exiled", "~ is in exile with a fetch
-- counter on it", "~ is suspended" (CR 702.62b), which an ability
-- functioning there says (CR 113.6b).
astray :: Grammar Condition.Condition
astray =
  let exiled fs = Comparing.least 1 (Quantity.Count (Count.members Zone.Exile Count.anyone (Noun.conjunction (Filter.IsSource : fs))))
      match c = case c of
        Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | Filter.And [_, f] <- Count.Type.filter n, c == exiled [f] -> Just f
        _ -> Nothing
   in -- "It" is the source after this, a card to be put elsewhere where it is one.
      Reference.noting (\c s -> s {Syntax.Scope.antecedent = [Target.selfSlot], Syntax.Scope.befallen = [], Syntax.Scope.gathered = Nothing, Syntax.Scope.plural = False, Syntax.Scope.loosed = Monad.guard (c == exiled [] || Maybe.isJust (match c)) *> Just Target.selfSlot}) . Grammar.choice $
        [ Grammar.exactly (Reference.self <> " is on the battlefield or in exile") (Condition.Any [there, exiled []]),
          Grammar.exactly (Reference.self <> " is exiled") (exiled []),
          Grammar.exactly (Reference.self <> " is suspended") (exiled (Noun.conjuncts Reference.suspended)),
          Grammar.embed (exiled . pure) match (Grammar.before (Reference.self <> " is in exile with ") (CounterWord.borne Oracle.Filter.Singular))
        ]

-- | Where an ability functions whose "if" says where its source is, but for the
-- battlefield alone.
haunts :: Condition.Condition -> Set.Set Zone.Zone
haunts gate =
  let zoneOf c = case c of
        Condition.Compares (Compares.MkCompares (Quantity.Count n) Comparison.AtLeast (Quantity.Literal 1))
          | Scope.InZone zone <- Count.Type.scope n, Foldable.elem Filter.IsSource (Noun.conjuncts (Count.Type.filter n)) -> Just (InZone.zone zone)
        _ -> Nothing
      zones = Maybe.fromMaybe Set.empty $ case gate of
        Condition.Any cs -> fmap Set.fromList (traverse zoneOf cs)
        _ -> fmap Set.singleton (zoneOf gate)
   in if zones == Set.singleton Zone.Battlefield then Set.empty else zones

-- | It's one of your first three turns, and you were the starting player.
leading :: Condition.Condition
leading = Condition.All [yourTurn, Comparing.compares (Quantity.TurnsBegun TurnKind.AnyTurn TurnsSince.GameBegan Reference.you) Comparison.AtMost 3, Comparing.least 1 (Quantity.IsStartingPlayer Reference.you)]

-- | "~ is in your graveyard", which an ability functioning there says (CR 113.6b).
buried :: Condition.Condition
buried = Comparing.least 1 (Quantity.Count (Count.members Zone.Graveyard Reference.you Filter.IsSource))

-- | "~ is in your graveyard or on the battlefield", likewise of both.
abroad :: Condition.Condition
abroad = Condition.Any [there, buried]

-- | CR 702.179e.
maxSpeed :: Condition.Condition
maxSpeed = Comparing.least 4 (Quantity.Speed Reference.you)

-- | Two numbers, how the first stands to the second (CR 107.1), and no printed
-- number, which "3 or less" says.
matched :: Grammar Quantity.Quantity -> Grammar Quantity.Quantity -> Grammar Condition.Condition
matched left right =
  let how (comparison, joint) =
        Grammar.partial
          (\(q, k) -> Monad.guard (not (isPrinted k)) *> Just (Condition.Compares (Compares.MkCompares q comparison k)))
          (\c -> case c of Condition.Compares (Compares.MkCompares q x k) | x == comparison, not (isPrinted k) -> Just (q, k); _ -> Nothing)
          (Grammar.both (Grammar.after left joint) right)
   in Grammar.choice
        ( fmap how [(Comparison.AtMost, " is less than or equal to "), (Comparison.LessThan, " is less than "), (Comparison.GreaterThan, " is greater than "), (Comparison.AtLeast, " is greater than or equal to "), (Comparison.Exactly, " is equal to ")]
            <> fmap (Syntax.Scope.rarely . how) [(Comparison.AtMost, " is equal to or less than "), (Comparison.LessThan, " was less than ")]
        )

-- | "That player chooses self", of one word of those they were to choose from
-- (CR 608.2d).
answering :: Grammar Condition.Condition
answering =
  let among s = Grammar.choice $ do
        Syntax.Scope.Word ws <- Set.toList (Syntax.Scope.choices s)
        (w, n) <- zip ws [1 ..]
        player <- ["that player", "the player"]
        [Grammar.exactly (player <> " chooses " <> Text.unpack (Text.toLower w)) (Comparing.compares (Quantity.ChosenNumber ChoiceOrdinal.Latest Nothing) Comparison.Exactly n)]
   in Grammar.mentioning " chooses " Grammar.MkGrammar {Grammar.opens = Grammar.starting ["that player chooses ", "the player chooses "], Grammar.parse = \s t -> Grammar.parse (among s) s t, Grammar.render = \s c -> Grammar.render (among s) s c}

-- | "Enchanted creature is red", "equipped creature has flying" (CR 303.4b).
ofHost :: Grammar Condition.Condition
ofHost =
  let standing_ = Filter.And . (Filter.IsHostOfSource :) . Noun.conjuncts
      its = Grammar.partial (const (Just ())) (const (Just (ObjectRef.EachMatching Filter.IsHostOfSource))) Reference.hosting
      -- "A creature with the greatest power" is one to choose, among those that
      -- could be, and here there is no other.
      alone f = Foldable.all (\g -> case g of Filter.Measures m | Operand.OfEachOtherCandidate _ <- Measures.operand m -> False; _ -> True) (Noun.conjuncts f)
      posed = Grammar.choice [Grammar.admitting (const alone) quality, Grammar.exactly "face down" Filter.IsFaceDown]
   in Grammar.embed
        (\((), f) -> Comparing.least 1 (Quantity.Count (Count.members Zone.Battlefield Count.anyone (standing_ f))))
        (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | Filter.And (Filter.IsHostOfSource : fs@(_ : _)) <- Count.Type.filter n -> Just ((), Noun.conjunction fs); _ -> Nothing)
        ( Grammar.choice
            [ Grammar.both (Grammar.after its " is ") posed,
              Grammar.both (Grammar.after its " isn't ") (Grammar.embed Filter.Not (\f -> case f of Filter.Not g -> Just g; _ -> Nothing) posed),
              Grammar.both (Grammar.after its " has ") able,
              Grammar.both (Grammar.after its " doesn't have ") unable,
              Grammar.both (Grammar.after (Reference.possessed its) " ") (Noun.measuredBy " is ")
            ]
        )

-- | What an object is said to be: "red", "tapped", "a Spider".
quality :: Grammar Noun.Conjunct
quality = Grammar.choice [Noun.adjective, Noun.colored, Grammar.exactly "enchanted or equipped" (Filter.HasAttached (Filter.Or [Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura), Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment)])), Grammar.exactly "renowned" (Filter.HasDesignation Designation.Renowned), Grammar.exactly "all colors" (Noun.colorCount Comparison.AtLeast 5), ofKind Noun.Permanent, ofKind Noun.Spell]

-- | "A Spider", of an object of that kind.
ofKind :: Noun.Kind -> Grammar Noun.Conjunct
ofKind k = Grammar.admitting (const (\f -> f /= Filter.And [] && not (Foldable.any (\g -> case g of Filter.Not Filter.IsSource -> True; Filter.Not (Filter.IsBound _) -> True; _ -> False) (Noun.conjuncts f)))) (Cost.single k)

-- | "It has flying", "that creature doesn't have toxic" (CR 702).
able, unable :: Grammar Noun.Conjunct
able = Grammar.choice [Grammar.embed Filter.HasKeyword (\f -> case f of Filter.HasKeyword k -> Just k; _ -> Nothing) Noun.keyword, Noun.keywordFamily]
unable = Grammar.embed Filter.Not (\f -> case f of Filter.Not g -> Just g; _ -> Nothing) able

-- | What the object named last is on the battlefield, or was as it last existed
-- (CR 608.2h): "it's a Spider", "it was an artifact", "you
-- controlled that permanent".
ofNamed :: Grammar Condition.Condition
ofNamed =
  let -- What only a record of the object has.
      records = [(Filter.IsToken, Quantity.WasToken), (Filter.IsAttacking Nothing, Quantity.WasAttacking Nothing)]
      then_ slot f = case f of
        Filter.Not g | Just q <- lookup g records -> Comparing.compares (recorded slot q) Comparison.Exactly 0
        _ -> Comparing.least 1 (maybe (Quantity.Count (Count.Type.MkCount (Scope.OverBound BoundReading.AsBound slot) f Aggregation.Members)) (recorded slot) (lookup f records))
      recorded slot = Quantity.AgainstSlot . AgainstSlot.MkAgainstSlot slot
      past c = case c of
        Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | Scope.OverBound _ slot <- Count.Type.scope n -> Just (slot, Count.Type.filter n)
        Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot q)) comparison _) -> fmap (\(f, _) -> (slot, if comparison == Comparison.Exactly then Filter.Not f else f)) (Foldable.find ((== q) . snd) records)
        _ -> Nothing
      now slot f = if token f then then_ slot f else lying Zone.Battlefield slot f
      lying zone slot f = Comparing.least 1 (Quantity.Count (Count.members zone Count.anyone (Filter.And (Filter.IsBound slot : Noun.conjuncts f))))
      -- A card still where it was targeted: "return target card from your graveyard to
      -- your hand if it shares ...".
      inGrave s slot = fmap fst (Syntax.Scope.interred s) == Just slot && Syntax.Scope.risen s /= Just slot
      present c = case c of
        Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | Filter.And (Filter.IsBound slot : fs@(_ : _)) <- Count.Type.filter n -> Just (slot, Noun.conjunction fs)
        _ -> Monad.mfilter (token . snd) (past c)
      -- One that has left was no token all the same (CR 603.4).
      token f = f == Filter.Not Filter.IsToken
      standing_ = Grammar.choice [described "" (Reference.pronoun "it's "), described " is " Reference.that, denying "" (Reference.pronoun "it isn't "), Syntax.Scope.rarely (denying "" (Reference.pronoun "it's not ")), denying " isn't " Reference.that, akin, augmentable]
      -- Success!, Really Epic Punch: the one "or" across a supertype and a keyword.
      augmentable :: Grammar (SlotName.SlotName, Filter.Filter Keyword.Keyword)
      augmentable = Grammar.both (another (Reference.pronoun "it's ")) (Grammar.exactly "a host or has augment" (Filter.Or [Filter.HasSupertype (Supertype.Unlisted UnlistedSupertype.Host), Filter.HasKeywordFamily KeywordFamily.Augment]))
      -- Nothing is said to share with itself.
      akin = Grammar.admitting (const (\(slot, f) -> Foldable.notElem (Noun.likenessOf f) [Nothing, Just (Anchor.Bound Nothing slot)])) (Grammar.both (another (Grammar.choice [Reference.pronoun "it", Reference.that])) (Noun.akinAs " shares " " doesn't share "))
      denying verb = Grammar.embed (fmap Filter.Not) (traverse (\f -> case f of Filter.Not g -> Just g; _ -> Nothing)) . described verb
      -- No spell is on the battlefield, so one is asked of as it is or was.
      aSpell s = Foldable.elem (Text.pack "spell") (Syntax.Scope.called s)
      another = Grammar.admitting (\s slot -> slot /= Target.selfSlot && Maybe.isNothing (Syntax.Scope.pile s))
      -- What paid the cost, a card discarded being one still.
      spent = Grammar.choice [both_ (/= Target.discardedSlot) quality, both_ (== Target.discardedSlot) (Grammar.choice [Noun.adjective, Noun.colored, ofKind Noun.Card])]
      both_ which = Grammar.both (Grammar.admitting (const which) (Grammar.after Reference.victim " was "))
      unspent = Grammar.embed (fmap Filter.Not) (traverse (\f -> case f of Filter.Not g -> Just g; _ -> Nothing)) (Grammar.both (Grammar.admitting (const (== Target.discardedSlot)) (Grammar.after Reference.victim " wasn't ")) (ofKind Noun.Card))
      having = Grammar.choice [Grammar.both (another (Grammar.after present_ " has ")) able, Grammar.both (another (Grammar.after present_ " doesn't have ")) unable, Syntax.Scope.rarely (Grammar.both (another (Grammar.after present_ " had ")) able)]
      present_ = Grammar.choice [Reference.pronoun "it", Reference.that]
      -- Its number in hand, and one of the source's to beat.
      exceeding =
        Grammar.embed
          (\(slot, m) -> Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure m))) Comparison.GreaterThan (Quantity.Measure m)))
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure m))) Comparison.GreaterThan (Quantity.Measure n)) | m == n -> Just (slot, m); _ -> Nothing)
          (Grammar.both (another (Grammar.after present_ " has greater ")) (Grammar.after (Grammar.spelled [(Text.pack "power", Measure.Power), (Text.pack "toughness", Measure.Toughness), (Text.pack "mana value", Measure.ManaValue)]) (" than " <> Reference.self)))
      -- "It has greater power or toughness than ~": in either.
      surpassing =
        let over slot m = Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure m))) Comparison.GreaterThan (Quantity.Measure m))
            ruling slot = Condition.Any (fmap (over slot) [Measure.Power, Measure.Toughness])
         in Grammar.embed
              ruling
              (\c -> case c of Condition.Any (Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot _)) _ _) : _) -> Just slot; _ -> Nothing)
              (Grammar.after (another present_) (" has greater power or toughness than " <> Reference.self))
      -- "It entered from your graveyard or you cast it from your graveyard" (CR
      -- 400.7, CR 601.2a).
      raised =
        let ruling (slot, relation) = Condition.Any (fmap (Comparing.least 1 . Quantity.AgainstSlot . AgainstSlot.MkAgainstSlot slot) (risen relation))
         in Grammar.embed
              ruling
              (\c -> case c of Condition.Any (Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.EnteredFrom (InZone.MkInZone _ (PlayerRef.Relative relation))))) _ _) : _) -> Just (slot, relation); _ -> Nothing)
              (Grammar.both (another (Grammar.after present_ " ")) (Grammar.spelled graves))
      -- "One or more of them entered from a graveyard or was cast from a graveyard",
      -- whoever cast it.
      exhumed =
        let entered = Quantity.EnteredFrom (InZone.MkInZone Zone.Graveyard Count.anyone)
            wasCast_ = Quantity.WasCastFrom CastFrom.MkCastFrom {CastFrom.caster = Count.anyone, CastFrom.from = Just (InZone.MkInZone Zone.Graveyard Count.anyone), CastFrom.ordinal = Nothing}
            ruling slot = Comparing.least 1 (Quantity.Count (Count.Type.MkCount (Scope.OverBound BoundReading.AsBound slot) (Filter.And []) (Aggregation.Total (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus entered wasCast_))))))
         in Grammar.embed
              ruling
              (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | Scope.OverBound _ slot <- Count.Type.scope n -> Just slot; _ -> Nothing)
              (Grammar.admitting (\s slot -> Syntax.Scope.much s == Just (Quantity.BoundCount slot)) (Grammar.exactly "one or more of them entered from a graveyard or was cast from a graveyard" Target.becameSlot))
      -- CR 508.5, of the creature that attacked.
      besieged =
        Grammar.admitting
          (\s _ -> Foldable.elem Trigger.attackingCreature (Syntax.Scope.antecedent s))
          (Grammar.exactly "you're the defending player" (Comparing.least 1 (Quantity.Count (Count.Type.MkCount (Scope.OverPlayers (PlayerRef.DefendingPlayerOfBound Trigger.attackingCreature)) (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.You)) Aggregation.Members))))
      -- CR 601.2, CR 400.7d.
      wasCast =
        Grammar.embed
          (\(slot, (from, k)) -> Comparing.compares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.WasCastFrom from))) (if k then Comparison.AtLeast else Comparison.Exactly) (if k then 1 else 0))
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.WasCastFrom from))) comparison (Quantity.Literal k)) | (comparison, k) == (Comparison.AtLeast, 1) || (comparison, k) == (Comparison.Exactly, 0) -> Just (slot, (from, k == 1)); _ -> Nothing)
          ( Grammar.choice
              [ Grammar.both (another (Reference.pronoun "it")) (Grammar.spelled [(Text.pack " was cast", (whoeverCast Nothing, True)), (Text.pack " wasn't cast", (whoeverCast Nothing, False)), (Text.pack " was cast from your graveyard", (whoeverCast (Just Zone.Graveyard), True))]),
                Grammar.partial (\(b, slot) -> Just (slot, (youCast (Just Zone.Hand), b))) (\(slot, (from, b)) -> Monad.guard (from == youCast (Just Zone.Hand)) *> Just (b, slot)) (Grammar.both (Grammar.spelled [(Text.pack "you cast ", True), (Text.pack "you didn't cast ", False)]) (Grammar.after (another (Reference.pronoun "it")) " from your hand")),
                Grammar.partial (\slot -> Just (slot, (youCast Nothing, True))) (\(slot, x) -> Monad.guard (x == (youCast Nothing, True)) *> Just slot) (Grammar.before "you cast " (another (Reference.pronoun "it")))
              ]
          )
      yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      controlled :: Grammar SlotName.SlotName -> Grammar (SlotName.SlotName, Noun.Conjunct)
      controlled = Grammar.partial (\slot -> Just (slot, yours)) (\(slot, f) -> Monad.guard (f == yours) *> Just slot)
      -- What it did this turn, whatever became of it since.
      did =
        Grammar.embed
          (\(slot, f) -> case f of Filter.EnteredThisTurn _ -> arrived slot; _ -> then_ slot f)
          ( \c -> case c of
              Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot _)) _ _) | c == arrived slot -> Just (slot, Past.entered Nothing)
              _ -> Monad.mfilter (Past.isPast . snd) (past c)
          )
          (Grammar.admitting (const (not . partly . snd)) (Grammar.both (another (Grammar.after (Grammar.choice [those, Reference.asWorded]) " ")) (Past.did Oracle.Filter.Singular)))
      arrived slot = Comparing.least 1 (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot Quantity.EnteredThisTurn))
      -- The number says only that it entered.
      partly f = case f of
        Filter.Not (Filter.EnteredThisTurn _) -> True
        Filter.EnteredThisTurn _ -> f /= Past.entered Nothing
        _ -> False
      those = Reference.lastKnown $ Grammar.choice [Reference.pronoun "it", Reference.thatCalled (const (fmap Text.pack ["permanent", "creature", "artifact", "land", "enchantment"]))]
      -- "Its mana value was 3 or less".
      gauging (slot, f) = case f of
        Filter.Measures (Measures.MkMeasures m comparison (Operand.Literal n)) -> Just (Comparing.compares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure m))) comparison n)
        _ -> Nothing
      gauged c = case c of
        Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure m))) comparison (Quantity.Literal n)) -> Just (slot, Filter.Measures (Measures.MkMeasures m comparison (Operand.Literal n)))
        _ -> Nothing
      elsewhere q = case q of
        Quantity.AgainstSlot _ -> True
        _ -> False
      -- "It was kicked", of another spell (CR 702.33d).
      kicked :: Grammar (SlotName.SlotName, Noun.Conjunct)
      kicked = Grammar.both (another (Reference.pronoun "it")) (Grammar.exactly " was kicked" (Filter.Paid (KeywordDesignator.OfFamily KeywordFamily.Kicker)))
      -- "It has the same mana value as the discarded card".
      level =
        let of_ slot = Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure Measure.ManaValue))
            same a b = Condition.Compares (Compares.MkCompares (of_ a) Comparison.Exactly (of_ b))
            shown = Grammar.MkGrammar {Grammar.opens = Grammar.starting ["the revealed card"], Grammar.parse = \s t -> Grammar.parse (turned s) s t, Grammar.render = \s slot -> Grammar.render (turned s) s slot}
            -- The spell just named, a card having been revealed before it was.
            cast_ = Grammar.admitting (\s _ -> Maybe.isJust (Syntax.Scope.pile s) && Foldable.elem Trigger.castSpell (Syntax.Scope.befallen s)) (Grammar.exactly "it" Trigger.castSpell)
            turned s = Grammar.choice (foldMap (\p -> Monad.guard (Syntax.Scope.act p == Syntax.Scope.Revealed && Syntax.Scope.left p == Just 1) *> [Reference.noting Reference.reading (Grammar.exactly "the revealed card" (Syntax.Scope.cards p))]) (Syntax.Scope.pile s))
         in Grammar.embed
              (uncurry same)
              (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot a (Quantity.Measure Measure.ManaValue))) Comparison.Exactly (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot b _))) | c == same a b -> Just (a, b); _ -> Nothing)
              (Grammar.both (Grammar.choice [Grammar.admitting (\s slot -> slot /= Target.selfSlot && Maybe.isNothing (Syntax.Scope.pile s)) (Reference.pronoun "it"), cast_]) (Grammar.before " has the same mana value as " (Grammar.choice [Reference.victim, shown])))
      measuredOf = Reference.lastKnown (Grammar.choice [Reference.possessed Count.theSpell, Reference.possessed those, Reference.pronoun "its", Reference.possessed Reference.that])
      described verb subject = Grammar.both (another (Grammar.after subject verb)) quality
      -- Two kinds of namesake (CR 201.2a), and of neither or of either.
      namesakes slot =
        let creature = Filter.HasCardType CardType.Creature
            named = Filter.Shares Trait.Name (Anchor.Bound Nothing slot)
         in [ Count.members Zone.Battlefield Count.anyone (Filter.And [creature, yours, Filter.Not (Filter.IsBound slot), named]),
              Count.members Zone.Graveyard Reference.you (Filter.And [creature, named])
            ]
      novel = Condition.All . fmap (\n -> Comparing.compares (Quantity.Count n) Comparison.Exactly 0) . namesakes
      repeated = Condition.Any . fmap (Comparing.least 1 . Quantity.Count) . namesakes
      likened cs = case cs of
        Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) : _ -> Noun.boundIn (Count.Type.filter n)
        _ -> Nothing
      -- A card wherever it is: "if it's a Zombie card".
      carded = Grammar.both (another (Grammar.choice [Grammar.after (Reference.pronoun "it's") " ", Grammar.after Reference.that " is "])) (ofKind Noun.Card)
      -- "It has three or more +1/+1 counters on it".
      counted c = case c of
        Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot q)) _ _) -> slot /= Target.selfSlot && (case q of Quantity.ObjectCounters _ -> True; Quantity.ObjectCountersOfAnyKind -> True; _ -> False)
        _ -> False
      -- A card put into a hand is asked about where it is changed, by
      -- 'Parun.Oracle.Syntax.Perpetual.whichever'.
      found c = case past c of
        Just (slot, _) -> not (Syntax.Scope.isHanded slot)
        Nothing -> True
   in Grammar.admitting (const found) . Grammar.choice $
        [ Grammar.admitting (const counted) (bearing True),
          Grammar.embed novel (\c -> case c of Condition.All cs -> likened cs; _ -> Nothing) (Grammar.after (another (Reference.pronoun "it")) " doesn't have the same name as another creature you control or a creature card in your graveyard"),
          Grammar.embed repeated (\c -> case c of Condition.Any cs -> likened cs; _ -> Nothing) (Grammar.after (another (Reference.pronoun "it")) " has the same name as another creature you control or a creature card in your graveyard"),
          -- "If its power is less than or equal to ~'s power".
          matched (Grammar.admitting (const elsewhere) Count.characteristic) Count.amount,
          -- "The amount of mana spent to cast that spell was less than its mana value".
          matched (Grammar.before "the amount of mana spent to cast " (Count.spent ManaSpent.Total)) Count.amount,
          Grammar.partial gauging gauged (Grammar.choice (fmap (Grammar.both (another (Grammar.after measuredOf " ")) . Noun.measuredBy) [" is ", " was "] <> [Grammar.both (another (Grammar.after present_ " has ")) Noun.measured, Syntax.Scope.rarely (Grammar.both (another (Grammar.after those " had ")) Noun.measured)])),
          Grammar.embed (uncurry (lying Zone.Graveyard)) present (Grammar.admitting (\s (slot, _) -> inGrave s slot) akin),
          Grammar.embed (uncurry now) present (Grammar.admitting (\s (slot, f) -> not (aSpell s) && slot /= Target.becameSlot && not (inGrave s slot && Maybe.isJust (Noun.likenessOf f))) standing_),
          did,
          exceeding,
          PlayerCondition.ofHolder,
          level,
          -- A spell targeted.
          paidFor (\s slot -> Foldable.elem slot (Syntax.Scope.spells s)),
          surpassing,
          raised,
          exhumed,
          besieged,
          wasCast,
          Grammar.embed (uncurry then_) past (Grammar.choice [spent, unspent, having, kicked, described " was " those, Syntax.Scope.rarely carded, denying " wasn't " those, controlled (Grammar.before "you controlled " (another those))]),
          (Grammar.embed (uncurry then_) past standing_) {Grammar.parse = \s t -> Grammar.parse (Grammar.embed (uncurry then_) past (Grammar.admitting (const (\(slot, _) -> aSpell s || Syntax.Scope.lax s || slot == Target.becameSlot)) standing_)) s t}
        ]

-- | The counters on the source or the object named last (CR 122.1): "it has a
-- +1/+1 counter on it", "there are no depletion counters on ~", "it had counters
-- on it".
bearing :: Bool -> Grammar Condition.Condition
bearing existing =
  let on q slot = if slot == Target.selfSlot then q else Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot q)
      off q = case q of
        Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot n) -> (n, slot)
        _ -> (q, Target.selfSlot)
      make (slot, (q, (comparison, k))) = Comparing.compares (on q slot) comparison k
      match c = case c of
        Condition.Compares (Compares.MkCompares q comparison (Quantity.Literal k)) -> let (n, slot) = off q in Just (slot, (n, (comparison, k)))
        _ -> Nothing
      kinds = Grammar.embed Quantity.ObjectCounters (\q -> case q of Quantity.ObjectCounters k -> Just k; _ -> Nothing) CounterWord.counterKind
      many = Grammar.partial (\(n, q) -> Just (q, n)) (\(q, n) -> Just (n, q)) (Grammar.both (Grammar.closed CounterWord.quantifier " ") (Grammar.choice [Grammar.closed kinds " counters", Grammar.exactly "counters" Quantity.ObjectCountersOfAnyKind]))
      single :: Grammar (Quantity.Quantity, (Comparison.Comparison, Integer))
      single =
        Grammar.partial
          (\(n, kind) -> Monad.guard (n == Quantity.Literal 1) *> Just (Quantity.ObjectCounters kind, (Comparison.AtLeast, 1)))
          (\(q, n) -> case q of Quantity.ObjectCounters kind | n == (Comparison.AtLeast, 1) -> Just (Quantity.Literal 1, kind); _ -> Nothing)
          Cost.tallied
      anyKind, ones :: Grammar (Quantity.Quantity, (Comparison.Comparison, Integer))
      anyKind = Grammar.choice [Grammar.exactly "counters" (Quantity.ObjectCountersOfAnyKind, (Comparison.AtLeast, 1)), Grammar.exactly "one or more counters" (Quantity.ObjectCountersOfAnyKind, (Comparison.AtLeast, 1)), Grammar.exactly "a counter" (Quantity.ObjectCountersOfAnyKind, (Comparison.AtLeast, 1))]
      ones = Grammar.partial (\q -> Just (q, (Comparison.AtLeast, 1))) (\(q, n) -> Monad.guard (n == (Comparison.AtLeast, 1)) *> Just q) (Grammar.before "one or more " (Grammar.closed kinds " counters"))
      amounts = Grammar.choice [single, many, ones, anyKind]
      -- "It doesn't have a flying counter on it".
      none :: Grammar (Quantity.Quantity, (Comparison.Comparison, Integer))
      none = Grammar.partial (\(q, n) -> Monad.guard (n == (Comparison.AtLeast, 1)) *> Just (q, (Comparison.Exactly, 0))) (\(q, n) -> Monad.guard (n == (Comparison.Exactly, 0)) *> Just (q, (Comparison.AtLeast, 1))) single
      it = Reference.lastKnown (Reference.pronoun "it")
      self = Reference.noting (\slot s -> s {Syntax.Scope.antecedent = slot : filter (/= slot) (Syntax.Scope.antecedent s), Syntax.Scope.plural = False}) (Grammar.exactly Reference.self Target.selfSlot)
      flipped = Grammar.partial (\(a, b) -> Just (b, a)) (\(b, a) -> Just (a, b))
   in Grammar.embed make match . Grammar.choice $
        [ Grammar.both (Grammar.closed self " has ") (Grammar.closed amounts " on it"),
          Syntax.Scope.rarely (Grammar.both (Grammar.closed (Grammar.choice [self, it]) " doesn't have ") (Grammar.closed none " on it")),
          Grammar.both (Grammar.closed it " has ") (Grammar.closed amounts " on it"),
          Grammar.both (Grammar.closed it " had ") (Grammar.closed amounts " on it"),
          Syntax.Scope.rarely (Grammar.both (Grammar.closed (Reference.lastKnown Reference.that) " had ") (Grammar.closed amounts " on it")),
          Grammar.both (Grammar.closed (Grammar.choice [Reference.that, Grammar.admitting (const (/= Target.selfSlot)) (Reference.pronoun "it")]) " has ") (Grammar.closed amounts " on it")
        ]
          <> (Monad.guard existing *> [flipped (Grammar.both (Grammar.before "there are " (Grammar.closed many " on ")) (Grammar.choice [self, it]))])

-- | Whose graveyard something entered from or you cast it from, in words.
graves :: [(Text.Text, PlayerRelation.PlayerRelation)]
graves = fmap (\(whose, relation) -> (Text.pack ("entered from " <> whose <> " graveyard or you cast it from " <> whose <> " graveyard"), relation)) [("your", PlayerRelation.You), ("a", PlayerRelation.AnyPlayer)]

-- | Either of the ways out of it.
risen :: PlayerRelation.PlayerRelation -> [Quantity.Quantity]
risen relation =
  let graveyard = InZone.MkInZone Zone.Graveyard (PlayerRef.Relative relation)
   in [Quantity.EnteredFrom graveyard, Quantity.WasCastFrom CastFrom.MkCastFrom {CastFrom.caster = Reference.you, CastFrom.from = Just graveyard, CastFrom.ordinal = Nothing}]

-- | From where the source was cast, by whomever.
whoeverCast :: Maybe Zone.Zone -> CastFrom.CastFrom
whoeverCast from = (youCast from) {CastFrom.caster = Count.anyone}

youCast :: Maybe Zone.Zone -> CastFrom.CastFrom
youCast from = CastFrom.MkCastFrom {CastFrom.caster = Reference.you, CastFrom.from = fmap (\zone -> InZone.MkInZone zone Reference.you) from, CastFrom.ordinal = Nothing}

-- | A condition of how the source, or the spell it was, was cast and paid for (CR
-- 607.2i, CR 400.7d), which nothing changes once it is cast.
paid :: Grammar Condition.Condition
paid =
  let times = Quantity.TimesPaid
      -- "It", said of the source, or its name.
      source = Grammar.choice [Grammar.exactly Reference.self (), Grammar.partial (\slot -> Monad.guard (slot == Target.selfSlot) *> Just ()) (const (Just Target.selfSlot)) (Reference.pronoun "it")]
      asked c = Grammar.partial (const (Just c)) (\x -> Monad.guard (x == c) *> Just ())
      was literal c = asked c (Grammar.after source literal)
      withCost =
        Grammar.partial
          (\((), m) -> Just (Comparing.least 1 (times (KeywordDesignator.OfKeyword (Keyword.Kicker (manaAlone m))))))
          ( \c -> case c of
              Condition.Compares (Compares.MkCompares (Quantity.TimesPaid (KeywordDesignator.OfKeyword (Keyword.Kicker cost))) Comparison.AtLeast (Quantity.Literal 1)) -> do
                m <- Cost.Type.mana cost
                Monad.guard (cost == manaAlone m) *> Just ((), m)
              _ -> Nothing
          )
          (Grammar.both (Grammar.after source " was kicked with its ") (Grammar.after Cost.mana " kicker"))
      manaAlone m = Cost.Type.MkCost {Cost.Type.mana = Just m, Cost.Type.components = []}
      -- What no mana was spent on, cast or not (CR 601.2h).
      free = asked (Comparing.compares (Quantity.ManaSpent ManaSpent.Total) Comparison.AtMost 0) (Grammar.word "it wasn't cast or no mana was spent to cast it")
      evidence = Quantity.WasBound (SlotName.MkSlotName (Text.pack "thatCollectedEvidence"))
      spentOf wording kind = Quantity.ManaSpent (ManaSpent.OfType kind CostPortion.TotalCost wording)
      -- CR 207.2c's adamant, and "if {R} was spent to cast it".
      colored = Grammar.spelled ((Text.pack "colorless", ManaType.Colorless) : fmap (\c -> (Oracle.Filter.color c, ManaType.Colored c)) Color.five)
      symbol = Grammar.spelled ((Text.pack "{C}", ManaType.Colorless) : fmap (Bifunctor.bimap Text.pack ManaType.Colored) [("{W}", Color.White), ("{U}", Color.Blue), ("{B}", Color.Black), ("{R}", Color.Red), ("{G}", Color.Green)])
      -- "{W}{W}" is two of it. Three are said to be "at least three white mana".
      symbols :: Grammar (ManaType.ManaType, Integer)
      symbols = Grammar.partial (\ks -> case ks of k : _ | Foldable.all (== k) ks, Foldable.length ks < 3 -> Just (k, List.genericLength ks); _ -> Nothing) (\(k, n) -> Monad.guard (n < 3) *> Just (List.genericReplicate n k)) (Grammar.separated (Grammar.word "") symbol)
      written kind = if kind == ManaType.Colorless then ColorWording.Unwritten else ColorWording.Written
      adamant =
        Grammar.embed
          (\((k, kind), ()) -> Comparing.least k (spentOf (written kind) kind))
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.ManaSpent (ManaSpent.OfType kind _ _)) _ (Quantity.Literal k)) -> Just ((k, kind), ()); _ -> Nothing)
          (Grammar.both (Grammar.before "at least " (Grammar.both (Grammar.after Number.several " ") (Grammar.after colored " mana was spent to cast "))) source)
      spentSymbol =
        Grammar.embed
          (\((kind, k), ()) -> Comparing.least k (spentOf ColorWording.Unwritten kind))
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.ManaSpent (ManaSpent.OfType kind _ _)) _ (Quantity.Literal k)) -> Just ((kind, k), ()); _ -> Nothing)
          (Grammar.both (Grammar.after symbols " was spent to cast ") source)
      -- Of whichever color.
      alike =
        let ofOne k = Condition.Any (fmap (Comparing.least k . spentOf ColorWording.Unwritten . ManaType.Colored) Color.five)
         in Grammar.embed
              (\(k, ()) -> ofOne k)
              (\c -> case c of Condition.Any (Condition.Compares (Compares.MkCompares _ _ (Quantity.Literal k)) : _) -> Just (k, ()); _ -> Nothing)
              (Grammar.both (Grammar.before "at least " (Grammar.after Number.several " mana of the same color was spent to cast ")) source)
      hues = Comparing.reached (Quantity.ManaSpent ManaSpent.Colors) (Grammar.partial (Just . fst) (\k -> Just (k, ())) (Grammar.both (Grammar.after Number.several " or more colors of mana were spent to cast ") source))
      -- CR 107.4h.
      snowy =
        Grammar.admitting
          (\s _ -> Foldable.elem Trigger.castSpell (Syntax.Scope.befallen s))
          (Grammar.exactly "{S} of any of that spell's colors was spent to cast it" (Comparing.least 1 (Count.against Trigger.castSpell (Quantity.TagWasSpentOfOwnColor (ProductionTag.Supertype (Supertype.Listed ListedSupertype.Snow))))))
      treasure = Comparing.least 1 (Quantity.TagWasSpent (ProductionTag.Subtype (Subtype.Listed ListedSubtype.Treasure)))
      -- CR 207.2c's addendum.
      yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      addendum = Condition.All [Comparing.least 1 (Quantity.Count (Record.inHistory (EventShape.SpellCast CastWindow.ThisTurn) (Filter.And [Filter.IsSource, yours]))), Condition.Any [phase Phase.PrecombatMain, phase Phase.PostcombatMain]]
      onStack from = Comparing.least 1 (Quantity.Count (Count.members Zone.Stack Count.anyone (Filter.And [Filter.IsSource, Filter.WasCastFrom (Just from)])))
      asSpell = Grammar.admitting (\s _ -> not (Syntax.Scope.permanent s))
      -- The one teamwork ability it has (CR 702.194b).
      teamwork =
        let offering s = Grammar.choice (fmap (Grammar.exactly (Reference.self <> " was cast using teamwork") . Comparing.least 1 . times . KeywordDesignator.OfKeyword) (filter (\k -> case k of Keyword.Teamwork _ -> True; _ -> False) (Set.toList (Syntax.Scope.offers s))))
         in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (offering s) s t, Grammar.render = \s c -> Grammar.render (offering s) s c}
      announced =
        Grammar.admitting (\s _ -> Syntax.Scope.announced s) $
          Grammar.before "X is " (Comparing.compared (Quantity.InSlot Target.xSlot) (Grammar.partial (\(k, c) -> Just (c, k)) (\(c, k) -> Just (k, c)) (Grammar.both Grammar.digits (Grammar.choice [Grammar.exactly " or more" Comparison.AtLeast, Grammar.exactly " or less" Comparison.AtMost]))))
      extra =
        let asking s = Grammar.choice (foldMap (\slot -> [asked (Comparing.least 1 (Quantity.WasBound slot)) (Grammar.choice [Grammar.word (Reference.self <> "'s additional cost was paid"), Grammar.partial (\who -> Monad.guard (who == Target.selfSlot) *> Just ()) (const (Just Target.selfSlot)) (Grammar.after (Reference.pronoun "its") " additional cost was paid")])]) (Syntax.Scope.extra s))
         in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (asking s) s t, Grammar.render = \s c -> Grammar.render (asking s) s c}
      -- "The {1}{B} cost was paid", in place of its mana cost (CR 118.9).
      substituted =
        let taken = Quantity.WasBound (SlotName.MkSlotName (Text.pack "thatAlternativeCost"))
            asking m =
              Grammar.choice
                [ Grammar.partial (\x -> Monad.guard (x == m) *> Just (Comparing.least 1 taken)) (\c -> Monad.guard (c == Comparing.least 1 taken) *> Just m) (Grammar.before "the " (Grammar.after Cost.mana " cost was paid")),
                  Grammar.exactly "that cost wasn't paid" (Comparing.compares taken Comparison.Exactly 0)
                ]
            asked_ s = Grammar.choice (foldMap (pure . asking) (Syntax.Scope.substitute s))
         in Grammar.mentioning " cost was" Grammar.MkGrammar {Grammar.opens = Grammar.starting ["the ", "that "], Grammar.parse = \s t -> Grammar.parse (asked_ s) s t, Grammar.render = \s c -> Grammar.render (asked_ s) s c}
      kicked = times (KeywordDesignator.Printed (Just KeywordFamily.Kicker))
      uncastFromHand = Comparing.compares (Quantity.WasCastFrom (youCast (Just Zone.Hand))) Comparison.Exactly 0
      inHand = Filter.WasCastFrom (Just Zone.Hand)
      ownPile = Filter.HeldBy Holder.CastFromPile (ControllerRelation.Related PlayerRelation.You)
      ownHand = Filter.And [inHand, ownPile]
      stacked k f = Comparing.compares (Quantity.Count (Count.members Zone.Stack Count.anyone (Filter.And (Filter.IsSource : Noun.conjuncts f)))) (if k == 0 then Comparison.Exactly else Comparison.AtLeast) k
      -- The cost a keyword gives in place of the mana cost (CR 118.9).
      alternatively =
        Grammar.embed
          (Comparing.least 1 . Quantity.CastUsing . KeywordDesignator.OfFamily)
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.CastUsing (KeywordDesignator.OfFamily k)) Comparison.AtLeast (Quantity.Literal 1)) -> Just k; _ -> Nothing)
          (Grammar.closed (Grammar.choice [Grammar.before (Reference.self <> "'s ") other, Grammar.partial (Just . snd) (\k -> Just ((), k)) (Grammar.both (Grammar.partial (\slot -> Monad.guard (slot == Target.selfSlot) *> Just ()) (const (Just Target.selfSlot)) (Reference.pronoun "its ")) other)]) " cost was paid")
      -- Of the spell that became the source this turn (CR 400.7d), whatever has been
      -- named since: nothing else says what it was cast for.
      lately =
        Grammar.embed
          (\k -> Condition.All [Comparing.least 1 (Quantity.CastUsing (KeywordDesignator.OfFamily k)), Comparing.least 1 Quantity.EnteredThisTurn])
          (\c -> case c of Condition.All [Condition.Compares (Compares.MkCompares (Quantity.CastUsing (KeywordDesignator.OfFamily k)) _ _), _] -> Just k; _ -> Nothing)
          (Grammar.before "its " (Grammar.closed other " cost was paid this turn"))
      other = Grammar.spelled (Foldable.concatMap (\k -> fmap (\w -> (Text.toLower w, k)) (Oracle.Keyword.family k)) [KeywordFamily.Emerge, KeywordFamily.Freerunning, KeywordFamily.Madness, KeywordFamily.Mayhem, KeywordFamily.Prowl, KeywordFamily.Sneak, KeywordFamily.Spectacle, KeywordFamily.Surge])
      gifted = times (KeywordDesignator.Printed (Just KeywordFamily.Gift))
   in Grammar.choice
        [ free,
          was " was kicked" (Comparing.least 1 kicked),
          was " wasn't kicked" (Comparing.compares kicked Comparison.Exactly 0),
          withCost,
          -- CR 702.138b.
          was " escaped" (Comparing.least 1 (Quantity.CastUsing (KeywordDesignator.OfFamily KeywordFamily.Escape))),
          Grammar.exactly "the gift was promised" (Comparing.least 1 gifted),
          Grammar.exactly "the gift wasn't promised" (Comparing.compares gifted Comparison.Exactly 0),
          alternatively,
          lately,
          was " was cast" (Comparing.least 1 (Quantity.WasCastFrom (whoeverCast Nothing))),
          was " wasn't cast" (Comparing.compares (Quantity.WasCastFrom (whoeverCast Nothing)) Comparison.Exactly 0),
          was " was cast from your graveyard" (Comparing.least 1 (Quantity.WasCastFrom (whoeverCast (Just Zone.Graveyard)))),
          Grammar.partial (const (Just uncastFromHand)) (\c -> Monad.guard (c == uncastFromHand) *> Just ()) (Grammar.before "you didn't cast " (Grammar.after (Grammar.partial (\slot -> Monad.guard (slot == Target.selfSlot) *> Just ()) (const (Just Target.selfSlot)) (Reference.pronoun "it")) " from your hand")),
          asSpell (Grammar.exactly (Reference.self <> " was cast from your hand") (stacked 1 ownHand)),
          asSpell (Grammar.exactly (Reference.self <> " wasn't cast from your hand") (stacked 0 ownHand)),
          asSpell (Grammar.exactly (Reference.self <> " was cast from anywhere other than your hand") (stacked 1 (Filter.Or (fmap (Filter.WasCastFrom . Just) [Zone.Library, Zone.Graveyard, Zone.Exile, Zone.Command] <> [Filter.And [inHand, Filter.Not ownPile]])))),
          was " was bargained" (Comparing.least 1 (times (KeywordDesignator.OfKeyword Keyword.Bargain))),
          teamwork,
          Grammar.exactly "evidence was collected" (Comparing.least 1 evidence),
          -- CR 701.4b.
          Grammar.exactly "a Dragon was beheld" (Comparing.least 1 (Quantity.WasBound (SlotName.MkSlotName (Text.pack "thatBeheldObject")))),
          extra,
          substituted,
          Grammar.choice (fmap (\(words_, relation) -> was (" " <> Text.unpack words_) (Condition.Any (fmap (Comparing.least 1) (risen relation)))) graves),
          Grammar.exactly "tribute wasn't paid" (Comparing.compares Quantity.TributeWasPaid Comparison.AtMost 0),
          adamant,
          alike,
          hues,
          snowy,
          spentSymbol,
          asked treasure (Grammar.before "mana from a Treasure was spent to cast " source),
          -- What paid for the spell the event cast.
          paidFor (const (== Trigger.castSpell)),
          asSpell (Grammar.exactly ("you cast " <> Reference.self <> " during your main phase") addendum),
          asSpell (Grammar.exactly (Reference.self <> " was cast from a graveyard") (onStack Zone.Graveyard)),
          asSpell (Grammar.exactly (Reference.self <> " was cast from exile") (onStack Zone.Exile)),
          announced
        ]

-- | "No mana was spent to cast it", of such a spell (CR 601.2h).
paidFor :: (Syntax.Scope.Scope -> SlotName.SlotName -> Bool) -> Grammar Condition.Condition
paidFor admits =
  let bounded = Grammar.partial (\n -> Just (Comparison.AtLeast, n)) (\(c, n) -> Monad.guard (c == Comparison.AtLeast) *> Just n) (Grammar.after Number.several " or more")
   in Grammar.embed
        (\((comparison, k), slot) -> Comparing.compares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.ManaSpent ManaSpent.Total))) comparison k)
        (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot _)) comparison (Quantity.Literal k)) -> Just ((comparison, k), slot); _ -> Nothing)
        (Grammar.both (Grammar.after (Grammar.choice [bounded, Grammar.exactly "no" (Comparison.Exactly, 0)]) " mana was spent to cast ") (Grammar.admitting admits (Grammar.choice [Reference.thatSpell, Reference.pronoun "it"])))

-- | A condition a spell's own cost asks as it is cast, when it has not become
-- cast itself (CR 601.2f, CR 601.2i), so that "another spell" is any.
casting :: Grammar Condition.Condition
casting =
  let yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      cast f = Comparing.compares (Quantity.Count (Count.Type.MkCount (Scope.InHistory (EventShape.SpellCast CastWindow.ThisTurn)) f Aggregation.Members)) Comparison.AtLeast 1
      asked = Quantity.Count . Record.inHistory (EventShape.SpellCast CastWindow.OtherThanEvaluated)
      others c = case c of
        Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> Quantity.Count n == asked (Count.Type.filter n)
        _ -> False
   in Grammar.choice
        [ Grammar.admitting (const (not . others)) condition,
          Grammar.partial
            (\fs -> Just (cast (Noun.conjunction (yours : fs))))
            ( \c -> do
                Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) <- Just c
                let fs = List.delete yours (Noun.conjuncts (Count.Type.filter n))
                Monad.guard (c == cast (Count.Type.filter n) && Foldable.elem yours (Noun.conjuncts (Count.Type.filter n))) *> Just fs
            )
            (Grammar.before "you've cast another " (Grammar.after (Noun.phrase Noun.Spell Oracle.Filter.Singular) " this turn")),
          -- CR 702.166b.
          Grammar.exactly "it's bargained" (Comparing.compares (Quantity.TimesPaid (KeywordDesignator.OfKeyword Keyword.Bargain)) Comparison.AtLeast 1)
        ]

-- | A condition only a rule on attacking or blocking asks, of the player
-- attacked or attacking (CR 508.5, CR 506.2), as creatures are declared.
declaring :: Grammar Condition.Condition
declaring =
  let count = Quantity.Count . Count.members Zone.Battlefield Count.anyone
      yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      with g f = Noun.conjunction (Noun.conjuncts f <> [g])
      without g f = let fs = Noun.conjuncts f in Monad.guard (Foldable.elem g fs) *> Just (Noun.conjunction (filter (/= g) fs))
      many = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
      theirs :: Grammar ((Comparison.Comparison, Integer), Noun.Conjunct) -> Grammar Condition.Condition
      theirs =
        Grammar.embed
          (\((comparison, k), f) -> Comparing.compares (count (with (Filter.ControlledByRole PlayerRole.Defending) f)) comparison k)
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) comparison (Quantity.Literal k)) -> fmap ((,) (comparison, k)) (without (Filter.ControlledByRole PlayerRole.Defending) (Count.Type.filter n)); _ -> Nothing)
      one :: Grammar ((Comparison.Comparison, Integer), Noun.Conjunct)
      one = Grammar.partial (\f -> Just ((Comparison.AtLeast, 1), f)) (\(n, f) -> Monad.guard (n == (Comparison.AtLeast, 1)) *> Just f) (Cost.articled Noun.Permanent)
      outnumbering r literal =
        Grammar.embed
          (\f -> Condition.Compares (Compares.MkCompares (count (with yours f)) Comparison.GreaterThan (count (with (Filter.ControlledByRole r) f))))
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> without yours (Count.Type.filter n); _ -> Nothing)
          (Grammar.before "you control more " (Grammar.after many (" than " <> literal)))
   in Grammar.choice
        [ theirs (Grammar.before "defending player controls " (Grammar.choice [one, Grammar.both (Grammar.after CounterWord.quantifier " ") many])),
          outnumbering PlayerRole.Defending "defending player",
          outnumbering PlayerRole.Active "attacking player",
          -- What a rule on blocking it asks, when it attacks already (CR 506.5).
          Grammar.exactly "it's attacking alone" (Comparing.compares (count (Filter.IsAttacking Nothing)) Comparison.AtMost 1)
        ]

-- | What "unless" says of a rule applying while the condition fails: that
-- condition, held as the one under which the rule applies.
unless :: Grammar Condition.Condition
unless = Grammar.before " unless " (Grammar.partial opposite opposite condition)

-- | The condition holding exactly where this one doesn't, if there is one.
opposite :: Condition.Condition -> Maybe Condition.Condition
opposite c = case c of
  _ | Just d <- Trigger.unless c -> Just d
  Condition.Compares (Compares.MkCompares q Comparison.AtLeast (Quantity.Literal k)) -> Just (Comparing.compares q Comparison.AtMost (k - 1))
  Condition.Compares (Compares.MkCompares q Comparison.AtMost (Quantity.Literal k)) -> Just (Comparing.compares q Comparison.AtLeast (k + 1))
  Condition.Compares (Compares.MkCompares q Comparison.Exactly (Quantity.Literal 0)) | neverNegative q -> Just (Comparing.least 1 q)
  -- "~'s intensity is 4", or is below or above that, and that number once bound.
  Condition.Compares (Compares.MkCompares q Comparison.Exactly (Quantity.Literal k)) | intensive q -> Just (Condition.Any [Comparing.compares q Comparison.AtMost (k - 1), Comparing.least (k + 1) q])
  -- Every number is above another or is not (CR 107.1).
  Condition.Compares (Compares.MkCompares q comparison k) | not (isPrinted k) -> fmap (\d -> Condition.Compares (Compares.MkCompares q d k)) (lookup comparison [(Comparison.AtLeast, Comparison.LessThan), (Comparison.LessThan, Comparison.AtLeast), (Comparison.AtMost, Comparison.GreaterThan), (Comparison.GreaterThan, Comparison.AtMost)])
  Condition.All cs -> fmap Condition.Any (traverse opposite cs)
  Condition.Any cs -> fmap Condition.All (traverse opposite cs)
  _ -> Nothing

-- | Whether it is an intensity, or a number worked out ahead, as one is.
intensive :: Quantity.Quantity -> Bool
intensive q = case q of
  Quantity.Intensity -> True
  Quantity.InSlot _ -> True
  _ -> False

-- | Whether the number is one the text prints.
isPrinted :: Quantity.Quantity -> Bool
isPrinted q = case q of
  Quantity.Literal _ -> True
  _ -> False

-- | Whether exactly one of the two holds, however either is written.
opposes :: Condition.Condition -> Condition.Condition -> Bool
opposes c d = opposite c == Just d || opposite d == Just c

-- | Whether a quantity counts something, so is never below zero.
neverNegative :: Quantity.Quantity -> Bool
neverNegative q = case q of
  Quantity.InSlot _ -> True
  Quantity.BoundCount _ -> True
  Quantity.Count n -> Count.Type.aggregation n == Aggregation.Members
  Quantity.TimesPaid _ -> True
  Quantity.AsCast n -> neverNegative n
  Quantity.CastUsing _ -> True
  Quantity.EnteredThisTurn -> True
  Quantity.ManaSpent _ -> True
  Quantity.IsMonarch _ -> True
  Quantity.HasDesignation _ -> True
  Quantity.HasPlayerDesignation _ -> True
  Quantity.HasDaytime _ -> True
  Quantity.AttackersDeclaredThisTurn _ -> True
  Quantity.Tallied _ _ -> True
  Quantity.PlayersDealtDamage _ -> True
  Quantity.LifeChanged _ -> True
  Quantity.PartySize _ -> True
  Quantity.Recorded _ _ -> True
  Quantity.WasBound _ -> True
  Quantity.WasAttacking _ -> True
  Quantity.WasToken -> True
  Quantity.ObjectCounters _ -> True
  Quantity.ObjectCountersOfAnyKind -> True
  Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot _ n) -> neverNegative n
  _ -> False

-- | Whether nothing an instruction does can change the answer while the ability
-- resolves, so that asking twice is asking once (CR 608.2c).
settled :: Condition.Condition -> Bool
settled c = case c of
  Condition.Compares (Compares.MkCompares q _ k) -> fixed q && fixed k
  Condition.Any cs -> Foldable.all settled cs
  Condition.All cs -> Foldable.all settled cs
  Condition.During _ -> True
  Condition.IsNumber _ q -> fixed q

fixed :: Quantity.Quantity -> Bool
fixed q = case q of
  Quantity.Literal _ -> True
  Quantity.StartingLifeTotal _ -> True
  Quantity.InSlot slot -> slot == Target.xSlot
  Quantity.TimesPaid _ -> True
  Quantity.CastUsing _ -> True
  Quantity.AsCast _ -> True
  Quantity.ManaSpent _ -> True
  Quantity.TagWasSpent _ -> True
  Quantity.WasCastFrom _ -> True
  Quantity.WasBound _ -> True
  Quantity.TributeWasPaid -> True
  Quantity.IsActivePlayer _ -> True
  Quantity.AttackersDeclaredThisTurn _ -> True
  Quantity.PhasesBegunThisTurn _ -> True
  Quantity.TimesHappened _ -> True
  Quantity.EnteredThisTurn -> True
  Quantity.WasAttacking _ -> True
  Quantity.WasToken -> True
  Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot _ n) -> fixed n
  Quantity.Count n -> case Count.Type.scope n of
    Scope.InHistory (EventShape.SpellCast _) -> True
    -- What is on the stack is the spell resolving.
    Scope.InZone z -> InZone.zone z == Zone.Stack
    _ -> False
  _ -> False

-- | Whether a condition is one the words say of the spell by name.
ofSpell :: Condition.Condition -> Bool
ofSpell c = case c of
  Condition.Compares (Compares.MkCompares q _ _) -> case q of
    Quantity.TimesPaid designator -> designator /= KeywordDesignator.Printed (Just KeywordFamily.Gift)
    Quantity.ManaSpent _ -> True
    Quantity.WasBound _ -> True
    Quantity.Count n | Scope.InZone z <- Count.Type.scope n -> InZone.zone z == Zone.Stack
    _ -> False
  _ -> False

-- | Whether it is known as targets are chosen, so that only what then applies
-- takes any (CR 601.2c).
declared :: Condition.Condition -> Bool
declared c = case c of
  Condition.Compares (Compares.MkCompares (Quantity.TimesPaid _) _ (Quantity.Literal _)) -> True
  _ -> False
