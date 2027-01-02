{-# LANGUAGE Safe #-}

-- Costs paid as an ability resolves (CR 118.12), and the clauses that hang on them.
module Parun.Oracle.Syntax.Payment where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Minting as Minting
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Picking as Picking
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Oracle.Syntax.Token as Token
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.Behold as Behold
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostBasis as CostBasis
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CountersOnThis as CountersOnThis
import qualified Parun.Types.Create as Create
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.GateX as GateX
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Untap as Untap
import qualified Parun.Types.Zone as Zone

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | How much a price paid as an ability resolves comes to (CR 118.12).
data Price
  = -- | It is paid once for each: "{1} for each card in your hand".
    PerEach Quantity.Quantity
  | -- | Its X is this (CR 107.3c): "{X}, where X is ~'s power".
    WhereX Quantity.Quantity
  deriving (Eq, Show)

-- | Who pays, and what.
type Bill = (PlayerRef.PlayerRef, NonEmpty (Cost.Type.Cost Keyword.Keyword))

-- | A cost a player may pay as this resolves, on whose payment or refusal the
-- clause depends (CR 118.12).
gate :: PlayerRef.PlayerRef -> PayBranch.PayBranch -> NonEmpty (Cost.Type.Cost Keyword.Keyword) -> PayGate.PayGate
gate payer branch costs =
  PayGate.MkPayGate
    { PayGate.payer = payer,
      PayGate.grouping = PayerGrouping.Severally,
      PayGate.cost = CostChoice.MkCostChoice costs,
      PayGate.basis = Nothing,
      PayGate.branch = branch,
      PayGate.obligation = PayObligation.Optional,
      PayGate.perEach = Nothing,
      -- An X no announcement gave is the payer's to choose (CR 107.3f).
      PayGate.x = Monad.guard (Foldable.any varying costs) *> Just (GateX.Chosen Target.xSlot Nothing),
      PayGate.offeredAt = Nothing,
      PayGate.marks = Map.empty
    }

-- | A clause whose X, where one was announced, is not the payer's to choose.
announcing :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
announcing g =
  let -- One the words define is that either way.
      settled c = c {Clause.payGate = fmap (\p -> case PayGate.x p of Just (GateX.Defined _) -> p; _ -> p {PayGate.x = Nothing}) (Clause.payGate c)}
      open c = c {Clause.payGate = fmap (\p -> if Maybe.isJust (PayGate.x p) then p else p {PayGate.x = PayGate.x (gate (PayGate.payer p) (PayGate.branch p) (CostChoice.unwrap (PayGate.cost p)))}) (Clause.payGate c)}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> fmap (\(c, after, rest) -> (if Scope.announced s then settled c else c, after, rest)) (Grammar.parse g s t),
          Grammar.render = \s c ->
            if Scope.announced s
              then Monad.guard (settled c == c) *> Grammar.render g s (open c)
              else Grammar.render g s c
        }

-- | A clause for one way a payment may go.
paying :: PayBranch.PayBranch -> Bill -> [Effect] -> Clause.Clause Card.Card Ability
paying branch (payer, cs) es = (Sentence.clause Optionality.Mandatory Nothing es) {Clause.payGate = Just (gate payer branch cs)}

-- | What 'paying' was given.
paid :: Clause.Clause Card.Card Ability -> Maybe (Bill, [Effect])
paid c = fmap (\g -> ((PayGate.payer g, CostChoice.unwrap (PayGate.cost g)), Sentence.effects c)) (Clause.payGate c)

-- | "It endures 2" (CR 701.63a): counters its controller may put on it, or else a
-- token. Enduring 0 is nothing (CR 701.63b).
enduring :: Grammar (Clause.Clause Card.Card Ability)
enduring =
  let endured (slot, n) =
        let payer = PlayerRef.HolderOfBound Holder.Controller Hop.Itself slot
            (count, x, some) = case n of
              Quantity.Literal k -> (CostAmount.Fixed (Integer.toNaturalSaturating k), Nothing, Nothing)
              Quantity.InSlot named | named == Target.xSlot -> (CostAmount.Announced named, Nothing, Just (Comparing.least 1 n))
              _ -> (CostAmount.Announced Target.xSlot, Just (GateX.Defined n), Just (Comparing.least 1 n))
            counters = CostComponent.PutCountersOnThis CountersOnThis.MkCountersOnThis {CountersOnThis.kind = CounterKind.PlusOnePlusOne, CountersOnThis.count = count, CountersOnThis.holder = Monad.guard (slot /= Target.selfSlot) *> Just slot}
            spirit = Effect.Create (Minting.creating payer EntryRiders.defaultValue (Quantity.Literal 1) (Token.created (n, n) [Color.White] [Subtype.Listed ListedSubtype.Spirit] [CardType.Creature] []))
            c = paying PayBranch.IfNotPaid (payer, Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = [counters]} :| []) [spirit]
         in c {Clause.condition = some, Clause.payGate = fmap (\p -> p {PayGate.x = x}) (Clause.payGate c)}
      said c = case (fmap PayGate.payer (Clause.payGate c), Sentence.effects c) of
        (Just (PlayerRef.HolderOfBound _ _ slot), [Effect.Create e]) -> fmap ((,) slot . Power.unwrap) (Face.power (NonEmpty.head (Card.faces (Create.card e))))
        _ -> Nothing
   in Count.defining (const id) (const Nothing) $
        Grammar.embed endured said (Grammar.both (Grammar.after (Reference.again Reference.source (Reference.pronoun "it")) " endures ") Number.amount)

