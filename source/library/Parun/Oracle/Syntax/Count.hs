{-# LANGUAGE Safe #-}

-- Numbers an instruction reads off the game (CR 608.2h): "the number of
-- creatures you control", "for each card in your hand", "its power".
module Parun.Oracle.Syntax.Count where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Chance as Chance
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count
import qualified Parun.Types.Devotion as Devotion
import qualified Parun.Types.DevotionColors as DevotionColors
import qualified Parun.Types.DistinctOf as DistinctOf
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Happening as Happening
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.Times as Times
import qualified Parun.Types.TimesHappened as TimesHappened
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

type Count = Count.Count Quantity.Quantity

-- | The members of a zone that a filter admits.
members :: Zone.Zone -> PlayerRef.PlayerRef -> Noun.Conjunct -> Count
members zone whose f = Count.MkCount {Count.scope = Scope.Type.InZone (InZone.MkInZone zone whose), Count.filter = f, Count.aggregation = Aggregation.Members}

-- | How many opponents you have.
opponents :: Quantity.Quantity
opponents = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.Opponent), Count.filter = Filter.And [], Count.aggregation = Aggregation.Members}

anyone :: PlayerRef.PlayerRef
anyone = PlayerRef.Relative PlayerRelation.AnyPlayer

-- | Where the objects of a description are, or whose, after its noun.
data Place
  = -- | The description says so itself.
    Within
  | OnTheBattlefield
  | -- | Whoever these say.
    Held Noun.Conjunct
  | -- | Held by a player as the turn began.
    Began SlotName.SlotName
  | -- | "Creature you control other than ~".
    Beside
  deriving (Eq, Show)

-- | Objects as a count names them: "creatures you control", "cards in your
-- hand", "attacking creature".
objects :: Oracle.Filter.Number -> Grammar Count
objects number =
  let phrase = Noun.phrase Noun.Permanent number
      described = Grammar.choice ([Grammar.before "other " (Reference.other phrase), phrase] <> (Monad.guard (number == Oracle.Filter.Singular) *> [Scope.rarely (Noun.together Noun.Permanent)]))
      placed :: [Noun.Conjunct] -> Bool
      placed = Foldable.any (\g -> Noun.isHeld g || Noun.isChosen g || Foldable.elem g [Filter.IsAttacking Nothing, Filter.IsBlocking Nothing])
      other = Filter.Not Filter.IsSource
      make (fs, at) = case at of
        Within -> Monad.guard (placed fs) *> Just (standing fs)
        OnTheBattlefield -> Monad.guard (not (placed fs)) *> Just (standing fs)
        Held f -> Just (standing (fs <> [f]))
        Began slot -> Just (standing (fs <> [holding slot])) {Count.scope = Scope.Type.AsTurnBegan (InZone.MkInZone Zone.Battlefield anyone)}
        Beside -> Just (standing (other : fs))
      standing = members Zone.Battlefield anyone . Noun.conjunction
      holding = Filter.HeldByBound Holder.Controller
      -- Every way of dividing a count's filter between the two.
      divided c =
        let fs = Noun.conjuncts (Count.filter c)
            held = do
              (rest, final) <- foldMap pure (List.unsnoc fs)
              case final of
                Filter.HeldByBound Holder.Controller slot -> [(rest, Held final), (rest, Began slot)]
                Filter.HeldByRecipient Holder.Controller -> [(rest, Held final)]
                Filter.HeldBy Holder.Controller (ControllerRelation.NamedBySource SourcePlayer.Chosen) -> [(rest, Held final)]
                _ -> []
         in filter ((== Just c) . make) ([(fs, Within), (fs, OnTheBattlefield)] <> held <> (Monad.guard (Foldable.elem other fs) *> [(List.delete other fs, Beside)]))
      permanents =
        let g = Grammar.both described place
         in Grammar.MkGrammar
              { Grammar.opens = Grammar.opens g,
                Grammar.parse = Grammar.parse (Grammar.partial make (const Nothing) g),
                Grammar.render = \s c -> Foldable.concatMap (Grammar.render g s) (divided c)
              }
   in Grammar.choice
        [ permanents,
          -- "Creatures on the battlefield with flying".
          Scope.rarely (Grammar.embed (standing . uncurry (<>)) (Just . List.partition (not . Noun.isQualifier) . Noun.conjuncts . Count.filter) (Grammar.both (Grammar.after phrase " on the battlefield") (Noun.qualifiers Noun.Permanent number))),
          Grammar.embed (\(f, (zone, whose)) -> members zone whose f) (\c -> case Count.scope c of Scope.Type.InZone z -> Just (Count.filter c, (InZone.zone z, InZone.player z)); _ -> Nothing) (Grammar.both (Noun.filtered (Grammar.choice (Noun.phrase Noun.Card number : (Monad.guard (number == Oracle.Filter.Singular) *> [Noun.together Noun.Card])))) pile)
        ]

