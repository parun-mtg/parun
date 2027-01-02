{-# LANGUAGE Safe #-}

-- Clauses that hang on a condition, or on what came of a clause before.
module Parun.Oracle.Syntax.Conditional where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Chance as Chance
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Dealing as Dealing
import qualified Parun.Oracle.Syntax.Doing as Doing
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Hand as Hand
import qualified Parun.Oracle.Syntax.Melding as Melding
import qualified Parun.Oracle.Syntax.Move as Move
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Prompting as Prompting
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Syntax.Voting as Voting
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AttackingPlayers as AttackingPlayers
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Create as Create
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.RepeatIf as RepeatIf
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpecializeInto as SpecializeInto
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Zone as Zone

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | What an "if" may ask as this resolves.
asked :: Grammar Condition.Type.Condition
asked =
  naming . Grammar.choice $
    [ Pile.condition,
      Doing.happened,
      Voting.prevailing,
      Condition.ofNamed,
      Reference.sourceAlone Condition.resolving
    ]

-- | An "if" of the spell names it, so that "it" after is the spell, and one of
-- counters those.
naming :: Grammar Condition.Type.Condition -> Grammar Condition.Type.Condition
naming =
  let counters c = case c of
        Condition.Type.Compares (Compares.MkCompares q _ _) -> case q of
          Quantity.ObjectCounters kind -> Just (Target.selfSlot, kind)
          Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.ObjectCounters kind)) -> Just (slot, kind)
          Quantity.Count n | Scope.Type.OverBound _ slot <- Count.Type.scope n, Aggregation.Total (Quantity.ObjectCounters kind) <- Count.Type.aggregation n -> Just (slot, kind)
          _ -> Nothing
        _ -> Nothing
   in Reference.wanting . Comparing.parting . Reference.noting (\c s -> s {Scope.spoken = Scope.spoken s || not (Scope.permanent s) && Condition.ofSpell c, Scope.numbered = counters c})

-- | What an "if" before the clause at the place given may ask. Of a triggered
-- ability's first words it would be its own (CR 603.4), but not after "choose
-- target creature".
general :: Natural.Natural -> Grammar Condition.Type.Condition
general place = Grammar.admitting (\s _ -> place > 0 || not (Scope.responding s) || not (Foldable.null (Scope.targeted s))) (Grammar.choice [Condition.ofNamed, Reference.sourceAlone Condition.resolving])

-- | A clause and the condition said before it.
governed :: Grammar Condition.Type.Condition -> Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
governed what g = Grammar.partial (\(c, x) -> Monad.guard (Maybe.isNothing (Clause.condition x)) *> Just x {Clause.condition = Just c}) (\x -> fmap (\c -> (c, x {Clause.condition = Nothing})) (Clause.condition x)) (Grammar.both what g)

-- | "If it's a land card, you may ...", which governs its own sentence alone.
asking :: Natural.Natural -> Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
asking place =
  let what =
        Grammar.choice
          [ Pile.condition,
            Doing.happened,
            Hand.condition,
            Chance.outcome,
            Voting.prevailing,
            Dealing.harmed,
            Dealing.exceeded,
            Melding.paired,
            general place
          ]
   in governed (Grammar.choice [Grammar.before "if " (Grammar.after (naming what) ", "), Scope.rarely (Grammar.before "on " (Grammar.after (naming Chance.landing) ", "))])

