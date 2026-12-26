{-# LANGUAGE Safe #-}

-- Conditions of the game's state (CR 603.4, CR 611.3a): "you control an
-- artifact", "there are seven or more cards in your graveyard".
module Parun.Oracle.Syntax.Condition where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFrom as CastFrom
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.CrownHeld as CrownHeld
import qualified Parun.Types.CrownMoment as CrownMoment
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DistinctOf as DistinctOf
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeStart as LifeStart
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Quotient as Quotient
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.SpellTally as SpellTally
import qualified Parun.Types.StartingLifeTotal as StartingLifeTotal
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

compares :: Quantity.Quantity -> Comparison.Comparison -> Integer -> Condition.Condition
compares q comparison k = Condition.Compares (Compares.MkCompares q comparison (Quantity.Literal k))

-- | It is your turn (CR 102.1).
yourTurn :: Condition.Condition
yourTurn = compares (Quantity.IsActivePlayer Reference.you) Comparison.Exactly 1

-- | A condition a static ability or a replacement effect asks, whose source is
-- on the battlefield.
condition :: Grammar Condition.Condition
condition =
  Grammar.choice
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
          Reference.laxly (laden Quantity.ObjectCounters (\q -> case q of Quantity.ObjectCounters kind -> Just kind; _ -> Nothing))
        ]

-- | "There are two or more ki counters on ~", the number of them written and
-- read as the two functions say.
laden :: (CounterKind.CounterKind Keyword.Keyword -> Quantity.Quantity) -> (Quantity.Quantity -> Maybe (CounterKind.CounterKind Keyword.Keyword)) -> Grammar Condition.Condition
laden held kindOf =
  Grammar.embed
    (\(((comparison, k), kind), _) -> compares (held kind) comparison k)
    (\c -> case c of Condition.Compares (Compares.MkCompares q comparison (Quantity.Literal k)) -> fmap (\kind -> (((comparison, k), kind), Target.selfSlot)) (kindOf q); _ -> Nothing)
    (Grammar.before "there are " (Grammar.both (Grammar.after (Grammar.both (Grammar.after quantifier " ") Cost.counterKind) " counters on ") Reference.source))