-- | A cost you pay.
yours :: Grammar (NonEmpty (Cost.Type.Cost Keyword.Keyword)) -> Grammar Bill
yours =
  let youSlot = PlayerRef.InSlot Target.youSlot
   in Grammar.partial (Just . (,) youSlot) (\(p, cs) -> Monad.guard (p == youSlot) *> Just cs)

-- | What you may do and then act on having done is a cost (CR 118.12), which the
-- pool writes either way, but for these.
instructed :: CostComponent.CostComponent Keyword.Keyword -> Bool
instructed c = case c of
  CostComponent.Forage _ -> True
  CostComponent.MoveThisFrom _ -> True
  CostComponent.ReturnPermanents _ -> True
  CostComponent.RevealCardsFromHand _ -> True
  _ -> False

-- | "You may pay {2}".
payable :: Grammar Bill
payable = Reference.noting (spending . snd) . yours . Grammar.before "you may " . Grammar.admitting (const (not . Foldable.any (Foldable.any instructed . Cost.Type.components))) $ Syntax.Cost.options Syntax.Cost.Base

-- | "You may pay {2}", which a clause after asks about.
offered :: Grammar (Clause.Clause Card.Card Ability)
offered = Grammar.embed (\bill -> paying (PayBranch.IfPaid Nothing) bill []) (fmap fst . paid) payable

-- | "You may pay {2}", and what is done where you do.
whenPaid :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
whenPaid g = announcing (Grammar.embed (uncurry (paying (PayBranch.IfPaid Nothing))) paid (Grammar.both payable g))

-- | "Sacrifice a creature", which you must where you can, and what is done where
-- you did.
sacrificing :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
sacrificing g =
  let given (_, cost :| others) = Foldable.null others && Foldable.all (== ManaCost.MkManaCost []) (Cost.Type.mana cost) && (case Foldable.toList (Cost.Type.components cost) of [CostComponent.Sacrifice _] -> True; _ -> False)
      duty o c = c {Clause.payGate = fmap (\p -> p {PayGate.obligation = o}) (Clause.payGate c)}
   in announcing $
        Grammar.embed
          (\(p, es) -> duty PayObligation.Mandatory (paying (PayBranch.IfPaid Nothing) p es))
          (\c -> Monad.guard (fmap PayGate.obligation (Clause.payGate c) == Just PayObligation.Mandatory) *> paid (duty PayObligation.Optional c))
          (Grammar.both (Reference.noting (spending . snd) (Grammar.admitting (const given) (yours (Syntax.Cost.options Syntax.Cost.Base)))) g)

-- | "You may pay {2}. If you do, draw a card".
gated :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
gated sentence =
  let done = Grammar.before ". if you do, " sentence
      plain = whenPaid done
   in Reference.noting (\_ s -> s {Scope.lent = Maybe.isJust (Scope.pile s)}) (Grammar.choice [plain, capped plain, amounted done])

-- | "You may pay {X}{R}, where X is ~'s power", and what is done where you do (CR
-- 107.3c). Of mana alone: what is done for X life asks for that X again, which
-- is worked out ahead of the payment.
amounted :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
amounted g =
  let -- A number of the source's names it.
      naming (_, q) s = case q of
        Quantity.AgainstSlot a | AgainstSlot.slot a == Target.selfSlot -> s {Scope.antecedent = [Target.selfSlot], Scope.plural = False}
        Quantity.Measure _ -> s {Scope.antecedent = [Target.selfSlot], Scope.plural = False}
        _ -> s
      where_ = Reference.noting naming $ Grammar.partial (\(c, p) -> case p of Just (WhereX q) -> Just (c, q); _ -> Nothing) (\(c, q) -> Just (c, Just (WhereX q))) (charging (Grammar.admitting (const (Maybe.isJust . priceIn)) payable))
   in Grammar.mentioning ", where x is " $
        Grammar.partial
          (\((bill, q), es) -> Just (pricing (Just (WhereX q)) (paying (PayBranch.IfPaid Nothing) bill es)))
          (\c -> case priceOf c of Just (WhereX q) -> fmap (\(bill, es) -> ((bill, q), es)) (paid c); _ -> Nothing)
          (Grammar.both where_ g)

