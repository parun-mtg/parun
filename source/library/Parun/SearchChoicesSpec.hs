{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Play.Search.Choices and Parun.Play.Search.Payment: the actions
-- the search bot finds worth searching, and what it pays for them with.
module Parun.SearchChoicesSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.Except as Except
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Search as Search
import qualified Parun.Play.Search.Aim as Aim
import qualified Parun.Play.Search.Choices as Choices
import qualified Parun.Play.Search.Contest as Contest
import qualified Parun.Play.Search.Policy as Policy
import qualified Parun.Play.Search.Rollout as Rollout
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Play.Search.Step as Step
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Label as Label
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Placement as Placement
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.Program as Program
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SearchMethod as SearchMethod
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Visibility as Visibility
import qualified Parun.Types.Weights as Weights
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone

spec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry =
  Spec.describe s "Search" $ do
    Spec.it s "CR 601.2g the search bot with a Plains, an Island and a Forest casts Volunteer Militia tapping the Plains alone, and taps nothing for mana at priority, flat or by an information-set tree" $ do
      gs <- militiaOnThreeLands s registry
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 1000, SearchBudget.prompts = 14, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
      flatly <- traverse (alicesTurn s "Volunteer Militia" (budget SearchMethod.Flat) gs) [1 .. 4]
      Spec.assertEqWith s "the Militia cast, one land tapped at most, in every seed, flat" flatly (Just (True, 1) <$ flatly)
      treed <- traverse (alicesTurn s "Volunteer Militia" (budget SearchMethod.InformationSet) gs) [1 .. 4]
      Spec.assertEqWith s "the Militia cast, one land tapped at most, in every seed, by the tree" treed (Just (True, 1) <$ treed)

    Spec.it s "CR 117.3d the search bot passes in its end step rather than activate Drudge Skeletons' regeneration for nothing, flat or by an information-set tree" $ do
      asked <- atEndWith s registry ["Swamp", "Drudge Skeletons"]
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 0, SearchBudget.prompts = 14, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
      Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
        taken <- traverse (searchedAt s (budget method) Weights.neutral asked) [1 .. 8]
        Spec.assertEqWith s ("a pass in every seed, " <> show method) taken (Action.Pass <$ taken)

    Spec.it s "CR 118.5 a playout activates Hopping Automaton's {0} ability, or Crypt Rats' {X} with no Swamp, at most once a turn"
      . Foldable.for_ ["Hopping Automaton", "Crypt Rats"]
      $ \name -> do
        asked <- atEndWith s registry [name]
        Foldable.for_ [Playout.Greedy, Playout.Tactical] $ \playout -> do
          counts <- traverse (activationsIn s playout (Asked.game asked)) [1 .. 16]
          Spec.assertEqWith s (name <> " activated once at most, and once in some seed, " <> show playout) (Foldable.maximum (0 : counts)) 1

    Spec.it s "CR 107.3a the search bot with two Swamps, having activated Crypt Rats for X = 0, searches it again for X = 1 and 2 alone, and not at all with no Swamp" $ do
      let valued asked action = Set.fromList $ do
            (_, line) <- Aim.aimed S.alice (Asked.game asked) action
            Step.Valued _ value <- foldMap NonEmpty.toList line
            pure value
          offered asked = case Asked.prompt asked of
            Prompt.ChooseAction _ pid menu -> (filter isActivation menu, filter isActivation (Choices.options Visibility.Visible pid (Asked.game asked) menu))
            _ -> ([], [])
      rich <- atEndWith s registry ["Swamp", "Swamp", "Crypt Rats"]
      Spec.assertEqWith s "0, 1 and 2 at first" (fmap (valued rich) (snd (offered rich))) [Set.fromList [0, 1, 2]]
      richAgain <- activatedForNothing s rich
      Spec.assertEqWith s "1 and 2 the second time" (fmap (valued richAgain) (snd (offered richAgain))) [Set.fromList [1, 2]]
      poor <- atEndWith s registry ["Crypt Rats"]
      Spec.assertEqWith s "with no Swamp, searched at first" (Foldable.length (snd (offered poor))) 1
      poorAgain <- activatedForNothing s poor
      let (legal, sought) = offered poorAgain
      Spec.assertEqWith s "then offered by the rules" (Foldable.length legal) 1
      Spec.assertEqWith s "and not searched" sought []

    Spec.it s "CR 514.2 the search bot passes in its end step rather than tap its creatures to pump Llanowar Behemoth until end of turn, a playout cut off within the turn, flat or by an information-set tree" $ do
      asked <- atEndWith s registry ["Llanowar Behemoth", "Grizzly Bears"]
      let budget method = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 0, SearchBudget.prompts = 4, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Random, SearchBudget.mistakes = 0, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
      Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
        taken <- traverse (searchedAt s (budget method) Weights.neutral asked) [1 .. 8]
        Spec.assertEqWith s ("a pass in every seed, " <> show method) taken (Action.Pass <$ taken)

    Spec.it s "CR 514.2 the search bot with two Mountains passes in Bob's draw step rather than pump Weaselback Redcap until end of turn, flat or by an information-set tree" $ do
      asked <- besideAttackers s registry "Weaselback Redcap" ["Mountain", "Mountain"] ["Grizzly Bears", "Grizzly Bears"]
      case Asked.prompt asked of
        Prompt.ChooseAction _ _ menu -> Spec.assertEqWith s "the pump offered by the rules" (Foldable.length (filter isActivation menu)) 1
        _ -> Spec.assertFailure s "no priority decision"
      Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
        taken <- traverse (searchedAt s PlayOptions.budget {SearchBudget.method = method} Weights.neutral asked) [1 .. 8]
        Spec.assertEqWith s ("a pass in every seed, " <> show method) taken (Action.Pass <$ taken)

    Spec.it s "the search bot keeps Moment of Triumph rather than cast it for 2 life alone, and casts it on its Grizzly Bears blocking a Hill Giant, flat or by an information-set tree" $ do
      let bears = ["Grizzly Bears"]
          main hers = pumping s registry "Moment of Triumph" S.alice S.precombatMain hers bears (\_ _ gs -> gs)
      resting <- main bears
      alone <- main []
      blocking <- pumping s registry "Moment of Triumph" S.bob (Phase.Combat CombatStep.DeclareBlockers) bears ["Hill Giant"] (flip (fighting S.alice))
      Foldable.for_ ((,) <$> [SearchMethod.Flat, SearchMethod.InformationSet] <*> [2, 8]) $ \(method, samples) -> do
        let deciding asked = traverse (searchedAt s PlayOptions.budget {SearchBudget.method = method, SearchBudget.samples = samples} Weights.neutral asked) [1 .. 8]
        kept <- traverse deciding [alone, resting]
        Spec.assertEqWith s ("a pass in every seed, without a creature and with, " <> show (method, samples)) kept (fmap (Action.Pass <$) kept)
        used <- deciding blocking
        Spec.assertBool s (Foldable.all isCast used) ("cast in every seed, " <> show (method, samples))

    Spec.it s "a pump spell squanders its card where it helps no creature of its caster's" $ do
      let moment = "Moment of Triumph"
          combat = Phase.Combat
          still _ _ gs = gs
          attacking = fighting S.bob
          attacked mine his = fighting S.alice his mine
          unblocked life _ his = withLife life . fighting S.alice his []
          again gs = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.remaining = Seq.singleton (combat CombatStep.CombatDamage)}}
          -- What is cast in which phase, how the board stands, and
          -- whether the card is squandered whatever the target, on
          -- Alice's Grizzly Bears and on Bob's.
          table =
            [ ("no creature fighting", moment, S.precombatMain, still, (True, True, True)),
              ("at 5 life, nothing coming", moment, S.precombatMain, \_ _ -> withLife 5, (True, True, True)),
              ("hers attacking", moment, combat CombatStep.DeclareAttackers, \mine _ -> attacking mine [], (False, False, True)),
              ("hers blocking", moment, combat CombatStep.DeclareBlockers, attacked, (False, False, True)),
              ("CR 510.3 damage dealt", moment, combat CombatStep.CombatDamage, attacked, (True, True, True)),
              ("CR 510.4 a second damage step to come", moment, combat CombatStep.CombatDamage, \mine his -> again . attacked mine his, (False, False, True)),
              ("his attacking her, 6 life left", moment, combat CombatStep.DeclareAttackers, unblocked 8, (True, True, True)),
              ("his attacking her, 5 life left", moment, combat CombatStep.DeclareAttackers, unblocked 7, (False, False, False)),
              ("Giant Growth, his attacking her, 5 life left", "Giant Growth", combat CombatStep.DeclareAttackers, unblocked 7, (True, True, True)),
              ("Giant Growth, no creature fighting", "Giant Growth", S.precombatMain, still, (True, True, True)),
              ("CR 307.1 Monstrous Growth, a sorcery", "Monstrous Growth", S.precombatMain, still, (False, False, True)),
              ("CR 307.1 Monstrous Growth after combat", "Monstrous Growth", Phase.PostcombatMain, still, (True, True, True)),
              ("CR 702.7a Zealous Strike, first strike too, no creature fighting", "Zealous Strike", S.precombatMain, still, (True, True, True)),
              ("CR 702.4a Uncaged Fury, double strike too, no creature fighting", "Uncaged Fury", S.precombatMain, still, (True, True, True)),
              ("CR 702.19a Colossal Might, trample too, no creature fighting", "Colossal Might", S.precombatMain, still, (True, True, True)),
              ("Colossal Might, hers attacking", "Colossal Might", combat CombatStep.DeclareAttackers, \mine _ -> attacking mine [], (False, False, True)),
              ("CR 702.17b Gift of Strength, reach to block with", "Gift of Strength", S.precombatMain, still, (False, False, False)),
              ("CR 702.85a Violent Outburst, which cascades", "Violent Outburst", S.precombatMain, still, (False, False, False)),
              ("CR 702.27a Elvish Fury, which may be bought back", "Elvish Fury", S.precombatMain, still, (False, False, False)),
              ("CR 603.2 Lumaret's Favor, which triggers when cast", "Lumaret's Favor", S.precombatMain, still, (False, False, False)),
              ("CR 702.34a Giant Growth from a graveyard", "Giant Growth", S.precombatMain, \_ _ gs -> gs {GameState.objects = fmap (\object -> if Object.zone object == Zone.Hand then object {Object.zone = Zone.Graveyard} else object) (GameState.objects gs)}, (False, False, False)),
              ("CR 601.3 Warrior's Stand, castable only when attacked", "Warrior's Stand", S.precombatMain, still, (False, False, False)),
              ("CR 716.3d Shield's Might, Garenbrig Carver to cast later", "Garenbrig Carver", S.precombatMain, still, (False, False, False)),
              ("Glorious Charge, no creature fighting", "Glorious Charge", S.precombatMain, still, (True, True, True)),
              ("Glorious Charge, hers attacking", "Glorious Charge", combat CombatStep.DeclareAttackers, \mine _ -> attacking mine [], (False, False, False)),
              ("Shock, no pump", "Shock", S.precombatMain, still, (False, False, False))
            ]
      Foldable.for_ table $ \(what, name, phase, change, expected) -> do
        gs <- fmap Asked.game (pumping s registry name S.alice phase ["Grizzly Bears"] ["Grizzly Bears"] change)
        let at pid = [Step.Targeted (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (Set.fromList (fmap Recipient.ToCreature (creaturesOf pid gs))))]
            judged steps = fmap (\action -> Choices.squanders S.alice gs action steps) (castsInHand gs)
        Spec.assertEqWith s what (judged [], judged (at S.alice), judged (at S.bob)) (let (whatever, hers, his) = expected in ([whatever], [hers], [his]))
        Spec.assertEqWith s (what <> ", searched whatever the target") (Choices.options Visibility.Visible S.alice gs (castsInHand gs)) (let (whatever, _, _) = expected in if whatever then [] else castsInHand gs)

    Spec.it s "CR 700.2a a modal spell squanders its card by a pump mode of no use, and not by another mode" $ do
      let combat = Phase.Combat
          still _ _ gs = gs
          attacking mine _ = fighting S.bob mine []
          -- What is cast in which phase, how the board stands, the lines
          -- searched: each its modes chosen, if asked, and its creatures
          -- targeted, if any, True for Alice's.
          table :: [(String, String, Phase.Phase, [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState, [(Maybe [Natural.Natural], [Bool])])]
          table =
            [ ("Mouser Attack! before attackers", "Mouser Attack!", combat CombatStep.BeginningOfCombat, still, [(Just [0], [])]),
              ("Mouser Attack!, hers attacking", "Mouser Attack!", combat CombatStep.DeclareAttackers, attacking, [(Just [0], []), (Just [1], [True])]),
              ("CR 700.2a Perils of the Past, no artifact to destroy, before attackers", "Perils of the Past", combat CombatStep.BeginningOfCombat, still, []),
              ("Perils of the Past, hers attacking", "Perils of the Past", combat CombatStep.DeclareAttackers, attacking, [(Nothing, [True])])
            ]
      Foldable.for_ table $ \(what, name, phase, change, expected) -> do
        gs <- fmap Asked.game (pumping s registry name S.alice phase ["Grizzly Bears"] ["Grizzly Bears"] change)
        let modesOf step = case step of
              Step.Moded modes -> Just (fmap ModeIndex.unwrap (Foldable.toList modes))
              _ -> Nothing
            aimedAt step = case step of
              Step.Targeted targets -> Maybe.mapMaybe Recipient.objectOf (foldMap Set.toList targets)
              _ -> []
            told line = (Maybe.listToMaybe (Maybe.mapMaybe modesOf line), fmap (\oid -> Projection.View.controllerOf oid gs == Just S.alice) (foldMap aimedAt line))
            lines' = foldMap (\action -> Aim.onward S.alice (Aim.MkAiming gs action [] []) gs) (castsInHand gs)
        Spec.assertEqWith s what (List.sort (fmap (told . NonEmpty.toList) lines')) expected

    Spec.it s "CR 514.2 the search bot in Bob's draw step passes rather than show a pump of its Mutant Town Musicians before he attacks, flat or by an information-set tree"
      . Foldable.for_
        [ ("CR 702.7a first strike too", "Zealous Strike", [SearchMethod.Flat, SearchMethod.InformationSet]),
          -- The tree may cast it for its hexproof, a mode not judged.
          ("CR 601.2b a mode chosen", "Family Reunion", [SearchMethod.Flat]),
          ("CR 700.2a its one legal mode", "Perils of the Past", [SearchMethod.Flat, SearchMethod.InformationSet])
        ]
      $ \(what, card, methods) -> do
        asked <- pumping s registry card S.bob (Phase.Beginning BeginningStep.DrawStep) ["Mutant Town Musicians"] ["Primordial Pachyderm"] (\_ _ gs -> gs)
        case Asked.prompt asked of
          Prompt.ChooseAction _ _ menu -> Spec.assertEqWith s (card <> " offered by the rules") (Foldable.length (filter isCast menu)) 1
          _ -> Spec.assertFailure s "no priority decision"
        Foldable.for_ methods $ \method -> do
          taken <- traverse (searchedAt s PlayOptions.budget {SearchBudget.method = method} Weights.neutral asked) [1 .. 8]
          Spec.assertEqWith s ("a pass in every seed, " <> what <> ", " <> card <> ", " <> show method) taken (Action.Pass <$ taken)

    Spec.it s "CR 601.2c Tandem Tactics squanders its card aimed at nothing" $ do
      gs <- fmap Asked.game (pumping s registry "Tandem Tactics" S.alice (Phase.Combat CombatStep.DeclareAttackers) ["Grizzly Bears"] [] (\mine _ -> fighting S.bob mine []))
      let announced = do
            (_, line) <- foldMap (Aim.aimed S.alice gs) (castsInHand gs)
            Step.Announced counts <- foldMap NonEmpty.toList line
            pure (Foldable.sum counts)
      Spec.assertEqWith s "the numbers of targets of the lines searched" announced [1]

    Spec.it s "CR 601.2c a pump spell's targets searched past its announcement are its caster's creatures it would help" $ do
      gs <- fmap Asked.game (pumping s registry "Moment of Triumph" S.alice (Phase.Combat CombatStep.DeclareAttackers) ["Grizzly Bears"] ["Grizzly Bears"] (\mine _ -> fighting S.bob mine []))
      let lines' = foldMap (\action -> Aim.onward S.alice (Aim.MkAiming gs action [] []) gs) (castsInHand gs)
      Spec.assertEqWith s "the lines left" lines' [pure (Step.Targeted (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (Set.fromList (fmap Recipient.ToCreature (creaturesOf S.alice gs)))))]

    Spec.it s "CR 117.1a a pump spell answers what may harm its caster's creature or kill its caster" $ do
      let atBears mine = Just (Recipient.ToCreature <$> mine)
          atHer _ = Just [Recipient.ToPlayer S.alice]
          table :: [(String, String, [ObjectId.ObjectId] -> Maybe [Recipient.Recipient], Integer, Bool)]
          table =
            [ ("Shock at her Bears", "Shock", atBears, 20, False),
              ("Shock at her, 6 life left", "Shock", atHer, 8, True),
              ("Shock at her, 5 life left", "Shock", atHer, 7, False),
              ("CR 107.3 Blaze at her, for an X", "Blaze", atHer, 20, False),
              ("Pyroclasm", "Pyroclasm", const Nothing, 20, False),
              ("Divination", "Divination", const Nothing, 20, True),
              ("Hill Giant", "Hill Giant", const Nothing, 20, True)
            ]
      Foldable.for_ table $ \(what, name, target, life, expected) -> do
        printing <- S.printingOf s registry name
        gs <- fmap Asked.game . pumping s registry "Moment of Triumph" S.alice S.precombatMain ["Grizzly Bears"] [] $ \mine _ gs ->
          let (oid, stacked) = S.spellOnStack printing S.bob gs
              bound = Binding.fromChoices (foldMap (Map.singleton (SlotName.MkSlotName (Text.pack "target")) . Set.fromList) (target mine)) Nothing (Seq.singleton (ModeIndex.MkModeIndex 0))
           in withLife life stacked {GameState.objects = Map.adjust (\object -> object {Object.bindings = bound}) oid (GameState.objects stacked)}
        Spec.assertEqWith s what (fmap (\action -> Choices.squanders S.alice gs action []) (castsInHand gs)) [expected]

    Spec.it s "a pump is premature while what it pumps neither attacks nor blocks, unless waiting would lose it something" $ do
      let judged name others change = do
            asked <- besideAttackers s registry name others ["Grizzly Bears"]
            let gs = Asked.game asked
                his = filter (\oid -> Projection.View.controllerOf oid gs == Just S.bob) (Set.toList (GameState.battlefield gs))
            pure $ case Asked.prompt asked of
              Prompt.ChooseAction _ pid menu -> do
                action@(Action.Activate mine _) <- menu
                attacker <- his
                pure (Choices.premature Visibility.Obscured pid (change mine attacker gs) action)
              _ -> []
          still _ _ gs = gs
          turned f gs = gs {GameState.turn = f (GameState.turn gs)}
          fought attacker blockers = turned (\turn -> turn {TurnRegisters.combat = (TurnRegisters.combat turn) {Combat.attackers = Map.singleton attacker (AttackTarget.OfPlayer S.bob), Combat.blockers = Map.singleton attacker (Set.fromList blockers)}})
          red = Mana.MkMana [ManaUnit.plain (ManaType.Colored Color.Red)]
          two = replicate 2 "Mountain"
          table =
            [ ("Weaselback Redcap at rest", "Weaselback Redcap", two, still, True),
              ("the Redcap attacking", "Weaselback Redcap", two, \mine _ -> fought mine [], False),
              ("the Redcap blocking", "Weaselback Redcap", two, \mine his -> fought his [mine], False),
              ("the Redcap beside another's attack", "Weaselback Redcap", two, \_ his -> fought his [], True),
              ("CR 405.1 an object on the stack", "Weaselback Redcap", two, \_ his -> turned (\turn -> turn {TurnRegisters.stack = [his]}), False),
              ("CR 500.5 mana in the pool", "Weaselback Redcap", two, \_ _ gs -> gs {GameState.manaPool = Map.singleton S.alice red}, False),
              ("CR 500.5 mana in Bob's pool", "Weaselback Redcap", two, \_ _ gs -> gs {GameState.manaPool = Map.singleton S.bob red}, True),
              ("Leonin Sun Standard, no creature fighting", "Leonin Sun Standard", ["Plains", "Plains"], still, True),
              ("the Standard, a creature attacking", "Leonin Sun Standard", ["Plains", "Plains"], \_ his -> fought his [], False),
              ("CR 602.5b Kraven's Cats, once each turn", "Kraven's Cats", replicate 3 "Forest", still, True),
              ("CR 602.5b Atarka Beastbreaker, only at 8 total power", "Atarka Beastbreaker", "Craw Wurm" : replicate 5 "Forest", still, False),
              ("Llanowar Behemoth, a creature tapped", "Llanowar Behemoth", [], still, False),
              ("CR 702.7a Kessig Wolf, first strike alone", "Kessig Wolf", two, still, True),
              ("Flowstone Shambler, a toughness lowered", "Flowstone Shambler", two, still, False),
              ("CR 701.19a Drudge Skeletons, no pump", "Drudge Skeletons", ["Swamp"], still, False)
            ]
      Foldable.for_ table $ \(what, name, others, change, expected) -> do
        found <- judged name others change
        Spec.assertEqWith s what found [expected]

    Spec.it s "the search bot in its own upkeep or draw step passes rather than put Tiger Claws on its Horned Troll or regenerate it, and has the Claws on the battlefield by the end of the turn, flat or by an information-set tree" $ do
      let budget method = PlayOptions.budget {SearchBudget.method = method}
      Foldable.for_ [BeginningStep.Upkeep, BeginningStep.DrawStep] $ \step -> do
        asked <- beginning s registry step ["Tiger Claws"] ("Horned Troll" : replicate 3 "Forest")
        case Asked.prompt asked of
          Prompt.ChooseAction _ _ menu -> Spec.assertEqWith s "the Claws and the regeneration offered by the rules" (Foldable.length (filter isCast menu), Foldable.length (filter isActivation menu)) (1, 1)
          _ -> Spec.assertFailure s "no priority decision"
        Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
          taken <- traverse (searchedAt s (budget method) Weights.neutral asked) [1 .. 8]
          Spec.assertEqWith s ("a pass in every seed, " <> show (step, method)) taken (Action.Pass <$ taken)
          Monad.when (step == BeginningStep.Upkeep) $ do
            played <- traverse (alicesTurn s "Tiger Claws" (budget method) (Asked.game asked)) [1, 2]
            Spec.assertEqWith s ("the Claws on the battlefield, three lands tapped, in every seed, " <> show method) played (Just (True, 3) <$ played)

    Spec.it s "CR 702.29e the search bot in its upkeep passes rather than mountaincycle Zog, Triceraton Castaway, flat or by an information-set tree" $ do
      let library = Seq.fromList (fmap S.cardSetup ("Mountain" : replicate 9 "Craw Wurm"))
          alice = (S.battlefield S.alice (fmap S.cardSetup ["Mountain", "Mountain"])) {Seat.hand = Seq.singleton (S.cardSetup "Zog, Triceraton Castaway"), Seat.library = library}
          bob = (S.battlefield S.bob []) {Seat.library = library}
      built <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice (Phase.Beginning BeginningStep.Upkeep))
      asked <- alicesPriority s (onTurnThree built)
      case Asked.prompt asked of
        Prompt.ChooseAction _ _ menu -> Spec.assertEqWith s "the cycling offered by the rules" (Foldable.length (filter isActivation menu)) 1
        _ -> Spec.assertFailure s "no priority decision"
      Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
        taken <- traverse (searchedAt s PlayOptions.budget {SearchBudget.method = method} Weights.neutral asked) [1 .. 8]
        Spec.assertEqWith s ("a pass in every seed, " <> show method) taken (Action.Pass <$ taken)

    Spec.it s "CR 701.24a the search bot in its upkeep sacrifices Evolving Wilds to shuffle away a Swamp it remembers on top of its library, and passes where it remembers nothing, flat or by an information-set tree" $ do
      let library = Seq.fromList (fmap S.cardSetup ("Swamp" : "Mountain" : replicate 12 "Lightning Bolt"))
          alice = (S.battlefield S.alice (fmap S.cardSetup ["Evolving Wilds", "Mountain"])) {Seat.library = library}
          bob = (S.battlefield S.bob []) {Seat.life = 3, Seat.library = Seq.fromList (replicate 5 (S.cardSetup "Forest"))}
      built <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice (Phase.Beginning BeginningStep.Upkeep))
      let gs = onTurnThree built
      asked <- alicesPriority s gs
      let remembers = Maybe.fromMaybe Sample.blank $ do
            top <- Engine.Game.topOf Zone.Library S.alice gs
            printing <- flip Sample.printingOf gs =<< Engine.Game.lookupObject top gs
            pure Sample.blank {Sample.remembered = Map.singleton top (S.alice, Zone.Library, printing)}
      Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
        let taken memory = traverse (searchedWith s memory PlayOptions.budget {SearchBudget.method = method} Weights.neutral asked) [1 .. 8]
        shuffled <- taken remembers
        Spec.assertBool s (Foldable.all isActivation shuffled) ("the Wilds sacrificed in every seed, " <> show method <> ": " <> show shuffled)
        waited <- taken Sample.blank
        Spec.assertEqWith s ("a pass in every seed, " <> show method) waited (Action.Pass <$ waited)

    Spec.it s "an action in its player's own upkeep or draw step is premature where their main phase would offer it, unless waiting would lose it something" $ do
      let judged top step hand permanents change = do
            asked <- beginning s registry step hand permanents
            pure $ case Asked.prompt asked of
              Prompt.ChooseAction _ pid menu -> fmap (Choices.premature top pid (change (Asked.game asked))) (filter (\action -> isCast action || isActivation action) menu)
              _ -> []
          turned f gs = gs {GameState.turn = f (GameState.turn gs)}
          green = Mana.MkMana [ManaUnit.plain (ManaType.Colored Color.Green)]
          upkeep = BeginningStep.Upkeep
          draw = BeginningStep.DrawStep
          unknown = Visibility.Obscured
          known = Visibility.Visible
          table =
            [ ("Shock in the upkeep", unknown, upkeep, ["Shock"], ["Mountain"], id, True),
              ("Shock in the draw step", unknown, draw, ["Shock"], ["Mountain"], id, True),
              ("Shock in Bob's upkeep", unknown, upkeep, ["Shock"], ["Mountain"], turned (\turn -> turn {TurnRegisters.activePlayer = S.bob}), False),
              ("Shock in the main phase", unknown, upkeep, ["Shock"], ["Mountain"], turned (\turn -> turn {TurnRegisters.phase = Phase.PrecombatMain}), False),
              ("CR 405.1 Shock, an object on the stack", unknown, upkeep, ["Shock"], ["Mountain"], \gs -> turned (\turn -> turn {TurnRegisters.stack = take 1 (Set.toList (GameState.battlefield gs))}) gs, False),
              ("CR 500.5 Shock, mana in the pool", unknown, upkeep, ["Shock"], ["Mountain"], \gs -> gs {GameState.manaPool = Map.singleton S.alice green}, False),
              ("CR 104.3c Shock in the upkeep, no card to draw", unknown, upkeep, ["Shock"], ["Mountain"], \gs -> gs {GameState.library = Map.insert S.alice Seq.empty (GameState.library gs)}, False),
              ("Shock in the draw step, no card left", unknown, draw, ["Shock"], ["Mountain"], \gs -> gs {GameState.library = Map.insert S.alice Seq.empty (GameState.library gs)}, True),
              ("CR 701.19a Horned Troll", unknown, upkeep, [], ["Horned Troll", "Forest"], id, True),
              ("CR 701.23a Worldly Tutor before the draw", unknown, upkeep, ["Worldly Tutor"], ["Forest"], id, False),
              ("Worldly Tutor after it", unknown, draw, ["Worldly Tutor"], ["Forest"], id, True),
              ("Vampiric Tutor before the draw", unknown, upkeep, ["Vampiric Tutor"], ["Swamp"], id, False),
              ("CR 702.29e mountaincycling before an unknown draw", unknown, upkeep, ["Zog, Triceraton Castaway"], ["Mountain", "Mountain"], id, True),
              ("CR 702.29e mountaincycling before a known draw", known, upkeep, ["Zog, Triceraton Castaway"], ["Mountain", "Mountain"], id, False),
              ("mountaincycling after it", known, draw, ["Zog, Triceraton Castaway"], ["Mountain", "Mountain"], id, True),
              ("CR 701.24a Soldier of Fortune before an unknown draw", unknown, upkeep, [], ["Soldier of Fortune", "Mountain"], id, True),
              ("CR 701.24a Soldier of Fortune before a known draw", known, upkeep, [], ["Soldier of Fortune", "Mountain"], id, False),
              ("CR 701.22a Crystal Ball before the draw", unknown, upkeep, [], ["Crystal Ball", "Forest"], id, False),
              ("CR 602.5b Augur il-Vec, only in the upkeep", unknown, upkeep, [], ["Augur il-Vec"], id, False)
            ]
      Foldable.for_ table $ \(what, top, step, hand, permanents, change, expected) -> do
        found <- judged top step hand permanents change
        Spec.assertEqWith s what found [expected]

    Spec.it s "CR 117.3d the search bot holding Counterspell passes rather than counter its own Boomerang aimed at Bob's Grizzly Bears, making a mistake at no decision or at every one, flat or by an information-set tree" $ do
      asked <- ownSpellOnStack s registry
      Foldable.for_
        ( do
            m <- [0, 100]
            method <- [SearchMethod.Flat, SearchMethod.InformationSet]
            pure (m, method)
        )
        $ \(mistakes, method) -> do
          let budget = SearchBudget.MkSearchBudget {SearchBudget.samples = 2, SearchBudget.turns = 0, SearchBudget.prompts = 14, SearchBudget.candidates = 0, SearchBudget.playout = Playout.Polar, SearchBudget.mistakes = mistakes, SearchBudget.margin = 0, SearchBudget.finals = 0, SearchBudget.method = method}
          taken <- traverse (searchedAt s budget Weights.neutral asked) [1 .. 8]
          Spec.assertEqWith s ("a pass in every seed, " <> show (mistakes, method)) taken (Action.Pass <$ taken)

    Spec.it s "CR 117.3d the search bot passes in its first main phase rather than pump Flowstone Shambler, a lucky playout short of the margin, flat or by an information-set tree" $ do
      asked <- flowstoneShambler s registry
      taken <- traverse (searchedAt s (convinced SearchMethod.Flat) Weights.neutral asked) [1 .. 8]
      Spec.assertEqWith s "a pass in every seed, at parun play's budget" taken (Action.Pass <$ taken)
      -- Playouts whose combat is random, so that luck alone favours the pump.
      Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
        lucky <- traverse (searchedAt s (convinced method) {SearchBudget.playout = Playout.Polar, SearchBudget.finals = 0, SearchBudget.samples = 6, SearchBudget.margin = 2} Weights.neutral asked) [1 .. 8]
        Spec.assertEqWith s ("a pass in every seed, combat random, " <> show method) lucky (Action.Pass <$ lucky)

    Spec.it s "the search bot with two lands and no other spell casts Talisman of Hierarchy, not Lotus Petal, in its last main phase, flat or by an information-set tree" $ do
      let budget method = PlayOptions.budget {SearchBudget.method = method}
      rock <- holdingAfterCombat s registry "Talisman of Hierarchy" "Plains"
      petal <- holdingAfterCombat s registry "Lotus Petal" "Plains"
      Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
        taken <- traverse (searchedAt s (budget method) Weights.neutral rock) [1 .. 8]
        Spec.assertBool s (Foldable.all isCast taken) ("the Talisman cast in every seed, " <> show method <> ": " <> show taken)
        kept <- traverse (searchedAt s (budget method) Weights.neutral petal) [1 .. 8]
        Spec.assertEqWith s ("the Petal kept in every seed, " <> show method) kept (Action.Pass <$ kept)

    Spec.it s "CR 510.2 the search bot with three Mountains casts Gastal Thrillroller before combat, a playout reaching the damage of its attack, flat or by an information-set tree" $ do
      asked <- alicesPriority s =<< castingAtLife s registry ["Gastal Thrillroller"] (replicate 3 "Mountain") ["Plains", "Plains"] 20
      Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
        taken <- traverse (searchedAt s PlayOptions.budget {SearchBudget.method = method} Weights.neutral asked) [1 .. 12]
        Spec.assertBool s (Foldable.all isCast taken) ("the Thrillroller cast in every seed, " <> show method <> ": " <> show taken)

    Spec.it s "CR 305.1 the search bot begins its turn with a Mountain in hand and has it on the battlefield by the end of the turn, flat or by an information-set tree" $ do
      gs <- castingAtLife s registry ["Mountain"] [] ["Plains", "Plains"] 20
      Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
        played <- traverse (alicesTurn s "Mountain" PlayOptions.budget {SearchBudget.method = method} gs) [1 .. 8]
        Spec.assertEqWith s ("the Mountain on the battlefield in every seed, " <> show method) (fmap (fmap fst) played) (Just True <$ played)

    Spec.it s "CR 601.2g the search bot with three lands of two colors casts Fearless Swashbuckler in its last main phase, and has it on the battlefield by the end of a turn begun with it in hand, flat or by an information-set tree" $ do
      let budget method = PlayOptions.budget {SearchBudget.method = method}
          swashbuckling lands = holding s registry "Fearless Swashbuckler" lands "Island"
      after <- swashbuckling ["Riverpyre Verge", "Riverpyre Verge", "Spirebluff Canal"] Phase.PostcombatMain
      -- Blue from all three Canals pays no {R}, so each color matters.
      before <- swashbuckling (replicate 3 "Spirebluff Canal") S.precombatMain
      Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
        taken <- traverse (searchedAt s (budget method) Weights.neutral after) [1 .. 16]
        Spec.assertBool s (Foldable.all isCast taken) ("the Swashbuckler cast in every seed, " <> show method <> ": " <> show taken)
        played <- traverse (alicesTurn s "Fearless Swashbuckler" (budget method) (Asked.game before)) [1 .. 8]
        Spec.assertEqWith s ("the Swashbuckler on the battlefield, three lands tapped, in every seed, " <> show method) played (Just (True, 3) <$ played)

    Spec.it s "CR 601.2g the search bot and a playout tap no more lands than a spell costs, a one-color land before a two-color one, and a creature last"
      . Foldable.for_
        [ -- Blue from both Seas would leave the {B} to a third land.
          ("Barrow Naughty", ["Underground Sea", "Underground Sea", "Island"], ["Island", "Underground Sea"]),
          ("Snaremaster Sprite", ["Underground Sea", "Island"], ["Island"]),
          -- The Dryad could attack or block.
          ("Elvish Mystic", ["Dryad Arbor", "Savannah"], ["Savannah"])
        ]
      $ \(card, lands, expected) -> do
        gs <- castingAtLife s registry [card] lands [] 20
        Foldable.for_ [True, False] $ \seated -> do
          paid <- traverse (castPaid s seated gs) [1 .. 16]
          Spec.assertEqWith s ("the lands tapped for " <> card <> " in every seed, " <> (if seated then "the search bot's seat" else "a playout")) (fmap (fmap tappedLands) paid) (Just (fmap (Set.singleton . CardName.MkCardName . Text.pack) expected) <$ paid)

    Spec.it s "CR 602.2b paying a mana ability's own cost, the search bot and a playout keep the mana the spell needs: Boulderfall beside Nykthos, Shrine to Nyx, Sprouting Thrinax beside Rakdos Signet"
      . Foldable.for_
        [ ("Boulderfall", ["Mountain", "Mountain", "Nykthos, Shrine to Nyx", "Forest", "Forest", "Forest", "Arbor Colossus", "Kalonian Tusker"]),
          -- Nykthos adds more than its {2} and the spell's cost together.
          ("Nessian Game Warden", ["Mountain", "Nykthos, Shrine to Nyx", "Forest", "Arbor Colossus", "Arbor Colossus", "Kalonian Tusker"]),
          ("Sprouting Thrinax", ["Forest", "Rakdos Signet", "Island"])
        ]
      $ \(card, permanents) -> do
        gs <- castingAtLife s registry [card] permanents [] 20
        Foldable.for_ [True, False] $ \seated -> do
          paid <- traverse (castPaid s seated gs) [1 .. 16]
          Spec.assertEqWith s (card <> " on the stack in every seed, " <> (if seated then "the search bot's seat" else "a playout")) (fmap Maybe.isJust paid) (True <$ paid)

    Spec.it s "CR 118.3 paying for Shivan Gorge's {2}{R}, {T} ability, the search bot and a playout tap its three Mountains and not the Gorge for mana" $ do
      gs <- castingAtLife s registry [] ["Shivan Gorge", "Mountain", "Mountain", "Mountain"] [] 20
      Foldable.for_ [True, False] $ \seated -> do
        paid <- traverse (castPaid s seated gs) [1 .. 16]
        Spec.assertEqWith s ("the ability on the stack in every seed, " <> (if seated then "the search bot's seat" else "a playout")) (fmap Maybe.isJust paid) (True <$ paid)

    Spec.it s "CR 702.107a the search bot keeps its Salt Road Patrol untapped rather than outlast it before Bob's Summit Prowler and Glacial Stalker attack, and outlasts it before no creature, flat or by an information-set tree" $ do
      let budget method = PlayOptions.budget {SearchBudget.method = method}
      facing <- outlasting s registry ["Summit Prowler", "Glacial Stalker"]
      alone <- outlasting s registry []
      Foldable.for_ [SearchMethod.Flat, SearchMethod.InformationSet] $ \method -> do
        kept <- traverse (searchedAt s (budget method) Weights.neutral facing) [1 .. 8]
        Spec.assertEqWith s ("a pass in every seed, " <> show method) kept (Action.Pass <$ kept)
        taken <- traverse (searchedAt s (budget method) Weights.neutral alone) [1 .. 8]
        Spec.assertBool s (Foldable.all isActivation taken) ("outlasted in every seed, " <> show method <> ": " <> show taken)

    Spec.it s "CR 502.3 an activation exposes a creature it taps on its controller's own turn, before an opponent's creature: Salt Road Patrol's or Llanowar Behemoth's, not Icy Manipulator's" $ do
      let exposing permanents creatures active = do
            gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (S.battlefield S.alice (fmap (\name -> S.settled name name) permanents <> replicate 2 (S.cardSetup "Plains")) :| [S.battlefield S.bob (fmap (\name -> S.settled name name) creatures)]) S.alice Phase.PostcombatMain)
            asked <- alicesPriority s gs
            let world = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.activePlayer = active}}
            pure $ case Asked.prompt asked of
              Prompt.ChooseAction _ pid menu -> fmap (Choices.exposes pid world) (filter isActivation menu)
              _ -> []
      patrol <- exposing ["Salt Road Patrol"] ["Summit Prowler"] S.alice
      Spec.assertEqWith s "the Patrol tapping itself" patrol [True]
      behemoth <- exposing ["Llanowar Behemoth"] ["Summit Prowler"] S.alice
      Spec.assertEqWith s "the Behemoth tapping a creature" behemoth [True]
      icy <- exposing ["Icy Manipulator"] ["Summit Prowler"] S.alice
      Spec.assertEqWith s "the Manipulator, no creature" icy [False]
      unopposed <- exposing ["Salt Road Patrol"] ["Icy Manipulator"] S.alice
      Spec.assertEqWith s "the Patrol before no creature" unopposed [False]
      away <- exposing ["Salt Road Patrol"] ["Summit Prowler"] S.bob
      Spec.assertEqWith s "the Patrol on Bob's turn, untapping before his next" away [False]

