{-# LANGUAGE Safe #-}

-- Conditions on what a player has or did: "that player has no cards in hand", "an
-- opponent controls more lands than you", "you have exactly 13 life" (CR 603.4,
-- CR 608.2c).
module Parun.Oracle.Syntax.PlayerCondition where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Record as Record
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Syntax.Scope
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.CardArrivedIn as CardArrivedIn
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControlMargin as ControlMargin
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.CrownHeld as CrownHeld
import qualified Parun.Types.CrownMoment as CrownMoment
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageTally as DamageTally
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeStart as LifeStart
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounterTally as PlayerCounterTally
import qualified Parun.Types.PlayerMeasure as PlayerMeasure
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Quotient as Quotient
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.SpellTally as SpellTally
import qualified Parun.Types.StartingLifeTotal as StartingLifeTotal
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Superlative as Superlative
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZonePosition as ZonePosition

type Grammar = Grammar.Grammar Syntax.Scope.Scope

-- | What a condition says of a player, or of any one of some.
condition :: Grammar Condition.Condition
condition = Grammar.choice [ofPerson, ofYou, ofAny PlayerRelation.Opponent "an opponent ", ofAny PlayerRelation.AnyPlayer "a player ", controlled]

yours, theirs :: Noun.Conjunct
yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
theirs = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)

permanents :: Noun.Conjunct -> Count.Count
permanents = Count.members Zone.Battlefield Count.anyone

inHand :: PlayerRef.PlayerRef -> Quantity.Quantity
inHand who = Quantity.Count (Count.members Zone.Hand who (Filter.And []))

many, single :: Grammar Noun.Conjunct
many = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
single = Cost.articled Noun.Permanent

-- | A condition said one way only.
always :: String -> Condition.Condition -> Grammar Condition.Condition
always = Grammar.exactly

-- | The same, in words written only where a text has them.
seldom :: String -> Condition.Condition -> Grammar Condition.Condition
seldom words_ = Syntax.Scope.rarely . Grammar.exactly words_

-- | So much of what one of those players may have.
greatest :: PlayerRelation.PlayerRelation -> Quantity.Quantity -> Grammar Integer -> Grammar Condition.Condition
greatest relation = Comparing.reached . Comparing.mostOf relation