-- | "X can't be greater than the amount of life you gained this turn", after what
-- its payer chose it for (CR 107.3f).
capped :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
capped g =
  let chosen most c = c {Clause.payGate = fmap (\p -> p {PayGate.x = Just (GateX.Chosen Target.xSlot most)}) (Clause.payGate c)}
      limit c =
        Clause.payGate c >>= PayGate.x >>= \x -> case x of
          GateX.Chosen _ most -> most
          GateX.Defined _ -> Nothing
      open c = c == chosen Nothing c && Maybe.isJust (Clause.payGate c)
   in Grammar.mentioning ". x can't be greater than " $
        Grammar.embed
          (\(c, most) -> chosen (Just most) c)
          (\c -> fmap ((,) (chosen Nothing c)) (limit c))
          (Grammar.both (Grammar.admitting (const open) g) (Grammar.before ". X can't be greater than " Count.amount))

-- | What a permanent does with itself first, as a cost it must pay.
compelled :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
compelled sentences =
  Grammar.mentioning ". if you do, " . Reference.laxly $
    Grammar.partial
      (\c -> Just c {Clause.payGate = fmap (\p -> p {PayGate.obligation = PayObligation.Mandatory}) (Clause.payGate c)})
      (const Nothing)
      (Grammar.embed (uncurry (paying (PayBranch.IfPaid Nothing))) paid (Grammar.both (yours (Syntax.Cost.options Syntax.Cost.Base)) (Grammar.before ". if you do, " sentences)))

-- | "Exile two cards from your graveyard. If you can't, sacrifice ~", which
-- exiles both or neither, by Egon, God of Death's ruling.
unable :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
unable sentences =
  let exiles (_, cost) = Foldable.any (\c -> case c of CostComponent.MoveCardsFromGraveyard m -> MoveCardsFromGraveyard.count m /= ObjectCount.Exactly (CostAmount.Fixed 1); _ -> False) (Cost.Type.components (NonEmpty.head cost))
      duty o c = c {Clause.payGate = fmap (\p -> p {PayGate.obligation = o}) (Clause.payGate c)}
   in Grammar.mentioning ". if you can't, " $
        Grammar.embed
          (\(p, es) -> duty PayObligation.Mandatory (paying PayBranch.IfNotPaid p es))
          (\c -> Monad.guard (fmap PayGate.obligation (Clause.payGate c) == Just PayObligation.Mandatory) *> paid (duty PayObligation.Optional c))
          (Grammar.both (Grammar.admitting (const exiles) (yours (Syntax.Cost.options Syntax.Cost.Base))) (Grammar.before ". if you can't, " sentences))

-- | "You may pay {2}. If you don't, sacrifice ~".
spurned :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
spurned sentences = Grammar.mentioning ". if you don't, " (announcing (Grammar.embed (uncurry (paying PayBranch.IfNotPaid)) paid (Grammar.both payable (Grammar.before ". if you don't, " sentences))))

-- | Both branches of one payment, which is offered once, by the clause at the
-- place given.
either_ :: Natural.Natural -> Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
either_ place sentence =
  let make (payment, (es, others)) = [paying (PayBranch.IfPaid Nothing) payment es, again (paying PayBranch.IfNotPaid payment others)]
      again c = c {Clause.payGate = fmap (\p -> p {PayGate.offeredAt = Just (ClauseIndex.MkClauseIndex place)}) (Clause.payGate c)}
      match cs = case cs of
        [a, b] -> do
          (payment, es) <- paid a
          Just (payment, (es, Sentence.effects b))
        _ -> Nothing
   in Grammar.mentioning ". if you do, " $
        Grammar.embed make match (Grammar.both payable (Sentence.undone (Grammar.before ". if you do, " sentence) (Grammar.choice [Grammar.before ". if you don't, " sentence, Grammar.before ". otherwise, " sentence])))

