{-# LANGUAGE Safe #-}

-- When things are: how long an effect lasts (CR 611.2) and when a delayed
-- triggered ability triggers (CR 603.7).
module Parun.Oracle.Syntax.Time where

import qualified Control.Monad as Monad
import qualified Data.Text as Text
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.NextStepOf as NextStepOf
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.RolledNumber as RolledNumber
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.StepEdge as StepEdge
import qualified Parun.Types.StepOrdinal as StepOrdinal
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.WhileLimit as WhileLimit
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

-- | How long an effect lasts, by the words said before it or after it.
durations :: [(String, Duration.Duration)]
durations =
  let next phase = Duration.UntilNextStepOf NextStepOf.MkNextStepOf {NextStepOf.step = phase, NextStepOf.player = Reference.you, NextStepOf.edge = StepEdge.Begins}
      -- CR 706.2.
      anyOne = RollTrigger.MkRollTrigger {RollTrigger.roller = PlayerRelation.AnyPlayer, RollTrigger.comparison = Comparison.Exactly, RollTrigger.result = RolledNumber.Stated 1, RollTrigger.roll = RollKind.AnyRoll, RollTrigger.sides = Nothing, RollTrigger.reading = RollReading.FinalResult, RollTrigger.nth = Nothing}
   in [ ("until end of turn", Duration.UntilEndOfTurn),
        ("until end of turn, or until any player rolls a 1, whichever comes first", Duration.UntilEvent (DurationEvent.DieRolled anyOne) WhileLimit.UntilEndOfTurn),
        ("until your next turn", Duration.UntilNextTurnOf Reference.you),
        ("until the end of your next turn", Duration.UntilEndOfYourNextTurn),
        ("until end of combat", Duration.UntilEndOfCombat),
        ("until your next upkeep", next (Phase.Beginning BeginningStep.Upkeep)),
        ("until your next end step", next (Phase.Ending EndingStep.EndStep))
      ]

-- | The durations a state of the source ends (CR 611.2b), which it must be in
-- for the effect to start, and the one its leaving does (CR 611.2a).
whiles :: [(String, Duration.Duration)]
whiles =
  let yours = Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
      name = Reference.self
      while fs = Duration.ForAsLongAs (Comparing.compares (Quantity.Count (Count.members Zone.Battlefield Count.anyone (Noun.conjunction (Filter.IsSource : fs)))) Comparison.Exactly 1) WhileLimit.Unlimited
   in [ ("for as long as " <> name <> " remains tapped", while [Filter.IsTapped]),
        ("for as long as you control " <> name, while [yours]),
        ("for as long as you control " <> name <> " and " <> name <> " remains tapped", while [yours, Filter.IsTapped]),
        ("for as long as " <> name <> " remains on the battlefield", while []),
        -- An event, which phasing out is not (CR 702.26d).
        ("until " <> name <> " leaves the battlefield", Duration.UntilEvent DurationEvent.SourceLeftBattlefield WhileLimit.Unlimited),
        -- Said where it was exiled to pay the cost (CR 400.7j).
        ("until " <> name <> " is cast from exile", Duration.UntilEvent (DurationEvent.BoundCardCast Target.exiledSlot) WhileLimit.Unlimited)
      ]

-- | A duration after what it is the duration of.
trailing :: Grammar Duration.Duration
trailing = Grammar.choice [Grammar.spelled (fmap (\(t, d) -> (Text.pack (' ' : t), d)) (durations <> whiles)), burdened, hooded]

-- | " for as long as it has a flood counter on it" (CR 611.2b), of what the effect
-- is on.
burdened :: Grammar Duration.Duration
burdened =
  let holds (slot, kind) = Duration.ForAsLongAs (Comparing.least 1 (Quantity.Count (Count.members Zone.Battlefield Count.anyone (Filter.And [Filter.IsBound slot, Filter.HasCounters Comparison.AtLeast (Operand.Literal 1) kind])))) WhileLimit.Unlimited
      match d = case d of
        Duration.ForAsLongAs (Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _)) _ | Filter.And [Filter.IsBound slot, Filter.HasCounters _ _ kind] <- Count.Type.filter n -> Just (slot, kind)
        _ -> Nothing
      one = Grammar.partial (\(n, kind) -> Monad.guard (n == Quantity.Literal 1) *> Just kind) (Just . (,) (Quantity.Literal 1)) Cost.tallied
   in Grammar.mentioning " for as long as it has " (Grammar.embed holds match (Grammar.both (Grammar.before " for as long as " (Grammar.after (Grammar.admitting (const (/= Target.selfSlot)) (Reference.pronoun "it")) " has ")) (Grammar.after one " on it")))

