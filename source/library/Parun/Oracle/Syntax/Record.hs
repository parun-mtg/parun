{-# LANGUAGE Safe #-}

-- What players did this turn, off the turn's record (CR 608.2i): "spells you've
-- cast this turn", "the amount of life they lost this turn", "opponents you
-- attacked this turn".
module Parun.Oracle.Syntax.Record where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.AtMost as AtMost
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.CardArrivedIn as CardArrivedIn
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.ControlMargin as ControlMargin
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageTally as DamageTally
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DiscardTally as DiscardTally
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounterTally as PlayerCounterTally
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

type Count = Count.Count Quantity.Quantity

-- | The objects of a description this turn's record has so moved.
inHistory :: EventShape.EventShape Keyword.Keyword -> Noun.Conjunct -> Count
inHistory shape f = Count.MkCount {Count.scope = Scope.Type.InHistory shape, Count.filter = f, Count.aggregation = Aggregation.Members}

opponent :: PlayerRef.PlayerRef
opponent = PlayerRef.Relative PlayerRelation.Opponent

-- | Each of those players, and what is made of them.
over :: PlayerRef.PlayerRef -> Noun.Conjunct -> Aggregation.Aggregation Quantity.Quantity -> Quantity.Quantity
over who f aggregation = Quantity.Count Count.MkCount {Count.scope = Scope.Type.OverPlayers who, Count.filter = f, Count.aggregation = aggregation}

-- | One player and what they did, in the past tense and the perfect: "you
-- cast", "you've cast", "that player has cast".
did :: String -> String -> Grammar PlayerRef.PlayerRef
did past participle =
  let bound = Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot slot -> Just slot; _ -> Nothing)
   in Grammar.choice
        [ Grammar.exactly ("you " <> past) Reference.you,
          Grammar.exactly ("you've " <> participle) Reference.you,
          bound (Reference.they ("they " <> past)),
          bound (Reference.they ("they've " <> participle)),
          bound (Grammar.after Reference.thatPlayer (" " <> past)),
          bound (Grammar.after Reference.thatPlayer (" has " <> participle)),
          bound (Grammar.after Reference.targetPlayer (" " <> past)),
          -- What each player of several did is counted for that player.
          Grammar.admitting (\s _ -> Foldable.null (Scope.person s) && Scope.whom s /= Just Reference.chosenPlayer) $
            Grammar.choice (fmap (\words_ -> Grammar.exactly words_ PlayerRef.Candidate) ["they " <> past, "they've " <> participle, "that player " <> past, "that player has " <> participle])
        ]

-- | One player and what they did not do: "you didn't cast", "that player didn't
-- cast".
didn't :: String -> String -> Grammar PlayerRef.PlayerRef
didn't base participle =
  let bound = Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot slot -> Just slot; _ -> Nothing)
   in Grammar.choice
        [ Grammar.exactly ("you haven't " <> participle) Reference.you,
          Grammar.exactly ("you didn't " <> base) Reference.you,
          bound (Grammar.after Reference.thatPlayer (" didn't " <> base)),
          bound (Reference.they ("they didn't " <> base))
        ]

-- | Whose a spell those players cast was.
caster :: PlayerRef.PlayerRef -> Maybe Noun.Conjunct
caster who = case who of
  PlayerRef.Relative relation -> Just (Filter.HeldBy Holder.Controller (ControllerRelation.Related relation))
  PlayerRef.InSlot slot -> Just (Filter.HeldByBound Holder.Controller slot)
  PlayerRef.Candidate -> Just (Filter.HeldByRecipient Holder.Controller)
  _ -> Nothing

-- | 'caster', undone.
casting :: Noun.Conjunct -> Maybe PlayerRef.PlayerRef
casting f = case f of
  Filter.HeldBy Holder.Controller (ControllerRelation.Related relation) -> Just (PlayerRef.Relative relation)
  Filter.HeldByBound Holder.Controller slot -> Just (PlayerRef.InSlot slot)
  Filter.HeldByRecipient Holder.Controller -> Just PlayerRef.Candidate
  _ -> Nothing

-- | Spells someone cast this turn, from what and who the words say.
cast :: CastWindow.CastWindow -> Grammar (Noun.Conjunct, PlayerRef.PlayerRef) -> Grammar Count
cast window =
  let shape = EventShape.SpellCast window
      make (f, who) = fmap (\whose -> inHistory shape (Noun.conjunction (Noun.conjuncts f <> [whose]))) (caster who)
      match c = do
        let fs = Noun.conjuncts (Count.filter c)
        whose <- Foldable.find (Maybe.isJust . casting) fs
        Monad.guard (c == inHistory shape (Count.filter c))
        fmap ((,) (Noun.conjunction (List.delete whose fs))) (casting whose)
   in Grammar.partial make match