-- Alice's board for casting a spell: `lands` on the battlefield and `hand`
-- in hand, Bob at `life` with `his` permanents, Alice holding priority.
castingAtLife :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> [String] -> [String] -> Integer -> m GameState.GameState
castingAtLife s registry hand lands his life = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice (fmap (\(n, name) -> S.settled ("hers" <> show n) name) (zip [1 :: Int ..] lands))) {Seat.hand = Seq.fromList (cards hand), Seat.library = Seq.fromList (cards (replicate 5 "Mountain"))}
      bob = (S.battlefield S.bob (fmap (\(n, name) -> S.settled ("his" <> show n) name) (zip [1 :: Int ..] his))) {Seat.life = life, Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)
  pure gs {GameState.turn = (GameState.turn gs) {TurnRegisters.priority = Just S.alice}}

-- Alice's board for Volunteer Militia: a Plains, an Island and a Forest
-- and the Militia in hand, Bob with no permanents, Alice holding priority.
militiaOnThreeLands :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
militiaOnThreeLands s registry = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice (cards ["Plains", "Island", "Forest"])) {Seat.hand = Seq.fromList (cards ["Volunteer Militia"]), Seat.library = Seq.fromList (cards (replicate 5 "Plains"))}
      bob = (S.battlefield S.bob []) {Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)
  pure gs {GameState.turn = (GameState.turn gs) {TurnRegisters.priority = Just S.alice}}

