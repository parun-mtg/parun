{-# LANGUAGE Safe #-}

-- | What a player other than you chooses among permanents as an instruction is
-- carried out (CR 608.2d), or what each of several does: "each player chooses a
-- creature they control, then sacrifices the rest".
module Parun.Oracle.Syntax.Selecting where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Move as Move
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Picking as Picking
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Types.Again as Again
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChooseQuality as ChooseQuality
import qualified Parun.Types.Chooser as Chooser
import qualified Parun.Types.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.PickedAct as PickedAct
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Repeat as Repeat
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

type Effect = Picking.Effect

type Grammar = Grammar.Grammar Scope.Scope

-- | Whose choice it is: the player in a slot, or each of several in an order.
data Chooser
  = One SlotName.SlotName
  | Each PlayerRelation.PlayerRelation LoopOrder.LoopOrder
  deriving (Eq, Ord, Show)

-- | How many are chosen, what each is, and the most they may come to together.
type Pick = ((HowMany.HowMany, Noun.Conjunct), Maybe TotalCap.TotalCap)

-- | In turn order from you: "starting with you".
fromYou :: LoopOrder.LoopOrder
fromYou = LoopOrder.StartingWith Reference.you Nothing

-- | In turn order from the opponent after you: "starting with the next opponent
-- in turn order".
fromNext :: LoopOrder.LoopOrder
fromNext = LoopOrder.StartingWith (PlayerRef.Neighbor (Neighbor.MkNeighbor (Just SeatSide.Leftward) PlayerRelation.Opponent) Nothing) Nothing

-- | "Each player chooses ", "target opponent chooses ".
chooser :: Grammar Chooser
chooser =
  let person = Reference.noting (\_ s -> s {Scope.person = Nothing, Scope.whom = Nothing})
   in Grammar.choice
        [ person (Grammar.exactly "each player" (Each PlayerRelation.AnyPlayer LoopOrder.Apnap)),
          person (Grammar.exactly "each opponent" (Each PlayerRelation.Opponent LoopOrder.Apnap)),
          person (Grammar.exactly "starting with you, each player" (Each PlayerRelation.AnyPlayer fromYou)),
          person (Grammar.exactly "starting with the next opponent in turn order, each player" (Each PlayerRelation.AnyPlayer fromNext)),
          -- You are none of them.
          person (Grammar.exactly "starting with the next opponent in turn order, each opponent" (Each PlayerRelation.Opponent fromYou)),
          Grammar.embed One (\c -> case c of One slot -> Just slot; Each _ _ -> Nothing) (Grammar.choice [Reference.targetPlayer, Reference.thatPlayer, Reference.defender])
        ]

-- | " chooses " and what, or of each of several " may choose " one thing or none.
chosen :: Chooser -> Grammar [Pick]
chosen who =
  let one = HowMany.UpTo (Just (Quantity.Literal 1))
      offered = Grammar.partial (\f -> Just [((one, f), Nothing)]) (\ps -> case ps of [((n, f), Nothing)] -> Monad.guard (n == one) *> Just f; _ -> Nothing) (Cost.articled Noun.Permanent)
   in case who of
        One _ -> Grammar.before " chooses " picks
        Each _ _ -> Grammar.choice [Grammar.before " chooses " picks, Grammar.before " may choose " offered]

-- | What is chosen: one description, or one permanent for each of several among
-- the permanents of a description.
picks :: Grammar [Pick]
picks =
  let single = Grammar.partial (Just . pure) (\ps -> case ps of [p] -> Just p; _ -> Nothing) (Grammar.both Picking.numbers Reference.totalled)
      every = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)
      one = Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Singular)
      narrowed base f = ((HowMany.one, Noun.conjunction (Noun.conjuncts f <> filter (\g -> Foldable.notElem g (Noun.conjuncts f)) (Noun.conjuncts base))), Nothing) :: Pick
      -- What they are all chosen among, and what each is besides.
      apart ps =
        let base = common ps
         in do
              Monad.guard (Foldable.length ps > 1)
              Just (base, fmap (\((_, f), _) -> Noun.conjunction (filter (\g -> Foldable.notElem g (Noun.conjuncts base)) (Noun.conjuncts f))) ps)
      made (base, fs) = fmap (narrowed base) fs
      types = Grammar.listed "and" (Grammar.partial Just Just (Cost.articled Noun.Permanent))
      among = Grammar.partial (Just . made) (\ps -> Monad.mfilter ((== ps) . made) (apart ps))
      swapped = Grammar.partial (\(a, b) -> Just (b, a)) (\(a, b) -> Just (b, a))
      -- CR 305.6, CR 110.4.
      lands = fmap Filter.HasSubtype [Subtype.Listed ListedSubtype.Plains, Subtype.Listed ListedSubtype.Island, Subtype.Listed ListedSubtype.Swamp, Subtype.Listed ListedSubtype.Mountain, Subtype.Listed ListedSubtype.Forest]
      permanents = fmap Filter.HasCardType [CardType.Artifact, CardType.Battle, CardType.Creature, CardType.Enchantment, CardType.Land, CardType.Planeswalker]
      of_ fs words_ = Grammar.partial (\base -> Just (base, fs)) (\(base, gs) -> Monad.guard (gs == fs) *> Just base) (Grammar.before "a " (Grammar.after one words_))
      -- "Up to one permanent with mana value 3 or greater from among permanents your
      -- opponents control".
      strewn =
        Grammar.partial
          (\((n, f), base) -> Monad.guard (Foldable.any Noun.isHeld (Noun.conjuncts base)) *> Just [((n, Noun.conjunction (Noun.conjuncts base <> Noun.conjuncts f)), Nothing)])
          (\ps -> case ps of [((n, f), Nothing)] | (base@(_ : _), rest@(_ : _)) <- List.partition Noun.isHeld (Noun.conjuncts f) -> Just ((n, Noun.conjunction rest), Noun.conjunction base); _ -> Nothing)
          (Grammar.both Picking.numbers (Grammar.before " from among " every))
      -- CR 700.8: up to one of each.
      party base = fmap (\t -> ((HowMany.UpTo (Just (Quantity.Literal 1)), Noun.conjunction (Noun.conjuncts base <> [Filter.HasSubtype t])), Nothing)) [Subtype.Listed ListedSubtype.Cleric, Subtype.Listed ListedSubtype.Rogue, Subtype.Listed ListedSubtype.Warrior, Subtype.Listed ListedSubtype.Wizard] :: [Pick]
   in Grammar.choice
        [ Grammar.mentioning "a party from " (Grammar.partial (Just . party) (\ps -> Monad.guard (party (common ps) == ps) *> Just (common ps)) (Grammar.before "a party from among " every)),
          among (swapped (Grammar.both types (Grammar.before " from among the " every))),
          among (Grammar.before "from among the " (Grammar.both (Grammar.after every " ") types)),
          among (of_ lands " of each basic land type"),
          among (of_ permanents " of each permanent type"),
          among (Grammar.partial (\base -> Just (base, lands)) (\(base, gs) -> Monad.guard (gs == lands) *> Just base) (Grammar.before "from the " (Grammar.after every " a land of each basic land type"))),
          single,
          Grammar.mentioning " from among permanents " strewn
        ]