-- | "Spells you've cast this turn", "other spell you've cast this turn", which
-- is any but the one asking, and "spell you've cast this game that wasn't from
-- your starting deck".
spells :: Oracle.Filter.Number -> Grammar Count
spells count =
  let -- Of whom the noun itself says nothing.
      noun = Grammar.admitting (const (not . Foldable.any Noun.isHeld . Noun.conjuncts)) (Noun.filtered (Grammar.choice (Noun.phrase Noun.Spell count : (Monad.guard (count == Oracle.Filter.Singular) *> [Noun.together Noun.Spell]))))
      -- Said before or after the turn.
      stray =
        Grammar.partial
          (\(f, who) -> Monad.guard (who == Reference.you) *> Just (Noun.conjunction (Noun.conjuncts f <> [Noun.uncast]), who))
          (\(f, who) -> Monad.guard (who == Reference.you && Foldable.elem Noun.uncast (Noun.conjuncts f)) *> Just (Noun.conjunction (List.delete Noun.uncast (Noun.conjuncts f)), who))
          (Grammar.both (Grammar.after noun " ") (Grammar.choice (fmap (Grammar.after (did "cast" "cast")) [" this turn from anywhere other than your hand", " from anywhere other than your hand this turn"])))
      opponents = Grammar.choice [Grammar.exactly "your opponents have cast" opponent, Grammar.exactly "your opponents cast" opponent]
      whose = Grammar.both (Grammar.after noun " ") (Grammar.after (Grammar.choice [did "cast" "cast", opponents]) " this turn")
      -- "Spells you've cast this game that weren't from your starting deck".
      undecked =
        Grammar.partial
          (\(f, who) -> Just (Noun.conjunction (Noun.conjuncts f <> [Noun.undecked]), who))
          (\(f, who) -> Monad.guard (Foldable.elem Noun.undecked (Noun.conjuncts f)) *> Just (Noun.conjunction (List.delete Noun.undecked (Noun.conjuncts f)), who))
          (Grammar.both (Grammar.after noun " ") (Grammar.after (did "cast" "cast") (" this game that " <> (case count of Oracle.Filter.Singular -> "wasn't"; Oracle.Filter.Plural -> "weren't") <> " from your starting deck")))
      since = Grammar.both (Grammar.after noun " ") (Grammar.after (Grammar.exactly "you've cast" Reference.you) " since the beginning of your last turn")
   in Grammar.choice [cast CastWindow.SinceYourLastTurnBegan (Grammar.mentioning " since the beginning of your last turn" since), cast CastWindow.ThisTurn whose, cast CastWindow.ThisTurn stray, cast CastWindow.ThisGame undecked, cast CastWindow.OtherThanEvaluated (Grammar.before "other " whose)]

-- | "Other instant and sorcery spell you've cast before it this turn", and what
-- "it" is.
earlier :: Grammar (Count, SlotName.SlotName)
earlier =
  let noun = Grammar.admitting (const (not . Foldable.any Noun.isHeld . Noun.conjuncts)) (Noun.filtered (Grammar.choice [Noun.phrase Noun.Spell Oracle.Filter.Singular, Noun.together Noun.Spell]))
   in Grammar.both
        (cast CastWindow.BeforeEvaluated (Grammar.before "other " (Grammar.both (Grammar.after noun " ") (did "cast" "cast"))))
        (Grammar.before " before " (Grammar.after (Reference.pronoun "it") " this turn"))

-- | "You've cast another instant or sorcery spell this turn", asked by a spell
-- or by what it became.
another :: Grammar Count
another =
  cast
    CastWindow.OtherThanEvaluated
    (Grammar.partial (\f -> Just (f, Reference.you)) (\(f, who) -> Monad.guard (who == Reference.you) *> Just f) (Grammar.before "you've cast another " (Grammar.after (Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Singular)) " this turn")))