-- | "An opponent controls no basic lands", "a player has one or fewer cards in
-- hand": what any one of those players has or did.
ofAny :: PlayerRelation.PlayerRelation -> String -> Grammar Condition.Condition
ofAny relation who =
  let anyone = PlayerRef.Relative relation
      among f = Comparing.least 1 (Quantity.Count (Count.Type.MkCount (Scope.OverPlayers anyone) f Aggregation.Members))
      unamong c = case c of
        Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | c == among (Count.Type.filter n) -> Just (Count.Type.filter n)
        _ -> Nothing
      having :: (a -> Noun.Conjunct) -> (Noun.Conjunct -> Maybe a) -> Grammar a -> Grammar Condition.Condition
      having make match = Grammar.embed (among . make) (unamong Monad.>=> match)
      said = Grammar.before who
      number n = ControlMargin.AtLeast (Integer.toNaturalSaturating n)
      controls :: Grammar (ControlMargin.ControlMargin, Noun.Conjunct) -> Grammar Condition.Condition
      controls = having (uncurry Filter.Controls) (\f -> case f of Filter.Controls m g -> Just (m, g); _ -> Nothing)
      margin m = Grammar.partial (\f -> Just (m, f)) (\(n, f) -> Monad.guard (n == m) *> Just f)
      counted :: Grammar ControlMargin.ControlMargin
      counted = Grammar.partial (Just . number) (\m -> case m of ControlMargin.AtLeast n | n > 1 -> Just (toInteger n); _ -> Nothing) (Grammar.closed Number.several " or more ")
      surplus = Grammar.partial (Just . ControlMargin.MoreThanYou . Integer.toNaturalSaturating) (\m -> case m of ControlMargin.MoreThanYou n | n > 1 -> Just (toInteger n); _ -> Nothing) (Grammar.before "at least " (Grammar.closed Number.several " more "))
      cards zone = having (\n -> Filter.CardsInZone zone (number n) (Filter.And [])) (\f -> case f of Filter.CardsInZone z (ControlMargin.AtLeast n) (Filter.And []) | z == zone -> Just (toInteger n); _ -> Nothing)
      -- So few that one more would be too many.
      few zone = having (\n -> Filter.Not (Filter.CardsInZone zone (number (n + 1)) (Filter.And []))) (\f -> case f of Filter.Not (Filter.CardsInZone z (ControlMargin.AtLeast n) (Filter.And [])) | z == zone, n > 1 -> Just (toInteger n - 1); _ -> Nothing)
      fewer = Grammar.spelled (fmap (\n -> (Prose.cardinal n, n)) [1 .. 20])
      candidate = PlayerRef.Candidate
      outdone hers mine = Condition.Compares (Compares.MkCompares (Comparing.mostOf relation hers) Comparison.GreaterThan mine)
      handful = Quantity.Count (Count.members Zone.Hand Count.anyone (Filter.HeldByRecipient Holder.Owner))
      -- The least life among them is the greatest of its negations.
      brought k = Comparing.least (negate k) (Comparing.mostOf relation (Quantity.Arithmetic (Arithmetic.Negate (Quantity.LifeTotal candidate))))
      poison = Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally candidate (Just PlayerCounterKind.Poison))
      superlative measure = Comparing.least 1 (Quantity.Count (Count.Type.MkCount (Scope.OverPlayers (PlayerRef.Superlative Superlative.MkSuperlative {Superlative.measure = measure, Superlative.comparison = Comparison.GreaterThan, Superlative.among = PlayerRelation.AnyPlayer})) (Filter.And []) Aggregation.Members))
      thisTurn = WhichTurn.ThisTurn
      cast = Quantity.SpellsCast (SpellTally.MkSpellTally candidate thisTurn)
      drawn = Quantity.Tallied (TurnTally.CardsDrawn thisTurn) candidate
      damaged whom kind = DealtDamage.MkDealtDamage {DealtDamage.recipient = whom, DealtDamage.kind = kind, DealtDamage.by = Nothing}
      hurt kind turn = Comparing.least 1 (Quantity.PlayersDealtDamage (DamageTally.MkDamageTally (damaged anyone kind) turn))
      struck = do
        (word, kind) <- [("damage", Nothing), ("combat damage", Just DamageKind.Combat), ("noncombat damage", Just DamageKind.Noncombat)]
        [ said (always ("was dealt " <> word <> " last turn") (hurt kind WhichTurn.LastTurn)),
          said (seldom ("has been dealt " <> word <> " this turn") (hurt kind thisTurn)),
          greatest relation (Quantity.DamageDealtToPlayersThisTurn (damaged candidate kind)) (said (Grammar.before "was dealt " (Grammar.closed Grammar.digits (" or more " <> word <> " this turn"))))
          ]
      buried = Quantity.Count (Record.inHistory (arriving Zone.Graveyard) (Filter.And [Filter.IsCard, Filter.HeldByRecipient Holder.Owner]))
      arriving zone = EventShape.CardArrivedIn CardArrivedIn.MkCardArrivedIn {CardArrivedIn.to = zone, CardArrivedIn.excluding = Set.empty, CardArrivedIn.turn = thisTurn}
      -- "An opponent had two or more lands enter the battlefield under their control
      -- this turn", all of them one opponent's.
      invaded =
        Grammar.embed
          (\(n, f) -> Comparing.least n (Comparing.mostOf relation (Quantity.Count (Record.inHistory (arriving Zone.Battlefield) (Noun.conjunction (Noun.conjuncts f <> [Filter.HeldByRecipient Holder.Controller]))))))
          ( \c -> case c of
              Condition.Compares (Compares.MkCompares (Quantity.Count m) _ (Quantity.Literal n))
                | Aggregation.Greatest (Quantity.Count k) <- Count.Type.aggregation m,
                  fs <- Noun.conjuncts (Count.Type.filter k),
                  Foldable.elem (Filter.HeldByRecipient Holder.Controller) fs ->
                    Just (n, Noun.conjunction (List.delete (Filter.HeldByRecipient Holder.Controller) fs))
              _ -> Nothing
          )
          (said (Grammar.before "had " (Grammar.both (Grammar.closed Number.several " or more ") (Grammar.closed many " enter the battlefield under their control this turn"))))
      one :: Grammar Noun.Conjunct -> Grammar ((Comparison.Comparison, Integer), Noun.Conjunct)
      one = Grammar.partial (\f -> Just ((Comparison.AtLeast, 1), f)) (\(n, f) -> Monad.guard (n == (Comparison.AtLeast, 1)) *> Just f)
      held = Filter.HeldBy Holder.Controller (ControllerRelation.Related relation)
   in Grammar.choice
        ( [ said (Grammar.before "controls " (controls (Grammar.both counted many))),
            said (Grammar.before "controls " (having (Filter.Not . Filter.Controls (ControlMargin.AtLeast 1)) (\f -> case f of Filter.Not (Filter.Controls (ControlMargin.AtLeast 1) g) -> Just g; _ -> Nothing) (Grammar.before "no " many))),
            said (Grammar.before "controls more " (controls (margin (ControlMargin.MoreThanYou 1) (Grammar.closed many " than you")))),
            said (Grammar.before "controls more " (controls (margin (ControlMargin.MoreThanEachOther 1) (Grammar.closed many " than each other player")))),
            said (Grammar.before "controls " (controls (Grammar.both surplus (Grammar.closed many " than you")))),
            said (Grammar.before "has " (cards Zone.Graveyard (Grammar.closed Number.several " or more cards in their graveyard"))),
            said (always "has no cards in hand" (among (Filter.Not (Filter.CardsInZone Zone.Hand (ControlMargin.AtLeast 1) (Filter.And []))))),
            said (Grammar.before "has " (few Zone.Hand (Grammar.closed fewer " or fewer cards in hand"))),
            said (always "has more cards in hand than you" (outdone handful (inHand Reference.you))),
            said (always "has more life than you" (outdone (Quantity.LifeTotal candidate) (Quantity.LifeTotal Reference.you))),
            greatest relation poison (said (Grammar.before "has " (Grammar.closed Number.several " or more poison counters"))),
            Grammar.embed brought (\c -> case c of Condition.Compares (Compares.MkCompares _ _ (Quantity.Literal k)) | c == brought (negate k) -> Just (negate k); _ -> Nothing) (said (Grammar.before "has " (Grammar.closed Grammar.digits " or less life"))),
            greatest relation cast (said (Grammar.before "cast " (Grammar.closed Number.several " or more spells this turn"))),
            Comparing.tallying (Record.inHistory (EventShape.SpellCast CastWindow.ThisTurn)) [held] (said (Grammar.before "has cast " (Grammar.closed (one (Cost.articled Noun.Spell)) " this turn"))),
            greatest relation drawn (said (Grammar.before "drew " (Grammar.closed Number.several " or more cards this turn"))),
            Syntax.Scope.rarely (greatest relation drawn (said (Grammar.before "has drawn " (Grammar.closed Number.several " or more cards this turn")))),
            greatest relation (changed LifeDirection.Lost candidate thisTurn) (said (Grammar.before "lost " (Grammar.closed Grammar.digits " or more life this turn"))),
            said (always "lost life last turn" (Comparing.least 1 (changed LifeDirection.Lost anyone WhichTurn.LastTurn))),
            greatest relation buried (said (Grammar.before "had " (Grammar.closed Number.several " or more cards put into their graveyard from anywhere this turn"))),
            invaded,
            Comparing.tallying (Record.inHistory (arriving Zone.Battlefield)) [held] (said (Grammar.before "had " (Grammar.closed (one single) " enter the battlefield under their control this turn")))
          ]
            <> struck
            <> (Monad.guard (relation == PlayerRelation.AnyPlayer) *> [said (always "has more cards in hand than each other player" (superlative PlayerMeasure.CardsInHand)), said (always "has more life than each other player" (superlative PlayerMeasure.LifeTotal))])
        )

