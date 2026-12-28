{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Scenario: what placing a board guarantees and what it does not,
-- how an entry is keyed to a moment and matched to a prompt, when a check runs,
-- and which scenario mistakes are reported rather than silently absorbed. The
-- scenarios under data/scenarios are its gameplay-level cases.
module Parun.ScenarioSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.IO.Class as MonadIO
import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.ByteString as ByteString
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Text.Encoding as Encoding
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Scenario as Codec.Scenario
import qualified Parun.Codec.Schema as Schema
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonSchema.Define as Define
import qualified Parun.JsonSchema.Validate as Validate
import qualified Parun.Registry as Registry
import qualified Parun.Scenario as Scenario
import qualified Parun.Scenario.Load as Load
import qualified Parun.Scenario.Perturb as Perturb
import qualified Parun.Scenario.Prompt as Scenario.Prompt
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.Action as A
import qualified Parun.Types.Answer as Answer
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.AttackersAre as AttackersAre
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Board as Board
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Check as Check
import qualified Parun.Types.Choices as Choices
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostStep as CostStep
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Discrepancy as Discrepancy
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Entry as Entry
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Label as Label
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Move as Move
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlacedSticker as PlacedSticker
import qualified Parun.Types.Placement as Placement
import qualified Parun.Types.Player as Player
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Readiness as Readiness
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Reference as Reference
import qualified Parun.Types.Reply as Reply
import qualified Parun.Types.Result as Result
import qualified Parun.Types.Scenario as Scenario.Type
import qualified Parun.Types.ScenarioFailure as ScenarioFailure
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StackPlacement as StackPlacement
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.StickerSheet as StickerSheet
import qualified Parun.Types.Stop as Stop
import qualified Parun.Types.TapCause as TapCause
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TappedIs as TappedIs
import qualified Parun.Types.TeamId as TeamId
import qualified Parun.Types.Timed as Timed
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.When as When
import qualified Parun.Types.XDecision as XDecision

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Scenario" $ do
  Spec.it s "a board is structurally coherent but not implicitly settled" $ do
    let piker = CardName.MkCardName (Text.pack "Goblin Piker")
        attacker =
          (S.objectSetup piker)
            { Placement.label = Just (Label.MkLabel (Text.pack "attacker")),
              Placement.damage = 1,
              Placement.readiness = Readiness.Ready
            }
        alice =
          (S.playerSetup S.alice)
            { Seat.battlefield = Seq.singleton attacker
            }
        setup = S.board (alice :| [S.playerSetup S.bob]) S.alice S.beginningOfCombat
    result <- Scenario.stage registry setup
    case result of
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right built -> do
        let raw = Staged.state built
            settled = S.runPure S.identityAnswer raw Engine.settleForPriority
        Spec.assertEqWith s "the raw board still has its lethally damaged creature" (S.creaturesInPlay S.alice raw) 1
        Spec.assertEqWith s "construction emitted no history" (S.eventsOf raw) []
        Spec.assertEqWith s "explicit settlement removes it" (S.creaturesInPlay S.alice settled) 0

  Spec.it s "duplicate aliases are rejected" $ do
    let same = S.aliased "same" (S.permanent "Goblin Piker")
        alice = (S.playerSetup S.alice) {Seat.battlefield = Seq.fromList [same, same]}
        setup = S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain
    result <- Scenario.stage registry setup
    Spec.assertEqWith s "duplicate alias" result (Left (ScenarioFailure.MkDuplicateLabel (Label.MkLabel (Text.pack "same"))))

  Spec.it s "CR 809.2 an emperor seat on no team is rejected" $ do
    let alice = (S.playerSetup S.alice) {Seat.emperor = True}
        setup = S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain
    result <- Scenario.stage registry setup
    Spec.assertEqWith s "teamless emperor" result (Left (ScenarioFailure.MkIllegalEmperor (Label.MkLabel (Text.pack "alice"))))

  -- CR 808.2: teams 1, 2, 1, 2 round the table; carol opens team 1's second
  -- run.
  Spec.it s "CR 808.2 a board splitting a team is rejected" $ do
    let onTeam n pid = (S.playerSetup pid) {Seat.team = Just (TeamId.MkTeamId n)}
        setup = S.board (onTeam 1 S.alice :| [onTeam 2 S.bob, onTeam 1 S.carol, onTeam 2 S.dave]) S.alice S.precombatMain
    result <- Scenario.stage registry setup
    Spec.assertEqWith s "split team" result (Left (ScenarioFailure.MkMisseated (Label.MkLabel (Text.pack "carol"))))

  Spec.it s "CR 810.4 teammates showing different life totals on a shared-life board are rejected" $ do
    let alice = (S.playerSetup S.alice) {Seat.team = Just (TeamId.MkTeamId 1), Seat.life = 7}
        bob = (S.playerSetup S.bob) {Seat.team = Just (TeamId.MkTeamId 1)}
        setup = (S.board (alice :| [bob]) S.alice S.precombatMain) {Board.sharedTeamLife = True}
    result <- Scenario.stage registry setup
    Spec.assertEqWith s "unshared life" result (Left (ScenarioFailure.MkUnsharedLife (Label.MkLabel (Text.pack "alice"))))

  Spec.it s "CR 111.7 a token placed off the battlefield is rejected" $ do
    let token = (S.permanent "Goblin Piker") {Placement.token = True}
        alice = (S.playerSetup S.alice) {Seat.hand = Seq.singleton token}
        setup = S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain
    result <- Scenario.stage registry setup
    Spec.assertEqWith s "token in hand" result (Left (ScenarioFailure.MkTokenOffBattlefield (CardName.MkCardName (Text.pack "Goblin Piker"))))

  Spec.it s "CR 607.2n a placement exiled with cards of a name outside exile is rejected" $ do
    let exiled = (S.permanent "Goblin Piker") {Placement.exiledWith = Just (CardName.MkCardName (Text.pack "Arcane Savant"))}
        alice = (S.playerSetup S.alice) {Seat.hand = Seq.singleton exiled}
        setup = S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain
    result <- Scenario.stage registry setup
    Spec.assertEqWith s "exiled with, in hand" result (Left (ScenarioFailure.MkExiledWithOutsideExile (CardName.MkCardName (Text.pack "Goblin Piker"))))

  Spec.it s "CR 712.6 a placement showing a face its card lacks is rejected" $ do
    let shown = (S.permanent "Goblin Piker") {Placement.face = Just (CardName.MkCardName (Text.pack "Nightfall Predator"))}
        alice = (S.playerSetup S.alice) {Seat.battlefield = Seq.singleton shown}
        setup = S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain
    result <- Scenario.stage registry setup
    Spec.assertEqWith s "unknown face" result (Left (ScenarioFailure.MkUnknownFace (CardName.MkCardName (Text.pack "Goblin Piker")) (CardName.MkCardName (Text.pack "Nightfall Predator"))))

  Spec.it s "CR 310.9 a protector naming no seat is rejected" $ do
    let battle = (S.permanent "Invasion of Dominaria") {Placement.protector = Just (Label.MkLabel (Text.pack "carol"))}
        alice = (S.playerSetup S.alice) {Seat.battlefield = Seq.singleton battle}
        setup = S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain
    result <- Scenario.stage registry setup
    Spec.assertEqWith s "unknown protector" result (Left (ScenarioFailure.MkUnknownProtector (Label.MkLabel (Text.pack "carol"))))

  Spec.it s "CR 123.2 a seat brings its sticker sheets, every one chosen" $ do
    let names = Seq.fromList (fmap Text.pack ["Slimy Burrito Illusion", "Night Brushwagg Ringmaster"])
        alice = (S.playerSetup S.alice) {Seat.stickerSheets = names}
        setup = S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain
    result <- Scenario.stage registry setup
    case result of
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right built -> do
        let player = Map.lookup S.alice (GameState.players (Staged.state built))
        Spec.assertEqWith s "the sheets, in order" (fmap (fmap StickerSheet.name . Player.stickerSheets) player) (Just names)
        Spec.assertEqWith s "CR 103.2d all of them chosen" (fmap Player.chosenStickerSheets player) (Just (Set.fromList [0, 1]))

  Spec.it s "CR 123.2 a sticker sheet no sheet is named is rejected" $ do
    let alice = (S.playerSetup S.alice) {Seat.stickerSheets = Seq.singleton (Text.pack "Night Brushwagg Clown")}
        setup = S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain
    result <- Scenario.stage registry setup
    Spec.assertEqWith s "unknown sheet" result (Left (ScenarioFailure.MkUnknownStickerSheet (Text.pack "Night Brushwagg Clown")))

  Spec.it s "CR 123.1 a placement carries a sticker already on it, put without its event" $ do
    let sticker i = PlacedSticker.MkPlacedSticker {PlacedSticker.owner = Label.MkLabel (Text.pack "alice"), PlacedSticker.sheet = 0, PlacedSticker.kind = StickerKind.Ability, PlacedSticker.index = i, PlacedSticker.position = Nothing}
        piker = (S.permanent "Goblin Piker") {Placement.stickers = [sticker 0]}
        alice = (S.playerSetup S.alice) {Seat.stickerSheets = Seq.singleton (Text.pack "Night Brushwagg Ringmaster"), Seat.battlefield = Seq.singleton piker}
        setup = S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain
    result <- Scenario.stage registry setup
    case result of
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right built -> do
        let carried = foldMap (fmap StickerPlacement.sticker . Foldable.toList . Object.stickers) (Map.elems (GameState.objects (Staged.state built)))
        Spec.assertEqWith s "the sticker, on its object" carried [StickerRef.MkStickerRef {StickerRef.owner = S.alice, StickerRef.sheet = 0, StickerRef.kind = StickerKind.Ability, StickerRef.index = 0}]
        Spec.assertEqWith s "no placement event" (S.eventsOf (Staged.state built)) []

  Spec.it s "CR 123.3a a placed sticker no sheet prints is rejected" $ do
    let missing = PlacedSticker.MkPlacedSticker {PlacedSticker.owner = Label.MkLabel (Text.pack "alice"), PlacedSticker.sheet = 0, PlacedSticker.kind = StickerKind.Ability, PlacedSticker.index = 99, PlacedSticker.position = Nothing}
        piker = (S.permanent "Goblin Piker") {Placement.stickers = [missing]}
        alice = (S.playerSetup S.alice) {Seat.stickerSheets = Seq.singleton (Text.pack "Night Brushwagg Ringmaster"), Seat.battlefield = Seq.singleton piker}
        setup = S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain
    result <- Scenario.stage registry setup
    Spec.assertEqWith s "unknown sticker" result (Left (ScenarioFailure.MkUnknownPlacedSticker missing))

  Spec.it s "a spell on the stack whose owner names no seat is rejected" $ do
    let spell = StackPlacement.MkStackPlacement {StackPlacement.owner = Label.MkLabel (Text.pack "carol"), StackPlacement.placement = S.permanent "Goblin Piker"}
        setup = (S.duel S.precombatMain [] []) {Board.stack = Seq.singleton spell}
    result <- Scenario.stage registry setup
    Spec.assertEqWith s "unknown owner" result (Left (ScenarioFailure.MkUnknownOwner (Label.MkLabel (Text.pack "carol"))))

  Spec.it s "CR 601.2b a placed spell with modes to choose is rejected" $ do
    let spell = StackPlacement.MkStackPlacement {StackPlacement.owner = Label.MkLabel (Text.pack "alice"), StackPlacement.placement = S.permanent "Fortify"}
        setup = (S.duel S.precombatMain [] []) {Board.stack = Seq.singleton spell}
    result <- Scenario.stage registry setup
    Spec.assertEqWith s "unchosen modes" result (Left (ScenarioFailure.MkUnannouncedSpell (CardName.MkCardName (Text.pack "Fortify"))))

  Spec.it s "CR 601.2c a placed spell with a target to choose is rejected" $ do
    let spell = StackPlacement.MkStackPlacement {StackPlacement.owner = Label.MkLabel (Text.pack "alice"), StackPlacement.placement = S.permanent "Shock"}
        setup = (S.duel S.precombatMain [] []) {Board.stack = Seq.singleton spell}
    result <- Scenario.stage registry setup
    Spec.assertEqWith s "unchosen target" result (Left (ScenarioFailure.MkUnannouncedSpell (CardName.MkCardName (Text.pack "Shock"))))

  Spec.it s "unreached scheduled entries fail" $ do
    let setup = S.duel S.precombatMain [] []
        script = S.turn 1 [S.on S.precombatMain S.alice (S.attack [])]
    built <- S.buildBoardOrFail s registry setup
    case Scenario.rehearse script built (pure ()) of
      Left (ScenarioFailure.MkUnreachedEntries _ _ entries) ->
        Spec.assertEqWith s "the unreached entry" entries script
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "the unreached entry was silently ignored"

  Spec.it s "entries at the same moment are consumed in source order" $ do
    let setup =
          S.duel
            S.declareAttackers
            [S.settled "first" "Goblin Piker", S.settled "second" "Goblin Piker"]
            []
        script =
          S.turn
            1
            [ S.on S.declareAttackers S.alice (S.attack [S.aliasRef "first"]),
              S.on S.declareAttackers S.alice (S.attack [S.namedRef "Goblin Piker" 2])
            ]
    built <- S.buildBoardOrFail s registry setup
    case (Map.lookup (Label.MkLabel (Text.pack "first")) (Staged.objects built), Map.lookup (Label.MkLabel (Text.pack "second")) (Staged.objects built)) of
      (Just first, Just second) -> do
        let prompt = Prompt.DeclareAttackers (Decider.MkDecider S.alice) S.alice [first, second]
            askTwice = (,) <$> Game.ask prompt <*> Game.ask prompt
        case Scenario.rehearse script built askTwice of
          Left failure -> Spec.assertFailure s (S.renderFailure failure)
          Right (chosen, _) ->
            Spec.assertEqWith s "same-moment source order" chosen ([first], [second])
      _ -> Spec.assertFailure s "the board omitted an alias"

  Spec.it s "CR 724.5 a script is keyed on the decider, not the affected player" $ do
    -- alice decides for bob. An entry written under alice answers the prompt;
    -- one written under bob is never reached, because bob answers nothing.
    let setup = S.duel S.declareAttackers [S.settled "attacker" "Goblin Piker"] []
        attack = S.attack [S.aliasRef "attacker"]
    built <- S.buildBoardOrFail s registry setup
    case Map.lookup (Label.MkLabel (Text.pack "attacker")) (Staged.objects built) of
      Nothing -> Spec.assertFailure s "the board omitted an alias"
      Just attacker -> do
        let prompt = Prompt.DeclareAttackers (Decider.MkDecider S.alice) S.bob [attacker]
            ask = Game.ask prompt
        case Scenario.rehearse (S.turn 1 [S.on S.declareAttackers S.alice attack]) built ask of
          Left failure -> Spec.assertFailure s (S.renderFailure failure)
          Right (chosen, _) -> Spec.assertEqWith s "alice's entry answered bob's prompt" chosen [attacker]
        case Scenario.rehearse (S.turn 1 [S.on S.declareAttackers S.bob attack]) built ask of
          Left (ScenarioFailure.MkUnscheduledPrompt _ _ _ _ kind _) ->
            Spec.assertEqWith s "bob's entry answered nothing" kind (Text.pack "DeclareAttackers")
          Left failure -> Spec.assertFailure s (S.renderFailure failure)
          Right _ -> Spec.assertFailure s "an entry keyed on the affected player was consumed"

  Spec.it s "unoffered actions pass without consuming a later combat entry" $ do
    let setup = S.duel S.precombatMain [] []
        script = S.turn 1 [S.on S.precombatMain S.alice (S.attack [])]
    built <- S.buildBoardOrFail s registry setup
    let priority = do
          State.modify'
            ( \gs ->
                gs
                  { GameState.turn =
                      (GameState.turn gs)
                        { TurnRegisters.priority = Just S.alice
                        }
                  }
            )
          Engine.priorityLoop
    case Scenario.rehearse script built priority of
      Left (ScenarioFailure.MkUnreachedEntries _ _ entries) ->
        Spec.assertEqWith s "ChooseAction passed and left the combat entry alone" entries script
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "the unrelated combat entry was consumed"

  Spec.it s "a scheduled cast is selected from the offered actions" $ do
    let spell = S.aliased "spell" (S.cardSetup "Goblin Piker")
        alice = S.hand S.alice [spell]
        setup = S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain
        verb = S.castAction (S.aliasRef "spell") Choices.none
        script = S.turn 1 [S.on S.precombatMain S.alice verb]
    built <- S.buildBoardOrFail s registry setup
    case Map.lookup (Label.MkLabel (Text.pack "spell")) (Staged.objects built) of
      Nothing -> Spec.assertFailure s "the board omitted the hand alias"
      Just oid -> do
        let action = A.Cast oid (CardName.MkCardName (Text.pack "Goblin Piker")) Facing.FaceUp
            prompt = Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [A.Pass, action]
        case Scenario.rehearse script built (Game.ask prompt) of
          Left failure -> Spec.assertFailure s (S.renderFailure failure)
          Right (chosen, after) -> do
            Spec.assertEqWith s "the offered cast" chosen action
            Spec.assertEqWith s "answering emitted no history itself" (S.eventsOf after) []

  Spec.it s "a scheduled action that was not offered fails" $ do
    let spell = S.aliased "spell" (S.cardSetup "Goblin Piker")
        setup = S.board (S.hand S.alice [spell] :| [S.playerSetup S.bob]) S.alice S.precombatMain
        verb = S.castAction (S.aliasRef "spell") Choices.none
        script = S.turn 1 [S.on S.precombatMain S.alice verb]
        prompt = Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [A.Pass]
    built <- S.buildBoardOrFail s registry setup
    case Scenario.rehearse script built (Game.ask prompt) of
      Left (ScenarioFailure.MkActionNotOffered _ failed _) ->
        Spec.assertEqWith s "the rejected verb" failed verb
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "the unoffered cast was accepted"

  Spec.it s "an underspecified action that matches two offers fails" $ do
    let spell = S.aliased "spell" (S.cardSetup "Goblin Piker")
        setup = S.board (S.hand S.alice [spell] :| [S.playerSetup S.bob]) S.alice S.precombatMain
        verb = S.castAction (S.aliasRef "spell") Choices.none
        script = S.turn 1 [S.on S.precombatMain S.alice verb]
    built <- S.buildBoardOrFail s registry setup
    case Map.lookup (Label.MkLabel (Text.pack "spell")) (Staged.objects built) of
      Nothing -> Spec.assertFailure s "the board omitted the hand alias"
      Just oid -> do
        let front = A.Cast oid (CardName.MkCardName (Text.pack "Goblin Piker")) Facing.FaceUp
            back = A.Cast oid (CardName.MkCardName (Text.pack "Goblin Piker Back")) Facing.FaceUp
            prompt = Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [front, back]
        case Scenario.rehearse script built (Game.ask prompt) of
          Left (ScenarioFailure.MkAmbiguousAction _ failed _) ->
            Spec.assertEqWith s "the ambiguous verb" failed verb
          Left failure -> Spec.assertFailure s (S.renderFailure failure)
          Right _ -> Spec.assertFailure s "the ambiguous cast was guessed"

  Spec.it s "attached choices are consumed by their action" $ do
    let spell = S.aliased "spell" (S.cardSetup "Goblin Piker")
        target = S.aliased "target" (S.permanent "Goblin Piker")
        alice = (S.hand S.alice [spell]) {Seat.battlefield = Seq.singleton target}
        setup = S.board (alice :| [S.playerSetup S.bob]) S.alice S.precombatMain
        choices =
          Choices.none
            { Choices.targets = Just [S.aliasRef "target"],
              Choices.modes = Just (Seq.singleton (ModeIndex.MkModeIndex 1)),
              Choices.x = Just 3,
              Choices.cost = Just (ManaCost.MkManaCost [])
            }
        verb = S.castAction (S.aliasRef "spell") choices
        script = S.turn 1 [S.on S.precombatMain S.alice verb]
    built <- S.buildBoardOrFail s registry setup
    case (Map.lookup (Label.MkLabel (Text.pack "spell")) (Staged.objects built), Map.lookup (Label.MkLabel (Text.pack "target")) (Staged.objects built)) of
      (Just spellId, Just targetId) -> do
        let action = A.Cast spellId (CardName.MkCardName (Text.pack "Goblin Piker")) Facing.FaceUp
            actionPrompt = Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [A.Pass, action]
            mode = ModeIndex.MkModeIndex 1
            modePrompt = Prompt.ChooseModes (Decider.MkDecider S.alice) S.alice spellId (Set.singleton mode) (ModeSelection.ChooseExactly 1)
            xPrompt = Prompt.ChooseX (Decider.MkDecider S.alice) S.alice spellId Binding.variableX 0 (Just 9)
            cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost []), Cost.components = []}
            costPrompt = Prompt.ChooseCost (Decider.MkDecider S.alice) S.alice spellId [CandidateCost.plain Nothing cost] Seq.empty CostStep.Announcement
            slot = SlotName.MkSlotName (Text.pack "target")
            targetPrompt =
              Prompt.ChooseTargets
                (Decider.MkDecider S.alice)
                S.alice
                spellId
                (Map.singleton slot (1, Set.singleton (Recipient.ToCreature targetId)))
            asks = (,,,,) <$> Game.ask actionPrompt <*> Game.ask modePrompt <*> Game.ask xPrompt <*> Game.ask costPrompt <*> Game.ask targetPrompt
        case Scenario.rehearse script built asks of
          Left failure -> Spec.assertFailure s (S.renderFailure failure)
          Right ((chosen, modes, x, chosenCost, targets), _) -> do
            Spec.assertEqWith s "the priority action" chosen action
            Spec.assertEqWith s "the action's modes" modes (Seq.singleton mode)
            Spec.assertEqWith s "the action's X" x (XDecision.Announces 3)
            Spec.assertEqWith s "the action's cost" chosenCost (CandidateCost.plain Nothing cost)
            Spec.assertEqWith s "the action's target" targets (Map.singleton slot (Set.singleton (Recipient.ToCreature targetId)))
      _ -> Spec.assertFailure s "the board omitted an action alias"

  Spec.it s "an unused attached choice fails" $ do
    let spell = S.aliased "spell" (S.cardSetup "Goblin Piker")
        setup = S.board (S.hand S.alice [spell] :| [S.playerSetup S.bob]) S.alice S.precombatMain
        choices = Choices.none {Choices.x = Just 3}
        verb = S.castAction (S.aliasRef "spell") choices
        script = S.turn 1 [S.on S.precombatMain S.alice verb]
    built <- S.buildBoardOrFail s registry setup
    case Map.lookup (Label.MkLabel (Text.pack "spell")) (Staged.objects built) of
      Nothing -> Spec.assertFailure s "the board omitted the hand alias"
      Just oid -> do
        let action = A.Cast oid (CardName.MkCardName (Text.pack "Goblin Piker")) Facing.FaceUp
            prompt = Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [A.Pass, action]
        case Scenario.rehearse script built (Game.ask prompt) of
          Left (ScenarioFailure.MkUnusedActionChoices _ failed _) ->
            Spec.assertEqWith s "the unfinished verb" failed verb
          Left failure -> Spec.assertFailure s (S.renderFailure failure)
          Right _ -> Spec.assertFailure s "the unused X was ignored"

  Spec.it s "a leftover choice fails at the next prompt rather than answering it" $ do
    let spell = S.aliased "spell" (S.cardSetup "Goblin Piker")
        setup = S.board (S.hand S.alice [spell] :| [S.playerSetup S.bob]) S.alice S.precombatMain
        choices = Choices.none {Choices.manaSources = Seq.singleton Nothing}
        verb = S.castAction (S.aliasRef "spell") choices
        script = S.turn 1 [S.on S.precombatMain S.alice verb]
    built <- S.buildBoardOrFail s registry setup
    case Map.lookup (Label.MkLabel (Text.pack "spell")) (Staged.objects built) of
      Nothing -> Spec.assertFailure s "the board omitted the hand alias"
      Just oid -> do
        let action = A.Cast oid (CardName.MkCardName (Text.pack "Goblin Piker")) Facing.FaceUp
            prompt = Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [A.Pass, action]
        case Scenario.rehearse script built (Game.ask prompt *> Game.ask prompt) of
          Left (ScenarioFailure.MkUnusedActionChoices _ failed _) ->
            Spec.assertEqWith s "the unfinished verb" failed verb
          Left failure -> Spec.assertFailure s (S.renderFailure failure)
          Right _ -> Spec.assertFailure s "the leftover mana source was carried into the next priority"

  Spec.it s "another decider's sub-choice is not answered from the pending action" $ do
    let spell = S.aliased "spell" (S.cardSetup "Goblin Piker")
        setup = S.board (S.hand S.alice [spell] :| [S.playerSetup S.bob]) S.alice S.precombatMain
        choices = Choices.none {Choices.x = Just 3}
        verb = S.castAction (S.aliasRef "spell") choices
        script = S.turn 1 [S.on S.precombatMain S.alice verb]
    built <- S.buildBoardOrFail s registry setup
    case Map.lookup (Label.MkLabel (Text.pack "spell")) (Staged.objects built) of
      Nothing -> Spec.assertFailure s "the board omitted the hand alias"
      Just oid -> do
        let action = A.Cast oid (CardName.MkCardName (Text.pack "Goblin Piker")) Facing.FaceUp
            actionPrompt = Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [A.Pass, action]
            xPrompt = Prompt.ChooseX (Decider.MkDecider S.bob) S.bob oid Binding.variableX 0 (Just 9)
        case Scenario.rehearse script built (Game.ask actionPrompt *> Game.ask xPrompt) of
          Left (ScenarioFailure.MkUnusedActionChoices _ failed _) ->
            Spec.assertEqWith s "the unfinished verb" failed verb
          Left failure -> Spec.assertFailure s (S.renderFailure failure)
          Right _ -> Spec.assertFailure s "bob's X was answered from alice's cast"

  Spec.it s "an action queued behind an unreached entry is still taken" $ do
    let land = S.aliased "land" (S.cardSetup "Mountain")
        setup = S.board (S.hand S.alice [land] :| [S.playerSetup S.bob]) S.alice S.precombatMain
        stranded = S.on S.precombatMain S.alice (S.attack [])
        script = S.turn 1 [stranded, S.on S.precombatMain S.alice (S.playLand (S.aliasRef "land"))]
    built <- S.buildBoardOrFail s registry setup
    case Map.lookup (Label.MkLabel (Text.pack "land")) (Staged.objects built) of
      Nothing -> Spec.assertFailure s "the board omitted the hand alias"
      Just oid -> do
        let action = A.Play oid Nothing
            prompt = Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [A.Pass, action]
        case Scenario.rehearse script built (Game.ask prompt) of
          Left (ScenarioFailure.MkUnreachedEntries _ _ entries) ->
            Spec.assertEqWith s "only the stranded entry remains" entries (S.turn 1 [stranded])
          Left failure -> Spec.assertFailure s (S.renderFailure failure)
          Right _ -> Spec.assertFailure s "the stranded entry was consumed"

  Spec.it s "a scheduled defender must be offered" $ do
    let setup = S.board (S.playerSetup S.alice :| [S.playerSetup S.bob, S.playerSetup S.carol]) S.alice S.beginningOfCombat
        verb = S.chooseDefender S.carol
        script = S.turn 1 [S.on S.beginningOfCombat S.alice verb]
        prompt = Prompt.ChooseDefender (Decider.MkDecider S.alice) S.alice (S.bob :| [S.carol])
    built <- S.buildBoardOrFail s registry setup
    case Scenario.rehearse script built (Game.ask prompt) of
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right (chosen, _) -> Spec.assertEqWith s "the named defender" chosen S.carol

  Spec.it s "concession is opt-in at its scheduled moment" $ do
    let setup = S.duel S.precombatMain [] []
        concede = S.turn 1 [S.on S.precombatMain S.alice Move.Concede]
    built <- S.buildBoardOrFail s registry setup
    -- Taken at the question asked of the priority holder (Scenario's Concede arm).
    let gs = Staged.state built
        holding = built {Staged.state = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.priority = Just S.alice}}}
    case Scenario.rehearse concede holding (Game.ask (Prompt.Concede S.alice)) of
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right (answer, _) ->
        Spec.assertEqWith s "scheduled concession" answer Concession.Concedes

  Spec.it s "an unscheduled non-action prompt fails" $ do
    let setup = S.duel S.beginningOfCombat [S.ready (S.permanent "Goblin Piker")] []
    built <- S.buildBoardOrFail s registry setup
    case Scenario.rehearse Seq.empty built S.combatGame of
      Left (ScenarioFailure.MkUnscheduledPrompt _ _ _ _ kind _) ->
        Spec.assertEqWith s "the prompt kind" kind (Text.pack "DeclareAttackers")
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "the attackers prompt was silently answered"

  Spec.it s "a board past the beginning of combat can attack" $ do
    -- CR 506.2 / CR 703.4h: the defending player is settled during the beginning
    -- of combat step, so a board positioned AFTER it has to arrive with that
    -- done. Without it Combat.declareAttackers finds no defending player, skips
    -- its prompt, and the attack entry reports itself as never reached.
    let setup = S.duel S.declareAttackers [S.settled "attacker" "Goblin Piker"] []
        script = S.turn 1 [S.on S.declareAttackers S.alice (S.attack [S.aliasRef "attacker"])]
    after <- S.play s registry setup script S.combatGame
    Spec.assertEqWith s "bob took the attacker's two" (S.lifeOf S.bob after) (Just 18)

  Spec.it s "a reference the prompt did not offer is a failure, not a dropped entry" $ do
    -- Both Pikers are alice's, so "Goblin Piker" resolves; only the untapped
    -- one is a legal attacker (CR 508.1a), so the prompt never offers the first.
    -- The engine would filter it out AFTER the entry was popped, leaving a green
    -- script with nobody attacking.
    let tapped = (S.ready (S.permanent "Goblin Piker")) {Placement.tapped = TapState.Tapped}
        setup = S.duel S.declareAttackers [tapped, S.ready (S.permanent "Goblin Piker")] []
        script = S.turn 1 [S.on S.declareAttackers S.alice (S.attack [S.namedRef "Goblin Piker" 1])]
    built <- S.buildBoardOrFail s registry setup
    case Scenario.rehearse script built S.combatGame of
      Left (ScenarioFailure.MkUnofferedObject _ kind named offers) -> do
        Spec.assertEqWith s "the unoffered reference" named (Text.pack "Goblin Piker")
        Spec.assertEqWith s "the prompt it came from" kind (Text.pack "DeclareAttackers")
        Spec.assertEqWith s "what it did offer" offers [Text.pack "Goblin Piker#2"]
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "the unoffered attacker was silently dropped"

  -- Two settled Forests, and CR 601.2g's window offering the first alone, as
  -- Parun.Engine.Interchangeable has it offer one of two identical sources. The
  -- engine reads a source it did not offer as a decline
  -- (Parun.Engine.Cost.chooseSource), so a script naming the second would pass on
  -- that decline rather than on the tap it wrote.
  Spec.it s "an Answer naming a mana source the prompt did not offer is a failure" $ do
    outcome <- manaSourceAnswer s registry "$f2" False
    case outcome of
      Left (ScenarioFailure.MkUnofferedAnswer _ _ kind) ->
        Spec.assertEqWith s "the prompt it answered" kind (Text.pack "ChooseManaSource")
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "the unoffered source passed as a decline"

  Spec.it s "an Answer flagged unoffered reaches the engine" $ do
    outcome <- manaSourceAnswer s registry "$f2" True
    case outcome of
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right (chosen, second) -> Spec.assertEqWith s "the unoffered source, as written" chosen (Just second)

  Spec.it s "an Answer flagged unoffered that the prompt offers is a failure" $ do
    outcome <- manaSourceAnswer s registry "$f1" True
    case outcome of
      Left (ScenarioFailure.MkOfferedAnswer _ _ kind) ->
        Spec.assertEqWith s "the prompt it answered" kind (Text.pack "ChooseManaSource")
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "a flag the answer contradicts passed"

  Spec.it s "a qualified assignment is matched by its source, not by its position" $ do
    -- Two double-blocked attackers are prompted in the engine's order over
    -- Combat.attackers, which the script does not know. The assignments are
    -- listed in the opposite order on purpose: matching by position answers the
    -- first prompt with the second attacker's map.
    let setup =
          S.duel
            S.beginningOfCombat
            [S.settled "left" "Goblin Piker", S.settled "right" "Goblin Piker"]
            [ S.settled "left first" "Goblin Piker",
              S.settled "left second" "Goblin Piker",
              S.settled "right first" "Goblin Piker",
              S.settled "right second" "Goblin Piker"
            ]
        left = S.aliasRef "left"
        right = S.aliasRef "right"
        script =
          S.turn
            1
            [ S.on S.declareAttackers S.alice (S.attack [left, right]),
              S.on
                S.declareBlockers
                S.bob
                ( S.block
                    [ (S.aliasRef "left first", left),
                      (S.aliasRef "left second", left),
                      (S.aliasRef "right first", right),
                      (S.aliasRef "right second", right)
                    ]
                ),
              S.onSource
                S.combatDamage
                S.alice
                right
                ( S.assignDamage
                    [ (S.aliasRef "right first", 1),
                      (S.aliasRef "right second", 1)
                    ]
                ),
              S.onSource
                S.combatDamage
                S.alice
                left
                ( S.assignDamage
                    [ (S.aliasRef "left first", 1),
                      (S.aliasRef "left second", 1)
                    ]
                )
            ]
    fought <- S.play s registry setup script S.combatGame
    -- Each Piker is a 2/1, so one point is lethal: every blocker dies.
    Spec.assertEqWith s "all four blockers were assigned lethal damage" (S.creaturesInPlay S.bob (S.settleSba fought)) 0

  Spec.it s "a qualifier on a prompt with no source is a script error" $ do
    let attacker = S.aliasRef "attacker"
        setup = S.duel S.declareAttackers [S.settled "attacker" "Goblin Piker"] []
        script = S.turn 1 [S.onSource S.declareAttackers S.alice attacker (S.attack [attacker])]
    built <- S.buildBoardOrFail s registry setup
    case Scenario.rehearse script built S.combatGame of
      Left (ScenarioFailure.MkUnexpectedQualifier _ kind ref) -> do
        Spec.assertEqWith s "the prompt that has no source" kind (Text.pack "DeclareAttackers")
        Spec.assertEqWith s "the qualifier it carried" ref attacker
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "the dangling qualifier was ignored"

  -- CR 734.1: a refused move is one the engine reverses and asks for again, so
  -- a legal declaration under `refuse` stands and fails the run.
  Spec.it s "a refused move that stands fails, naming the prompt asked next" $ do
    result <-
      runJson
        s
        registry
        ( "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"battlefield\":[{\"card\":\"Goblin Piker\",\"label\":\"attacker\",\"ready\":true}]},{\"name\":\"bob\",\"battlefield\":[{\"card\":\"Goblin Piker\",\"ready\":true}]}],\"active\":\"alice\",\"step\":\"DeclareAttackers\"},"
            <> "\"timeline\":[{\"turn\":1,\"step\":\"DeclareAttackers\",\"player\":\"alice\",\"do\":{\"Attack\":[\"$attacker\"]}},"
            <> "{\"turn\":1,\"step\":\"DeclareBlockers\",\"player\":\"bob\",\"refuse\":{\"Block\":{}}}]}"
        )
    case result of
      Left (ScenarioFailure.MkUnrefusedMove key verb next) -> do
        Spec.assertEqWith s "the moment it answered" key (When.MkWhen 1 S.declareBlockers (S.seatLabel S.bob) 0)
        Spec.assertEqWith s "the move that stood" verb (Move.Block Map.empty)
        Spec.assertBool s (next /= Just (Text.pack "DeclareBlockers")) "the declaration was asked again"
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "a declaration that stood passed as refused"

  -- CR 108.3: the Mountain alice plays from exile is bob's, so it enters under
  -- her control but among his permanents.
  Spec.it s "a refused land play of another player's card that stands fails" $ do
    result <- runJson s registry kanzashiRefusingLand
    case result of
      Left (ScenarioFailure.MkUnrefusedMove key verb _) -> do
        Spec.assertEqWith s "the moment it was taken" key (When.MkWhen 1 S.precombatMain (S.seatLabel S.alice) 0)
        Spec.assertBool s (case verb of Move.PlayLand {} -> True; _ -> False) "the move named is the land play"
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "a land play that stood passed as refused"

  -- CR 605.3b, 116.2b: neither uses the stack, so only the engine's word on the
  -- reversal, or an unchanged game, tells a refusal from an action that stood.
  Foldable.for_ standingTakes $ \(name, seat, taking, answers) ->
    Spec.it s ("a refused " <> name <> " that stands fails") $ do
      result <-
        runJson
          s
          registry
          ( "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\","
              <> seat
              <> "},{\"name\":\"bob\"}],\"active\":\"alice\",\"step\":\"PrecombatMain\"},\"timeline\":["
              <> List.intercalate "," (fmap (\body -> "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\"," <> body <> "}") (("\"refuse\":{\"Take\":" <> taking <> "}") : answers))
              <> "]}"
          )
      case result of
        Left (ScenarioFailure.MkUnrefusedMove key verb _) -> do
          Spec.assertEqWith s "the moment it was taken" key (When.MkWhen 1 S.precombatMain (S.seatLabel S.alice) 0)
          Spec.assertBool s (case verb of Move.Take {} -> True; _ -> False) "the move named is the action taken"
        Left failure -> Spec.assertFailure s (S.renderFailure failure)
        Right _ -> Spec.assertFailure s "an action that stood passed as refused"

  -- CR 601.2c: Roaming Ghostlight's "up to one target" admits none, so a refused
  -- entry omitting the slot names an offered count of 0 and must not be
  -- passed over as refused already.
  Spec.it s "a refused announcement omitting an up-to slot names zero targets, which is offered" $ do
    result <- runJson s registry (ghostlightRefusing "{}")
    case result of
      Left (ScenarioFailure.MkUnreachedEntries _ _ entries) ->
        Spec.assertEqWith s "the refusal stood, unanswered" (fmap Timed.entry (Foldable.toList (Seq.take 1 entries))) [Entry.Refuse (Move.ChooseTargets Map.empty)]
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "a refused entry naming an offered count of 0 passed as refused already"

  Spec.it s "the same refusal naming a non-offered target passes" $ do
    result <- runJson s registry (ghostlightRefusing "{\"target\":[\"$spirit\"]}")
    case result of
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right final -> Spec.assertEqWith s "the Hill Giant returned" (S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Hill Giant")) S.bob final) 0

  -- Yoshimaru, Scrappy Stray's trigger has slots `mine` and `theirs`, so a
  -- refusal naming `mien` is a typo, not a target refused already.
  Spec.it s "a refused trigger target naming a slot the ability lacks is a script error" $ do
    result <- runJson s registry (yoshimaruRefusing "{\"mien\":[\"Yoshimaru, Scrappy Stray\"],\"theirs\":[\"$bears\"]}" "{\"mine\":[\"$giant\"],\"theirs\":[\"$bears\"]}")
    case result of
      Left (ScenarioFailure.MkUnknownSlot _ _ slot slots) -> do
        Spec.assertEqWith s "the misspelled slot" slot (Text.pack "mien")
        Spec.assertEqWith s "the slots the ability has" slots [Text.pack "mine", Text.pack "theirs"]
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "a refusal naming a misspelled slot passed as refused already"

  -- CR 603.3d: the refusal announced one target for `theirs`, and the engine
  -- asks the announcement again, so the next entry may name none.
  Spec.it s "a trigger target refused already re-reads the announcement from the next entry" $ do
    result <- runJson s registry (yoshimaruRefusing "{\"mine\":[\"Yoshimaru, Scrappy Stray\"],\"theirs\":[\"$bears\"]}" "{\"mine\":[\"$giant\"],\"theirs\":[]}")
    case result of
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right final -> Spec.assertEqWith s "the Bears fought nobody" (S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Grizzly Bears")) S.bob final) 1

  -- CR 601.2e / 734.1: a cast the engine finds illegal is reversed, so a script
  -- whose cast is taken and then rejected fails rather than passing on a game
  -- in which nothing was cast. Convoking five creatures for the Loxodon's {4}{W}
  -- is a tap its cost has no room for.
  Spec.it s "a taken cast the engine reverses fails, naming the cast" $ do
    result <- runJson s registry (convokeLoxodon ["$p1", "$p2", "$p3", "$p4", "$guard"])
    case result of
      Left (ScenarioFailure.MkUnmadeMove key verb) -> do
        Spec.assertEqWith s "the moment it was taken" key (When.MkWhen 1 S.precombatMain (S.seatLabel S.alice) 0)
        Spec.assertBool s (case verb of Move.Cast {} -> True; _ -> False) "the move named is the cast"
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "the reversed cast passed with the Loxodon still in hand"

  Spec.it s "the same cast convoking four creatures is made" $ do
    result <- runJson s registry (convokeLoxodon ["$p1", "$p2", "$p3", "$p4"])
    case result of
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right final -> Spec.assertEqWith s "the Loxodon resolved" (S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Venerated Loxodon")) S.alice final) 1

  -- CR 406.3a: a foretold card is turned face up before its cast is announced,
  -- and stays so when the cast is reversed (CR 601.2e), so the game does not look
  -- as the move found it. One floating {U} is short of the foretell cost {1}{U}.
  Spec.it s "a reversed cast of a card exiled face down fails" $ do
    result <- runJson s registry (castForetold True)
    case result of
      Left (ScenarioFailure.MkUnmadeMove key verb) -> do
        Spec.assertEqWith s "the moment it was taken" key (When.MkWhen 3 S.precombatMain (S.seatLabel S.alice) 0)
        Spec.assertBool s (case verb of Move.Cast {} -> True; _ -> False) "the move named is the cast"
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "the reversed cast passed with the Raven still in exile"

  Spec.it s "the same foretold card paid in full is cast" $ do
    result <- runJson s registry (castForetold False)
    case result of
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right final -> Spec.assertEqWith s "the Raven resolved" (S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Augury Raven")) S.alice final) 1

  -- Parun.Engine.Ledger between two priority prompts: a tap written with no
  -- record fails the run, naming the permanent; the same tap through
  -- Event.tap runs clean.
  Spec.it s "CR 701.26a a tap with no event between two priority prompts fails the run" $ do
    let setup = S.duel S.precombatMain [S.settled "land" "Plains"] []
    built <- S.buildBoardOrFail s registry setup
    case Map.lookup (Label.MkLabel (Text.pack "land")) (Staged.objects built) of
      Nothing -> Spec.assertFailure s "the board omitted an alias"
      Just land -> do
        let prompt = Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [A.Pass]
            bare :: Game.Type.Game ()
            bare = State.modify' (\gs -> gs {GameState.objects = Map.adjust (\o -> o {Object.tapped = TapState.Tapped}) land (GameState.objects gs)})
            between :: Game.Type.Game () -> Game.Type.Game A.Action
            between write = Game.ask prompt >> write >> Game.ask prompt
        case Scenario.rehearse Seq.empty built (between bare) of
          Left (ScenarioFailure.MkUnloggedChanges _ _ _ found) ->
            Spec.assertEqWith s "the unlogged tap" (NonEmpty.toList found) [Discrepancy.MkTapState land TapState.Untapped TapState.Tapped]
          Left failure -> Spec.assertFailure s (S.renderFailure failure)
          Right _ -> Spec.assertFailure s "a tap with no event passed"
        case Scenario.rehearse Seq.empty built (between (Event.tap TapCause.OtherTap S.alice land)) of
          Left failure -> Spec.assertFailure s (S.renderFailure failure)
          Right _ -> pure ()

  -- CR 702.122a / 734.1: a crew activation whose taps fall short of crew 6 is
  -- reversed, which leaves the game as the move found it.
  Spec.it s "a taken activation the engine reverses fails, naming it" $ do
    result <- runJson s registry (crewDreadnought ["$giant"])
    case result of
      Left (ScenarioFailure.MkUnmadeMove _ verb) ->
        Spec.assertBool s (case verb of Move.Activate {} -> True; _ -> False) "the move named is the activation"
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "the reversed crew passed with nothing tapped"

  Spec.it s "the same crew tapping both giants is made" $ do
    result <- runJson s registry (crewDreadnought ["$giant", "$blind"])
    case result of
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> pure ()

  -- CR 510.1c-d: the engine deals nothing for an assignment that does not divide
  -- the creature's power, so a script writing one fails rather than passing
  -- on a combat in which no damage was dealt.
  Spec.it s "an assignment that does not divide the power is a failure" $ do
    result <- runJson s registry (doubleBlocked "{\"$first\":2,\"$second\":2}")
    case result of
      Left (ScenarioFailure.MkUnofferedAnswer _ verb kind) -> do
        Spec.assertEqWith s "the prompt it answered" kind (Text.pack "AssignCombatDamage")
        Spec.assertBool s (case verb of Move.AssignDamage {} -> True; _ -> False) "the move named is the assignment"
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "the ill-divided assignment passed, dealing nothing"

  Spec.it s "the same attacker dividing its power is answered" $ do
    result <- runJson s registry (doubleBlocked "{\"$first\":1,\"$second\":1}")
    case result of
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right final -> Spec.assertEqWith s "both blockers died" (S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Goblin Piker")) S.bob final) 0

  -- CR 734.1 / 118.12a: a payment that fails is reversed, which returns its
  -- payer to the choice, so a script that wrote only the failing payment fails
  -- rather than passing on a spell countered as if bob had declined.
  Spec.it s "a failed Mana Leak payment is asked again, failing the script" $ do
    result <- runJson s registry leakUnpaid
    case result of
      Left (ScenarioFailure.MkUnscheduledPrompt _ _ _ decider kind _) -> do
        Spec.assertEqWith s "the prompt asked again" kind (Text.pack "ChooseToPay")
        Spec.assertEqWith s "of the payer" decider (Just (S.seatLabel S.bob))
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "the failed payment passed as a decline"

  -- CR 510.1e / 702.19b: a trampler's assignment short of lethal on its blocker
  -- is illegal, and the engine asks for it again, so a script that wrote only
  -- that assignment fails rather than passing on a combat that dealt nothing.
  Spec.it s "a trample assignment short of lethal is asked again, failing the script" $ do
    result <- runJson s registry trampleShort
    case result of
      Left (ScenarioFailure.MkUnscheduledPrompt _ _ step decider kind _) -> do
        Spec.assertEqWith s "the prompt asked again" kind (Text.pack "AssignCombatDamage")
        Spec.assertEqWith s "in the combat damage step" step S.combatDamage
        Spec.assertEqWith s "of the attacker's controller" decider (Just (S.seatLabel S.alice))
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "the short assignment passed, dealing nothing"

  -- A yield matching none offered names every one offered, whole units and
  -- all: a unit's production tags are what a script most easily leaves out.
  Spec.it s "a mana yield the source does not offer fails, naming the yields it does" $ do
    result <- runJson s registry (highlandLakeFor "Green")
    case result of
      Left (ScenarioFailure.MkUnexpectedActionChoice _ _ kind offers) -> do
        Spec.assertEqWith s "the prompt" kind (Text.pack "ChooseManaYield")
        Spec.assertEqWith s "the yields offered" offers (fmap (\colour -> Text.pack ("[" <> manaUnit colour <> "]")) ["Blue", "Red"])
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "the unoffered yield was accepted"

  -- The two ways a check can fail are never spelled alike: one that ran and
  -- read false, and one whose moment never came and so asserted nothing.
  Spec.it s "a check that reads false fails as a false check, naming what it saw" $ do
    result <- runJson s registry (attackThen "{\"turn\":1,\"step\":\"EndOfCombat\",\"player\":\"alice\",\"check\":{\"Life\":{\"player\":\"bob\",\"life\":17}}}" "[]")
    case result of
      Left (ScenarioFailure.MkCheckFailed (Just key) _ observed skipped) -> do
        Spec.assertEqWith s "the moment it ran at" key (When.MkWhen 1 S.endOfCombat (S.seatLabel S.alice) 0)
        Spec.assertEqWith s "what it saw" observed (Text.pack "18")
        Spec.assertEqWith s "nothing skipped before it" (Foldable.length skipped) 0
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "a false check passed"

  Spec.it s "a check whose moment never comes fails as unrun, not as false" $ do
    -- CR 514.3: no player receives priority in the cleanup step, so a check
    -- waiting for alice's priority there never runs.
    result <- runJson s registry (attackThen "{\"turn\":1,\"step\":\"Cleanup\",\"player\":\"alice\",\"check\":{\"Life\":{\"player\":\"bob\",\"life\":18}}}" "[]")
    case result of
      Left (ScenarioFailure.MkUnrunChecks _ _ entries) -> Spec.assertEqWith s "the unrun check" (Foldable.length entries) 1
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "an unrun check passed"

  Spec.it s "a false check names the earlier checks that never ran" $ do
    -- CR 514.3: the turn-1 cleanup check never runs; bob's turn-2 upkeep check
    -- then reads false and stops the run, which must not hide the first.
    result <- runJson s registry (attackThen "{\"turn\":1,\"step\":\"Cleanup\",\"player\":\"alice\",\"check\":{\"Life\":{\"player\":\"bob\",\"life\":18}}},{\"turn\":2,\"step\":\"Upkeep\",\"player\":\"bob\",\"check\":{\"Life\":{\"player\":\"bob\",\"life\":17}}}" "[]")
    case result of
      Left failure@(ScenarioFailure.MkCheckFailed (Just key) _ _ skipped) -> do
        Spec.assertEqWith s "the false check" key (When.MkWhen 2 (Phase.Beginning BeginningStep.Upkeep) (S.seatLabel S.bob) 0)
        Spec.assertEqWith s "the unrun check" (fmap Timed.when (Foldable.toList skipped)) [When.MkWhen 1 (Phase.Ending EndingStep.Cleanup) (S.seatLabel S.alice) 0]
        Spec.assertBool s (List.isInfixOf "never ran" (S.renderFailure failure)) "the unrun check is rendered"
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "a false check passed"

  Spec.it s "a final check runs where the run stopped, once the timeline is spent" $ do
    -- The attack is the last entry, so the run stops after the declare
    -- attackers step, before any damage: bob is still at 20 there.
    result <- runJson s registry (attackThen "" "[{\"Life\":{\"player\":\"bob\",\"life\":18}}]")
    case result of
      Left (ScenarioFailure.MkCheckFailed Nothing _ observed _) -> Spec.assertEqWith s "bob before damage" observed (Text.pack "20")
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "the final check read a state past the run's end"

  -- CR 730.1a: a subgame is a separate game with its own turns, so an entry
  -- answers its prompts only at its depth.
  Spec.it s "a subgame's prompt is not answered by a main-game entry at its turn and step" $ do
    result <- runJson s registry (subgameKeyedAt "" "")
    case result of
      Left (ScenarioFailure.MkUnscheduledPrompt nesting turn step _ kind _) -> do
        Spec.assertEqWith s "the subgame's depth" nesting 1
        Spec.assertEqWith s "its own turn and step" (turn, step) (1, Phase.Beginning BeginningStep.Untap)
        Spec.assertEqWith s "its first prompt" kind (Text.pack "Shuffle")
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "a main-game entry answered a subgame's prompt"

  Spec.it s "a check at a subgame's depth reads the subgame's prompt" $ do
    result <- runJson s registry (subgameKeyedAt "\"depth\":1," "{\"depth\":1,\"turn\":1,\"step\":\"Untap\",\"player\":\"bob\",\"check\":{\"View\":{\"of\":\"Prompt\",\"is\":null}}},")
    case result of
      Left (ScenarioFailure.MkCheckFailed (Just key) _ observed _) -> do
        Spec.assertEqWith s "the moment it ran at" key (When.MkWhen 1 (Phase.Beginning BeginningStep.Untap) (S.seatLabel S.bob) 1)
        Spec.assertBool s (List.isInfixOf "DeclareMulligan" (Text.unpack observed)) "it read bob's subgame mulligan"
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "a false subgame check passed"

  -- bob's 7 cards fill his subgame opening hand (CR 730.3), so the subgame
  -- reaches priority before he decks on his first draw. His main-game life is
  -- 15 and his subgame life 20 (CR 730.1a), so the depth-1 check reads the
  -- subgame's board, and the Ledger audits each game against its own.
  Spec.it s "a check at a subgame's depth runs at the subgame's priority" $ do
    result <- runJson s registry subgamePriority
    case result of
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right final -> Spec.assertEqWith s "bob paid half his 15, rounded up, in the main game" (S.lifeOf S.bob final) (Just 7)

  Spec.it s "a label naming a seat is not an object" $ do
    result <- runJson s registry (attackThenAttacking "$bob")
    case result of
      Left (ScenarioFailure.MkNotAnObject _) -> pure ()
      Left failure -> Spec.assertFailure s (S.renderFailure failure)
      Right _ -> Spec.assertFailure s "a seat was declared as an attacker"

  -- The web client's replay (Parun.Browser.Replay) reaches each position by
  -- the run itself: before each entry in the order taken, then the end.
  Spec.it s "a replay stops before the entry it reaches, and at the end past the last" $ do
    let piker = CardName.MkCardName (Text.pack "Goblin Piker")
        described stop = case stop of
          Stop.MkBefore taken timed asked -> (Just (taken, timed, Scenario.Prompt.kindOf (Asked.prompt asked)), S.countOnBattlefieldByName piker S.alice (Stop.state stop))
          Stop.MkEnded gs -> (Nothing, S.countOnBattlefieldByName piker S.alice gs)
    scenario <- either (Spec.assertFailure s . Text.unpack) pure pikerReplay
    let entry k = Foldable.toList (Seq.lookup k (Scenario.Type.timeline scenario))
        priority = Text.pack "ChooseAction"
    stops <- traverse (\k -> snd <$> Scenario.replay registry Scenario.unkept k scenario) [Just 0, Just 1, Just 2, Just 3, Nothing]
    Spec.assertEqWith
      s
      "each stop's entry, its question, and the Piker on the battlefield"
      (fmap (fmap described) stops)
      [ Right (fmap (\t -> (0, t, priority)) (Maybe.listToMaybe (entry 0)), 0),
        Right (fmap (\t -> (1, t, priority)) (Maybe.listToMaybe (entry 1)), 0),
        Right (fmap (\t -> (2, t, priority)) (Maybe.listToMaybe (entry 2)), 1),
        Right (Nothing, 1),
        Right (Nothing, 1)
      ]

  -- The web client's branch (Parun.Browser.Replay.branch) plays on by hand
  -- from where the replay stops: the question the stop shows, or past the
  -- last entry the step after the one the timeline is spent in.
  Spec.it s "a branch hands over at the replay's stop and plays on to the game's end" $ do
    scenario <- either (Spec.assertFailure s . Text.unpack) pure pikerReplay
    let piker = CardName.MkCardName (Text.pack "Goblin Piker")
        -- The hand passes and declines, noting each question's state.
        played at =
          State.runStateT
            (Scenario.branch (Registry.hoist Trans.lift registry) at (const False) (Answerer.MkAnswerer (\asked -> Scenario.quietAnswer (Asked.prompt asked) <$ State.modify' (|> Asked.game asked))) scenario)
            Seq.empty
        handed (outcome, asked) = (fmap GameState.result outcome, Seq.lookup 0 asked)
        described gs = (TurnRegisters.phase (GameState.turn gs), S.countOnBattlefieldByName piker S.alice gs)
    (_, stop) <- Scenario.replay registry Scenario.unkept (Just 1) scenario
    (atOne, atEnd) <- (,) <$> fmap handed (played 1) <*> fmap handed (played 3)
    Spec.assertEqWith s "the first question the hand answers is the stop's" (snd atOne) (either (const Nothing) (Just . Stop.state) stop)
    Spec.assertEqWith s "past the last entry, the hand starts in the next step" (fmap described (snd atEnd)) (Just (Phase.Combat CombatStep.BeginningOfCombat, 1))
    Spec.assertEqWith s "both play on until Bob draws from an empty library" (fst atOne, fst atEnd) (Right (Just (Result.Won S.alice)), Right (Just (Result.Won S.alice)))

-- Every scenario under data/scenarios: each file matches the schema parun
-- emits for it, and runs clean.
-- The corpus is one directory per source spec, so a root's scenarios are every
-- .json file beneath it, ascending by path.
loadSpec :: (Stack.HasCallStack, Monad n) => DataRoot.DataRoot -> Spec.Spec IO n -> n ()
loadSpec dataRoot s = Spec.describe s "Parun.Scenario.Load" $ do
  Spec.it s "listRoot finds scenarios in subdirectories, ascending by path" $ do
    found <- S.withCorpusDir "scenario-load-nested" [("b.json", Text.pack "{}"), ("notes.txt", Text.empty)] $ \dir -> do
      Directory.createDirectoryIfMissing True (dir <> "/sub")
      ByteString.writeFile (dir <> "/sub/a.json") (Encoding.encodeUtf8 (Text.pack "{}"))
      listed <- Load.listRoot dir
      pure (fmap (drop (Foldable.length dir)) listed)
    Spec.assertEqWith s "both .json files, the nested one included" found ["/b.json", "/sub/a.json"]

  -- script/build-web.sh writes them; the replay lists each scenario by its
  -- description (Parun.Browser.Replay.listing).
  Spec.it s "the titles decode as each scenario's description by its name" $ do
    let written = Text.pack "{\"combat/goblin-piker-attacks\":\"CR 506.4: Goblin Piker attacks\",\"shock-kills\":\"Shock's 2 damage\"}"
    Spec.assertEqWith s "the titles" (Load.parseTitles (Encoding.encodeUtf8 written)) (Right (Map.fromList [(Text.pack "combat/goblin-piker-attacks", Text.pack "CR 506.4: Goblin Piker attacks"), (Text.pack "shock-kills", Text.pack "Shock's 2 damage")]))

  -- The web client's replay lists it first (Parun.Web.Replay.picker).
  Spec.it s "the replay's manifest names only scenarios that exist" $ do
    let root = Load.rootIn dataRoot
    contents <- ByteString.readFile (Load.manifestPath dataRoot)
    themes <- either (Spec.assertFailure s . Text.unpack) pure (Load.parseManifest contents)
    missing <- Monad.filterM (fmap not . Directory.doesFileExist . (\name -> root <> "/" <> Text.unpack name <> ".json")) (Foldable.concat (Map.elems themes))
    Spec.assertEqWith s "the names with no file" missing []

-- A run looks up the cards it places and the names the engine asks, nothing
-- else: over a root holding a malformed file, a lookup that misses reaches
-- that file (Parun.Registry.fileRegistry's whole-root fallback) and the run
-- fails with MkInvalidCorpus naming it. The board places Goblin Piker; every
-- other string (seats, steps, zones, a label, a card the final check counts)
-- is no card the pool holds, and looking any of them up would fail the run.
-- The control places a card no file holds, whose lookup misses and so reaches
-- the file.
referenceSpec :: (Stack.HasCallStack, Monad n) => DataRoot.DataRoot -> Spec.Spec IO n -> n ()
referenceSpec dataRoot s = Spec.describe s "Scenario reference" $ do
  Spec.it s "a run looks up only the cards its scenario names" $ do
    piker <- S.pikerJson dataRoot
    let scenario card =
          "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"battlefield\":[{\"card\":\""
            <> card
            <> "\",\"label\":\"piker\"}]},{\"name\":\"bob\"}],\"active\":\"alice\",\"step\":\"PrecombatMain\"},"
            <> "\"timeline\":[{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"check\":{\"Count\":{\"player\":\"alice\",\"zone\":\"Battlefield\",\"card\":\""
            <> card
            <> "\",\"count\":1}}}],\"final\":[{\"Count\":{\"player\":\"bob\",\"zone\":\"Graveyard\",\"card\":\"Lightning Bolt\",\"count\":0}}]}"
    S.withCorpusDir "scenario-reference" [("goblin-piker.json", piker), ("bird-maiden.json", Text.pack "{oh no")] $ \dir -> do
      registry <- Registry.fileRegistry dir
      named <- runJson s registry (scenario "Goblin Piker")
      case named of
        Left failure -> Spec.assertFailure s ("a run naming only Goblin Piker failed: " <> S.renderFailure failure)
        Right _ -> pure ()
      missing <- runJson s registry (scenario "Goblin Pikers")
      case missing of
        Left (ScenarioFailure.MkInvalidCorpus err) -> Spec.assertEqWith s "the control's miss fails the run, naming the malformed file" (fmap (List.isInfixOf "bird-maiden.json") (InvalidCorpus.problems err)) [True]
        Left failure -> Spec.assertFailure s ("the control's miss failed otherwise: " <> S.renderFailure failure)
        Right _ -> Spec.assertFailure s "the control's miss should reach the malformed file"

  -- The run's own fetch: a name the engine asks (CR 108.1, the name alice
  -- chooses as Runed Halo enters, CR 614.1c) and the board never placed.
  -- Plains is filed under its name and never reaches the malformed file;
  -- Goblin Piker is in no file, so its lookup falls back to the whole root.
  Spec.it s "a name the engine asks that reaches a malformed card file fails the run, naming it" $ do
    plains <- S.committedJson dataRoot "plains.json"
    halo <- S.committedJson dataRoot "runed-halo.json"
    let scenario name =
          "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"battlefield\":[{\"card\":\"Plains\",\"label\":\"a1\"},{\"card\":\"Plains\",\"label\":\"a2\"}],\"hand\":[{\"card\":\"Runed Halo\",\"label\":\"halo\"}],\"library\":[{\"card\":\"Plains\"}]},{\"name\":\"bob\",\"library\":[{\"card\":\"Plains\"}]}],\"active\":\"alice\",\"step\":\"PrecombatMain\"},"
            <> "\"timeline\":[{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":{\"Cast\":{\"object\":\"$halo\",\"mana\":[\"$a1\",\"$a2\"]}}},"
            <> "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":\"Pass\"},"
            <> "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":{\"Answer\":{\"prompt\":\"ChooseCardName\",\"with\":\""
            <> name
            <> "\"}}}],\"final\":[{\"Count\":{\"player\":\"alice\",\"zone\":\"Battlefield\",\"card\":\"Runed Halo\",\"count\":1}}]}"
    S.withCorpusDir "scenario-reference-asked" [("plains.json", plains), ("runed-halo.json", halo), ("bird-maiden.json", Text.pack "{oh no")] $ \dir -> do
      registry <- Registry.fileRegistry dir
      broken <- runJson s registry (scenario "Goblin Piker")
      case broken of
        Left (ScenarioFailure.MkInvalidCorpus err) -> Spec.assertEqWith s "the asked name fails the run, naming the malformed file" (fmap (List.isInfixOf "bird-maiden.json") (InvalidCorpus.problems err)) [True]
        Left failure -> Spec.assertFailure s ("the asked name failed the run otherwise: " <> S.renderFailure failure)
        Right _ -> Spec.assertFailure s "the asked name should reach the malformed file"
      sound <- runJson s registry (scenario "Plains")
      case sound of
        Left failure -> Spec.assertFailure s ("a name filed under itself failed the run: " <> S.renderFailure failure)
        Right _ -> pure ()

-- Runs each perturbation as a real game: a check the run never reads survives
-- its perturbation, and one it reads does not.
perturbSpec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
perturbSpec s registry = Spec.describe s "Parun.Scenario.Perturb" $ do
  let decode :: (Stack.HasCallStack) => String -> m Scenario.Type.Scenario
      decode json = case Common.parse (Text.pack json) >>= Codec.decode Codec.Scenario.codec of
        Left problem -> Spec.assertFailure s (Text.unpack problem)
        Right scenario -> pure scenario
      passes scenario = fmap (either (const False) (const True)) (Scenario.run registry scenario)
      -- bob draws one Swamp past alice's tapped Howling Mine.
      mine final =
        "{\"description\":\"mine\",\"board\":{\"active\":\"bob\",\"step\":\"Upkeep\",\"turn\":2,\"seats\":["
          <> "{\"name\":\"bob\",\"library\":[{\"card\":\"Swamp\"},{\"card\":\"Swamp\"}]},"
          <> "{\"name\":\"alice\",\"battlefield\":[{\"card\":\"Howling Mine\",\"label\":\"mine\",\"tapped\":true}],\"library\":[{\"card\":\"Plains\"}]}]},"
          <> "\"timeline\":[{\"turn\":2,\"step\":\"PrecombatMain\",\"player\":\"bob\",\"check\":{\"Count\":{\"player\":\"bob\",\"zone\":\"Hand\",\"card\":\"Swamp\",\"count\":1}}}],"
          <> "\"final\":["
          <> final
          <> "]}"
      tapped = "{\"Tapped\":{\"object\":\"$mine\",\"tapped\":true}}"
      noAttackers = "{\"Attackers\":{\"attackers\":{}}}"
      mineUntapped = Check.Tapped (TappedIs.MkTappedIs (Reference.Labelled (Label.MkLabel (Text.pack "mine"))) TapState.Untapped)
      mineTapped = Check.Tapped (TappedIs.MkTappedIs (Reference.Labelled (Label.MkLabel (Text.pack "mine"))) TapState.Tapped)
  Spec.it s "a scenario whose every check is read reports only the check it cannot perturb" $ do
    scenario <- decode (mine (tapped <> "," <> noAttackers))
    found <- Perturb.findings passes scenario
    Spec.assertEqWith s "the empty attackers check alone, skipped" found (Seq.singleton (Perturb.Skipped (Perturb.InFinal 1) (Check.Attackers (AttackersAre.MkAttackersAre Map.empty))))
  Spec.it s "a final check the run never reads is reported surviving its perturbation" $ do
    scenario <- decode (mine tapped)
    -- A run that drops the final checks, so the Tapped check is vacuous; the
    -- timeline's Count is still read, and is not reported.
    found <- Perturb.findings (\candidate -> passes candidate {Scenario.Type.final = Seq.empty}) scenario
    Spec.assertEqWith s "the Tapped check, flipped" found (Seq.singleton (Perturb.Survived (Perturb.MkPerturbation (Perturb.InFinal 0) mineTapped mineUntapped)))

corpusSpec :: (Stack.HasCallStack, MonadIO.MonadIO n) => DataRoot.DataRoot -> Spec.Spec IO n -> Registry.Registry IO -> n ()
corpusSpec dataRoot s registry = Spec.describe s "Scenarios" $ do
  -- Listed, not decoded: each case is named for its file and decodes it in its
  -- body, so building the test tree reads no scenario.
  let root = Load.rootIn dataRoot
  paths <- MonadIO.liftIO (Load.listRoot root)
  Foldable.traverse_ (scenarioCase s registry) paths

-- The emitted document rooted at the scenario branch, for the reason
-- Parun.CardsSpec roots it at the card's.
scenarioSchema :: Define.Document
scenarioSchema = Schema.document {Define.root = Schema.scenario}
{-# NOINLINE scenarioSchema #-}

scenarioCase :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> FilePath -> n ()
scenarioCase s registry path =
  let name = reverse (takeWhile (/= '/') (reverse path))
   in Spec.it s name $ do
        -- cabal sdist packs a ustar archive, whose name field holds 100 bytes.
        Spec.assertBool s (ByteString.length (Encoding.encodeUtf8 (Text.pack name)) <= 100) (path <> ": a file name of at most 100 bytes")
        bytes <- ByteString.readFile path
        -- Parsed once, for the schema and the codec both.
        case Encoding.Extra.decodeUtf8 bytes >>= Common.parse of
          Left problem -> Spec.assertFailure s (path <> ": " <> Text.unpack problem)
          Right value -> do
            Spec.assertEqWith s (path <> ": matches the scenario schema") (Validate.validate scenarioSchema value) []
            case Codec.decode Codec.Scenario.codec value of
              Left problem -> Spec.assertFailure s (path <> ": " <> Text.unpack problem)
              Right scenario -> do
                result <- Scenario.run registry scenario
                case result of
                  Left failure -> Spec.assertFailure s (path <> ": " <> Text.unpack (Scenario.Type.description scenario) <> ": " <> S.renderFailure failure)
                  Right _ -> pure ()

-- One scenario decoded and run, failing the case if it will not decode.

-- | A board where Alice casts Goblin Piker, passes, and sees it on the
-- battlefield; each seat's library holds one Mountain.
pikerReplay :: Either Text.Text Scenario.Type.Scenario
pikerReplay =
  let json =
        "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"manaPool\":\"RR\",\"hand\":[{\"card\":\"Goblin Piker\",\"label\":\"piker\"}],\"library\":[{\"card\":\"Mountain\"}]},{\"name\":\"bob\",\"library\":[{\"card\":\"Mountain\"}]}],\"active\":\"alice\",\"step\":\"PrecombatMain\"},"
          <> "\"timeline\":[{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":{\"Cast\":{\"object\":\"$piker\"}}},"
          <> "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":\"Pass\"},"
          <> "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"check\":{\"Count\":{\"player\":\"alice\",\"zone\":\"Battlefield\",\"card\":\"Goblin Piker\",\"count\":1}}}]}"
   in Common.parse (Text.pack json) >>= Codec.decode Codec.Scenario.codec

runJson :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> m (Either ScenarioFailure.ScenarioFailure GameState.GameState)
runJson s registry json = case Common.parse (Text.pack json) >>= Codec.decode Codec.Scenario.codec of
  Left problem -> Spec.assertFailure s (Text.unpack problem)
  Right scenario -> Scenario.run registry scenario

-- Actions that stand off the stack, each with alice's seat, the Take and the
-- answers it asks for: a Forest tapped for mana, a Misthoof Kirin turned face
-- up, which triggers nothing, and a Mystic Gate, whose hybrid cost is announced
-- (CR 601.2b) before anything has changed.
standingTakes :: [(String, String, String, [String])]
standingTakes =
  let ready label card = "{\"card\":\"" <> card <> "\",\"label\":\"" <> label <> "\",\"ready\":true}"
      made color = "{\"manaType\":{\"type\":\"Colored\",\"value\":\"" <> color <> "\"},\"tags\":[{\"CardType\":\"Land\"}],\"retention\":\"Ordinary\",\"restriction\":null,\"rider\":null,\"sourceChoices\":null}"
      answer kind with = "\"do\":{\"Answer\":{\"prompt\":\"" <> kind <> "\",\"with\":" <> with <> "}}"
   in [ ( "mana ability",
          "\"battlefield\":[" <> ready "forest" "Forest" <> "]",
          "{\"action\":\"ActivateManaAbility $forest\"}",
          []
        ),
        ( "turn face up",
          "\"battlefield\":[{\"card\":\"Misthoof Kirin\",\"label\":\"kirin\",\"faceDown\":\"Morphed\",\"ready\":true}," <> ready "p1" "Plains" <> "," <> ready "p2" "Plains" <> "]",
          "{\"action\":\"TurnFaceUp $kirin\",\"mana\":[\"$p1\",\"$p2\"]}",
          []
        ),
        ( "mana ability announcing a hybrid symbol",
          "\"manaPool\":\"WU\",\"battlefield\":[" <> ready "gate" "Mystic Gate" <> "]",
          "{\"action\":\"ActivateManaAbility $gate\",\"mana\":[null],\"yields\":[[" <> made "White" <> "," <> made "Blue" <> "]]}",
          [answer "AnnounceHybridHalf" "{\"type\":\"Colored\",\"value\":\"White\"}"]
        )
      ]

-- alice's Ornate Kanzashi exiles bob's top card, a Mountain she may play this
-- turn, and she refuses to.
kanzashiRefusingLand :: String
kanzashiRefusingLand =
  let entry player body = "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"" <> player <> "\"," <> body <> "}"
      ready label card = "{\"card\":\"" <> card <> "\",\"label\":\"" <> label <> "\",\"ready\":true}"
   in "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"battlefield\":["
        <> List.intercalate "," [ready "kanzashi" "Ornate Kanzashi", ready "i1" "Island", ready "i2" "Island"]
        <> "]},{\"name\":\"bob\",\"library\":[{\"card\":\"Mountain\"},{\"card\":\"Island\"}]}],\"active\":\"alice\",\"step\":\"PrecombatMain\"},\"timeline\":["
        <> List.intercalate
          ","
          [ entry "alice" "\"do\":{\"Activate\":{\"object\":\"$kanzashi\",\"mana\":[\"$i1\",\"$i2\"]}}",
            entry "alice" "\"do\":\"Pass\"",
            entry "bob" "\"do\":\"Pass\"",
            entry "alice" "\"refuse\":{\"PlayLand\":\"Mountain\"}"
          ]
        <> "]}"

-- alice casts Roaming Ghostlight and its enters trigger refuses `refused`
-- before returning bob's Hill Giant.
ghostlightRefusing :: String -> String
ghostlightRefusing refused =
  let entry body = "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\"," <> body <> "}"
      library = "\"library\":[" <> List.intercalate "," (replicate 5 "{\"card\":\"Island\"}") <> "]"
   in "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"hand\":[{\"card\":\"Roaming Ghostlight\",\"label\":\"spell\"}],\"manaPool\":\"CCCUU\","
        <> library
        <> "},{\"name\":\"bob\",\"battlefield\":[{\"card\":\"Hill Giant\",\"label\":\"giant\",\"ready\":true},{\"card\":\"Roaming Ghostlight\",\"label\":\"spirit\",\"ready\":true}],"
        <> library
        <> "}],\"active\":\"alice\",\"step\":\"PrecombatMain\"},\"timeline\":["
        <> List.intercalate
          ","
          [ entry "\"do\":{\"Cast\":{\"object\":\"$spell\"}}",
            entry "\"do\":\"Pass\"",
            entry ("\"refuse\":{\"ChooseTargets\":" <> refused <> "}"),
            entry "\"do\":{\"ChooseTargets\":{\"target\":[\"$giant\"]}}",
            entry "\"do\":\"Pass\""
          ]
        <> "]}"

-- alice casts Yoshimaru, Scrappy Stray and its enters trigger refuses
-- `refused`, then chooses `chosen`. Her Goblin Piker gives `mine` a second
-- candidate, so the targets are asked (CR 601.2c).
yoshimaruRefusing :: String -> String -> String
yoshimaruRefusing refused chosen =
  let entry body = "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\"," <> body <> "}"
      library = "\"library\":[" <> List.intercalate "," (replicate 3 "{\"card\":\"Island\"}") <> "]"
   in "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"hand\":[{\"card\":\"Yoshimaru, Scrappy Stray\",\"label\":\"yosh\"}],\"manaPool\":\"GG\","
        <> "\"battlefield\":[{\"card\":\"Hill Giant\",\"label\":\"giant\",\"ready\":true},{\"card\":\"Goblin Piker\"}],"
        <> library
        <> "},{\"name\":\"bob\",\"battlefield\":[{\"card\":\"Grizzly Bears\",\"label\":\"bears\",\"ready\":true}],"
        <> library
        <> "}],\"active\":\"alice\",\"step\":\"PrecombatMain\"},\"timeline\":["
        <> List.intercalate
          ","
          [ entry "\"do\":{\"Cast\":{\"object\":\"$yosh\"}}",
            entry "\"do\":\"Pass\"",
            entry ("\"refuse\":{\"ChooseTargets\":" <> refused <> "}"),
            entry ("\"do\":{\"ChooseTargets\":" <> chosen <> "}"),
            entry "\"do\":\"Pass\""
          ]
        <> "]}"

-- alice casts Venerated Loxodon at once, convoking `taps` from four Goblin
-- Pikers and a Palace Guard.
convokeLoxodon :: [String] -> String
convokeLoxodon taps =
  let ready label card = "{\"card\":\"" <> card <> "\",\"label\":\"" <> label <> "\",\"ready\":true}"
      creatures = fmap (\n -> ready ("p" <> show n) "Goblin Piker") [1 :: Int .. 4] <> [ready "guard" "Palace Guard"]
   in "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"battlefield\":["
        <> List.intercalate "," creatures
        <> "],\"hand\":[{\"card\":\"Venerated Loxodon\",\"label\":\"lox\"}]},{\"name\":\"bob\"}],\"active\":\"alice\",\"step\":\"PrecombatMain\"},"
        <> "\"timeline\":[{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":{\"Answer\":{\"prompt\":\"ChooseTaps\",\"with\":["
        <> List.intercalate "," (fmap show taps)
        <> "]}}},{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":{\"Cast\":{\"object\":\"$lox\",\"cost\":[],\"costOrder\":[0,1]}}}]}"

-- alice foretells Augury Raven on turn 1 and casts it on turn 3: when `short`,
-- from one floating {U} alone, tapping nothing during the cast.
castForetold :: Bool -> String
castForetold short =
  let islands = List.intercalate "," (fmap (\n -> "{\"card\":\"Island\",\"label\":\"i" <> show n <> "\",\"ready\":true}") [1 :: Int .. 4])
      library = List.intercalate "," (replicate 4 "{\"card\":\"Island\"}")
      entry turn body = "{\"turn\":" <> show (turn :: Int) <> ",\"step\":\"PrecombatMain\",\"player\":\"alice\"," <> body <> "}"
      cast =
        if short
          then [entry 3 "\"do\":{\"Take\":{\"action\":\"ActivateManaAbility $i1\"}}", entry 3 "\"do\":{\"Cast\":{\"object\":\"Augury Raven\",\"mana\":[null]}}"]
          else [entry 3 "\"do\":{\"Cast\":{\"object\":\"Augury Raven\",\"mana\":[\"$i1\",\"$i2\",null]}}"]
   in "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"battlefield\":["
        <> islands
        <> "],\"hand\":[{\"card\":\"Augury Raven\",\"label\":\"raven\"}],\"library\":["
        <> library
        <> "]},{\"name\":\"bob\",\"library\":["
        <> library
        <> "]}],\"active\":\"alice\",\"step\":\"PrecombatMain\"},\"timeline\":["
        <> List.intercalate "," (entry 1 "\"do\":{\"Take\":{\"action\":\"Foretell $raven\",\"mana\":[\"$i1\",\"$i2\",null]}}" : cast)
        <> "]}"

-- alice crews Consulate Dreadnought (crew 6) by tapping `taps` from a Hill
-- Giant (power 3) and a Blind-Spot Giant (power 4).
crewDreadnought :: [String] -> String
crewDreadnought taps =
  "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"battlefield\":[{\"card\":\"Consulate Dreadnought\",\"label\":\"vehicle\",\"ready\":true},{\"card\":\"Blind-Spot Giant\",\"label\":\"blind\",\"ready\":true},{\"card\":\"Hill Giant\",\"label\":\"giant\",\"ready\":true}]},{\"name\":\"bob\"}],\"active\":\"alice\",\"step\":\"PrecombatMain\"},"
    <> "\"timeline\":[{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":{\"Answer\":{\"prompt\":\"ChooseTapsForTotalPower\",\"with\":["
    <> List.intercalate "," (fmap show taps)
    <> "]}}},{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":{\"Activate\":{\"object\":\"$vehicle\",\"ability\":0}}}]}"

-- bob casts a Goblin Piker, alice Mana Leaks it, and bob agrees to pay {3}
-- but taps nothing.
leakUnpaid :: String
leakUnpaid =
  "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"battlefield\":[{\"card\":\"Island\",\"label\":\"i1\"},{\"card\":\"Island\",\"label\":\"i2\"}],\"hand\":[{\"card\":\"Mana Leak\",\"label\":\"leak\"}]},"
    <> "{\"name\":\"bob\",\"battlefield\":[{\"card\":\"Mountain\",\"label\":\"m1\"},{\"card\":\"Mountain\",\"label\":\"m2\"},{\"card\":\"Ancient Tomb\",\"label\":\"tomb\"},{\"card\":\"Island\",\"label\":\"bi\"}],\"hand\":[{\"card\":\"Goblin Piker\",\"label\":\"piker\"}]}],\"active\":\"bob\",\"step\":\"PrecombatMain\"},"
    <> "\"timeline\":[{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"bob\",\"do\":{\"Cast\":{\"object\":\"$piker\",\"mana\":[\"$m1\",\"$m2\",null]}}},"
    <> "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":{\"Cast\":{\"object\":\"$leak\",\"mana\":[\"$i1\",\"$i2\"]}}},"
    <> "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":\"Pass\"},"
    <> "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"bob\",\"do\":{\"ChooseToPay\":{\"decision\":\"Pays\",\"mana\":[null]}}}]}"

-- alice taps her Highland Lake for one `colour` mana.
highlandLakeFor :: String -> String
highlandLakeFor colour =
  "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"battlefield\":[{\"card\":\"Highland Lake\",\"label\":\"lake\",\"ready\":true}]},{\"name\":\"bob\"}],\"active\":\"alice\",\"step\":\"PrecombatMain\"},"
    <> "\"timeline\":[{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":{\"Take\":{\"action\":\"ActivateManaAbility $lake\",\"yields\":[["
    <> manaUnit colour
    <> "]]}}}]}"

-- One unrestricted mana of `colour` from a land, as Parun.Codec.ManaUnit writes it.
manaUnit :: String -> String
manaUnit colour = "{\"manaType\":{\"type\":\"Colored\",\"value\":\"" <> colour <> "\"},\"tags\":[{\"CardType\":\"Land\"}],\"retention\":\"Ordinary\",\"restriction\":null,\"rider\":null,\"sourceChoices\":null}"

-- alice's Colossal Dreadmaw (6/6 trample), blocked by bob's War Mammoth (3/3),
-- assigns 2 to the Mammoth and 4 to bob.
trampleShort :: String
trampleShort =
  "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"battlefield\":[{\"card\":\"Colossal Dreadmaw\",\"label\":\"dreadmaw\",\"ready\":true}]},"
    <> "{\"name\":\"bob\",\"battlefield\":[{\"card\":\"War Mammoth\",\"label\":\"mammoth\",\"ready\":true}]}],\"active\":\"alice\",\"step\":\"DeclareAttackers\"},"
    <> "\"timeline\":[{\"turn\":1,\"step\":\"DeclareAttackers\",\"player\":\"alice\",\"do\":{\"Attack\":[\"$dreadmaw\"]}},"
    <> "{\"turn\":1,\"step\":\"DeclareBlockers\",\"player\":\"bob\",\"do\":{\"Block\":{\"$mammoth\":[\"$dreadmaw\"]}}},"
    <> "{\"turn\":1,\"step\":\"CombatDamage\",\"player\":\"alice\",\"source\":\"$dreadmaw\",\"do\":{\"AssignDamage\":{\"$mammoth\":2,\"$bob\":4}}}]}"

-- alice's Piker, blocked by two of bob's, assigns its damage as `assignment`.
doubleBlocked :: String -> String
doubleBlocked assignment =
  "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"battlefield\":[{\"card\":\"Goblin Piker\",\"label\":\"attacker\",\"ready\":true}]},"
    <> "{\"name\":\"bob\",\"battlefield\":[{\"card\":\"Goblin Piker\",\"label\":\"first\",\"ready\":true},{\"card\":\"Goblin Piker\",\"label\":\"second\",\"ready\":true}]}],\"active\":\"alice\",\"step\":\"DeclareAttackers\"},"
    <> "\"timeline\":[{\"turn\":1,\"step\":\"DeclareAttackers\",\"player\":\"alice\",\"do\":{\"Attack\":[\"$attacker\"]}},"
    <> "{\"turn\":1,\"step\":\"DeclareBlockers\",\"player\":\"bob\",\"do\":{\"Block\":{\"$first\":[\"$attacker\"],\"$second\":[\"$attacker\"]}}},"
    <> "{\"turn\":1,\"step\":\"CombatDamage\",\"player\":\"alice\",\"source\":\"$attacker\",\"do\":{\"AssignDamage\":"
    <> assignment
    <> "}},{\"turn\":1,\"step\":\"EndOfCombat\",\"player\":\"alice\",\"check\":{\"Life\":{\"player\":\"bob\",\"life\":20}}}]}"

-- alice's settled Piker attacks bob, then `entry` (if any) and `final`.
attackThen :: String -> String -> String
attackThen entry final =
  "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"battlefield\":[{\"card\":\"Goblin Piker\",\"label\":\"attacker\",\"ready\":true}]},{\"name\":\"bob\"}],\"active\":\"alice\",\"step\":\"DeclareAttackers\"},"
    <> "\"timeline\":[{\"turn\":1,\"step\":\"DeclareAttackers\",\"player\":\"alice\",\"do\":{\"Attack\":[\"$attacker\"]}}"
    <> (if Foldable.null entry then "" else "," <> entry)
    <> "],\"final\":"
    <> final
    <> "}"

-- alice casts Shahrazad and wins it on bob's 3-card library (CR
-- 730.3): its setup entries carry `nesting` before their keys, and `checks`
-- precede them.
subgameKeyedAt :: String -> String -> String
subgameKeyedAt nesting checks =
  let entry body = "{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\"," <> body <> "}"
      sub player body = "{" <> nesting <> "\"turn\":1,\"step\":\"Untap\",\"player\":\"" <> player <> "\"," <> body <> "}"
      mountains from to = "[" <> List.intercalate "," (fmap (\k -> if k == (1 :: Int) then "\"Mountain\"" else "\"Mountain#" <> show k <> "\"") [from .. to]) <> "]"
      library n = "\"library\":[" <> List.intercalate "," (replicate n "{\"card\":\"Mountain\"}") <> "]"
      shuffle refs = "\"do\":{\"Answer\":{\"prompt\":\"Shuffle\",\"with\":" <> refs <> "}}"
      keep = "\"do\":{\"Answer\":{\"prompt\":\"DeclareMulligan\",\"with\":\"Keep\"}}"
   in "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"manaPool\":\"WW\",\"hand\":[{\"card\":\"Shahrazad\",\"label\":\"subgame\"}],"
        <> library 8
        <> "},{\"name\":\"bob\","
        <> library 3
        <> "}],\"active\":\"alice\",\"step\":\"PrecombatMain\"},\"timeline\":["
        <> checks
        <> List.intercalate
          ","
          [ entry "\"do\":{\"Cast\":{\"object\":\"$subgame\"}}",
            entry "\"do\":\"Pass\"",
            entry "\"do\":{\"Answer\":{\"prompt\":\"RandomFirstPlayer\",\"with\":\"alice\"}}",
            sub "alice" (shuffle (mountains 1 8)),
            sub "alice" (shuffle (mountains 9 11)),
            sub "alice" keep,
            sub "bob" keep,
            entry (shuffle (mountains 1 8)),
            entry (shuffle (mountains 9 11)),
            entry "\"check\":{\"Life\":{\"player\":\"bob\",\"life\":10}}"
          ]
        <> "]}"

-- alice casts Shahrazad against bob's 7-card library, with a depth-1
-- check at alice's first subgame main phase.
subgamePriority :: String
subgamePriority =
  "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"manaPool\":\"WW\",\"hand\":[{\"card\":\"Shahrazad\",\"label\":\"subgame\"}],\"library\":[{\"card\":\"Mountain\"},{\"card\":\"Mountain\"},{\"card\":\"Mountain\"},{\"card\":\"Mountain\"},{\"card\":\"Mountain\"},{\"card\":\"Mountain\"},{\"card\":\"Mountain\"},{\"card\":\"Mountain\"}]},{\"name\":\"bob\",\"life\":15,\"library\":[{\"card\":\"Mountain\"},{\"card\":\"Mountain\"},{\"card\":\"Mountain\"},{\"card\":\"Mountain\"},{\"card\":\"Mountain\"},{\"card\":\"Mountain\"},{\"card\":\"Mountain\"}]}],\"active\":\"alice\",\"step\":\"PrecombatMain\"},\"timeline\":[{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":{\"Cast\":{\"object\":\"$subgame\"}}},{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":\"Pass\"},{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":{\"Answer\":{\"prompt\":\"RandomFirstPlayer\",\"with\":\"alice\"}}},{\"turn\":1,\"step\":\"Untap\",\"player\":\"alice\",\"depth\":1,\"do\":{\"Answer\":{\"prompt\":\"Shuffle\",\"with\":[\"Mountain\",\"Mountain#2\",\"Mountain#3\",\"Mountain#4\",\"Mountain#5\",\"Mountain#6\",\"Mountain#7\",\"Mountain#8\"]}}},{\"turn\":1,\"step\":\"Untap\",\"player\":\"alice\",\"depth\":1,\"do\":{\"Answer\":{\"prompt\":\"Shuffle\",\"with\":[\"Mountain#9\",\"Mountain#10\",\"Mountain#11\",\"Mountain#12\",\"Mountain#13\",\"Mountain#14\",\"Mountain#15\"]}}},{\"turn\":1,\"step\":\"Untap\",\"player\":\"alice\",\"depth\":1,\"do\":{\"Answer\":{\"prompt\":\"DeclareMulligan\",\"with\":\"Keep\"}}},{\"turn\":1,\"step\":\"Untap\",\"player\":\"bob\",\"depth\":1,\"do\":{\"Answer\":{\"prompt\":\"DeclareMulligan\",\"with\":\"Keep\"}}},{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"depth\":1,\"check\":{\"Life\":{\"player\":\"bob\",\"life\":20}}},{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":{\"Answer\":{\"prompt\":\"Shuffle\",\"with\":[\"Mountain\",\"Mountain#2\",\"Mountain#3\",\"Mountain#4\",\"Mountain#5\",\"Mountain#6\",\"Mountain#7\",\"Mountain#8\"]}}},{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"do\":{\"Answer\":{\"prompt\":\"Shuffle\",\"with\":[\"Mountain#2\",\"Mountain#3\",\"Mountain#4\",\"Mountain#5\",\"Mountain#6\",\"Mountain#7\",\"Mountain#8\"]}}},{\"turn\":1,\"step\":\"PrecombatMain\",\"player\":\"alice\",\"check\":{\"Life\":{\"player\":\"bob\",\"life\":7}}}]}"

-- The same board, attacking with whatever `attacker` names.
attackThenAttacking :: String -> String
attackThenAttacking attacker =
  "{\"description\":\"x\",\"board\":{\"seats\":[{\"name\":\"alice\",\"battlefield\":[{\"card\":\"Goblin Piker\",\"label\":\"attacker\",\"ready\":true}]},{\"name\":\"bob\"}],\"active\":\"alice\",\"step\":\"DeclareAttackers\"},"
    <> "\"timeline\":[{\"turn\":1,\"step\":\"DeclareAttackers\",\"player\":\"alice\",\"do\":{\"Attack\":[\""
    <> attacker
    <> "\"]}}]}"

-- Alice answering a ChooseManaSource prompt that offers the first of two settled
-- Forests with this reference, flagged unoffered or not: the rehearsal's answer
-- and the second Forest's id.
manaSourceAnswer :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> Bool -> m (Either ScenarioFailure.ScenarioFailure (Maybe ObjectId.ObjectId, ObjectId.ObjectId))
manaSourceAnswer s registry named flagged = do
  let setup = S.duel S.precombatMain [S.settled "f1" "Forest", S.settled "f2" "Forest"] []
      answer = Answer.MkAnswer (Text.pack "ChooseManaSource") (Reply.Text (Text.pack named)) flagged
      script = S.turn 1 [S.on S.precombatMain S.alice (Move.Answer answer)]
  built <- S.buildBoardOrFail s registry setup
  case (Map.lookup (Label.MkLabel (Text.pack "f1")) (Staged.objects built), Map.lookup (Label.MkLabel (Text.pack "f2")) (Staged.objects built)) of
    (Just first, Just second) -> do
      let prompt = Prompt.ChooseManaSource (Decider.MkDecider S.alice) S.alice (ManaCost.MkManaCost []) (first :| []) Nothing
      pure (fmap (\(chosen, _) -> (chosen, second)) (Scenario.rehearse script built (Game.ask prompt)))
    _ -> Spec.assertFailure s "the board omitted an alias"