-- | "Sacrifice ~ unless you discard a card. If you discard a card this way, ~
-- intensifies": both branches again, given what an "unless" says.
sparing :: Natural.Natural -> Grammar (Clause.Clause Card.Card Ability) -> Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
sparing place clause_ sentence =
  let literal = ". if you discard a card this way, "
      discarding c = case paid c of
        Just ((payer, cost :| []), _) -> payer == PlayerRef.InSlot Target.youSlot && Syntax.Cost.discards (Cost.Type.components cost)
        _ -> False
      make (c, es) = do
        (bill, _) <- paid c
        let taken = paying (PayBranch.IfPaid Nothing) bill es
        Just [c, taken {Clause.payGate = fmap (\p -> p {PayGate.offeredAt = Just (ClauseIndex.MkClauseIndex place)}) (Clause.payGate taken)}]
      match cs = case cs of
        [a, b] -> Monad.mfilter ((== Just cs) . make) (Just (a, Sentence.effects b))
        _ -> Nothing
   in Grammar.mentioning literal . Grammar.partial make match $
        Grammar.both (Grammar.admitting (const discarding) clause_) (Grammar.before literal sentence)

-- | "[Instructions] unless [a player] [pays]" (CR 118.12a).
unless :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
unless priceable =
  let who =
        Grammar.choice
          [ yours (Grammar.before "you " (Syntax.Cost.options Syntax.Cost.Base)),
            Grammar.both (Grammar.after (Grammar.admitting (const (not . ofToken)) Reference.player) " ") (Syntax.Cost.options Syntax.Cost.Third),
            Grammar.both Reference.severally (Syntax.Cost.options Syntax.Cost.Plural)
          ]
      -- "Each opponent loses 3 life unless that player discards a card": those who
      -- don't pay (CR 118.12a). Read only where no other player was named.
      each =
        let refusers = PlayerRef.EachInSlot (SlotName.MkSlotName (Text.pack "thosePlayers"))
            relations = fmap PlayerRef.Relative [PlayerRelation.Opponent, PlayerRelation.AnyPlayer]
            swapped from to e = case e of
              Effect.LoseLife l | LifeLoss.player l == from -> Just (Effect.LoseLife l {LifeLoss.player = to})
              Effect.PlayerSacrifices p | PlayerSacrifices.players p == from -> Just (Effect.PlayerSacrifices p {PlayerSacrifices.players = to})
              Effect.Discard (Discard.Counted d) | CountedDiscard.player d == from -> Just (Effect.Discard (Discard.Counted d {CountedDiscard.player = to}))
              _ -> Nothing
            make (es, costs) = Maybe.listToMaybe (Maybe.mapMaybe (\r -> fmap (paying PayBranch.IfNotPaid (r, costs)) (traverse (swapped r refusers) es)) relations)
            match c = paid c >>= \((r, costs), es) -> Monad.guard (Foldable.elem r relations) *> fmap (flip (,) costs) (traverse (swapped refusers r) es)
         in Grammar.admitting (\s _ -> Maybe.isNothing (Scope.person s)) $ Grammar.partial make match (Grammar.both (Grammar.ahead "each " priceable) (Grammar.before " unless " (Grammar.choice [Grammar.before "they " (Syntax.Cost.options Syntax.Cost.Plural), Grammar.before "that player " (Syntax.Cost.options Syntax.Cost.Third)])))
      -- "Its controller pays mana equal to its power" (CR 107.4b).
      generic :: NonEmpty (Cost.Type.Cost Keyword.Keyword)
      generic = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1]), Cost.Type.components = mempty} :| []
      amounting :: Grammar (Bill, Maybe Price)
      amounting =
        Grammar.partial
          (\(p, q) -> Just ((p, generic), Just (PerEach q)))
          (\((p, cs), price) -> case price of Just (PerEach q) | cs == generic -> Just (p, q); _ -> Nothing)
          (Grammar.both (Grammar.after Reference.player " pays mana equal to ") Count.amount)
      -- Nobody controls a token that is only created where nobody pays.
      ofToken p = case p of
        PlayerRef.HolderOfBound _ _ slot -> slot == SlotName.MkSlotName (Text.pack "token")
        _ -> False
      -- "Counter target spell unless its controller pays {1}. That player ...".
      payer c s = case fmap PayGate.payer (Clause.payGate c) of
        Just p@(PlayerRef.HolderOfBound {}) | Maybe.isNothing (Scope.person s) -> s {Scope.whom = Just p}
        _ -> s
      -- "Unless you pay its mana cost", which is reckoned from the object.
      unpriced = Cost.Type.MkCost {Cost.Type.mana = Nothing, Cost.Type.components = mempty} :| []
      lifeX = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = [CostComponent.PayLife (CostAmount.Announced Target.xSlot)]} :| []
      sacrificeX f = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = [CostComponent.Sacrifice Sacrifice.MkSacrifice {Sacrifice.count = ObjectCount.Exactly (CostAmount.Announced Target.xSlot), Sacrifice.whichPermanents = f, Sacrifice.differentIn = Set.empty}]} :| []
      -- "That source's controller loses 3 life unless they ...".
      lost =
        flip Reference.noting priceable $ \es s -> case es of
          [Effect.LoseLife l] | p@(PlayerRef.HolderOfBound _ Hop.Itself _) <- LifeLoss.player l -> s {Scope.whom = Just p, Scope.person = Nothing}
          _ -> s
      reckoned (es, slot) =
        let c = paying PayBranch.IfNotPaid (PlayerRef.InSlot Target.youSlot, unpriced) es
         in c {Clause.payGate = fmap (\p -> p {PayGate.basis = Just (CostBasis.MkCostBasis slot (ManaCost.MkManaCost []))}) (Clause.payGate c)}
   in Grammar.mentioning " unless " . Reference.noting payer . announcing $
        Grammar.choice
          [ Grammar.mentioning " sacrifice that many " $
              Grammar.embed
                (\(es, ((p, q), f)) -> pricing (Just (WhereX q)) (paying PayBranch.IfNotPaid (p, sacrificeX f) es))
                (\c -> case (paid c, priceOf c) of (Just ((p, Cost.Type.MkCost {Cost.Type.components = [CostComponent.Sacrifice v]} :| []), es), Just (WhereX q)) -> Just (es, ((p, q), Sacrifice.whichPermanents v)); _ -> Nothing)
                (Grammar.both lost (Grammar.before " unless " (Grammar.both (Grammar.both Reference.severally (Grammar.before "sacrifice " (Number.thatMuch "that many"))) (Grammar.before " " (Grammar.after (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)) " of their choice"))))),
            Grammar.embed
              (\(es, (costs, price)) -> pricing price (paying PayBranch.IfNotPaid costs es))
              (\c -> fmap (\(costs, es) -> (es, (costs, priceOf c))) (paid c))
              (Grammar.both lost (Grammar.before " unless " (Grammar.choice [charging who, amounting]))),
            each,
            -- "Unless its controller pays life equal to its toughness" (CR 119.4).
            Grammar.mentioning " pays life equal to " $
              Grammar.partial
                (\(es, (p, q)) -> Just (pricing (Just (WhereX q)) (paying PayBranch.IfNotPaid (p, lifeX) es)))
                (\c -> case (paid c, priceOf c) of (Just ((p, costs), es), Just (WhereX q)) | costs == lifeX -> Just (es, (p, q)); _ -> Nothing)
                (Grammar.both priceable (Grammar.before " unless " (Grammar.both (Grammar.after Reference.player " pays life equal to ") Count.amount))),
            Grammar.mentioning "unless you pay its mana cost" $
              Grammar.embed
                reckoned
                (\c -> fmap ((,) (Sentence.effects c) . CostBasis.slot) (Clause.payGate c Monad.>>= PayGate.basis))
                (Grammar.both priceable (Grammar.before " unless you pay " (Grammar.after (Reference.pronoun "its") " mana cost")))
          ]