-- | "When you discard a card this way, ...": a reflexive ability (CR 603.12) of
-- what an instruction before did, asked as this resolves whether it did.
prompting :: Grammar (Modal.Modal Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
prompting modal =
  let asking_ what = governed (Grammar.before "when " (Grammar.after what ", ")) (Sentence.mandatory (Grammar.only (Prompting.whenDone "" modal)))
   in Grammar.choice
        [ Grammar.mentioning " this way, " (asking_ (Grammar.choice [Doing.occurring, Dealing.overdealt])),
          -- "When this ability resolves for the third time this turn".
          Grammar.mentioning " this ability resolves " (asking_ Condition.recurring)
        ]

-- | "Whenever that creature deals combat damage this turn, if ~ was kicked, ...",
-- which is as true when the ability is created as it will be when it triggers.
foregone :: Grammar Time.Moment -> Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
foregone moment g =
  let gate = Grammar.partial (Just . Just) id (Grammar.before "if " (Grammar.after (Grammar.admitting (const Condition.declared) (Reference.sourceAlone Condition.resolving)) ", "))
      make e = do
        (when_, c, m) <- Reflexive.deferred e
        Just (Sentence.clause Optionality.Mandatory Nothing [Reflexive.delay when_ Nothing m]) {Clause.condition = c}
      match x = do
        c <- Clause.condition x
        [e] <- Just (Sentence.effects x)
        (when_, Nothing, m) <- Reflexive.deferred e
        Monad.guard (Condition.declared c && x == (Sentence.clause Optionality.Mandatory Nothing [e]) {Clause.condition = Just c})
        Just (Reflexive.delay when_ (Just c) m)
   in Grammar.partial make match (Reference.forgetting (Sentence.contingent moment gate (Sentence.alone g)))

-- | "If X is 1, A. If X is 2, B. If X is 3, C. If X is 4 or more, do all of the
-- above", what the clauses of three such sentences say, or with "D. Then do all of
-- the above" as well, which is done first (CR 608.2c).
tiered :: Bool -> Grammar (Clause.Clause Card.Card Ability) -> Grammar [Clause.Clause Card.Card Ability]
tiered more g =
  let announced = Comparing.compares (Quantity.InSlot Target.xSlot)
      either_ n k = Condition.Type.Any [announced Comparison.Exactly k, announced Comparison.AtLeast n]
      under c x = Monad.guard (Maybe.isNothing (Clause.condition x)) *> Just x {Clause.condition = Just c}
      bare x = x {Clause.condition = Nothing}
      make (tiers, (n, first)) = do
        above <- traverse (\(k, x) -> under (either_ n k) x) tiers
        opening <- traverse (under (announced Comparison.AtLeast n)) first
        Monad.guard (Foldable.length tiers == 3) *> Just (opening <> above)
      match cs = do
        let (first, above) = splitAt (Foldable.length cs - 3) cs
        tiers <- traverse (\x -> do (k, n) <- Clause.condition x >>= split; Just (n, (k, bare x))) above
        n <- fmap fst (Maybe.listToMaybe tiers)
        let whole = (fmap snd tiers, (n, fmap bare first))
        Monad.guard (make whole == Just cs) *> Just whole
      split c = case c of
        Condition.Type.Any [Condition.Type.Compares (Compares.MkCompares _ _ (Quantity.Literal k)), Condition.Type.Compares (Compares.MkCompares _ _ (Quantity.Literal n))] -> Just (k, n)
        _ -> Nothing
      said = Sentence.sealing g
      tier = Grammar.both (Grammar.before "if X is " (Grammar.after Grammar.digits ", ")) said
      above_ = Grammar.word "do all of the above"
      closing
        | more = Grammar.partial (\(x, ()) -> Just [x]) (\xs -> case xs of [x] -> Just (x, ()); _ -> Nothing) (Grammar.both said (Grammar.before ". then " above_))
        | otherwise = Grammar.partial (const (Just [])) (\xs -> Monad.guard (Foldable.null xs) *> Just ()) above_
      last_ = Grammar.both (Grammar.before "if X is " (Grammar.after Grammar.digits " or more, ")) closing
   in Grammar.mentioning "do all of the above" . Grammar.admitting (\s _ -> Scope.announced s) . Grammar.partial make match $
        -- Each a paragraph.
        Grammar.choice (fmap (\joint -> Grammar.both (Grammar.after (Grammar.separated (Grammar.word joint) tier) joint) last_) [".\n", ". "])

-- | A line of a table, governed by its results.
lining :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
lining = governed Chance.row

-- | What a line says in two clauses, each asked for the same results.
liningBoth :: Grammar [Clause.Clause Card.Card Ability] -> Grammar [Clause.Clause Card.Card Ability]
liningBoth g = Grammar.partial (\(c, cs) -> Just (fmap (\x -> x {Clause.condition = Just c}) cs)) (\cs -> case cs of x : rest | Just c <- Clause.condition x, Foldable.all ((== Just c) . Clause.condition) rest -> Just (c, fmap (\y -> y {Clause.condition = Nothing}) cs); _ -> Nothing) (Grammar.both Chance.row g)

-- | "Draw a card if you control an artifact", asked as this resolves.
trailing :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
trailing = conditioned (Grammar.choice [Grammar.before " if " asked, excuse])

-- | "Discard a card unless you control an artifact". Of what is done first and
-- what "then" it says so of the last alone ('excusedLast').
excused :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
excused g =
  let joint = Text.isInfixOf (Text.pack ", then ")
      single = g {Grammar.parse = \s t -> Monad.mfilter (\(_, _, rest) -> not (joint (Text.dropEnd (Text.length rest) t))) (Grammar.parse g s t), Grammar.render = \s c -> filter (not . joint . fst) (Grammar.render g s c)}
   in Grammar.mentioning " unless " (conditioned excuse single)

-- | "Draw a card, then discard a card unless ~'s additional cost was paid", what
-- is done first being the first grammar's.
excusedLast :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability) -> Grammar [Clause.Clause Card.Card Ability]
excusedLast first g =
  Grammar.mentioning " unless " . Grammar.partial Just (Monad.mfilter ((== [False, True]) . fmap (Maybe.isJust . Clause.condition)) . Just) $
    Sentence.two first (Grammar.before ", then " (excused g))

excuse :: Grammar Condition.Type.Condition
excuse = Grammar.before " unless " (Grammar.partial Condition.opposite Condition.opposite asked)

conditioned :: Grammar Condition.Type.Condition -> Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
conditioned joined g = Grammar.partial (\(x, c) -> Monad.guard (Maybe.isNothing (Clause.condition x) && not (permits x)) *> Just x {Clause.condition = Just c}) (\x -> fmap ((,) x {Clause.condition = Nothing}) (Clause.condition x)) (Grammar.both (Grammar.unbroken g) joined)

-- | Whether it ends in leave to play cards, of which an "if" after it is part.
permits :: Clause.Clause Card.Card Ability -> Bool
permits x = case List.unsnoc (Sentence.effects x) of
  Just (_, Effect.GrantPlayFromExile _) -> True
  _ -> False

-- | What is done where a condition fails, the condition, and what is done where
-- it holds.
type Branches a = (a, (Condition.Type.Condition, a))

