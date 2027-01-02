{-# LANGUAGE Safe #-}

-- Counters put on objects and removed from them (CR 122).
module Parun.Oracle.Syntax.Counters where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Move as Move
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Picking as Picking
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChooseNumber as ChooseNumber
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterKindsFrom as CounterKindsFrom
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KindsPut as KindsPut
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaRider as ManaRider
import qualified Parun.Types.ManaRiderEffect as ManaRiderEffect
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PutCounterOfEachKind as PutCounterOfEachKind
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersFrom as PutCountersFrom
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RemovalCount as RemovalCount
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.RemoveCountersAmong as RemoveCountersAmong
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | Counters removed, whose number later words may ask for: "for each counter
-- removed this way".
numbered :: Grammar Effect -> Grammar Effect
numbered =
  let get e = case e of
        Effect.RemoveCounters r -> RemoveCounters.tally r
        Effect.RemoveCountersAmong r -> RemoveCountersAmong.tally r
        _ -> Nothing
      set slot e = case e of
        Effect.RemoveCounters r -> Effect.RemoveCounters r {RemoveCounters.tally = slot}
        Effect.RemoveCountersAmong r -> Effect.RemoveCountersAmong r {RemoveCountersAmong.tally = slot}
        _ -> e
      kinds e = case e of
        Effect.RemoveCounters r -> [Text.unpack (CounterWord.counterWord (RemoveCounters.kind r)) <> " ", ""]
        Effect.RemoveCountersAmong r | WhichCounters.OfKind k <- RemoveCountersAmong.kind r -> [Text.unpack (CounterWord.counterWord k) <> " ", ""]
        _ -> [""]
      noted slot e s = Foldable.foldr (\k -> Scope.tallying True (k <> "counter removed", k <> "counters removed") (Quantity.InSlot slot)) s (kinds e)
   in Reference.foretold ["removed this way", " that many ", " that much "] "removed" get set noted

-- | Counters put, where later words name what they were put on: "each creature
-- that had a +1/+1 counter put on it this way" (CR 608.2c).
laden :: Grammar Effect -> Grammar Effect
laden =
  let get e = case e of
        Effect.PutCounters p -> PutCounters.slot p
        _ -> Nothing
      set slot e = case e of
        Effect.PutCounters p -> Effect.PutCounters p {PutCounters.slot = slot}
        _ -> e
      noted slot e s = case e of
        Effect.PutCounters p -> s {Scope.laden = Just (slot, let word = CounterWord.counterWord (PutCounters.kind p) in Prose.article word <> Text.pack " " <> word <> Text.pack " counter")}
        _ -> s
   in Reference.foretold ["counter put on it this way"] "countered" get set noted

-- | "Remove a +1/+1 counter from it", "from each creature you control" (CR
-- 122.1).
uncounting :: Grammar Effect
uncounting =
  let one = Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular, Reference.targetPermanentOrSuspended]
      apiece = Grammar.before "each of " Picking.several
   in Grammar.embed
        (\((n, kind), r) -> Effect.RemoveCounters RemoveCounters.MkRemoveCounters {RemoveCounters.kind = kind, RemoveCounters.quantity = n, RemoveCounters.ref = r, RemoveCounters.tally = Nothing})
        (\e -> case e of Effect.RemoveCounters r -> Just ((RemoveCounters.quantity r, RemoveCounters.kind r), RemoveCounters.ref r); _ -> Nothing)
        (Grammar.before "remove " (Grammar.both (Grammar.after Syntax.Cost.tallied " from ") (Grammar.choice [Grammar.partial (Just . ObjectRef.InSlot) (\r -> case r of ObjectRef.InSlot slot -> Just slot; _ -> Nothing) one, Reference.every "each " Oracle.Filter.Singular, Reference.eachSuspended, apiece])))

-- | 'uncounting', a pick made apart from what is done to it: "remove a loyalty
-- counter from each of any number of permanents you control", each with one to
-- remove (CR 608.2d).
uncounted :: Grammar [Effect]
uncounted =
  let exact e = case e of
        Effect.ChoosePermanents p | HowMany.Exactly _ <- ChosenPermanents.count (ChoosePermanents.permanents p) -> True
        _ -> False
   in Grammar.admitting (const (not . Foldable.any exact)) shedding

-- | 'uncounted', a pick of an exact number among them.
shedding :: Grammar [Effect]
shedding =
  let slot = SlotName.MkSlotName (Text.pack "chosen")
      borne r = Filter.HasCounters Comparison.AtLeast (Operand.Literal 1) (RemoveCounters.kind r)
      choosing c = Effect.ChoosePermanents ChoosePermanents.MkChoosePermanents {ChoosePermanents.permanents = c, ChoosePermanents.slot = slot, ChoosePermanents.pileChooser = Nothing, ChoosePermanents.rest = Nothing, ChoosePermanents.linked = False, ChoosePermanents.act = Nothing, ChoosePermanents.secret = False}
      narrowed change c = c {ChosenPermanents.filter = Noun.conjunction (change (Noun.conjuncts (ChosenPermanents.filter c)))}
      apart e = case e of
        Effect.RemoveCounters r | ObjectRef.ChosenPermanents c <- RemoveCounters.ref r -> Just [choosing (narrowed (<> [borne r]) c), Effect.RemoveCounters r {RemoveCounters.ref = ObjectRef.InSlot slot}]
        Effect.RemoveCounters _ -> Just [e]
        _ -> Nothing
      joined es = case es of
        [Effect.ChoosePermanents p, Effect.RemoveCounters r] -> Just (Effect.RemoveCounters r {RemoveCounters.ref = ObjectRef.ChosenPermanents (narrowed (List.delete (borne r)) (ChoosePermanents.permanents p))})
        [e] -> Just e
        _ -> Nothing
   in Grammar.partial apart (\es -> joined es >>= \e -> Monad.guard (apart e == Just es) *> Just e) (numbered uncounting)

