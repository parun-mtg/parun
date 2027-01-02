{-# LANGUAGE Safe #-}

-- | A game played over the Manabrew protocol: held at the prompt it waits on,
-- each response taking it to the next. The host sends each player their own
-- view (gameView) and the prompt to whoever must answer it (promptFor).
module Parun.Web.Manabrew.Match where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Departure as Engine.Departure
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Json.Value as Value
import qualified Parun.Play.Chance as Chance
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Generator as Generator.Play
import qualified Parun.Play.Offer as Offer
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Registry as Registry
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Departure as Departure
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Generator as Generator
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Program as Program
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Web.Manabrew.Ask as Ask
import qualified Parun.Web.Manabrew.Paused as Paused
import qualified Parun.Web.Manabrew.View as View
import qualified Parun.Web.Manabrew.Wire as Wire
import qualified Parun.Web.Question as Question.Web
import qualified Parun.Web.Stops as Stops

-- | What a match is played with.
data Setup = MkSetup
  { gameId :: Text.Text,
    table :: View.Table,
    -- | Each seat's deck, in seating order.
    decks :: NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck),
    -- | Who takes the first turn; Nothing for a seat drawn at random to choose
    -- (CR 103.1).
    first :: Maybe PlayerId.PlayerId,
    settings :: GameSettings.GameSettings,
    limits :: Limits.Limits,
    generator :: Generator.Generator
  }

-- | A question, beside the game as it was asked and the card names it allows
-- (Game.offeredNames).
data Pending = MkPending
  { game :: GameState.GameState,
    nameable :: [CardName.CardName],
    request :: Request.Request
  }

-- | A game stopped at each question: why it ended early, or how it ended.
type Playing m = Paused.Paused Pending R.Reply m (Either Text.Text GameState.GameState)

data Match m = MkMatch
  { setup :: Setup,
    -- | The open prompt's id, each prompt's its own.
    promptId :: Natural.Natural,
    memory :: Memory,
    position :: Position m
  }

data Position m
  = -- | Waiting on a seat, with what its answer goes to.
    MkAsking Pending Ask.Ask (R.Reply -> Playing m)
  | -- | CR 104.1: the game is over.
    MkOver GameState.GameState
  | -- | Play stopped short of an end, and why, at this game.
    MkStopped Text.Text GameState.GameState

-- | What seats have said of questions not asked yet.
data Memory = MkMemory
  { -- | CR 508.1b: what each attacker declared attacks.
    aims :: Map.Map ObjectId.ObjectId Text.Text,
    -- | The source question last answered in a payment made automatically.
    tapped :: Maybe Request.Request,
    passing :: Map.Map PlayerId.PlayerId Passing
  }

-- | How long a seat passes for, where the turn was when it said so, and
-- whether the player whose step it waits for has had a turn since.
data Passing = MkPassing
  { until' :: Ask.Until,
    since :: (Natural.Natural, Phase.Phase),
    arrived :: Bool
  }

unremembered :: Memory
unremembered = MkMemory {aims = Map.empty, tapped = Nothing, passing = Map.empty}

-- | A new match, at its first prompt.
start :: (Monad m) => Registry.Registry m -> Setup -> m (Match m)
start registry s =
  let blank = Setup.gameWith (settings s) (fmap fst (decks s))
   in advance (MkMatch {setup = s, promptId = 0, memory = unremembered, position = MkStopped Text.empty blank}) (play registry s blank)

-- | The whole game, from who goes first to its result.
play :: (Monad m) => Registry.Registry m -> Setup -> GameState.GameState -> Playing m
play registry s blank = do
  let seats = fmap fst (decks s)
      reference = Registry.hoist Paused.lift registry
      asking gs allowed = Paused.ask . MkPending gs allowed
  ((leader, picked), rolled) <- flip State.runStateT (generator s) $ case first s of
    Just pid -> pure (pid, Nothing)
    Nothing -> do
      chooser <- Generator.Play.pick seats
      chosen <- Trans.lift (Protocol.playOrDraw (fmap (Just . Right) . asking blank []) chooser seats)
      pure (Maybe.fromMaybe chooser chosen, Just chooser)
  let seat = Answerer.MkAnswerer $ \asked -> do
        allowed <- Game.offeredNames reference asked
        Answerer.unwrap (Protocol.over (Game.judgingNames reference) (fmap Right . Game.underneath . asking (Asked.game asked) allowed) Chance.chance) asked
      (before, after) = NonEmpty.break ((== leader) . fst) (decks s)
      matchup = Maybe.fromMaybe (decks s) (NonEmpty.nonEmpty (after <> before))
  outcome <- Game.run Program.foldProgramM reference (settings s) (limits s) [] (Map.fromList (fmap (\pid -> (pid, seat)) (NonEmpty.toList seats))) rolled Map.empty picked matchup
  pure (fmap snd outcome)