-- | "For each delay counter removed this way, you lose 1 life unless you pay
-- {1}{W}", paid for each of them apart (CR 118.12a), given 'unless'.
apiece :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
apiece g =
  let make (q, c) = Sentence.clause Optionality.Mandatory Nothing [Effect.ForEachNumber ForEachNumber.MkForEachNumber {ForEachNumber.upTo = q, ForEachNumber.slot = SlotName.MkSlotName (Text.pack "number"), ForEachNumber.body = Clause.effects c, ForEachNumber.payGate = Clause.payGate c, ForEachNumber.individually = False}]
      match c = case Sentence.effects c of
        [Effect.ForEachNumber f] | Maybe.isJust (ForEachNumber.payGate f) -> Just (ForEachNumber.upTo f, (Sentence.clause Optionality.Mandatory Nothing (Foldable.toList (ForEachNumber.body f))) {Clause.payGate = ForEachNumber.payGate f})
        _ -> Nothing
   in Grammar.mentioning " unless " (Grammar.embed make match (Grammar.both (Grammar.before "for each " (Grammar.after (Count.counting Oracle.Filter.Singular) ", ")) g))

-- | "That player may choose any number of tapped blue creatures they control and pay
-- {4} for each creature chosen this way. If the player does, untap those creatures":
-- all of them paid for or none (CR 118.12).
ransomed :: Grammar [Clause.Clause Card.Card Ability]
ransomed =
  let slot = SlotName.MkSlotName (Text.pack "chosen")
      held = Filter.HeldByBound Holder.Controller
      make ((who, f), cost) =
        let picks = (Picking.pick (HowMany.UpTo Nothing) (Noun.conjunction (Noun.conjuncts f <> [held who]))) {ChosenPermanents.chooser = PlayerRef.InSlot who}
            count = Quantity.BoundCount slot
            c = paying (PayBranch.IfPaid Nothing) (PlayerRef.InSlot who, cost :| []) [Effect.Untap (Untap.plain (ObjectRef.InSlot slot))]
         in [ Sentence.clause Optionality.Mandatory Nothing [Effect.ChoosePermanents ChoosePermanents.MkChoosePermanents {ChoosePermanents.permanents = picks, ChoosePermanents.slot = slot, ChoosePermanents.pileChooser = Nothing, ChoosePermanents.rest = Nothing, ChoosePermanents.linked = False, ChoosePermanents.act = Nothing, ChoosePermanents.secret = False}],
              c {Clause.condition = Just (Comparing.least 1 count), Clause.payGate = fmap (\p -> p {PayGate.obligation = PayObligation.Mandatory, PayGate.perEach = Just count}) (Clause.payGate c)}
            ]
      match cs = case cs of
        [a, b]
          | [Effect.ChoosePermanents p] <- Sentence.effects a,
            Just ((PlayerRef.InSlot who, cost :| []), _) <- paid b ->
              Just ((who, Noun.conjunction (List.delete (held who) (Noun.conjuncts (ChosenPermanents.filter (ChoosePermanents.permanents p))))), cost)
        _ -> Nothing
      creatures = Grammar.admitting (const (Foldable.elem (Filter.HasCardType CardType.Creature) . Noun.conjuncts)) (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural))
      priced :: Grammar (Cost.Type.Cost Keyword.Keyword)
      priced = Grammar.embed (\m -> Cost.Type.MkCost {Cost.Type.mana = Just m, Cost.Type.components = mempty}) Cost.Type.mana Syntax.Cost.mana
   in Grammar.mentioning " chosen this way. if the player does, " . Reference.forgetting . Grammar.embed make match $
        Grammar.both
          (Grammar.both (Grammar.after Reference.thatPlayer " may choose any number of ") (Grammar.after creatures " they control and pay "))
          (Grammar.after priced " for each creature chosen this way. if the player does, untap those creatures")

