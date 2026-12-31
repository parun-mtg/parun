{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Play.Game, Parun.Play.Wording and Parun.Play.Command's game
-- and branch: who plays first, the card names a seat may choose, how a
-- seat's view and a finished game are worded for people, what a saved game
-- says it was played with, a game played on from a position of its
-- recording, and when a bot's decision clock runs out (Command.timed).
module Parun.PlaySpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.Except as Except
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.IORef as IORef
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.BotSpec as BotSpec
import qualified Parun.CastProhibitionSpec as CastProhibitionSpec
import qualified Parun.Codec.Scenario as Codec.Scenario
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Departure as Departure
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game.Engine
import qualified Parun.Engine.PlayerView as PlayerView
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Exceptions.Conceded as Conceded
import qualified Parun.Exceptions.Leaving as Leaving
import qualified Parun.Extra.Clock as Clock
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Extra.Natural as Natural
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Command.Config as Config
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Key as Key
import qualified Parun.Play.Record as Record
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Sideboarding as Sideboarding
import qualified Parun.Play.Wording as Wording
import qualified Parun.Registry as Registry
import qualified Parun.RemoteSeatSpec as RemoteSeatSpec
import qualified Parun.ResolveSpec as ResolveSpec
import qualified Parun.Scenario as Scenario.Runner
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Answer as Answer
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.BecameAttached as BecameAttached
import qualified Parun.Types.BecameUnattached as BecameUnattached
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CoinFlipped as CoinFlipped
import qualified Parun.Types.Convoking as Convoking
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.Entry as Entry
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Expended as Expended
import qualified Parun.Types.FirstTurn as FirstTurn
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Generator as Generator
import qualified Parun.Types.Label as Label
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.Misplay as Misplay
import qualified Parun.Types.Move as Move
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.MulliganDecision as MulliganDecision
import qualified Parun.Types.MulliganOffer as MulliganOffer
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Observer as Observer
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCountersPlaced as PlayerCountersPlaced
import qualified Parun.Types.PlayerCountersRemoved as PlayerCountersRemoved
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView.Type
import qualified Parun.Types.Program as Program
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Types.Result as Result
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.Scenario as Scenario
import qualified Parun.Types.Start as Start
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.Stop as Stop
import qualified Parun.Types.TeamId as TeamId
import qualified Parun.Types.Timed as Timed
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.When as When
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Web.Link as Link
import qualified Parun.Web.Log as Log

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Play" $ do
  Spec.it s "CR 122.1 a counter is told by the name the card prints" $
    Spec.assertEq
      s
      (fmap (Wording.counters 2) [CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "charge")), CounterKind.powerToughness 1 0, CounterKind.powerToughness (-1) (-2), CounterKind.PlusOnePlusOne])
      (fmap Text.pack ["2 charge counters", "2 +1/+0 counters", "2 -1/-2 counters", "2 +1/+1 counters"])

  Spec.it s "a run of one player's draws is told as one" $ do
    gs <- started s registry
    let drew pid n = LoggedEvent.MkLoggedEvent (EventGroup.MkEventGroup n) (GameEvent.Drew (Drew.MkDrew pid n False (ObjectId.MkObjectId 1)))
        view = PlayerView.viewFor (Viewpoint.Seat S.alice) (witnessing [drew S.bob 1, drew S.bob 2, drew S.alice 1, drew S.bob 3] gs)
    Spec.assertEqWith s "told" (filter (Text.isInfixOf (Text.pack " draws ")) (told view)) [Text.pack "Player 2 draws 2 cards.", Text.pack "Player 1 draws a card.", Text.pack "Player 2 draws a card."]

  Spec.it s "CR 100.4 / 400.11a a card moved into the deck between games is in the next game, one moved out is outside it, and a rematch has neither moved" $ do
    reference <- fmap S.fixtureRegistry (traverse (S.cardOf s registry) ["Grizzly Bears", "Lightning Bolt", "Forest"])
    let forest = Text.pack "30 Forest\n"
        list = Text.pack "4 Lightning Bolt\n30 Forest\n\nSideboard\n2 Grizzly Bears\n"
        match = Series.after (Just S.alice) (Series.MkWonBy S.alice) (Series.new [list, forest])
        dealt = Link.MkDealt ((Text.pack "one", list) :| [(Text.pack "two", forest)]) Nothing [] [] Map.empty GameSettings.plain Nothing (Just match) Nothing
        swap = Sideboarding.into (Text.pack "Grizzly Bears") . Sideboarding.out (Text.pack "Lightning Bolt")
        next = Link.sideboarded (Map.singleton S.alice (Sideboarding.listText (swap (Sideboarding.open Set.empty list list)))) dealt
        named = CardName.MkCardName . Text.pack
        within gs = fmap (\name -> S.countByName (named name) S.alice gs) ["Grizzly Bears", "Lightning Bolt", "Forest"]
        outside gs = do
          (printingId, n) <- Map.toList (foldMap Player.outsideTheGame (Map.lookup S.alice (GameState.players gs)))
          Just card <- [Game.Engine.cardOfPrinting printingId gs]
          pure (S.nameOf card, n)
    second <- dealtFrom s reference next
    Spec.assertEqWith s "in the second game" (within second) [1, 3, 30]
    Spec.assertEqWith s "outside it" (Map.fromList (outside second)) (Map.fromList [(named "Grizzly Bears", 1), (named "Lightning Bolt", 1)])
    Spec.assertEqWith s "sideboarded once" (fmap Series.sideboards (Link.series next)) (Just False)
    again <- dealtFrom s reference (Link.afresh next)
    Spec.assertEqWith s "in a rematch" (within again) [0, 4, 30]

  Spec.it s "CR 103.5 another seat is told who kept, who mulliganed and how many cards each mulligan bottoms" $ do
    matchup <- BotSpec.bears s registry
    let answer :: Prompt.Prompt r -> r
        answer p = case p of
          Prompt.DeclareMulligan _ pid offer | pid == S.alice && MulliganOffer.taken offer < 2 -> MulliganDecision.Mulligan
          _ -> S.castAnswer p
        gs = snd (Engine.runGamePure answer (Setup.gameWith GameSettings.plain (fmap fst matchup)) (Setup.newGame (Resolve.performHandAction Engine.playSubgame) matchup))
    Spec.assertEqWith
      s
      "told to Player 2"
      (told (PlayerView.viewFor (Viewpoint.Seat S.bob) gs))
      [ Text.pack "Player 1 plays first.",
        Text.pack "Player 1's library is shuffled.",
        Text.pack "Player 2's library is shuffled.",
        Text.pack "Player 1 draws 7 cards.",
        Text.pack "Player 2 draws 7 cards.",
        Text.pack "Player 1 mulligans, bottoming 1 card.",
        Text.pack "Player 2 keeps.",
        Text.pack "Player 1's library is shuffled.",
        Text.pack "Player 1 draws 7 cards.",
        Text.pack "Player 1 mulligans, bottoming 2 cards.",
        Text.pack "Player 1's library is shuffled.",
        Text.pack "Player 1 draws 7 cards.",
        Text.pack "Player 1 keeps."
      ]

  Spec.it s "CR 103.5 a goldfish game's opening hand is told as one draw before the first turn" $ do
    matchup <- BotSpec.bears s registry
    let alone = NonEmpty.head matchup :| []
        gs = snd (Engine.runGamePure S.castAnswer (Setup.gameWith GameSettings.plain (fmap fst alone)) (Setup.newGame (Resolve.performHandAction Engine.playSubgame) alone))
    Spec.assertEqWith
      s
      "logged for Player 1"
      (snd (Log.unseen Wording.unnamed Map.empty (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)))
      [ Log.MkPregame,
        Log.MkEvent Log.MkMajor (Text.pack "You play first."),
        Log.MkEvent Log.MkMajor (Text.pack "Your library is shuffled."),
        Log.MkEvent Log.MkMajor (Text.pack "You draw 7 cards."),
        Log.MkEvent Log.MkMajor (Text.pack "You keep.")
      ]
    -- Turn 1 begins at its first step (Turn.pregame), under its own heading.
    let opening = PlayerView.viewFor (Viewpoint.Seat S.alice) gs
        (marks, _) = Log.unseen Wording.unnamed Map.empty opening
        logged = inOneGroup [GameEvent.StepBegan (StepBegan.MkStepBegan (Phase.Beginning BeginningStep.Untap) S.alice), GameEvent.Drew (Drew.MkDrew S.alice 1 False (ObjectId.MkObjectId 1))]
        begun = opening {PlayerView.Type.begun = True, PlayerView.Type.witnessed = PlayerView.Type.witnessed opening <> logged}
        drawn = [Log.MkTurn 1 S.alice, Log.MkEvent Log.MkMajor (Text.pack "You draw a card.")]
    Spec.assertEqWith s "read on into turn 1" (snd (Log.unseen Wording.unnamed marks begun)) drawn
    Spec.assertEqWith s "read first in turn 1" (snd (Log.unseen Wording.unnamed Map.empty begun)) (take 5 (snd (Log.unseen Wording.unnamed Map.empty opening)) <> drawn)

  Spec.it s "CR 104.3a a log read past where a player leaving takes the game back to tells what came instead" $ do
    let entry n = LoggedEvent.MkLoggedEvent (EventGroup.MkEventGroup n)
        drew pid = GameEvent.Drew (Drew.MkDrew pid 1 False (ObjectId.MkObjectId 1))
        viewed logged = (PlayerView.viewFor (Viewpoint.Seat S.alice) S.threePlayerGame) {PlayerView.Type.begun = True, PlayerView.Type.witnessed = logged}
        kept = [entry 0 (GameEvent.StepBegan (StepBegan.MkStepBegan (Phase.Beginning BeginningStep.Untap) S.alice)), entry 1 (drew S.alice)]
        (marks, _) = Log.unseen Wording.unnamed Map.empty (viewed (kept <> [entry 2 (drew S.bob), entry 3 (drew S.carol)]))
    Spec.assertEqWith s "the player gone, and what followed" (snd (Log.unseen Wording.unnamed marks (viewed (kept <> [entry 4 (GameEvent.LostTheGame S.bob), entry 5 (drew S.carol)])))) [Log.MkEvent Log.MkMajor (Text.pack "Player 2 loses the game."), Log.MkEvent Log.MkMajor (Text.pack "Player 3 draws a card.")]

  Spec.it s "CR 103.5 the web client's log tells its own seat's mulligans to it as You" $ do
    matchup <- BotSpec.bears s registry
    let answer :: Prompt.Prompt r -> r
        answer p = case p of
          Prompt.DeclareMulligan _ pid offer | pid == S.alice && MulliganOffer.taken offer < 2 -> MulliganDecision.Mulligan
          _ -> S.castAnswer p
        gs = snd (Engine.runGamePure answer (Setup.gameWith GameSettings.plain (fmap fst matchup)) (Setup.newGame (Resolve.performHandAction Engine.playSubgame) matchup))
    Spec.assertEqWith
      s
      "logged for Player 1"
      (Log.events Wording.unnamed (Just S.alice) (Seq.fromList (snd (Log.unseen Wording.unnamed Map.empty (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)))))
      [ Text.pack "You play first.",
        Text.pack "Your library is shuffled.",
        Text.pack "Player 2's library is shuffled.",
        Text.pack "You draw 7 cards.",
        Text.pack "Player 2 draws 7 cards.",
        Text.pack "You mulligan, bottoming 1 card.",
        Text.pack "Player 2 keeps.",
        Text.pack "Your library is shuffled.",
        Text.pack "You draw 7 cards.",
        Text.pack "You mulligan, bottoming 2 cards.",
        Text.pack "Your library is shuffled.",
        Text.pack "You draw 7 cards.",
        Text.pack "You keep."
      ]

  Spec.it s "an entry told to its own seat names it you, in the second person" $ do
    gs <- started s registry
    let acted action pid = GameEvent.PlayerActed (PlayerActed.MkPlayerActed action pid Nothing)
        poison putter pid n = GameEvent.PlayerCountersPut (PlayerCountersPlaced.MkPlayerCountersPlaced putter pid PlayerCounterKind.Poison 0 n)
        look oid name = GameEvent.Looked (Looked.MkLooked S.alice (ObjectId.MkObjectId oid) S.emptyCharacteristics {ProjectedCharacteristics.names = Set.singleton (CardName.MkCardName (Text.pack name))} (Set.singleton S.alice))
        logged =
          [ acted PlayerAction.Scry S.alice,
            acted PlayerAction.Scry S.bob,
            acted PlayerAction.SearchLibrary S.alice,
            acted PlayerAction.TemptedByRing S.alice,
            look 90 "Forest",
            look 91 "Island",
            GameEvent.Expended (Expended.MkExpended S.alice (ObjectId.MkObjectId 92) 0 3),
            GameEvent.CoinFlipped (CoinFlipped.MkCoinFlipped S.alice (Just True)),
            poison S.alice S.alice 1,
            poison S.bob S.alice 2,
            GameEvent.PlayerCountersRemoved (PlayerCountersRemoved.MkPlayerCountersRemoved S.alice PlayerCounterKind.Energy 2),
            GameEvent.LifeLost (LifeChange.MkLifeChange S.alice 2 True (Just LifeLossCause.ByEffect) Nothing)
          ]
        view = PlayerView.viewFor (Viewpoint.Seat S.alice) (witnessing (inOneGroup logged) gs)
    Spec.assertEqWith
      s
      "told to Player 1"
      (Wording.events Wording.unnamed (Just S.alice) view (PlayerView.Type.witnessed view))
      [ Text.pack "You scry.",
        Text.pack "Player 2 scries.",
        Text.pack "You search your library.",
        Text.pack "You are tempted by the Ring.",
        Text.pack "You look at Forest and Island.",
        Text.pack "You flip a coin and win the flip.",
        Text.pack "You put 1 poison counter on yourself.",
        Text.pack "Player 2 puts 2 poison counters on you.",
        Text.pack "You lose 2 energy counters.",
        Text.pack "You lose 2 life."
      ]
    Spec.assertEqWith
      s
      "told to nobody, as the line protocol"
      (Wording.events Wording.unnamed Nothing view (PlayerView.Type.witnessed view))
      [ Text.pack "Player 1 scries.",
        Text.pack "Player 2 scries.",
        Text.pack "Player 1 searches their library.",
        Text.pack "Player 1 is tempted by the Ring.",
        Text.pack "Player 1 looks at Forest and Island.",
        Text.pack "Player 1 flips a coin and wins the flip.",
        Text.pack "Player 1 puts 1 poison counter on Player 1.",
        Text.pack "Player 2 puts 2 poison counters on Player 1.",
        Text.pack "Player 1 loses 2 energy counters.",
        Text.pack "Player 1 loses 2 life."
      ]
    let named = Naming.MkNaming (Map.fromList [(S.alice, Text.pack "Zoe"), (S.bob, Text.pack "Maya")])
    Spec.assertEqWith
      s
      "told to Player 1, each other seat by its name"
      (take 2 (drop 6 (Wording.events named (Just S.alice) view (PlayerView.Type.witnessed view))))
      [Text.pack "You put 1 poison counter on yourself.", Text.pack "Maya puts 2 poison counters on you."]
    Spec.assertEqWith
      s
      "told to nobody, every seat by its name"
      (take 2 (drop 6 (Wording.events named Nothing view (PlayerView.Type.witnessed view))))
      [Text.pack "Zoe puts 1 poison counter on Zoe.", Text.pack "Maya puts 2 poison counters on Zoe."]

  Spec.it s "CR 701.3a / 702.51a / 122.1 each logged entry is told with its subject, a token as created, a card created in exile as put there and a move to the stack as nothing" $ do
    gs <- started s registry
    ensoul <- S.printingOf s registry "Ensoul Artifact"
    bears <- S.printingOf s registry "Grizzly Bears"
    totem <- S.printingOf s registry "Living Totem"
    wurm <- S.printingOf s registry "Siege Wurm"
    let (aura, g1) = S.addPermanent ensoul S.alice gs
        (bear, g2) = S.addPermanent bears S.alice g1
        (totemId, g3) = S.addPermanent totem S.alice g2
        (wurmId, board) = S.addPermanent wurm S.alice g3
        soldier = S.emptyCharacteristics {ProjectedCharacteristics.names = Set.singleton (CardName.MkCardName (Text.pack "Soldier Token"))}
        moved from to = GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange (ObjectId.MkObjectId 90) (ObjectId.MkObjectId 91) from to) soldier) {Moved.seenArriving = True}
        logged =
          [ GameEvent.BecameAttached (BecameAttached.MkBecameAttached aura (Recipient.ToObject bear)),
            GameEvent.BecameUnattached (BecameUnattached.MkBecameUnattached aura (Recipient.ToObject bear)),
            GameEvent.Convoked (Convoking.MkConvoking wurmId (Set.fromList [bear, totemId])),
            GameEvent.CountersPut (CountersPlaced.MkCountersPlaced S.alice wurmId CounterKind.PlusOnePlusOne 0 1 (S.permanentSnapshot wurmId S.alice 0)),
            moved Zone.Battlefield Zone.Battlefield,
            GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange (ObjectId.MkObjectId 92) (ObjectId.MkObjectId 92) Zone.Exile Zone.Exile) soldier) {Moved.seenArriving = True},
            moved Zone.Hand Zone.Stack
          ]
    Spec.assertEqWith
      s
      "told"
      (told (PlayerView.viewFor (Viewpoint.Seat S.alice) (witnessing (inOneGroup logged) board)))
      [ Text.pack "Ensoul Artifact becomes attached to Grizzly Bears.",
        Text.pack "Ensoul Artifact becomes unattached from Grizzly Bears.",
        Text.pack "Grizzly Bears and Living Totem convoke Siege Wurm.",
        Text.pack "Player 1 puts 1 +1/+1 counter on Siege Wurm.",
        Text.pack "Soldier Token is created.",
        Text.pack "Soldier Token is put into exile."
      ]

  Spec.it s "CR 701.23a / 701.24a another seat is told a search of a library and its shuffle" $ do
    board <- ResolveSpec.loreBoard s registry
    let view = PlayerView.viewFor (Viewpoint.Seat S.bob) (ResolveSpec.resolveLore (ResolveSpec.findPinned [ResolveSpec.loreForest board]) board)
        searching line = Text.isInfixOf (Text.pack "search") line || Text.isInfixOf (Text.pack "shuffle") line
    Spec.assertEqWith s "told to Player 2" (filter searching (told view)) [Text.pack "Player 1 searches their library.", Text.pack "Player 1's library is shuffled."]

  Spec.it s "CR 701.22a / 701.25a / 706.1 a scry and a surveil are told, a roll only by its result" $ do
    gs <- started s registry
    let logged =
          [ GameEvent.CountedAct (CountedAct.MkCountedAct PlayerAction.Scry S.alice 2 Nothing Seq.empty),
            GameEvent.PlayerActed (PlayerActed.MkPlayerActed PlayerAction.Surveil S.bob Nothing),
            GameEvent.CountedAct (CountedAct.MkCountedAct PlayerAction.RollDice S.alice 4 (Just 4) Seq.empty),
            GameEvent.DieResultSettled DieResult.MkDieResult {DieResult.roller = S.alice, DieResult.sides = 6, DieResult.result = 4, DieResult.reading = RollReading.FinalResult, DieResult.nth = Nothing},
            GameEvent.DieResultSettled DieResult.MkDieResult {DieResult.roller = S.alice, DieResult.sides = 6, DieResult.result = 4, DieResult.reading = RollReading.NaturalResult, DieResult.nth = Nothing}
          ]
    Spec.assertEqWith s "told" (told (PlayerView.viewFor (Viewpoint.Seat S.bob) (witnessing (inOneGroup logged) gs))) [Text.pack "Player 1 scries.", Text.pack "Player 2 surveils.", Text.pack "Player 1 rolls 4."]

  Spec.it s "CR 104.3c a finished game says how its loser left" $ do
    matchup <- BotSpec.sevens s registry
    let bots :: Map.Map PlayerId.PlayerId (Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play Identity.Identity))
        bots = Map.fromList [(S.alice, Game.bot (S.fixtureRegistry [])), (S.bob, Game.bot (S.fixtureRegistry []))]
    case Identity.runIdentity (Game.run Program.foldProgramM (S.fixtureRegistry []) GameSettings.plain Limits.standard [] bots (S.seeded 1) Map.empty Nothing matchup) of
      Right (Result.Won (winner :| []), gs) ->
        let loser = if winner == S.alice then S.bob else S.alice
         in Spec.assertEq s (Wording.departures Wording.unnamed Nothing gs) [Wording.player Wording.unnamed loser <> Text.pack " lost the game: drew from an empty library."]
      outcome -> Spec.assertBool s False ("won: " <> show (fmap fst outcome))

  Spec.it s "the goldfish never casts a spell or plays a land" $ do
    matchup <- BotSpec.bears s registry
    let seats :: Map.Map PlayerId.PlayerId (Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play Identity.Identity))
        seats = Map.fromList [(S.alice, Game.goldfish (S.fixtureRegistry [])), (S.bob, Game.bot (S.fixtureRegistry []))]
        ownedBy pid gs = do
          oid <- Set.toList (GameState.battlefield gs)
          Just o <- [Map.lookup oid (GameState.objects gs)]
          Monad.guard (Object.owner o == pid)
          pure oid
    case Identity.runIdentity (Game.run Program.foldProgramM (S.fixtureRegistry []) GameSettings.plain Limits.standard [] seats (S.seeded 1) Map.empty Nothing matchup) of
      Right (_, gs) -> Spec.assertEqWith s "the goldfish's permanents, and the bot's" (Foldable.null (ownedBy S.alice gs), Foldable.null (ownedBy S.bob gs)) (True, False)
      Left reason -> Spec.assertBool s False ("finished: " <> Text.unpack reason)

  Spec.it s "CR 201.4 the goldfish names a card the reference holds and the choice allows" $ do
    reference <- traverse (S.cardOf s registry) ["Forest", "Goblin Piker"]
    let fixture :: Registry.Registry Identity.Identity
        fixture = S.fixtureRegistry reference
        naming = Prompt.ChooseCardName (Decider.MkDecider S.alice) S.alice (ObjectId.MkObjectId 7) CastProhibitionSpec.nonBasicLandName Seq.empty
        asked = Asked.MkAsked {Asked.enclosing = [], Asked.game = Setup.emptyGame S.bothPlayers, Asked.prompt = naming}
        named = Identity.runIdentity (Game.playing (S.seeded 1) (Answerer.unwrap (Game.consulting fixture (Map.singleton S.alice (Game.goldfish fixture))) asked))
    Spec.assertEq s named (Right (CardName.MkCardName (Text.pack "Goblin Piker")))

  Spec.it s "CR 104.4a a game of one seat runs until that player leaves, a draw" $ do
    alone <- NonEmpty.fromList . NonEmpty.take 1 <$> BotSpec.sevens s registry
    let bots :: Map.Map PlayerId.PlayerId (Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play Identity.Identity))
        bots = Map.singleton S.alice (Game.bot (S.fixtureRegistry []))
    case Identity.runIdentity (Game.run Program.foldProgramM (S.fixtureRegistry []) GameSettings.plain Limits.standard [] bots (S.seeded 1) Map.empty Nothing alone) of
      Right (Result.Drawn, gs) -> Spec.assertEq s (Wording.departures Wording.unnamed Nothing gs) [Wording.player Wording.unnamed S.alice <> Text.pack " lost the game: drew from an empty library."]
      outcome -> Spec.assertBool s False ("drawn: " <> show (fmap fst outcome))

  Spec.it s "CR 704.5 a player who lost is told by every state-based action they met" $ do
    let board = Setup.emptyGame S.bothPlayers
        dying player = player {Player.life = -2, Player.counters = Map.singleton PlayerCounterKind.Poison 10}
        settled = S.settleSba board {GameState.players = Map.adjust dying S.alice (GameState.players board), GameState.drewFromEmpty = Set.singleton S.bob}
    Spec.assertEq s (Wording.departures Wording.unnamed Nothing settled) [Text.pack "Player 1 lost the game: life total -2 and 10 poison counters.", Text.pack "Player 2 lost the game: drew from an empty library."]
    Spec.assertEqWith s "to the loser" (Wording.departures Wording.unnamed (Just S.alice) settled) [Text.pack "You lost the game: life total -2 and 10 poison counters.", Text.pack "Player 2 lost the game: drew from an empty library."]

  Spec.it s "CR 104.3a CR 104.3e a concession and an effect's loss are told apart" $ do
    let board = Setup.emptyGame S.bothPlayers
        left = S.runPure S.identityAnswer board (Departure.leaveGame Departure.Type.Conceded S.alice >> Departure.leaveGame Departure.Type.Lost S.bob)
    Spec.assertEq s (Wording.departures Wording.unnamed Nothing left) [Text.pack "Player 1 conceded.", Text.pack "Player 2 lost the game to an effect."]

  Spec.it s "CR 800.4a the permanents a losing player takes with them are told without an object number" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    forest <- S.printingOf s registry "Forest"
    let (bear, g1) = S.addPermanent bears S.bob S.threePlayerGame
        (land, g2) = S.addPermanent forest S.bob g1
        (_, board) = S.addPermanent bears S.carol g2
        leaves = leavesAs S.bob
        leavesAs pid g = S.runPure S.identityAnswer g (Departure.leaveGame Departure.Type.Lost pid)
        departing = filter (Text.isInfixOf (Text.pack "leave"))
        called name = S.emptyCharacteristics {ProjectedCharacteristics.names = Set.singleton (CardName.MkCardName (Text.pack name))}
        arrived oid name = GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange oid oid Zone.Hand Zone.Battlefield) (called name)) {Moved.seenArriving = True}
        seen = witnessing (inOneGroup [arrived bear "Grizzly Bears", arrived land "Forest"]) board
    Spec.assertEqWith s "told to Player 1, counted where it never saw them arrive" (departing (told (PlayerView.viewFor (Viewpoint.Seat S.alice) (leaves board)))) [Text.pack "2 permanents leave the game."]
    Spec.assertEqWith s "told to Player 3, named where it saw them arrive" (departing (told (PlayerView.viewFor (Viewpoint.Seat S.carol) (leaves seen)))) [Text.pack "Grizzly Bears and Forest leave the game."]
    Spec.assertEqWith s "told to Player 1, one" (departing (told (PlayerView.viewFor (Viewpoint.Seat S.alice) (leavesAs S.carol board)))) [Text.pack "A permanent leaves the game."]

  Spec.it s "CR 104.2a a win is told to its reader as the board names the seat" $
    Spec.assertEq s (fmap (\reader -> Wording.result Wording.unnamed reader (Result.Won (pure S.alice))) [Nothing, Just S.alice, Just S.bob]) [Text.pack "Player 1 wins.", Text.pack "You win.", Text.pack "Player 1 wins."]

  Spec.it s "CR 104.2b a win several players share names each" $
    Spec.assertEq s (fmap (\reader -> Wording.result Wording.unnamed reader (Result.Won (S.alice :| [S.carol]))) [Nothing, Just S.carol]) [Text.pack "Player 1 and Player 3 win.", Text.pack "You and Player 1 win."]

  Spec.it s "CR 104.2c a team's win names the team" $
    Spec.assertEq s (Wording.result Wording.unnamed Nothing (Result.TeamWon (TeamId.MkTeamId 1))) (Text.pack "Team 2 wins.")

  Spec.it s "CR 201.4 / 201.4a a name chosen over the line is refused, saying why, unless the reference holds it and the choice allows it" $ do
    reference <- traverse (S.cardOf s registry) ["Forest", "Goblin Piker"]
    let naming = Prompt.ChooseCardName (Decider.MkDecider S.alice) S.alice (ObjectId.MkObjectId 7) CastProhibitionSpec.nonBasicLandName Seq.empty
        asked = Asked.MkAsked {Asked.enclosing = [], Asked.game = Setup.emptyGame S.bothPlayers, Asked.prompt = naming}
        judged name = Identity.runIdentity (Game.playing (S.seeded 1) (Game.judgingNames (S.fixtureRegistry reference) asked (CardName.MkCardName (Text.pack name))))
    Spec.assertEqWith s "CR 201.4a a name the choice forbids" (judged "Forest") (Right (Left (Text.pack "Forest is not a card name this choice allows")))
    Spec.assertEqWith s "CR 201.4 the name of no card" (judged "Goblin Pikr") (Right (Left (Text.pack "Goblin Pikr is not the name of a card")))
    Spec.assertEqWith s "a name allowed" (judged "Goblin Piker") (Right (Right (CardName.MkCardName (Text.pack "Goblin Piker"))))

  -- CR 201.4 / 201.4a / 108.1: Null Chamber's two names, each chosen by a bot
  -- seat through Game.consulting over a reference of Plains, Goblin Piker and
  -- Cancel. The card's restriction forbids Plains, so each seat names one of
  -- the other two, each over the seeds; each name is looked up in that
  -- reference.
  Spec.it s "CR 201.4 a bot seat names a card the reference holds and the restriction allows" $ do
    plains <- S.printingOf s registry "Plains"
    mountain <- S.printingOf s registry "Mountain"
    nullChamber <- S.printingOf s registry "Null Chamber"
    reference <- traverse (S.cardOf s registry) ["Plains", "Goblin Piker", "Cancel"]
    let (oid, board) = CastProhibitionSpec.nullChamberBoard plains mountain nullChamber
        fixture :: Registry.Registry Identity.Identity
        fixture = S.fixtureRegistry reference
        seats = Map.fromList [(S.alice, Game.bot fixture), (S.bob, Game.bot fixture)]
        answer :: Asked.Asked GameState.GameState r -> Game.Play Identity.Identity r
        answer asked = case Asked.prompt asked of
          Prompt.ChooseCardName {} -> Answerer.unwrap (Game.consulting fixture seats) asked
          Prompt.LookUpCard {} -> Answerer.unwrap (Game.consulting fixture seats) asked
          p -> pure (CastProhibitionSpec.chamberAnswer S.bob (const (CardName.MkCardName Text.empty)) p)
        played seed = Identity.runIdentity (Except.runExceptT (State.evalStateT (Engine.runGameAsked answer board (S.cast S.alice oid >> Stack.resolveTop)) (S.seeded seed)))
        chosen seed = case played seed of
          Right (_, after) -> do
            chamber <- CastProhibitionSpec.enteredOne board after >>= (\x -> Game.Engine.lookupObject x after)
            Just (Map.findWithDefault Map.empty Acquisition.Own (ObjectChoices.names (Object.chosen chamber)), Game.Engine.referenceFaces after)
          Left _ -> Nothing
        runs = fmap chosen [1 .. 32 :: Word.Word32]
        allowed = Set.fromList (fmap CardName.MkCardName [Text.pack "Goblin Piker", Text.pack "Cancel"])
        namedBy pid =
          Set.unions
            ( do
                Just (names, _) <- runs
                Just name <- [Map.lookup pid names]
                pure name
            )
    Spec.assertBool s (Foldable.all Maybe.isJust runs) "Null Chamber reached the battlefield every time"
    Spec.assertEqWith s "alice named each allowed name, and only those" (namedBy S.alice) allowed
    Spec.assertEqWith s "bob named each allowed name, and only those" (namedBy S.bob) allowed
    Spec.assertBool
      s
      ( Foldable.and
          ( do
              Just (names, faces) <- runs
              pure (Foldable.all (\x -> Map.member x faces) (Set.unions (Map.elems names)))
          )
      )
      "CR 108.1 each name was looked up in the reference"

  -- CR 201.4a: Alhammarret, High Arbiter offers alice's bot the two nonland
  -- names bob's hand reveals, of a reference of five. Nothing asks the bot
  -- again (Game.consulting is left out), so a first answer off that list would
  -- leave no name chosen (Resolve.Common.chooseNameAmong).
  Spec.it s "CR 201.4a a bot seat's first answer names a card its choice allows" $ do
    island <- S.printingOf s registry "Island"
    arbiter <- S.printingOf s registry "Alhammarret, High Arbiter"
    revealed <- traverse (S.printingOf s registry) ["Island", "Goblin Piker", "Cancel"]
    reference <- traverse (S.cardOf s registry) ["Island", "Goblin Piker", "Cancel", "Grizzly Bears", "Shock"]
    let (held, oid) = S.handOne arbiter (S.landsInPlay island 7)
        board = Foldable.foldl' (\gs printing -> snd (S.addHandCard printing S.bob gs)) held revealed
        answer :: Asked.Asked GameState.GameState r -> Game.Play Identity.Identity r
        answer asked = case Asked.prompt asked of
          Prompt.ChooseCardName {} -> Answerer.unwrap (Game.bot (S.fixtureRegistry reference)) asked
          p -> pure (S.identityAnswer p)
        chosen seed = case Identity.runIdentity (Except.runExceptT (State.evalStateT (Engine.runGameAsked answer board (S.cast S.alice oid >> Stack.resolveTop >> Engine.settleForPriority)) (S.seeded seed))) of
          Right (_, after) -> do
            entered <- CastProhibitionSpec.enteredOne board after >>= (\x -> Game.Engine.lookupObject x after)
            Just (foldMap Map.toList (Map.lookup Acquisition.Own (ObjectChoices.names (Object.chosen entered))))
          Left _ -> Nothing
        naming name = Just [(S.alice, Set.singleton (CardName.MkCardName (Text.pack name)))]
    Spec.assertEqWith s "each revealed nonland name, and only those" (Set.fromList (fmap chosen [1 .. 32 :: Word.Word32])) (Set.fromList [naming "Goblin Piker", naming "Cancel"])

  Spec.it s "CR 103.1 a seat picked at random from the seed chooses to play first or draw" $ do
    let seeds = [0 .. 15 :: Word.Word32]
        firstWhen given seed = fst (fst (starting PlayOptions.none given seed))
        askedOf seed = asks (snd (starting PlayOptions.none [plays] seed))
    Spec.assertEqWith s "the answer decides" (fmap (\seed -> (firstWhen [plays] seed, firstWhen [draws] seed)) seeds) (fmap (\seed -> let chooser = firstWhen [plays] seed in (chooser, fmap otherSeat chooser)) seeds)
    Spec.assertEqWith s "either seat may be picked" (Set.fromList (fmap (firstWhen [plays]) seeds)) (Set.fromList [Just 1, Just 2])
    Spec.assertEqWith s "the picked seat is asked" (fmap askedOf seeds) (fmap (Maybe.maybeToList . firstWhen [plays]) seeds)
    Spec.assertBool s (Foldable.all (\seed -> snd (fst (starting PlayOptions.none [plays] seed)) /= S.seeded seed) seeds) "drawn from the game's generator"
    Spec.assertEqWith s "end of input" (fst (fst (starting PlayOptions.none [] 3))) Nothing

  Spec.it s "CR 103.1 among three seats, the seat picked chooses which seat takes the first turn" $ do
    let seeds = [0 .. 15 :: Word.Word32]
        three = 1 :| [2, 3 :: Natural.Natural]
        run = startingAmong three PlayOptions.none
        third _ _ = Just 3
        chooserOf seed = Maybe.listToMaybe (pickedIn (said (snd (run [third] seed))))
    Spec.assertEqWith s "the seat answered plays first" (fmap (fst . fst . run [third]) seeds) (fmap (const (Just 3)) seeds)
    Spec.assertEqWith s "any seat may be picked to choose" (Set.fromList (fmap chooserOf seeds)) (Set.fromList (fmap Just [1, 2, 3]))
    Spec.assertEqWith s "the picked seat is asked" (fmap (asks . snd . run [third]) seeds) (fmap (Maybe.maybeToList . chooserOf) seeds)
    let bots = fmap (startingAmong three PlayOptions.none {PlayOptions.bots = Map.fromList (fmap (\n -> (n, PlayOptions.bot)) [1, 2, 3])} []) seeds
    Spec.assertEqWith s "a bot chooses any seat" (Set.fromList (fmap (fst . fst) bots)) (Set.fromList (fmap Just [1, 2, 3]))
    let choices =
          Map.fromListWith
            Set.union
            ( do
                ((first, _), heard) <- bots
                picked <- pickedIn (said heard)
                pure (picked, Set.singleton first)
            )
    Spec.assertBool s (Foldable.any ((> 1) . Set.size) choices) "a bot does not always choose the same seat"

  Spec.it s "CR 103.1 --first names the seat that plays first, asking and drawing nothing" $ do
    let ((first, generator), heard) = starting PlayOptions.none {PlayOptions.first = FirstTurn.Taken 2} [] 5
    Spec.assertEqWith s "first" first (Just 2)
    Spec.assertEqWith s "generator" generator (S.seeded 5)
    Spec.assertEqWith s "told and asked" (said heard, asks heard) ([], [])

  Spec.it s "CR 103.1 a seat named to choose is asked, plays or draws, and is not said to be picked at random" $ do
    let options = PlayOptions.none {PlayOptions.first = FirstTurn.ChosenBy 2}
        full answer = State.runState (State.runStateT (Game.starter (\line -> State.modify' (\h -> h {said = said h <> [line]})) (\chooser among -> State.modify' (\h -> h {asks = asks h <> [chooser]}) >> pure (Right (answer chooser among))) (1 :| [2]) (pure options)) (S.seeded 5)) (MkHeard [] [] [])
        ((played, generator), heard) = full plays
        ((drawn, _), _) = full draws
    Spec.assertEqWith s "playing, no seat picked" played (Just (2, Nothing))
    Spec.assertEqWith s "drawing, no seat picked" drawn (Just (1, Nothing))
    Spec.assertEqWith s "asked" (asks heard) [2]
    Spec.assertEqWith s "told" (said heard) [Text.pack "Seat 2 plays first."]
    Spec.assertEqWith s "nothing drawn" generator (S.seeded 5)
    let bot = starting options {PlayOptions.bots = Map.singleton 2 PlayOptions.bot} []
    Spec.assertEqWith s "a bot answers for itself" (asks (snd (bot 5)), Set.fromList (fmap (fst . fst . bot) [0 .. 15])) ([], Set.fromList [Just 1, Just 2])

  Spec.it s "CR 103.1 a bot picked to choose answers for itself" $ do
    let bots = PlayOptions.none {PlayOptions.bots = Map.fromList (fmap (\n -> (n, PlayOptions.bot)) [1, 2])}
        runs = fmap (starting bots []) [0 .. 15 :: Word.Word32]
    Spec.assertEqWith s "first" (Set.fromList (fmap (fst . fst) runs)) (Set.fromList [Just 1, Just 2])
    Spec.assertEqWith s "asked" (fmap (asks . snd) runs) (fmap (const []) runs)
    Spec.assertBool s (Foldable.any (\((first, _), heard) -> Foldable.any (\n -> Foldable.elem (otherSeat n) (pickedIn (said heard))) first) runs) "the bot sometimes draws"

  Spec.it s "parun play refuses a seat neither the bot nor the line protocol plays" $ do
    Spec.assertEqWith s "no seat the bot's" (Config.unplayed PlayOptions.none 2) (Just 1)
    Spec.assertEqWith s "one seat the bot's" (Config.unplayed PlayOptions.none {PlayOptions.bots = Map.singleton 1 PlayOptions.bot} 3) (Just 2)
    Spec.assertEqWith s "every seat the bot's" (Config.unplayed PlayOptions.none {PlayOptions.bots = Map.fromList (fmap (\n -> (n, PlayOptions.bot)) [1, 2])} 2) Nothing
    Spec.assertEqWith s "over the line protocol" (Config.unplayed PlayOptions.none {PlayOptions.json = True} 2) Nothing