-- | "A. If c, B instead", in sentences of the grammar given. Targets of its own
-- the second has only where the condition is known as they are chosen (CR
-- 601.2c). What the first would make neither the condition nor the second speaks
-- of.
replaced :: Grammar [Effect] -> Grammar (Branches [Effect])
replaced sentence =
  let other a = Grammar.unbroken (Grammar.choice [sentence, Sentence.defining (Sentence.revised a), Scope.rarely (longer (take 1 a))])
      -- "Create X of those tokens and you gain X life".
      longer a = Grammar.partial (\(es, fs) -> Just (es <> fs)) (\es -> Monad.guard (Foldable.length es > 1) *> Just (splitAt 1 es)) (Grammar.both (Sentence.revised a) (Grammar.before " and " sentence))
      -- A new power and toughness alone leaves the rest of the first as it is
      -- said: "becomes an artifact creature with base power and toughness
      -- 4/3. If c, it has base power and toughness 1/1 instead".
      partly (a, (_, b)) = Foldable.all based b && not (Foldable.all based a)
      based e = case e of
        Effect.ModifyTarget m | Modification.SetBasePowerToughness _ <- ModifyTarget.modification m -> True
        _ -> False
   in Grammar.admitting (const (not . partly)) $
        Grammar.choice
          [ Sentence.against (Reference.stating id (Sentence.sealing sentence)) (\a -> Grammar.before ". if " (Sentence.against (Grammar.after asked ", ") (\c -> (if Condition.declared c then id else targetless) (Grammar.choice [Grammar.after (other a) " instead", Grammar.before "instead " (other a)])))),
            Sentence.against (Reference.stating id (Sentence.sealing sentence)) (\a -> Grammar.before ". " (Grammar.partial (\(b, c) -> Just (c, b)) (\(c, b) -> Just (b, c)) (Grammar.both (targetless (Grammar.after (other a) " instead if ")) asked)))
          ]

-- | Words announcing no target.
targetless :: Grammar a -> Grammar a
targetless g = g {Grammar.parse = \s t -> Attempt.among (filter (\(_, after, _) -> Map.size (Scope.slots after) == Map.size (Scope.slots s))) (Grammar.parse g s t)}

-- | "Counter target spell unless its controller pays {2}. If c, counter that
-- spell unless its controller pays {4} instead", given how what a player may pay
-- for is said (CR 118.12a). What is done instead may have no price.
repriced :: Grammar (Clause.Clause Card.Card Ability) -> Grammar [Effect] -> Grammar (Branches (Clause.Clause Card.Card Ability))
repriced unless sentence =
  let free = Grammar.partial (Just . effected) uneffected sentence
      other = Grammar.unbroken (Grammar.choice [unless, free])
   in Sentence.against (Sentence.sealing unless) . const . targetless $
        Grammar.choice
          [ Grammar.both (Grammar.before ". if " (Grammar.after asked ", ")) (Grammar.choice [Grammar.after other " instead", Grammar.before "instead " other]),
            Grammar.partial (\(b, c) -> Just (c, b)) (\(c, b) -> Just (b, c)) (Grammar.both (Grammar.before ". " (Grammar.after other " instead if ")) asked)
          ]

-- | Instructions as a clause of nothing else.
effected :: [Effect] -> Clause.Clause Card.Card Ability
effected = Sentence.clause Optionality.Mandatory Nothing

uneffected :: Clause.Clause Card.Card Ability -> Maybe [Effect]
uneffected x = let es = Sentence.effects x in Monad.guard (x == effected es) *> Just es

-- | What an "if" before two parts asks, at the place given.
asks :: Natural.Natural -> Grammar Condition.Type.Condition
asks at = naming (Grammar.choice [Pile.condition, Doing.happened, Voting.prevailing, general at])

-- | "If c, B" and "B if c".
supposing :: Natural.Natural -> Grammar [Effect] -> Grammar (Condition.Type.Condition, [Effect])
supposing place sentence =
  Grammar.choice
    [ Sentence.against (Grammar.before "if " (Grammar.after (asks place) ", ")) (const sentence),
      Grammar.partial (\(b, c) -> Just (c, b)) (\(c, b) -> Just (b, c)) (Grammar.both sentence (Grammar.before " if " asked))
    ]

-- | "If c, B. Otherwise, A", whose second part knows nothing of the first having
-- been done. A card put one way or the other is 'parting'.
forked :: Natural.Natural -> Grammar [Effect] -> Grammar (Branches [Effect])
forked place sentence =
  let first = supposing place sentence
      -- "Draw a card if you control a Glimmer. If you don't control a Glimmer, ...",
      -- which asks nothing again that the first part may have changed (CR 608.2c).
      denied =
        Grammar.partial
          (\((c, b), (d, a)) -> Monad.guard (not (Condition.settled c) && Condition.opposes c d) *> Just (a, (c, b)))
          (\(a, (c, b)) -> Monad.guard (not (Condition.settled c)) *> Just ((c, b), (contrary c, a)))
          (Sentence.undone first (Grammar.before ". if " (Grammar.both (Grammar.after (asks (place + 1)) ", ") sentence)))
   in Grammar.admitting (const (\(a, (c, _)) -> not (rehouses a && Maybe.isJust (Pile.opposite c)))) $
        Grammar.choice
          [ Grammar.partial (\((c, b), a) -> Just (a, (c, b))) (\(a, (c, b)) -> Just ((c, b), a)) (Sentence.undone (Reference.stating snd first) (Grammar.before ". otherwise, " sentence)),
            Grammar.mentioning ". if " (Scope.rarely denied)
          ]

-- | Two parts as clauses, the condition worked out ahead of both where told to,
-- for where the first to be done could change it (CR 608.2c).
twice :: Bool -> (Branches (Clause.Clause Card.Card Ability) -> [(Condition.Type.Condition, Clause.Clause Card.Card Ability)]) -> ([(Condition.Type.Condition, Clause.Clause Card.Card Ability)] -> Maybe (Branches (Clause.Clause Card.Card Ability))) -> Grammar (Branches [Effect]) -> Grammar [Clause.Clause Card.Card Ability]
twice bound arrange unarrange =
  let clausal (a, (c, b)) = (effected a, (c, effected b))
      plainly (a, (c, b)) = (,) <$> uneffected a <*> fmap ((,) c) (uneffected b)
   in twiceOf bound arrange unarrange . Grammar.partial (Just . clausal) plainly