changed :: LifeDirection.LifeDirection -> PlayerRef.PlayerRef -> WhichTurn.WhichTurn -> Quantity.Quantity
changed direction who turn = Quantity.LifeChanged (LifeTally.MkLifeTally who direction turn)

-- | "You control that creature", "an opponent controls that creature".
controlled :: Grammar Condition.Condition
controlled =
  let make f slot = Comparing.least 1 (Quantity.Count (permanents (Filter.And [Filter.IsBound slot, f])))
      holding f words_ =
        Grammar.embed
          (make f)
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | Filter.And (Filter.IsBound slot : _) <- Count.Type.filter n, c == make f slot -> Just slot; _ -> Nothing)
          (Grammar.before words_ Reference.that)
   in Grammar.choice [holding yours "you control ", holding theirs "an opponent controls "]

-- | That the top card of your library is so described.
atop :: Noun.Conjunct -> Condition.Condition
atop f = Comparing.least 1 (Quantity.Count (Count.Type.MkCount (Scope.InPosition ZonePosition.Top (InZone.MkInZone {InZone.zone = Zone.Library, InZone.player = Reference.you})) f Aggregation.Members))

isAtop :: Condition.Condition -> Bool
isAtop c = case c of
  Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> c == atop (Count.Type.filter n)
  _ -> False