-- | On to the next prompt a seat must answer, or the end.
advance :: (Monad m) => Match m -> Playing m -> m (Match m)
advance match playing = do
  status <- Paused.resume playing
  case status of
    Paused.MkDone (Right gs) -> pure (reached match (MkOver gs))
    Paused.MkDone (Left why) -> pure (reached match (MkStopped why (gameOf match)))
    Paused.MkWaiting pending k ->
      let (settled, remembered) = settle Stops.full (memory match) (request pending)
          waiting = match {memory = remembered}
       in case settled of
            Just reply -> advance waiting (k reply)
            Nothing -> pure . reached waiting $ case Ask.ask (contextOf (setup match) pending) of
              Just asked -> MkAsking pending asked k
              Nothing -> MkStopped (Text.pack "The Manabrew protocol has no prompt for " <> Question.kind (Request.question (request pending)) <> Text.pack ".") (game pending)

-- | At a new position, under a new prompt id.
reached :: Match m -> Position m -> Match m
reached match at = match {promptId = promptId match + 1, position = at}

contextOf :: Setup -> Pending -> Ask.Context
contextOf s pending =
  let asked = request pending
      gs = game pending
      seat = Just (Question.seat (Request.question asked))
   in Ask.MkContext {Ask.board = maybe (View.boardFor (table s) seat gs) (View.boardOf (table s) gs) (Request.view asked), Ask.nameable = nameable pending, Ask.request = asked}

gameOf :: Match m -> GameState.GameState
gameOf match = case position match of
  MkAsking pending _ _ -> game pending
  MkOver gs -> gs
  MkStopped _ gs -> gs

-- Settling -------------------------------------------------------------------

-- | The answer to a question its seat need not be asked, one it has answered
-- already, one with a single answer or one its `setting` leaves to the client,
-- and what is remembered after. A refused answer is never made again for the
-- seat.
settle :: Stops.Stops -> Memory -> Request.Request -> (Maybe R.Reply, Memory)
settle setting remembered asked =
  let question = Request.question asked
      seat = Question.seat question
      kind = Text.unpack (Question.kind question)
      aimed = if Foldable.elem kind ["ChooseAttackTarget", "DeclareBands"] then remembered else remembered {aims = Map.empty}
      forgetful = aimed {tapped = Nothing, passing = Map.delete seat (passing aimed)}
      before = Monad.mfilter (\earlier -> samePayment earlier asked) (tapped aimed)
      paidOn = Monad.guard (Stops.paysMana setting || Maybe.isJust before) *> Question.Web.paying before asked
   in case Question.Web.automatic setting asked of
        -- CR 104.3a: a seat concedes by the directive (concede).
        Just reply -> (Just reply, if kind == "Concede" then remembered else aimed)
        _
          | Maybe.isJust (Request.problem asked) -> (Nothing, forgetful {aims = Map.empty})
          | Just reply <- paidOn -> (Just reply, if kind == "ChooseManaSource" then aimed {tapped = Just asked} else aimed)
          | kind == "ChooseAttackTarget",
            Just (oid, reply) <- aimedAt remembered asked ->
              (Just reply, remembered {aims = Map.delete oid (aims remembered)})
          | kind == "ChooseAction",
            Just waiting <- Map.lookup seat (passing aimed),
            Just again <- passOn asked waiting,
            Just i <- Question.Web.passIndex asked ->
              (Just (R.Number i), aimed {tapped = Nothing, passing = Map.insert seat again (passing aimed)})
          | otherwise -> (Nothing, forgetful)

-- | Whether two questions are the same seat's about the same payment, as far
-- as the top of the stack tells.
samePayment :: Request.Request -> Request.Request -> Bool
samePayment one other =
  let top r = fmap (fmap ObjectView.object . Maybe.listToMaybe . PlayerView.stack) (Request.view r)
      seat = Question.seat . Request.question
   in seat one == seat other && top one == top other

-- | CR 508.1b: the attacker asked about, and what it was declared attacking,
-- where that is still on offer.
aimedAt :: Memory -> Request.Request -> Maybe (ObjectId.ObjectId, R.Reply)
aimedAt remembered asked = do
  let offer = Question.offer (Request.question asked)
  oid <- Protocol.field "source" offer >>= Offer.objectOf
  target <- Map.lookup oid (aims remembered)
  offered <- Protocol.field "options" offer >>= Protocol.arrayOf
  reply <- Foldable.find ((== target) . Ask.idOf) offered
  pure (oid, reply)

-- | How a seat that asked to pass goes on passing; Nothing once it is where it
-- asked to be, or something new is on the stack.
passOn :: Request.Request -> Passing -> Maybe Passing
passOn asked waiting = do
  shown <- Request.view asked
  let stack = Set.fromList (fmap ObjectView.object (PlayerView.stack shown))
      turn = PlayerView.turn shown
      phase = PlayerView.phase shown
  case until' waiting of
    Ask.MkStack was
      | not (Set.null stack) && Set.isSubsetOf stack was -> Just waiting
      | otherwise -> Nothing
    Ask.MkStep pid name -> do
      target <- View.phaseNamed name
      let theirs = PlayerView.active shown == pid
          -- Their turn counts once the step is still to come in it.
          coming = theirs && (turn /= fst (since waiting) || snd (since waiting) < target)
          there = if coming then phase >= target else arrived waiting
      if there || not (Set.null stack) then Nothing else Just waiting {arrived = arrived waiting || coming}

