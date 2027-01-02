{-# LANGUAGE Safe #-}

-- Numbers an instruction reads off the game (CR 608.2h): "the number of
-- creatures you control", "for each card in your hand", "its power".
module Parun.Oracle.Syntax.Count where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Cost as Oracle.Cost
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Chance as Chance
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Engaged as Engaged
import qualified Parun.Oracle.Syntax.Exiled as Exiled
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.Record as Record
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AgainstExiledPile as AgainstExiledPile
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.CardArrivedIn as CardArrivedIn
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorWording as ColorWording
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CostPortion as CostPortion
import qualified Parun.Types.Count as Count
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Devotion as Devotion
import qualified Parun.Types.DevotionColors as DevotionColors
import qualified Parun.Types.DistinctOf as DistinctOf
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Happening as Happening
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HoldsBound as HoldsBound
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LifeStart as LifeStart
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounterTally as PlayerCounterTally
import qualified Parun.Types.PlayerRecord as PlayerRecord
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Quotient as Quotient
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceDealtDamage as SourceDealtDamage
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.StartingLifeTotal as StartingLifeTotal
import qualified Parun.Types.Times as Times
import qualified Parun.Types.TimesHappened as TimesHappened
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.VotesReceived as VotesReceived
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
  deriving (Eq, Show)

-- | Objects as a count names them: "creatures you control", "cards in your
-- hand", "attacking creature".
objects :: Oracle.Filter.Number -> Grammar Count
objects number =
  let phrase = Noun.phrase Noun.Permanent number
      described = Grammar.choice ([Grammar.before "other " (Reference.other phrase), phrase] <> (Monad.guard (number == Oracle.Filter.Singular) *> [Scope.rarely (Noun.together Noun.Permanent)]))
      placed :: [Noun.Conjunct] -> Bool
      placed = Foldable.any (\g -> Noun.isHeld g || Noun.isChosen g || Noun.isAttached g || Engaged.isAttacking g || Foldable.elem g [Filter.IsAttacking Nothing, Filter.IsBlocking Nothing])
      make (fs, at) = case at of
        Within -> Monad.guard (placed fs) *> Just (standing fs)
        OnTheBattlefield -> Monad.guard (not (placed fs)) *> Just (standing fs)
        Held f -> Just (standing (fs <> [f]))
        Began slot -> Just (standing (fs <> [holding slot])) {Count.scope = Scope.Type.AsTurnBegan (InZone.MkInZone Zone.Battlefield anyone)}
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
         in filter ((== Just c) . make) ([(fs, Within), (fs, OnTheBattlefield)] <> held)
      onBattlefield c = case Count.scope c of
        Scope.Type.InZone z -> InZone.zone z == Zone.Battlefield
        _ -> True
      -- What is said after whose they are, or where, as if before it.
      trailing c qs =
        let (whose, fs) = List.partition whoseLast (Noun.conjuncts (Count.filter c))
         in Monad.guard (not (Foldable.null qs) && not (Foldable.any Noun.isHeld qs) && (not (Foldable.null whose) || not (onBattlefield c))) *> Just c {Count.filter = Noun.conjunction (fs <> qs <> whose)}
      trailed c =
        let (whose, fs) = List.partition whoseLast (Noun.conjuncts (Count.filter c))
            (qs, ks) = List.partition Noun.isQualifier fs
         in Monad.guard (not (Foldable.null qs)) *> Just (c {Count.filter = Noun.conjunction (ks <> whose)}, qs)
      buried = Grammar.embed (\(f, (zone, whose)) -> members zone whose f) (\c -> case Count.scope c of Scope.Type.InZone z -> Just (Count.filter c, (InZone.zone z, InZone.player z)); _ -> Nothing) (Grammar.both (Noun.filtered (Grammar.choice (Noun.phrase Noun.Card number : Grammar.before "other " (Reference.other (Noun.phrase Noun.Card number)) : (Monad.guard (number == Oracle.Filter.Singular) *> [Noun.together Noun.Card])))) pile)
      -- "Cards you own in exile with cage counters on them" (CR 108.3).
      mine = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)
      away =
        Grammar.partial
          (\(fs, qs) -> Just (members Zone.Exile anyone (Noun.conjunction (filter (/= Filter.And []) fs <> [mine] <> qs))))
          ( \c ->
              let fs = Noun.conjuncts (Count.filter c)
                  (qs, ns) = List.partition Noun.isQualifier (List.delete mine fs)
               in Monad.guard (Foldable.elem mine fs && Foldable.notElem Exiled.linked fs && c == members Zone.Exile anyone (Count.filter c)) *> Just (ns, qs)
          )
          (Grammar.both (Grammar.after (Noun.phrase Noun.Card number) " you own in exile") (Noun.qualifiers Noun.Card number))
      permanents =
        let g = Grammar.both described place
         in Grammar.MkGrammar
              { Grammar.opens = Grammar.opens g,
                Grammar.parse = Grammar.parse (Grammar.partial make (const Nothing) g),
                Grammar.render = \s c -> Foldable.concatMap (Grammar.render g s) (divided c)
              }
   in Grammar.choice
        [ permanents,
          wrought number,
          Grammar.embed (members Zone.Exile anyone) (\c -> if c == members Zone.Exile anyone (Count.filter c) then Just (Count.filter c) else Nothing) (Exiled.described number),
          away,
          -- "Creatures on the battlefield with flying".
          Scope.rarely (Grammar.embed (standing . uncurry (<>)) (Just . List.partition (\f -> f == Filter.Not Filter.IsSource || not (Noun.isQualifier f)) . Noun.conjuncts . Count.filter) (Grammar.both (Grammar.after described " on the battlefield") (Noun.qualifiers Noun.Permanent number))),
          -- "Creatures that player controls with flying".
          Scope.rarely (Grammar.partial (uncurry trailing) trailed (Grammar.both permanents (Noun.qualifiers Noun.Permanent number))),
          buried,
          -- CR 702.62b.
          Grammar.embed (members Zone.Exile anyone) (Just . Count.filter) (Grammar.exactly (case number of Oracle.Filter.Singular -> "suspended card you own"; Oracle.Filter.Plural -> "suspended cards you own") Reference.suspendedOfYours),
          -- "Card in your hand with mana value 4 or greater".
          Scope.rarely (Grammar.partial (uncurry trailing) trailed (Grammar.both buried (Noun.qualifiers Noun.Card number))),
          -- "Cards in all graveyards with the same name as that spell".
          Scope.rarely $
            Grammar.partial
              (\((fs, (zone, whose)), f) -> Just (members zone whose (Noun.conjunction (filter (/= Filter.And []) fs <> [f]))))
              (\c -> case Count.scope c of Scope.Type.InZone z | (f : _, fs) <- List.partition (Maybe.isJust . Noun.namesakeOf) (Noun.conjuncts (Count.filter c)) -> Just ((fs, (InZone.zone z, InZone.player z)), f); _ -> Nothing)
              (Grammar.both (Grammar.both (Noun.phrase Noun.Card number) pile) (Noun.sharing Noun.Card))
        ]

-- | "The exiled cards used to craft it" (CR 702.167c).
crafted :: Grammar Count
crafted = Grammar.embed (const (members Zone.Exile anyone Exiled.materials)) (const (Just ())) (Grammar.before "the " (Exiled.crafted Oracle.Filter.Plural))

-- | "Creatures you control and creature cards in your graveyard", of which a
-- number is the greatest.
gathered :: Grammar Count
gathered =
  let yours holder = Filter.HeldBy holder (ControllerRelation.Related PlayerRelation.You)
      unlike = Filter.Not Filter.IsSource
      standing isOther = Filter.And ([Filter.IsInZone Zone.Battlefield, yours Holder.Controller] <> (Monad.guard isOther *> [unlike]))
      make isOther fs = Count.MkCount {Count.scope = Scope.Type.Anywhere, Count.filter = Noun.conjunction (fs <> [Filter.Or [standing isOther, Filter.And [Filter.IsInZone Zone.Graveyard, yours Holder.Owner]]]), Count.aggregation = Aggregation.Members}
      match isOther c = let fs = filter (not . Oracle.Filter.isDisjunction) (Noun.conjuncts (Count.filter c)) in Monad.guard (make isOther fs == c) *> Just (fs, fs)
      described (determiner, isOther) =
        Grammar.partial
          (\(as, bs) -> Monad.guard (List.sort as == List.sort bs) *> Just (make isOther bs))
          (match isOther)
          (Grammar.both (Grammar.before determiner (Grammar.after (Noun.phrase Noun.Permanent Oracle.Filter.Plural) " you control and ")) (Grammar.after (Noun.phrase Noun.Card Oracle.Filter.Plural) " in your graveyard"))
   in Grammar.mentioning " in your graveyard" (Grammar.choice (fmap described [("", False), ("other ", True)]))

-- | Whether that is who controls something, said by 'place' and not by the noun.
whoseLast :: Noun.Conjunct -> Bool
whoseLast f = case f of
  Filter.HeldByBound Holder.Controller _ -> True
  Filter.HeldByRecipient Holder.Controller -> True
  _ -> False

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
          Grammar.exactly "" Within
        ]