-- Alice's priority decision in her end step, `permanents` untapped and her
-- hand empty, Bob with no permanents, an activation offered: activating
-- changes nothing a playout scores.
atEndWith :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> m (Asked.Asked GameState.GameState Action.Action)
atEndWith s registry permanents = do
  let cards :: [String] -> [Placement.Placement]
      cards = fmap S.cardSetup
      alice = (S.battlefield S.alice (cards permanents)) {Seat.library = Seq.fromList (cards (replicate 5 "Swamp"))}
      bob = (S.battlefield S.bob []) {Seat.library = Seq.fromList (cards (replicate 5 "Forest"))}
  built <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice (Phase.Ending EndingStep.EndStep))
  let gs = built {GameState.turn = (GameState.turn built) {TurnRegisters.priority = Just S.alice}}
      first :: (Stack.HasCallStack) => Program.Program (Asked.Asked GameState.GameState) a -> m (Asked.Asked GameState.GameState Action.Action)
      first program = case program of
        Program.Then asked _ k
          | Prompt.Concede _ <- Asked.prompt asked -> first (k Concession.Continues)
          | Prompt.ChooseAction decider pid menu <- Asked.prompt asked,
            pid == S.alice,
            Foldable.any (\action -> case action of Action.Activate {} -> True; _ -> False) menu ->
              pure (Asked.MkAsked [] (Asked.game asked) (Prompt.ChooseAction decider pid menu))
        _ -> Spec.assertFailure s "Alice is asked to act, an activation offered"
  first (State.runStateT Engine.resumePriority gs)