-- | What all of these are of.
common :: [Pick] -> Noun.Conjunct
common ps = case fmap (\((_, f), _) -> Noun.conjuncts f) ps of
  [] -> Filter.And []
  first : more -> Noun.conjunction (Foldable.foldl' List.intersect first more)

-- | The permanents that were none of these, of all the choosers.
others :: Chooser -> SlotName.SlotName -> [SlotName.SlotName] -> [Pick] -> Noun.Conjunct
others who holder slots ps =
  let mine = Filter.HeldByBound Holder.Controller holder
      whose = case who of
        One _ -> [mine]
        Each PlayerRelation.AnyPlayer _ -> []
        Each relation _ -> [Filter.HeldBy Holder.Controller (ControllerRelation.Related relation)]
   in Noun.conjunction (List.delete mine (Noun.conjuncts (common ps)) <> whose <> fmap (Filter.Not . Filter.IsBound) slots)

choice_ :: SlotName.SlotName -> SlotName.SlotName -> Pick -> Effect
choice_ holder slot ((n, f), cap) =
  Effect.ChoosePermanents
    ChoosePermanents.MkChoosePermanents
      { ChoosePermanents.permanents = (Picking.pick n f) {ChosenPermanents.chooser = PlayerRef.InSlot holder, ChosenPermanents.total = cap},
        ChoosePermanents.slot = slot,
        ChoosePermanents.pileChooser = Nothing,
        ChoosePermanents.rest = Nothing,
        ChoosePermanents.linked = False,
        ChoosePermanents.act = Nothing,
        ChoosePermanents.secret = False
      }

unchoice :: SlotName.SlotName -> Effect -> Maybe (SlotName.SlotName, Pick)
unchoice holder e = case e of
  Effect.ChoosePermanents p ->
    let c = ChoosePermanents.permanents p
        found = (ChoosePermanents.slot p, ((ChosenPermanents.count c, ChosenPermanents.filter c), ChosenPermanents.total c))
     in Monad.guard (uncurry (choice_ holder) found == e) *> Just found
  _ -> Nothing

-- | The same for each player of a relation.
looping :: PlayerRelation.PlayerRelation -> SlotName.SlotName -> [Effect] -> Effect
looping = loopingIn LoopOrder.Apnap

-- | 'looping', in the order given.
loopingIn :: LoopOrder.LoopOrder -> PlayerRelation.PlayerRelation -> SlotName.SlotName -> [Effect] -> Effect
loopingIn order relation holder es =
  Effect.ForEach
    ForEach.MkForEach
      { ForEach.ref = ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative relation) Nothing Nothing),
        ForEach.members = LoopMembers.Every,
        ForEach.slot = holder,
        ForEach.body = Seq.fromList es,
        -- One player chooses all of theirs before the next does.
        ForEach.individually = order /= LoopOrder.Apnap && Foldable.length es > 1,
        ForEach.payGate = Nothing,
        ForEach.outcomes = Map.empty,
        ForEach.order = order
      }

