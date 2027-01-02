{-# LANGUAGE Safe #-}

-- What is added to a turn or skipped from one (CR 500.8, CR 614.10): "after this
-- phase, there is an additional combat phase", "skip your next untap step".
module Parun.Oracle.Syntax.Turn where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Text as Text
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Types.AddPhases as AddPhases
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.ExtraPhase as ExtraPhase
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.NextWindow as NextWindow
import qualified Parun.Types.NextWindowOf as NextWindowOf
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseAnchor as PhaseAnchor
import qualified Parun.Types.PhaseGrant as PhaseGrant
import qualified Parun.Types.PhasePattern as PhasePattern
import qualified Parun.Types.PhaseR as PhaseR
import qualified Parun.Types.PhaseRewrite as PhaseRewrite
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.SkipPhase as SkipPhase
import qualified Parun.Types.SkipWindow as SkipWindow
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.Untap as Untap
import qualified Parun.Types.Uses as Uses

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | "After this phase, there is an additional combat phase" (CR 500.8), "there is
-- an additional upkeep step after this step" (CR 500.9).
adding :: Grammar Effect
adding =
  let make (anchor, phases) = Effect.AddPhases AddPhases.MkAddPhases {AddPhases.after = anchor, AddPhases.phases = phases, AddPhases.grant = PhaseGrant.ThereIs}
      match e = case e of
        Effect.AddPhases a | AddPhases.grant a == PhaseGrant.ThereIs -> Just (AddPhases.after a, AddPhases.phases a)
        _ -> Nothing
      anchored = Grammar.spelled [(Text.pack "after this phase", PhaseAnchor.ThisPhase), (Text.pack "after this main phase", PhaseAnchor.ThisMainPhase)]
      one = Grammar.spelled [(Text.pack "an additional beginning phase", ExtraPhase.ExtraBeginning), (Text.pack "an additional combat phase", ExtraPhase.ExtraCombat), (Text.pack "an additional main phase", ExtraPhase.ExtraMain)]
      followed joint = Grammar.choice [Grammar.exactly "" [], Grammar.embed pure (\ps -> case ps of [p] -> Just p; _ -> Nothing) (Grammar.before joint one)]
      -- "Two additional combat phases".
      several =
        Grammar.embed
          (uncurry List.genericReplicate)
          (\ps -> case ps of p : _ : _ -> Just (List.genericLength ps, p); _ -> Nothing)
          (Grammar.both (Grammar.after Number.several " additional ") (Grammar.spelled [(Text.pack "combat phases", ExtraPhase.ExtraCombat)]))
      -- The words order the phases, not the place they are added.
      there = "there is "
      placedFirst = Grammar.embed (\(anchor, (p, ps)) -> (anchor, p : ps)) (\(anchor, ps) -> case ps of p : rest -> Just (anchor, (p, rest)); [] -> Nothing) (Grammar.both (Grammar.after anchored (", " <> there)) (Grammar.both one (followed " followed by ")))
      placedAfter joint = Grammar.embed (\(p, (anchor, ps)) -> (anchor, p : ps)) (\(anchor, ps) -> case ps of p : rest -> Just (p, (anchor, rest)); [] -> Nothing) (Grammar.both (Grammar.before there one) (Grammar.both (Grammar.before " " anchored) (followed joint)))
      step = Grammar.spelled [(Text.pack "upkeep", Phase.Beginning BeginningStep.Upkeep), (Text.pack "end", Phase.Ending EndingStep.EndStep)]
   in Grammar.choice
        [ Grammar.embed make match (Grammar.choice [placedFirst, Grammar.both (Grammar.after anchored ", there are ") several, placedAfter " followed by ", Scope.rarely (placedAfter ", followed by ")]),
          Grammar.embed Effect.AddStep (\e -> case e of Effect.AddStep p -> Just p; _ -> Nothing) (Grammar.before (there <> "an additional ") (Grammar.after step " step after this step"))
        ]

-- | "After the first combat phase this turn, there's an additional combat phase. At
-- the beginning of that combat, untap all creatures that attacked this turn" (CR
-- 500.8, CR 603.7a).
refighting :: Grammar [Effect]
refighting =
  let begins = TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Combat CombatStep.BeginningOfCombat) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))
      attacked = Filter.And [Filter.HasCardType CardType.Creature, Filter.DeclaredThisTurn AttackWindow.ThisTurn (DeclaredRole.Attacked Nothing Nothing Nothing)]
      again (which, anchor, what, phases) =
        Grammar.exactly
          ("after " <> which <> " this turn, there's " <> what <> ". at the beginning of that combat, untap all creatures that attacked this turn")
          [ Effect.AddPhases AddPhases.MkAddPhases {AddPhases.after = anchor, AddPhases.phases = phases, AddPhases.grant = PhaseGrant.ThereIs},
            Reflexive.delay ((Onset.FromThatCombatPhase anchor, Nothing), begins) Nothing (Reflexive.taking [Effect.Untap (Untap.plain (ObjectRef.EachMatching attacked))])
          ]
   in Grammar.choice . fmap again $
        [ ("the first combat phase", PhaseAnchor.FirstCombatPhase, "an additional combat phase", [ExtraPhase.ExtraCombat]),
          ("the second main phase", PhaseAnchor.SecondMainPhase, "an additional combat phase followed by an additional main phase", [ExtraPhase.ExtraCombat, ExtraPhase.ExtraMain])
        ]

