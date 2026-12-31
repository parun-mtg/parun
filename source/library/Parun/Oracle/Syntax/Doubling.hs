{-# LANGUAGE Safe #-}

-- Doubling (CR 701.10) and a player's life total set or exchanged (CR 119.5, CR
-- 701.12c): "double the number of +1/+1 counters on ~", "double target creature's
-- power until end of turn", "your life total becomes 10".
module Parun.Oracle.Syntax.Doubling where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.CounterWord as CounterWord
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.ExchangeSides as ExchangeSides
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LifeExchange as LifeExchange
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersFrom as PutCountersFrom
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSlot as TargetSlot

type Grammar = Reference.Grammar

type Effect = Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)

-- | "Double ...", with a duration after it where it lasts.
doubling :: Grammar Effect
doubling = Grammar.before "double " (Grammar.choice [counters, everyKind, strength, life])

-- | One object, or each of several one at a time.
bearer :: Grammar ObjectRef.ObjectRef
bearer = Grammar.choice [one, Reference.hosting, Reference.every "each " Oracle.Filter.Singular]

one :: Grammar ObjectRef.ObjectRef
one = Reference.inSlot (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.that, Reference.targetPermanent Oracle.Filter.Singular])

-- | The slot that is each of the objects in turn, which no words name.
each :: SlotName.SlotName
each = SlotName.MkSlotName (Text.pack "creature")

-- | "The number of +1/+1 counters on ~" (CR 701.10e): as many more.
counters :: Grammar Effect
counters =
  let more kind ref slot = putting kind ((if slot == Target.selfSlot then id else Count.against slot) (Quantity.ObjectCounters kind)) ref
      make (kind, ref) = case ref of
        ObjectRef.InSlot slot -> more kind ref slot
        _ -> apiece kind ref
      apiece kind ref = Effect.ForEach ForEach.MkForEach {ForEach.ref = ref, ForEach.members = LoopMembers.Every, ForEach.slot = each, ForEach.body = Seq.singleton (more kind (ObjectRef.InSlot each) each), ForEach.individually = False, ForEach.payGate = Nothing, ForEach.outcomes = Map.empty, ForEach.order = LoopOrder.Apnap}
      match e = case e of
        Effect.PutCounters p -> Just (PutCounters.kind p, PutCounters.ref p)
        Effect.ForEach f | [Effect.PutCounters p] <- Foldable.toList (ForEach.body f) -> Just (PutCounters.kind p, ForEach.ref f)
        _ -> Nothing
      on = Grammar.before "the number of " . Grammar.both (Grammar.after CounterWord.counterKind " counters on ")
   in Grammar.choice [Grammar.embed make match (on bearer), Grammar.embed (uncurry apiece) match (on (Reference.inSlot (Grammar.choice [Reference.laden, several])))]

-- | Several objects named already, one at a time.
several :: Grammar SlotName.SlotName
several = Grammar.choice [Reference.pronouns "each of them", Reference.pronouns "each of those creatures", Scope.rarely (Reference.pronouns "those creatures")]

putting :: CounterKind.CounterKind Keyword.Keyword -> Quantity.Quantity -> ObjectRef.ObjectRef -> Effect
putting kind n ref =
  Effect.PutCounters
    PutCounters.MkPutCounters
      { PutCounters.kind = kind,
        PutCounters.alternatives = [],
        PutCounters.quantity = n,
        PutCounters.ref = ref,
        PutCounters.totalAtMost = Nothing,
        PutCounters.slot = Nothing,
        PutCounters.putter = Nothing,
        PutCounters.also = []
      }

-- | "The number of each kind of counter on target permanent", or on each of
-- several.
everyKind :: Grammar Effect
everyKind =
  let more slot = Effect.PutCountersFrom PutCountersFrom.MkPutCountersFrom {PutCountersFrom.from = slot, PutCountersFrom.kind = Nothing, PutCountersFrom.ref = ObjectRef.InSlot slot, PutCountersFrom.putter = Nothing}
      apiece ref = Effect.ForEach ForEach.MkForEach {ForEach.ref = ref, ForEach.members = LoopMembers.Every, ForEach.slot = each, ForEach.body = Seq.singleton (more each), ForEach.individually = False, ForEach.payGate = Nothing, ForEach.outcomes = Map.empty, ForEach.order = LoopOrder.Apnap}
   in Grammar.before "the number of each kind of counter on " $
        Grammar.choice
          [ Grammar.embed more (\e -> case e of Effect.PutCountersFrom p -> Just (PutCountersFrom.from p); _ -> Nothing) (Grammar.choice [Reference.source, Reference.pronoun "it", Reference.that, Reference.targetPermanent Oracle.Filter.Singular]),
            Grammar.embed apiece (\e -> case e of Effect.ForEach f -> Just (ForEach.ref f); _ -> Nothing) (Grammar.choice [Reference.inSlot (Reference.targetPermanent Oracle.Filter.Plural), Reference.every "each " Oracle.Filter.Singular])
          ]