-- | What the seat's response said beyond its answer, remembered.
remember :: Pending -> Ask.Extra -> Memory -> Memory
remember pending extra remembered =
  let asked = request pending
      seat = Question.seat (Request.question asked)
   in case extra of
        Ask.MkPlain -> remembered
        Ask.MkAims declared -> remembered {aims = declared}
        Ask.MkPayingOn -> remembered {tapped = Just asked}
        Ask.MkPassing until'' -> case Request.view asked of
          Just shown -> remembered {passing = Map.insert seat (MkPassing {until' = until'', since = (PlayerView.turn shown, PlayerView.phase shown), arrived = False}) (passing remembered)}
          Nothing -> remembered

-- The host's side -------------------------------------------------------------

-- | A player's response: a PromptOutput to the prompt of this id. A refused one
-- leaves the match as it was.
respond :: (Monad m) => PlayerId.PlayerId -> Natural.Natural -> Value.Value -> Match m -> m (Either Wire.Problem (Match m))
respond pid answered action match = case position match of
  MkAsking pending asked k ->
    let read' = do
          if answered == promptId match then Right () else Left (Wire.MkProblem Wire.MkStalePrompt (Text.pack "that prompt is not the open one"))
          if pid == Question.seat (Request.question (request pending)) then Right () else Left (Wire.MkProblem Wire.MkWrongPlayer (Text.pack "another player must answer this prompt"))
          kind <- Wire.tag (Ask.input asked)
          Wire.typed (Text.unpack kind) action
          Wire.at "output" Right action >>= Ask.respond asked
     in case read' of
          Left problem -> pure (Left problem)
          Right (Ask.MkNext next) -> pure (Right (reached match (MkAsking pending next k)))
          Right (Ask.MkAnswer extra reply) -> fmap Right (advance match {memory = remember pending extra (memory match)} (k reply))
  _ -> pure (Left (Wire.MkProblem Wire.MkStalePrompt (Text.pack "the game is over")))

-- | A player's DirectiveInput.
--
-- Recording and repeating actions, and restoring a checkpoint, are not
-- implemented (#10207).
direct :: PlayerId.PlayerId -> Value.Value -> Match m -> Either Wire.Problem (Match m)
direct pid directive match = Wire.typed "concede" directive *> concede pid match

-- | CR 104.3a: a player leaves the game at once, whoever is being asked, which
-- decides a game of two (CR 104.2a).
--
-- Conceding is not implemented in a game of three or more, nor in a subgame
-- (#10207).
concede :: PlayerId.PlayerId -> Match m -> Either Wire.Problem (Match m)
concede pid match = case position match of
  MkAsking pending _ _
    | Request.depth (request pending) == 0,
      [_, _] <- NonEmpty.toList (decks (setup match)),
      Foldable.elem pid (fmap fst (decks (setup match))) ->
        Right (reached match (MkOver (snd (Engine.runGamePure Replay.defaultAnswer (game pending) (Engine.Departure.leaveGame Departure.Conceded pid)))))
    | otherwise -> Wire.invalid "that player can't concede here"
  _ -> Wire.invalid "the game is over"

-- | The seat being asked, if one is.
deciding :: Match m -> Maybe PlayerId.PlayerId
deciding match = case position match of
  MkAsking pending _ _ -> Just (Question.seat (Request.question (request pending)))
  _ -> Nothing

-- | A player's GameViewDto, or with no player a spectator's.
gameView :: Maybe PlayerId.PlayerId -> Match m -> Value.Value
gameView viewer match =
  let s = setup match
   in View.gameView (gameId s) (deciding match) (View.boardFor (table s) viewer (gameOf match))

-- | The AgentPrompt open for a player: theirs to answer, or that the game is
-- over.
promptFor :: PlayerId.PlayerId -> Match m -> Maybe Value.Value
promptFor pid match =
  let prompt card input =
        Wire.fields
          [ ("promptId", Just (Wire.natural (promptId match))),
            ("decidingPlayerId", Just (Value.text (Wire.player pid))),
            ("sourceCard", card),
            ("input", Just input)
          ]
   in case position match of
        MkAsking pending asked _
          | deciding match == Just pid ->
              let context = contextOf (setup match) pending
                  source = Protocol.field "source" (Ask.offerOf context) >>= Offer.objectOf
               in Just (prompt (source >>= Ask.cardOf context) (Ask.input asked))
          | otherwise -> Nothing
        MkOver _ -> Just (prompt Nothing (Ask.prompting "gameOver" []))
        MkStopped _ _ -> Nothing

-- | Why play stopped short of an end, if it did.
stopped :: Match m -> Maybe Text.Text
stopped match = case position match of
  MkStopped why _ -> Just why
  _ -> Nothing