-- | 'twice', of any clauses.
twiceOf :: Bool -> (Branches (Clause.Clause Card.Card Ability) -> [(Condition.Type.Condition, Clause.Clause Card.Card Ability)]) -> ([(Condition.Type.Condition, Clause.Clause Card.Card Ability)] -> Maybe (Branches (Clause.Clause Card.Card Ability))) -> Grammar (Branches (Clause.Clause Card.Card Ability)) -> Grammar [Clause.Clause Card.Card Ability]
twiceOf bound arrange unarrange g =
  let under (c, x) = x {Clause.condition = Just c}
      over x = fmap (\c -> (c, x {Clause.condition = Nothing})) (Clause.condition x)
      known = Grammar.partial (Just . fmap under . arrange) (traverse over Monad.>=> unarrange) g
      askedSlot = SlotName.MkSlotName (Text.pack "asked")
      againstSlot = SlotName.MkSlotName (Text.pack "against")
      -- What it is compared with may change with the instructions too.
      bind (a, (c, b)) = case c of
        Condition.Type.Compares (Compares.MkCompares q comparison k) ->
          let still = Condition.fixed k
              probed = Condition.Type.Compares (Compares.MkCompares (Quantity.InSlot askedSlot) comparison (if still then k else Quantity.InSlot againstSlot))
           in Just (Sentence.clause Optionality.Mandatory Nothing (Effect.BindAmount (BindAmount.MkBindAmount q askedSlot) : (Monad.guard (not still) *> [Effect.BindAmount (BindAmount.MkBindAmount k againstSlot)])) : fmap under (arrange (a, (probed, b))))
        -- Each of several, all asked at once.
        Condition.Type.All cs@(_ : _ : _) | Just each <- traverse numbered cs -> do
          let probed = Condition.Type.All (zipWith (\n (_, comparison, k) -> Condition.Type.Compares (Compares.MkCompares (Quantity.InSlot n) comparison k)) askedSlots each)
          Just (Sentence.clause Optionality.Mandatory Nothing (zipWith (\n (q, _, _) -> Effect.BindAmount (BindAmount.MkBindAmount q n)) askedSlots each) : fmap under (arrange (a, (probed, b))))
        _ -> Nothing
      askedSlots = askedSlot : fmap (\n -> SlotName.MkSlotName (Text.pack ("asked" <> show n))) [2 :: Integer ..]
      numbered c = case c of
        Condition.Type.Compares (Compares.MkCompares q comparison k) | Condition.fixed k -> Just (q, comparison, k)
        _ -> Nothing
      unbind cs = case cs of
        x : rest
          | Just bound_ <- traverse (\e -> case e of Effect.BindAmount (BindAmount.MkBindAmount q slot) -> Just (slot, q); _ -> Nothing) (Sentence.effects x),
            Foldable.length bound_ > 1,
            Foldable.and (zipWith (\(slot, _) n -> slot == n) bound_ askedSlots) -> do
              (a, (c, b)) <- traverse over rest >>= unarrange
              probes <- case c of
                Condition.Type.All ds | Foldable.length ds == Foldable.length bound_ -> traverse numbered ds
                _ -> Nothing
              Monad.guard (Foldable.and (zipWith (\(slot, _) (q, _, _) -> q == Quantity.InSlot slot) bound_ probes))
              Just (a, (Condition.Type.All (zipWith (\(_, q) (_, comparison, k) -> Condition.Type.Compares (Compares.MkCompares q comparison k)) bound_ probes), b))
        x : rest
          | Effect.BindAmount (BindAmount.MkBindAmount q slot) : more <- Sentence.effects x,
            slot == askedSlot -> do
              (a, (c, b)) <- traverse over rest >>= unarrange
              case (c, more) of
                (Condition.Type.Compares (Compares.MkCompares (Quantity.InSlot s) comparison k), []) | s == slot, Condition.fixed k -> Just (a, (Condition.Type.Compares (Compares.MkCompares q comparison k), b))
                (Condition.Type.Compares (Compares.MkCompares (Quantity.InSlot s) comparison (Quantity.InSlot t)), [Effect.BindAmount (BindAmount.MkBindAmount k u)]) | s == slot, t == againstSlot, u == againstSlot -> Just (a, (Condition.Type.Compares (Compares.MkCompares q comparison k), b))
                _ -> Nothing
        _ -> Nothing
      -- Mana added changes no answer, and a mana ability's yield is offered with
      -- no slot bound (CR 605.3a).
      steady (a, (c, b)) = Condition.settled c || Foldable.all adds (Sentence.effects a <> Sentence.effects b)
      adds e = case e of
        Effect.AddMana _ -> True
        _ -> False
   in if bound
        then Grammar.partial bind unbind (Grammar.admitting (const (\x@(_, (c, _)) -> not (steady x) && Maybe.isJust (Condition.opposite c))) g)
        else known {Grammar.parse = Grammar.parse (Grammar.partial (Just . fmap under . arrange) (const Nothing) (Grammar.admitting (\scope x -> Scope.lax scope || steady x) (Grammar.admitting (const (Maybe.isJust . Condition.opposite . fst . snd)) g)))}