-- | "Life you've lost this turn", "life your opponents lost this turn", the
-- latter's added up.
life :: Grammar Quantity.Quantity
life =
  let changed direction who = Quantity.LifeChanged (LifeTally.MkLifeTally who direction WhichTurn.ThisTurn)
      total direction = over opponent (Filter.And []) (Aggregation.Total (changed direction PlayerRef.Candidate))
      each (direction, verb) =
        [ Grammar.embed (changed direction) (\q -> case q of Quantity.LifeChanged t | q == changed direction (LifeTally.player t) -> Just (LifeTally.player t); _ -> Nothing) (did verb verb),
          Grammar.exactly ("your opponents " <> verb) (total direction),
          Grammar.exactly ("your opponents have " <> verb) (total direction)
        ]
   in Grammar.before "life " (Grammar.after (Grammar.choice (foldMap each [(LifeDirection.Gained, "gained"), (LifeDirection.Lost, "lost")])) " this turn")

-- | "Combat damage" or damage of any kind (CR 120.2).
kinds :: [(String, Maybe DamageKind.DamageKind)]
kinds = [("damage", Nothing), ("combat damage", Just DamageKind.Combat), ("noncombat damage", Just DamageKind.Noncombat)]

-- | "Damage dealt to target opponent this turn".
damage :: Grammar Quantity.Quantity
damage =
  let dealt kind who = Quantity.DamageDealtToPlayersThisTurn DealtDamage.MkDealtDamage {DealtDamage.recipient = who, DealtDamage.kind = kind, DealtDamage.by = Nothing}
      whom =
        Grammar.choice
          [ Grammar.exactly "you" Reference.you,
            Grammar.exactly "your opponents" opponent,
            Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot slot -> Just slot; _ -> Nothing) (Grammar.choice [Reference.thatPlayer, Reference.targetPlayer])
          ]
      each (noun, kind) =
        Grammar.embed (dealt kind) (\q -> case q of Quantity.DamageDealtToPlayersThisTurn d | q == dealt kind (DealtDamage.recipient d) -> Just (DealtDamage.recipient d); _ -> Nothing) $
          Grammar.before (noun <> " dealt to ") (Grammar.after whom " this turn")
   in Grammar.choice (fmap each kinds)

-- | How many of those players were dealt damage of that kind.
dealtDamage :: PlayerRelation.PlayerRelation -> Maybe DamageKind.DamageKind -> Quantity.Quantity
dealtDamage whose kind = Quantity.PlayersDealtDamage DamageTally.MkDamageTally {DamageTally.dealt = DealtDamage.MkDealtDamage {DealtDamage.recipient = PlayerRef.Relative whose, DealtDamage.kind = kind, DealtDamage.by = Nothing}, DamageTally.turn = WhichTurn.ThisTurn}

discarded :: PlayerRef.PlayerRef -> Quantity.Quantity
discarded = Quantity.Tallied (TurnTally.CardsDiscarded DiscardTally.MkDiscardTally {DiscardTally.way = DiscardWay.AnyDiscard, DiscardTally.filter = Filter.And [], DiscardTally.turn = WhichTurn.ThisTurn})

drawn :: PlayerRef.PlayerRef -> Quantity.Quantity
drawn = Quantity.Tallied (TurnTally.CardsDrawn WhichTurn.ThisTurn)

-- | A number of what a player did, from that player.
tally :: (PlayerRef.PlayerRef -> Quantity.Quantity) -> Grammar PlayerRef.PlayerRef -> Grammar Quantity.Quantity
tally make = Grammar.embed make (\q -> case q of Quantity.Tallied _ who | q == make who -> Just who; _ -> Nothing)

-- | The tokens a player created this turn (CR 111.2), as card data counts them.
created :: Count
created =
  inHistory
    (EventShape.CardArrivedIn CardArrivedIn.MkCardArrivedIn {CardArrivedIn.to = Zone.Battlefield, CardArrivedIn.excluding = Set.singleton Zone.Stack, CardArrivedIn.turn = WhichTurn.ThisTurn})
    (Filter.And [Filter.IsToken, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)])

-- | The permanents of a description you sacrificed this turn (CR 701.21a).
sacrificed :: Noun.Conjunct -> Count
sacrificed = inHistory EventShape.Sacrificed

-- | Those that attacked this turn (CR 508.1a).
attacked :: Noun.Conjunct -> Count
attacked = inHistory (EventShape.AttackerDeclared AttackWindow.ThisTurn)

-- | Those that entered this turn.
entered :: Noun.Conjunct -> Count
entered = inHistory (EventShape.CardArrivedIn CardArrivedIn.MkCardArrivedIn {CardArrivedIn.to = Zone.Battlefield, CardArrivedIn.excluding = Set.empty, CardArrivedIn.turn = WhichTurn.ThisTurn})