-- | What is done with the permanents no one chose.
sacrificed :: Noun.Conjunct -> Effect
sacrificed f = Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect (ObjectRef.EachMatching f) Sacrificer.PermanentController Nothing Nothing)

-- | 'sacrificed', undone.
unsacrificed :: Effect -> Maybe Noun.Conjunct
unsacrificed e = case e of
  Effect.Sacrifice x | ObjectRef.EachMatching f <- SacrificeEffect.ref x -> Monad.guard (sacrificed f == e) *> Just f
  _ -> Nothing

-- | An instruction said of a player, whose verb is then in the third person:
-- "exiles it".
agreeing :: Grammar Effect -> Grammar Effect
agreeing g =
  let -- The player it is said of is the one who sacrifices.
      theirs e = case e of
        Effect.Sacrifice x | SacrificeEffect.sacrificer x == Sacrificer.EffectController -> Effect.Sacrifice x {SacrificeEffect.sacrificer = Sacrificer.PermanentController}
        _ -> e
      yours e = case e of
        Effect.Sacrifice x | SacrificeEffect.sacrificer x == Sacrificer.PermanentController -> Effect.Sacrifice x {SacrificeEffect.sacrificer = Sacrificer.EffectController}
        _ -> e
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.anything,
          Grammar.parse = \s t -> do
            let (verb, rest) = Text.breakOn (Text.pack " ") t
            base <- foldMap pure (Text.stripSuffix (Text.pack "s") verb)
            fmap (\(e, after, end) -> (theirs e, after, end)) (Grammar.parse g s (base <> rest)),
          Grammar.render = \s e -> do
            (t, after) <- Grammar.render g s (yours e)
            Monad.guard (theirs (yours e) == e)
            let (verb, rest) = Text.breakOn (Text.pack " ") t
            [(verb <> Text.pack "s" <> rest, after)]
        }