-- | What a turn may be without, by its name in both numbers.
parts :: [((String, String), SkipWindow.SkipWindow)]
parts =
  let step name p = ((name <> " step", name <> " steps"), SkipWindow.PartOfTurn (PhaseSelector.Step (Phase.Beginning p)))
   in [ step "untap" BeginningStep.Untap,
        step "upkeep" BeginningStep.Upkeep,
        step "draw" BeginningStep.DrawStep,
        (("combat phase", "combat phases"), SkipWindow.PartOfTurn PhaseSelector.CombatPhase),
        (("turn", "turns"), SkipWindow.WholeTurn TurnKind.AnyTurn)
      ]

-- | "Skip your next turn", "skips all combat phases of their next turn", after
-- whom it is said of. "Your next" waits however long it must (CR 614.10a).
skipping :: String -> String -> PlayerRef.PlayerRef -> Grammar Effect
skipping verb whose who =
  let skip window count uses duration = Effect.SkipPhase SkipPhase.MkSkipPhase {SkipPhase.player = who, SkipPhase.selector = window, SkipPhase.uses = uses, SkipPhase.duration = duration, SkipPhase.count = count}
      single = SkipPhase.defaultCount
      next, every, turns :: Grammar Effect
      now :: Uses.Uses -> Grammar Effect
      next = Grammar.spelled (fmap (\((one, _), window) -> (Text.pack one, skip window single Uses.Once Duration.Indefinite)) parts)
      every = Grammar.spelled (Foldable.concatMap (\((_, many), window) -> Monad.guard (window /= SkipWindow.WholeTurn TurnKind.AnyTurn) *> [(Text.pack many, skip window single Uses.Unlimited (Duration.DuringNextOf (NextWindowOf.MkNextWindowOf NextWindow.Turn who)))]) parts)
      turns = Grammar.partial (\n -> Just (skip (SkipWindow.WholeTurn TurnKind.AnyTurn) n Uses.Once Duration.Indefinite)) (\e -> case e of Effect.SkipPhase k | SkipPhase.count k /= single, skip (SkipWindow.WholeTurn TurnKind.AnyTurn) (SkipPhase.count k) Uses.Once Duration.Indefinite == e -> Just (SkipPhase.count k); _ -> Nothing) (Grammar.after Number.manifold " turns")
      now uses = Grammar.spelled (Foldable.concatMap (\((one, _), window) -> Monad.guard (window /= SkipWindow.WholeTurn TurnKind.AnyTurn) *> [(Text.pack one, skip window single uses Duration.UntilEndOfTurn)]) parts)
   in Grammar.before (verb <> " ") $
        Grammar.choice
          [ Grammar.before (whose <> " next ") (Grammar.choice [next, turns, Grammar.after (now Uses.Once) " this turn"]),
            Grammar.before (whose <> " ") (Grammar.after (now Uses.Unlimited) " this turn"),
            Grammar.before "all " (Grammar.after every (" of " <> whose <> " next turn"))
          ]

-- | "Skip your draw step", for as long as the ability functions (CR 614.1b).
skipped :: Grammar (ReplacementEffect.ReplacementEffect Card.Card Ability Effect)
skipped =
  let skip (whose, window) = ReplacementEffect.PhaseR PhaseR.MkPhaseR {PhaseR.phases = PhasePattern.MkPhasePattern {PhasePattern.whichPhase = window, PhasePattern.whosePhase = whose}, PhaseR.rewrite = PhaseRewrite.Skip}
      match r = case r of
        ReplacementEffect.PhaseR p | PhaseR.rewrite p == PhaseRewrite.Skip -> Just (PhasePattern.whosePhase (PhaseR.phases p), PhasePattern.whichPhase (PhaseR.phases p))
        _ -> Nothing
      saying literal pick relation = Grammar.both (Grammar.exactly literal (ControllerRelation.Related relation)) (Grammar.spelled (fmap (\(name, window) -> (Text.pack (pick name), window)) parts))
   in Grammar.embed skip match $
        Grammar.choice
          [ saying "skip your " fst PlayerRelation.You,
            saying "players skip their " snd PlayerRelation.AnyPlayer,
            saying "your opponents skip their " snd PlayerRelation.Opponent,
            Scope.rarely (saying "each player skips their " fst PlayerRelation.AnyPlayer),
            Scope.rarely (saying "each opponent skips their " fst PlayerRelation.Opponent)
          ]

-- | A turn, or a step or phase of one, that would begin, and whose: "an opponent
-- would begin an extra turn", "you would begin your draw step".
beginning :: Grammar PhasePattern.PhasePattern
beginning =
  let pattern_ whose window = PhasePattern.MkPhasePattern {PhasePattern.whichPhase = window, PhasePattern.whosePhase = ControllerRelation.Related whose}
      extra (who, whose) = Grammar.exactly (who <> " would begin an extra turn") (pattern_ whose (SkipWindow.WholeTurn TurnKind.ExtraTurn))
      own ((one, _), window) = Grammar.exactly ("you would begin your " <> one) (pattern_ PlayerRelation.You window)
   in Grammar.choice (fmap extra [("an opponent", PlayerRelation.Opponent), ("a player", PlayerRelation.AnyPlayer)] <> fmap own parts)

-- | What a turn, step or phase is called once it has been said which.
called :: SkipWindow.SkipWindow -> String
called window = case window of
  SkipWindow.WholeTurn _ -> "turn"
  SkipWindow.PartOfTurn (PhaseSelector.Step _) -> "step"
  SkipWindow.PartOfTurn _ -> "phase"