-- | A player's hand or graveyard, after "cards".
pile :: Grammar (Zone.Zone, PlayerRef.PlayerRef)
pile =
  let zones :: Grammar Zone.Zone
      zones = Grammar.choice [Grammar.exactly " hand" Zone.Hand, Grammar.exactly " graveyard" Zone.Graveyard, Grammar.exactly " library" Zone.Library]
      bound = Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot s -> Just s; _ -> Nothing)
      whose =
        Grammar.choice
          [ Grammar.exactly "your" Reference.you,
            bound (Reference.they "their"),
            bound (Reference.possessed Reference.thatPlayer),
            bound (Reference.possessed Reference.targetPlayer),
            bound (Reference.possessed Reference.defender),
            Reference.possessed Reference.choosing,
            Reference.possessed Reference.holder,
            Reference.chosenTheir,
            -- What each player of several does is counted for that player.
            Grammar.admitting (\s _ -> Foldable.null (Scope.person s) && Scope.whom s /= Just Reference.chosenPlayer) (Grammar.choice [Grammar.exactly "their" PlayerRef.Candidate, Grammar.admitting (\s _ -> Maybe.isNothing (Scope.whom s) || Scope.whom s == Just (PlayerRef.Relative PlayerRelation.Opponent)) (Scope.rarely (Grammar.exactly "that player's" PlayerRef.Candidate))]),
            Reference.possessed Reference.whomever
          ]
      -- Every player's.
      every = [Grammar.exactly " in all graveyards" (Zone.Graveyard, anyone), Grammar.exactly " in each graveyard" (Zone.Graveyard, anyone), Grammar.exactly " in your opponents' graveyards" (Zone.Graveyard, PlayerRef.Relative PlayerRelation.Opponent)]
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
            (Text.pack (plural "creature type" "creature types"), DistinctOf.CreatureTypes),
            (Text.pack (plural "different power" "different powers"), DistinctOf.Powers),
            (Text.pack (plural "different mana value" "different mana values"), DistinctOf.ManaValues),
            (Text.pack (plural "different mana cost" "different mana costs"), DistinctOf.ManaCosts),
            (Text.pack (plural "kind of counter" "different kinds of counters"), DistinctOf.CounterKinds)
          ]
      mine holder = Filter.HeldBy holder (ControllerRelation.Related PlayerRelation.You)
      -- What the turn's record has, whatever is left of it: whose it was is
      -- said by the words after.
      arriving = Record.inHistory (EventShape.CardArrivedIn CardArrivedIn.MkCardArrivedIn {CardArrivedIn.to = Zone.Battlefield, CardArrivedIn.excluding = Set.empty, CardArrivedIn.turn = WhichTurn.ThisTurn})
      past = pastOf (dead number)
      pastOf noun final make literal =
        counted $
          Grammar.partial
            (\f -> Just (make (Noun.conjunction (Noun.conjuncts f <> final))))
            (\c -> let fs = Noun.conjuncts (Count.filter c); rest = filter (\f -> Foldable.notElem f final) fs in Monad.guard (Foldable.all (\f -> Foldable.elem f fs) final && make (Count.filter c) == c) *> Just (Noun.conjunction rest))
            (Grammar.after noun literal)
   in Grammar.choice
        [ counted (objects number),
          Grammar.admitting (const (const (number == Oracle.Filter.Singular))) summed,
          Grammar.admitting (const (const (number == Oracle.Filter.Singular))) (Grammar.exactly "creature that attacked this turn" attackers),
          aggregated Aggregation.Distinct (\a -> case a of Aggregation.Distinct d -> Just d; _ -> Nothing) (Grammar.both (Grammar.after kinds " among ") (Grammar.choice [objects Oracle.Filter.Plural, Record.spells Oracle.Filter.Plural, crafted])),
          -- CR 201.2b.
          aggregated (const Aggregation.DistinctNames) (\a -> Monad.guard (a == Aggregation.DistinctNames)) (Grammar.both (Grammar.word "differently named ") (objects number)),
          -- CR 700.4.
          counted (Grammar.embed dying (Just . Count.filter) (Grammar.after (dead number) " that died this turn")),
          past [mine Holder.Controller] dying " that died under your control this turn",
          past [mine Holder.Controller] dying " you controlled that died this turn",
          past [mine Holder.Controller] harming " you controlled that dealt combat damage to a player this turn",
          past [mine Holder.Owner] dying " put into your graveyard from the battlefield this turn",
          past [] dying (plural " that was" " that were" <> " put into " <> plural "a graveyard" "graveyards" <> " from the battlefield this turn"),
          past [mine Holder.Controller] (Record.inHistory (EventShape.MovedFrom Zone.Battlefield)) " that left the battlefield under your control this turn",
          Record.number number,
          brought (plural Scope.One Scope.Many),
          unable number,
          Grammar.admitting (const (const (number == Oracle.Filter.Singular))) hued,
          Grammar.admitting (const (const (number == Oracle.Filter.Singular))) pip,
          -- CR 702.82b, CR 702.51c.
          Grammar.exactly (plural "creature" "creatures" <> " it devoured") (Quantity.BoundCount (SlotName.MkSlotName (Text.pack "thatDevoured"))),
          Grammar.exactly (plural "creature" "creatures" <> " that convoked it") Quantity.Convokers,
          Scope.rarely (Grammar.exactly (plural "creature" "creatures" <> " that convoked " <> Reference.self) Quantity.Convokers),
          countersOver number,
          -- "Other Zombie" too, of what is still there to be told from.
          pastOf (Noun.filtered (Grammar.before "other " (Reference.other (Noun.phrase Noun.Permanent number)))) [mine Holder.Controller] arriving " that entered the battlefield under your control this turn",
          past [mine Holder.Controller] arriving " that entered the battlefield under your control this turn",
          Grammar.embed Quantity.AsCast (\q -> case q of Quantity.AsCast n -> Just n; _ -> Nothing) (counted (formerly number)),
          -- CR 700.8a.
          -- CR 701.52a.
          Grammar.exactly (plural "Attraction" "Attractions" <> " you've visited this turn") (Quantity.Tallied TurnTally.AttractionsVisited Reference.you),
          -- CR 102.2.
          Grammar.exactly (plural "opponent" "opponents" <> " you have") opponents,
          voted (plural "vote" "votes"),
          Grammar.admitting (\s _ -> Scope.poll s == Just Scope.Finished) . Grammar.choice $
            [ Grammar.exactly (plural "opponent" "opponents" <> " who voted for a choice you voted for") (Quantity.BoundCount Target.votedWithYouSlot),
              Grammar.exactly (plural "opponent" "opponents" <> " who voted for a choice you didn't vote for") (Quantity.BoundCount Target.votedOtherwiseSlot)
            ],
          thisWay " this way" (\(one, many) -> Monad.guard (not (Foldable.null many)) *> [plural one many]),
          -- "Counter removed" to pay the cost.
          Scope.rarely (thisWay "" (\(one, many) -> Monad.guard (List.isSuffixOf " removed" one) *> [plural one many])),
          blocking number,
          Grammar.admitting (const (const (number == Oracle.Filter.Singular))) Chance.wins,
          counters (plural " counter on " " counters on "),
          playerCounters (plural " counter" " counters"),
          Grammar.admitting (const (const (number == Oracle.Filter.Singular))) manaFrom,
          Grammar.before (plural "color" "colors" <> " of mana spent to cast ") (spent ManaSpent.Colors),
          kicked (plural "time " "times "),
          Grammar.exactly (plural "time" "times" <> " " <> Reference.self <> " attacked this game") (Quantity.TimesHappened (TimesHappened.MkTimesHappened Happening.Attacked WhichTurn.ThisGame)),
          -- CR 903.8.
          Grammar.choice (fmap (\whose -> Grammar.exactly (plural "time" "times" <> " you've cast " <> whose <> " commander from the command zone this game") (Quantity.Recorded PlayerRecord.CommanderCasts Reference.you)) ["your", "a"]),
          Grammar.embed (Quantity.Recorded PlayerRecord.CommanderCasts . PlayerRef.InSlot) (\q -> case q of Quantity.Recorded PlayerRecord.CommanderCasts (PlayerRef.InSlot slot) -> Just slot; _ -> Nothing) (Grammar.before (plural "time " "times ") (Grammar.after (Reference.they "they") "'ve cast a commander from the command zone this game")),
          counted (shown number),
          Grammar.exactly (plural "creature" "creatures" <> " in your party") (Quantity.PartySize Reference.you)
        ]

-- | "Creatures you controlled as you cast ~", whatever became of them since (CR
-- 601.2i).
formerly :: Oracle.Filter.Number -> Grammar Count
formerly number =
  let yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      make f = members Zone.Battlefield anyone (Noun.conjunction (Noun.conjuncts f <> [yours]))
   in Grammar.embed make (Just . Noun.conjunction . List.delete yours . Noun.conjuncts . Count.filter) (Grammar.closed (dead number) (" you controlled as you cast " <> Reference.self))

-- | "Land you control and each land card in your graveyard": one number and
-- another.
summed :: Grammar Quantity.Quantity
summed =
  let one = counted (objects Oracle.Filter.Singular)
   in Grammar.embed sum_ (\q -> case q of Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus a c)) -> Just (a, c); _ -> Nothing) (Grammar.both one (Grammar.before " and each " one))

sum_ :: (Quantity.Quantity, Quantity.Quantity) -> Quantity.Quantity
sum_ (a, c) = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus a c))

-- | The creatures that attacked this turn (CR 508.1a), those still on the
-- battlefield and those that left it.
attackers :: Quantity.Quantity
attackers =
  let attacked = Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.Attacked Nothing Nothing Nothing)
   in sum_ (Quantity.Count (members Zone.Battlefield anyone attacked), Quantity.Count (Record.inHistory (EventShape.MovedFrom Zone.Battlefield) attacked))

-- | "Instant and sorcery cards you own in exile and in your graveyard", after
-- "the total number of".
owning :: Grammar Quantity.Quantity
owning =
  let mine = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)
      make f = sum_ (Quantity.Count (members Zone.Exile anyone (Noun.conjunction (Noun.conjuncts f <> [mine]))), Quantity.Count (members Zone.Graveyard Reference.you f))
      match q = case q of
        Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus _ (Quantity.Count c))) -> Monad.guard (make (Count.filter c) == q) *> Just (Count.filter c)
        _ -> Nothing
      cards = Noun.phrase Noun.Card Oracle.Filter.Plural
      both_ = " you own in exile and in your graveyard"
      -- What is said of them after where they are.
      trailing =
        Grammar.partial
          (\(fs, qs) -> Monad.guard (not (Foldable.null qs)) *> Just (make (Noun.conjunction (filter (/= Filter.And []) fs <> qs))))
          (fmap (List.partition (\f -> not (Noun.isQualifier f || Oracle.Filter.isDisjunction f)) . Noun.conjuncts) . match)
          (Grammar.both (Grammar.after cards both_) (Noun.qualifiers Noun.Card Oracle.Filter.Plural))
   in Grammar.choice [Grammar.embed make match (Grammar.after (Noun.filtered cards) both_), Grammar.mentioning both_ trailing]