-- Alice's priority decision in Bob's draw step, this permanent and these
-- others hers and these creatures his, all untapped.
besideAttackers :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> [String] -> [String] -> m (Asked.Asked GameState.GameState Action.Action)
besideAttackers s registry permanent others creatures = do
  let library = Seq.fromList (replicate 5 (S.cardSetup "Forest"))
      alice = (S.battlefield S.alice (S.settled "hers" permanent : fmap S.cardSetup others)) {Seat.library = library}
      bob = (S.battlefield S.bob (zipWith (\i name -> S.settled ("his" <> show i) name) [1 :: Int ..] creatures)) {Seat.library = library}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.bob (Phase.Beginning BeginningStep.DrawStep))
  alicesPriority s gs

-- The game numbered past its first turn, whose draw step is skipped (CR 103.8a).
onTurnThree :: GameState.GameState -> GameState.GameState
onTurnThree gs = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.turnNumber = 3}}

-- Alice's priority decision in this step of her own turn, these cards in her
-- hand and these permanents hers, untapped and settled, Bob with a Grizzly
-- Bears.
beginning :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> BeginningStep.BeginningStep -> [String] -> [String] -> m (Asked.Asked GameState.GameState Action.Action)
beginning s registry step hand permanents = do
  let library = Seq.fromList (replicate 5 (S.cardSetup "Forest"))
      alice = (S.battlefield S.alice (zipWith (\i name -> S.settled ("hers" <> show i) name) [1 :: Int ..] permanents)) {Seat.hand = Seq.fromList (fmap S.cardSetup hand), Seat.library = library}
      bob = (S.battlefield S.bob [S.settled "his" "Grizzly Bears"]) {Seat.library = library}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice (Phase.Beginning step))
  alicesPriority s gs