-- | "You may remove a +1/+1 counter from each of two creatures you control",
-- which takes so many to do (CR 608.2d).
exacting :: Grammar (Clause.Clause Card.Card Ability)
exacting =
  let -- What is picked, where the number of them is exact.
      needs es = case es of
        Effect.ChoosePermanents p : _
          | HowMany.Exactly (Quantity.Literal n) <- ChosenPermanents.count (ChoosePermanents.permanents p) ->
              Just (Comparing.least n (Quantity.Count (Count.members Zone.Battlefield Count.anyone (ChosenPermanents.filter (ChoosePermanents.permanents p)))))
        _ -> Nothing
      make es = fmap (\c -> (Sentence.clause Sentence.may Nothing es) {Clause.condition = Just c}) (needs es)
   in Grammar.mentioning " from each of " $
        Grammar.partial make (\c -> let es = Sentence.effects c in Monad.guard (make es == Just c) *> Just es) (Grammar.before "you may " shedding)

-- | "Remove a counter from target permanent", "remove any number of counters from
-- among permanents on the battlefield", of whatever kinds (CR 122.1).
sundry :: Grammar Effect
sundry =
  let exactly_ = Grammar.partial (Just . RemovalCount.Exactly) (\n -> case n of RemovalCount.Exactly q -> Just q; _ -> Nothing)
      many = Grammar.choice [exactly_ (Grammar.exactly "a counter" (Quantity.Literal 1)), exactly_ (Grammar.after Number.manifold " counters"), Grammar.exactly "any number of counters" RemovalCount.AnyNumber]
      -- One of them, of your choice, which has one.
      any_ = Grammar.partial (Just . ObjectRef.EachMatching) (\r -> case r of ObjectRef.EachMatching f -> Just f; _ -> Nothing) (Syntax.Cost.articled Noun.Permanent)
   in Grammar.embed
        (\(n, r) -> Effect.RemoveCountersAmong RemoveCountersAmong.MkRemoveCountersAmong {RemoveCountersAmong.count = n, RemoveCountersAmong.from = r, RemoveCountersAmong.kind = WhichCounters.OfAnyKind, RemoveCountersAmong.tally = Nothing, RemoveCountersAmong.removers = Nothing})
        (\e -> case e of Effect.RemoveCountersAmong r | Maybe.isNothing (RemoveCountersAmong.removers r) -> Just (RemoveCountersAmong.count r, RemoveCountersAmong.from r); _ -> Nothing)
        (Grammar.before "remove " (Grammar.both (Grammar.after many " from ") (Grammar.choice [Reference.object, any_, among, Reference.inSlot Reference.targetPermanentOrOpponent])))

-- | "Among creatures you control", "among all permanents".
among :: Grammar ObjectRef.ObjectRef
among = Grammar.choice (Reference.every "among " Oracle.Filter.Plural : fmap Scope.rarely [Reference.every "among all " Oracle.Filter.Plural, Grammar.after (Reference.every "among " Oracle.Filter.Plural) " on the battlefield"])