-- | "If you discard a creature card this way, return it from your graveyard to the
-- battlefield unless any player pays 5 life", offered only where there is one.
redeemed :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
redeemed sentence =
  let offer = " unless any player "
      priced :: Grammar (NonEmpty (Cost.Type.Cost Keyword.Keyword))
      priced = Syntax.Cost.options Syntax.Cost.Third
      -- What it is done to, asked of as it was discarded.
      there es = case es of
        [Effect.MoveToZone m]
          | ObjectRef.EachCardFromAmong c <- MoveToZone.ref m,
            f <- Noun.conjunction (List.delete (Filter.IsInZone Zone.Graveyard) (Noun.conjuncts (EachCardFromAmong.filter c))) ->
              Just (Comparing.least 1 (Quantity.Count Count.Type.MkCount {Count.Type.scope = Scope.Type.OverBound BoundReading.AsBound (EachCardFromAmong.slot c), Count.Type.filter = f, Count.Type.aggregation = Aggregation.Members}))
        _ -> Nothing
      make es costs = fmap (\c -> (paying PayBranch.IfNonePaid (anyone, costs) es) {Clause.condition = Just c}) (there es)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting ["if you "],
          Grammar.parse = \s t -> do
            let (front, back) = Text.breakOn (Text.pack offer) t
            Monad.guard (not (Text.null back) && not (Text.isInfixOf (Text.pack ". ") front))
            (es, after, rest) <- Grammar.parse sentence s front
            Monad.guard (Text.null rest)
            (costs, final, end) <- Grammar.parse priced after (Text.drop (Foldable.length offer) back)
            c <- foldMap pure (make es costs)
            pure (c, final, end),
          Grammar.render = \s c -> do
            ((_, costs), es) <- foldMap pure (paid c)
            Monad.guard (make es costs == Just c)
            (t1, after) <- Grammar.render sentence s es
            (t2, final) <- Grammar.render priced after costs
            pure (t1 <> Text.pack offer <> t2, final)
        }

-- | "Defending player may pay {4}. If that player doesn't, ...", or "if they do".
answered :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
answered sentences =
  let -- "They" are then who was asked.
      payer = Reference.noting (\p s -> case p of PlayerRef.InSlot slot -> s {Scope.person = Just slot}; _ -> s {Scope.whom = Just p, Scope.person = Nothing}) (Grammar.choice [Reference.player, Scope.rarely (Grammar.embed PlayerRef.InSlot (\p -> case p of PlayerRef.InSlot slot -> Just slot; _ -> Nothing) (Reference.they "they"))])
      offer = Grammar.both (Grammar.after payer " may ") (Syntax.Cost.options Syntax.Cost.Base)
      eitherWay branch words_ = Grammar.embed (uncurry (paying branch)) paid (Grammar.both offer (Grammar.choice (fmap (\w -> Grammar.before (". if " <> w <> ", ") sentences) words_)))
   in announcing (Grammar.choice [eitherWay PayBranch.IfNotPaid ["that player doesn't", "they don't", "the player doesn't"], eitherWay (PayBranch.IfPaid Nothing) ["that player does", "they do", "the player does"]])