-- | Conditions, a status of the source written and read as the two functions
-- say.
conditionOver :: (Noun.Conjunct -> Count.Count) -> (Count.Count -> Maybe Noun.Conjunct) -> Grammar Condition.Condition
conditionOver ofSource sourceStatus =
  let held relation = Filter.HeldBy Holder.Controller (ControllerRelation.Related relation)
      permanents = Count.members Zone.Battlefield Count.anyone
      -- What you have cast this turn (CR 608.2i), of which "another" is any but
      -- the spell asking, never what a permanent was.
      casts f = Count.Type.MkCount (Scope.InHistory (EventShape.SpellCast CastWindow.ThisTurn)) f Aggregation.Members
      cast = Grammar.admitting (const ((Foldable.notElem (Filter.Not Filter.IsSource) . Noun.conjuncts) . snd)) (Grammar.choice [one Noun.Spell, many Noun.Spell])
      drawn = Grammar.partial (\(c, k) -> Just (compares (Quantity.Tallied (TurnTally.CardsDrawn WhichTurn.ThisTurn) Reference.you) c k)) (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Tallied (TurnTally.CardsDrawn WhichTurn.ThisTurn) who) comparison (Quantity.Literal k)) | who == Reference.you -> Just (comparison, k); _ -> Nothing)
      -- CR 205.2a.
      delirium = Grammar.embed (uncurry (compares (Quantity.Count ((graveyard (Filter.And [])) {Count.Type.aggregation = Aggregation.Distinct DistinctOf.CardTypes})))) (\c -> case c of Condition.Compares (Compares.MkCompares _ comparison (Quantity.Literal k)) -> Just (comparison, k); _ -> Nothing)
      -- "~'s power is 4 or greater".
      statistic =
        Grammar.embed
          (\f -> compares (Quantity.Count (ofSource f)) Comparison.AtLeast 1)
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> sourceStatus n; _ -> Nothing)
          (Noun.measuredBy " is ")
      -- So much or more of what a rule counts.
      reaching :: Quantity.Quantity -> Grammar Integer -> Grammar Condition.Condition
      reaching q = Grammar.embed (compares q Comparison.AtLeast) (\c -> case c of Condition.Compares (Compares.MkCompares _ _ (Quantity.Literal k)) -> Just k; _ -> Nothing)
      some literal q = Grammar.exactly literal (compares q Comparison.AtLeast 1)
      gained = Quantity.LifeChanged (LifeTally.MkLifeTally Reference.you LifeDirection.Gained WhichTurn.ThisTurn)
      life = Grammar.embed (compares (Quantity.LifeTotal Reference.you) Comparison.AtMost) (\c -> case c of Condition.Compares (Compares.MkCompares _ _ (Quantity.Literal k)) -> Just k; _ -> Nothing)
      -- CR 701.21a: only what you controlled.
      sacrificed f = Count.Type.MkCount (Scope.InHistory EventShape.Sacrificed) f Aggregation.Members
      hand = Count.members Zone.Hand Reference.you (Filter.And [])
      inanimate = compares (Quantity.Count (ofSource (Filter.Not (Filter.HasCardType CardType.Creature)))) Comparison.AtLeast 1
      graveyard = Count.members Zone.Graveyard Reference.you
      -- A comparison of a count with a number, from a filter.
      holding :: (Noun.Conjunct -> Count.Count) -> Grammar ((Comparison.Comparison, Integer), Noun.Conjunct) -> Grammar Condition.Condition
      holding count =
        Grammar.embed
          (\((comparison, k), f) -> compares (Quantity.Count (count f)) comparison k)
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
         in Grammar.both (Grammar.after quantifier " ") whole
      yours = Grammar.choice [one Noun.Permanent, many Noun.Permanent]
      status =
        Grammar.embed
          (\f -> compares (Quantity.Count (ofSource f)) Comparison.AtLeast 1)
          ( \c -> case c of
              Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> sourceStatus n
              _ -> Nothing
          )
          ( Grammar.spelled
              [ (Text.pack "attacking", Filter.IsAttacking Nothing),
                (Text.pack "blocking", Filter.IsBlocking Nothing),
                (Text.pack "untapped", Filter.Not Filter.IsTapped),
                (Text.pack "tapped", Filter.IsTapped),
                (Text.pack "attacking or blocking", Filter.Or [Filter.IsAttacking Nothing, Filter.IsBlocking Nothing])
              ]
          )
      itself literal = Grammar.partial (\slot -> Monad.guard (slot == Target.selfSlot) *> Just ()) (const (Just Target.selfSlot)) (Reference.pronoun literal)
      about subject = Grammar.partial (Just . snd) (\c -> Just ((), c)) (Grammar.both subject status)
      named = Grammar.partial (const (Just ())) (const (Just Target.selfSlot)) (Grammar.after Reference.source " is ")
      cardsInHand :: Grammar (Comparison.Comparison, Integer) -> Grammar ((Comparison.Comparison, Integer), Noun.Conjunct)
      cardsInHand = Grammar.partial (\n -> Just (n, Filter.And [])) (\(n, f) -> Monad.guard (f == Filter.And []) *> Just n)
      -- CR 601.2h: the mana that paid for the spell the event cast.
      castFor =
        Grammar.embed
          (\(k, slot) -> compares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.ManaSpent ManaSpent.Total))) Comparison.AtLeast k)
          ( \c -> case c of
              Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot _)) _ (Quantity.Literal k)) -> Just (k, slot)
              _ -> Nothing
          )
          (Grammar.both (Grammar.after Number.several " mana was spent to cast ") (Grammar.admitting (const (== Trigger.castSpell)) (Reference.pronoun "it")))
      -- CR 726.1.
      monarch who = compares (Quantity.IsMonarch (CrownHeld.MkCrownHeld (SoleDesignation.Crown Crown.Monarch) who CrownMoment.Now))
      -- CR 107.1: a life total is an integer, so rounding the half down loses none.
      halfLife = Condition.Compares (Compares.MkCompares (Quantity.LifeTotal Reference.you) Comparison.AtMost (Quantity.Arithmetic (Arithmetic.Quotient (Quotient.MkQuotient Rounding.Down (Quantity.StartingLifeTotal (StartingLifeTotal.MkStartingLifeTotal Reference.you LifeStart.AsGameBegan)) (Quantity.Literal 2)))))
      -- CR 601.2a: from where, or from anywhere.
      castFrom from = compares (Quantity.WasCastFrom CastFrom.MkCastFrom {CastFrom.caster = Reference.you, CastFrom.from = fmap (\zone -> InZone.MkInZone zone Reference.you) from, CastFrom.ordinal = Nothing}) Comparison.AtLeast 1
      wasCast literal from = Grammar.partial (const (Just (castFrom from))) (\c -> Monad.guard (c == castFrom from) *> Just ()) (Grammar.before "you cast " (Grammar.after (itself "it") literal))
      unprepared = compares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Target.selfSlot (Quantity.HasDesignation Designation.Prepared))) Comparison.AtMost 0
      -- The most any one player cast.
      lastCast = Quantity.Count (Count.Type.MkCount (Scope.OverPlayers Count.anyone) (Filter.And []) (Aggregation.Greatest (Quantity.SpellsCast SpellTally.MkSpellTally {SpellTally.player = PlayerRef.Candidate, SpellTally.turn = WhichTurn.LastTurn})))
      fought = compares (Quantity.Count (ofSource (Filter.Or [Filter.DeclaredAttackerThisCombat, Filter.DeclaredThisTurn AttackWindow.ThisCombat (DeclaredRole.Blocked Nothing)]))) Comparison.AtLeast 1
      monstrous = compares (Quantity.HasDesignation Designation.Monstrous) Comparison.AtLeast 1
      powers = Quantity.Count ((permanents (Filter.And [Filter.HasCardType CardType.Creature, held PlayerRelation.You])) {Count.Type.aggregation = Aggregation.Distinct DistinctOf.Powers})
      total = Quantity.Count ((permanents (Filter.And [Filter.HasCardType CardType.Creature, held PlayerRelation.You])) {Count.Type.aggregation = Aggregation.Total (Quantity.Measure Measure.Power)})
      coven = Grammar.embed (uncurry (compares powers)) (\c -> case c of Condition.Compares (Compares.MkCompares _ comparison (Quantity.Literal k)) -> Just (comparison, k); _ -> Nothing)
      -- CR 903.3: yours by ownership.
      commanding = compares (Quantity.Count (permanents (Filter.And [Filter.IsCommander, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You), held PlayerRelation.You]))) Comparison.AtLeast 1
   in Grammar.choice
        [ Grammar.exactly "it's your turn" yourTurn,
          wasCast "" Nothing,
          wasCast " from your hand" (Just Zone.Hand),
          Grammar.exactly "you control your commander" commanding,
          -- CR 903.3: whoever's.
          Grammar.exactly "you control a commander" (compares (Quantity.Count (permanents (Filter.And [Filter.IsCommander, held PlayerRelation.You]))) Comparison.AtLeast 1),
          -- CR 701.37b.
          Grammar.partial (const (Just monstrous)) (\c -> Monad.guard (c == monstrous) *> Just Target.selfSlot) (Grammar.after Reference.source " is monstrous"),
          -- CR 723.3a.
          Grammar.partial (const (Just unprepared)) (\c -> Monad.guard (c == unprepared) *> Just Target.selfSlot) (Grammar.after Reference.source " isn't prepared"),
          reaching total (Grammar.before "creatures you control have total power " (Grammar.after Grammar.digits " or greater")),
          coven (Grammar.before "you control " (Grammar.after quantifier " creatures with different powers")),
          -- CR 102.4.
          holding permanents (controlling PlayerRelation.YourTeam (Grammar.before "your team controls " (one Noun.Permanent))),
          -- "It" is the source after this.
          Grammar.partial (const (Just inanimate)) (\c -> Monad.guard (c == inanimate) *> Just Target.selfSlot) (Grammar.after Reference.source " isn't a creature"),
          Grammar.exactly "it's not your turn" (compares (Quantity.IsActivePlayer Reference.you) Comparison.Exactly 0),
          Grammar.exactly "you're the monarch" (monarch Reference.you Comparison.AtLeast 1),
          Grammar.exactly "you have the initiative" (compares (Quantity.IsMonarch (CrownHeld.MkCrownHeld SoleDesignation.Initiative Reference.you CrownMoment.Now)) Comparison.AtLeast 1),
          Grammar.exactly "an opponent is the monarch" (monarch (PlayerRef.Relative PlayerRelation.Opponent) Comparison.AtLeast 1),
          Grammar.exactly "there is no monarch" (monarch (PlayerRef.Relative PlayerRelation.AnyPlayer) Comparison.AtMost 0),
          Grammar.exactly "your life total is less than or equal to half your starting life total" halfLife,
          holding permanents (controlling PlayerRelation.You (Grammar.before "you control " yours)),
          holding permanents (controlling PlayerRelation.Opponent (Grammar.before "an opponent controls " (one Noun.Permanent))),
          holding (const hand) (cardsInHand (Grammar.before "you have " (Grammar.after quantifier " cards in hand"))),
          holding graveyard (Grammar.before "there are " (Grammar.after (many Noun.Card) " in your graveyard")),
          holding graveyard (Grammar.before "there is " (Grammar.after (one Noun.Card) " in your graveyard")),
          holding permanents (Grammar.before "there are " (Grammar.after (many Noun.Permanent) " on the battlefield")),
          holding permanents (Grammar.after (many Noun.Permanent) " are on the battlefield"),
          holding permanents (Grammar.before "there is " (Grammar.after (one Noun.Permanent) " on the battlefield")),
          holding casts (controlling PlayerRelation.You (Grammar.before "you've cast " (Grammar.after cast " this turn"))),
          drawn (Grammar.before "you've drawn " (Grammar.after quantifier " cards this turn")),
          delirium (Grammar.before "there are " (Grammar.after quantifier " card types among cards in your graveyard")),
          -- CR 700.4, CR 608.2i.
          holding Count.dying (Grammar.after (Grammar.partial (\f -> Just ((Comparison.AtLeast, 1), f)) (\(n, f) -> Monad.guard (n == (Comparison.AtLeast, 1) && not (Foldable.any Noun.isHeld (Noun.conjuncts f))) *> Just f) (Cost.articled Noun.Permanent)) " died this turn"),
          holding sacrificed (controlling PlayerRelation.You (Grammar.before "you've sacrificed " (Grammar.after (one Noun.Permanent) " this turn"))),
          some "you gained life this turn" gained,
          reaching gained (Grammar.before "you've gained " (Grammar.after Grammar.digits " or more life this turn")),
          some "you attacked this turn" (Quantity.AttackersDeclaredThisTurn Reference.you),
          some "you've committed a crime this turn" (Quantity.Tallied TurnTally.CrimesCommitted Reference.you),
          Grammar.exactly "no spells were cast last turn" (compares lastCast Comparison.Exactly 0),
          reaching lastCast (Grammar.before "a player cast " (Grammar.after Number.several " or more spells last turn")),
          some "it's night" (Quantity.HasDaytime Daytime.Night),
          some "it's day" (Quantity.HasDaytime Daytime.Day),
          life (Grammar.before "your life total is " (Grammar.after Grammar.digits " or less")),
          life (Grammar.before "you have " (Grammar.after Grammar.digits " or less life")),
          holding permanents (besides (Filter.IsAttackingPlayer (ControllerRelation.Related PlayerRelation.You)) (Grammar.after (one Noun.Permanent) " is attacking you")),
          holding permanents (besides (Filter.IsAttacking Nothing) (Grammar.after (one Noun.Permanent) " is attacking")),
          holding permanents (besides (Filter.IsAttacking Nothing) (Grammar.after (many Noun.Permanent) " are attacking")),
          holding casts (controlling PlayerRelation.Opponent (Grammar.before "an opponent cast " (Grammar.after (one Noun.Spell) " this turn"))),
          some "an opponent gained life this turn" (Quantity.LifeChanged (LifeTally.MkLifeTally (PlayerRef.Relative PlayerRelation.Opponent) LifeDirection.Gained WhichTurn.ThisTurn)),
          Grammar.before "at least " castFor,
          Grammar.partial (const (Just fought)) (\c -> Monad.guard (c == fought) *> Just Target.selfSlot) (Grammar.after Reference.source " attacked or blocked this combat"),
          Grammar.partial (Just . snd) (\c -> Just (Target.selfSlot, c)) (Grammar.both (Grammar.after (Reference.possessed Reference.source) " ") statistic),
          Grammar.partial (Just . snd) (\c -> Just ((), c)) (Grammar.both (itself "its ") statistic),
          about (itself "it's "),
          about (itself "it is "),
          about named
        ]