-- | How you stand, and what you did.
ofYou :: Grammar Condition.Condition
ofYou =
  let you = Reference.you
      zero q = Comparing.compares q Comparison.Exactly 0
      exact k = (Comparison.Exactly, k)
      exactly_ :: Grammar Integer -> Grammar (Comparison.Comparison, Integer)
      exactly_ = Grammar.partial (Just . exact) (\(c, k) -> Monad.guard (c == Comparison.Exactly && k > 0) *> Just k)
      library = Quantity.Count (Count.members Zone.Library you (Filter.And []))
      starting n = Condition.Compares (Compares.MkCompares (Quantity.LifeTotal you) Comparison.AtLeast (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.StartingLifeTotal (StartingLifeTotal.MkStartingLifeTotal you LifeStart.AsGameBegan)) (Quantity.Literal n)))))
      spells = Record.inHistory (EventShape.SpellCast CastWindow.ThisTurn)
      drawn = Quantity.Tallied (TurnTally.CardsDrawn WhichTurn.ThisTurn) you
      both_ :: (Noun.Conjunct -> Condition.Condition) -> (Condition.Condition -> Maybe Noun.Conjunct) -> Grammar (Noun.Conjunct, Noun.Conjunct) -> Grammar Condition.Condition
      both_ make match = Grammar.embed (\(a, b) -> Condition.All [make a, make b]) (\c -> case c of Condition.All [a, b] -> (,) <$> match a <*> match b; _ -> Nothing)
      whose count f = Comparing.least 1 (Quantity.Count (count (Noun.conjunction (Noun.conjuncts f <> [yours]))))
      unwhose count c = case c of
        Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | f <- Noun.conjunction (List.delete yours (Noun.conjuncts (Count.Type.filter n))), c == whose count f -> Just f
        _ -> Nothing
      -- As the spell was cast, whatever became of them since (CR 601.2i).
      asCast f = Comparing.least 1 (Quantity.AsCast (Quantity.Count (permanents (Noun.conjunction (Noun.conjuncts f <> [yours])))))
      dragon = Condition.Any [Comparing.least 1 (Quantity.WasBound (SlotName.MkSlotName (Text.pack "thatRevealedCard"))), asCast (Filter.HasSubtype (Subtype.Listed ListedSubtype.Dragon))]
      -- "You control five or more lands with different names".
      alike = alikeAs ""
      alikeAs before aggregation words_ =
        Grammar.embed
          (\(n, f) -> uncurry (Comparing.compares (Quantity.Count ((permanents (Noun.conjunction (Noun.conjuncts f <> [yours]))) {Count.Type.aggregation = aggregation}))) n)
          ( \c -> case c of
              Condition.Compares (Compares.MkCompares (Quantity.Count n) comparison (Quantity.Literal k))
                | Count.Type.aggregation n == aggregation,
                  fs <- Noun.conjuncts (Count.Type.filter n),
                  Foldable.elem yours fs ->
                    Just ((comparison, k), Noun.conjunction (List.delete yours fs))
              _ -> Nothing
          )
          (Grammar.before "you control " (Grammar.both (Grammar.closed CounterWord.quantifier (' ' : before)) (Grammar.closed many words_)))
      poorest = Quantity.Arithmetic (Arithmetic.Negate (Comparing.mostOf PlayerRelation.Opponent (Quantity.Arithmetic (Arithmetic.Negate (Quantity.LifeTotal PlayerRef.Candidate)))))
      lives = Quantity.LifeTotal you
      fromOwnHand = Quantity.Count (spells (Filter.And [yours, Filter.WasCastFrom (Just Zone.Hand), Filter.HeldBy Holder.CastFromPile (ControllerRelation.Related PlayerRelation.You)]))
      played = Quantity.Tallied (TurnTally.LandsPlayed Set.empty) you
      lost = changed LifeDirection.Lost you WhichTurn.ThisTurn
      gained = changed LifeDirection.Gained you WhichTurn.ThisTurn
      -- No other player has as many.
      rivalled margin =
        let rival f = zero (Quantity.Count (Count.Type.MkCount (Scope.OverPlayers (PlayerRef.Relative PlayerRelation.AnotherPlayer)) (Filter.Controls margin f) Aggregation.Members))
         in Grammar.embed rival (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | Filter.Controls _ f <- Count.Type.filter n, c == rival f -> Just f; _ -> Nothing)
      none :: Grammar Noun.Conjunct -> Grammar ((Comparison.Comparison, Integer), Noun.Conjunct)
      none = Grammar.partial (\f -> Just (exact 0, f)) (\(n, f) -> Monad.guard (n == exact 0) *> Just f)
   in Grammar.choice
        [ Syntax.Scope.rarely (Comparing.tallying permanents [yours] (Grammar.before "you don't control " (none single))),
          Comparing.compared lives (Grammar.before "you have exactly " (exactly_ (Grammar.closed Grammar.digits " life"))),
          Syntax.Scope.rarely (Comparing.compared (inHand you) (Grammar.before "you have " (Grammar.closed CounterWord.quantifier " cards in your hand"))),
          always "you have a card in hand" (Comparing.least 1 (inHand you)),
          always "your library has no cards in it" (zero library),
          Comparing.compared library (Grammar.before "you have " (Grammar.closed (Grammar.admitting (const (/= exact 0)) CounterWord.quantifier) " cards in your library")),
          Grammar.embed starting (\c -> case c of Condition.Compares (Compares.MkCompares _ _ (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus _ (Quantity.Literal n))))) | c == starting n -> Just n; _ -> Nothing) (Grammar.before "you have at least " (Grammar.closed Grammar.digits " life more than your starting life total")),
          both_ (whose permanents) (unwhose permanents) (Grammar.before "you control " (Grammar.both (Grammar.closed single " and ") single)),
          both_ (whose spells) (unwhose spells) (Grammar.before "you've cast both " (Grammar.both (Grammar.closed (Cost.articled Noun.Spell) " and ") (Grammar.closed (Cost.articled Noun.Spell) " this turn"))),
          always "you didn't play a land this turn" (zero played),
          seldom "you have at least one card in hand" (Comparing.least 1 (inHand you)),
          Comparing.reached lost (Grammar.before "you lost " (Grammar.closed Grammar.digits " or more life this turn")),
          Comparing.reached (Quantity.DamageDealtToPlayersThisTurn (DealtDamage.MkDealtDamage {DealtDamage.recipient = you, DealtDamage.kind = Nothing, DealtDamage.by = Nothing})) (Grammar.before "you were dealt " (Grammar.closed Grammar.digits " or more damage this turn")),
          Grammar.embed (atop . Noun.conjunction . Noun.conjuncts) (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) | c == atop (Count.Type.filter n) -> Just (Count.Type.filter n); _ -> Nothing) (Grammar.before "the top card of your library is " (Grammar.choice [Cost.articled Noun.Card, Noun.colored])),
          rivalled (ControlMargin.MoreThanYou 0) (Grammar.before "you control more " (Grammar.closed many " than each other player")),
          always "you didn't lose life this turn" (zero lost),
          always "you gained and lost life this turn" (Condition.All [Comparing.least 1 gained, Comparing.least 1 lost]),
          always "you haven't cast a spell from your hand this turn" (zero fromOwnHand),
          always ("you revealed a Dragon card or controlled a Dragon as you cast " <> Reference.self) dragon,
          Grammar.embed asCast (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.AsCast (Quantity.Count n)) _ _) | f <- Noun.conjunction (List.delete yours (Noun.conjuncts (Count.Type.filter n))), c == asCast f -> Just f; _ -> Nothing) (Grammar.before "you controlled " (Grammar.closed single (" as you cast " <> Reference.self))),
          Syntax.Scope.rarely (Comparing.reached drawn (Grammar.before "you drew " (Grammar.closed Number.several " or more cards this turn"))),
          seldom "you've drawn more than one card this turn" (Comparing.least 2 drawn),
          alike (Aggregation.MostSharing Trait.Name) " with the same name",
          Syntax.Scope.rarely (alike (Aggregation.MostSharing Trait.Name) " with the same name as one another"),
          alike Aggregation.DistinctNames " with different names",
          Syntax.Scope.rarely (alikeAs "differently named " Aggregation.DistinctNames ""),
          alike (Aggregation.MostSharing Trait.CreatureType) " that share a creature type",
          alike (Aggregation.MostSharing Trait.Artist) " that share an artist",
          always "you have more life than an opponent" (Condition.Compares (Compares.MkCompares lives Comparison.GreaterThan poorest)),
          seldom "you have less life than an opponent" (Condition.Compares (Compares.MkCompares (Comparing.mostOf PlayerRelation.Opponent (Quantity.LifeTotal PlayerRef.Candidate)) Comparison.GreaterThan lives)),
          Syntax.Scope.rarely (Comparing.compared (Quantity.Count (Count.members Zone.Graveyard you (Filter.And []))) (Grammar.before "you have " (Grammar.closed CounterWord.quantifier " cards in your graveyard"))),
          Syntax.Scope.rarely (graves (Grammar.before "you have " (Grammar.both (Grammar.closed CounterWord.quantifier " ") (Grammar.closed cardsOf " in your graveyard")))),
          Syntax.Scope.rarely (graves (Grammar.both (Grammar.closed CounterWord.quantifier " ") (Grammar.closed cardsOf " are in your graveyard")))
        ]

