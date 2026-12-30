{-# LANGUAGE Safe #-}

-- Counters put on objects and removed from them (CR 122).
module Parun.Oracle.Syntax.Counters where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Move as Move
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Picking as Picking
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.MoveCounters as MoveCounters
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.MovedKinds as MovedKinds
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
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
   in Reference.foretold ["removed this way"] "removed" get set noted

-- | "Remove a +1/+1 counter from it" (CR 122.1).
uncounting :: Grammar Effect
uncounting =
  Grammar.embed
    (\((n, kind), slot) -> Effect.RemoveCounters RemoveCounters.MkRemoveCounters {RemoveCounters.kind = kind, RemoveCounters.quantity = n, RemoveCounters.ref = ObjectRef.InSlot slot, RemoveCounters.tally = Nothing})
    (\e -> case e of Effect.RemoveCounters r | ObjectRef.InSlot slot <- RemoveCounters.ref r -> Just ((RemoveCounters.quantity r, RemoveCounters.kind r), slot); _ -> Nothing)
    (Grammar.before "remove " (Grammar.both (Grammar.after Syntax.Cost.tallied " from ") (Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular])))

-- | "Remove all counters from target permanent", "remove all oil counters from
-- it" (CR 122.1).
clearing :: Grammar Effect
clearing =
  let limited =
        Grammar.partial
          (\((n, k), r) -> Just (Effect.RemoveCountersAmong RemoveCountersAmong.MkRemoveCountersAmong {RemoveCountersAmong.count = RemovalCount.UpTo n, RemoveCountersAmong.from = r, RemoveCountersAmong.kind = k, RemoveCountersAmong.tally = Nothing}))
          (\e -> case e of Effect.RemoveCountersAmong r | RemovalCount.UpTo n <- RemoveCountersAmong.count r, Maybe.isNothing (RemoveCountersAmong.tally r) -> Just ((n, RemoveCountersAmong.kind r), RemoveCountersAmong.from r); _ -> Nothing)
          (Grammar.before "remove up to " (Grammar.both (Grammar.after (Grammar.both (Grammar.after (Grammar.choice [Grammar.embed Quantity.Literal (\q -> case q of Quantity.Literal n -> Just n; _ -> Nothing) Number.several, Number.x]) " ") kind) " from ") Reference.object))
      kind = Grammar.choice [Grammar.exactly "counters" WhichCounters.OfAnyKind, Grammar.embed WhichCounters.OfKind (\k -> case k of WhichCounters.OfKind c -> Just c; WhichCounters.OfAnyKind -> Nothing) (Grammar.after CounterWord.counterKind " counters")]
      held slot c = (if slot == Target.selfSlot then id else Count.against slot) (Quantity.ObjectCounters c)
      make (k, r) = case k of
        WhichCounters.OfKind c | ObjectRef.InSlot slot <- r -> Effect.RemoveCounters RemoveCounters.MkRemoveCounters {RemoveCounters.kind = c, RemoveCounters.quantity = held slot c, RemoveCounters.ref = r, RemoveCounters.tally = Nothing}
        _ -> Effect.RemoveCountersAmong RemoveCountersAmong.MkRemoveCountersAmong {RemoveCountersAmong.count = RemovalCount.All, RemoveCountersAmong.from = r, RemoveCountersAmong.kind = k, RemoveCountersAmong.tally = Nothing}
      match e = case e of
        Effect.RemoveCounters r -> Just (WhichCounters.OfKind (RemoveCounters.kind r), RemoveCounters.ref r)
        Effect.RemoveCountersAmong r -> Just (RemoveCountersAmong.kind r, RemoveCountersAmong.from r)
        _ -> Nothing
   in Grammar.choice [Grammar.partial (Just . make) (\e -> Monad.mfilter ((== e) . make) (match e)) (Grammar.before "remove all " (Grammar.both (Grammar.after kind " from ") Reference.objects)), limited]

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
   in Grammar.embed
        (\(k, (a, b)) -> Effect.MoveCounters MoveCounters.MkMoveCounters {MoveCounters.from = a, MoveCounters.kinds = k, MoveCounters.slot = Nothing, MoveCounters.to = b})
        (\e -> case e of Effect.MoveCounters m | Maybe.isNothing (MoveCounters.slot m) -> Just (MoveCounters.kinds m, (MoveCounters.from m, MoveCounters.to m)); _ -> Nothing)
        (Grammar.before "move " (Grammar.both (Grammar.after kinds " from ") (Grammar.both (Grammar.after Reference.object " onto ") Reference.bearer)))