-- A game after setup: alice red, bob green, hands drawn.
started :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> m GameState.GameState
started s registry = do
  matchup <- BotSpec.bears s registry
  pure (snd (Engine.runGamePure S.castAnswer (Setup.gameWith GameSettings.plain (fmap fst matchup)) (Setup.newGame (Resolve.performHandAction Engine.playSubgame) matchup)))

-- The game these deck lists start, each seat keeping its first hand.
dealtFrom :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry Identity.Identity -> Link.Dealt -> m GameState.GameState
dealtFrom s registry dealt = do
  decks <- Traversable.for (Link.seats dealt) $ \(_, contents) -> case Command.loadText registry "deck" contents of
    Left problems -> Spec.assertFailure s (show problems)
    Right listed -> pure (DeckList.deck listed)
  let matchup = NonEmpty.zip (S.alice :| [S.bob]) decks
  pure (snd (Engine.runGamePure S.castAnswer (Setup.gameWith GameSettings.plain (fmap fst matchup)) (Setup.newGame (Resolve.performHandAction Engine.playSubgame) matchup)))

-- The game with these entries as its turn's log.
witnessing :: [LoggedEvent.LoggedEvent] -> GameState.GameState -> GameState.GameState
witnessing logged gs = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.events = Seq.fromList logged}}