-- | The condition of the part done where the one given fails.
contrary :: Condition.Type.Condition -> Condition.Type.Condition
contrary c =
  let -- As card data has it, of what is never below zero.
      plain d = case d of
        Condition.Type.Compares (Compares.MkCompares q Comparison.AtMost (Quantity.Literal 0)) | Condition.neverNegative q -> Comparing.compares q Comparison.Exactly 0
        Condition.Type.Any ds -> Condition.Type.Any (fmap plain ds)
        Condition.Type.All ds -> Condition.Type.All (fmap plain ds)
        _ -> d
   in maybe c plain (Condition.opposite c)

-- | Whether the second clause asks the opposite of what the first does, where
-- what the first does may change the answer.
contradicting :: Clause.Clause Card.Card Ability -> Clause.Clause Card.Card Ability -> Bool
contradicting x y = case (Clause.condition x, Clause.condition y) of
  (Just c, Just d) -> not (Condition.settled c) && Condition.opposes c d
  _ -> False

-- | 'replaced' as two clauses, the failing part first, or as three with the
-- condition worked out ahead.
instead :: Bool -> Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
instead bound = Grammar.mentioning "instead" . twice bound failingFirst unfailingFirst . replaced

-- | 'repriced' so.
insteadPriced :: Bool -> Grammar (Clause.Clause Card.Card Ability) -> Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
insteadPriced bound unless = Grammar.mentioning " unless " . Grammar.mentioning "instead" . twiceOf bound failingFirst unfailingFirst . repriced unless

-- | "Put target creature card from a graveyard onto the battlefield. If c, that
-- creature enters with two additional +1/+1 counters on it" (CR 614.1c), as
-- 'instead' has it.
insteadLaden :: Bool -> Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
insteadLaden bound sentence =
  let make (es, (c, ks)) = case es of
        [Effect.MoveToZone m]
          | MoveToZone.zone m == Zone.Battlefield,
            Map.null (EntryRiders.counters (MoveToZone.riders m)) ->
              Just (es, (c, [Effect.MoveToZone m {MoveToZone.riders = (MoveToZone.riders m) {EntryRiders.counters = Map.fromList (fmap (\(n, k) -> (EntryCounter.unconditional k, n)) ks)}}]))
        _ -> Nothing
      match (es, (c, fs)) = case fs of
        [Effect.MoveToZone m] ->
          let parts = (es, (c, fmap (\(k, n) -> (n, EntryCounter.kind k)) (Map.toList (EntryRiders.counters (MoveToZone.riders m)))))
           in Monad.guard (make parts == Just (es, (c, fs))) *> Just parts
        _ -> Nothing
      with = Grammar.after (Grammar.listed "and" Syntax.Cost.further) " on it"
   in Grammar.mentioning ", that creature enters with " . twice bound failingFirst unfailingFirst . Grammar.partial make match $
        Grammar.both sentence (Grammar.both (Grammar.before ". if " (Grammar.after asked ", that creature enters with ")) with)

failingFirst :: Branches a -> [(Condition.Type.Condition, a)]
failingFirst (a, (c, b)) = [(contrary c, a), (c, b)]

unfailingFirst :: [(Condition.Type.Condition, a)] -> Maybe (Branches a)
unfailingFirst xs = case xs of
  [(d, a), (c, b)] | Condition.opposes c d -> Just (a, (c, b))
  _ -> Nothing

-- | 'forked' as two clauses, the failing part last, or as three with the
-- condition worked out ahead.
otherwise_ :: Bool -> Natural.Natural -> Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
otherwise_ bound place = twice bound passingFirst unpassingFirst . forked place

-- | 'otherwise_', whose second part may be left undone: "Otherwise, you may mill
-- a card".
otherwiseOffered :: Bool -> Natural.Natural -> Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability) -> Grammar [Clause.Clause Card.Card Ability]
otherwiseOffered bound place sentence offer =
  Grammar.mentioning ". otherwise, you may " . twiceOf bound passingFirst unpassingFirst . Grammar.admitting (const (\(a, (c, _)) -> not (rehouses (Sentence.effects a) && Maybe.isJust (Pile.opposite c)))) $
    Grammar.partial
      (\((c, b), a) -> Just (a, (c, effected b)))
      (\(a, (c, x)) -> fmap (\b -> ((c, b), a)) (uneffected x))
      (Sentence.undone (Reference.stating snd (supposing place sentence)) (Grammar.before ". otherwise, " offer))

passingFirst :: Branches a -> [(Condition.Type.Condition, a)]
passingFirst (a, (c, b)) = [(c, b), (contrary c, a)]

unpassingFirst :: [(Condition.Type.Condition, a)] -> Maybe (Branches a)
unpassingFirst xs = case xs of
  [(c, b), (d, a)] | Condition.opposes c d -> Just (a, (c, b))
  _ -> Nothing

-- | Whether this puts the card asked of somewhere else. Another instruction is
-- one for a library with no card in it too
-- (docs/decisions/whether-enduring-renewal-draws-when-it-reveals-nothing.md).
rehouses :: [Effect] -> Bool
rehouses = Foldable.all (\e -> case e of Effect.MoveToZone m | ObjectRef.InSlot slot <- MoveToZone.ref m -> Foldable.elem slot [Pile.lookedSlot, Pile.shownSlot, Pile.exiledSlot]; _ -> False)