-- | "Remove all counters from target permanent", "remove all oil counters from
-- it" (CR 122.1).
clearing :: Grammar Effect
clearing =
  let limited =
        Grammar.partial
          (\((n, k), r) -> Just (Effect.RemoveCountersAmong RemoveCountersAmong.MkRemoveCountersAmong {RemoveCountersAmong.count = RemovalCount.UpTo n, RemoveCountersAmong.from = r, RemoveCountersAmong.kind = k, RemoveCountersAmong.tally = Nothing, RemoveCountersAmong.removers = Nothing}))
          (\e -> case e of Effect.RemoveCountersAmong r | RemovalCount.UpTo n <- RemoveCountersAmong.count r, Maybe.isNothing (RemoveCountersAmong.tally r), Maybe.isNothing (RemoveCountersAmong.removers r) -> Just ((n, RemoveCountersAmong.kind r), RemoveCountersAmong.from r); _ -> Nothing)
          (Grammar.before "remove up to " (Grammar.both (Grammar.after (Grammar.both (Grammar.after (Grammar.choice [Grammar.embed Quantity.Literal (\q -> case q of Quantity.Literal n -> Just n; _ -> Nothing) Number.several, Number.x]) " ") kind) " from ") (Grammar.choice [Reference.object, among])))
      kind = Grammar.choice [Grammar.exactly "counters" WhichCounters.OfAnyKind, Grammar.embed WhichCounters.OfKind (\k -> case k of WhichCounters.OfKind c -> Just c; WhichCounters.OfAnyKind -> Nothing) (Grammar.after CounterWord.counterKind " counters")]
      held slot c = (if slot == Target.selfSlot then id else Count.against slot) (Quantity.ObjectCounters c)
      make (k, r) = case k of
        WhichCounters.OfKind c | ObjectRef.InSlot slot <- r -> Effect.RemoveCounters RemoveCounters.MkRemoveCounters {RemoveCounters.kind = c, RemoveCounters.quantity = held slot c, RemoveCounters.ref = r, RemoveCounters.tally = Nothing}
        _ -> Effect.RemoveCountersAmong RemoveCountersAmong.MkRemoveCountersAmong {RemoveCountersAmong.count = RemovalCount.All, RemoveCountersAmong.from = r, RemoveCountersAmong.kind = k, RemoveCountersAmong.tally = Nothing, RemoveCountersAmong.removers = Nothing}
      match e = case e of
        Effect.RemoveCounters r -> Just (WhichCounters.OfKind (RemoveCounters.kind r), RemoveCounters.ref r)
        Effect.RemoveCountersAmong r | Maybe.isNothing (RemoveCountersAmong.removers r) -> Just (RemoveCountersAmong.kind r, RemoveCountersAmong.from r)
        _ -> Nothing
      -- "Those counters", of which an "if" asked how many there are.
      named s =
        let those (slot, c) = let e = make (WhichCounters.OfKind c, ObjectRef.InSlot slot) in fmap (\w -> Grammar.exactly ("remove " <> w) e) ["those counters", "them"] <> fmap (\w -> Scope.rarely (Grammar.exactly ("remove " <> w) e)) ["all of them", "them all"]
         in Grammar.choice (foldMap those (Scope.numbered s))
      again :: Grammar Effect
      again = Grammar.MkGrammar {Grammar.opens = Grammar.starting ["remove "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s e -> Grammar.render (named s) s e}
   in Grammar.choice [again, Grammar.partial (Just . make) (\e -> Monad.mfilter ((== e) . make) (match e)) (Grammar.before "remove all " (Grammar.both (Grammar.after kind " from ") (Grammar.choice [Reference.objects, Reference.every "" Oracle.Filter.Plural, Reference.inSlot Reference.targetPermanentOrOpponent]))), limited]

-- | "Move a +1/+1 counter from ~ onto target creature" (CR 122.5).
moving :: Grammar Effect
moving =
  let kindly literal make match = Grammar.embed make match (Grammar.before literal (Grammar.after CounterWord.counterKind " counters"))
      kinds =
        Grammar.choice
          [ Grammar.embed (\(n, k) -> MovedKinds.Named k n) (\m -> case m of MovedKinds.Named k n -> Just (n, k); _ -> Nothing) Syntax.Cost.tallied,
            kindly "all " MovedKinds.EveryOfKind (\m -> case m of MovedKinds.EveryOfKind k -> Just k; _ -> Nothing),
            kindly "any number of " MovedKinds.AnyNumberOfKind (\m -> case m of MovedKinds.AnyNumberOfKind k -> Just k; _ -> Nothing),
            Grammar.exactly "all counters" MovedKinds.Every,
            Grammar.exactly "any number of counters" MovedKinds.AnyNumber,
            Grammar.exactly "one or more counters" MovedKinds.AtLeastOne,
            Grammar.exactly "a counter" (MovedKinds.Chosen (Quantity.Literal 1))
          ]
      -- "From other permanents you control", "from all creatures".
      holders = Grammar.choice (Reference.object : fmap (\w -> Reference.every w Oracle.Filter.Plural) ["", "all ", "among "])
      -- None moves from an object to itself (CR 122.5), so none of its own is
      -- offered.
      besides to = case to of
        ObjectRef.InSlot slot | slot /= Target.selfSlot -> [Filter.Not (Filter.IsBound slot)]
        _ -> []
      apart to from = case from of
        ObjectRef.EachMatching f -> ObjectRef.EachMatching (Noun.conjunction (Noun.conjuncts f <> besides to))
        _ -> from
      together to from = case from of
        ObjectRef.EachMatching f -> ObjectRef.EachMatching (Noun.conjunction (filter (\g -> Foldable.notElem g (besides to)) (Noun.conjuncts f)))
        _ -> from
   in Grammar.embed
        (\(k, (a, b)) -> Effect.MoveCounters MoveCounters.MkMoveCounters {MoveCounters.from = apart b a, MoveCounters.kinds = k, MoveCounters.slot = Nothing, MoveCounters.becoming = Nothing, MoveCounters.to = b})
        (\e -> case e of Effect.MoveCounters m | Maybe.isNothing (MoveCounters.slot m), Maybe.isNothing (MoveCounters.becoming m) -> Just (MoveCounters.kinds m, (together (MoveCounters.to m) (MoveCounters.from m), MoveCounters.to m)); _ -> Nothing)
        (Grammar.before "move " (Grammar.both (Grammar.after kinds " from ") (Grammar.both (Grammar.after holders " onto ") (Grammar.choice [Reference.bearer, Scope.rarely (Reference.every "" Oracle.Filter.Plural)]))))

-- | "Put its counters on target creature you control", "put ~'s counters on that
-- token" (CR 122.8).
inheriting :: Grammar Effect
inheriting =
  let -- What the event that triggered put, by kind (CR 122.6).
      alike = Grammar.admitting (\s _ -> Scope.much s == Just (Quantity.InSlot Target.thatMuchSlot)) (Grammar.exactly "the same number and kind of counters" (SlotName.MkSlotName (Text.pack "thoseKinds")))
      whose = Grammar.choice [alike, Reference.again (Grammar.after Reference.source "'s counters") (Grammar.after (Reference.lastKnown (Reference.pronoun "its")) " counters"), Scope.rarely (Reference.lastKnown (Reference.pronoun "those counters"))]
   in Grammar.embed
        (\(slot, r) -> Effect.PutCountersFrom PutCountersFrom.MkPutCountersFrom {PutCountersFrom.from = slot, PutCountersFrom.kind = Nothing, PutCountersFrom.ref = r, PutCountersFrom.putter = Nothing})
        (\e -> case e of Effect.PutCountersFrom p | Maybe.isNothing (PutCountersFrom.kind p), Maybe.isNothing (PutCountersFrom.putter p) -> Just (PutCountersFrom.from p, PutCountersFrom.ref p); _ -> Nothing)
        (Grammar.before "put " (Grammar.both (Grammar.after whose " on ") Reference.bearer))

-- | "Exile ~ with three time counters on it" (CR 122.1), and "it gains suspend"
-- after it.
exiled :: Grammar [Effect]
exiled =
  let slot = SlotName.MkSlotName (Text.pack "counting down")
      goes r = case Move.moving Zone.Exile Nothing LibraryPlacement.defaultValue r of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.slot = Just slot}
        e -> e
      make (r, (n, kind)) = [goes r, putting (PutCountersPart.MkPutCountersPart {PutCountersPart.kind = kind, PutCountersPart.alternatives = [], PutCountersPart.quantity = n, PutCountersPart.ref = ObjectRef.InSlot slot} :| [])]
      match es = case es of
        [Effect.MoveToZone m, Effect.PutCounters p] -> Just (MoveToZone.ref m, (PutCounters.quantity p, PutCounters.kind p))
        _ -> Nothing
      plain = Grammar.partial (Just . make) (\es -> Monad.mfilter ((== es) . make) (match es)) (Grammar.before "exile " (Grammar.both (Grammar.after Reference.object " with ") (Grammar.after Syntax.Cost.tallied " on it")))
      suspends = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Indefinite, ModifyTarget.modification = Modification.GainKeyword (Keyword.Suspend Nothing), ModifyTarget.ref = ObjectRef.InSlot slot, ModifyTarget.each = Nothing}
      suspended words_ = Grammar.partial (Just . (<> [suspends]) . fst) (List.unsnoc Monad.>=> \(front, e) -> Monad.guard (e == suspends) *> Just (front, ())) (Grammar.both plain (Grammar.word words_))
   in Grammar.choice (plain : fmap suspended [" and it gains suspend", ". it gains suspend"])