place :: Grammar Place
place =
  let -- Whoever the instruction is applied to.
      recipient = Filter.HeldByRecipient Holder.Controller
      bound = Grammar.embed (Held . Filter.HeldByBound Holder.Controller) (\p -> case p of Held (Filter.HeldByBound Holder.Controller slot) -> Just slot; _ -> Nothing)
      -- Whom "that player" is after "the chosen player" (CR 607.2d).
      chosen = Filter.HeldBy Holder.Controller (ControllerRelation.NamedBySource SourcePlayer.Chosen)
      ofChosen s = Scope.whom s == Just Reference.chosenPlayer
      -- A player an event befell is no recipient, but the one it named.
      befallen s = Scope.person s == Just Trigger.thatPlayer
   in Grammar.choice
        [ bound (Grammar.before " " (Grammar.after Reference.targetPlayer " controls")),
          bound (Grammar.before " " (Grammar.after Reference.thatPlayer " controls")),
          bound (Grammar.admitting (\s _ -> befallen s) (Grammar.before " " (Reference.they "they control"))),
          Grammar.admitting (\s _ -> not (befallen s) && not (ofChosen s)) (Grammar.exactly " they control" (Held recipient)),
          Reference.laxly (bound (Grammar.before " " (Reference.they "they control"))),
          Grammar.admitting (\s _ -> Foldable.null (Scope.person s) && not (ofChosen s)) (Grammar.exactly " that player controls" (Held recipient)),
          Grammar.admitting (\s _ -> ofChosen s) (Grammar.choice [Grammar.exactly " that player controls" (Held chosen), Grammar.exactly " they control" (Held chosen)]),
          Grammar.embed Began (\p -> case p of Began slot -> Just slot; _ -> Nothing) (Grammar.before " " (Reference.they "they controlled at the beginning of this turn")),
          Grammar.exactly " on the battlefield" OnTheBattlefield,
          Grammar.exactly (" other than " <> Reference.self) Beside,
          Grammar.exactly "" Within
        ]

-- | A player's hand or graveyard, after "cards".
pile :: Grammar (Zone.Zone, PlayerRef.PlayerRef)
pile =
  let zones :: Grammar Zone.Zone
      zones = Grammar.choice [Grammar.exactly " hand" Zone.Hand, Grammar.exactly " graveyard" Zone.Graveyard]
      bound = Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot s -> Just s; _ -> Nothing)
      whose =
        Grammar.choice
          [ Grammar.exactly "your" Reference.you,
            bound (Reference.they "their"),
            bound (Reference.possessed Reference.thatPlayer),
            bound (Reference.possessed Reference.targetPlayer),
            Reference.possessed Reference.choosing,
            Reference.chosenTheir,
            -- What each player of several does is counted for that player.
            Grammar.admitting (\s _ -> Foldable.null (Scope.person s) && Scope.whom s /= Just Reference.chosenPlayer) (Grammar.exactly "their" PlayerRef.Candidate)
          ]
      -- Every player's.
      every = [Grammar.exactly " in all graveyards" (Zone.Graveyard, anyone), Grammar.exactly " in your opponents' graveyards" (Zone.Graveyard, PlayerRef.Relative PlayerRelation.Opponent)]
   in Grammar.choice (Grammar.partial (\(p, z) -> Just (z, p)) (\(z, p) -> Just (p, z)) (Grammar.before " in " (Grammar.both whose zones)) : every)

counted :: Grammar Count -> Grammar Quantity.Quantity
counted = Grammar.embed Quantity.Count (\q -> case q of Quantity.Count c -> Just c; _ -> Nothing)

-- | A count of the same objects, but for what is made of them.
aggregated :: (a -> Aggregation.Aggregation Quantity.Quantity) -> (Aggregation.Aggregation Quantity.Quantity -> Maybe a) -> Grammar (a, Count) -> Grammar Quantity.Quantity
aggregated make match =
  counted
    . Grammar.embed
      (\(a, c) -> c {Count.aggregation = make a})
      (\c -> fmap (\a -> (a, c {Count.aggregation = Aggregation.Members})) (match (Count.aggregation c)))