-- | "If it's a land card, put it onto the battlefield. Otherwise, put it into
-- your hand", which is asked of the card where it was, the clause each way being
-- of the grammar given.
parting :: Grammar (Clause.Clause Card.Card Ability) -> Grammar [Clause.Clause Card.Card Ability]
parting way =
  let under c x = x {Clause.condition = c}
      free x = Maybe.isNothing (Clause.condition x)
      -- Nothing after says "it" of a card that went one way or the other.
      alone slot x = case Sentence.effects x of
        [e] -> x {Clause.effects = Seq.singleton (Pile.becoming slot e)}
        _ -> x
      -- Declining to put a card somewhere leaves it for the other way too, by
      -- a ruling (Fecund Greenshell).
      apart x = if Clause.optionality x == Sentence.may && Foldable.any (rehouses . pure) (Sentence.effects x) && rehouses (filter (not . reveals) (Sentence.effects x)) then Pile.unplaced else Pile.opposite
      reveals e = case e of
        Effect.Reveal _ -> True
        _ -> False
   in Grammar.mentioning ". otherwise, " $
        Grammar.partial
          (\(c, (x, y)) -> Monad.guard (free x && free y && rehouses (Sentence.effects y)) *> fmap (\d -> [under (Just c) (alone Nothing x), under (Just d) (alone Nothing y)]) (apart x c))
          (\cs -> case cs of [x, y] | Just c <- Clause.condition x, Just d <- Clause.condition y, apart x c == Just d, rehouses (Sentence.effects y) -> Just (c, (under Nothing (alone (Just Pile.putSlot) x), under Nothing (alone (Just Pile.putSlot) y))); _ -> Nothing)
          (Grammar.both (Grammar.before "if " (Grammar.after Pile.condition ", ")) (Pile.either_ way ". otherwise, " way))

-- | "Exile target card from a graveyard. If it was a creature card, ...", asked
-- of the card in exile, which is a new object (CR 400.7).
exhumed :: Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
exhumed sentence =
  let from relation = Reference.inSlot (Reference.targetCard relation Oracle.Filter.Singular)
      was f = Comparing.least 1 (Quantity.Count (Count.Type.MkCount (Scope.Type.OverBound BoundReading.AsBound Move.goneSlot) f Aggregation.Members))
   in Grammar.mentioning ". if it was " $
        Grammar.embed
          (\((r, f), es) -> [Sentence.clause Optionality.Mandatory Nothing (Move.departing r), (Sentence.clause Optionality.Mandatory Nothing es) {Clause.condition = Just (was f)}])
          ( \cs -> case cs of
              [a, b] | [Effect.MoveToZone m] <- Sentence.effects a, Just (Condition.Type.Compares (Compares.MkCompares (Quantity.Count n) _ _)) <- Clause.condition b -> Just ((MoveToZone.ref m, Count.Type.filter n), Sentence.effects b)
              _ -> Nothing
          )
          (Grammar.both (Grammar.both (Grammar.before "exile " (Grammar.choice (fmap from [PlayerRelation.You, PlayerRelation.Opponent, PlayerRelation.AnyPlayer]))) (Grammar.before ". if it was " (Grammar.after (Syntax.Cost.single Noun.Card) ", "))) sentence)

-- | "You gain 2 life. Each opponent attacking that player does the same" (CR
-- 508.6), of what is one player's to do.
echoed :: Grammar (Clause.Clause Card.Card Ability) -> Grammar [Clause.Clause Card.Card Ability]
echoed told =
  let -- The same, by whoever that is instead of you.
      by who e = case e of
        Effect.Draw d | Draw.player d == Reference.you -> Just (Effect.Draw d {Draw.player = who})
        Effect.GainLife q | PlayerQuantity.player q == Reference.you -> Just (Effect.GainLife q {PlayerQuantity.player = who})
        Effect.Create c | Create.creator c == Reference.you -> Just (Effect.Create c {Create.creator = who})
        _ -> Nothing
      make (c, slot) = do
        es <- traverse (by (PlayerRef.Attacking (AttackingPlayers.MkAttackingPlayers PlayerRelation.Opponent slot))) (Sentence.effects c)
        Monad.guard (c == Sentence.clause Optionality.Mandatory Nothing (Sentence.effects c))
        Just [c, Sentence.clause Optionality.Mandatory Nothing es]
      attacked e = case e of
        Effect.Draw d -> among (Draw.player d)
        Effect.GainLife q -> among (PlayerQuantity.player q)
        Effect.Create c -> among (Create.creator c)
        _ -> Nothing
      among who = case who of PlayerRef.Attacking a -> Just (AttackingPlayers.attacked a); _ -> Nothing
      match cs = case cs of
        [a, b] -> (,) a <$> Maybe.listToMaybe (Maybe.mapMaybe attacked (Sentence.effects b))
        _ -> Nothing
   in Grammar.partial make (\cs -> Monad.mfilter ((== Just cs) . make) (match cs)) (Grammar.closed (Grammar.both told (Grammar.before ". each opponent attacking " Reference.thatPerson)) " does the same")

-- | "If you do", of the clause at the place given.
following :: Natural.Natural -> Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
following place = taking place . (\g -> Grammar.choice (Grammar.before ". if you do, " g : fmap (\w -> Scope.rarely (Grammar.before (". if " <> w <> ", ") g)) ["they do", "that player does", "the player does"]))

-- | A clause for where the one at the place given was taken.
taking :: Natural.Natural -> Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
taking place = Grammar.embed (Sentence.clause Optionality.Mandatory (Just (IfTaken.AnyTaken (ClauseIndex.MkClauseIndex place :| [])))) (Just . Sentence.effects)

-- | "If you do, you may", of the clause at the place given.
offering :: Natural.Natural -> Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
offering place =
  let taken = Just (IfTaken.AnyTaken (ClauseIndex.MkClauseIndex place :| []))
   in Grammar.partial (\c -> Just c {Clause.ifTaken = taken}) (\c -> Monad.guard (Clause.ifTaken c == taken) *> Just c {Clause.ifTaken = Nothing}) . Grammar.before ". if you do, "