-- | The permanent cards put into your graveyard this turn (CR 700.11).
descended :: Count
descended =
  let permanent = Filter.Or (fmap Filter.HasCardType [CardType.Artifact, CardType.Battle, CardType.Creature, CardType.Enchantment, CardType.Land, CardType.Planeswalker])
   in inHistory
        (EventShape.CardArrivedIn CardArrivedIn.MkCardArrivedIn {CardArrivedIn.to = Zone.Graveyard, CardArrivedIn.excluding = Set.empty, CardArrivedIn.turn = WhichTurn.ThisTurn})
        (Filter.And [Filter.IsCard, permanent, Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)])

yours :: Noun.Conjunct
yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)

-- | Those of a description that did it under your control, which the words
-- after say.
mine :: (Noun.Conjunct -> Count) -> Grammar Noun.Conjunct -> Grammar Count
mine count =
  Grammar.partial
    (\f -> Just (count (Noun.conjunction (Noun.conjuncts f <> [yours]))))
    (\c -> let fs = Noun.conjuncts (Count.filter c) in Monad.guard (Foldable.elem yours fs && c == count (Count.filter c)) *> Just (Noun.conjunction (List.delete yours fs)))

-- | What "the number of" and "for each" count of what players did: "cards you've
-- discarded this turn", "opponent who lost life this turn".
number :: Oracle.Filter.Number -> Grammar Quantity.Quantity
number count =
  let plural one many = case count of
        Oracle.Filter.Singular -> one
        Oracle.Filter.Plural -> many
      cards = plural "card " "cards "
      -- Whose it was is said by the words after.
      noun = Grammar.admitting (const (not . Foldable.any Noun.isHeld . Noun.conjuncts)) (Noun.filtered (Noun.phrase Noun.Permanent count))
      counted = Grammar.embed Quantity.Count (\q -> case q of Quantity.Count c -> Just c; _ -> Nothing)
      opponents = plural "opponent" "opponents"
      people = [(opponents, PlayerRelation.Opponent), (plural "player" "players", PlayerRelation.AnyPlayer)] <> (Monad.guard (count == Oracle.Filter.Plural) *> [("your opponents", PlayerRelation.Opponent)])
      besidesFirst n = Quantity.Arithmetic (Arithmetic.NonNegative (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n (Quantity.Arithmetic (Arithmetic.Negate (Quantity.Literal 1)))))))
      among relation f = Count.MkCount {Count.scope = Scope.Type.OverPlayers (PlayerRef.Relative relation), Count.filter = f, Count.aggregation = Aggregation.Members}
      -- Each such player once, however much is counted of them.
      once q = Quantity.AtMost AtMost.MkAtMost {AtMost.quantity = q, AtMost.limits = Quantity.Literal 1 :| []}
      poison = Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally PlayerRef.Candidate (Just PlayerCounterKind.Poison))
      infected k = over opponent (Filter.And []) (Aggregation.Total (once (Quantity.Arithmetic (Arithmetic.NonNegative (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus poison (Quantity.Literal (1 - k)))))))))
      poisoned joint =
        Grammar.partial
          (\k -> Monad.guard (k > 1) *> Just (infected k))
          (\q -> Foldable.find ((== q) . infected) [2 .. 10])
          (Grammar.before (opponents <> joint) (Grammar.after Number.several " or more poison counters"))
      harmed that = do
        (who, relation) <- [(opponents, PlayerRelation.Opponent), (plural "player" "players", PlayerRelation.AnyPlayer)]
        (harm, kind) <- kinds
        pure (Grammar.exactly (who <> that <> plural "was" "were" <> " dealt " <> harm <> " this turn") (dealtDamage relation kind))
   in Grammar.choice
        [ counted (spells count),
          -- "Other than the first".
          Grammar.partial (Just . besidesFirst) (\q -> case q of Quantity.Arithmetic (Arithmetic.NonNegative (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n _)))) -> Monad.guard (besidesFirst n == q) *> Just n; _ -> Nothing) (Grammar.after (counted (spells count)) " other than the first"),
          tally discarded (Grammar.before cards (Grammar.after (did "discarded" "discarded") " this turn")),
          tally drawn (Grammar.before cards (Grammar.after (did "drew" "drawn") " this turn")),
          -- A cycled card is discarded (CR 702.29a).
          Grammar.exactly (cards <> "you've cycled or discarded this turn") (discarded Reference.you),
          counted (mine sacrificed (Grammar.choice [Grammar.after noun " you've sacrificed this turn", Grammar.after noun " you sacrificed this turn"])),
          counted (mine entered (Grammar.after noun " you had enter the battlefield under your control this turn")),
          Grammar.exactly (plural "token" "tokens" <> " you created this turn") (Quantity.Count created),
          Grammar.exactly (plural "creature" "creatures" <> " you attacked with this turn") (Quantity.AttackersDeclaredThisTurn Reference.you),
          Grammar.exactly (plural "time" "times" <> " you descended this turn") (Quantity.Count descended),
          -- CR 508.6.
          Grammar.exactly (opponents <> " you attacked this turn") (Quantity.OpponentsAttacked AttackWindow.ThisTurn Reference.you),
          counted (Grammar.choice (fmap (\(who, relation) -> Grammar.embed (among relation) (\c -> Monad.guard (c == among relation (Count.filter c) && Count.filter c /= Filter.And []) *> Just (Count.filter c)) (Grammar.before who (standing count))) people)),
          Grammar.exactly (plural "player" "players" <> " who " <> plural "has" "have" <> " lost the game") (over PlayerRef.LostTheGame (Filter.And []) Aggregation.Members),
          Grammar.exactly (plural "player" "players" <> " who discarded a card this turn") (over (PlayerRef.Relative PlayerRelation.AnyPlayer) (Filter.And []) (Aggregation.Total (once (discarded PlayerRef.Candidate)))),
          Grammar.choice (fmap poisoned [" with ", plural " who has " " who have "]),
          Grammar.choice (harmed " who "),
          Scope.rarely (Grammar.choice (harmed " that ")),
          Grammar.choice (Monad.guard (count == Oracle.Filter.Singular) *> [Grammar.before "1 " life])
        ]