-- | What "the number of" and "for each" count: objects, or what a rule counts.
counting :: Oracle.Filter.Number -> Grammar Quantity.Quantity
counting number =
  let plural one many = case number of
        Oracle.Filter.Singular -> one
        Oracle.Filter.Plural -> many
      kinds =
        Grammar.spelled
          [ (Text.pack (plural "basic land type" "basic land types"), DistinctOf.BasicLandTypes),
            (Text.pack (plural "card type" "card types"), DistinctOf.CardTypes),
            (Text.pack (plural "color" "colors"), DistinctOf.Colors),
            (Text.pack (plural "creature type" "creature types"), DistinctOf.CreatureTypes)
          ]
   in Grammar.choice
        [ counted (objects number),
          aggregated Aggregation.Distinct (\a -> case a of Aggregation.Distinct d -> Just d; _ -> Nothing) (Grammar.both (Grammar.after kinds " among ") (objects Oracle.Filter.Plural)),
          -- CR 201.2b.
          aggregated (const Aggregation.DistinctNames) (\a -> Monad.guard (a == Aggregation.DistinctNames)) (Grammar.both (Grammar.word "differently named ") (objects number)),
          -- CR 700.4.
          counted (Grammar.embed dying (Just . Count.filter) (Grammar.after (dead number) " that died this turn")),
          -- CR 700.8a.
          -- CR 102.2.
          Grammar.exactly (plural "opponent" "opponents" <> " you have") opponents,
          voted (plural " vote" " votes"),
          Grammar.admitting (const (const (number == Oracle.Filter.Singular))) Chance.wins,
          counters (plural " counter on " " counters on "),
          Grammar.admitting (const (const (number == Oracle.Filter.Singular))) manaFrom,
          kicked (plural "time " "times "),
          counted (shown number),
          Grammar.exactly (plural "creature" "creatures" <> " in your party") (Quantity.PartySize Reference.you),
          Grammar.exactly (plural "card" "cards" <> " you've drawn this turn") (Quantity.Tallied (TurnTally.CardsDrawn WhichTurn.ThisTurn) Reference.you)
        ]

-- | The source: "~", or "it".
itself :: Grammar SlotName.SlotName
itself = Grammar.admitting (const (== Target.selfSlot)) (Grammar.choice [Grammar.exactly Reference.self Target.selfSlot, Reference.lastKnown (Reference.pronoun "it")])

-- | "Time it was kicked" (CR 702.33c), of a source with multikicker.
kicked :: String -> Grammar Quantity.Quantity
kicked noun =
  let offered s = filter (\k -> case k of Keyword.Multikicker _ -> True; _ -> False) (Set.toList (Scope.offers s))
      paid k = Quantity.TimesPaid (KeywordDesignator.OfKeyword k)
      named s = Grammar.choice (fmap (\k -> Grammar.partial (const (Just (paid k))) (\q -> Monad.guard (q == paid k) *> Just Target.selfSlot) (Grammar.before noun (Grammar.after itself " was kicked"))) (offered s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting [noun], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s q -> Grammar.render (named s) s q}

-- | "Mana from a Cave spent to cast it" (CR 106.3), the source.
manaFrom :: Grammar Quantity.Quantity
manaFrom =
  Grammar.partial
    (\(f, _) -> case f of Filter.HasSubtype t -> Just (Quantity.ManaSpent (ManaSpent.Tagged (ProductionTag.Subtype t))); _ -> Nothing)
    (\q -> case q of Quantity.ManaSpent (ManaSpent.Tagged (ProductionTag.Subtype t)) -> Just (Filter.HasSubtype t, Target.selfSlot); _ -> Nothing)
    (Grammar.both (Grammar.before "mana from a " (Grammar.after (Noun.subtyped Oracle.Filter.Singular) " spent to cast ")) itself)

-- | "Charge counter on ~", "+1/+1 counters on it" (CR 122.1), the source's, or
-- those of what grants the ability.
counters :: String -> Grammar Quantity.Quantity
counters noun =
  let make (kind, slot) = if slot == Target.selfSlot then Quantity.ObjectCounters kind else Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.ObjectCounters kind))
      match q = case q of
        Quantity.ObjectCounters kind -> Just (kind, Target.selfSlot)
        Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.ObjectCounters kind)) -> Just (kind, slot)
        _ -> Nothing
   in Grammar.embed make match (Grammar.both (Grammar.after Cost.counterKind noun) (Grammar.choice [itself, Reference.granting]))