-- | "The highest life total among all players" (CR 119).
extreme :: Grammar Quantity.Quantity
extreme =
  let over relation q = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverPlayers (PlayerRef.Relative relation), Count.filter = Filter.And [], Count.aggregation = Aggregation.Greatest q}
      life = Quantity.LifeTotal PlayerRef.Candidate
      negated = Quantity.Arithmetic . Arithmetic.Negate
      whom = [("all players", PlayerRelation.AnyPlayer), ("players", PlayerRelation.AnyPlayer), ("your opponents", PlayerRelation.Opponent)]
   in Grammar.choice (foldMap (\(w, relation) -> [Grammar.exactly ("the highest life total among " <> w) (over relation life), Grammar.exactly ("the lowest life total among " <> w) (negated (over relation (negated life)))]) whom)

-- | What the event that triggered was so much of: "1 life you lost".
brought :: Scope.Counted -> Grammar Quantity.Quantity
brought how =
  let much = Quantity.InSlot Target.thatMuchSlot
      named s = Grammar.choice (fmap (\(_, w) -> Grammar.exactly (Text.unpack w) much) (filter ((== how) . fst) (Scope.brought s)))
   in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s q -> Grammar.render (named s) s q}

-- | "Opponent who can't", after each was to discard a card (CR 101.3).
unable :: Oracle.Filter.Number -> Grammar Quantity.Quantity
unable number =
  let failed d = Quantity.Count opposing {Count.filter = Filter.Not (Filter.HoldsBoundAtLeast HoldsBound.MkHoldsBound {HoldsBound.holder = Holder.Owner, HoldsBound.reading = Scope.reading d, HoldsBound.atLeast = 1, HoldsBound.slot = Scope.done d, HoldsBound.filter = Filter.And []})}
      opposing = Count.MkCount {Count.scope = Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.Opponent), Count.filter = Filter.And [], Count.aggregation = Aggregation.Members}
      heeded d s = s {Scope.unread = Set.delete (Scope.done d) (Scope.unread s)}
      discards s = take 1 (filter (Foldable.elem (Text.pack "discarded") . Scope.participles) (Scope.wrought s))
      literal = case number of
        Oracle.Filter.Singular -> "opponent who can't"
        Oracle.Filter.Plural -> "opponents who can't"
      each d = Reference.noting (const (heeded d)) (Grammar.exactly literal (failed d))
      named = Grammar.choice . fmap each . discards
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting [literal], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s q -> Grammar.render (named s) s q}

-- | "The total power of the sacrificed creatures", which a cost was paid with.
spentTogether :: Grammar Quantity.Quantity
spentTogether =
  let total (m, slot) = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound slot, Count.filter = Filter.And [], Count.aggregation = Aggregation.Total (Quantity.Measure m)}
      measures = Grammar.spelled [(Text.pack "power", Measure.Power), (Text.pack "toughness", Measure.Toughness), (Text.pack "mana value", Measure.ManaValue)]
      match q = case q of
        Quantity.Count c | Aggregation.Total (Quantity.Measure m) <- Count.aggregation c, Scope.Type.OverBound _ slot <- Count.scope c -> Monad.guard (total (m, slot) == q) *> Just (m, slot)
        _ -> Nothing
      named s = Grammar.choice (fmap (\(w, slot) -> Grammar.exactly (Text.unpack w) slot) (filter (Text.isSuffixOf (Text.pack "s") . fst) (Scope.yielded s)))
   in Grammar.embed total match (Grammar.both (Grammar.before "the total " (Grammar.after measures " of ")) Grammar.MkGrammar {Grammar.opens = Grammar.starting ["the "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s slot -> Grammar.render (named s) s slot})

-- | "Of its colors", "of that spell's colors" (CR 105.2), after "for each".
hued :: Grammar Quantity.Quantity
hued =
  Grammar.partial
    (\(slot, m) -> Just (measured slot m))
    ( \q -> case q of
        Quantity.Measure m -> Just (Target.selfSlot, m)
        Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure m)) -> Just (slot, m)
        _ -> Nothing
    )
    (Grammar.before "of " (Grammar.both (Grammar.after (Grammar.choice [Reference.pronoun "its", Reference.possessed Reference.that]) " ") (Grammar.spelled [(Text.pack "colors", Measure.ColorCount), (Text.pack "creature types", Measure.CreatureTypeCount)])))

-- | "{R} in that spell's mana cost", after "for each": that symbol and no hybrid
-- of it (CR 107.4a).
pip :: Grammar Quantity.Quantity
pip =
  Grammar.embed
    (\(kind, slot) -> Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.ManaSymbolCount (ManaSymbolKind.PlainSymbol kind))))
    (\q -> case q of Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.ManaSymbolCount (ManaSymbolKind.PlainSymbol kind))) -> Just (kind, slot); _ -> Nothing)
    ( Grammar.both
        (Grammar.after (Grammar.partial (\m -> case m of ManaSymbol.OfType t -> Just t; _ -> Nothing) (Just . ManaSymbol.OfType) Cost.symbol) " in ")
        (Grammar.after (Reference.possessed Reference.that) " mana cost")
    )

-- | "+1/+1 counter on creatures you control", "counter among permanents you
-- control" (CR 122.1), of them all together.
countersOver :: Oracle.Filter.Number -> Grammar Quantity.Quantity
countersOver number =
  let noun = case number of
        Oracle.Filter.Singular -> "counter"
        Oracle.Filter.Plural -> "counters"
      kind = Grammar.choice [Grammar.exactly noun Quantity.ObjectCountersOfAnyKind, Grammar.embed Quantity.ObjectCounters (\q -> case q of Quantity.ObjectCounters k -> Just k; _ -> Nothing) (Grammar.after CounterWord.counterKind (" " <> noun))]
      total = aggregated Aggregation.Total (\a -> case a of Aggregation.Total q -> Just q; _ -> Nothing)
      held = Grammar.admitting (const (Foldable.any (\f -> Noun.isHeld f || whoseLast f) . Noun.conjuncts . Count.filter)) (objects Oracle.Filter.Plural)
      everywhere = sum_ (countersAmong Nothing, Quantity.Count (members Zone.Battlefield anyone (Filter.And [])) {Count.aggregation = Aggregation.Total Quantity.ObjectCountersOfAnyKind})
   in Grammar.choice (Grammar.exactly (noun <> " among players and permanents") everywhere : fmap (\joint -> total (Grammar.both (Grammar.after kind joint) held)) [" on ", " among "])

-- | The counters of a kind, or of any, that players have (CR 122.1).
countersAmong :: Maybe PlayerCounterKind.PlayerCounterKind -> Quantity.Quantity
countersAmong kind = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverPlayers anyone, Count.filter = Filter.And [], Count.aggregation = Aggregation.Total (Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally PlayerRef.Candidate kind))}

-- | "Counters among creatures you control", "different kinds of counters among
-- creatures you control", after how many there are.
heaped :: Grammar Quantity.Quantity
heaped =
  let held q = case q of
        Quantity.Count c -> case Count.aggregation c of
          Aggregation.Total (Quantity.ObjectCounters _) -> True
          Aggregation.Total Quantity.ObjectCountersOfAnyKind -> True
          Aggregation.Distinct DistinctOf.CounterKinds -> True
          _ -> False
        _ -> False
   in Grammar.mentioning "counters among " (Grammar.admitting (const held) (counting Oracle.Filter.Plural))

-- | "Card discarded this way", of what an instruction or a cost before did, in
-- the words given of those it goes by, and what follows them.
thisWay :: String -> ((String, String) -> [String]) -> Grammar Quantity.Quantity
thisWay end worded =
  let named s = Grammar.choice (Foldable.concatMap (\((one, many), q) -> fmap (\w -> Grammar.exactly (w <> end) q) (worded (Text.unpack one, Text.unpack many))) (Scope.tallies s))
      heeded (q, after, rest) = (q, Scope.heeding q after, rest)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.anything,
          Grammar.parse = \s t -> fmap heeded (Grammar.parse (named s) s t),
          Grammar.render = \s q -> fmap (fmap (Scope.heeding q)) (Grammar.render (named s) s q)
        }

-- | Those of what an instruction did that a description takes in, which need not
-- say again what the instruction said they all were.
done :: Scope.Deed -> Noun.Conjunct -> Count
done d f = Count.MkCount {Count.scope = Scope.Type.OverBound (Scope.reading d) (Scope.done d), Count.filter = Noun.conjunction ((Noun.conjuncts f List.\\ Scope.already d) <> Scope.besides d), Count.aggregation = Aggregation.Members}

-- | The descriptions a count of what an instruction did may be of.
undone :: Scope.Deed -> Count -> [Noun.Conjunct]
undone d n =
  let fs = Noun.conjuncts (Count.filter n) List.\\ Scope.besides d
      -- What it is by its type is the word for it: "nontoken creature".
      kinds = filter (\f -> case f of Filter.HasCardType _ -> True; Filter.HasSubtype _ -> True; _ -> False) (Scope.already d)
   in Monad.guard (done d (Noun.conjunction fs) == n) *> ListUtils.nubOrd [Noun.conjunction (fs <> kinds), Noun.conjunction fs]