-- | "Target creature's power until end of turn", "the power and toughness of each
-- creature you control until end of turn" (CR 701.10a).
strength :: Grammar Effect
strength =
  let measures = Grammar.choice [Grammar.exactly "power and toughness" (True, True), Grammar.exactly "power" (True, False), Grammar.exactly "toughness" (False, True)]
      more slot measure isDoubled = if isDoubled then Count.against slot (Quantity.Measure measure) else Quantity.Literal 0
      make ((ref, (power, toughness)), duration) =
        let (slot, loop) = case ref of
              ObjectRef.InSlot held -> (held, Nothing)
              _ -> (each, Just each)
         in Effect.ModifyTarget
              ModifyTarget.MkModifyTarget
                { ModifyTarget.duration = duration,
                  ModifyTarget.modification = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (more slot Measure.Power power) (more slot Measure.Toughness toughness)),
                  ModifyTarget.ref = ref,
                  ModifyTarget.each = loop
                }
      match e = case e of
        Effect.ModifyTarget m | Modification.ModifyPowerToughness c <- ModifyTarget.modification m -> Just ((ModifyTarget.ref m, (ModifyPowerToughness.power c /= Quantity.Literal 0, ModifyPowerToughness.toughness c /= Quantity.Literal 0)), ModifyTarget.duration m)
        _ -> Nothing
      swapped = Grammar.partial (\(a, b) -> Just (b, a)) (\(b, a) -> Just (a, b))
      named = Grammar.both (Grammar.choice [Reference.possessed one, Reference.inSlot (Reference.pronoun "its"), Reference.possessed Reference.hosting]) (Grammar.before " " measures)
      whose = swapped (Grammar.both (Grammar.before "the " measures) (Grammar.before " of " bearer))
   in Grammar.embed make match (Grammar.both (Grammar.choice [named, whose]) Time.trailing)

-- | "Your life total" (CR 701.10d).
life :: Grammar Effect
life =
  let twice who = setting who (Count.times 2 (Quantity.LifeTotal who))
   in Grammar.embed twice (\e -> case e of Effect.SetLifeTotal q -> Just (PlayerQuantity.player q); _ -> Nothing) (Grammar.after (Grammar.choice [Grammar.exactly "your" Reference.you, Reference.possessed Reference.player]) " life total")

setting :: PlayerRef.PlayerRef -> Quantity.Quantity -> Effect
setting who = Effect.SetLifeTotal . PlayerQuantity.MkPlayerQuantity who

-- | "Your life total becomes 10", "target player's life total becomes 20"; after
-- "you may have", "become".
totalling :: Bool -> Grammar Effect
totalling had =
  let verb = if had then " life total become " else " life total becomes "
      begins q = case q of
        Quantity.StartingLifeTotal _ -> True
        _ -> False
      amount = Grammar.choice [Grammar.admitting (const (not . begins)) (Grammar.choice [Number.literal Grammar.digits, Count.amount]), Grammar.admitting (const begins) (Grammar.before "equal to " Count.amount)]
      whose = Grammar.choice [Grammar.exactly "your" Reference.you, Reference.possessed Reference.player]
      match e = case e of
        Effect.SetLifeTotal q -> Just (PlayerQuantity.player q, PlayerQuantity.quantity q)
        _ -> Nothing
   in Grammar.embed (uncurry setting) match (Grammar.both (Grammar.after whose verb) amount)

exchanging :: ExchangeSides.ExchangeSides -> Effect
exchanging sides = Effect.ExchangeLifeTotals LifeExchange.MkLifeExchange {LifeExchange.sides = sides, LifeExchange.tally = Nothing}

-- | "Exchange life totals with target opponent" (CR 701.12c).
exchange :: Grammar Effect
exchange =
  Grammar.embed
    (exchanging . ExchangeSides.WithController)
    (\e -> case e of Effect.ExchangeLifeTotals x | ExchangeSides.WithController slot <- LifeExchange.sides x -> Just slot; _ -> Nothing)
    (Grammar.before "exchange life totals with " Reference.targetPlayer)

-- | "Two target players exchange life totals".
mutual :: Grammar Effect
mutual =
  let two = TargetCount.MkTargetCount {TargetCount.least = 2, TargetCount.most = Just 2}
      slot = (TargetSlot.required Pool.Players Nothing) {TargetSlot.count = SlotCount.Printed two}
   in Grammar.embed
        (exchanging . ExchangeSides.BetweenTargets)
        (\e -> case e of Effect.ExchangeLifeTotals x | ExchangeSides.BetweenTargets s <- LifeExchange.sides x -> Just s; _ -> Nothing)
        (Grammar.after (Reference.announced (Grammar.exactly "two target players" slot)) " exchange life totals")