-- | "Each player chooses a creature they control, then sacrifices the rest",
-- "target opponent chooses a permanent they control and returns it to its owner's
-- hand", given what may be done with what was chosen.
selecting :: Grammar Effect -> Grammar [Effect]
selecting doing =
  let fresh name s = take 1 (filter (\n -> Set.notMember n (Scope.filled s)) (names name))
      names name = fmap (SlotName.MkSlotName . Text.pack) (name : fmap (\n -> name <> show n) [2 :: Integer ..])
      choosing holder s = s {Scope.chooser = Just holder}
      several who ps = case (who, ps) of
        (One _, [((n, _), _)]) -> n /= HowMany.one && n /= HowMany.UpTo (Just (Quantity.Literal 1))
        _ -> True
      named who holder slots ps s =
        let kinds = Noun.conjuncts (common ps)
            nouns = Foldable.concatMap Noun.callings kinds <> [Text.pack "permanent"]
         in (Reference.bearing kinds s)
              { Scope.antecedent = if Foldable.length slots == 1 then slots else [],
                Scope.called = nouns,
                Scope.gathered = Nothing,
                Scope.plural = several who ps,
                Scope.filled = Set.union (Set.fromList (holder : slots)) (Scope.filled s),
                Scope.election = Just Scope.MkElection {Scope.elected = slots, Scope.electing = kinds, Scope.passed = others who holder slots ps, Scope.manifold = several who ps},
                Scope.chooser = case who of One _ -> Just holder; Each _ _ -> Nothing
              }
      -- As each of them does it, to what that player chose.
      within who holder ps s = case who of
        One _ -> s
        Each _ _ -> s {Scope.plural = several (One holder) ps, Scope.chooser = Just holder}
      -- What all of them chose is acted on at once (CR 101.4), but what two of
      -- them chose gets a counter from each.
      apiece who e = case (who, e) of
        (Each _ _, Effect.PutCounters _) -> True
        (Each _ _, _) -> False
        _ -> True
      whole who holder es = case who of
        One _ -> es
        Each relation order -> [loopingIn order relation holder es]
      resting = Grammar.choice [Grammar.word ", then sacrifices the rest", Grammar.word " and sacrifices the rest", Scope.rarely (Grammar.word ", then sacrifices all other creatures they control")]
      -- Of a permanent that can't be sacrificed there would be no choice (CR 608.2d),
      -- so "and sacrifices it" is 'Player.actions's.
      sacrifices e = case e of
        Effect.Sacrifice _ -> True
        _ -> False
      acting = Grammar.before " and " (Grammar.admitting (const (not . sacrifices)) (agreeing doing))
      -- "Each opponent exiles a creature they control", all at once (CR 101.4).
      given = Grammar.before " exiles " (Grammar.partial (Just . pure . flip (,) Nothing) (\ps -> case ps of [(p, Nothing)] -> Just p; _ -> Nothing) Picking.numbers)
      theirs holder ((n, f), cap) =
        let mine = Filter.HeldByBound Holder.Controller holder
            (others_, fs) = List.partition compared (List.delete mine (Noun.conjuncts f))
         in ((n, Noun.conjunction (fs <> [mine] <> others_)), cap)
      compared f = case f of
        Filter.Measures m | Operand.OfEachOtherCandidate _ <- Measures.operand m -> True
        _ -> False
      ours holder ((n, f), cap) = ((n, Noun.conjunction (List.delete (Filter.HeldByBound Holder.Controller holder) (Noun.conjuncts f))), cap)
      exile slot = Move.moving Zone.Exile Nothing LibraryPlacement.defaultValue (ObjectRef.InSlot slot)
      yielded who holder slots ps acts e t1 s1 = do
        Monad.guard (Foldable.null acts && fmap exile slots == [e] && (case who of One _ -> False; Each _ _ -> True))
        form <- [ps, fmap (ours holder) ps]
        fmap (Bifunctor.bimap (t1 <>) (named who holder slots ps)) (Grammar.render (Scope.rarely given) (choosing holder s1) form)
      yielding s t = do
        (who, s1, t1) <- Grammar.parse chooser s t
        Monad.guard (case who of One _ -> False; Each _ _ -> True)
        holder <- Attempt.each (fresh "player" s)
        (ps, s2, t2) <- Grammar.parse given (choosing holder s1) t1
        slot <- Attempt.each (fresh "chosen" s)
        let picks_ = fmap (theirs holder) ps
        pure (whole who holder (fmap (choice_ holder slot) picks_) <> [exile slot], named who holder [slot] picks_ s2, t2)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens chooser,
          Grammar.parse = \s t ->
            yielding s t <> do
              (who, s1, t1) <- Grammar.parse chooser s t
              holder <- Attempt.each (case who of One slot -> [slot]; Each _ _ -> fresh "player" s)
              (ps, s2, t2) <- Grammar.parse (chosen who) (choosing holder s1) t1
              let slots = take (Foldable.length ps) (filter (\n -> Set.notMember n (Scope.filled s)) (names "chosen"))
                  choices = zipWith (choice_ holder) slots ps
                  s3 = named who holder slots ps s2
                  leaving = fmap (\((), after, rest) -> (whole who holder choices <> [sacrificed (others who holder slots ps)], after, rest)) (Grammar.parse resting s3 t2)
                  done = fmap (\(e, after, rest) -> (if apiece who e then whole who holder (choices <> [e]) else whole who holder choices <> [e], after {Scope.plural = Scope.plural s3, Scope.chooser = Scope.chooser s3}, rest)) (Grammar.parse acting (within who holder ps s3) t2)
              leaving <> done <> pure (whole who holder choices, s3, t2),
          Grammar.render = \s es -> do
            (who, holder, inner, more) <- case es of
              Effect.ForEach f : more
                | ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative relation) Nothing Nothing) <- ForEach.ref f,
                  body <- Foldable.toList (ForEach.body f),
                  loopingIn (ForEach.order f) relation (ForEach.slot f) body == Effect.ForEach f ->
                    [(Each relation (ForEach.order f), ForEach.slot f, body, more)]
              Effect.ChoosePermanents p : _
                | PlayerRef.InSlot slot <- ChosenPermanents.chooser (ChoosePermanents.permanents p) ->
                    [(One slot, slot, es, [])]
              _ -> []
            let (choices, acts) = List.span (Maybe.isJust . unchoice holder) inner
                (slots, ps) = unzip (Maybe.mapMaybe (unchoice holder) choices)
            Monad.guard (not (Foldable.null ps))
            (t1, s1) <- Grammar.render chooser s who
            (t2, s2) <- Grammar.render (chosen who) (choosing holder s1) ps
            let s3 = named who holder slots ps s2
            case acts <> more of
              [] -> [(t1 <> t2, s3)]
              [e]
                | e == sacrificed (others who holder slots ps), (case who of One _ -> True; Each _ _ -> Foldable.null acts) -> fmap (\(t3, after) -> (t1 <> t2 <> t3, after)) (Grammar.render resting s3 ())
                | (case who of One _ -> True; Each _ _ -> Foldable.null more == apiece who e) -> yielded who holder slots ps acts e t1 s1 <> fmap (\(t3, after) -> (t1 <> t2 <> t3, after {Scope.plural = Scope.plural s3, Scope.chooser = Scope.chooser s3})) (Grammar.render acting (within who holder ps s3) e)
              _ -> []
        }