-- | "Nontoken creature destroyed this way", "land cards milled this way",
-- "creatures you controlled that were destroyed this way".
wrought :: Oracle.Filter.Number -> Grammar Count
wrought number =
  let were = case number of
        Oracle.Filter.Singular -> " that was "
        Oracle.Filter.Plural -> " that were "
      yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      theirs = Filter.HeldByRecipient Holder.Controller
      past whose f = Noun.conjunction (Noun.conjuncts f <> [whose])
      present whose f = Monad.guard (Foldable.elem whose (Noun.conjuncts f)) *> Just (Noun.conjunction (List.delete whose (Noun.conjuncts f)))
      ways d = do
        verb <- fmap Text.unpack (Scope.participles d)
        -- CR 700.4.
        let said = if verb == "died" then " that died this way" else " " <> verb <> " this way"
            noun = Noun.filtered (Noun.phrase (if Scope.carded d then Noun.Card else Noun.Permanent) number)
            unheld = Grammar.admitting (const (not . Foldable.any Noun.isHeld . Noun.conjuncts)) noun
            held literal whose = Grammar.partial (Just . past whose) (present whose) (Grammar.after unheld (literal <> were <> verb <> " this way"))
            did literal whose = (if Foldable.null whose then Scope.rarely else id) (Grammar.partial (Just . (if Foldable.null whose then id else past (Noun.conjunction whose))) (if Foldable.null whose then Just else present (Noun.conjunction whose)) (Grammar.after unheld (literal <> said)))
            whosever who = Filter.HeldBy who (ControllerRelation.Related PlayerRelation.You)
            role = if Scope.carded d then Holder.Owner else Holder.Controller
            -- Who did it, and whose of what several did.
            doers = case Scope.by d of
              Just who
                | who == Reference.you -> [did " you" []]
                | who == PlayerRef.Relative PlayerRelation.AnyPlayer -> [did " you" [whosever role], did " they" [Filter.HeldByRecipient role]]
                | PlayerRef.Relative _ <- who -> [did " they" [Filter.HeldByRecipient role]]
                | otherwise -> [did " they" []]
              Nothing -> []
        Grammar.after unheld said : if verb == "died" then [] else [held " you controlled" yours, held " they controlled" theirs] <> doers
      of_ d g = Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = Grammar.parse (Grammar.partial (Just . done d) (const Nothing) g), Grammar.render = \s n -> foldMap (Grammar.render g s) (undone d n)}
      named s = Grammar.choice (Foldable.concatMap (\d -> fmap (of_ d) (ways d)) (Scope.wrought s))
      heeded n = Scope.heeding (Quantity.Count n)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.anything,
          Grammar.parse = \s t -> fmap (\(n, after, rest) -> (n, heeded n after, rest)) (Grammar.parse (named s) s t),
          Grammar.render = \s n -> fmap (fmap (heeded n)) (Grammar.render (named s) s n)
        }

-- | "The greatest number of cards a player discarded this way".
foremost :: Grammar Quantity.Quantity
foremost =
  let whole d = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverPlayers anyone, Count.filter = Filter.And [], Count.aggregation = Aggregation.Greatest (Quantity.Count (done d (Filter.HeldByRecipient Holder.Owner)))}
      named s = Grammar.choice (fmap (Grammar.exactly "the greatest number of cards a player discarded this way" . whole) (discards s))
      heeded s = Foldable.foldr (Scope.heeding . Quantity.Count . flip done (Filter.And [])) s (discards s)
      discards = filter (Foldable.elem (Text.pack "discarded") . Scope.participles) . Scope.wrought
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting ["the greatest number"],
          Grammar.parse = \s t -> fmap (\(q, after, rest) -> (q, heeded after, rest)) (Grammar.parse (named s) s t),
          Grammar.render = \s q -> fmap (fmap heeded) (Grammar.render (named s) s q)
        }

-- | "Creature blocking it", "creature blocking it beyond the first" (CR 509.1g).
blocking :: Oracle.Filter.Number -> Grammar Quantity.Quantity
blocking number =
  let make (slot, n) = if slot == Target.selfSlot then Quantity.BlockersBeyond n else against slot (Quantity.BlockersBeyond n)
      match q = case q of
        Quantity.BlockersBeyond n -> Just (Target.selfSlot, n)
        Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.BlockersBeyond n)) -> Just (slot, n)
        _ -> Nothing
      noun = case number of
        Oracle.Filter.Singular -> "creature blocking "
        Oracle.Filter.Plural -> "creatures blocking "
   in Grammar.embed make match (Grammar.both (Grammar.before noun (Grammar.choice [itself, Reference.pronoun "it", Reference.that])) (Grammar.choice [Grammar.exactly " beyond the first" 1, Grammar.exactly "" 0]))

-- | The source: "~", or "it".
itself :: Grammar SlotName.SlotName
itself = Grammar.admitting (const (== Target.selfSlot)) (Grammar.choice [Grammar.exactly Reference.self Target.selfSlot, Reference.lastKnown (Reference.pronoun "it")])

-- | "Time it was kicked" (CR 702.33c), of a source with multikicker.
kicked :: String -> Grammar Quantity.Quantity
kicked noun =
  let offered s = foldMap (\k -> case k of Keyword.Multikicker _ -> [KeywordDesignator.OfKeyword k]; _ -> []) (Set.toList (Scope.offers s)) <> (Monad.guard (Foldable.length (filter isKicker (Set.toList (Scope.offers s))) > 1) *> [KeywordDesignator.Printed (Just KeywordFamily.Kicker)])
      -- "Kicker {G} and/or {W}" (CR 702.33b).
      isKicker k = case k of
        Keyword.Kicker _ -> True
        _ -> False
      paid = Quantity.TimesPaid
      named s = Grammar.choice (fmap (\k -> Grammar.partial (const (Just (paid k))) (\q -> Monad.guard (q == paid k) *> Just Target.selfSlot) (Grammar.before noun (Grammar.after itself " was kicked"))) (offered s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting [noun], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s q -> Grammar.render (named s) s q}

-- | "Mana from a Cave spent to cast it" (CR 106.3), the source.
manaFrom :: Grammar Quantity.Quantity
manaFrom =
  Grammar.partial
    (Just . fst)
    (\q -> Just (q, Target.selfSlot))
    (Grammar.both (Grammar.after manaOf " spent to cast ") itself)

-- | "Mana from a Treasure", "mana from an artifact source" (CR 106.3), "{G}{G}".
manaOf :: Grammar Quantity.Quantity
manaOf =
  let -- "{G}{G}", two of it at a time.
      pairs t = Quantity.Arithmetic (Arithmetic.Quotient Quotient.MkQuotient {Quotient.rounding = Rounding.Down, Quotient.quantity = Quantity.ManaSpent (ManaSpent.OfType t CostPortion.TotalCost ColorWording.Unwritten), Quotient.divisor = Quantity.Literal 2})
      tagged make match = Grammar.partial (fmap (Quantity.ManaSpent . ManaSpent.Tagged) . make) (\q -> case q of Quantity.ManaSpent (ManaSpent.Tagged t) -> match t; _ -> Nothing)
   in Grammar.choice
        [ tagged
            (\f -> case f of Filter.HasSubtype t -> Just (ProductionTag.Subtype t); _ -> Nothing)
            (\t -> case t of ProductionTag.Subtype x -> Just (Filter.HasSubtype x); _ -> Nothing)
            (Grammar.before "mana from a " (Noun.subtyped Oracle.Filter.Singular)),
          tagged (const (Just (ProductionTag.CardType CardType.Artifact))) (\t -> Monad.guard (t == ProductionTag.CardType CardType.Artifact) *> Just ()) (Grammar.word "mana from an artifact source"),
          Grammar.spelled (fmap (\(w, c) -> (Text.pack (w <> w), pairs (ManaType.Colored c))) [("{W}", Color.White), ("{U}", Color.Blue), ("{B}", Color.Black), ("{R}", Color.Red), ("{G}", Color.Green)])
        ]

-- | The mana spent to cast the source, or the spell cast (CR 601.2h), after the
-- words for it.
spent :: ManaSpent.ManaSpent -> Grammar Quantity.Quantity
spent which =
  Grammar.partial
    (\slot -> Just (if slot == Target.selfSlot then Quantity.ManaSpent which else against slot (Quantity.ManaSpent which)))
    ( \q -> case q of
        Quantity.ManaSpent m | m == which -> Just Target.selfSlot
        Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.ManaSpent m)) | m == which -> Just slot
        _ -> Nothing
    )
    (Grammar.choice [itself, Scope.rarely (Reference.pronoun "her"), Grammar.admitting (const (/= Target.selfSlot)) (Reference.pronoun "it"), theSpell])

-- | "That spell", whatever has been named since: the one the event or an
-- instruction was about.
theSpell :: Grammar SlotName.SlotName
theSpell =
  let spells s = ListUtils.nubOrd (filter (== Trigger.castSpell) (Scope.befallen s) <> Scope.spells s)
      only s = case spells s of [slot] -> Just slot; _ -> Nothing
      named = Grammar.choice [Grammar.word "that spell", Scope.rarely (Grammar.word "the spell")]
      g =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens named,
            Grammar.parse = \s t -> do
              slot <- foldMap pure (only s)
              fmap (\((), after, rest) -> (slot, Reference.reading slot after, rest)) (Grammar.parse named s t),
            Grammar.render = \s slot -> Monad.guard (only s == Just slot) *> fmap (fmap (Reference.reading slot)) (Grammar.render named s ())
          }
   in Grammar.choice [g, Grammar.admitting (\s slot -> Maybe.isNothing (only s) && Foldable.elem slot (spells s)) Reference.thatSpell]

-- | "Charge counter on ~", "+1/+1 counters on it" (CR 122.1), the source's, or
-- those of what grants the ability.
counters :: String -> Grammar Quantity.Quantity
counters noun =
  let make (kind, slot) = if slot == Target.selfSlot then Quantity.ObjectCounters kind else Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.ObjectCounters kind))
      match q = case q of
        Quantity.ObjectCounters kind -> Just (kind, Target.selfSlot)
        Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.ObjectCounters kind)) -> Just (kind, slot)
        _ -> Nothing
      -- Of whatever kind.
      every = Grammar.exactly (drop 1 noun) ()
      makeAny ((), slot) = if slot == Target.selfSlot then Quantity.ObjectCountersOfAnyKind else Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot Quantity.ObjectCountersOfAnyKind)
      matchAny q = case q of
        Quantity.ObjectCountersOfAnyKind -> Just ((), Target.selfSlot)
        Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot Quantity.ObjectCountersOfAnyKind) -> Just ((), slot)
        _ -> Nothing
   in Grammar.choice
        [ Grammar.embed make match (Grammar.both (Grammar.after CounterWord.counterKind noun) (Grammar.choice [itself, Reference.granting, Reference.lastKnown Reference.that])),
          Grammar.embed makeAny matchAny (Grammar.both every (Reference.preferring itself (Reference.lastKnown (Grammar.choice [Reference.pronoun "it", Reference.that]))))
        ]