-- | Which players are counted, after what they are to you: "who controls more
-- creatures than you", "being attacked".
standing :: Oracle.Filter.Number -> Grammar Noun.Conjunct
standing number_ =
  let plural one many = case number_ of
        Oracle.Filter.Singular -> one
        Oracle.Filter.Plural -> many
      has = " who " <> plural "has " "have "
      controls = " who " <> plural "controls " "control "
      several = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
      margins = [("more ", ControlMargin.MoreThanYou 1), ("fewer ", ControlMargin.FewerThanYou 1), ("at least two more ", ControlMargin.MoreThanYou 2)]
      controlling margin = Grammar.embed (Filter.Controls margin) (\f -> case f of Filter.Controls m g | m == margin -> Just g; _ -> Nothing)
      fuller = Filter.CardsInZone Zone.Hand (ControlMargin.MoreThanYou 1) (Filter.And [])
      holding =
        Grammar.partial
          (\k -> Monad.guard (k > 1) *> Just (Filter.CardsInZone Zone.Hand (ControlMargin.AtLeast (Integer.toNaturalSaturating k)) (Filter.And [])))
          (\f -> case f of Filter.CardsInZone Zone.Hand (ControlMargin.AtLeast k) (Filter.And []) | k > 1 -> Just (toInteger k); _ -> Nothing)
          (Grammar.after Number.several " or more cards in hand")
   in Grammar.choice $
        [ Grammar.exactly " who lost life this turn" Filter.LostLifeThisTurn,
          Grammar.exactly " being attacked" (Filter.IsAttackedBy (Filter.And [])),
          Grammar.exactly " you're attacking" (Filter.IsAttackedBy yours),
          Grammar.exactly (has <> "less life than you") (Filter.HasLife (ControlMargin.FewerThanYou 1)),
          Grammar.exactly (has <> "more life than you") (Filter.HasLife (ControlMargin.MoreThanYou 1)),
          Grammar.exactly (has <> "more cards in hand than you") fuller,
          Scope.rarely (Grammar.exactly (has <> "more cards in their hand than you") fuller),
          Grammar.before " with " holding,
          Grammar.before has holding,
          controlling (ControlMargin.AtLeast 1) (Grammar.before controls (Cost.articled Noun.Permanent))
        ]
          <> fmap (\(words_, margin) -> controlling margin (Grammar.before (controls <> words_) (Grammar.after several " than you"))) margins

-- | "The amount of life you've lost this turn", "the damage dealt to target
-- opponent this turn".
amount :: Grammar Quantity.Quantity
amount =
  let totalled g = Grammar.choice [Grammar.before "the amount of " g, Grammar.before "the total amount of " g, Scope.rarely (Grammar.before "the " g), Scope.rarely (Grammar.before "the total " g)]
   in Grammar.choice [totalled life, totalled damage]