-- | "Target opponent chooses an artifact card in their graveyard", "defending
-- player chooses a nonland card in your graveyard", "each opponent chooses a
-- creature card in your graveyard that hasn't been chosen": a card by each, which
-- "that card" or "those cards" are after it (CR 608.2d).
exhuming :: Grammar Effect
exhuming =
  let fresh s = take 1 (filter (\n -> Set.notMember n (Scope.filled s)) (fmap (SlotName.MkSlotName . Text.pack) ("player" : fmap (\n -> "player" <> show n) [2 :: Integer ..])))
      slot = SlotName.MkSlotName (Text.pack "chosen")
      yours = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You)
      -- What those before in the loop chose.
      unchosen = Filter.Not (Filter.IsBound (SlotName.MkSlotName (Text.pack "thoseChosenForOthers")))
      bind holder (f, whose) =
        Effect.BindObjects
          BindObjects.MkBindObjects
            { BindObjects.objects =
                ObjectRef.ChosenCardInGraveyard
                  ChosenCardInGraveyard.MkChosenCardInGraveyard
                    { ChosenCardInGraveyard.chooser = Chooser.BoundInSlot holder,
                      ChosenCardInGraveyard.players = whose,
                      ChosenCardInGraveyard.filter = f,
                      ChosenCardInGraveyard.count = HowMany.one,
                      ChosenCardInGraveyard.total = Nothing,
                      ChosenCardInGraveyard.differentIn = Set.empty
                    },
              BindObjects.slot = slot,
              BindObjects.act = Nothing
            }
      unbind holder e = case e of
        Effect.BindObjects b | ObjectRef.ChosenCardInGraveyard c <- BindObjects.objects b, found <- (ChosenCardInGraveyard.filter c, ChosenCardInGraveyard.players c) -> Monad.guard (bind holder found == e) *> Just found
        _ -> Nothing
      card holder =
        Grammar.choice
          [ Grammar.both (Cost.articled Noun.Card) (Grammar.choice [Grammar.exactly " in their graveyard" (ZoneScope.InSlot holder), Grammar.exactly " in your graveyard" yours]),
            Grammar.partial
              (\f -> Just (Noun.conjunction (Noun.conjuncts f <> [unchosen]), yours))
              (\(f, whose) -> Monad.guard (whose == yours && Foldable.elem unchosen (Noun.conjuncts f)) *> Just (Noun.conjunction (filter (/= unchosen) (Noun.conjuncts f))))
              (Grammar.after (Cost.articled Noun.Card) " in your graveyard that hasn't been chosen")
          ]
      whole who holder e = case who of
        One _ -> e
        Each relation order -> loopingIn order relation holder [e]
      named who (f, whose) s =
        (Reference.bearing (Noun.conjuncts f) s)
          { Scope.antecedent = [slot],
            Scope.called = [Text.pack "card"],
            Scope.gathered = Nothing,
            Scope.plural = case who of One _ -> False; Each _ _ -> True,
            Scope.interred = Just (slot, whose == yours),
            Scope.exiled = Nothing,
            Scope.filled = Set.insert slot (Scope.filled s),
            Scope.unread = Set.insert slot (Scope.unread s)
          }
   in Grammar.mentioning " graveyard" $
        Grammar.MkGrammar
          { Grammar.opens = Grammar.opens chooser,
            Grammar.parse = \s t -> do
              (who, s1, t1) <- Grammar.parse (Grammar.after chooser " chooses ") s t
              holder <- Attempt.each (case who of One person -> [person]; Each _ _ -> fresh s)
              Monad.guard (Set.notMember slot (Scope.filled s))
              (found, s2, t2) <- Grammar.parse (card holder) s1 t1
              pure (whole who holder (bind holder found), named who found s2, t2),
            Grammar.render = \s e -> do
              (who, holder, inner) <- case e of
                Effect.ForEach f
                  | ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative relation) Nothing Nothing) <- ForEach.ref f,
                    [inner] <- Foldable.toList (ForEach.body f),
                    whole (Each relation (ForEach.order f)) (ForEach.slot f) inner == e ->
                      [(Each relation (ForEach.order f), ForEach.slot f, inner)]
                Effect.BindObjects b | ObjectRef.ChosenCardInGraveyard c <- BindObjects.objects b, Chooser.BoundInSlot person <- ChosenCardInGraveyard.chooser c -> [(One person, person, e)]
                _ -> []
              found <- foldMap pure (unbind holder inner)
              (t1, s1) <- Grammar.render (Grammar.after chooser " chooses ") s who
              (t2, s2) <- Grammar.render (card holder) s1 found
              pure (t1 <> t2, named who found s2)
          }