-- | "Experience counters you have", "poison counters that player has", "poison
-- counter your opponents have" (CR 122.1).
playerCounters :: String -> Grammar Quantity.Quantity
playerCounters noun =
  let tally who kind = Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally who (Just kind))
      together kind = Quantity.Count (Count.MkCount {Count.scope = Scope.Type.OverPlayers (PlayerRef.Relative PlayerRelation.Opponent), Count.filter = Filter.And [], Count.aggregation = Aggregation.Total (tally PlayerRef.Candidate kind)})
      ofPerson kind word_ =
        Grammar.embed
          (flip tally kind . PlayerRef.InSlot)
          (\q -> case q of Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally (PlayerRef.InSlot slot) (Just k)) | k == kind -> Just slot; _ -> Nothing)
          (Grammar.before (word_ <> " ") (Grammar.after Reference.thatPlayer " has"))
      each kind =
        let word_ = Text.unpack (Oracle.Cost.playerCounterWord kind) <> noun
         in [Grammar.exactly (word_ <> " you have") (tally Reference.you kind), ofPerson kind word_, Grammar.exactly (word_ <> " your opponents have") (together kind)]
   in Grammar.choice (Foldable.concatMap each [minBound .. maxBound])

-- | "Nonland card revealed this way" (CR 701.20a).
shown :: Oracle.Filter.Number -> Grammar Count
shown number =
  let among slot = Grammar.embed (\f -> Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound slot, Count.filter = f, Count.aggregation = Aggregation.Members}) (Just . Count.filter) (Grammar.after (Noun.filtered (Noun.phrase Noun.Card number)) " revealed this way")
      named s = Grammar.choice (foldMap (pure . among) (Scope.shown s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s c -> Grammar.render (named s) s c}

-- | "Feather vote", of one of the words voted for, or "vote you received", of
-- the players (CR 701.38a). "They" are each of several.
voted :: String -> Grammar Quantity.Quantity
voted noun =
  let word_ slot = Grammar.exactly (Text.unpack (SlotName.unwrap slot) <> " " <> noun) (Quantity.InSlot slot)
      received slot = fmap (\(who, p) -> Grammar.exactly (noun <> " " <> who <> " received") (Quantity.VotesReceived VotesReceived.MkVotesReceived {VotesReceived.slot = slot, VotesReceived.player = p})) [("you", Reference.you), ("they", PlayerRef.Candidate)]
      among s = Grammar.choice $ case Scope.poll s of
        Just (Scope.Words slots) -> fmap word_ slots
        Just (Scope.Players slot) -> received slot
        _ -> []
   in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (among s) s t, Grammar.render = \s q -> Grammar.render (among s) s q}

-- | The permanents of a description that died this turn (CR 700.4, CR 608.2i).
dying :: Noun.Conjunct -> Count
dying = Record.inHistory (EventShape.MovedBetween (MovedBetween.MkMovedBetween Zone.Battlefield Zone.Graveyard))

-- | Those that dealt combat damage to a player this turn (CR 608.2i).
harming :: Noun.Conjunct -> Count
harming = Record.inHistory (EventShape.SourceDealtDamage SourceDealtDamage.MkSourceDealtDamage {SourceDealtDamage.kind = Just DamageKind.Combat, SourceDealtDamage.recipients = Set.singleton (DamageRecipient.Player anyone)})

-- | What a description of the dead says, but for whose they were, which is said
-- in the past tense: "creature you controlled".
dead :: Oracle.Filter.Number -> Grammar Noun.Conjunct
dead number = Grammar.admitting (const (not . Foldable.any Noun.isHeld . Noun.conjuncts)) (Noun.filtered (Noun.phrase Noun.Permanent number))

-- | What a number is said to be: "the number of creatures you control", "its
-- power" (CR 208.1), "the greatest power among creatures you control", "your
-- devotion to black" (CR 700.5).
amount :: Grammar Quantity.Quantity
amount = Reference.wanting (Grammar.choice [differing, term, worked])

-- | "The difference", of the two numbers a condition before it set apart, and
-- "the difference between its power and its toughness", whichever is the greater
-- (CR 107.1b).
differing :: Grammar Quantity.Quantity
differing =
  let literal = "the difference"
      told s = Grammar.choice (foldMap (pure . Grammar.exactly literal) (Scope.difference s))
      over (a, b) = Quantity.Arithmetic (Arithmetic.NonNegative (sum_ (a, Quantity.Arithmetic (Arithmetic.Negate b))))
      apart (a, b) = sum_ (over (a, b), over (b, a))
      match q = case q of
        Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Arithmetic (Arithmetic.NonNegative (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus a (Quantity.Arithmetic (Arithmetic.Negate b))))))) _)) -> Just (a, b)
        _ -> Nothing
      -- "Its power and toughness".
      tougher q = case q of
        Quantity.Measure Measure.Power -> Just (Quantity.Measure Measure.Toughness)
        Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot n) -> fmap (against slot) (tougher n)
        _ -> Nothing
      both_ = Grammar.partial (\a -> fmap ((,) a) (tougher a)) (\(a, b) -> Monad.guard (tougher a == Just b) *> Just a) (Grammar.after characteristic " and toughness")
   in Grammar.choice
        [ Grammar.MkGrammar {Grammar.opens = Grammar.starting [literal], Grammar.parse = \s t -> Grammar.parse (told s) s t, Grammar.render = \s q -> Grammar.render (told s) s q},
          Grammar.embed apart match (Grammar.before (literal <> " between ") (Grammar.choice [both_, Chance.results, Grammar.both term (Grammar.before " and " term)]))
        ]

-- | A number worked out from others (CR 107.1): "1 plus the number of artifacts
-- you control", "3 minus the number of cards in their hand", "twice its power",
-- "half your life total, rounded up".
worked :: Grammar Quantity.Quantity
worked =
  let plus = Grammar.embed sum_ (\q -> case q of Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus a c)) -> Just (a, c); _ -> Nothing)
      less = Grammar.embed (Quantity.Arithmetic . Arithmetic.Negate) (\q -> case q of Quantity.Arithmetic (Arithmetic.Negate n) -> Just n; _ -> Nothing)
      -- "Minus 4" is as card data writes it, four less.
      fewer = Grammar.embed (Quantity.Literal . negate) (\q -> case q of Quantity.Literal n | n < 0 -> Just (negate n); _ -> Nothing) digits
      digits = Grammar.admitting (const (> 0)) (Grammar.choice [Grammar.digits, Grammar.exactly "one" 1, Number.several])
      number = Number.literal digits
      twice = Grammar.embed (times 2) (\q -> case q of Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes _ n)) -> Just n; _ -> Nothing) (Grammar.before "twice " term)
      either_ = Grammar.choice [term, twice]
      -- What a sum is of has been named before it: "that creature's power plus its
      -- toughness".
      left = either_ {Grammar.render = \s q -> filter ((== Scope.slots s) . Scope.slots . snd) (Grammar.render either_ s q)}
   in Grammar.choice
        [ twice,
          halved (Grammar.before "half " term),
          plus (Grammar.both number (Grammar.before " plus " either_)),
          plus (Grammar.both Number.unsaid (Grammar.choice [Grammar.before " plus " number, Grammar.before " minus " fewer])),
          plus (Grammar.both number (Grammar.before " minus " (less term))),
          plus (Grammar.both left (Grammar.choice [Grammar.before " plus " (Grammar.choice [number, either_]), Grammar.before " minus " (Grammar.choice [fewer, less term])]))
        ]

-- | Half of a number, and which way it is rounded (CR 107.1a).
halved :: Grammar Quantity.Quantity -> Grammar Quantity.Quantity
halved g = Grammar.partial (Just . fst) (\q -> Just (q, ())) (halvedOf (Grammar.partial (\q -> Just (q, ())) (Just . fst) g))

-- | 'halved', of so many of something: "half X Food tokens, rounded up".
halvedOf :: (Eq a) => Grammar (Quantity.Quantity, a) -> Grammar (Quantity.Quantity, a)
halvedOf g =
  Grammar.embed
    (\((q, a), rounding) -> (Quantity.Arithmetic (Arithmetic.Quotient Quotient.MkQuotient {Quotient.rounding = rounding, Quotient.quantity = q, Quotient.divisor = Quantity.Literal 2}), a))
    (\(q, a) -> case q of Quantity.Arithmetic (Arithmetic.Quotient (Quotient.MkQuotient rounding n _)) -> Just ((n, a), rounding); _ -> Nothing)
    (Grammar.both g rounded)

-- | ", rounded up", or nothing where 'Scope.rounding' has it.
rounded :: Grammar Rounding.Rounding
rounded =
  let said = Grammar.spelled [(Text.pack ", rounded up", Rounding.Up), (Text.pack ", rounded down", Rounding.Down)]
      way s = maybe said (Grammar.exactly "") (Scope.rounding s)
   in Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (way s) s t, Grammar.render = \s r -> Grammar.render (way s) s r}

-- | "Half X cards, rounded down", given the noun.
halfX :: String -> Grammar Quantity.Quantity
halfX noun = halved (Grammar.before "half " (Grammar.after Number.x (" " <> noun)))