inOneGroup :: [GameEvent.GameEvent] -> [LoggedEvent.LoggedEvent]
inOneGroup = fmap (LoggedEvent.MkLoggedEvent (EventGroup.MkEventGroup 0))

-- Every entry the view says its seat witnessed, as sentences.
told :: PlayerView.Type.PlayerView -> [Text.Text]
told view = Wording.events Wording.unnamed Nothing view (Wording.witnessed view)

otherSeat :: Natural.Natural -> Natural.Natural
otherSeat n = if n == 1 then 2 else 1

-- A seat asked who plays first: itself, or the next seat.
plays, draws :: Natural.Natural -> NonEmpty.NonEmpty Natural.Natural -> Maybe Natural.Natural
plays chooser _ = Just chooser
draws chooser _ = Just (otherSeat chooser)

-- What Game.starter told, and each seat it asked, in order; and the answers
-- not yet given.
data Heard = MkHeard {said :: [Text.Text], asks :: [Natural.Natural], answers :: [Natural.Natural -> NonEmpty.NonEmpty Natural.Natural -> Maybe Natural.Natural]}

-- Game.starter from this seed between two seats, the seat asked answering
-- each of these in turn and nothing after: the seat that plays first and the
-- generator after, and what was heard.
starting :: PlayOptions.PlayOptions -> [Natural.Natural -> NonEmpty.NonEmpty Natural.Natural -> Maybe Natural.Natural] -> Word.Word32 -> ((Maybe Natural.Natural, Generator.Generator), Heard)
starting = startingAmong (1 :| [2])