-- | A clause for where the one at the place given was not taken.
refusing :: Natural.Natural -> Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
refusing place = Grammar.embed (Sentence.clause Optionality.Mandatory (Just (IfTaken.NoneTaken (ClauseIndex.MkClauseIndex place :| [])))) (Just . Sentence.effects)

-- | "Sacrifice another creature. If you can't, tap ~", the first at the place
-- given.
failing :: Natural.Natural -> Grammar (Clause.Clause Card.Card Ability) -> Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
failing place told sentence =
  -- Too few of several cards are not exiled at all ('Payment.unable').
  let exiles e = case e of
        Effect.MoveToZone m | ObjectRef.ChosenCardInGraveyard c <- MoveToZone.ref m -> ChosenCardInGraveyard.count c /= HowMany.one
        _ -> False
   in Grammar.mentioning ". if you can't, " . Sentence.two (Grammar.admitting (const (not . Foldable.any exiles . Sentence.effects)) told) $
        Grammar.embed (Sentence.clause Optionality.Mandatory (Just (IfTaken.Couldnt (ClauseIndex.MkClauseIndex place :| [])))) (Just . Sentence.effects) (Grammar.before ". if you can't, " sentence)

-- | "Discard a card. If you do, draw a card" (CR 118.12), of what is done and
-- what follows.
done :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability) -> Grammar [Clause.Clause Card.Card Ability]
done told after =
  -- What is only to be done later has not been done.
  let whole = Sentence.two (Grammar.admitting (const (not . Foldable.any (\e -> Sentence.isLater e || Sentence.enters e) . Sentence.effects)) told) after
   in Grammar.whereSaid [". if you do, ", ". if they do, ", " player does, "] whole {Grammar.render = \s cs -> Monad.guard (Foldable.any (Maybe.isJust . Clause.ifTaken) (drop 1 cs)) *> Grammar.render (Sentence.two told after) s cs}

-- | "It unspecializes. If it unspecializes this way, return it to the
-- battlefield tapped", of a card that has just died, the first at the place given.
reverting :: Natural.Natural -> Grammar [Clause.Clause Card.Card Ability]
reverting place =
  let it = ObjectRef.InSlot Target.becameSlot
      returned = Pile.putting it (Zone.Battlefield, (TapState.Tapped, LibraryPlacement.defaultValue))
   in Grammar.admitting (\s _ -> Foldable.elem Target.becameSlot (Scope.antecedent s)) $
        Grammar.exactly
          "it unspecializes. if it unspecializes this way, return it to the battlefield tapped"
          [ Sentence.clause Optionality.Mandatory Nothing [Effect.Specialize SpecializeInto.MkSpecializeInto {SpecializeInto.ref = it, SpecializeInto.form = Nothing}],
            Sentence.clause Optionality.Mandatory (Just (IfTaken.AnyTaken (ClauseIndex.MkClauseIndex place :| []))) [returned]
          ]

-- | Two clauses read as one, where nothing stops the first, so that there is
-- nothing to ask of it: a card revealed, a quality chosen.
merged :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
merged first second = Reference.laxly (Grammar.partial (\(a, b) -> Just a {Clause.effects = Clause.effects a <> Clause.effects b}) (const Nothing) (Grammar.both first second))

-- | "Any player may have ~ deal 5 damage to them. If no one does, target player
-- draws three cards", the first at the place given (CR 608.2d).
dared :: Natural.Natural -> Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
dared place sentence =
  let anyone = Optionality.Optional (PlayerRef.Relative PlayerRelation.AnyPlayer) MayPass.AllSeatsFirst
      dealt = burning (ObjectRef.InSlot Target.mayersSlot)
      offer =
        Grammar.embed
          (Sentence.clause anyone Nothing . pure . dealt)
          (\c -> case Sentence.effects c of [Effect.DealDamage d] | [Quantity.Literal n] <- fmap DamagePart.quantity (Foldable.toList (DealDamage.parts d)) -> Just n; _ -> Nothing)
          (Grammar.before ("any player may have " <> Reference.self <> " deal ") (Grammar.after Grammar.digits " damage to them"))
   in Grammar.mentioning ". if no one does, " (Sentence.two offer (refusing place (Grammar.before ". if no one does, " sentence)))

-- | "Destroy target land unless its controller has ~ deal 2 damage to them", the
-- offer first, at the place given (CR 608.2d).
averted :: Natural.Natural -> Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
averted place sentence =
  let make (es, (who, n)) = [Sentence.clause (Optionality.Optional who MayPass.AllSeatsFirst) Nothing [burning (ObjectRef.Players PlayersWho.MkPlayersWho {PlayersWho.players = who, PlayersWho.who = Nothing, PlayersWho.whose = Nothing}) n], Sentence.clause Optionality.Mandatory (Just (IfTaken.NoneTaken (ClauseIndex.MkClauseIndex place :| []))) es]
      match cs = case cs of
        [offer, refused]
          | Optionality.Optional who _ <- Clause.optionality offer,
            [Effect.DealDamage d] <- Sentence.effects offer,
            [Quantity.Literal n] <- fmap DamagePart.quantity (Foldable.toList (DealDamage.parts d)) ->
              Just (Sentence.effects refused, (who, n))
        _ -> Nothing
   in Grammar.mentioning (" has " <> Reference.self <> " deal ") . Grammar.embed make match $
        Grammar.both sentence (Grammar.before " unless " (Grammar.both (Grammar.after Reference.player (" has " <> Reference.self <> " deal ")) (Grammar.after Grammar.digits " damage to them")))