-- Alice's priority decision in this phase of `active`'s turn, this card in her
-- hand beside the lands to cast it, these creatures hers and these Bob's,
-- settled, the game changed first by their ids.
pumping :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> PlayerId.PlayerId -> Phase.Phase -> [String] -> [String] -> ([ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState) -> m (Asked.Asked GameState.GameState Action.Action)
pumping s registry card active phase hers his change = do
  let library = Seq.fromList (replicate 5 (S.cardSetup "Forest"))
      creatures side = zipWith (\i name -> S.settled (side <> show i) name) [1 :: Int ..]
      alice = (S.battlefield S.alice (creatures "hers" hers <> fmap S.cardSetup ["Plains", "Plains", "Forest", "Mountain"])) {Seat.hand = Seq.singleton (S.cardSetup card), Seat.library = library}
      bob = (S.battlefield S.bob (creatures "his" his)) {Seat.library = library}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) active phase)
  alicesPriority s (change (creaturesOf S.alice gs) (creaturesOf S.bob gs) gs)

-- The creatures a player controls.
creaturesOf :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
creaturesOf pid gs = filter (\oid -> Projection.View.controllerOf oid gs == Just pid && Set.member CardType.Creature (ProjectedCharacteristics.cardTypes (Projection.project oid gs))) (Set.toList (GameState.battlefield gs))