-- | "Counter target spell unless its controller pays {2}. If they do, surveil 2",
-- the payment offered once, by the clause at the place given.
conceded :: Natural.Natural -> Grammar (Clause.Clause Card.Card Ability) -> Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
conceded place gate_ sentence =
  let make (c, es) = fmap (\(bill, _) -> [c, again (paying (PayBranch.IfPaid Nothing) bill es)]) (paid c)
      again c = c {Clause.payGate = fmap (\p -> p {PayGate.offeredAt = Just (ClauseIndex.MkClauseIndex place)}) (Clause.payGate c)}
      match cs = case cs of
        [a, b] -> Just (a, Sentence.effects b)
        _ -> Nothing
   in Grammar.whereSaid [". if they do, ", " player does, "] $
        Grammar.partial make (\cs -> match cs >>= \x -> Monad.guard (make x == Just cs) *> Just x) (Grammar.both gate_ (Grammar.choice (fmap (\w -> Grammar.before (". if " <> w <> ", ") sentence) ["they do", "that player does", "the player does"])))

anyone :: PlayerRef.PlayerRef
anyone = PlayerRef.Relative PlayerRelation.AnyPlayer

-- | "Unless any player pays {2}": while none has.
unpaid :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
unpaid sentence =
  announcing $
    Grammar.embed
      (\(es, cs) -> paying PayBranch.IfNonePaid (anyone, cs) es)
      (fmap (\((_, cs), es) -> (es, cs)) . paid)
      (Grammar.both sentence (Grammar.before " unless any player " (Syntax.Cost.options Syntax.Cost.Third)))

-- | "Any player may sacrifice a creature. If a player does, counter ~", or any
-- opponent, "if they do", which is for each who does. "If a player does" is once
-- however many do, so of opponents it is not read.
invited :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
invited sentences =
  let extended who opened followed =
        Grammar.embed
          (\(cs, es) -> paying (PayBranch.IfPaid Nothing) (who, cs) es)
          (paid Monad.>=> \((payer, cs), es) -> Monad.guard (payer == who) *> Just (cs, es))
          (Grammar.both (Grammar.before opened (Syntax.Cost.options Syntax.Cost.Plural)) (Grammar.before followed sentences))
   in announcing $
        Grammar.choice
          [ extended anyone "any player may " ". if a player does, ",
            Scope.rarely (extended (PlayerRef.Relative PlayerRelation.Opponent) "any opponent may " ". if they do, ")
          ]

-- | A bill, and what it is multiplied by or its X is: "{1} for each card in your
-- hand", "{X}, where X is ~'s power".
charging :: Grammar Bill -> Grammar (Bill, Maybe Price)
charging g =
  Grammar.choice
    [ Grammar.partial (\c -> Just (c, Nothing)) (\(c, p) -> Monad.guard (Maybe.isNothing p) *> Just c) g,
      Grammar.partial (\(c, q) -> Monad.guard (not (unfixed c)) *> Just (c, Just (PerEach q))) (\(c, p) -> case p of Just (PerEach q) -> Just (c, q); _ -> Nothing) (Grammar.both g (Grammar.before " for each " (Count.counting Oracle.Filter.Singular))),
      -- "{2} plus an additional {2} for each card named ~ in each graveyard".
      Grammar.partial
        (\((c, m), q) -> priceIn c >>= \base -> fmap (\k -> (billed c m, Just (PerEach (more k q)))) (goes m base))
        (\(c, p) -> case p of Just (PerEach (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal k) q)))) -> priceIn c >>= \m -> fmap (\base -> ((billed c base, m), q)) (multiple k m); _ -> Nothing)
        (Grammar.both (Grammar.both g (Grammar.before " plus an additional " Syntax.Cost.mana)) (Grammar.before " for each " (Count.counting Oracle.Filter.Singular))),
      Grammar.partial (\(c, q) -> Monad.guard (unfixed c) *> Just (c, Just (WhereX q))) (\(c, p) -> case p of Just (WhereX q) -> Just (c, q); _ -> Nothing) (Grammar.both g (Grammar.before ", where X is " Count.amount))
    ]

more :: Integer -> Quantity.Quantity -> Quantity.Quantity
more k q = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Literal k) q))

-- | The mana of a bill of nothing else, and that bill for other mana.
priceIn :: Bill -> Maybe ManaCost.ManaCost
priceIn (_, costs) = case NonEmpty.toList costs of
  [c] | Foldable.null (Cost.Type.components c) -> Cost.Type.mana c
  _ -> Nothing