-- | 'averted', and what you may do where the damage was taken: "if they do, you may
-- discard a card. If you do, draw a card".
requited :: Natural.Natural -> Grammar [Effect] -> Grammar [Effect] -> Grammar [Clause.Clause Card.Card Ability]
requited place offered sentence =
  let mine = Optionality.Optional Reference.you MayPass.AllSeatsFirst
      accepted = Just (IfTaken.AnyTaken (ClauseIndex.MkClauseIndex place :| []))
      may = Grammar.embed (Sentence.clause mine accepted) (Just . Sentence.effects) (Grammar.before ". if they do, you may " offered)
      then_ = taking (place + 2) (Grammar.before ". if you do, " sentence)
   in Grammar.partial
        (\(a, (b, c)) -> Just (a <> [b, c]))
        (\cs -> case cs of [a, b, c, d] -> Just ([a, b], (c, d)); _ -> Nothing)
        (Grammar.both (averted place sentence) (Grammar.both may then_))

-- | That much damage from the source, to what is named.
burning :: ObjectRef.ObjectRef -> Integer -> Effect
burning ref n = Effect.DealDamage DealDamage.MkDealDamage {DealDamage.dealer = Nothing, DealDamage.dealers = Nothing, DealDamage.excess = Nothing, DealDamage.tally = Nothing, DealDamage.damaged = Nothing, DealDamage.excessTally = Nothing, DealDamage.unpreventable = False, DealDamage.parts = Seq.singleton DamagePart.MkDamagePart {DamagePart.quantity = Quantity.Literal n, DamagePart.ref = ref}, DealDamage.psychic = False}

-- | "Target player mills two cards. If two cards that share a color were milled
-- this way, repeat this process": what is done, again for as long as that is so of
-- it (CR 608.2c).
repeating :: Grammar [Effect] -> Grammar (Clause.Clause Card.Card Ability)
repeating sentence =
  let make (es, c) = [Effect.RepeatIf RepeatIf.MkRepeatIf {RepeatIf.process = Seq.fromList es, RepeatIf.condition = c, RepeatIf.ifHolds = Seq.empty, RepeatIf.across = Set.empty}]
      match cs = case cs of
        [Effect.RepeatIf r] -> let x = (Foldable.toList (RepeatIf.process r), RepeatIf.condition r) in Monad.guard (make x == cs) *> Just x
        _ -> Nothing
   in Grammar.mentioning ", repeat this process" . Grammar.embed (Sentence.clause Optionality.Mandatory Nothing . make) (match . Sentence.effects) $
        Grammar.both sentence (Grammar.choice (fmap (\joint -> Grammar.before joint (Grammar.after asked ", repeat this process")) [". if ", ". then if "]))

-- | "Destroy target creature if it's white. A creature destroyed this way can't be
-- regenerated" (CR 701.19c), said of what a sentence before destroys.
unregenerated :: Grammar [Clause.Clause Card.Card Ability] -> Grammar [Clause.Clause Card.Card Ability]
unregenerated g =
  let final = " destroyed this way can't be regenerated"
      destroying f c = c {Clause.effects = fmap (\e -> case e of Effect.Destroy d -> Effect.Destroy d {Destroy.regenerability = f}; _ -> e) (Clause.effects c)}
      destroyed cs = do
        Effect.Destroy d <- Foldable.concatMap Sentence.effects cs
        [d]
      all_ how cs = not (Foldable.null (destroyed cs)) && Foldable.all ((== how) . Destroy.regenerability) (destroyed cs)
      -- What each was said to be.
      said s cs = do
        let kinds r = case r of
              ObjectRef.InSlot slot -> foldMap (\t -> (Monad.guard (TargetSlot.pool t == Pool.Creatures) *> [Filter.HasCardType CardType.Creature]) <> foldMap Noun.conjuncts (TargetSlot.filter t)) (Map.lookup slot (Scope.slots s))
              ObjectRef.EachMatching f -> Noun.conjuncts f
              _ -> []
        d : ds <- [destroyed cs]
        kind@(Filter.HasCardType t) <- kinds (Destroy.ref d)
        Monad.guard (Foldable.all (Foldable.elem kind . kinds . Destroy.ref) ds)
        fmap Text.pack [article t <> Text.unpack (Oracle.Filter.cardType Oracle.Filter.Singular t) <> final, Text.unpack (Oracle.Filter.cardType Oracle.Filter.Plural t) <> final]
      article t = if Foldable.elem t [CardType.Artifact, CardType.Enchantment, CardType.Instant] then "an " else "a "
   in Grammar.mentioning
        final
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens g,
            Grammar.parse = \s t -> do
              (cs, after, rest) <- Grammar.parse g s t
              Monad.guard (Foldable.any ((== Regenerability.Regenerable) . Destroy.regenerability) (destroyed cs))
              end <- Attempt.strip (Text.pack ". ") rest
              w <- Attempt.each (said after cs)
              left <- Attempt.strip w end
              pure (fmap (destroying Regenerability.CantBeRegenerated) cs, after, left),
            Grammar.render = \s cs -> do
              Monad.guard (all_ Regenerability.CantBeRegenerated cs)
              -- Said of what is destroyed instead, where the first sentence said so of its
              -- own.
              plain <- fmap (destroying Regenerability.Regenerable) cs : (Monad.guard (Foldable.length (destroyed cs) == 2) *> fmap (\n -> zipWith (\k c -> if k == n then destroying Regenerability.Regenerable c else c) [0 :: Int ..] cs) [0 .. Foldable.length cs - 1])
              (t, after) <- Grammar.render g s plain
              w <- said s plain
              pure (t <> Text.pack ". " <> Text.toUpper (Text.take 1 w) <> Text.drop 1 w, after)
          }