-- | "If it doesn't have suspend, it gains suspend", said of a card in exile (CR
-- 702.62b), which is asked of the card itself.
suspending :: Grammar Effect
suspending =
  let lacking = Filter.Not (Filter.HasKeywordFamily KeywordFamily.Suspend)
      make slot = Effect.ModifyTarget ModifyTarget.MkModifyTarget {ModifyTarget.duration = Duration.Indefinite, ModifyTarget.modification = Modification.GainKeyword (Keyword.Suspend Nothing), ModifyTarget.ref = ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong slot lacking False), ModifyTarget.each = Nothing}
      match e = case e of
        Effect.ModifyTarget m | ObjectRef.EachCardFromAmong c <- ModifyTarget.ref m -> Just (EachCardFromAmong.slot c)
        _ -> Nothing
      -- What was exiled is no longer what the slot it was named by holds (CR
      -- 400.7).
      it = Grammar.choice [Reference.banished False ["it"], Grammar.admitting (\s _ -> Maybe.isNothing (Scope.exiled s)) (Reference.pronoun "it")]
   in Grammar.mentioning "doesn't have suspend" . Grammar.embed make match $
        Grammar.before "if " (Grammar.after it " doesn't have suspend, it gains suspend")

-- | "Choose a counter on a permanent you control. Put a counter of that kind on
-- target permanent you control if it doesn't have a counter of that kind on it",
-- "for each kind of counter on permanents you control, you may put your choice of
-- a +1/+1 counter or a counter of that kind on ~" (CR 122.1).
kindred :: Grammar [Effect]
kindred =
  let put from which lacking r = Effect.PutCounterOfEachKind PutCounterOfEachKind.MkPutCounterOfEachKind {PutCounterOfEachKind.among = CounterKindsFrom.KindsOn from, PutCounterOfEachKind.kinds = which, PutCounterOfEachKind.onlyLacking = lacking, PutCounterOfEachKind.ref = r, PutCounterOfEachKind.tally = Nothing}
      onOf e = case e of
        Effect.PutCounterOfEachKind p | CounterKindsFrom.KindsOn from <- PutCounterOfEachKind.among p -> Just (from, PutCounterOfEachKind.ref p)
        _ -> Nothing
      described = Grammar.embed ObjectRef.EachMatching (\r -> case r of ObjectRef.EachMatching f -> Just f; _ -> Nothing)
      lacked, offered, shared :: Grammar [Effect]
      -- Any one kind there is, wherever it is.
      lacked =
        Grammar.embed
          (\(from, r) -> [put from KindsPut.OneChosen True r])
          (\es -> case es of [e] -> onOf e; _ -> Nothing)
          (Grammar.both (Grammar.before "choose a counter on " (Grammar.after (described (Syntax.Cost.articled Noun.Permanent)) ". put a counter of that kind on ")) (Grammar.after (Reference.inSlot (Reference.targetPermanent Oracle.Filter.Singular)) " if it doesn't have a counter of that kind on it"))
      offered =
        Grammar.embed
          (\(from, (kind, r)) -> [put from (KindsPut.MayEach [kind]) False r])
          (\es -> case es of [e@(Effect.PutCounterOfEachKind p)] | KindsPut.MayEach [kind] <- PutCounterOfEachKind.kinds p -> fmap (\(from, r) -> (from, (kind, r))) (onOf e); _ -> Nothing)
          (Grammar.both (Grammar.before "for each kind of counter on " (Reference.every "" Oracle.Filter.Plural)) (Grammar.before ", you may put your choice of a " (Grammar.both (Grammar.after CounterWord.counterKind " counter or a counter of that kind on ") Reference.bearer)))
      -- The one it is chosen on, which has a counter to choose.
      slot = SlotName.MkSlotName (Text.pack "chosen")
      choosing f = Effect.ChoosePermanents ChoosePermanents.MkChoosePermanents {ChoosePermanents.permanents = Picking.pick HowMany.one (Noun.conjunction (Noun.conjuncts f <> [Filter.HasCountersOfAnyKind])), ChoosePermanents.slot = slot, ChoosePermanents.pileChooser = Nothing, ChoosePermanents.rest = Nothing, ChoosePermanents.linked = False, ChoosePermanents.act = Nothing, ChoosePermanents.secret = False}
      shared =
        Grammar.embed
          (\(f, r) -> [choosing f, put (ObjectRef.InSlot slot) KindsPut.OneChosen False r])
          (\es -> case es of [Effect.ChoosePermanents c, e] -> fmap (\(_, r) -> (Noun.conjunction (filter (/= Filter.HasCountersOfAnyKind) (Noun.conjuncts (ChosenPermanents.filter (ChoosePermanents.permanents c)))), r)) (onOf e); _ -> Nothing)
          (Grammar.both (Reference.noting (\_ s -> s {Scope.antecedent = [slot], Scope.called = [], Scope.gathered = Nothing, Scope.plural = False}) (Grammar.before "choose a kind of counter on " (Syntax.Cost.articled Noun.Permanent))) (Grammar.before ". put a counter of that kind on " (Reference.every "each " Oracle.Filter.Singular)))
   in Grammar.choice [lacked, offered, shared]

