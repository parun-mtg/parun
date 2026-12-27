{-# LANGUAGE Safe #-}

-- Counters put on objects and removed from them (CR 122).
module Parun.Oracle.Syntax.Counters where

import qualified Control.Monad as Monad
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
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
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RemoveCounters as RemoveCounters
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetSlot as TargetSlot

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | "Remove a +1/+1 counter from it" (CR 122.1).
uncounting :: Grammar Effect
uncounting =
  Grammar.embed
    (\((n, kind), slot) -> Effect.RemoveCounters RemoveCounters.MkRemoveCounters {RemoveCounters.kind = kind, RemoveCounters.quantity = n, RemoveCounters.ref = ObjectRef.InSlot slot, RemoveCounters.tally = Nothing})
    (\e -> case e of Effect.RemoveCounters r | ObjectRef.InSlot slot <- RemoveCounters.ref r -> Just ((RemoveCounters.quantity r, RemoveCounters.kind r), slot); _ -> Nothing)
    (Grammar.before "remove " (Grammar.both (Grammar.after Syntax.Cost.tallied " from ") (Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular])))

-- | "Put two +1/+1 counters on target creature" (CR 122), or placements on
-- several objects, one instruction all the same (CR 608.2f): "put a +1/+1
-- counter on that creature and a +1/+1 counter on this creature".
counters :: Grammar Effect
counters =
  let match e = case e of
        Effect.PutCounters p -> Just (PutCounters.parts p)
        _ -> Nothing
   in Grammar.embed putting match (Grammar.partial NonEmpty.nonEmpty (Just . NonEmpty.toList) (Grammar.before "put " (Grammar.listed "and" placed)))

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
          (Grammar.both (Grammar.before "a number of " (Grammar.both (Grammar.after Syntax.Cost.counterKind " counters on ") Reference.bearer)) (Grammar.before " equal to " Count.amount))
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
          (Grammar.both (Grammar.after Syntax.Cost.tallied " on ") (Grammar.choice [Reference.bearer, Reference.forgetting Picking.one]))
   in Grammar.embed
        (\(n, (kind, r)) -> PutCountersPart.MkPutCountersPart {PutCountersPart.kind = kind, PutCountersPart.alternatives = [], PutCountersPart.quantity = Count.sourced n, PutCountersPart.ref = r})
        (\part -> Just (Count.unsourced (PutCountersPart.quantity part), (PutCountersPart.kind part, PutCountersPart.ref part)))
        (Grammar.choice [on, Count.perEach on, equal computed, Scope.rarely (equal held)])

-- | "Monstrosity N" (CR 701.37a), whose X other abilities may read (CR 701.37c).
monstrosity :: Grammar (Clause.Clause Card.Card Ability)
monstrosity =
  let monstrous n =
        (Sentence.clause Optionality.Mandatory Nothing [growing n Target.selfSlot, Effect.Designate Designate.MkDesignate {Designate.designation = Designation.Monstrous, Designate.slot = Target.selfSlot, Designate.value = case n of Quantity.Literal _ -> Nothing; _ -> Just n}])
          { Clause.condition = Just (Condition.compares (Quantity.HasDesignation Designation.Monstrous) Comparison.Exactly 0)
          }
   in Grammar.embed monstrous (\c -> case Sentence.effects c of Effect.PutCounters p : _ -> Just (PutCounters.quantity p); _ -> Nothing) (Grammar.before "monstrosity " Number.amount)