-- | "The greatest number of creatures a player controls", "of creatures you
-- control that have a creature type in common".
crowded :: Grammar Quantity.Quantity
crowded =
  let greatest relation = Record.over (PlayerRef.Relative relation) (Filter.And []) . Aggregation.Greatest
      theirs = Filter.HeldByRecipient Holder.Controller
      each relation f = greatest relation (Quantity.Count (members Zone.Battlefield anyone (Noun.conjunction (Noun.conjuncts f <> [theirs]))))
      unheld = Grammar.admitting (const (not . Foldable.any Noun.isHeld . Noun.conjuncts)) (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural))
      match q = case q of
        Quantity.Count c | Aggregation.Greatest (Quantity.Count n) <- Count.aggregation c -> Just (Noun.conjunction (List.delete theirs (Noun.conjuncts (Count.filter n))))
        _ -> Nothing
      held (relation, words_) = Grammar.embed (each relation) match (Grammar.after unheld words_)
   in Grammar.before "the greatest number of " . Grammar.choice $
        [ aggregated (const (Aggregation.MostSharing Trait.CreatureType)) (\a -> Monad.guard (a == Aggregation.MostSharing Trait.CreatureType)) (Grammar.partial (Just . (,) ()) (Just . snd) (Grammar.after (objects Oracle.Filter.Plural) " that have a creature type in common")),
          held (PlayerRelation.AnyPlayer, " a player controls"),
          held (PlayerRelation.Opponent, " an opponent controls"),
          Grammar.exactly "cards an opponent has drawn this turn" (greatest PlayerRelation.Opponent (Record.drawn PlayerRef.Candidate))
        ]

-- | A number read straight off the game.
term :: Grammar Quantity.Quantity
term =
  let many = Grammar.choice [objects Oracle.Filter.Plural, Record.spells Oracle.Filter.Plural]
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
      -- Of one card, or of several together.
      ofMaterials = Grammar.partial (\(m, ()) -> case m of Quantity.Measure x -> Just (ofPile ExiledPile.CraftMaterials x); _ -> Nothing) (\q -> case q of Quantity.AgainstExiledPile p | Quantity.Measure x <- AgainstExiledPile.quantity p, ofPile ExiledPile.CraftMaterials x == q -> Just (Quantity.Measure x, ()); _ -> Nothing)
   in flip Grammar.rather PhraseBook.amounts . Grammar.choice $
        [ thisWay " this way" (\(one, several) -> Monad.guard (Foldable.null several) *> ["the " <> one]),
          Grammar.before "the number of " (counting Oracle.Filter.Plural),
          Grammar.embed (\slot -> Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure Measure.ColorCount))) (\q -> case q of Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure Measure.ColorCount)) -> Just slot; _ -> Nothing) (Grammar.before "the number of colors " (Grammar.after theSpell " is")),
          spentTogether,
          -- CR 903.8.
          Grammar.exactly "your highest commander tax among your commanders" (Quantity.Recorded PlayerRecord.CommanderTax Reference.you),
          characteristic,
          intensity,
          excess,
          noted,
          discovered,
          lasting $ aggregated Aggregation.Greatest (\a -> case a of Aggregation.Greatest q -> Just q; _ -> Nothing) (Grammar.both (Grammar.before "the greatest " (Grammar.after measure " among ")) (Grammar.choice [many, gathered])),
          Scope.rarely . lasting $ aggregated Aggregation.Greatest (\a -> case a of Aggregation.Greatest q -> Just q; _ -> Nothing) (Grammar.both (Grammar.before "the highest " (Grammar.after measure " among ")) (Grammar.choice [many, gathered])),
          Grammar.embed Quantity.AsCast (\q -> case q of Quantity.AsCast n -> Just n; _ -> Nothing) (aggregated Aggregation.Greatest (\a -> case a of Aggregation.Greatest q -> Just q; _ -> Nothing) (Grammar.both (Grammar.before "the greatest " (Grammar.after measure " among ")) (formerly Oracle.Filter.Plural))),
          -- "The toughness of the creature you sacrificed this way".
          Scope.rarely (aggregated Aggregation.Total (\a -> case a of Aggregation.Total q -> Just q; _ -> Nothing) (Grammar.both (Grammar.before "the " (Grammar.after measure " of the ")) (Grammar.admitting (const (Foldable.elem (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)) . Noun.conjuncts . Count.filter)) (wrought Oracle.Filter.Singular)))),
          lasting $ aggregated Aggregation.Total (\a -> case a of Aggregation.Total q -> Just q; _ -> Nothing) (Grammar.both (Grammar.before "the total " (Grammar.after measure " of ")) (Grammar.choice [many, Scope.rarely (Grammar.before "the " (wrought Oracle.Filter.Plural))])),
          foremost,
          crowded,
          extreme,
          Grammar.before "the amount of " (brought Scope.Whole),
          Scope.rarely (Grammar.before "the " (brought Scope.Whole)),
          Scope.rarely (Grammar.admitting (\s _ -> Foldable.elem (Scope.Whole, Text.pack "damage") (Scope.brought s)) (Grammar.exactly "that damage" (Quantity.InSlot Target.thatMuchSlot))),
          Scope.rarely (Grammar.admitting (\s _ -> Scope.much s == Just (Quantity.InSlot Target.thatMuchSlot)) (Grammar.exactly "the damage dealt" (Quantity.InSlot Target.thatMuchSlot))),
          -- The cards that left your graveyard, where no instruction has named others.
          Grammar.admitting (\s _ -> Scope.permanent s && Maybe.isNothing (Scope.pile s) && Maybe.isNothing (Scope.loosed s)) (Grammar.exactly "the greatest mana value among those cards" (Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.AsBound Trigger.departedPermanent, Count.filter = Filter.And [], Count.aggregation = Aggregation.Greatest (Quantity.Measure Measure.ManaValue)})),
          Grammar.before "the total number of " owning,
          Scope.rarely (Grammar.before "the number of " owning),
          Grammar.choice (fmap (\kind -> Grammar.exactly ("the total number of " <> Text.unpack (Oracle.Cost.playerCounterWord kind) <> " counters among players") (countersAmong (Just kind))) [minBound .. maxBound]),
          Grammar.exactly "the total number of cards in all players' hands" (Quantity.Count (members Zone.Hand anyone (Filter.And []))),
          Grammar.exactly "the greatest mana value of a commander you own on the battlefield or in the command zone" (commanded [Filter.Or [Filter.IsInZone Zone.Battlefield, Filter.IsInZone Zone.Command]]),
          Grammar.exactly "the greatest mana value among your commanders" (commanded []),
          Grammar.exactly "your life total" (Quantity.LifeTotal Reference.you),
          -- CR 103.4.
          Grammar.partial
            (\who -> Just (Quantity.StartingLifeTotal (StartingLifeTotal.MkStartingLifeTotal who LifeStart.AsGameBegan)))
            (\q -> case q of Quantity.StartingLifeTotal (StartingLifeTotal.MkStartingLifeTotal who LifeStart.AsGameBegan) -> Just who; _ -> Nothing)
            (Grammar.after (Grammar.choice [Grammar.exactly "your" Reference.you, Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot slot -> Just slot; _ -> Nothing) (Reference.they "their")]) " starting life total"),
          -- CR 702.140d.
          Grammar.exactly ("the number of times " <> Reference.self <> " has mutated") (Quantity.TimesHappened (TimesHappened.MkTimesHappened Happening.Mutated WhichTurn.ThisGame)),
          Grammar.embed
            (\slot -> against slot timesCommanded)
            (\q -> case q of Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot n) | n == timesCommanded -> Just slot; _ -> Nothing)
            (Grammar.before "the number of times " (Grammar.after (Grammar.admitting (const (/= Target.selfSlot)) (Reference.pronoun "it")) "'s been cast from the command zone this game")),
          Record.amount,
          -- CR 202.3, CR 601.2h.
          Grammar.before "the amount of mana spent to cast " (spent ManaSpent.Total),
          Grammar.before "your devotion to " devoted,
          -- CR 700.5.
          Grammar.before "the number of " (Grammar.after devoted " mana symbols in the mana costs of permanents you control"),
          -- The card another ability of the source exiled, said as it leaves (CR
          -- 607.2a).
          Grammar.admitting (\s _ -> Scope.permanent s && not (Scope.quoted s) && Scope.departed s == Just Target.selfSlot) (Grammar.exactly "the mana value of the exiled card" ofExiled),
          ofMaterials (Grammar.both (Grammar.before "the total " (Grammar.after measure " of the ")) (Exiled.crafted Oracle.Filter.Plural)),
          ofMaterials (Grammar.both (Grammar.before "the " (Grammar.after measure " of the ")) (Exiled.crafted Oracle.Filter.Singular)),
          Chance.result
        ]

-- | The mana value of what the source's own abilities exiled.
ofExiled :: Quantity.Quantity
ofExiled = ofPile ExiledPile.OwnAbilities Measure.ManaValue

-- | A characteristic of the cards of a pile, added up.
ofPile :: ExiledPile.ExiledPile -> Measure.Measure -> Quantity.Quantity
ofPile pile_ measure = Quantity.AgainstExiledPile AgainstExiledPile.MkAgainstExiledPile {AgainstExiledPile.pile = pile_, AgainstExiledPile.filter = Filter.And [], AgainstExiledPile.quantity = Quantity.Measure measure}

-- | "~'s intensity".
intensity :: Grammar Quantity.Quantity
intensity = Grammar.embed (const Quantity.Intensity) (const (Just Target.selfSlot)) (Grammar.admitting (const (== Target.selfSlot)) (Grammar.after (Grammar.choice [Reference.pronoun "its", Grammar.exactly (Reference.self <> "'s") Target.selfSlot]) " intensity"))

-- | "The amount of excess damage dealt this way" (CR 120.10).
excess :: Grammar Quantity.Quantity
excess =
  let dealt = "the amount of excess damage dealt"
      g = Grammar.choice [Grammar.word (dealt <> " this way"), Scope.rarely (Grammar.word (dealt <> " to that creature this way")), Scope.rarely (Grammar.word "the excess damage dealt this way"), Scope.rarely (Grammar.word "that excess damage"), Scope.rarely (Grammar.word "that amount of excess damage")]
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            slot <- foldMap pure (Scope.excess s)
            fmap (\((), after, rest) -> (Quantity.InSlot slot, Reference.reading slot after, rest)) (Grammar.parse g s t),
          Grammar.render = \s q -> do
            slot <- foldMap pure (Scope.excess s)
            Monad.guard (Quantity.InSlot slot == q)
            fmap (fmap (Reference.reading slot)) (Grammar.render g s ())
        }