-- | "Put up to X +1/+0 counters on ~. This ability can't cause the total number
-- of +1/+0 counters on ~ to be greater than seven" (CR 101.2).
capped :: Grammar [Effect]
capped =
  let slot = SlotName.MkSlotName (Text.pack "wound")
      make (((most, kind), r), limit) =
        [ Effect.ChooseNumber ChooseNumber.MkChooseNumber {ChooseNumber.slot = slot, ChooseNumber.least = 0, ChooseNumber.upTo = Just most, ChooseNumber.chooser = Reference.you, ChooseNumber.selection = CardSelection.ByChoice},
          Effect.PutCounters PutCounters.MkPutCounters {PutCounters.kind = kind, PutCounters.alternatives = [], PutCounters.quantity = Quantity.InSlot slot, PutCounters.ref = r, PutCounters.totalAtMost = Just (Integer.toNaturalSaturating limit), PutCounters.slot = Nothing, PutCounters.putter = Nothing, PutCounters.also = []}
        ]
      match es = case es of
        [Effect.ChooseNumber n, Effect.PutCounters p] | Just most <- ChooseNumber.upTo n, Just limit <- PutCounters.totalAtMost p -> Just (((most, PutCounters.kind p), PutCounters.ref p), toInteger limit)
        _ -> Nothing
      limiting kind = Grammar.before (". this ability can't cause the total number of " <> Text.unpack (CounterWord.counterWord kind) <> " counters on " <> Reference.self <> " to be greater than ") Number.several
      put = Grammar.before "put up to " (Grammar.both (Grammar.after (Grammar.both (Grammar.after Number.x " ") CounterWord.counterKind) " counters on ") (Reference.inSlot Reference.source))
   in Grammar.embed make match (Sentence.against put (limiting . snd . fst))

-- | What counters are put on: a card just exiled is no longer what the slot it
-- was named by holds (CR 400.7).
aboard :: Grammar ObjectRef.ObjectRef
aboard =
  let -- A token made since is what "it" is.
      banished several_ = Grammar.admitting (\s _ -> not (Scope.minted s)) . Reference.inSlot . Reference.banished several_
      left s r = Maybe.isJust (Scope.exiled s) && Foldable.any (\slot -> r == ObjectRef.InSlot slot) (Scope.moved s)
   in Grammar.choice
        [ banished False ["it", "that card"],
          banished True ["each of them"],
          Grammar.admitting (\s r -> fmap ObjectRef.InSlot (Scope.adrift s) /= Just r && not (left s r)) Reference.bearer,
          Reference.eachSuspended,
          Reference.inSlot Reference.targetCardUnearthed
        ]

-- | "Put two +1/+1 counters on target creature" (CR 122), or placements on
-- several objects, one instruction all the same (CR 608.2f): "put a +1/+1
-- counter on that creature and a +1/+1 counter on this creature".
counters :: Grammar Effect
counters =
  let match e = case e of
        Effect.PutCounters p -> Just (PutCounters.parts p)
        _ -> Nothing
   in laden $ Grammar.embed putting match (Grammar.before "put " (Grammar.choice [Grammar.partial NonEmpty.nonEmpty (Just . NonEmpty.toList) (Grammar.listed "and" placed), assorted, mingled, Grammar.embed pure (\ps -> case ps of p :| [] -> Just p; _ -> Nothing) elected]))

-- | "A +1/+1 counter and a lifelink counter on target creature", what they go on
-- said once.
assorted :: Grammar (NonEmpty PutCountersPart.PutCountersPart)
assorted =
  let part r (n, kind) = PutCountersPart.MkPutCountersPart {PutCountersPart.kind = kind, PutCountersPart.alternatives = [], PutCountersPart.quantity = n, PutCountersPart.ref = r}
      make (tallies, r) = if Foldable.length tallies > 1 then NonEmpty.nonEmpty (fmap (part r) tallies) else Nothing
      match parts@(first :| _) = (fmap (\p -> (PutCountersPart.quantity p, PutCountersPart.kind p)) (NonEmpty.toList parts), PutCountersPart.ref first)
   in Grammar.partial make (\parts -> Monad.mfilter ((== Just parts) . make) (Just (match parts))) (Grammar.both (Grammar.after (Grammar.listed "and" Syntax.Cost.tallied) " on ") aboard)

-- | "A +1/+1 counter and a counter from among flying, first strike, lifelink, or
-- vigilance on it" (CR 608.2d).
mingled :: Grammar (NonEmpty PutCountersPart.PutCountersPart)
mingled =
  let part r n kind others = PutCountersPart.MkPutCountersPart {PutCountersPart.kind = kind, PutCountersPart.alternatives = others, PutCountersPart.quantity = n, PutCountersPart.ref = r}
      make ((n, kind), (kinds, r)) = case kinds of
        first : rest@(_ : _) -> Just (part r n kind [] :| [part r (Quantity.Literal 1) first rest])
        _ -> Nothing
      match parts = case parts of
        a :| [b] -> Just ((PutCountersPart.quantity a, PutCountersPart.kind a), (PutCountersPart.kind b : PutCountersPart.alternatives b, PutCountersPart.ref b))
        _ -> Nothing
   in Grammar.mentioning " and a counter from among " $
        Grammar.partial make (\parts -> Monad.mfilter ((== Just parts) . make) (match parts)) (Grammar.both (Grammar.after Syntax.Cost.tallied " and a counter from among ") (Grammar.both (Grammar.after (Grammar.listed "or" CounterWord.counterKind) " on ") aboard))