-- These creatures attacking that player, each blocked by these.
fighting :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
fighting defender attackers blockers gs =
  let turn = GameState.turn gs
      combat = (TurnRegisters.combat turn) {Combat.attackers = Map.fromList (fmap (\oid -> (oid, AttackTarget.OfPlayer defender)) attackers), Combat.blockers = Map.fromList (fmap (\oid -> (oid, Set.fromList blockers)) attackers)}
   in gs {GameState.turn = turn {TurnRegisters.combat = combat}}

-- Alice at this life total.
withLife :: Integer -> GameState.GameState -> GameState.GameState
withLife life gs = gs {GameState.players = Map.adjust (\player -> player {Player.life = life}) S.alice (GameState.players gs)}

-- Each card in Alice's hand cast face up, under its front face's name.
castsInHand :: GameState.GameState -> [Action.Action]
castsInHand gs = do
  oid <- foldMap Foldable.toList (Map.lookup S.alice (GameState.hand gs))
  face <- Foldable.toList (Engine.Game.faceOf oid gs)
  pure (Action.Cast oid (Face.name face) Facing.FaceUp)

-- The search bot's budget unless told otherwise, by `method`, with finals.
convinced :: SearchMethod.SearchMethod -> SearchBudget.SearchBudget
convinced method = PlayOptions.budget {SearchBudget.finals = 2, SearchBudget.method = method}