-- | "The noted number", of what was noted before the ability saying so was given.
noted :: Grammar Quantity.Quantity
noted =
  let literal = "the noted number"
      told s = Grammar.choice (foldMap (pure . Grammar.exactly literal . Quantity.InSlot) (Scope.noted s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting [literal], Grammar.parse = \s t -> Grammar.parse (told s) s t, Grammar.render = \s q -> Grammar.render (told s) s q}

-- | How often an object has been cast from the command zone (CR 903.8).
timesCommanded :: Quantity.Quantity
timesCommanded = Quantity.TimesHappened (TimesHappened.MkTimesHappened Happening.CastFromCommandZone WhichTurn.ThisGame)

-- | Of your commanders, and where they are (CR 903.3).
commanded :: [Noun.Conjunct] -> Quantity.Quantity
commanded places =
  Quantity.Count
    Count.MkCount
      { Count.scope = Scope.Type.Anywhere,
        Count.filter = Noun.conjunction (Noun.conjuncts Noun.commander <> places),
        Count.aggregation = Aggregation.Greatest (Quantity.Measure Measure.ManaValue)
      }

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
      whose = Reference.lastKnown (Grammar.choice [named, Reference.possessed Reference.granting, Reference.pronoun "its", Scope.rarely (Reference.pronoun "his"), Scope.rarely (Reference.pronoun "her"), Reference.possessed Reference.that, Reference.possessed revealed, Scope.rarely (Reference.possessed shed), Reference.possessed interred, Reference.possessed Reference.victim, Reference.possessed theSpell, Scope.rarely (Reference.possessed Reference.asWorded), Scope.rarely Reference.asWorded])
      gone =
        let worded s = Grammar.choice (foldMap (\(ws, slot) -> fmap (\w -> Grammar.exactly (Text.unpack w) slot) ws) (Scope.gone s))
         in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["the "], Grammar.parse = \s t -> Grammar.parse (worded s) s t, Grammar.render = \s slot -> Grammar.render (worded s) s slot}
      -- A card targeted in a graveyard and exiled from it.
      interred =
        let card s = foldMap (\(slot, _) -> Monad.guard (Scope.adrift s == Just slot || fmap snd (Scope.exiled s) == Just False) *> [slot]) (Scope.interred s)
         in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["that card"], Grammar.parse = \s t -> Grammar.parse (Grammar.choice (fmap (Grammar.exactly "that card") (card s))) s t, Grammar.render = \s slot -> Grammar.render (Grammar.choice (fmap (Grammar.exactly "that card") (card s))) s slot}
      -- The card discarded to pay, where no other has been named.
      shed = Grammar.admitting (\s _ -> Scope.discarding s && Foldable.notElem (Text.pack "card") (Scope.called s)) (Grammar.exactly "that card" Target.discardedSlot)
      -- A card just revealed (CR 701.20a).
      revealed =
        let card s = Grammar.choice (foldMap (\(slot, _) -> [Grammar.exactly "that card" slot, Grammar.exactly "the revealed card" slot]) (Scope.exposed s))
         in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["that card", "the revealed card"], Grammar.parse = \s t -> Grammar.parse (card s) s t, Grammar.render = \s slot -> Grammar.render (card s) s slot}
   in unveiling . Grammar.choice . (: [lasting (sifted measures)]) $
        Grammar.partial
          (\(slot, m) -> Just (if banished_ slot m then lately slot m else measured slot m))
          ( \q -> case q of
              Quantity.Count c | Aggregation.Total (Quantity.Measure m) <- Count.aggregation c, Scope.Type.OverBound _ slot <- Count.scope c, banished_ slot m, lately slot m == q -> Just (slot, m)
              Quantity.Measure m -> Just (Target.selfSlot, m)
              Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure m)) -> Just (slot, m)
              _ -> Nothing
          )
          ( Grammar.choice
              [ Grammar.both (Grammar.after whose " ") measures,
                Grammar.both (Grammar.after atop " ") measures,
                Grammar.both (Grammar.after (Reference.possessed (Reference.targetPermanent Oracle.Filter.Singular)) " ") measures,
                Grammar.partial (\(m, slot) -> Just (slot, m)) (\(slot, m) -> Just (m, slot)) (Grammar.both (Grammar.before "the " (Grammar.after measures " of ")) (Grammar.choice [Reference.targetPermanent Oracle.Filter.Singular, Scope.rarely theSpell, Scope.rarely Reference.victim, gone]))
              ]
          )

-- | What is asked of the card just exiled face down, as it was before that: in
-- exile it has no characteristics (CR 406.3a).
unveiling :: Grammar Quantity.Quantity -> Grammar Quantity.Quantity
unveiling g =
  let veiled s = foldMap (\p -> Monad.guard (Scope.veiled p) *> [Scope.cards p]) (Scope.pile s)
      before_ s q = case q of
        Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure m)) | Foldable.elem slot (veiled s) -> lately slot m
        _ -> q
      after_ s q = case q of
        Quantity.Count c | Aggregation.Total (Quantity.Measure m) <- Count.aggregation c, Scope.Type.OverBound _ slot <- Count.scope c, Foldable.elem slot (veiled s), lately slot m == q -> [against slot (Quantity.Measure m)]
        _ -> Monad.guard (before_ s q == q) *> [q]
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> fmap (\(q, after, rest) -> (before_ s q, after, rest)) (Grammar.parse g s t),
          Grammar.render = \s q -> foldMap (Grammar.render g s) (after_ s q)
        }

-- | A power among cards exiled from a graveyard, which is what it last was there,
-- as Corpse Explosion's ruling has it of a cost.
lasting :: Grammar Quantity.Quantity -> Grammar Quantity.Quantity
lasting g =
  let read_ from to s q = case q of
        Quantity.Count c
          | Scope.Type.OverBound how slot <- Count.scope c,
            how == from,
            Foldable.any (\d -> Scope.exhumed d && Scope.done d == slot) (Scope.wrought s),
            measuring (Count.aggregation c) ->
              Quantity.Count c {Count.scope = Scope.Type.OverBound to slot}
        _ -> q
      measuring a = case a of
        Aggregation.Total (Quantity.Measure m) -> signed m
        Aggregation.Greatest (Quantity.Measure m) -> signed m
        _ -> False
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> fmap (\(q, after, rest) -> (read_ BoundReading.AsBound BoundReading.BeforeMove s q, after, rest)) (Grammar.parse g s t),
          Grammar.render = \s q -> Grammar.render g s (read_ BoundReading.BeforeMove BoundReading.AsBound s q)
        }

-- | "That card's mana value", of the one an "if" just asked for among what an
-- instruction did.
sifted :: Grammar Measure.Measure -> Grammar Quantity.Quantity
sifted measures =
  let total c m = Quantity.Count c {Count.aggregation = Aggregation.Total (Quantity.Measure m)}
      unnamed s = Foldable.null (Scope.antecedent s)
      worded s = Grammar.choice ((Monad.guard (unnamed s) *> [Grammar.word "its "]) <> fmap Grammar.word ["that card's ", "that creature's "])
      -- "The mana value of that card", "their total mana value".
      later s = Grammar.choice (foldMap (\c -> fmap (Grammar.partial (Just . total c) (totalled c)) [Grammar.before "the " (Grammar.after measures " of that card"), Grammar.before "their total " measures]) (Scope.sifted s))
      totalled c q = case q of
        Quantity.Count x | Aggregation.Total (Quantity.Measure m) <- Count.aggregation x, total c m == q -> Just m
        _ -> Nothing
      named s = Grammar.choice (foldMap (\c -> [Grammar.partial (\((), m) -> Just (total c m)) (\q -> case q of Quantity.Count x | Aggregation.Total (Quantity.Measure m) <- Count.aggregation x, total c m == q -> Just ((), m); _ -> Nothing) (Grammar.both (worded s) measures)]) (Scope.sifted s))
      whole s = Grammar.choice [named s, later s]
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting ["its ", "that ", "the ", "their "], Grammar.parse = \s t -> Grammar.parse (whole s) s t, Grammar.render = \s q -> Grammar.render (whole s) s q}

-- | Whether what is asked of a card a cost exiled is as it was before that:
-- power, by Corpse Explosion's ruling.
banished_ :: SlotName.SlotName -> Measure.Measure -> Bool
banished_ slot m = slot == Target.exiledSlot && signed m

lately :: SlotName.SlotName -> Measure.Measure -> Quantity.Quantity
lately slot m = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverBound BoundReading.BeforeMove slot, Count.filter = Filter.And [], Count.aggregation = Aggregation.Total (Quantity.Measure m)}

measured :: SlotName.SlotName -> Measure.Measure -> Quantity.Quantity
measured slot m = if slot == Target.selfSlot then Quantity.Measure m else against slot (Quantity.Measure m)

-- | A number read against what a slot holds.
against :: SlotName.SlotName -> Quantity.Quantity -> Quantity.Quantity
against slot = Quantity.AgainstSlot . AgainstSlot.MkAgainstSlot slot

-- | A number read against the source while the instruction is about another
-- object, whose power or history a bare one would be.
sourced :: Quantity.Quantity -> Quantity.Quantity
sourced q = case q of
  Quantity.Measure _ -> Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Target.selfSlot q)
  Quantity.Intensity -> Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Target.selfSlot q)
  Quantity.Arithmetic a -> Quantity.Arithmetic (fmap sourced a)
  Quantity.TimesHappened _ -> Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Target.selfSlot q)
  _ -> q

unsourced :: Quantity.Quantity -> Quantity.Quantity
unsourced q = case q of
  Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot inner@(Quantity.Measure _)) | slot == Target.selfSlot -> inner
  Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot inner@(Quantity.ObjectCounters _)) | slot == Target.selfSlot -> inner
  Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot inner@Quantity.ObjectCountersOfAnyKind) | slot == Target.selfSlot -> inner
  Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot Quantity.Intensity) | slot == Target.selfSlot -> Quantity.Intensity
  Quantity.Arithmetic a -> Quantity.Arithmetic (fmap unsourced a)
  Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot inner@(Quantity.TimesHappened _)) | slot == Target.selfSlot -> inner
  _ -> q