-- | "Your choice of a +1/+1, first strike, or trample counter on that creature"
-- (CR 608.2d).
elected :: Grammar PutCountersPart.PutCountersPart
elected =
  let one = Quantity.Literal 1
      apart = Grammar.partial (traverse (\(n, kind) -> Monad.guard (n == one) *> Just kind)) (Just . fmap ((,) one)) (Grammar.listed "or" Syntax.Cost.tallied)
      shared = Grammar.before "a " (Grammar.after (Grammar.listed "or" CounterWord.counterKind) " counter")
      sifted = Scope.rarely (Grammar.before "a counter from among " (Grammar.listed "and" CounterWord.counterKind))
      make (kinds, r) = case kinds of
        kind : rest@(_ : _) -> Just PutCountersPart.MkPutCountersPart {PutCountersPart.kind = kind, PutCountersPart.alternatives = rest, PutCountersPart.quantity = one, PutCountersPart.ref = r}
        _ -> Nothing
      match p = Monad.guard (PutCountersPart.quantity p == one && not (Foldable.null (PutCountersPart.alternatives p))) *> Just (PutCountersPart.kind p : PutCountersPart.alternatives p, PutCountersPart.ref p)
   in Grammar.partial make match (Grammar.both (Grammar.choice [Grammar.before "your choice of " (Grammar.after (Grammar.choice [apart, shared, sifted]) " on "), Scope.rarely (Grammar.after apart " on ")]) aboard)

-- | "Distribute three +1/+1 counters among one, two, or three target creatures"
-- (CR 601.2d).
distributed :: Grammar Effect
distributed =
  let tally = Grammar.before "distribute " (Grammar.after Syntax.Cost.tallied " among ")
      placing kind slot = putting (PutCountersPart.MkPutCountersPart {PutCountersPart.kind = kind, PutCountersPart.alternatives = [], PutCountersPart.quantity = Quantity.Share slot, PutCountersPart.ref = ObjectRef.InSlot slot} :| [])
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens tally,
          Grammar.parse = \s t -> do
            ((total, kind), after, rest) <- Grammar.parse tally s t
            fmap (\(slot, final, end) -> (placing kind slot, final, end)) (Grammar.parse (Reference.targetDivided total) after rest),
          -- The total is on the slot.
          Grammar.render = \s e -> case e of
            Effect.PutCounters p
              | ObjectRef.InSlot slot <- PutCounters.ref p,
                e == placing (PutCounters.kind p) slot -> do
                  total <- foldMap (foldMap pure . TargetSlot.divided) (Map.lookup slot (Scope.slots s))
                  (t1, s1) <- Grammar.render tally s (total, PutCounters.kind p)
                  (t2, s2) <- Grammar.render (Reference.targetDivided total) s1 slot
                  pure (t1 <> t2, s2)
            _ -> []
        }

-- | The placements of one instruction.
putting :: NonEmpty PutCountersPart.PutCountersPart -> Effect
putting (part :| also) =
  Effect.PutCounters
    PutCounters.MkPutCounters
      { PutCounters.kind = PutCountersPart.kind part,
        PutCounters.alternatives = PutCountersPart.alternatives part,
        PutCounters.quantity = PutCountersPart.quantity part,
        PutCounters.ref = PutCountersPart.ref part,
        PutCounters.totalAtMost = Nothing,
        PutCounters.slot = Nothing,
        PutCounters.putter = Nothing,
        PutCounters.also = also
      }

-- | So many +1/+1 counters on what a slot holds.
growing :: Quantity.Quantity -> SlotName.SlotName -> Effect
growing n slot = putting (PutCountersPart.MkPutCountersPart {PutCountersPart.kind = CounterKind.PlusOnePlusOne, PutCountersPart.alternatives = [], PutCountersPart.quantity = n, PutCountersPart.ref = ObjectRef.InSlot slot} :| [])

-- | "A +1/+1 counter on it".
placed :: Grammar PutCountersPart.PutCountersPart
placed =
  let -- "A number of +1/+1 counters on ~ equal to its power".
      equal told =
        Grammar.partial
          (\((kind, r), n) -> Just (n, (kind, r)))
          (\(n, (kind, r)) -> Monad.guard (told n) *> Just ((kind, r), n))
          (Grammar.both (Grammar.before "a number of " (Grammar.both (Grammar.after CounterWord.counterKind " counters on ") aboard)) (Grammar.before " equal to " Count.amount))
      -- "A number of +1/+1 counters equal to its power on target creature".
      numbered_ =
        Grammar.partial
          (\((kind, n), r) -> Just (n, (kind, r)))
          (\(n, (kind, r)) -> Monad.guard (computed n) *> Just ((kind, n), r))
          (Grammar.both (Grammar.before "a number of " (Grammar.both (Grammar.after CounterWord.counterKind " counters equal to ") Count.amount)) (Grammar.before " on " aboard))
      computed n = case n of
        Quantity.Literal _ -> False
        Quantity.InSlot _ -> False
        _ -> True
      -- "Equal to the number of security votes", the votes being in a slot.
      held n = case n of
        Quantity.InSlot _ -> True
        _ -> False
      on =
        Grammar.partial
          (\((n, kind), r) -> Just (n, (kind, r)))
          (\(n, (kind, r)) -> Just ((n, kind), r))
          (Grammar.both (Grammar.after Syntax.Cost.tallied " on ") (Grammar.choice [aboard, Reference.forgetting Picking.one, Picking.among, Reference.inSlot Reference.targetPermanentOrSuspended]))
   in Grammar.embed
        (\(n, (kind, r)) -> PutCountersPart.MkPutCountersPart {PutCountersPart.kind = kind, PutCountersPart.alternatives = [], PutCountersPart.quantity = Count.sourced n, PutCountersPart.ref = r})
        (\part -> Just (Count.unsourced (PutCountersPart.quantity part), (PutCountersPart.kind part, PutCountersPart.ref part)))
        (Grammar.choice [on, Count.perEach on, equal computed, Scope.rarely (equal held), Scope.rarely numbered_])