-- | Cards of a description in your graveyard, so many of them.
graves :: Grammar ((Comparison.Comparison, Integer), Noun.Conjunct) -> Grammar Condition.Condition
graves = Comparing.tallying (Count.members Zone.Graveyard Reference.you) []

cardsOf :: Grammar Noun.Conjunct
cardsOf = Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Plural)

-- | "Its controller has three or more poison counters", "its controller is
-- poisoned" (CR 122.1f).
ofHolder :: Grammar Condition.Condition
ofHolder =
  let make (who, k) = Comparing.least k (Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally who (Just PlayerCounterKind.Poison)))
      many_ = Grammar.choice [Grammar.exactly " is poisoned" 1, Grammar.before " has " (Grammar.closed Number.several " or more poison counters")]
   in Grammar.mentioning " poison" $
        Grammar.embed
          make
          (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.PlayerCounters t) _ (Quantity.Literal k)) -> Just (PlayerCounterTally.player t, k); _ -> Nothing)
          (Grammar.both Reference.holder many_)

-- | How the player named last stands: "that player has no cards in hand", "they
-- control more lands than you".
ofPerson :: Grammar Condition.Condition
ofPerson =
  let said slot has controls is =
        let who = PlayerRef.InSlot slot
            among f = Comparing.least 1 (Quantity.Count (Count.Type.MkCount (Scope.OverPlayers who) f Aggregation.Members))
            its = Filter.HeldByBound Holder.Controller slot
            lead = Grammar.exactly " than each other player" (ControlMargin.MoreThanEachOther 1)
            -- More than you have.
            surpassing hers mine = Grammar.exactly "" (Condition.Compares (Compares.MkCompares hers Comparison.GreaterThan mine))
            outnumbers =
              Grammar.embed
                (\f -> Condition.Compares (Compares.MkCompares (Quantity.Count (permanents (Noun.conjunction (Noun.conjuncts f <> [its])))) Comparison.GreaterThan (Quantity.Count (permanents (Noun.conjunction (Noun.conjuncts f <> [yours]))))))
                ( \c -> case c of
                    Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> let fs = Noun.conjuncts (Count.Type.filter n) in Monad.guard (Foldable.elem its fs) *> Just (Noun.conjunction (List.delete its fs))
                    _ -> Nothing
                )
                (Grammar.before (controls <> "more ") (Grammar.closed many " than you"))
            margin match = Grammar.embed among (\c -> case c of Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _) -> match (Count.Type.filter n); _ -> Nothing)
            more :: Grammar Noun.Conjunct
            more =
              Grammar.choice
                [ Grammar.partial (\(f, m) -> Just (Filter.Controls m f)) (\f -> case f of Filter.Controls m g -> Just (g, m); _ -> Nothing) (Grammar.before (controls <> "more ") (Grammar.both many lead)),
                  Grammar.partial (\m -> Just (Filter.CardsInZone Zone.Hand m (Filter.And []))) (\f -> case f of Filter.CardsInZone Zone.Hand m (Filter.And []) -> Just m; _ -> Nothing) (Grammar.before (has <> "more cards in hand") lead),
                  Grammar.partial (Just . Filter.HasLife) (\f -> case f of Filter.HasLife m -> Just m; _ -> Nothing) (Grammar.before (has <> "more life") lead)
                ]
            life comparison = Grammar.embed ((,) comparison) (\(c, k) -> Monad.guard (c == comparison) *> Just k)
         in Grammar.choice
              [ margin Just more,
                outnumbers,
                Grammar.before (has <> "more cards in hand than you") (surpassing (inHand who) (inHand Reference.you)),
                Grammar.before (has <> "more life than you") (surpassing (Quantity.LifeTotal who) (Quantity.LifeTotal Reference.you)),
                Comparing.compared (inHand who) (Grammar.before has (Grammar.closed CounterWord.quantifier " cards in hand")),
                Comparing.compared (Quantity.LifeTotal who) (Grammar.before has (Grammar.choice [life Comparison.AtMost (Grammar.closed Grammar.digits " or less life"), life Comparison.AtLeast (Grammar.closed Grammar.digits " or more life")])),
                Comparing.tallying permanents [its] (Grammar.before controls (Comparing.anySome Noun.Permanent)),
                Grammar.exactly (is <> "the monarch") (Comparing.least 1 (Quantity.IsMonarch (CrownHeld.MkCrownHeld (SoleDesignation.Crown Crown.Monarch) who CrownMoment.Now))),
                -- CR 107.1: a life total is an integer, so it is less than half where it
                -- is less than the half rounded up.
                Grammar.exactly (has <> "less than half their starting life total") (Condition.Compares (Compares.MkCompares (Quantity.LifeTotal who) Comparison.LessThan (Quantity.Arithmetic (Arithmetic.Quotient (Quotient.MkQuotient Rounding.Up (Quantity.StartingLifeTotal (StartingLifeTotal.MkStartingLifeTotal who LifeStart.AsGameBegan)) (Quantity.Literal 2)))))),
                -- CR 608.2i.
                Grammar.exactly "attacked you during their last turn" (Comparing.least 1 (Quantity.AttackersInTheirLastTurn who Reference.you)),
                Grammar.exactly (is <> "you") (among (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.You)))
              ]
      one slot = said slot "has " "controls " "is "
      named = [(Reference.thatPlayer, one), (Reference.they "they", \slot -> said slot "have " "control " "are "), (Reference.defender, one), (Reference.targetPlayer, one)]
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting ["that ", "the ", "they ", "defending ", "target "],
          Grammar.parse = \s t -> do
            (who, predicate) <- Attempt.each named
            (slot, s1, t1) <- Grammar.parse (Grammar.after who " ") s t
            Grammar.parse (predicate slot) s1 t1,
          Grammar.render = \s c -> do
            slot <- ListUtils.nubOrd (Foldable.toList (Syntax.Scope.person s) <> Foldable.toList (Syntax.Scope.aggressor s) <> Foldable.toList (Syntax.Scope.defending s) <> Map.keys (Syntax.Scope.slots s))
            (who, predicate) <- named
            (t1, s1) <- Grammar.render (Grammar.after who " ") s slot
            (t2, s2) <- Grammar.render (predicate slot) s1 c
            [(t1 <> t2, s2)]
        }
