{-# LANGUAGE Safe #-}

module Parun.Web.StopsSpec where

import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ObjectViewSpec as ObjectViewSpec
import qualified Parun.Codec.PlayerViewSpec as PlayerViewSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Web.Stops as Stops

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Stops" $ do
  let you = PlayerId.MkPlayerId 0
      them = PlayerId.MkPlayerId 1
      object n pid = ObjectViewSpec.hidden {ObjectView.object = ObjectId.MkObjectId n, ObjectView.controller = Just pid, ObjectView.targets = []}
      board = PlayerViewSpec.testView {PlayerView.viewer = Just you, PlayerView.battlefield = [], PlayerView.stack = [], PlayerView.attackers = Map.empty, PlayerView.blockers = Map.empty}
      at active phase = board {PlayerView.active = active, PlayerView.phase = phase}
      with items view = view {PlayerView.stack = items}
      offering actions view = Request.MkRequest view (Question.MkQuestion you (Text.pack "ChooseAction") (R.Array (fmap (\kind -> R.Object [(Text.pack "action", R.Text (Text.pack kind))]) actions)) Nothing Nothing) Nothing 0
      able = offering ["Pass", "ActivateManaAbility", "Cast"]
      unable = offering ["Pass", "ActivateManaAbility"]
      -- Whether the seat is asked, 'a', or passed for, 'p': on its turn able
      -- to act then not, then on another's.
      answers setting change phase = do
        active <- [you, them]
        request <- [able, unable]
        pure (if Stops.asks setting (request (Just (change (at active phase)))) then 'a' else 'p')
      presets = [("full", Stops.full), ("standard", Stops.standard), ("auto", Stops.auto)]
      theirs = object 1 them
      yours = object 2 you
      aimed = theirs {ObjectView.targets = [Recipient.ToPlayer you]}
      -- The seat attacked by one creature, which one of its own blocks.
      fighting view = view {PlayerView.battlefield = [object 3 them, object 4 you], PlayerView.attackers = Map.singleton (ObjectId.MkObjectId 3) (AttackTarget.OfPlayer you)}
      blocking view = (fighting view) {PlayerView.blockers = Map.singleton (ObjectId.MkObjectId 3) (Set.singleton (ObjectId.MkObjectId 4))}
      phases =
        [ Phase.Beginning BeginningStep.Upkeep,
          Phase.Beginning BeginningStep.DrawStep,
          Phase.PrecombatMain,
          Phase.Combat CombatStep.BeginningOfCombat,
          Phase.Combat CombatStep.DeclareAttackers,
          Phase.Combat CombatStep.DeclareBlockers,
          Phase.Combat CombatStep.CombatDamage,
          Phase.Combat CombatStep.EndOfCombat,
          Phase.PostcombatMain,
          Phase.Ending EndingStep.EndStep,
          Phase.Ending EndingStep.Cleanup
        ]

  Spec.describe s "asks" $ do
    let table title change rows = Spec.it s title $ do
          Spec.assertEqWith s "every step" (fmap fst rows) phases
          Foldable.for_ rows $ \(phase, expected) ->
            Spec.assertEqWith s (show phase) (fmap (\(name, setting) -> (name, answers setting change phase)) presets) (zip ["full", "standard", "auto"] expected)

    table
      "stops with an empty stack where each preset's table says"
      id
      [ (Phase.Beginning BeginningStep.Upkeep, ["aaaa", "apap", "pppp"]),
        (Phase.Beginning BeginningStep.DrawStep, ["aaaa", "apap", "pppp"]),
        (Phase.PrecombatMain, ["aaaa", "apap", "appp"]),
        (Phase.Combat CombatStep.BeginningOfCombat, ["aaaa", "apap", "pppp"]),
        (Phase.Combat CombatStep.DeclareAttackers, ["aaaa", "apap", "pppp"]),
        (Phase.Combat CombatStep.DeclareBlockers, ["aaaa", "apap", "pppp"]),
        (Phase.Combat CombatStep.CombatDamage, ["aaaa", "apap", "pppp"]),
        (Phase.Combat CombatStep.EndOfCombat, ["aaaa", "apap", "pppp"]),
        (Phase.PostcombatMain, ["aaaa", "apap", "appp"]),
        (Phase.Ending EndingStep.EndStep, ["aaaa", "apap", "pppp"]),
        (Phase.Ending EndingStep.Cleanup, ["aaaa", "apap", "pppp"])
      ]

    table
      "stops where each preset's table says in a combat the seat is in, blocks declared"
      blocking
      [ (Phase.Beginning BeginningStep.Upkeep, ["aaaa", "apap", "pppp"]),
        (Phase.Beginning BeginningStep.DrawStep, ["aaaa", "apap", "pppp"]),
        (Phase.PrecombatMain, ["aaaa", "apap", "appp"]),
        (Phase.Combat CombatStep.BeginningOfCombat, ["aaaa", "apap", "pppp"]),
        (Phase.Combat CombatStep.DeclareAttackers, ["aaaa", "apap", "apap"]),
        (Phase.Combat CombatStep.DeclareBlockers, ["aaaa", "aaaa", "apap"]),
        (Phase.Combat CombatStep.CombatDamage, ["aaaa", "apap", "pppp"]),
        (Phase.Combat CombatStep.EndOfCombat, ["aaaa", "apap", "pppp"]),
        (Phase.PostcombatMain, ["aaaa", "apap", "appp"]),
        (Phase.Ending EndingStep.EndStep, ["aaaa", "apap", "pppp"]),
        (Phase.Ending EndingStep.Cleanup, ["aaaa", "apap", "pppp"])
      ]

    Spec.it s "stops with something on the stack when the seat can act, else for what the preset shows, whatever the step" . Foldable.for_ phases $ \phase -> do
      let each change = fmap (\(_, setting) -> answers setting change phase) presets
      Spec.assertEqWith s ("another's: " <> show phase) (each (with [theirs])) ["aaaa", "apap", "apap"]
      Spec.assertEqWith s ("the seat's own: " <> show phase) (each (with [yours])) ["aaaa", "apap", "apap"]
      Spec.assertEqWith s ("aimed at the seat: " <> show phase) (each (with [aimed])) ["aaaa", "aaaa", "apap"]
      Spec.assertEqWith s ("aimed at it, under its own: " <> show phase) (each (with [yours, aimed])) ["aaaa", "aaaa", "apap"]

    Spec.it s "stops for a block on the seat's side whatever is on the stack, unless shown nothing" $ do
      let each items = fmap (\(_, setting) -> answers setting (with items . blocking) (Phase.Combat CombatStep.DeclareBlockers)) presets
      Spec.assertEqWith s "another's" (each [theirs]) ["aaaa", "aaaa", "apap"]
      Spec.assertEqWith s "the seat's own" (each [yours]) ["aaaa", "aaaa", "apap"]

    Spec.it s "with no view, stops when the seat can act or is shown everything" $ do
      Spec.assertEqWith s "able" (fmap (\(_, setting) -> Stops.asks setting (able Nothing)) presets) [True, True, True]
      Spec.assertEqWith s "unable" (fmap (\(_, setting) -> Stops.asks setting (unable Nothing)) presets) [True, False, False]

    Spec.it s "reads settings no preset has" $ do
      let set cell stop setting = setting {Stops.grid = Map.insert cell stop (Stops.grid setting)}
          upkeep = Phase.Beginning BeginningStep.Upkeep
          passing = Stops.standard {Stops.holds = False}
      Spec.assertEqWith s "never on the seat's own main phase" (answers (set (Stops.MkMine, Stops.MkPrecombatMain) Stops.MkNever Stops.standard) id Phase.PrecombatMain) "ppap"
      Spec.assertEqWith s "always on its upkeep" (answers (set (Stops.MkMine, Stops.MkUpkeep) Stops.MkAlways Stops.standard) id upkeep) "aaap"
      Spec.assertEqWith s "the end step's in the cleanup step (CR 514.3a)" (answers (set (Stops.MkOthers, Stops.MkEndStep) Stops.MkAlways Stops.auto) id (Phase.Ending EndingStep.Cleanup)) "ppaa"
      Spec.assertEqWith s "not holding, its own on top" (answers passing (with [yours, theirs]) upkeep) "pppp"
      Spec.assertEqWith s "not holding, another's on top" (answers passing (with [theirs, yours]) upkeep) "apap"
      Spec.assertEqWith s "not holding, an empty stack" (answers passing id upkeep) "apap"
      Spec.assertEqWith s "shown everything, a lone pass with an empty stack" (answers Stops.auto {Stops.showing = Stops.MkEverything} id upkeep) "pppp"

  Spec.describe s "stored" $ do
    let changed setting =
          fmap (\(cell, stop) -> setting {Stops.grid = Map.insert cell stop (Stops.grid setting)}) ((,) <$> Stops.cells <*> [minBound .. maxBound])
            <> fmap (\showing -> setting {Stops.showing = showing}) [minBound .. maxBound]
            <> [setting {Stops.holds = not (Stops.holds setting)}, setting {Stops.paysMana = not (Stops.paysMana setting)}, setting {Stops.asksFirst = not (Stops.asksFirst setting)}]
        every = foldMap (changed . snd) presets
    Spec.it s "a preset by its name, which stored levels already are" $ do
      Spec.assertEqWith s "written" (fmap (Stops.stored . snd) presets) (fmap (Text.pack . fst) presets)
      Spec.assertEqWith s "read" (fmap (Stops.readStored . Text.pack . fst) presets) (fmap (Just . snd) presets)
    Spec.it s "any other value in a form of its own, read back equal" $ do
      Spec.assertEqWith s "the form" (Stops.stored Stops.auto {Stops.paysMana = False}) (Text.pack "v1-nncnffnncnnnnnffnnnnnynn")
      Spec.assertEqWith s "round trips" (fmap (Stops.readStored . Stops.stored) every) (fmap Just every)
      Spec.assertEqWith s "a text each" (Foldable.length (ListUtils.nubOrd (fmap Stops.stored every))) (Foldable.length (ListUtils.nubOrd (fmap show every)))
      Spec.assertBool s (Foldable.all (Text.all (\c -> Foldable.elem c ('-' : ['a' .. 'z'] <> ['0' .. '9'])) . Stops.stored) every) "safe in a URL"
    Spec.it s "nonsense reads as nothing" $
      Spec.assertEqWith s "nothing" (fmap (Stops.readStored . Text.pack) ["", "Standard", "v1-", "v1-nncnffnncnnnnnffnnnnnyn", "v1-nncnffnncnnnnnffnnnnnynnn", "v1-xncnffnncnnnnnffnnnnnynn", "v1-nncnffnncnnnnnffnnnnnynx", "v2-nncnffnncnnnnnffnnnnnynn"]) (replicate 8 Nothing)