-- | "Target opponent chooses self or others", "each opponent chooses money,
-- friends, or secrets": words, which "if that player chooses self" and "for each
-- player who chose money" then ask about.
wording :: Grammar Effect
wording =
  let listed_ = fmap ((\ws -> (Prose.listing "or" (NonEmpty.toList ws), ws)) . fmap Text.pack) ["self" :| ["others"], "fame" :| ["fortune"], "money" :| ["friends", "secrets"]]
      make (who, ws) = Effect.ChooseQuality ChooseQuality.MkChooseQuality {ChooseQuality.quality = ChosenQuality.Word ws, ChooseQuality.linked = False, ChooseQuality.secret = False, ChooseQuality.chooser = who, ChooseQuality.among = Nothing}
      match e = case e of
        Effect.ChooseQuality q | ChosenQuality.Word ws <- ChooseQuality.quality q -> Monad.mfilter ((== e) . make) (Just (ChooseQuality.chooser q, ws))
        _ -> Nothing
      who_ =
        Grammar.choice
          [ Grammar.embed (QualityChooser.Player . PlayerRef.InSlot) (\q -> case q of QualityChooser.Player (PlayerRef.InSlot slot) -> Just slot; _ -> Nothing) Reference.targetPlayer,
            Grammar.exactly "each opponent" (QualityChooser.EachPlayer (PlayerRef.Relative PlayerRelation.Opponent) ChoiceDistinct.MayRepeat)
          ]
      heard (_, ws) s = s {Scope.choices = Set.insert (Scope.Word (NonEmpty.toList ws)) (Scope.choices s)}
   in Grammar.embed make match (Reference.noting heard (Grammar.both (Grammar.after who_ " chooses ") (Grammar.spelled listed_)))