-- | "Nonland card revealed this way" (CR 701.20a).
shown :: Oracle.Filter.Number -> Grammar Count
shown number =
  let among slot = Grammar.embed (\f -> Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound slot, Count.filter = f, Count.aggregation = Aggregation.Members}) (Just . Count.filter) (Grammar.after (Noun.filtered (Noun.phrase Noun.Card number)) " revealed this way")
      named s = Grammar.choice (foldMap (pure . among) (Scope.shown s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s c -> Grammar.render (named s) s c}

-- | "Feather vote", one of the words voted for (CR 701.38a).
voted :: String -> Grammar Quantity.Quantity
voted noun =
  let word_ slot = Grammar.exactly (Text.unpack (SlotName.unwrap slot) <> noun) (Quantity.InSlot slot)
      among s = Grammar.choice (fmap word_ (Scope.ballot s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (among s) s t, Grammar.render = \s q -> Grammar.render (among s) s q}

-- | The permanents of a description that died this turn (CR 700.4, CR 608.2i).
dying :: Noun.Conjunct -> Count
dying f = Count.MkCount {Count.scope = Scope.Type.InHistory (EventShape.MovedBetween (MovedBetween.MkMovedBetween Zone.Battlefield Zone.Graveyard)), Count.filter = f, Count.aggregation = Aggregation.Members}

-- | What a description of the dead says, but for whose they were, which is said
-- in the past tense: "creature you controlled".
dead :: Oracle.Filter.Number -> Grammar Noun.Conjunct
dead number = Grammar.admitting (const (not . Foldable.any Noun.isHeld . Noun.conjuncts)) (Noun.filtered (Noun.phrase Noun.Permanent number))

-- | What a number is said to be: "the number of creatures you control", "its
-- power" (CR 208.1), "the greatest power among creatures you control", "your
-- devotion to black" (CR 700.5).
amount :: Grammar Quantity.Quantity
amount =
  let many = objects Oracle.Filter.Plural
      twice = Grammar.embed (times 2 . Quantity.Count) (\q -> case q of Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes _ (Quantity.Count c))) -> Just c; _ -> Nothing)
      measure =
        Grammar.embed
          Quantity.Measure
          (\q -> case q of Quantity.Measure m -> Just m; _ -> Nothing)
          (Grammar.spelled [(Text.pack "power", Measure.Power), (Text.pack "toughness", Measure.Toughness), (Text.pack "mana value", Measure.ManaValue)])
      devoted =
        Grammar.embed
          (Quantity.Devotion . Devotion.MkDevotion Reference.you . DevotionColors.Listed . Set.fromList)
          (\q -> case q of Quantity.Devotion (Devotion.MkDevotion _ (DevotionColors.Listed cs)) -> Just (Set.toAscList cs); _ -> Nothing)
          (Grammar.listed "and" (Grammar.spelled (fmap (\c -> (Oracle.Filter.color c, c)) [minBound .. maxBound])))
   in Grammar.choice
        [ Grammar.before "the number of " (counting Oracle.Filter.Plural),
          twice (Grammar.before "twice the number of " many),
          characteristic,
          discovered,
          aggregated Aggregation.Greatest (\a -> case a of Aggregation.Greatest q -> Just q; _ -> Nothing) (Grammar.both (Grammar.before "the greatest " (Grammar.after measure " among ")) many),
          aggregated Aggregation.Total (\a -> case a of Aggregation.Total q -> Just q; _ -> Nothing) (Grammar.both (Grammar.before "the total " (Grammar.after measure " of ")) many),
          -- CR 702.140d.
          Grammar.exactly ("the number of times " <> Reference.self <> " has mutated") (Quantity.TimesHappened (TimesHappened.MkTimesHappened Happening.Mutated WhichTurn.ThisGame)),
          Grammar.exactly "the amount of life you gained this turn" (Quantity.LifeChanged (LifeTally.MkLifeTally Reference.you LifeDirection.Gained WhichTurn.ThisTurn)),
          Grammar.before "your devotion to " devoted,
          Chance.result
        ]