-- | "Monstrosity N" (CR 701.37a), whose X other abilities may read (CR 701.37c).
monstrosity :: Grammar (Clause.Clause Card.Card Ability)
monstrosity =
  let monstrous n =
        (Sentence.clause Optionality.Mandatory Nothing [growing n Target.selfSlot, Effect.Designate Designate.MkDesignate {Designate.designation = Designation.Monstrous, Designate.slot = Target.selfSlot, Designate.value = case n of Quantity.Literal _ -> Nothing; _ -> Just n}])
          { Clause.condition = Just (Comparing.compares (Quantity.HasDesignation Designation.Monstrous) Comparison.Exactly 0)
          }
   in Grammar.embed monstrous (\c -> case Sentence.effects c of Effect.PutCounters p : _ -> Just (PutCounters.quantity p); _ -> Nothing) (Grammar.before "monstrosity " Number.amount)

-- | Instructions, and a sentence after them that says more of one of them, which
-- @put@ adds to it and @part@ takes out of it again.
amended :: (a -> Effect -> Maybe Effect) -> (Effect -> Maybe (Effect, a)) -> Grammar a -> Grammar [Effect] -> Grammar [Effect]
amended put part said g =
  let changed change (before_, rest) = do
        (e, after_) <- List.uncons rest
        more <- change e
        Just (before_ <> (more : after_))
      alone change es = case Maybe.mapMaybe (changed change . flip splitAt es) [0 .. Foldable.length es] of
        [one] -> Just one
        _ -> Nothing
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            now@(es, after, rest) <- Grammar.parse g s t
            pure now <> do
              (a, final, end) <- Grammar.parse said after rest
              more <- foldMap pure (alone (put a) es)
              pure (more, final, end),
          Grammar.render = \s es -> case Maybe.mapMaybe part es of
            [(_, a)] | Just plain <- alone (fmap fst . part) es -> do
              (t1, s1) <- Grammar.render g s plain
              (t2, s2) <- Grammar.render said s1 a
              pure (t1 <> t2, s2)
            _ -> Grammar.render g s es
        }

-- | "Put two target creature cards from graveyards onto the battlefield under your
-- control. Each of them enters with an additional -1/-1 counter on it" (CR
-- 122.6).
settling :: Grammar [Effect] -> Grammar [Effect]
settling g =
  let held r = Map.foldrWithKey (\k n rest -> if Maybe.isNothing (EntryCounter.onlyIf k) then (n, EntryCounter.kind k) : rest else rest) [] (EntryRiders.counters r)
      bare r = r {EntryRiders.counters = Map.empty}
      laid ks r = Monad.guard (Map.null (EntryRiders.counters r)) *> Just r {EntryRiders.counters = Map.fromList (fmap (\(n, k) -> (EntryCounter.unconditional k, n)) ks)}
      put ks e = case e of
        Effect.MoveToZone m | MoveToZone.zone m == Zone.Battlefield -> fmap (\r -> Effect.MoveToZone m {MoveToZone.riders = r}) (laid ks (MoveToZone.riders m))
        _ -> Nothing
      part e = case e of
        Effect.MoveToZone m | ks@(_ : _) <- held (MoveToZone.riders m) -> Just (Effect.MoveToZone m {MoveToZone.riders = bare (MoveToZone.riders m)}, ks)
        _ -> Nothing
      -- The instruction itself says so better.
      said = Scope.rarely (Grammar.before ". each of them enters with " (Grammar.after (Grammar.listed "and" (Grammar.choice [Syntax.Cost.further, Scope.rarely Syntax.Cost.tallied])) " on it"))
      more = amended put part (Count.defining (const id) (const Nothing) said) g
   in more {Grammar.render = \s es -> Grammar.render g s es <> (if Foldable.any (Maybe.isJust . part) es then Grammar.render more s es else [])}