-- Alice's priority decision in her precombat main phase with Flowstone
-- Shambler, whose pump lowers its toughness and so is not 'Choices.premature',
-- an untapped Mountain and a Grizzly Bears, Bob with two Grizzly Bears.
flowstoneShambler :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (Asked.Asked GameState.GameState Action.Action)
flowstoneShambler s registry = do
  let alice = (S.battlefield S.alice [S.cardSetup "Mountain", S.settled "shambler" "Flowstone Shambler", S.settled "bears" "Grizzly Bears"]) {Seat.library = Seq.fromList (replicate 5 (S.cardSetup "Mountain"))}
      bob = (S.battlefield S.bob [S.settled "his" "Grizzly Bears", S.settled "other" "Grizzly Bears"]) {Seat.library = Seq.fromList (replicate 5 (S.cardSetup "Forest"))}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice S.precombatMain)
  alicesPriority s gs

-- 'holding' in her postcombat main phase, the last chance this turn to cast
-- it, two of `land` untapped.
holdingAfterCombat :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> String -> m (Asked.Asked GameState.GameState Action.Action)
holdingAfterCombat s registry card land = holding s registry card (replicate 2 land) land Phase.PostcombatMain

-- Alice's priority decision in `phase` of her turn, `lands` untapped and
-- `card` alone in hand, Bob with one of `land`, which fills both libraries.
holding :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> [String] -> String -> Phase.Phase -> m (Asked.Asked GameState.GameState Action.Action)
holding s registry card lands land phase = do
  let library = Seq.fromList (replicate 5 (S.cardSetup land))
      alice = (S.battlefield S.alice (fmap S.cardSetup lands)) {Seat.hand = Seq.singleton (S.cardSetup card), Seat.library = library}
      bob = (S.battlefield S.bob [S.cardSetup land]) {Seat.library = library}
  gs <- Staged.state <$> S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice phase)
  alicesPriority s gs

-- Alice's priority decision in her postcombat main phase at 17 life, a Salt
-- Road Patrol and two Plains untapped, her Sungrace Pegasus and Abzan Battle
-- Priest tapped and her hand empty, Bob with these creatures.
outlasting :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> m (Asked.Asked GameState.GameState Action.Action)
outlasting s registry creatures = do
  let library = Seq.fromList (replicate 5 (S.cardSetup "Plains"))
      settled name = S.settled name name
      alice = (S.battlefield S.alice (fmap settled ["Salt Road Patrol", "Sungrace Pegasus", "Abzan Battle Priest"] <> replicate 2 (S.cardSetup "Plains"))) {Seat.life = 17, Seat.library = library}
      bob = (S.battlefield S.bob (fmap settled creatures)) {Seat.library = library}
  built <- S.buildBoardOrFail s registry (S.board (alice :| [bob]) S.alice Phase.PostcombatMain)
  let gs = Staged.state built
      attacked = Maybe.mapMaybe (\name -> Map.lookup (Label.MkLabel (Text.pack name)) (Staged.objects built)) ["Sungrace Pegasus", "Abzan Battle Priest"]
  alicesPriority s gs {GameState.objects = Foldable.foldl' (flip (Map.adjust (\o -> o {Object.tapped = TapState.Tapped}))) (GameState.objects gs) attacked}

-- Alice's priority decision on this board, hers to make first.
alicesPriority :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> GameState.GameState -> m (Asked.Asked GameState.GameState Action.Action)
alicesPriority s gs = do
  let first :: (Stack.HasCallStack) => Program.Program (Asked.Asked GameState.GameState) a -> m (Asked.Asked GameState.GameState Action.Action)
      first program = case program of
        Program.Then asked _ k
          | Prompt.Concede _ <- Asked.prompt asked -> first (k Concession.Continues)
          | Prompt.ChooseAction decider pid menu <- Asked.prompt asked, pid == S.alice -> pure (Asked.MkAsked [] (Asked.game asked) (Prompt.ChooseAction decider pid menu))
        _ -> Spec.assertFailure s "Alice is asked to act"
  first (State.runStateT Engine.resumePriority gs {GameState.turn = (GameState.turn gs) {TurnRegisters.priority = Just S.alice}})

-- Whether an action activates an ability (CR 602.2).
isActivation :: Action.Action -> Bool
isActivation action = case action of
  Action.Activate {} -> True
  _ -> False

-- How many abilities are activated in the rest of the turn, every seat
-- answering as that playout policy does.
activationsIn :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Playout.Playout -> GameState.GameState -> Word.Word32 -> m Int
activationsIn s playout gs seed =
  let registry :: Registry.Registry m
      registry = S.fixtureRegistry []
      policy = Policy.policyOf registry PlayOptions.budget {SearchBudget.playout = playout}
      seats = Game.consulting registry (Map.fromList [(S.alice, policy), (S.bob, policy)])
      turn = TurnRegisters.turnNumber . GameState.turn
      go :: Int -> Int -> Program.Program (Asked.Asked GameState.GameState) a -> Game.Play m Int
      go left most program = case program of
        Program.Then asked _ k
          | left > 0 && turn (Asked.game asked) == turn gs -> Answerer.unwrap seats asked >>= go (left - 1) (max most (Seq.length (TurnRegisters.activationsThisTurn (GameState.turn (Asked.game asked))))) . k
        _ -> pure most
   in either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (go 200 0 (State.runStateT Engine.resumePriority gs)) (S.seeded seed))

-- Alice's next priority decision, once she takes the first activation offered
-- with any X at 0.
activatedForNothing :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Asked.Asked GameState.GameState Action.Action -> m (Asked.Asked GameState.GameState Action.Action)
activatedForNothing s from =
  let go :: (Stack.HasCallStack) => Bool -> Program.Program (Asked.Asked GameState.GameState) a -> m (Asked.Asked GameState.GameState Action.Action)
      go acted program = case program of
        Program.Then asked _ k -> case Asked.prompt asked of
          Prompt.Concede _ -> go acted (k Concession.Continues)
          Prompt.ChooseX {} -> go acted (k (XDecision.Announces 0))
          Prompt.ChooseAction decider pid menu
            | acted -> pure (Asked.MkAsked [] (Asked.game asked) (Prompt.ChooseAction decider pid menu))
            | action : _ <- filter isActivation menu -> go True (k action)
          _ -> Spec.assertFailure s "Alice activates an ability and is asked to act again"
        Program.Return _ -> Spec.assertFailure s "the game goes on"
   in go False (State.runStateT Engine.resumePriority (Asked.game from))