-- | "That card's mana value", of the card others were turned over to find.
discovered :: Grammar Quantity.Quantity
discovered =
  let card s = Monad.mfilter (not . Scope.several) (Scope.pile s) >>= \turned -> fmap ((,) (Scope.cards turned)) (Scope.sought turned)
      total (slot, f) = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound slot, Count.filter = Filter.And (Filter.IsBound slot : Noun.conjuncts f), Count.aggregation = Aggregation.Total (Quantity.Measure Measure.ManaValue)}
      g = Grammar.choice [Grammar.word "that card's mana value", Scope.rarely (Grammar.word "its mana value")]
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            sought <- foldMap pure (card s)
            fmap (\((), after, rest) -> (total sought, after, rest)) (Grammar.parse g s t),
          Grammar.render = \s q -> Monad.guard (fmap total (card s) == Just q) *> Grammar.render g s ()
        }

-- | A characteristic of an object named already.
characteristic :: Grammar Quantity.Quantity
characteristic =
  let measures =
        Grammar.spelled
          [ (Text.pack "power", Measure.Power),
            (Text.pack "toughness", Measure.Toughness),
            (Text.pack "mana value", Measure.ManaValue),
            (Text.pack "total toxic value", Measure.TotalKeywordValue KeywordFamily.Toxic)
          ]
      named = Grammar.exactly (Reference.self <> "'s") Target.selfSlot
      -- The one card revealed or exiled, whatever else has been named since.
      atop =
        let card :: Scope.Scope -> Maybe SlotName.SlotName
            card s = do
              turned <- Scope.pile s
              Monad.guard (Scope.left turned == Just 1 && not (Scope.parted turned) && Foldable.all (== Target.selfSlot) (Scope.antecedent s))
              pure (Scope.cards turned)
            g = Grammar.word "that card's"
         in Grammar.MkGrammar
              { Grammar.opens = Grammar.opens g,
                Grammar.parse = \s t -> do
                  slot <- foldMap pure (card s)
                  fmap (\((), after, rest) -> (slot, after, rest)) (Grammar.parse g s t),
                Grammar.render = \s slot -> Monad.guard (Foldable.elem slot (card s)) *> Grammar.render g s ()
              }
      whose = Reference.lastKnown (Grammar.choice [named, Reference.possessed Reference.granting, Reference.pronoun "its", Scope.rarely (Reference.pronoun "his"), Scope.rarely (Reference.pronoun "her"), Reference.possessed Reference.that, Reference.possessed revealed, Reference.possessed Reference.victim])
      -- A card just revealed (CR 701.20a).
      revealed =
        let card s = Grammar.choice (foldMap (\(slot, _) -> [Grammar.exactly "that card" slot, Grammar.exactly "the revealed card" slot]) (Scope.exposed s))
         in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["that card", "the revealed card"], Grammar.parse = \s t -> Grammar.parse (card s) s t, Grammar.render = \s slot -> Grammar.render (card s) s slot}
   in Grammar.partial
        (\(slot, m) -> Just (measured slot m))
        ( \q -> case q of
            Quantity.Measure m -> Just (Target.selfSlot, m)
            Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure m)) -> Just (slot, m)
            _ -> Nothing
        )
        ( Grammar.choice
            [ Grammar.both (Grammar.after whose " ") measures,
              Grammar.both (Grammar.after atop " ") measures,
              Grammar.both (Grammar.after (Reference.possessed (Reference.targetPermanent Oracle.Filter.Singular)) " ") measures,
              Grammar.partial (\(m, slot) -> Just (slot, m)) (\(slot, m) -> Just (m, slot)) (Grammar.both (Grammar.before "the " (Grammar.after measures " of ")) (Reference.targetPermanent Oracle.Filter.Singular))
            ]
        )

measured :: SlotName.SlotName -> Measure.Measure -> Quantity.Quantity
measured slot m = if slot == Target.selfSlot then Quantity.Measure m else Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure m))

-- | A number read against the source while the instruction is about another
-- object, whose power or history a bare one would be.
sourced :: Quantity.Quantity -> Quantity.Quantity
sourced q = case q of
  Quantity.Measure _ -> Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Target.selfSlot q)
  Quantity.TimesHappened _ -> Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Target.selfSlot q)
  _ -> q

unsourced :: Quantity.Quantity -> Quantity.Quantity
unsourced q = case q of
  Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot inner@(Quantity.Measure _)) | slot == Target.selfSlot -> inner
  Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot inner@(Quantity.ObjectCounters _)) | slot == Target.selfSlot -> inner
  Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot inner@(Quantity.TimesHappened _)) | slot == Target.selfSlot -> inner
  _ -> q