-- | "Return target creature card from your graveyard to the battlefield. If a
-- Hero enters this way, it enters with two additional +1/+1 counters on it" (CR
-- 122.6, CR 614.12).
fitting :: Grammar [Effect] -> Grammar [Effect]
fitting =
  let -- What is put onto the battlefield, now or by a delayed ability.
      within :: (Applicative f) => (EntryRiders.EntryRiders Quantity.Quantity Ability -> f (EntryRiders.EntryRiders Quantity.Quantity Ability)) -> Effect -> Maybe (f Effect)
      within change e = case e of
        Effect.MoveToZone m | MoveToZone.zone m == Zone.Battlefield -> Just (fmap (\r -> Effect.MoveToZone m {MoveToZone.riders = r}) (change (MoveToZone.riders m)))
        _ -> do
          (when_, gate, m) <- Reflexive.deferred e
          [mode] <- Just (Foldable.toList (Modal.modes m))
          [c] <- Just (Foldable.toList (Mode.clauses mode))
          [inner] <- Just (Foldable.toList (Clause.effects c))
          fmap (fmap (\x -> Reflexive.delay when_ gate m {Modal.modes = Seq.singleton mode {Mode.clauses = Seq.singleton c {Clause.effects = Seq.singleton x}}})) (within change inner)
      gates = Map.partitionWithKey (\k _ -> Maybe.isJust (EntryCounter.onlyIf k))
      put (tapped, held) e =
        let change r = do
              Monad.guard (Maybe.isNothing (EntryRiders.tappedIf r) && Map.null (fst (gates (EntryRiders.counters r))))
              Just r {EntryRiders.tappedIf = tapped, EntryRiders.counters = Map.union held (EntryRiders.counters r)}
         in Monad.join (within change e)
      part e = do
        (said, plain) <- within (\r -> let (gated, others) = gates (EntryRiders.counters r) in ([(EntryRiders.tappedIf r, gated)], r {EntryRiders.tappedIf = Nothing, EntryRiders.counters = others})) e
        a <- Maybe.listToMaybe said
        Monad.guard (a /= (Nothing, Map.empty)) *> Just (plain, a)
      kind = Syntax.Cost.articled Noun.Permanent
      keyed ks =
        let held = Map.fromList (fmap (\((n, k), f) -> (EntryCounter.MkEntryCounter {EntryCounter.kind = k, EntryCounter.onlyIf = Just f}, n)) ks)
         in Monad.guard (Map.size held == Foldable.length ks) *> Just (Nothing, held)
      listed (tapped, held) = Monad.guard (Maybe.isNothing tapped) *> traverse (\(k, n) -> fmap ((,) (n, EntryCounter.kind k)) (EntryCounter.onlyIf k)) (Map.toList held)
      -- One description, of all of them.
      shared a =
        listed a >>= \ks -> case ks of
          (_, f) : _ | Foldable.all ((== f) . snd) ks -> Just (f, fmap fst ks)
          _ -> Nothing
      with = Grammar.before "it enters with " (Grammar.after (Grammar.listed "and" Syntax.Cost.further) " on it")
      each = Grammar.partial keyed listed (Grammar.choice [Grammar.before ". It enters with " apiece, Grammar.before ". Each of them enters with " apiece])
      apiece = Grammar.listed "and" (Grammar.both (Grammar.after Syntax.Cost.further " on it if it's ") kind)
      ofCard :: Grammar Noun.Conjunct
      ofCard = Grammar.exactly "its mana cost contains {X}" (Filter.ManaCostHasSymbol ManaSymbolKind.VariableSymbol)
      carded = Grammar.partial (\(f, ks) -> keyed (fmap (\k -> (k, f)) ks)) shared (Grammar.both (Grammar.before ". If " (Grammar.after ofCard ", it enters with ")) (Grammar.partial (\r -> case r of EntryRewrite.WithCounters c -> Just (fmap (\(k, n) -> (n, k)) (Map.toList (WithCounters.counters c))); _ -> Nothing) (Just . EntryRewrite.WithCounters . WithCounters.MkWithCounters . Map.fromList . fmap (\(n, k) -> (k, n))) (Static.ladenWith " on it" Syntax.Cost.further)))
      such opening closing = Grammar.partial (\(f, ks) -> keyed (fmap (\k -> (k, f)) ks)) shared (Grammar.both (Grammar.before opening (Grammar.after kind closing)) with)
   in amended put part . Count.defining (const id) (const Nothing) $
        Grammar.choice
          [ such ". If " " enters this way, ",
            Grammar.partial (\f -> Just (Just f, Map.empty)) (\(tapped, held) -> Monad.guard (Map.null held) *> tapped) (Grammar.before ". If " (Grammar.after kind " enters this way, it enters tapped")),
            each,
            carded,
            Scope.rarely (such ". If it enters as " ", ")
          ]

-- | "Add one mana of any color. If that mana is spent to cast a creature spell,
-- that creature enters with an additional +1/+1 counter on it" (CR 106.6).
lacing :: Grammar [Effect] -> Grammar [Effect]
lacing =
  let put (f, c) e = case e of
        Effect.AddMana a | Maybe.isNothing (ManaAddition.rider a) -> Just (Effect.AddMana a {ManaAddition.rider = Just ManaRider.MkManaRider {ManaRider.condition = f, ManaRider.effect = ManaRiderEffect.EntersWithCounters c}})
        _ -> Nothing
      part e = case e of
        Effect.AddMana a | Just (ManaRider.MkManaRider f (ManaRiderEffect.EntersWithCounters c)) <- ManaAddition.rider a -> Just (Effect.AddMana a {ManaAddition.rider = Nothing}, (f, c))
        _ -> Nothing
      spell = Grammar.admitting (const (Foldable.elem (Filter.HasCardType CardType.Creature) . Noun.conjuncts)) (Syntax.Cost.articled Noun.Spell)
      spent = Grammar.choice (Grammar.before "that mana is spent to cast " spell : fmap (\w -> Scope.rarely (Grammar.before w spell)) ["this mana is spent to cast ", "that mana is spent on "])
      counted = Grammar.partial (\r -> case r of EntryRewrite.WithCounters c -> Just c; _ -> Nothing) (Just . EntryRewrite.WithCounters) (Static.ladenWith " on it" Syntax.Cost.further)
      commanding = Grammar.exactly "you spend this mana to cast your commander, it enters with " Noun.commander
   in amended put part (Grammar.before ". If " (Grammar.both (Grammar.choice [Grammar.after spent ", that creature enters with ", commanding]) counted))

-- | "Create a token that's a copy of target creature you control, except it
-- enters with an additional +1/+1 counter on it" (CR 122.6).
begetting :: Grammar [Effect] -> Grammar [Effect]
begetting =
  let put ks e = case e of
        Effect.CreateCopy c | Map.null (EntryRiders.counters (CreateCopy.riders c)) -> Just (Effect.CreateCopy c {CreateCopy.riders = (CreateCopy.riders c) {EntryRiders.counters = Map.fromList (fmap (\(n, k) -> (EntryCounter.unconditional k, n)) ks)}})
        _ -> Nothing
      part e = case e of
        Effect.CreateCopy c
          | held@(_ : _) <- Map.toList (EntryRiders.counters (CreateCopy.riders c)) ->
              Just (Effect.CreateCopy c {CreateCopy.riders = (CreateCopy.riders c) {EntryRiders.counters = Map.empty}}, fmap (\(k, n) -> (n, EntryCounter.kind k)) held)
        _ -> Nothing
   in amended put part (Grammar.before ", except it enters with " (Grammar.after (Grammar.listed "and" Syntax.Cost.further) " on it"))