-- | "For each player who chose money, you and that player each create a Treasure
-- token", of the opponents who chose that word.
worded :: Grammar [Effect] -> Grammar Effect
worded doing =
  let holder = SlotName.MkSlotName (Text.pack "that")
      whose n = Condition.Compares (Compares.MkCompares (Quantity.ChosenNumber ChoiceOrdinal.Latest (Just PlayerRef.Candidate)) Comparison.Exactly (Quantity.Literal n))
      -- A card drawn is seen before the next is (CR 121.2).
      draws e = case e of
        Effect.Draw _ -> True
        _ -> False
      make (n, es) =
        Effect.ForEach
          ForEach.MkForEach
            { ForEach.ref = ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.Opponent) Nothing (Just (whose n))),
              ForEach.members = LoopMembers.Every,
              ForEach.slot = holder,
              ForEach.body = Seq.fromList es,
              ForEach.individually = Foldable.any draws es,
              ForEach.payGate = Nothing,
              ForEach.outcomes = Map.empty,
              ForEach.order = LoopOrder.Apnap
            }
      match e = case e of
        Effect.ForEach f
          | ObjectRef.Players p <- ForEach.ref f,
            Just (Condition.Compares c) <- PlayersWho.whose p,
            Quantity.Literal n <- Compares.threshold c ->
              Monad.mfilter ((== e) . make) (Just (n, Foldable.toList (ForEach.body f)))
        _ -> Nothing
      chosen_ s = do
        Scope.Word ws <- Set.toList (Scope.choices s)
        zip [1 ..] ws
      word_ s = Grammar.choice (fmap (\(n, w) -> Grammar.exactly (Text.unpack w) (n :: Integer)) (chosen_ s))
      number = Grammar.MkGrammar {Grammar.opens = Grammar.anything, Grammar.parse = \s t -> Grammar.parse (word_ s) s t, Grammar.render = \s n -> Grammar.render (word_ s) s n}
      said = Grammar.both (Grammar.before "for each player who chose " (Reference.noting (\_ s -> s {Scope.person = Just holder, Scope.whom = Nothing}) number)) (Grammar.before ", " doing)
      left s after = after {Scope.person = Scope.person s, Scope.whom = Scope.whom s}
   in Grammar.embed make match said {Grammar.parse = \s t -> fmap (\(a, after, rest) -> (a, left s after, rest)) (Grammar.parse said s t), Grammar.render = \s a -> fmap (fmap (left s)) (Grammar.render said s a)}

-- | "Their controller chooses and sacrifices one of them", of two targets one
-- player controls (CR 608.2d).
pared :: Grammar [Effect]
pared =
  let slot = SlotName.MkSlotName (Text.pack "chosen")
      make (a, b) =
        [ Effect.ChoosePermanents
            ChoosePermanents.MkChoosePermanents
              { ChoosePermanents.permanents = (Picking.pick HowMany.one (Filter.And [Filter.HasCardType CardType.Creature, Filter.Or [Filter.IsBound a, Filter.IsBound b]])) {ChosenPermanents.chooser = PlayerRef.HoldersOfBound Holder.Controller Hop.Itself (a :| [b])},
                ChoosePermanents.slot = slot,
                ChoosePermanents.pileChooser = Nothing,
                ChoosePermanents.rest = Nothing,
                ChoosePermanents.linked = False,
                ChoosePermanents.act = Just (PickedAct.Caused CausedAct.Sacrifice),
                ChoosePermanents.secret = False
              },
          Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect (ObjectRef.InSlot slot) Sacrificer.PermanentController Nothing Nothing)
        ]
      words_ = ["their controller chooses and sacrifices one of them", "that player chooses and sacrifices one of those creatures", "that player sacrifices one of them of their choice"]
      named s = Grammar.choice (foldMap (\pair -> fmap (\w -> Grammar.exactly w (make pair)) words_) (Scope.fellows s))
   in Reference.noting (\_ s -> s {Scope.filled = Set.insert slot (Scope.filled s)}) Grammar.MkGrammar {Grammar.opens = Grammar.anyOf (fmap Grammar.verbatim words_), Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s es -> Grammar.render (named s) s es}