billed :: Bill -> ManaCost.ManaCost -> Bill
billed (who, _) m = (who, Cost.Type.MkCost {Cost.Type.mana = Just m, Cost.Type.components = []} :| [])

-- | How many times one goes into another, and one so many times over.
goes :: ManaCost.ManaCost -> ManaCost.ManaCost -> Maybe Integer
goes one base = case (ManaCost.unwrap one, ManaCost.unwrap base) of
  ([ManaSymbol.Generic a], [ManaSymbol.Generic b]) | a > 0, mod b a == 0, b > 0 -> Just (toInteger (div b a))
  _ -> Monad.guard (one == base) *> Just 1

multiple :: Integer -> ManaCost.ManaCost -> Maybe ManaCost.ManaCost
multiple k one = case ManaCost.unwrap one of
  [ManaSymbol.Generic a] | k > 0 -> Just (ManaCost.MkManaCost [ManaSymbol.Generic (a * Integer.toNaturalSaturating k)])
  _ -> Monad.guard (k == 1) *> Just one

-- | Whether a bill has an X.
unfixed :: Bill -> Bool
unfixed (p, cs) = Maybe.isJust (PayGate.x (gate p PayBranch.IfNotPaid cs))

-- | A clause whose payment comes to the price given.
pricing :: Maybe Price -> Clause.Clause Card.Card Ability -> Clause.Clause Card.Card Ability
pricing price c = case price of
  Nothing -> c
  Just (PerEach q) -> c {Clause.payGate = fmap (\p -> p {PayGate.perEach = Just (Count.owned q)}) (Clause.payGate c)}
  Just (WhereX q) -> c {Clause.payGate = fmap (\p -> p {PayGate.x = Just (GateX.Defined (Count.sourced q))}) (Clause.payGate c)}

-- | The price 'pricing' gave.
priceOf :: Clause.Clause Card.Card Ability -> Maybe Price
priceOf c = do
  p <- Clause.payGate c
  case (PayGate.perEach p, PayGate.x p) of
    (Just q, _) -> Just (PerEach (Count.unsourced q))
    (_, Just (GateX.Defined q)) -> Just (WhereX (Count.unsourced q))
    _ -> Nothing

-- | Clauses of which the last alone has a price: "put a +1/+1 counter on ~, then
-- sacrifice ~ unless you pay {1}", where the price is not on what was done
-- first.
priceLast :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability) -> Grammar [Clause.Clause Card.Card Ability]
priceLast first priced = Grammar.mentioning " unless " (Grammar.partial Just (Monad.mfilter (\cs -> fmap (Maybe.isJust . Clause.payGate) cs == [False, True]) . Just) (Sentence.two first (Grammar.before ", then " priced)))

-- | Whether a cost has an X.
varying :: Cost.Type.Cost Keyword.Keyword -> Bool
varying c = Foldable.elem ManaSymbol.Variable (foldMap ManaCost.unwrap (Cost.Type.mana c)) || Syntax.Cost.announcing (Cost.Type.components c)

-- | What a cost paid as an ability resolves has named after it: the one creature
-- sacrificed is "that creature", and nothing else is.
spending :: NonEmpty (Cost.Type.Cost Keyword.Keyword) -> Scope.Scope -> Scope.Scope
spending costs before =
  let s = if Foldable.any varying costs then before {Scope.known = max Scope.Paid (Scope.known before)} else before
   in case costs of
        cost :| []
          | nouns@(_ : _) <- Syntax.Cost.victims (Cost.Type.components cost) ->
              let sacrificed = s {Scope.victim = nouns}
               in if Foldable.elem (Text.pack "creature") nouns
                    then sacrificed {Scope.antecedent = filter (== Target.selfSlot) (Scope.antecedent s), Scope.befallen = [Target.sacrificedSlot], Scope.called = [], Scope.gathered = Nothing, Scope.plural = False, Scope.joint = []}
                    else sacrificed
          -- "It" is what was beheld (CR 701.4a), unless another object was named before
          -- it: "that land".
          | [CostComponent.Behold b] <- Foldable.toList (Cost.Type.components cost),
            Behold.count b == 1 && Foldable.all (\slot -> Foldable.elem slot [Target.selfSlot, Target.becameSlot]) (Scope.antecedent s) ->
              s {Scope.antecedent = [SlotName.MkSlotName (Text.pack "thatBeheldObject")], Scope.called = [], Scope.gathered = Nothing, Scope.plural = False, Scope.joint = []}
          | Syntax.Cost.banishes (Cost.Type.components cost) -> s {Scope.banishing = True}
          | Syntax.Cost.discards (Cost.Type.components cost) -> s {Scope.discarding = True}
        _ -> s