-- | A change to power or toughness, which a power below zero does not turn
-- around (CR 107.1b).
floored :: Quantity.Quantity -> Quantity.Quantity
floored q = case sourced q of
  n@(Quantity.ObjectCounters _) -> Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Target.selfSlot n)
  Quantity.Arithmetic (Arithmetic.Negate n) -> Quantity.Arithmetic (Arithmetic.Negate (floored n))
  n@(Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot _ (Quantity.Measure m))) | signed m -> Quantity.Arithmetic (Arithmetic.NonNegative n)
  n@(Quantity.Count c)
    | Aggregation.Greatest (Quantity.Measure m) <- Count.aggregation c, signed m -> Quantity.Arithmetic (Arithmetic.NonNegative n)
    | Aggregation.Total (Quantity.Measure m) <- Count.aggregation c, signed m -> Quantity.Arithmetic (Arithmetic.NonNegative n)
  n -> n

-- | Whether a measure may be below zero (CR 107.1b).
signed :: Measure.Measure -> Bool
signed m = Foldable.elem m [Measure.Power, Measure.Toughness]

unfloored :: Quantity.Quantity -> Quantity.Quantity
unfloored q = case q of
  Quantity.Arithmetic (Arithmetic.Negate n) -> Quantity.Arithmetic (Arithmetic.Negate (unfloored n))
  Quantity.Arithmetic (Arithmetic.NonNegative n) -> unsourced n
  _ -> unsourced q

-- | So many for each thing counted: "2 life for each creature you control".
perEach :: Grammar (Quantity.Quantity, a) -> Grammar (Quantity.Quantity, a)
perEach g =
  Grammar.partial
    ( \((n, a), q) -> case n of
        Quantity.Literal 1 -> Just (q, a)
        Quantity.Literal k | k > 1 -> Just (times k q, a)
        _ -> Nothing
    )
    ( \(q, a) -> case q of
        Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal k) n)) | k > 1 -> Just ((Quantity.Literal k, a), n)
        _ -> Just ((Quantity.Literal 1, a), q)
    )
    (Grammar.both g (Grammar.before " for each " (counting Oracle.Filter.Singular)))

times :: Integer -> Quantity.Quantity -> Quantity.Quantity
times k n = Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal k) n))

-- | 'perEach' for a number alone.
scaled :: Grammar Quantity.Quantity -> Grammar Quantity.Quantity
scaled g = Grammar.partial (Just . fst) (\q -> Just (q, ())) (perEach (Grammar.partial (\q -> Just (q, ())) (Just . fst) g))

-- | A sentence that may close by saying what its X is: "you gain X life,
-- where X is the number of creatures you control" (CR 107.3i). What is said
-- with that X comes to @share@ of it, which @unshare@ undoes, giving X too.
defining :: (Eq a) => (Quantity.Quantity -> a -> a) -> (a -> Maybe (Quantity.Quantity, a)) -> Grammar a -> Grammar a
defining share unshare g =
  let clause = Text.pack ", where x is "
      undefine s = s {Scope.defined = Nothing}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t ->
            Grammar.parse g s t
              <> ( do
                     Monad.guard (not (Text.null (snd (Text.Extra.breakOn clause t))))
                     -- An X nothing has announced is the one defined here.
                     (_, before, rest) <- Grammar.parse g s {Scope.known = Scope.Announced} t
                     closing <- foldMap pure (Text.stripPrefix clause rest)
                     (q, closed, end) <- Grammar.parse amount before closing
                     (a, after, again) <- Grammar.parse g s {Scope.defined = Just q} t
                     Monad.guard (again == rest)
                     -- What X is may announce a target of its own: "cards in
                     -- target player's graveyard" (CR 115.1).
                     pure (share q a, (undefine after) {Scope.spent = True, Scope.slots = Map.union (Scope.slots after) (Scope.slots closed), Scope.supply = Scope.supply closed, Scope.targeted = Scope.targeted closed}, end)
                 ),
          Grammar.render = \s a -> do
            let shared = unshare a
            (t, after) <- Grammar.render g s (maybe a snd shared)
            case Scope.defined after of
              Nothing -> Monad.guard (Maybe.isNothing shared) *> [(t, after)]
              Just q -> do
                Monad.guard (maybe (share q a == a) ((== q) . fst) shared)
                (n, end) <- Grammar.render amount after q
                [(t <> Text.pack ", where X is " <> n, undefine end)]
        }