-- | A condition a spell's own cost asks as it is cast, when it has not become
-- cast itself (CR 601.2f, CR 601.2i), so that "another spell" is any.
casting :: Grammar Condition.Condition
casting =
  let yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      cast f = compares (Quantity.Count (Count.Type.MkCount (Scope.InHistory (EventShape.SpellCast CastWindow.ThisTurn)) f Aggregation.Members)) Comparison.AtLeast 1
   in Grammar.choice
        [ condition,
          Grammar.partial
            (\fs -> Just (cast (Noun.conjunction (yours : fs))))
            ( \c -> do
                Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) <- Just c
                let fs = List.delete yours (Noun.conjuncts (Count.Type.filter n))
                Monad.guard (c == cast (Count.Type.filter n) && Foldable.elem yours (Noun.conjuncts (Count.Type.filter n))) *> Just fs
            )
            (Grammar.before "you've cast another " (Grammar.after (Noun.phrase Noun.Spell Oracle.Filter.Singular) " this turn")),
          -- CR 702.166b.
          Grammar.exactly "it's bargained" (compares (Quantity.TimesPaid (KeywordDesignator.OfKeyword Keyword.Bargain)) Comparison.AtLeast 1)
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
          (\((comparison, k), f) -> compares (count (with (Filter.ControlledByRole PlayerRole.Defending) f)) comparison k)
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) comparison (Quantity.Literal k)) -> fmap ((,) (comparison, k)) (without (Filter.ControlledByRole PlayerRole.Defending) (Count.Type.filter n)); _ -> Nothing)
      one :: Grammar ((Comparison.Comparison, Integer), Noun.Conjunct)
      one = Grammar.partial (\f -> Just ((Comparison.AtLeast, 1), f)) (\(n, f) -> Monad.guard (n == (Comparison.AtLeast, 1)) *> Just f) (Cost.articled Noun.Permanent)
      outnumbering r literal =
        Grammar.embed
          (\f -> Condition.Compares (Compares.MkCompares (count (with yours f)) Comparison.GreaterThan (count (with (Filter.ControlledByRole r) f))))
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> without yours (Count.Type.filter n); _ -> Nothing)
          (Grammar.before "you control more " (Grammar.after many (" than " <> literal)))
   in Grammar.choice
        [ theirs (Grammar.before "defending player controls " (Grammar.choice [one, Grammar.both (Grammar.after quantifier " ") many])),
          outnumbering PlayerRole.Defending "defending player",
          outnumbering PlayerRole.Active "attacking player",
          -- What a rule on blocking it asks, when it attacks already (CR 506.5).
          Grammar.exactly "it's attacking alone" (compares (count (Filter.IsAttacking Nothing)) Comparison.AtMost 1)
        ]

-- | "Seven or more", "two or fewer", "no".
quantifier :: Grammar.Grammar s (Comparison.Comparison, Integer)
quantifier =
  let bounded comparison words_ = Grammar.partial (\n -> Just (comparison, n)) (\(c, n) -> Monad.guard (c == comparison) *> Just n) (Grammar.after Number.several words_)
   in Grammar.choice
        [ bounded Comparison.AtLeast " or more",
          Grammar.partial (\n -> Just (Comparison.AtMost, n)) (\(c, n) -> Monad.guard (c == Comparison.AtMost) *> Just n) (Grammar.spelled (fmap (\n -> (Prose.cardinal n <> Text.pack " or fewer", n)) [1 .. 20])),
          Grammar.exactly "no" (Comparison.Exactly, 0),
          Grammar.partial (\n -> Just (Comparison.AtLeast, n)) (\(c, n) -> Monad.guard (c == Comparison.AtLeast) *> Just n) (Grammar.before "at least " Number.several)
        ]

-- | What "unless" says of a rule applying while the condition fails: that
-- condition, held as the one under which the rule applies.
unless :: Grammar Condition.Condition
unless = Grammar.before " unless " (Grammar.partial Trigger.unless Trigger.unless condition)