-- | " for as long as it remains face down" (CR 611.2b), likewise.
hooded :: Grammar Duration.Duration
hooded =
  let holds slot = Duration.ForAsLongAs (Comparing.least 1 (Quantity.Count (Count.members Zone.Battlefield Count.anyone (Filter.And [Filter.IsBound slot, Filter.IsFaceDown])))) WhileLimit.Unlimited
      match d = case d of
        Duration.ForAsLongAs (Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _)) _ | Filter.And [Filter.IsBound slot, _] <- Count.Type.filter n -> Just slot
        _ -> Nothing
   in Grammar.embed holds match (Grammar.before " for as long as " (Grammar.closed (Grammar.admitting (const (/= Target.selfSlot)) (Reference.pronoun "it")) " remains face down"))

-- | A duration of a state of the source alone.
lingering :: Grammar Duration.Duration
lingering = Grammar.choice [Grammar.spelled (fmap (\(t, d) -> (Text.pack (' ' : t), d)) whiles), burdened]

-- | A duration opening the sentence.
leading :: Grammar Duration.Duration
leading = Grammar.spelled (fmap (\(t, d) -> (Text.pack (t <> ", "), d)) (durations <> whiles))

-- | When a delayed ability triggers, from when and for how long it watches (CR
-- 603.7a, CR 603.7b).
type Moment = Reflexive.Moment

moments :: [(String, Moment)]
moments =
  let begins phase relation = TriggerCondition.StepBegins (StepBegins.MkStepBegins phase Nothing (TurnScope.PlayersTurn (PlayerRef.Relative relation)))
      upkeep = Phase.Beginning BeginningStep.Upkeep
      end = Phase.Ending EndingStep.EndStep
   in [ ("at the beginning of the next end step", ((Onset.Immediately, Nothing), begins end PlayerRelation.AnyPlayer)),
        ("at end of combat", ((Onset.Immediately, Nothing), endOfCombat)),
        ("at this turn's next end of combat", ((Onset.Immediately, Just (Duration.UntilUsed Nothing WhileLimit.UntilEndOfTurn)), endOfCombat)),
        ("at the beginning of the next turn's upkeep", ((Onset.FromNextTurnOf Nothing, Nothing), begins upkeep PlayerRelation.AnyPlayer)),
        ("at the beginning of the next upkeep", ((Onset.Immediately, Nothing), begins upkeep PlayerRelation.AnyPlayer)),
        ("at the beginning of your next upkeep", ((Onset.Immediately, Nothing), begins upkeep PlayerRelation.You)),
        ("at the beginning of your next end step", ((Onset.Immediately, Nothing), begins end PlayerRelation.You)),
        ("at the beginning of your next turn's end step", ((Onset.FromNextTurnOf (Just Reference.you), Nothing), begins end PlayerRelation.You)),
        ("at the beginning of your next main phase", ((Onset.Immediately, Nothing), mainPhase)),
        -- An attack this turn is not the one waited for.
        ("at the beginning of the declare attackers step on your next turn", ((Onset.FromNextTurnOf (Just Reference.you), Nothing), begins (Phase.Combat CombatStep.DeclareAttackers) PlayerRelation.You)),
        ("at the beginning of the next cleanup step", ((Onset.Immediately, Nothing), begins (Phase.Ending EndingStep.Cleanup) PlayerRelation.AnyPlayer))
      ]

-- | What comes before the first of them is "the first", not "the next".
firsts :: [(String, Moment)]
firsts =
  let begins phase nth relation = ((Onset.Immediately, Nothing), TriggerCondition.StepBegins (StepBegins.MkStepBegins phase nth (TurnScope.PlayersTurn (PlayerRef.Relative relation))))
      upkeep = Phase.Beginning BeginningStep.Upkeep
   in [ ("at the beginning of the first upkeep", begins upkeep Nothing PlayerRelation.AnyPlayer),
        ("at the beginning of your first upkeep", begins upkeep Nothing PlayerRelation.You),
        ("at the beginning of your first main phase of the game", begins Phase.PrecombatMain (Just (StepOrdinal.OfTurn 1)) PlayerRelation.You)
      ]

-- | A moment, in the words for it before the first turn or after it began.
moment :: (String -> String) -> Grammar Moment
moment worded =
  let said rows = Grammar.spelled (fmap (\(t, m) -> (Text.pack (worded t), m)) rows)
   in Grammar.choice [Grammar.admitting (\s _ -> not (Scope.opening s)) (said moments), Grammar.admitting (\s _ -> Scope.opening s) (said firsts)]

-- | A main phase of yours, whichever it is (CR 505.1).
mainPhase :: TriggerCondition.TriggerCondition
mainPhase = TriggerCondition.AnyOf (fmap (\phase -> TriggerCondition.StepBegins (StepBegins.MkStepBegins phase Nothing (TurnScope.PlayersTurn Reference.you))) [Phase.PrecombatMain, Phase.PostcombatMain])

endOfCombat :: TriggerCondition.TriggerCondition
endOfCombat = TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Combat CombatStep.EndOfCombat) Nothing (TurnScope.PlayersTurn Count.anyone))

-- | The moment after what is done then.
later :: Grammar Moment
later = moment (' ' :)

-- | The moment opening the sentence.
then_ :: Grammar Moment
then_ = moment (<> ", ")
