{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Web.Manabrew.*: games played by clients that see nothing but
-- the protocol's JSON.
module Parun.WebManabrewSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.IO.Class as MonadIO
import qualified Control.Monad.Trans.Except as Except
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Play.Game as Play.Game
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Registry as Registry
import qualified Parun.Scenario.Load as Load
import qualified Parun.Scenario.Prompt as Scenario.Prompt
import qualified Parun.Scenario.PromptOffer as PromptOffer
import qualified Parun.ShortcutSpec as ShortcutSpec
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Types.ShortcutPoint as ShortcutPoint
import qualified Parun.Types.Stop as Stop
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Web.Manabrew.Ask as Ask
import qualified Parun.Web.Manabrew.Match as Match
import qualified Parun.Web.Manabrew.Paused as Paused
import qualified Parun.Web.Manabrew.View as View
import qualified Parun.Web.Manabrew.Wire as Wire
import qualified Parun.WebQuestionSpec as WebQuestionSpec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "WebManabrew" $ do
  Spec.it s "a game plays from who goes first to its end over the protocol alone" $ do
    match <- begun s registry Nothing [("Mountain", 9), ("Raging Goblin", 6), ("Lightning Bolt", 5)]
    (kinds, played) <- playedOut match
    Spec.assertEqWith s "nothing stopped it" (Match.stopped played) Nothing
    let view = Match.gameView (Just S.alice) played
    Spec.assertEqWith s "it is over" (at ["gameOver"] view) (Just (Value.boolean True))
    Spec.assertBool s (Foldable.elem (at ["winnerId"] view) [Just (Value.string "player-0"), Just (Value.string "player-1")]) "someone won"
    Spec.assertEqWith s "both are told" (fmap (\pid -> fmap typeOf (Match.promptFor pid played >>= at ["input"])) [S.alice, S.bob]) [Just "gameOver", Just "gameOver"]
    Spec.assertEqWith
      s
      "prompts"
      (filter (\kind -> Set.notMember (Text.pack kind) kinds) ["chooseStartingPlayer", "mulligan", "chooseAction", "payManaCost", "chooseBoardTargets", "chooseAttackers", "chooseBlockers"])
      []
  Spec.it s "CR 400.2 a hand and a library are counts to all but their owner" $ do
    match <- begun s registry (Just S.alice) burn >>= stepped (withType "mulligan" (\_ -> keep True)) >>= stepped (withType "mulligan" (\_ -> keep True))
    let zone kind owner = fmap (\z -> (at ["count"] z, fmap Foldable.length (at ["cards"] z >>= listed))) . Foldable.find (\z -> at ["zone"] z == Just (Value.string kind) && at ["ownerId"] z == Just (Value.string owner)) . Foldable.concat . (at ["zones"] Monad.>=> listed)
        mine = Match.gameView (Just S.alice) match
        theirs = Match.gameView (Just S.bob) match
        public = Match.gameView Nothing match
        count n = Just (Value.integer n)
    Spec.assertEqWith s "alice's hand to alice" (zone "hand" "player-0" mine) (Just (count 7, Just 7))
    Spec.assertEqWith s "alice's hand to bob" (zone "hand" "player-0" theirs) (Just (count 7, Just 0))
    Spec.assertEqWith s "alice's hand to a spectator" (zone "hand" "player-0" public) (Just (count 7, Just 0))
    Spec.assertEqWith s "bob's hand to a spectator" (zone "hand" "player-1" public) (Just (count 7, Just 0))
    Spec.assertEqWith s "alice's library to alice" (zone "library" "player-0" mine) (Just (count 33, Just 0))
    Spec.assertBool s (Text.isInfixOf (Text.pack "Mountain") (Common.render mine)) "alice reads her cards"
    Spec.assertBool s (not (Foldable.any (\name -> Text.isInfixOf (Text.pack name) (Common.render public)) ["Mountain", "Lightning Bolt", "Raging Goblin"])) "a spectator reads none"
    Spec.assertEqWith s "a card's printing is its deck's" (fmap (\c -> (at ["identity", "setCode"] c, at ["identity", "cardNumber"] c)) (Foldable.find (\c -> at ["identity", "name"] c == Just (Value.string "Mountain")) (zoneOf "hand" "player-0" mine))) (Just (Just (Value.string "LEA"), Just (Value.string "291")))
  Spec.it s "a refused response says why and leaves the prompt open" $ do
    match <- begun s registry (Just S.alice) burn
    let open = Match.promptId match
        refusal pid n action = fmap (either (Just . Wire.code) (const Nothing)) (Match.respond pid n action match)
    stale <- refusal S.alice (open + 1) (keep True)
    other <- refusal S.bob open (keep True)
    mistyped <- refusal S.alice open (output "chooseNumber" [("type", Value.string "numberDecision")])
    misshapen <- refusal S.alice open (output "mulligan" [("type", Value.string "mulliganDecision"), ("keep", Value.integer 1)])
    Spec.assertEqWith s "a stale prompt, another's, another type, another shape" [stale, other, mistyped, misshapen] (fmap Just [Wire.MkStalePrompt, Wire.MkWrongPlayer, Wire.MkWrongPromptType, Wire.MkInvalidShape])
    after <- stepped (withType "mulligan" (\_ -> keep True)) match
    Spec.assertEqWith s "bob is asked next" (Match.deciding after) (Just S.bob)
    again <- Match.respond S.bob open (keep True) after
    Spec.assertEqWith s "an answered prompt's id" (either (Just . Wire.code) (const Nothing) again) (Just Wire.MkStalePrompt)
    main <- stepped (withType "mulligan" (\_ -> keep True)) after
    unknown <- Match.respond S.alice (Match.promptId main) (output "chooseAction" [("type", Value.string "act"), ("actionId", Value.string "act-99")]) main
    Spec.assertEqWith s "an action not on offer" (either (Just . Wire.code) (const Nothing) unknown) (Just Wire.MkUnknownActionId)
  Spec.it s "CR 733.2c a seat that stopped a shortcut is asked for an action, and told it may not pass" $ do
    loop <- ShortcutSpec.gond s registry S.bothPlayers >>= ShortcutSpec.lightning s registry S.bob
    let passed = do
          ShortcutSpec.MkStanding _ asked <- ShortcutSpec.playing loop (Map.singleton S.bob (ShortcutPoint.MkShortcutPoint 1 2)) (ShortcutSpec.planned 1 [1])
          ask <- askOf [] asked
          Just (either (Just . Wire.message) (const Nothing) (Ask.respond ask (Value.object [Value.pair "type" (Value.string "pass")])))
    Spec.assertEqWith s "refused, and why" passed (Just (Just (Text.pack "you may not pass here")))
  Spec.it s "CR 733.2a a repeat is proposed by its pass, then its count, or not at all" $ do
    loop <- ShortcutSpec.gond s registry S.bothPlayers
    let picking indices = Value.object [Value.pair "type" (Value.string "selectionDecision"), Value.pair "chosenIndices" (Value.array (fmap Value.integer indices))]
        counting n = Value.object [Value.pair "type" (Value.string "numberDecision"), Value.pair "chosenNumber" (Value.integer n)]
        proposing outputs = do
          ShortcutSpec.MkStanding _ asked <- ShortcutSpec.playing loop Map.empty (ShortcutSpec.planned 1 [0])
          ask <- askOf [] asked
          let go current remaining = case remaining of
                [] -> Nothing
                output' : rest -> case Ask.respond current output' of
                  Right (Ask.MkNext next) -> go next rest
                  Right (Ask.MkAnswer _ reply) -> Just reply
                  Left _ -> Nothing
          go ask outputs
    Spec.assertEqWith s "the one pass, seven times" (proposing [picking [0], counting 7]) (Just (R.Array [R.Number 0, R.Number 7]))
    Spec.assertEqWith s "past the most" (proposing [picking [0], counting 101]) Nothing
    Spec.assertEqWith s "never mind" (proposing [picking [1]]) (Just R.Null)
  Spec.it s "CR 104.3a a player concedes while another is asked, and the other wins" $ do
    match <- begun s registry (Just S.alice) burn
    let directive = Value.object [Value.pair "type" (Value.string "concede")]
    case Match.direct S.bob directive match of
      Left problem -> Spec.assertFailure s (show problem)
      Right after -> do
        let view = Match.gameView Nothing after
        Spec.assertEqWith s "asked" (Match.deciding match) (Just S.alice)
        Spec.assertEqWith s "winner" (at ["winnerId"] view) (Just (Value.string "player-0"))
        Spec.assertEqWith s "statuses" (fmap (at ["status"]) (Foldable.concat (at ["players"] view >>= listed))) [Just (Value.string "playing"), Just (Value.string "conceded")]
  Spec.it s "CR 601.2 a spell is paid for by hand, aimed, and cancelled" $ do
    match <- begun s registry (Just S.alice) burn >>= untilWhen (asks "payManaCost") (casting "Lightning Bolt")
    let shown key = promptOf match >>= at ["input", key]
    Spec.assertEqWith s "cost" (shown "manaCost") (Just (Value.string "{R}"))
    Spec.assertEqWith s "the one source" (fmap (fmap (at ["type"])) (shown "actions" >>= listed)) (Just [Just (Value.string "activateManaAbility")])
    Spec.assertEqWith s "spell" (shown "cardName") (Just (Value.string "Lightning Bolt"))
    Spec.assertEqWith s "not covered yet" (shown "canConfirmFromPool") (Just (Value.boolean False))
    unpaid <- Match.respond S.alice (Match.promptId match) (output "payManaCost" [("type", Value.string "pay"), ("auto", Value.boolean False)]) match
    Spec.assertEqWith s "an unpaid cost can't be confirmed" (either (Just . Wire.code) (const Nothing) unpaid) (Just Wire.MkInvalidShape)
    back <- stepped (withType "payManaCost" (\_ -> output "payManaCost" [("type", Value.string "cancel")])) match
    Spec.assertEqWith s "CR 734.1 cancelled, back in hand" (fmap Foldable.length (at ["stack"] (Match.gameView Nothing back) >>= listed), Foldable.length (zoneOf "hand" "player-0" (Match.gameView (Just S.alice) back))) (Just 0, 6)
    cast <- stepped (withType "payManaCost" (output "payManaCost" . foldMap (\a -> [("type", Value.string "act"), ("actionId", Maybe.fromMaybe Value.null (at ["id"] a))]) . take 1 . Foldable.concat . (at ["actions"] Monad.>=> listed))) match
    let aimedAt = at ["stack"] (Match.gameView (Just S.bob) cast) >>= listed >>= Maybe.listToMaybe >>= at ["targets"]
    Spec.assertEqWith s "bob sees it aimed at him" aimedAt (Just (Value.array [Value.object [Value.pair "kind" (Value.string "player"), Value.pair "id" (Value.string "player-1")]]))

  Spec.it s "CR 601.2h a payment made automatically is one response" $ do
    match <- begun s registry (Just S.alice) [("Mountain", 12), ("Goblin Piker", 8)] >>= untilWhen (asks "payManaCost") (casting "Goblin Piker")
    paid <- stepped (withType "payManaCost" (\_ -> output "payManaCost" [("type", Value.string "pay"), ("auto", Value.boolean True)])) match
    Spec.assertEqWith s "cost" (promptOf match >>= at ["input", "manaCost"]) (Just (Value.string "{1}{R}"))
    Spec.assertEqWith s "the next prompt is priority, the spell cast" (Match.promptId paid, asks "chooseAction" paid, stackSize paid) (Match.promptId match + 1, True, 1)
    let mountains = filter (\c -> at ["controllerId"] c == Just (Value.string "player-0") && at ["tapped"] c == Just (Value.boolean True)) (zoneOf "battlefield" "player-0" (Match.gameView Nothing paid))
    Spec.assertEqWith s "two lands tapped" (Foldable.length mountains) 2
  Spec.it s "CR 117.3d a seat passes on until a step, or until the stack it saw is gone" $ do
    let passing fields = output "chooseAction" ([("type", Value.string "pass")] <> fields)
        until' = passing [("exhaustStack", Value.boolean False), ("until", Value.object [Value.pair "playerId" (Value.string "player-0"), Value.pair "phase" (Value.string "main1"), Value.pair "throughCombat" (Value.boolean False)])]
        when match = let view = Match.gameView Nothing match in (at ["turn"] view, at ["step"] view)
        alices match = Match.deciding match == Just S.alice
    match <- begun s registry (Just S.alice) burn >>= untilWhen (asks "chooseAction") (client False)
    first <- untilWhen (\m -> snd (when m) == Just (Value.string "main1")) (client False) match
    later <- stepped (withType "chooseAction" (const until')) first >>= untilWhen alices (client False)
    Spec.assertEqWith s "asked again in her next main phase" (when first, when later) ((Just (Value.integer 1), Just (Value.string "main1")), (Just (Value.integer 3), Just (Value.string "main1")))
    ready <- untilWhen (\m -> when m == (Just (Value.integer 3), Just (Value.string "main1")) && alices m) (casting "nothing") match
    two <- untilWhen (\m -> stackSize m == 2 && alices m && asks "chooseAction" m) stacking ready
    Spec.assertEqWith s "two on the stack" (stackSize two) 2
    gone <- stepped (withType "chooseAction" (const (passing [("exhaustStack", Value.boolean True)]))) two >>= untilWhen alices (client False)
    Spec.assertEqWith s "asked again once both resolved" (stackSize gone, when gone) (0, when two)
  Spec.it s "CR 508.1b what each attacker attacks is asked once, with the attack" $ do
    jace <- S.printingOf s registry "Jace Beleren"
    bears <- S.printingOf s registry "Grizzly Bears"
    match <- begun s registry (Just S.alice) burn
    case S.combatBoardOf [bears, bears] [jace] of
      (gs, [one, two], [walker]) -> do
        let board = S.addCounter CounterKind.Loyalty 3 walker gs
            card = Value.text . Wire.card
            declaring = Match.advance match (fmap (Right . snd) (Engine.runGameAsked (Answerer.unwrap relaying) board (Combat.declareAttackers S.manaPerformer S.alice)))
            attack = output "chooseAttackers" [("type", Value.string "declareAttackers"), ("assignments", Value.array [pairing "attackerId" "targetId" (card one) (card walker), pairing "attackerId" "targetId" (card two) (Value.string "player-1")])]
        asked <- declaring
        Spec.assertEqWith s "the targets" (fmap (fmap (at ["id"])) (promptOf asked >>= at ["input", "attackTargets"] >>= listed)) (Just [Just (Value.string "player-1"), Just (card walker)])
        after <- stepped (withType "chooseAttackers" (const attack)) asked
        Spec.assertEqWith s "nothing more is asked" (Match.deciding after, Match.stopped after) (Nothing, Nothing)
        Spec.assertEqWith s "each attacks where declared" (Combat.Type.attackers (TurnRegisters.combat (GameState.turn (Match.gameOf after)))) (Map.fromList [(one, AttackTarget.OfPlaneswalker walker), (two, AttackTarget.OfPlayer S.bob)])
      _ -> Spec.assertFailure s "fixture should give alice two creatures and bob a Jace"

  Spec.it s "CR 201.4a a card's name is picked from every one its choice allows" $ do
    match <- begun s registry (Just S.alice) [("Swamp", 20), ("Cabal Therapy", 20)] >>= untilWhen (asks "chooseFromSelection") naming
    let labels = Maybe.mapMaybe (at ["label"]) (Foldable.concat (promptOf match >>= at ["input", "options"] >>= listed))
        picked name = output "chooseFromSelection" [("type", Value.string "selectionDecision"), ("chosenIndices", Value.array (fmap (Value.integer . toInteger) (Foldable.toList (List.elemIndex (Value.string name) labels))))]
        therapies played = Foldable.length (filter ((== Just (Value.string "Cabal Therapy")) . at ["identity", "name"]) (zoneOf "graveyard" "player-1" (Match.gameView Nothing played)))
    Spec.assertEqWith s "so many" (fmap (\key -> promptOf match >>= at ["input", key]) ["minTotal", "maxTotal"]) [Just (Value.integer 1), Just (Value.integer 1)]
    Spec.assertEqWith s "a nonland name in no deck, and a land's" (fmap (\name -> Foldable.elem (Value.string name) labels) ["Grizzly Bears", "Swamp"]) [True, False]
    Spec.assertEqWith s "bob has discarded none" (therapies match) 0
    let held = Foldable.length . filter ((== Just (Value.string "Cabal Therapy")) . at ["identity", "name"]) . zoneOf "hand" "player-1" . Match.gameView (Just S.bob)
    named <- stepped (withType "chooseFromSelection" (const (picked "Cabal Therapy"))) match
    Spec.assertBool s (held match > 0) "bob holds some"
    Spec.assertEqWith s "bob discards each card named" (held named, therapies named) (0, held match)
  Spec.it s "CR 701.22a a scry shows the cards, the first on top the top card and the last on the bottom the bottom one" $ do
    match <- begun s registry (Just S.alice) burn
    let gs = Match.gameOf match
        prompt = Prompt.ChooseScry (Decider.MkDecider S.alice) S.alice
    case take 3 (Game.topDown Zone.Library S.alice gs) of
      looked@[one, two, three] -> do
        let asked = Asked.MkAsked [] gs (prompt looked)
            card = Value.text . Wire.card
            action = output "scry" [("type", Value.string "scryDecision"), ("zoneCardIds", Value.array [Value.array [card three, card one], Value.array [card two]])]
            answered = do
              ask <- maybe (Left (Text.pack "no prompt")) Right (askOf [] asked)
              step <- either (Left . Wire.message) Right (Wire.at "output" Right action >>= Ask.respond ask)
              case step of
                Ask.MkAnswer _ reply -> Protocol.decodeAnswer (prompt looked) reply
                Ask.MkNext _ -> Left (Text.pack "asked again")
        Spec.assertEqWith s "zones" (askOf [] asked >>= at ["zones"] . Ask.input) (Just (Value.array [Value.string "libraryTop", Value.string "libraryBottom"]))
        Spec.assertEqWith s "each card is named" (fmap (fmap (Maybe.isJust . at ["identity", "name"])) (askOf [] asked >>= at ["cards"] . Ask.input >>= listed)) (Just [True, True, True])
        Spec.assertEqWith s "bottom, then top" answered (Right ([two], [three, one]))
      _ -> Spec.assertFailure s "alice should have three cards in her library"
  Spec.it s "CR 603.3b the trigger ordered first resolves first, so goes on the stack last" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    match <- begun s registry (Just S.alice) burn
    let (one, gs1) = S.addPermanent bears S.alice (Match.gameOf match)
        (two, gs2) = S.addPermanent bears S.alice gs1
        entry oid = R.Object [(Text.pack "source", PromptOffer.object Protocol.namer oid)]
        question = Question.MkQuestion {Question.seat = S.alice, Question.kind = Text.pack "OrderTriggers", Question.offer = R.Array [entry one, entry two], Question.for = Nothing, Question.withdraw = Nothing}
        board = View.boardFor (Match.table (Match.setup match)) (Just S.alice) gs2
        context = Ask.MkContext {Ask.board = board, Ask.nameable = [], Ask.request = Request.MkRequest {Request.view = Just (View.shown board), Request.question = question, Request.problem = Nothing, Request.depth = 0}}
        action = output "reorder" [("type", Value.string "reorderDecision"), ("orderedIds", Value.array [Value.string "item-0", Value.string "item-1"])]
    case fmap (\ask -> Wire.at "output" Right action >>= Ask.respond ask) (Ask.ask context) of
      Just (Right (Ask.MkAnswer _ reply)) -> Spec.assertEqWith s "put on the stack" reply (R.Array [R.Number 1, R.Number 0])
      _ -> Spec.assertFailure s "the order should be taken"

-- | Each question put to its seat as a match puts it, chance's answered by
-- default.
relaying :: (Monad m) => Answerer.Answerer (Asked.Asked GameState.GameState) (Paused.Paused Match.Pending R.Reply m)
relaying = Answerer.MkAnswerer $ \asked ->
  Answerer.unwrap (Protocol.over (\_ reply -> pure (Right reply)) (fmap Right . Paused.ask . Match.MkPending (Asked.game asked) []) (Answerer.MkAnswerer (pure . Replay.defaultAnswer . Asked.prompt))) asked

-- | Every kind of question the scenarios answer, asked over the protocol and
-- answered twice, with the least and the most it takes: the engine takes each
-- answer.
corpusSpec :: (Stack.HasCallStack, MonadIO.MonadIO n) => DataRoot.DataRoot -> Spec.Spec IO n -> Registry.Registry IO -> n ()
corpusSpec dataRoot s registry = Spec.describe s "WebManabrew" $ do
  scan <- MonadIO.liftIO (WebQuestionSpec.once (WebQuestionSpec.scenariosByKind (Load.rootIn dataRoot)))
  Spec.describe s "every kind of question the scenarios answer has a prompt" . Foldable.for_ [minBound .. maxBound] $ \promptKind -> do
    let kind = Scenario.Prompt.nameOf promptKind
    Monad.unless (Foldable.elem kind WebQuestionSpec.poolOnlyKinds) . Spec.it s (Text.unpack kind) $ do
      byKind <- scan
      found <- WebQuestionSpec.firstUnpooled registry kind (Map.findWithDefault [] kind byKind)
      refusals <- Traversable.for (Either.rights (foldMap snd found)) $ \stop -> case stop of
        Stop.MkBefore _ _ asked -> do
          allowed <- nameable registry asked
          pure (Foldable.concatMap (\greedy -> foldMap (\why -> [(Scenario.Prompt.kindOf (Asked.prompt asked), greedy, why)]) (refused greedy allowed asked)) [False, True])
        _ -> pure []
      Spec.assertEqWith s "refused" (ListUtils.nubOrd (Foldable.concat refusals)) []

-- | The names a prompt to name a card allows, as a match works them out.
nameable :: (Monad m) => Registry.Registry m -> Asked.Asked GameState.GameState r -> m [CardName.CardName]
nameable registry asked = foldMap fst <$> Except.runExceptT (State.runStateT (Play.Game.nameable registry asked) (S.seeded 1))

-- | A question the engine asks, as alice's or bob's prompt, allowing these
-- card names.
askOf :: [CardName.CardName] -> Asked.Asked GameState.GameState r -> Maybe Ask.Ask
askOf allowed asked = do
  request <- Protocol.requestFor asked
  Ask.ask Ask.MkContext {Ask.board = View.boardFor (tableOf (fmap (\pid -> (pid, ())) (S.alice :| [S.bob]))) (Just (Question.seat (Request.question request))) (Asked.game asked), Ask.nameable = allowed, Ask.request = request}

-- | Why a question can't be asked and answered over the protocol, if it can't.
refused :: Bool -> [CardName.CardName] -> Asked.Asked GameState.GameState r -> Maybe Text.Text
refused greedy allowed asked = do
  request <- Protocol.requestFor asked
  let question = Request.question request
      engine reply = either Just (const Nothing) (Protocol.decodeAnswer (Asked.prompt asked) reply >>= Protocol.onOffer (Question.offer question) (Asked.prompt asked))
      walk :: Natural.Natural -> Ask.Ask -> Maybe Text.Text
      walk n ask
        | n == 0 = Just (Text.pack "asked without end")
        | otherwise = case client greedy (Ask.input ask) of
            Nothing -> Just (Text.pack "the client can't answer " <> Common.render (Ask.input ask))
            Just action -> case Wire.at "output" Right action >>= Ask.respond ask of
              Left problem -> Just (Wire.message problem <> Text.pack " to " <> Common.render (Ask.input ask))
              Right (Ask.MkNext next) -> walk (n - 1) next
              Right (Ask.MkAnswer _ reply) -> fmap (<> Text.pack (" to " <> show reply)) (engine reply)
  if Text.unpack (Question.kind question) == "Concede"
    then Nothing
    else maybe (Just (Text.pack "no prompt")) (walk 60) (askOf allowed asked)

-- Clients --------------------------------------------------------------------

-- | A PromptOutput within what a PromptInput allows, reading nothing else: the
-- least it takes, or if greedy the most.
client :: Bool -> Value.Value -> Maybe Value.Value
client greedy input =
  let kind = typeOf input
      number key = at [key] input >>= either (const Nothing) Just . Common.asInteger
      list key = Foldable.concat (at [key] input >>= listed)
      ids key = Maybe.mapMaybe (at ["id"]) (list key)
      size least most = if greedy then number most else number least
      say = Just . output kind
      some n = take (maybe 0 Integer.toIntSaturating n)
      tag t = ("type", Value.string t)
   in case kind of
        "chooseStartingPlayer" -> say [tag "chooseStartingPlayerDecision", ("playerId", Maybe.fromMaybe Value.null (Maybe.listToMaybe (list "playerIds")))]
        "mulligan" -> say [tag "mulliganDecision", ("keep", Value.boolean True)]
        "mulliganPutBack" -> say [tag "mulliganPutBackDecision", ("cardIds", Value.array (some (number "count") (ids "cards")))]
        "chooseAction" -> case filter ((/= Just (Value.boolean True)) . at ["isManaAbility"]) (list "actions") of
          first : _ | greedy -> say [tag "act", ("actionId", Maybe.fromMaybe Value.null (at ["id"] first))]
          _ -> say [tag "pass", ("exhaustStack", Value.boolean False)]
        "payManaCost" -> case ids "actions" of
          first : _ | greedy, at ["canConfirmFromPool"] input /= Just (Value.boolean True) -> say [tag "act", ("actionId", first)]
          _ | at ["canConfirmFromPool"] input == Just (Value.boolean True) || greedy -> say [tag "pay", ("auto", Value.boolean True)]
          _ -> say [tag "cancel"]
        "chooseAttackers" -> say [tag "declareAttackers", ("assignments", Value.array (if greedy then Maybe.mapMaybe (\a -> pairing "attackerId" "targetId" <$> at ["attackerId"] a <*> (at ["validTargetIds"] a >>= listed >>= Maybe.listToMaybe)) (list "attackers") else []))]
        "chooseBlockers" -> say [tag "declareBlockers", ("assignments", Value.array (if greedy then blocking (list "attackers") else []))]
        "chooseCombatDamageAssignment" -> do
          assignee <- Maybe.listToMaybe (list "blockerIds" <> foldMap pure (at ["defenderId"] input))
          total <- number "totalDamage"
          say [tag "combatDamageAssignmentDecision", ("assignments", Value.array [Value.object [Value.pair "assigneeId" assignee, Value.pair "damage" (Value.integer total)]])]
        "chooseBoardTargets" -> say [tag "boardTargets", ("chosen", Value.array (some (size "minTargets" "maxTargets") (list "candidates")))]
        "chooseCards" -> say [tag "chooseCardsDecision", ("chosenCardIds", Value.array (some (size "min" "max") (ids "cards")))]
        "chooseColor" -> say [tag "colorDecision", ("chosenColors", Value.object (foldMap (foldMap (\name -> [Value.pair (Text.unpack name) (Value.integer 1)]) . Common.asText) (take 1 (list "validColors"))))]
        "chooseBoolean" -> say [tag "decision", ("value", Value.boolean greedy)]
        "chooseNumber" -> say [tag "numberDecision", ("chosenNumber", maybe Value.null Value.integer (size "min" "max"))]
        "chooseFromSelection" -> do
          least <- number "minTotal"
          most <- number "maxTotal"
          let weigh o = Maybe.fromMaybe 1 (at ["weight"] o >>= either (const Nothing) Just . Common.asInteger)
              pick (total, chosen) (i, o)
                | total + weigh o <= (if greedy then most else least) = (total + weigh o, chosen <> [Value.integer i])
                | otherwise = (total, chosen)
          say [tag "selectionDecision", ("chosenIndices", Value.array (snd (Foldable.foldl' pick (0, []) (zip [0 ..] (list "options")))))]
        "scry" -> say [tag "scryDecision", ("zoneCardIds", Value.array (fmap Value.array (if greedy then [ids "cards", []] else [[], ids "cards"])))]
        "reorder" -> say [tag "reorderDecision", ("orderedIds", Value.array ((if greedy then id else reverse) (ids "items")))]
        _ -> Nothing

-- | Each blocker on the first attacker it may block.
blocking :: [Value.Value] -> [Value.Value]
blocking attackers =
  let every = do
        attacker <- attackers
        blocker <- Foldable.concat (at ["validBlockerIds"] attacker >>= listed)
        Just name <- [at ["attackerId"] attacker]
        pure (Common.render blocker, pairing "blockerId" "attackerId" blocker name)
   in Map.elems (Map.fromListWith (\_ earlier -> earlier) every)

pairing :: String -> String -> Value.Value -> Value.Value -> Value.Value
pairing one other a b = Value.object [Value.pair one a, Value.pair other b]

-- | A game played by two greedy clients, bob never attacking, with every type
-- of prompt they had.
playedOut :: (Monad m) => Match.Match m -> m (Set.Set Text.Text, Match.Match m)
playedOut =
  let go seen match = case Match.deciding match >>= \pid -> fmap ((,) pid) (Match.promptFor pid match >>= at ["input"]) of
        Nothing -> pure (seen, match)
        Just (pid, input) -> do
          let kinds = Set.insert (Text.pack (typeOf input)) seen
          answered <- traverse (\action -> Match.respond pid (Match.promptId match) action match) (client (pid == S.alice || typeOf input /= "chooseAttackers") input)
          case answered of
            Just (Right next) -> go kinds next
            _ -> pure (kinds, match)
   in go Set.empty

-- | The match once its deciding seat has responded so; as it was where the
-- response is refused.
stepped :: (Monad m) => (Value.Value -> Maybe Value.Value) -> Match.Match m -> m (Match.Match m)
stepped respond match = case Match.deciding match >>= \pid -> fmap ((,) pid) (Match.promptFor pid match >>= at ["input"] >>= respond) of
  Just (pid, action) -> Either.fromRight match <$> Match.respond pid (Match.promptId match) action match
  Nothing -> pure match

-- | A response to this type of prompt only.
withType :: String -> (Value.Value -> Value.Value) -> Value.Value -> Maybe Value.Value
withType kind respond input = if typeOf input == kind then Just (respond input) else Nothing

-- | The match played by a client until this holds, or 200 prompts on.
untilWhen :: (Monad m) => (Match.Match m -> Bool) -> (Value.Value -> Maybe Value.Value) -> Match.Match m -> m (Match.Match m)
untilWhen holds respond start =
  let go match n
        | holds match = pure match
        | otherwise = if n == (0 :: Natural.Natural) then pure match else stepped respond match >>= \next -> go next (n - 1)
   in go start 200

-- | Whether a match is at this type of prompt.
asks :: String -> Match.Match m -> Bool
asks kind match = fmap typeOf (promptOf match >>= at ["input"]) == Just kind

stackSize :: Match.Match m -> Int
stackSize match = maybe 0 Foldable.length (at ["stack"] (Match.gameView Nothing match) >>= listed)

-- | Plays a Mountain or Swamp, casts this card, aiming at bob, and otherwise does as
-- little as it can.
casting :: String -> Value.Value -> Maybe Value.Value
casting name input = case typeOf input of
  "chooseAction"
    | wanted : _ <- filter (\a -> Foldable.elem (at ["label"] a) (fmap (Just . Value.string) ["Play Mountain", "Play Swamp", "Cast " <> name])) (Foldable.concat (at ["actions"] input >>= listed)) ->
        Just (output "chooseAction" [("type", Value.string "act"), ("actionId", Maybe.fromMaybe Value.null (at ["id"] wanted))])
  "chooseBoardTargets" -> Just (output "chooseBoardTargets" [("type", Value.string "boardTargets"), ("chosen", Value.array (filter ((== Just (Value.string "player-1")) . at ["id"]) (Foldable.concat (at ["candidates"] input >>= listed))))])
  _ -> client False input

-- | `casting` Cabal Therapy, paid for automatically, up to its choice of name.
naming :: Value.Value -> Maybe Value.Value
naming input
  | typeOf input == "payManaCost" = Just (output "payManaCost" [("type", Value.string "pay"), ("auto", Value.boolean True)])
  | otherwise = casting "Cabal Therapy" input

-- | `casting` Lightning Bolt, paid for automatically.
stacking :: Value.Value -> Maybe Value.Value
stacking input
  | typeOf input == "payManaCost" = Just (output "payManaCost" [("type", Value.string "pay"), ("auto", Value.boolean True)])
  | otherwise = casting "Lightning Bolt" input

-- JSON -----------------------------------------------------------------------

-- | The value down a path of fields.
at :: [String] -> Value.Value -> Maybe Value.Value
at path value = Foldable.foldlM (\v key -> either (const Nothing) Just (Common.asObject v >>= Common.field key)) value path

listed :: Value.Value -> Maybe [Value.Value]
listed = either (const Nothing) Just . Common.asArray

typeOf :: Value.Value -> String
typeOf value = foldMap (either (const "") Text.unpack . Common.asText) (at ["type"] value)

output :: String -> [(String, Value.Value)] -> Value.Value
output kind fields = Value.object [Value.pair "type" (Value.string kind), Value.pair "output" (Value.object (fmap (uncurry Value.pair) fields))]

keep :: Bool -> Value.Value
keep yes = output "mulligan" [("type", Value.string "mulliganDecision"), ("keep", Value.boolean yes)]

promptOf :: Match.Match m -> Maybe Value.Value
promptOf match = Match.deciding match >>= \pid -> Match.promptFor pid match

-- | The cards a view shows in a player's zone.
zoneOf :: String -> String -> Value.Value -> [Value.Value]
zoneOf kind owner view = do
  zone <- Foldable.concat (at ["zones"] view >>= listed)
  Monad.guard (at ["zone"] zone == Just (Value.string kind) && at ["ownerId"] zone == Just (Value.string owner))
  Foldable.concat (at ["cards"] zone >>= listed)

-- Setup ----------------------------------------------------------------------

-- | A match of alice against bob, each with this deck.
begun :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> Maybe PlayerId.PlayerId -> [(String, Natural.Natural)] -> m (Match.Match m)
begun s registry leader names = do
  deck <- fmap (Deck.fromCards . Map.fromList) (traverse (\(name, n) -> fmap (\printing -> (printing, n)) (S.printingOf s registry name)) names)
  let decks = (S.alice, deck) :| [(S.bob, deck)]
  Match.start
    registry
    Match.MkSetup
      { Match.gameId = Text.pack "game",
        Match.table = tableOf decks,
        Match.decks = decks,
        Match.first = leader,
        Match.settings = GameSettings.plain,
        Match.limits = Limits.standard,
        Match.generator = S.seeded 1
      }

tableOf :: NonEmpty (PlayerId.PlayerId, a) -> View.Table
tableOf decks =
  View.MkTable
    { View.seats = fmap fst decks,
      View.naming = Naming.MkNaming (Map.fromList [(S.alice, Text.pack "Alice"), (S.bob, Text.pack "Bob")]),
      View.prints = Map.fromList (fmap (\(pid, _) -> ((pid, Text.pack "Mountain"), (Text.pack "LEA", Text.pack "291"))) (Foldable.toList decks))
    }

burn :: [(String, Natural.Natural)]
burn = [("Mountain", 16), ("Raging Goblin", 12), ("Lightning Bolt", 12)]