-- | The source's own number where a bare one is that of what is entering (CR
-- 614.12), as a sum over the source alone.
besideEntrant :: Quantity.Quantity -> Quantity.Quantity
besideEntrant q = case q of
  Quantity.Measure _ -> ofSource q
  Quantity.ObjectCounters _ -> ofSource q
  Quantity.ObjectCountersOfAnyKind -> ofSource q
  Quantity.Arithmetic a -> Quantity.Arithmetic (fmap besideEntrant a)
  _ -> q

-- | 'besideEntrant' undone, for no bare number of what is entering.
fromBesideEntrant :: Quantity.Quantity -> Maybe Quantity.Quantity
fromBesideEntrant q = case q of
  Quantity.Measure _ -> Nothing
  Quantity.ObjectCounters _ -> Nothing
  Quantity.ObjectCountersOfAnyKind -> Nothing
  Quantity.Count c | Aggregation.Total inner <- Count.aggregation c, q == ofSource inner -> Just inner
  Quantity.Arithmetic a -> fmap Quantity.Arithmetic (traverse fromBesideEntrant a)
  _ -> Just q

ofSource :: Quantity.Quantity -> Quantity.Quantity
ofSource q = Quantity.Count (members Zone.Battlefield anyone Filter.IsSource) {Count.aggregation = Aggregation.Total q}

-- | A change to power or toughness, which a power below zero does not turn
-- around (CR 107.1b).
floored :: Quantity.Quantity -> Quantity.Quantity
floored = nonNegative . owned

-- | 'sourced', of the source's counters too.
owned :: Quantity.Quantity -> Quantity.Quantity
owned q = case q of
  Quantity.ObjectCounters _ -> Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Target.selfSlot q)
  Quantity.ObjectCountersOfAnyKind -> Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot Target.selfSlot q)
  Quantity.Arithmetic a -> Quantity.Arithmetic (fmap owned a)
  _ -> sourced q

-- | A number, or zero in place of one below it, where it may be.
nonNegative :: Quantity.Quantity -> Quantity.Quantity
nonNegative q =
  let falls n = case n of
        Quantity.Literal k -> k < 0
        Quantity.Measure m -> signed m
        Quantity.LifeTotal _ -> True
        Quantity.AgainstSlot held -> falls (AgainstSlot.quantity held)
        Quantity.Count c -> case Count.aggregation c of
          Aggregation.Greatest m -> falls m
          Aggregation.Total m -> falls m
          _ -> False
        Quantity.Arithmetic (Arithmetic.Negate _) -> True
        Quantity.Arithmetic (Arithmetic.NonNegative _) -> False
        Quantity.Arithmetic a -> Foldable.any falls a
        _ -> False
   in case q of
        Quantity.Literal _ -> q
        Quantity.Arithmetic (Arithmetic.Negate n) -> Quantity.Arithmetic (Arithmetic.Negate (nonNegative n))
        _ -> if falls q then Quantity.Arithmetic (Arithmetic.NonNegative q) else q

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
perEach = perEachOf (counting Oracle.Filter.Singular)

-- | 'perEach', given what is counted.
perEachOf :: Grammar Quantity.Quantity -> Grammar (Quantity.Quantity, a) -> Grammar (Quantity.Quantity, a)
perEachOf each g =
  Grammar.mentioning " for each " $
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
      (Grammar.both g (Grammar.before " for each " each))

-- | A printed change to power and toughness, so many times over: "+1/+0 for each
-- artifact you control".
resized :: (Quantity.Quantity -> Quantity.Quantity) -> ((Quantity.Quantity, Quantity.Quantity), Quantity.Quantity) -> Maybe (Quantity.Quantity, Quantity.Quantity)
resized put ((p, t), q) =
  let each n = case n of
        Quantity.Literal 0 -> Just n
        Quantity.Literal 1 -> Just (put q)
        Quantity.Literal k
          | k > 1 -> Just (times k (put q))
          | otherwise -> fmap (Quantity.Arithmetic . Arithmetic.Negate) (each (Quantity.Literal (negate k)))
        _ -> Nothing
   in Monad.guard ((p, t) /= (Quantity.Literal 0, Quantity.Literal 0)) *> ((,) <$> each p <*> each t)

-- | What 'resized' was given, but for where it put the number.
unresized :: (Quantity.Quantity, Quantity.Quantity) -> Maybe ((Quantity.Quantity, Quantity.Quantity), Quantity.Quantity)
unresized (p, t) =
  let counted_ n = case n of
        Quantity.Literal _ -> Nothing
        Quantity.Arithmetic (Arithmetic.Negate m) -> counted_ m
        Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal _) q)) -> Just q
        _ -> Just n
      once q n = case n of
        Quantity.Literal 0 -> Just n
        Quantity.Arithmetic (Arithmetic.Negate m) -> once q m >>= \k -> case k of Quantity.Literal i | i > 0 -> Just (Quantity.Literal (negate i)); _ -> Nothing
        Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes k m)) | m == q -> Just k
        _ -> Monad.guard (n == q) *> Just (Quantity.Literal 1)
   in do
        q <- Maybe.listToMaybe (Maybe.mapMaybe counted_ [p, t])
        change <- (,) <$> once q p <*> once q t
        Just (change, q)

times :: Integer -> Quantity.Quantity -> Quantity.Quantity
times k n = Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal k) n))

-- | 'perEach' for a thing holding its number, which the functions find and set.
scaledBy :: (a -> Maybe (Quantity.Quantity, a)) -> (Quantity.Quantity -> a -> a) -> Grammar a -> Grammar a
scaledBy find set g =
  let one = Quantity.Literal 1
   in Grammar.partial (\(q, a) -> Just (set q a)) (fmap (fmap (set one)) . find) (perEach (Grammar.partial find (Just . uncurry set) g))

-- | 'perEach' for a number alone.
scaled :: Grammar Quantity.Quantity -> Grammar Quantity.Quantity
scaled g = Grammar.partial (Just . fst) (\q -> Just (q, ())) (perEach (Grammar.partial (\q -> Just (q, ())) (Just . fst) g))

-- | A sentence that may close by saying what its X is: "you gain X life,
-- where X is the number of creatures you control" (CR 107.3i). What is said
-- with that X comes to @share@ of it, which @unshare@ undoes, giving X too.
defining :: (Eq a) => (Quantity.Quantity -> a -> a) -> (a -> Maybe (Quantity.Quantity, a)) -> Grammar a -> Grammar a
defining share unshare g =
  let clause = Text.pack ", where x is "
      asCast = Text.pack (" as you cast " <> Reference.self)
      undefine s = s {Scope.defined = Nothing}
      -- "Destroy target creature. Create X tokens, where X is that creature's mana
      -- value": no token is what they are numbered by.
      earlier s after = if Scope.called after == [Text.pack "token"] || Foldable.null (Scope.antecedent after) then naming s after else after
      naming s after = after {Scope.antecedent = Scope.antecedent s, Scope.befallen = Scope.befallen s, Scope.called = Scope.called s, Scope.gathered = Scope.gathered s, Scope.plural = Scope.plural s}
      -- "Where X is the number of cards exiled this way", of the number a cost
      -- announced, which is X already.
      paid = Quantity.InSlot Target.xSlot
      kept s = Foldable.any ((== paid) . snd) (Scope.tallies s)
      told t after = do
        Monad.guard (kept after && Maybe.isJust (Scope.wanted after) && Text.isInfixOf (Text.pack "X") t)
        (n, end) <- Grammar.render amount after paid
        Monad.guard (n /= Text.pack "X") *> [(t <> Text.pack ", where X is " <> n, end)]
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t ->
            Grammar.parse g s t
              <> ( do
                     -- The comma may be inside a quotation's marks.
                     Monad.guard (Foldable.any (\w -> Text.isInfixOf w t) [clause, Text.pack ",\" where x is "])
                     -- An X nothing has announced is the one defined here.
                     (bare, before, rest) <- Grammar.parse g s {Scope.known = Scope.Announced} t
                     closing <- foldMap pure (Text.stripPrefix clause rest)
                     (n, closed, more) <- Grammar.parse amount (earlier s before) closing
                     (q, end) <- pure (n, more) <> (Monad.guard (not (Scope.permanent s)) *> fmap ((,) (Quantity.AsCast n)) (Attempt.strip asCast more))
                     (a, stated, again) <- Grammar.parse g s {Scope.defined = Just q} t
                     -- What a target slot holds is worked out as targets are chosen,
                     -- before the spell is cast (CR 601.2c, CR 601.2i).
                     after <- if q == n then pure stated else do (_, slotted, left) <- Grammar.parse g s {Scope.defined = Just n} t; Monad.guard (left == rest); pure slotted
                     -- An X it does not define is another's. One divided among
                     -- targets is on their slot.
                     Monad.guard (again == rest && (a /= bare || Scope.slots after /= Scope.slots before || q == paid && kept s))
                     -- What X is may announce a target of its own: "cards in
                     -- target player's graveyard" (CR 115.1).
                     pure (share q a, (undefine after) {Scope.unread = Set.difference (Scope.unread after) (Set.difference (Scope.unread before) (Scope.unread closed)), Scope.spent = True, Scope.slots = Map.union (Scope.slots after) (Scope.slots closed), Scope.supply = Scope.supply closed, Scope.targeted = Scope.targeted closed}, end)
                 ),
          Grammar.render = \s a -> do
            let shared = unshare a
            (t, after) <- Grammar.render g s (maybe a snd shared)
            case Scope.defined after of
              Nothing -> Monad.guard (Maybe.isNothing shared) *> ((t, after) : told t after)
              Just q -> do
                Monad.guard (maybe (share q a == a) ((== q) . fst) shared)
                (plain, closing) <-
                  (q, Text.empty) : case q of
                    Quantity.AsCast n -> [(n, asCast)]
                    -- Of a target slot, which the words say or leave out.
                    _ -> Monad.guard (Maybe.isJust (Scope.wanted s) && not (Scope.permanent s)) *> [(q, asCast)]
                (n, end) <- Grammar.render amount (earlier s after) plain
                [(t <> Text.pack ", where X is " <> n <> closing, undefine (naming after end))]
        }