-- 'starting' among these seats.
startingAmong :: NonEmpty.NonEmpty Natural.Natural -> PlayOptions.PlayOptions -> [Natural.Natural -> NonEmpty.NonEmpty Natural.Natural -> Maybe Natural.Natural] -> Word.Word32 -> ((Maybe Natural.Natural, Generator.Generator), Heard)
startingAmong seats options given seed =
  let tell line = State.modify' (\h -> h {said = said h <> [line]})
      ask chooser among = do
        h <- State.get
        case answers h of
          [] -> State.put h {asks = asks h <> [chooser]} >> pure Nothing
          next : rest -> State.put h {asks = asks h <> [chooser], answers = rest} >> pure (next chooser among)
   in State.runState (State.runStateT (fmap (fmap fst) (Game.starter tell (\chooser among -> fmap Right (ask chooser among)) seats (pure options))) (S.seeded seed)) (MkHeard [] [] given)

-- The seats told they were picked to choose who plays first.
pickedIn :: [Text.Text] -> [Natural.Natural]
pickedIn reports = filter (\n -> Foldable.elem (Text.pack ("Seat " <> show n <> " was picked at random to choose who plays first.")) reports) [1, 2, 3]

-- The seat a saved game names as picked to choose who plays first.
pickedOf :: Start.Start -> Maybe Label.Label
pickedOf start = case start of
  Start.FromDecks _ _ _ picked -> picked
  Start.FromBoard _ -> Nothing