-- | "Put its counters on target creature you control", "put ~'s counters on that
-- token" (CR 122.8).
inheriting :: Grammar Effect
inheriting =
  let whose = Grammar.choice [Reference.again (Grammar.after Reference.source "'s counters") (Grammar.after (Reference.lastKnown (Reference.pronoun "its")) " counters"), Scope.rarely (Reference.lastKnown (Reference.pronoun "those counters"))]
   in Grammar.embed
        (\(slot, r) -> Effect.PutCountersFrom PutCountersFrom.MkPutCountersFrom {PutCountersFrom.from = slot, PutCountersFrom.kind = Nothing, PutCountersFrom.ref = r, PutCountersFrom.putter = Nothing})
        (\e -> case e of Effect.PutCountersFrom p | Maybe.isNothing (PutCountersFrom.kind p), Maybe.isNothing (PutCountersFrom.putter p) -> Just (PutCountersFrom.from p, PutCountersFrom.ref p); _ -> Nothing)
        (Grammar.before "put " (Grammar.both (Grammar.after whose " on ") Reference.bearer))

-- | "Exile ~ with three time counters on it" (CR 122.1).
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
   in Grammar.partial (Just . make) (\es -> Monad.mfilter ((== es) . make) (match es)) (Grammar.before "exile " (Grammar.both (Grammar.after Reference.object " with ") (Grammar.after Syntax.Cost.tallied " on it")))

-- | What counters are put on: a card just exiled is no longer what the slot it
-- was named by holds (CR 400.7).
aboard :: Grammar ObjectRef.ObjectRef
aboard =
  let -- A token made since is what "it" is.
      banished several_ = Grammar.admitting (\s _ -> not (Scope.minted s)) . Reference.inSlot . Reference.banished several_
   in Grammar.choice
        [ banished False ["it", "that card"],
          banished True ["each of them"],
          Grammar.admitting (\s r -> fmap ObjectRef.InSlot (Scope.adrift s) /= Just r) Reference.bearer
        ]

-- | "Put two +1/+1 counters on target creature" (CR 122), or placements on
-- several objects, one instruction all the same (CR 608.2f): "put a +1/+1
-- counter on that creature and a +1/+1 counter on this creature".
counters :: Grammar Effect
counters =
  let match e = case e of
        Effect.PutCounters p -> Just (PutCounters.parts p)
        _ -> Nothing
   in Grammar.embed putting match (Grammar.before "put " (Grammar.choice [Grammar.partial NonEmpty.nonEmpty (Just . NonEmpty.toList) (Grammar.listed "and" placed), assorted, Grammar.embed pure (\ps -> case ps of p :| [] -> Just p; _ -> Nothing) elected]))

-- | "A +1/+1 counter and a lifelink counter on target creature", what they go on
-- said once.
assorted :: Grammar (NonEmpty PutCountersPart.PutCountersPart)
assorted =
  let part r (n, kind) = PutCountersPart.MkPutCountersPart {PutCountersPart.kind = kind, PutCountersPart.alternatives = [], PutCountersPart.quantity = n, PutCountersPart.ref = r}
      make (tallies, r) = if Foldable.length tallies > 1 then NonEmpty.nonEmpty (fmap (part r) tallies) else Nothing
      match parts@(first :| _) = (fmap (\p -> (PutCountersPart.quantity p, PutCountersPart.kind p)) (NonEmpty.toList parts), PutCountersPart.ref first)
   in Grammar.partial make (\parts -> Monad.mfilter ((== Just parts) . make) (Just (match parts))) (Grammar.both (Grammar.after (Grammar.listed "and" Syntax.Cost.tallied) " on ") aboard)

-- | "Your choice of a +1/+1, first strike, or trample counter on that creature"
-- (CR 608.2d).
elected :: Grammar PutCountersPart.PutCountersPart
elected =
  let one = Quantity.Literal 1
      apart = Grammar.partial (traverse (\(n, kind) -> Monad.guard (n == one) *> Just kind)) (Just . fmap ((,) one)) (Grammar.listed "or" Syntax.Cost.tallied)
      shared = Grammar.before "a " (Grammar.after (Grammar.listed "or" CounterWord.counterKind) " counter")
      make (kinds, r) = case kinds of
        kind : rest@(_ : _) -> Just PutCountersPart.MkPutCountersPart {PutCountersPart.kind = kind, PutCountersPart.alternatives = rest, PutCountersPart.quantity = one, PutCountersPart.ref = r}
        _ -> Nothing
      match p = Monad.guard (PutCountersPart.quantity p == one && not (Foldable.null (PutCountersPart.alternatives p))) *> Just (PutCountersPart.kind p : PutCountersPart.alternatives p, PutCountersPart.ref p)
   in Grammar.partial make match (Grammar.both (Grammar.before "your choice of " (Grammar.after (Grammar.choice [apart, shared]) " on ")) aboard)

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
          (Grammar.both (Grammar.after Syntax.Cost.tallied " on ") (Grammar.choice [aboard, Reference.forgetting Picking.one]))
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