-- Alice's priority decision with her own Boomerang on the stack, aimed at
-- Bob's Grizzly Bears, Counterspell in hand and two Islands untapped: the
-- one cast offered counters her own spell.
ownSpellOnStack :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m (Asked.Asked GameState.GameState Action.Action)
ownSpellOnStack s registry = do
  gs <- castingAtLife s registry ["Boomerang", "Counterspell"] (replicate 4 "Island") ["Grizzly Bears"] 20
  let named name g oid = Set.member (CardName.MkCardName (Text.pack name)) (ProjectedCharacteristics.names (Projection.project oid g))
      go :: (Stack.HasCallStack) => Int -> Program.Program (Asked.Asked GameState.GameState) a -> m (Asked.Asked GameState.GameState Action.Action)
      go left program = case program of
        Program.Then asked _ k
          | left <= 0 -> Spec.assertFailure s "Alice is never asked to act with Boomerang on the stack"
          | otherwise -> case Asked.prompt asked of
              Prompt.Concede _ -> go (left - 1) (k Concession.Continues)
              Prompt.ChooseAction decider pid menu
                | pid == S.alice,
                  Foldable.any (named "Boomerang" (Asked.game asked)) (TurnRegisters.stack (GameState.turn (Asked.game asked))),
                  Foldable.any isCast menu ->
                    pure (Asked.MkAsked [] (Asked.game asked) (Prompt.ChooseAction decider pid menu))
                | pid == S.alice,
                  cast : _ <-
                    ( do
                        action@(Action.Cast oid _ _) <- menu
                        Monad.guard (named "Boomerang" (Asked.game asked) oid)
                        pure action
                    ) ->
                    go (left - 1) (k cast)
              Prompt.ChooseTargets _ _ _ slots ->
                let bobs = Set.filter (maybe False (\oid -> Projection.View.controllerOf oid (Asked.game asked) == Just S.bob) . Recipient.objectOf)
                 in go (left - 1) (k (fmap (\(count, legal) -> Set.fromList (List.genericTake count (Set.toList (bobs legal)))) slots))
              prompt -> go (left - 1) (k (Replay.defaultAnswer prompt))
        _ -> Spec.assertFailure s "the game ended before Alice was asked to act"
  go 100 (State.runStateT Engine.resumePriority gs)

-- The rest of Alice's turn played on from `gs`'s priority decision
-- (Engine.resumePriority), Alice the search bot at `budget`, Bob the random
-- bot, from `seed`: whether a permanent named `card` is on the battlefield at
-- the first prompt of the next turn, and the most of Alice's lands tapped at
-- any prompt through it; Nothing past 400 prompts.
alicesTurn :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> String -> SearchBudget.SearchBudget -> GameState.GameState -> Word.Word32 -> m (Maybe (Bool, Int))
alicesTurn s card budget gs seed =
  let registry :: Registry.Registry (State.StateT Aim.Kept m)
      registry = Registry.hoist Trans.lift (S.fixtureRegistry [])
      seats = Game.consulting registry (Map.fromList [(S.alice, Search.search registry budget Weights.neutral Sample.known (pure []) (pure Sample.blank) (Aim.MkAim (Game.underneath State.get) (Game.underneath . State.put)) (pure ()) Contest.unhurried), (S.bob, Game.bot registry)])
      tapped g =
        Foldable.length
          (filter (\oid -> (Projection.View.controllerOf oid g == Just S.alice) && Set.member CardType.Land (ProjectedCharacteristics.cardTypes (Projection.project oid g)) && (fmap Object.tapped (Engine.Game.lookupObject oid g) == Just TapState.Tapped)) (Set.toList (GameState.battlefield g)))
      landed g = Foldable.any (Set.member (CardName.MkCardName (Text.pack card)) . ProjectedCharacteristics.names . (\x -> Projection.project x g)) (Set.toList (GameState.battlefield g))
      go :: Int -> Int -> Program.Program (Asked.Asked GameState.GameState) a -> Game.Play (State.StateT Aim.Kept m) (Maybe (Bool, Int))
      go left most program = case program of
        Program.Then asked _ k
          | TurnRegisters.activePlayer (GameState.turn (Asked.game asked)) /= S.alice -> pure (Just (landed (Asked.game asked), max most (tapped (Asked.game asked))))
          | left > 0 -> Answerer.unwrap seats asked >>= go (left - 1) (max most (tapped (Asked.game asked))) . k
        _ -> pure Nothing
   in either (Spec.assertFailure s . Text.unpack) pure =<< State.evalStateT (Except.runExceptT (State.evalStateT (go (400 :: Int) 0 (State.runStateT Engine.resumePriority gs)) (S.seeded seed))) Aim.nothingKept

-- The names of Alice's tapped lands, sorted.
tappedLands :: GameState.GameState -> [Set.Set CardName.CardName]
tappedLands gs = List.sort $ do
  oid <- Set.toList (GameState.battlefield gs)
  let pc = Projection.project oid gs
  Monad.guard (Projection.View.controllerOf oid gs == Just S.alice && Set.member CardType.Land (ProjectedCharacteristics.cardTypes pc) && fmap Object.tapped (Engine.Game.lookupObject oid gs) == Just TapState.Tapped)
  pure (ProjectedCharacteristics.names pc)

-- The game with Alice's first cast or activation offered on the stack once paid
-- for, as the search bot's seat pays or, else, as a playout does; Nothing where
-- it is not.
castPaid :: forall m n. (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Bool -> GameState.GameState -> Word.Word32 -> m (Maybe GameState.GameState)
castPaid s seated gs seed =
  let registry :: Registry.Registry (State.StateT Aim.Kept m)
      registry = Registry.hoist Trans.lift (S.fixtureRegistry [])
      seat = Search.search registry PlayOptions.budget Weights.neutral Sample.known (pure []) (pure Sample.blank) (Aim.MkAim (Game.underneath State.get) (Game.underneath . State.put)) (pure ()) Contest.unhurried
      policy = Game.consulting registry (Map.fromList [(S.alice, Policy.policyOf registry PlayOptions.budget)])
      go :: Bool -> Rollout.Script -> Program.Program (Asked.Asked GameState.GameState) a -> Game.Play (State.StateT Aim.Kept m) (Maybe GameState.GameState)
      go acted script program = case program of
        Program.Then asked _ k -> case Asked.prompt asked of
          Prompt.Concede _ -> go acted script (k Concession.Continues)
          Prompt.ChooseAction _ _ menu
            | acted -> pure (Asked.game asked <$ Monad.guard (not (Foldable.null (TurnRegisters.stack (GameState.turn (Asked.game asked))))))
            | action : _ <- filter (\action -> isCast action || isActivation action) menu -> go True script (k action)
          _
            | seated -> Answerer.unwrap seat asked >>= go acted script . k
            | otherwise -> Rollout.answering policy script asked >>= \(answer, rest) -> go acted rest (k answer)
        Program.Return _ -> pure Nothing
   in either (Spec.assertFailure s . Text.unpack) pure =<< State.evalStateT (Except.runExceptT (State.evalStateT (go False (Rollout.scripted []) (State.runStateT Engine.resumePriority gs)) (S.seeded seed))) Aim.nothingKept

-- The search bot's answer at `budget` and `weights`, remembering nothing, from
-- `seed`.
searchedAt :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> SearchBudget.SearchBudget -> Weights.Weights -> Asked.Asked GameState.GameState r -> Word.Word32 -> m r
searchedAt s = searchedWith s Sample.blank

-- 'searchedAt', the bot remembering `memory`.
searchedWith :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Sample.Memory -> SearchBudget.SearchBudget -> Weights.Weights -> Asked.Asked GameState.GameState r -> Word.Word32 -> m r
searchedWith s memory budget weights asked seed = either (Spec.assertFailure s . Text.unpack) pure =<< Except.runExceptT (State.evalStateT (Answerer.unwrap (Search.search (S.fixtureRegistry []) budget weights Sample.known (pure []) (pure memory) Aim.unkept (pure ()) Contest.unhurried) asked) (S.seeded seed))

-- Whether an action casts a spell.
isCast :: Action.Action -> Bool
isCast action = case action of
  Action.Cast {} -> True
  _ -> False