-- | "Target opponent chooses a card in your graveyard. You may pay {G}. If you do,
-- repeat this process except that opponent can't choose a card already chosen for
-- ~. Then put the last chosen card into your hand."
repeated :: Grammar [Effect]
repeated =
  let named = SlotName.MkSlotName . Text.pack
      bind ref slot = Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = ref, BindObjects.slot = named slot, BindObjects.act = Nothing}
      held = ObjectRef.InSlot . named
      pick who =
        ObjectRef.ChosenCardInGraveyard
          ChosenCardInGraveyard.MkChosenCardInGraveyard
            { ChosenCardInGraveyard.chooser = Chooser.BoundInSlot who,
              ChosenCardInGraveyard.players = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You),
              ChosenCardInGraveyard.filter = Filter.Not (Filter.IsBound (named "chosen")),
              ChosenCardInGraveyard.count = HowMany.one,
              ChosenCardInGraveyard.total = Nothing,
              ChosenCardInGraveyard.differentIn = Set.empty
            }
      paying cost =
        PayGate.MkPayGate
          { PayGate.payer = Reference.you,
            PayGate.grouping = PayerGrouping.Severally,
            PayGate.cost = CostChoice.MkCostChoice (cost :| []),
            PayGate.basis = Nothing,
            PayGate.branch = PayBranch.IfPaid Nothing,
            PayGate.obligation = PayObligation.Optional,
            PayGate.perEach = Nothing,
            PayGate.x = Nothing,
            PayGate.offeredAt = Nothing,
            PayGate.marks = Map.empty
          }
      make (who, cost) =
        [ Effect.Repeat
            Repeat.MkRepeat
              { Repeat.again = Again.AskPlayer Reference.you,
                Repeat.body = Seq.singleton (bind (pick who) "pick"),
                Repeat.ifDone = Seq.empty,
                Repeat.gate = Nothing,
                Repeat.otherChooser = Nothing,
                Repeat.ifAgain = Seq.fromList [bind (ObjectRef.AllOf (held "chosen" :| [held "pick"])) "chosen", bind (held "pick") "last"],
                Repeat.payGate = Just (paying cost),
                Repeat.across = Set.empty
              },
          bind (held "pick") "last",
          Move.moving Zone.Hand Nothing LibraryPlacement.defaultValue (held "last")
        ]
      match es = case es of
        Effect.Repeat r : _
          | [Effect.BindObjects b] <- Foldable.toList (Repeat.body r),
            ObjectRef.ChosenCardInGraveyard c <- BindObjects.objects b,
            Chooser.BoundInSlot who <- ChosenCardInGraveyard.chooser c,
            Just (cost :| []) <- fmap (CostChoice.unwrap . PayGate.cost) (Repeat.payGate r) ->
              Monad.mfilter ((== es) . make) (Just (who, cost))
        _ -> Nothing
   in Grammar.mentioning " repeat this process except that opponent can't choose a card already chosen for " . Grammar.partial (Just . make) match $
        Grammar.both
          (Grammar.after Reference.targetPlayer " chooses a card in your graveyard. you may pay ")
          (Grammar.after Cost.cost (". if you do, repeat this process except that opponent can't choose a card already chosen for " <> Reference.self <> ". then put the last chosen card into your hand"))

-- | "Each player chooses a number of lands they control equal to the number of
-- lands controlled by the player who controls the fewest, then sacrifices the
-- rest. Players discard cards and sacrifice creatures the same way."
evening :: Grammar [Effect]
evening =
  let holder = SlotName.MkSlotName (Text.pack "player")
      anyone = PlayerRef.Relative PlayerRelation.AnyPlayer
      -- The fewest is the greatest of the negatives.
      fewest n = Quantity.Count (Count.Type.MkCount (Scope.Type.OverPlayers anyone) (Filter.And []) (Aggregation.Greatest (Quantity.Arithmetic (Arithmetic.Negate (Quantity.Count n)))))
      members zone = Count.members zone anyone
      kept name f =
        let slot = SlotName.MkSlotName (Text.pack name)
            n = HowMany.Exactly (Quantity.Arithmetic (Arithmetic.Negate (fewest (members Zone.Battlefield (Noun.conjunction (f <> [Filter.HeldByRecipient Holder.Controller]))))))
         in [ looping PlayerRelation.AnyPlayer holder [choice_ holder slot ((n, Noun.conjunction (f <> [Filter.HeldByBound Holder.Controller holder])), Nothing)],
              sacrificed (Noun.conjunction (f <> [Filter.Not (Filter.IsBound slot)]))
            ]
      discards = [Effect.Discard (Discard.Counted CountedDiscard.MkCountedDiscard {CountedDiscard.player = anyone, CountedDiscard.quantity = Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.Count (Count.members Zone.Hand PlayerRef.Candidate (Filter.And []))) (fewest (members Zone.Hand (Filter.HeldByRecipient Holder.Owner))))), CountedDiscard.discarded = Nothing, CountedDiscard.revealed = False})]
      lands = kept "keptLands" [Filter.HasCardType CardType.Land]
      creatures = kept "keptCreatures" [Filter.HasCardType CardType.Creature]
      first noun = "each player chooses a number of " <> noun <> " they control equal to the number of " <> noun <> " controlled by the player who controls the fewest, then sacrifices the rest. "
   in Grammar.mentioning " who controls the fewest" $
        Grammar.choice
          [ Grammar.exactly (first "lands" <> "players discard cards and sacrifice creatures the same way") (lands <> discards <> creatures),
            Grammar.exactly (first "lands" <> "players sacrifice creatures and discard cards the same way") (lands <> creatures <> discards),
            Grammar.exactly (first "permanents" <> "each player discards cards the same way") (kept "keptPermanents" [] <> discards)
          ]