-- A reporter for Command.game, and what it was told so far, in order.
capturing :: IO (Text.Text -> IO (), IO [Text.Text])
capturing = do
  reports <- IORef.newIORef []
  pure (\line -> IORef.modifyIORef' reports (<> [line]), IORef.readIORef reports)

-- | Command.game, which runs in IO.
gameSpec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> Registry.Registry IO -> n ()
gameSpec s registry = Spec.describe s "Play.Command" $ do
  Spec.it s "a game's saved scenario names what it was played with" $ do
    let seed = Generator.key (S.seeded 7)
        deck = Deck.fromCards Map.empty
    (report, reported) <- capturing
    (_, recorded) <- Command.game report (Text.pack "the web client") (const (pure Nothing)) (pure Nothing) (const (pure ())) (const []) (pure ()) (pure PlayOptions.none) Sample.known (S.fixtureRegistry []) GameSettings.plain (deck :| [deck]) seed
    Spec.assertEqWith s "description" (Scenario.description recorded) (Text.pack "Played with the web client, seed " <> Key.toHex seed <> Text.pack ".")
    reports <- reported
    Spec.assertEqWith s "only the seat picked to choose is told, none choosing" (Foldable.length (pickedIn reports), Foldable.length reports) (1, 1)

  Spec.it s "CR 103.1 the seat picked to choose who plays first, and its choice, are told to the reporter and logged for the seat first shown the game" $ do
    matchup <- BotSpec.bears s registry
    let seed = Generator.key (S.seeded 7)
    shownRef <- IORef.newIORef Nothing
    -- The seat asked who plays first plays; the first seat shown the game
    -- concedes, which ends it.
    let exchange request = case Request.view request of
          Nothing -> pure (Just (Right (R.Text (Text.pack "Play"))))
          Just shown -> do
            IORef.writeIORef shownRef (Just shown)
            Exception.Extra.throw (Conceded.MkConceded (PlayerId.unwrap (Question.seat (Request.question request))))
    (report, reported) <- capturing
    (_, recorded) <- Command.game report (Text.pack "the web client") exchange (pure Nothing) (const (pure ())) (const []) (pure ()) (pure PlayOptions.none) Sample.known (S.fixtureRegistry []) GameSettings.plain (fmap snd matchup) seed
    reports <- reported
    shown <- IORef.readIORef shownRef
    case (pickedIn reports, shown) of
      ([chooser], Just view) -> do
        let pid = Command.idOf chooser
            -- The sentence about the chooser, to the seat shown the game.
            about you other = if PlayerView.Type.viewer view == Just pid then Text.pack ("You " <> you) else Text.pack ("Player " <> show chooser <> " " <> other)
            aboutStarting e = case e of
              GameEvent.PickedToChooseStarter {} -> True
              GameEvent.StartingPlayerDetermined {} -> True
              _ -> False
        Spec.assertEqWith s "reported" reports [Text.pack ("Seat " <> show chooser <> " was picked at random to choose who plays first."), Text.pack ("Seat " <> show chooser <> " plays first.")]
        Spec.assertEqWith s "logged" (filter aboutStarting (fmap LoggedEvent.event (PlayerView.Type.witnessed view))) [GameEvent.PickedToChooseStarter pid, GameEvent.StartingPlayerDetermined pid]
        Spec.assertEqWith s "saved" (pickedOf (Scenario.start recorded)) (Just (Label.MkLabel (Text.pack ("player" <> show chooser))))
        Spec.assertEqWith s "read back" (Command.pickedIn recorded) (Just pid)
        let said' = do
              Log.MkEvent _ line <- snd (Log.unseen Wording.unnamed Map.empty view)
              pure line
        Spec.assertEqWith s "in the web log" (filter (\x -> Foldable.elem x [about "are picked at random to choose who plays first." "is picked at random to choose who plays first.", about "play first." "plays first."]) said') [about "are picked at random to choose who plays first." "is picked at random to choose who plays first.", about "play first." "plays first."]
      _ -> Spec.assertBool s False ("one seat picked, and a seat shown the game: " <> show reports)

  Spec.it s "CR 103.1 a seat handed to a bot while it is asked who plays first: the bot chooses and plays the seat, and the game picked up with the seat the bot's ends the same" $ do
    matchup <- RemoteSeatSpec.cut 8 <$> BotSpec.bears s registry
    let seed = Generator.key (S.seeded 7)
        goldfish = PlayOptions.none {PlayOptions.goldfish = Set.fromList [1, 2]}
        played exchange playing = do
          (report, reported) <- capturing
          (outcome, _) <- Command.game report (Text.pack "the web client") exchange (pure Nothing) (const (pure ())) (const []) (pure ()) playing Sample.known (S.fixtureRegistry []) GameSettings.plain (fmap snd matchup) seed
          reports <- reported
          pure (fmap fst outcome, reports)
    askedRef <- IORef.newIORef []
    optionsRef <- IORef.newIORef goldfish
    -- The seat asked drops, and is a bot's from then on.
    let exchange request = do
          let question = Request.question request
          IORef.modifyIORef' askedRef (<> [Question.kind question])
          IORef.modifyIORef' optionsRef (\o -> o {PlayOptions.bots = Map.singleton (PlayerId.unwrap (Question.seat question) + 1) PlayOptions.bot})
          pure Nothing
    (outcome, reports) <- played exchange (IORef.readIORef optionsRef)
    asked <- IORef.readIORef askedRef
    Spec.assertEqWith s "asked once" asked [Text.pack "PlayOrDraw"]
    Spec.assertEqWith s "the seat picked chooses" (Foldable.length (pickedIn reports), Foldable.length reports) (1, 2)
    Spec.assertBool s (Either.isRight outcome) ("the game has a result: " <> show outcome)
    options <- IORef.readIORef optionsRef
    again <- played (const (Spec.assertFailure s "asked again")) (pure options)
    Spec.assertEqWith s "picked up" again (outcome, reports)

  Spec.it s "CR 104.3a / 104.2a a concession while the other seat decides ends a game of two there, its recording replaying to it" $ do
    matchup <- BotSpec.bears s registry
    let seed = Generator.key (S.seeded 7)
        other seat = if seat == S.alice then S.bob else S.alice
    askedRef <- IORef.newIORef Nothing
    -- The first seat asked a question of the game is left deciding while
    -- the other concedes.
    let exchange request = case Request.view request of
          Nothing -> pure (Just (Right (R.Text (Text.pack "Play"))))
          Just _ -> do
            let seat = Question.seat (Request.question request)
            IORef.writeIORef askedRef (Just seat)
            Exception.Extra.throw (Conceded.MkConceded (PlayerId.unwrap (other seat)))
    (report, _) <- capturing
    (outcome, recorded) <- Command.game report (Text.pack "the web client") exchange (pure Nothing) (const (pure ())) (const []) (pure ()) (pure PlayOptions.none) Sample.known (S.fixtureRegistry []) GameSettings.plain (fmap snd matchup) seed
    asked <- IORef.readIORef askedRef
    let timeline = Scenario.timeline recorded
        final = Seq.lookup (Seq.length timeline - 1) timeline
    Spec.assertEqWith s "the game stops" (fmap fst outcome) (Left (Text.pack "conceded"))
    Spec.assertEqWith s "its recording ends on the other seat's concession" (fmap (\t -> (When.player (Timed.when t), Timed.source t, Timed.entry t)) final) (fmap (\seat -> (Map.findWithDefault (Label.MkLabel Text.empty) (other seat) (Command.labels 2), Nothing, Entry.Do Move.Concede)) asked)
    (_, replayed) <- Scenario.Runner.replay registry Scenario.Runner.unkept Nothing recorded
    case replayed of
      Right (Stop.MkEnded _) -> pure ()
      Right Stop.MkBefore {} -> Spec.assertBool s False "the replay stopped short"
      Left failure -> Spec.assertBool s False ("the replay takes the concession where it was made: " <> Text.unpack (Scenario.Runner.render failure))

  Spec.it s "CR 104.3a / 800.4 a seat leaving a game of three at its priority leaves it there, the others playing on to a result, its recording replaying to it" $ do
    matchup <- BotSpec.bears s registry
    let seed = Generator.key (S.seeded 7)
        decks = fmap snd matchup <> pure (snd (NonEmpty.head matchup))
    -- The turn Player 2 left the game in, at its first priority after the
    -- first turn's.
    leftRef <- IORef.newIORef Nothing
    let exchange request = case (Request.view request, Question.offer (Request.question request)) of
          -- CR 103.1: the seat first offered plays first.
          (Nothing, R.Array (first : _)) -> pure (Just (Right first))
          (Nothing, _) -> pure Nothing
          (Just shown, _) -> do
            left <- IORef.readIORef leftRef
            let question = Request.question request
                turn = PlayerView.Type.turn shown
            case left of
              Just _
                | Question.seat question == S.bob,
                  Question.kind question == Text.pack "Concede" ->
                    pure (Just (Right (R.Text (Text.pack "Concedes"))))
              Nothing
                | Question.seat question == S.bob,
                  RemoteSeatSpec.atPriority request,
                  turn > 1 -> do
                    IORef.writeIORef leftRef (Just turn)
                    Exception.Extra.throw (Leaving.MkLeaving (PlayerId.unwrap S.bob))
              _ -> pure (Just (Right (RemoteSeatSpec.answer request)))
    (report, _) <- capturing
    (outcome, recorded) <- Command.game report (Text.pack "the web client") exchange (pure Nothing) (const (pure ())) (const []) (pure ()) (pure PlayOptions.none) Sample.known (S.fixtureRegistry []) GameSettings.plain decks seed
    left <- IORef.readIORef leftRef
    case outcome of
      Right (Result.Won (winner :| []), gs) -> do
        Spec.assertBool s (winner /= S.bob) "a seat still playing wins"
        Spec.assertEqWith s "Player 2 conceded" (filter (Text.isPrefixOf (Text.pack "Player 2")) (Wording.departures Wording.unnamed Nothing gs)) [Text.pack "Player 2 conceded."]
        Spec.assertBool s (maybe False (< TurnRegisters.turnNumber (GameState.turn gs)) left) ("the others played on past the turn it left in: " <> show (left, TurnRegisters.turnNumber (GameState.turn gs)))
      _ -> Spec.assertBool s False ("the game has a winner: " <> show (fmap fst outcome))
    Spec.assertBool s (Foldable.any (\t -> Timed.entry t == Entry.Do Move.Concede && When.player (Timed.when t) == Map.findWithDefault (Label.MkLabel Text.empty) S.bob (Command.labels 3)) (Scenario.timeline recorded)) "its recording holds the concession"
    (_, replayed) <- Scenario.Runner.replay registry Scenario.Runner.unkept Nothing recorded
    case replayed of
      Right (Stop.MkEnded _) -> pure ()
      Right Stop.MkBefore {} -> Spec.assertBool s False "the replay stopped short"
      Left failure -> Spec.assertBool s False ("the replay takes the concession where it was made: " <> Text.unpack (Scenario.Runner.render failure))

  Spec.it s "CR 104.3a / 800.4 a seat leaving a game of three as it discards, or as another does, leaves it there, the others playing on to a result, its recording replaying to it" . Foldable.for_ [S.bob, S.carol] $ \leaver -> do
    matchup <- BotSpec.bears s registry
    let seed = Generator.key (S.seeded 7)
        decks = fmap snd matchup <> pure (snd (NonEmpty.head matchup))
        tag = show leaver <> ": "
    -- The turn Player 2 is asked its first discard to hand size in (CR 514.1),
    -- where the seat leaves, and each question since.
    leftRef <- IORef.newIORef Nothing
    askedRef <- IORef.newIORef []
    let exchange request = case (Request.view request, Question.offer (Request.question request)) of
          -- CR 103.1: the seat first offered plays first.
          (Nothing, R.Array (first : _)) -> pure (Just (Right first))
          (Nothing, _) -> pure Nothing
          (Just shown, _) -> do
            left <- IORef.readIORef leftRef
            let question = Request.question request
            Monad.when (Maybe.isJust left) (IORef.modifyIORef' askedRef ((Question.seat question, Question.kind question) :))
            if Maybe.isNothing left && Question.seat question == S.bob && Question.kind question == Text.pack "ChooseDiscard"
              then do
                IORef.writeIORef leftRef (Just (PlayerView.Type.turn shown))
                Exception.Extra.throw (Leaving.MkLeaving (PlayerId.unwrap leaver))
              else pure (Just (Right (RemoteSeatSpec.answer request)))
    (report, _) <- capturing
    (outcome, recorded) <- Command.game report (Text.pack "the web client") exchange (pure Nothing) (const (pure ())) (const []) (pure ()) (pure PlayOptions.none) Sample.known (S.fixtureRegistry []) GameSettings.plain decks seed
    left <- IORef.readIORef leftRef
    asked <- fmap reverse (IORef.readIORef askedRef)
    (winner, final) <- case outcome of
      Right (Result.Won (one :| []), gs) -> pure (one, gs)
      _ -> Spec.assertFailure s (tag <> "the game has a winner: " <> show (fmap fst outcome))
    Spec.assertBool s (winner /= leaver) (tag <> "a seat still playing wins")
    Spec.assertEqWith s (tag <> "it is asked nothing more") (filter ((== leaver) . fst) asked) []
    Spec.assertEqWith s (tag <> "the discard is asked again of the player still there, else nothing is left of it") (take 1 (filter ((== Text.pack "ChooseDiscard") . snd) (take 1 asked))) ((S.bob, Text.pack "ChooseDiscard") <$ Monad.guard (leaver /= S.bob))
    Spec.assertBool s (maybe False (< TurnRegisters.turnNumber (GameState.turn final)) left) (tag <> "the others played on past the turn it left in")
    (_, replayed) <- Scenario.Runner.replay registry Scenario.Runner.unkept Nothing recorded
    case replayed of
      Right (Stop.MkEnded end) -> Spec.assertEqWith s (tag <> "the replay ends as the game did") (GameState.result end, TurnRegisters.turnNumber (GameState.turn end)) (Just (Result.Won (winner :| [])), TurnRegisters.turnNumber (GameState.turn final))
      Right Stop.MkBefore {} -> Spec.assertBool s False (tag <> "the replay stopped short")
      Left failure -> Spec.assertBool s False (tag <> "the replay takes the concession where it was made: " <> Text.unpack (Scenario.Runner.render failure))

  Spec.it s "CR 103.1 / 800.4h a seat leaving as it is asked who plays first leaves the next to choose" $ do
    let options = PlayOptions.none {PlayOptions.first = FirstTurn.ChosenBy 2}
        gone :: [Natural.Natural]
        gone = [2, 3]
        ask chooser _ = State.modify' (<> [chooser]) >> pure (if Foldable.elem chooser gone then Left () else Right (Just chooser))
        ((first, _), asked) = State.runState (State.runStateT (Game.starter (const (pure ())) ask (1 :| [2, 3]) (pure options)) (S.seeded 5)) []
    Spec.assertEqWith s "asked, in turn order" asked [2, 3, 1]
    Spec.assertEqWith s "the first still there chose" (fmap fst first) (Just 1)

  Spec.it s "the goldfish answers each seat the options give it, the exchange asked nothing, and a game played on from its recording's start ends as it did" $ do
    matchup <- BotSpec.bears s registry
    reference <- fmap S.fixtureRegistry (traverse (S.cardOf s registry) ["Grizzly Bears", "Forest"])
    let seed = Generator.key (S.seeded 7)
        options = PlayOptions.none {PlayOptions.first = FirstTurn.Taken 1, PlayOptions.goldfish = Set.fromList [1, 2]}
    askedRef <- IORef.newIORef (0 :: Int)
    let exchange _ = Nothing <$ IORef.modifyIORef' askedRef (+ 1)
    (report, _) <- capturing
    (outcome, recorded) <- Command.game report (Text.pack "the web client") exchange (pure Nothing) (const (pure ())) (const []) (pure ()) (pure options) Sample.known (S.fixtureRegistry []) GameSettings.plain (fmap snd matchup) seed
    branched <- Command.branch exchange (pure Nothing) (const (pure ())) (const []) (pure ()) (pure options) Sample.known reference Nothing recorded 0 seed
    asked <- IORef.readIORef askedRef
    Spec.assertEqWith s "the exchange asked" asked 0
    Spec.assertBool s (Either.isRight outcome) ("the game has a result: " <> show (fmap fst outcome))
    Spec.assertEqWith s "the game played on's result" (fmap fst branched) (fmap (Just . fst) outcome)

  Spec.it s "a decision the bot gets wrong is saved with the game so far, both answers and its place, dealt or played on, and replays to it" $ do
    matchup <- BotSpec.sevens s registry
    let seed = Generator.key (S.seeded 7)
        options = PlayOptions.none {PlayOptions.first = FirstTurn.Taken 1, PlayOptions.goldfish = Set.fromList [1, 2]}
        silent _ = pure Nothing
    (report, _) <- capturing
    -- Alice's `nth` priority, passed, which the bot would answer otherwise.
    let saving nth savedRef underway =
          pure
            Observer.MkObserver
              { Observer.before = \_ -> pure (),
                Observer.after = \asked _ -> case Asked.prompt asked of
                  Prompt.ChooseAction _ pid (other : _) | pid == S.alice -> Game.underneath $ do
                    (count, held) <- IORef.readIORef savedRef
                    soFar <- Command.soFar underway
                    IORef.writeIORef savedRef (count + 1, if count == nth then Just (Record.disputed (Record.answerOf (Command.labelled underway) asked other) soFar) else held)
                  _ -> pure ()
              }
        checked what savedRef = do
          (_, held) <- IORef.readIORef savedRef
          file <- maybe (Spec.assertFailure s (what <> ": saved")) pure held
          read' <- either (Spec.assertFailure s . Text.unpack) pure (Common.parse (Command.rendered file) >>= Codec.decode Codec.Scenario.codec)
          Spec.assertEqWith s (what <> ": read back") read' file
          Misplay.MkMisplay at bot <- maybe (Spec.assertFailure s (what <> ": the decision")) pure (Scenario.misplay file)
          Spec.assertEqWith s (what <> ": the player's answer is the last entry") (at + 1) (Natural.length (Scenario.timeline file))
          Spec.assertEqWith s (what <> ": the bot's answer") (Answer.prompt bot, Answer.with bot) (Text.pack "ChooseAction", R.Number 0)
          (_, stopped) <- Scenario.Runner.replay registry Scenario.Runner.unkept (Just at) file
          case stopped of
            Right (Stop.MkBefore taken _ asked) -> case Asked.prompt asked of
              Prompt.ChooseAction _ pid _ -> Spec.assertEqWith s (what <> ": the replay stops at Alice's priority") (taken, pid) (at, S.alice)
              _ -> Spec.assertBool s False (what <> ": the replay stops at another prompt")
            Right (Stop.MkEnded _) -> Spec.assertBool s False (what <> ": the replay ended")
            Left failure -> Spec.assertBool s False (what <> ": " <> Text.unpack (Scenario.Runner.render failure))
          (_, whole) <- Scenario.Runner.replay registry Scenario.Runner.unkept Nothing file
          Spec.assertBool s (Either.isRight whole) (what <> ": the player's answer replays")
    dealtRef <- IORef.newIORef (0 :: Int, Nothing)
    (_, recorded) <- Command.game report (Text.pack "the web client") silent (pure Nothing) (const (pure ())) (saving 1 dealtRef) (pure ()) (pure options) Sample.known (S.fixtureRegistry []) GameSettings.plain (fmap snd matchup) seed
    checked "dealt" dealtRef
    reference <- fmap S.fixtureRegistry (traverse (S.cardOf s registry) ["Grizzly Bears", "Forest"])
    playedOnRef <- IORef.newIORef (0 :: Int, Nothing)
    _ <- Command.branch silent (pure Nothing) (const (pure ())) (saving 0 playedOnRef) (pure ()) (pure options) Sample.known reference Nothing recorded 9 seed
    checked "played on" playedOnRef

  Spec.it s "CR 104.3a / 800.4 a seat leaving a game of three played on from a position, as another discards, is in the game so far, which replays past it" $ do
    matchup <- BotSpec.bears s registry
    reference <- fmap S.fixtureRegistry (traverse (S.cardOf s registry) ["Grizzly Bears", "Forest"])
    let seed = Generator.key (S.seeded 7)
        decks = fmap snd matchup <> pure (snd (NonEmpty.head matchup))
        options = PlayOptions.none {PlayOptions.first = FirstTurn.Taken 1}
    (report, _) <- capturing
    (_, dealt) <- Command.game report (Text.pack "the web client") (const (pure Nothing)) (pure Nothing) (const (pure ())) (const []) (pure ()) (pure options) Sample.known (S.fixtureRegistry []) GameSettings.plain decks seed
    leftRef <- IORef.newIORef False
    soFarRef <- IORef.newIORef Nothing
    let exchange request = do
          left <- IORef.readIORef leftRef
          soFar <- IORef.readIORef soFarRef
          let question = Request.question request
          case soFar of
            Just _ -> pure Nothing
            Nothing
              | not left && Question.seat question == S.bob && Question.kind question == Text.pack "ChooseDiscard" -> do
                  IORef.writeIORef leftRef True
                  Exception.Extra.throw (Leaving.MkLeaving (PlayerId.unwrap S.carol))
              | otherwise -> pure (Just (Right (RemoteSeatSpec.answer request)))
        -- The game so far as the next turn's first priority is answered.
        watching underway =
          pure
            Observer.MkObserver
              { Observer.before = \_ -> pure (),
                Observer.after = \asked _ -> case Asked.prompt asked of
                  Prompt.ChooseAction {} -> Game.underneath $ do
                    left <- IORef.readIORef leftRef
                    Monad.when left (Command.soFar underway >>= IORef.writeIORef soFarRef . Just)
                  _ -> pure ()
              }
    _ <- Command.branch exchange (pure Nothing) (const (pure ())) watching (pure ()) (pure options) Sample.known reference Nothing dealt 1000 seed
    file <- IORef.readIORef soFarRef >>= maybe (Spec.assertFailure s "played on past the seat leaving") pure
    Spec.assertEqWith s "it holds the one concession" (Foldable.length (Seq.filter ((== Entry.Do Move.Concede) . Timed.entry) (Scenario.timeline file))) 1
    (_, replayed) <- Scenario.Runner.replay registry Scenario.Runner.unkept Nothing file
    Spec.assertBool s (Either.isRight replayed) ("it replays: " <> either (Text.unpack . Scenario.Runner.render) (const "") replayed)

  Spec.it s "CR 104.3a a concession while a game played on from a position is pending ends it there" $ do
    matchup <- BotSpec.bears s registry
    reference <- fmap S.fixtureRegistry (traverse (S.cardOf s registry) ["Grizzly Bears", "Forest"])
    let seed = Generator.key (S.seeded 7)
        options = PlayOptions.none {PlayOptions.first = FirstTurn.Taken 1, PlayOptions.goldfish = Set.fromList [1, 2]}
    (report, _) <- capturing
    (_, recorded) <- Command.game report (Text.pack "the web client") (const (pure Nothing)) (pure Nothing) (const (pure ())) (const []) (pure ()) (pure options) Sample.known (S.fixtureRegistry []) GameSettings.plain (fmap snd matchup) seed
    let exchange :: (Stack.HasCallStack) => Request.Request -> IO a
        exchange request = Exception.Extra.throw (Conceded.MkConceded (PlayerId.unwrap (Question.seat (Request.question request))))
    branched <- Command.branch exchange (pure Nothing) (const (pure ())) (const []) (pure ()) (pure PlayOptions.none {PlayOptions.goldfish = Set.singleton 1}) Sample.known reference Nothing recorded 0 seed
    Spec.assertEqWith s "the game stops" (fmap fst branched) (Left (Text.pack "conceded"))

  Spec.it s "a bot's decision clock runs out once its think limit has passed, and never at 0" $ do
    let asked limit = do
          expired <- Command.timed limit
          before <- expired
          Game.underneath (Clock.getMonotonicTimeNSec >>= waitPast)
          after <- expired
          pure (before, after)
        -- Until 20 milliseconds have passed since `start`.
        waitPast start = Clock.getMonotonicTimeNSec >>= \now -> Monad.when (now - start < 20000000) (waitPast start)
        run limit = Except.runExceptT (State.evalStateT (asked limit) (S.seeded 1))
    unlimited <- run 0
    Spec.assertEqWith s "at 0, never out" unlimited (Right (False, False))
    limited <- run 10
    Spec.assertEqWith s "at 10 milliseconds, out 20 milliseconds on" (fmap snd limited) (Right True)
