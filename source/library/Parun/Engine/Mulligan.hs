{-# LANGUAGE Safe #-}

module Parun.Engine.Mulligan where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Library as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Restart as Restart
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.HandAction as HandAction
import qualified Parun.Types.HandActionIndex as HandActionIndex
import qualified Parun.Types.HandActionPerformer as HandActionPerformer
import qualified Parun.Types.HandWindowCap as HandWindowCap
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.MulliganDecision as MulliganDecision
import qualified Parun.Types.MulliganDeclared as MulliganDeclared
import qualified Parun.Types.MulliganOffer as MulliganOffer
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.RevealWindow as RevealWindow
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.StartingHandSize as StartingHandSize
import qualified Parun.Types.Zone as Zone

-- CR 103.5. Deliberately NOT shared with CR 402.2's maximum hand size
-- (PlayerEffect.defaultMaximumHandSize), a different seven the rules keep apart.
openingHand :: Numeric.Natural.Natural
openingHand = 7

-- CR 103.5's seven, or what a face-up card in their command zone states instead
-- under its own condition (CR 315.5a), as modified by CR 313.6's hand modifier
-- (CR 902.5). A mulligan draws the same number (CR 902.5a).
--
-- Unprinted: two cards stating different sizes, of which the first is read.
startingHandSize :: PlayerId.PlayerId -> GameState.GameState -> Numeric.Natural.Natural
startingHandSize pid gs =
  let stated = do
        oid <- Game.zoneMembers Zone.Command pid gs
        size <- Maybe.maybeToList (Game.faceOf oid gs >>= Face.startingHandSize)
        Monad.guard (Foldable.all (holdsFor pid oid gs) (StartingHandSize.condition size))
        pure (StartingHandSize.size size)
   in Vanguard.handSize (Maybe.fromMaybe openingHand (Maybe.listToMaybe stated)) pid gs

-- CR 103.5. Assumes each player's library is already built and shuffled.
-- `owners` is in turn order from the starting player, regrouped by team under
-- the shared team turns option (CR 805.3a, 805.3b).
--
-- The cards already in a hand here began the game there (Rift; deckActions). Each
-- is one card fewer drawn, now and at every mulligan, which shuffles back every
-- other card (its rulings of 2019-11-12).
--
-- CR 805.3a's mulligan declarations within the starting team come in seat
-- order: teammates consult and all mulligans happen together, so the order
-- changes no player's options.
openingHands :: HandActionPerformer.HandActionPerformer -> [PlayerId.PlayerId] -> Game.Type.Game ()
openingHands perform seated = do
  owners <- State.gets (byTurn seated)
  begun <- State.gets (\gs -> Map.fromList (fmap (\pid -> (pid, Set.fromList (Game.zoneMembers Zone.Hand pid gs))) owners))
  -- CR 103.5. A short library sets drewFromEmpty here, and the flag survives the
  -- loop -- CR 728.3 / 730.3.
  Foldable.for_
    owners
    ( \pid -> Restart.forPlayer pid () $ do
        n <- State.gets (cardsDrawn begun pid)
        Monad.replicateM_ (Natural.toIntSaturating n) (drawOpeningCard pid)
    )
  -- A player can leave at any question from here on (CR 104.3a).
  Restart.from (additionalHands owners)
  mulliganRounds perform begun Map.empty owners
  -- CR 103.6: the opening-hand window, after the WHOLE CR 103.5 process.
  openingHandActions perform owners

-- CR 103.5: how many cards this player draws for an opening hand, those in
-- `begun` making up the rest of it.
cardsDrawn :: Map.Map PlayerId.PlayerId (Set.Set ObjectId.ObjectId) -> PlayerId.PlayerId -> GameState.GameState -> Numeric.Natural.Natural
cardsDrawn begun pid gs = Natural.minusSaturating (startingHandSize pid gs) (Natural.length (Map.findWithDefault Set.empty pid begun))

-- CR 805.3a / 805.3b: these seats, in turn order, regrouped by team under the
-- shared team turns option.
byTurn :: [PlayerId.PlayerId] -> GameState.GameState -> [PlayerId.PlayerId]
byTurn seated gs = List.sortOn (\pid -> List.findIndex (Turn.sharesTurn gs pid) seated) seated

-- CR 315.5a: one additional hand per card in their command zone printing one --
-- cumulative, by Backup Plan's 2014-05-29 ruling.
--
-- CR 315.6: a conspiracy's controller is its owner, so the owner-indexed
-- command zone is the controller's. The face the card shows (Game.faceOf), so a
-- face-down conspiracy grants nothing (CR 315.5, 315.5b).
additionalHandSizes :: PlayerId.PlayerId -> GameState.GameState -> [Numeric.Natural.Natural]
additionalHandSizes pid gs = Maybe.mapMaybe (\oid -> Game.faceOf oid gs >>= Face.additionalHand) (Game.zoneMembers Zone.Command pid gs)

-- CR 315.5a, before any mulligan (CR 103.5). The printed size and not
-- startingHandSize: the card states its own number (data/scenarios/conspiracy's
-- "CR 315.5a the additional hand is seven cards whatever the starting hand
-- size"). The hand zone does not record which draw a card came from, so the
-- hands are kept apart here.
--
-- The library is shuffled even where the hands shuffled in were empty (CR
-- 701.24c). A draw from a short library sets drewFromEmpty (CR 704.5b, Backup
-- Plan's 2014-05-29 ruling; data/scenarios/conspiracy's "CR 704.5b a library too
-- short").
additionalHands :: [PlayerId.PlayerId] -> Game.Type.Game ()
additionalHands owners = do
  playing <- State.gets (\gs -> filter (\pid -> Foldable.elem pid (Game.stillPlaying gs)) owners)
  drawn <- Traversable.for playing $ \pid -> do
    first <- State.gets (Game.zoneMembers Zone.Hand pid)
    sizes <- State.gets (additionalHandSizes pid)
    extras <- Traversable.for sizes (drawHand pid)
    pure (pid, first :| extras)
  Foldable.for_ drawn $ \(pid, hands) ->
    Monad.unless (Foldable.null (NonEmpty.tail hands)) . Restart.forPlayer pid () $ do
      decider <- State.gets (Decide.deciderFor pid)
      answer <- Game.choose (Prompt.KeepHand decider pid hands)
      -- An index naming no hand keeps the last, so exactly one is always kept.
      let (before, after) = List.genericSplitAt (min answer (Natural.length (NonEmpty.tail hands))) (NonEmpty.toList hands)
      Foldable.for_ (Foldable.concat (before <> drop 1 after)) (\oid -> Event.changeZone Settle.none oid Zone.Library)
      Event.shuffleLibrary pid

-- CR 103.5.
drawOpeningCard :: PlayerId.PlayerId -> Game.Type.Game ()
drawOpeningCard pid = Monad.void (Event.drawCardSpentReturning DrawKind.OpeningHand Settle.none Set.empty pid)

drawHand :: PlayerId.PlayerId -> Numeric.Natural.Natural -> Game.Type.Game [ObjectId.ObjectId]
drawHand pid size = do
  before <- State.gets (Game.zoneMembers Zone.Hand pid)
  Monad.replicateM_ (Natural.toIntSaturating size) (drawOpeningCard pid)
  State.gets (filter (\x -> Foldable.notElem x before) . Game.zoneMembers Zone.Hand pid)

-- CR 103.5b / CR 103.6: every action the cards in this player's hand, or in
-- their library before its shuffle (deckActions), grant from the window `field`
-- names, keyed by the granting card AND which of that card's actions it is, in
-- printed order.
--
-- Read straight off the face (Game.faceOf) and never through the projection:
-- these abilities function in that zone (CR 113.6).
--
-- Unprinted: an effect taking abilities away from cards in a hand, which this
-- printed read would miss. Parun.CardSpec's "CR 113.6 no card writes an ability
-- removal reaching a hand" keeps it out of card data.
actionsFor :: Zone.Zone -> (Face.Face Card.Card -> [HandAction.HandAction Card.Card]) -> PlayerId.PlayerId -> GameState.GameState -> [((ObjectId.ObjectId, HandActionIndex.HandActionIndex), HandAction.HandAction Card.Card)]
actionsFor zone field pid gs =
  let withActions oid = case Game.faceOf oid gs of
        Nothing -> []
        Just face -> zipWith (\i action -> ((oid, HandActionIndex.MkHandActionIndex i), action)) [0 ..] (field face)
   in Foldable.concatMap withActions (Game.zoneMembers zone pid gs)

-- CR 103.6: does this action's own clause allow the player to take it? Evaluated
-- against the CARD WHERE IT IS, with the acting player as CR 109.5's "you", its
-- OWNER clause, since a card in a hand or library has no controller.
allows :: PlayerId.PlayerId -> ObjectId.ObjectId -> HandAction.HandAction Card.Card -> GameState.GameState -> Bool
allows pid oid action gs = case HandAction.condition action of
  Nothing -> True
  Just condition -> holdsFor pid oid gs condition

-- A condition a card outside the battlefield states before the first turn, its
-- owner CR 109.5's "you".
holdsFor :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Condition.Type.Condition -> Bool
holdsFor pid oid gs = Condition.holds (Projection.fullView gs) (Projection.sourceContext gs (Just pid) oid) gs oid

-- CR 103.6b: does taking this action reveal the granting card itself?
--
-- Casing on Effect here is a classification, not a breach of design.md section
-- 1: every arm answers the one question in the type, and none acts on which
-- effect it is.
revealsItself :: HandAction.HandAction Card.Card -> Bool
revealsItself =
  let isSelfReveal effect = case effect of
        Effect.Reveal reveal -> Reveal.ref reveal == ObjectRef.InSlot Binding.triggerSource
        _ -> False
   in Foldable.any isSelfReveal . HandAction.effects

-- The shared CR 103.5b / CR 103.6 loop, deckActions' too: offer this player
-- every action their cards in `zone` grant through `field`, on the `question`
-- channel, until they decline or none is left.
--
-- TERMINATION IS THE PLAYER'S in the CR 103.5b window, whose `cap` is
-- Repeatable: an action that leaves its card in hand is offered again
-- (docs/decisions/whether-a-mulligan-time-action-can-be-repeated-before-declaring.md;
-- data/scenarios/mulligan/an-action-that-leaves-its-card-in-hand-is-offered-again.json).
--
-- The CR 103.6 window terminates either way: its cap takes a revealed card's
-- reveals out of the offers (CR 103.6b; see Parun.Types.HandWindowCap), and CR
-- 103.6a's action takes the card out of the hand. CardSpec's "CR 103.6 every
-- opening-hand action reveals its card or puts it onto the battlefield" holds
-- the card data to those two. deckActions' ends as each action takes its card out
-- of the library (EffectLintSpec's "only a vanguard, a conspiracy or a commander
-- acts as the game begins without leaving the deck").
handWindow ::
  Zone.Zone ->
  HandWindowCap.HandWindowCap ->
  (Face.Face Card.Card -> [HandAction.HandAction Card.Card]) ->
  (Decider.Decider -> PlayerId.PlayerId -> [(ObjectId.ObjectId, HandActionIndex.HandActionIndex)] -> Prompt.Prompt (Maybe (ObjectId.ObjectId, HandActionIndex.HandActionIndex))) ->
  HandActionPerformer.HandActionPerformer ->
  PlayerId.PlayerId ->
  Game.Type.Game ()
handWindow zone cap = handWindowExcept zone cap Set.empty

-- handWindow's body, carrying the cards this window has already revealed. A set
-- of cards and not of (card, action) keys: CR 103.6b caps the CARD.
handWindowExcept ::
  Zone.Zone ->
  HandWindowCap.HandWindowCap ->
  Set.Set ObjectId.ObjectId ->
  (Face.Face Card.Card -> [HandAction.HandAction Card.Card]) ->
  (Decider.Decider -> PlayerId.PlayerId -> [(ObjectId.ObjectId, HandActionIndex.HandActionIndex)] -> Prompt.Prompt (Maybe (ObjectId.ObjectId, HandActionIndex.HandActionIndex))) ->
  HandActionPerformer.HandActionPerformer ->
  PlayerId.PlayerId ->
  Game.Type.Game ()
handWindowExcept zone cap revealed field question perform pid =
  Restart.from $
    let uncapped oid action = case cap of
          HandWindowCap.Repeatable -> True
          HandWindowCap.RevealOncePerCard -> not (revealsItself action && Set.member oid revealed)
     in do
          -- Filtered before the offer, not after the answer: an action the rule no
          -- longer allows is not a choice the player is asked to make. Re-read on every
          -- pass of the loop, so an action taken earlier in this window that changed
          -- the board is seen by the next read.
          candidates <- State.gets (\gs -> filter (\((oid, _), action) -> uncapped oid action && allows pid oid action gs) (actionsFor zone field pid gs))
          case candidates of
            [] -> pure ()
            _ -> do
              decider <- State.gets (Decide.deciderFor pid)
              answer <- Game.choose (question decider pid (fmap fst candidates))
              case answer of
                Nothing -> pure ()
                -- The card AND the index: a card granting two actions leaves the card
                -- alone ambiguous.
                Just key -> case lookup key candidates of
                  -- A key that was not offered.
                  Nothing -> pure ()
                  Just action -> do
                    perform (fst key) pid (HandAction.effects action)
                    -- CR 103.6b: the CR 103.6 window's reveal lasts; CR 103.5b's does
                    -- not (MulliganSpec's "CR 103.6b a card revealed from the opening
                    -- hand stays revealed until the first turn begins").
                    Monad.when (cap == HandWindowCap.RevealOncePerCard && revealsItself action) (Event.stampReveal RevealWindow.UntilFirstTurn (fst key))
                    let revealed2 = if revealsItself action then Set.insert (fst key) revealed else revealed
                    handWindowExcept zone cap revealed2 field question perform pid

-- CR 103.6, in the order `owners` arrives in.
--
-- CR 103.6c / 805.3b: under the shared team turns option the starting team's
-- players act in the order that team likes (Event.inActiveTeamOrder; CR 101.4e
-- makes the starting player the active one), asked while any teammate left has
-- an action to take (TeamSpec's "CR 805.3b the starting team names which
-- teammate takes opening-hand actions first").
openingHandActions :: HandActionPerformer.HandActionPerformer -> [PlayerId.PlayerId] -> Game.Type.Game ()
openingHandActions perform owners =
  Restart.from $
    Event.inActiveTeamOrder
      (\gs -> Foldable.any (\pid -> Foldable.any (\((oid, _), action) -> allows pid oid action gs) (actionsFor Zone.Hand Face.openingHandActions pid gs)))
      owners
      (\pid () -> handWindow Zone.Hand HandWindowCap.RevealOncePerCard Face.openingHandActions Prompt.OpeningHandAction perform pid)
      ()

-- CR 103.3: before the shuffle, each player may begin the game with a card of
-- their deck where its Face.gameStartActions put it (Buried Ogre, whose ruling
-- of 2019-11-12 puts the choice here; the sideboard is set aside, CR 103.2a).
-- The players choose in openingHandActions' order (CR 101.4, 101.4e, 805.6).
--
-- Each card on offer is looked at (CR 701.20e), so its player sees what is asked
-- and the shuffle forgets which one was left (CR 701.24a). Parun.SetupSpec's
-- "CR 701.24a a Buried Ogre left in the deck" proves it.
deckActions :: HandActionPerformer.HandActionPerformer -> [PlayerId.PlayerId] -> Game.Type.Game ()
deckActions perform seated = Restart.from $ do
  owners <- State.gets (byTurn seated)
  let onOffer pid gs = filter (\((oid, _), action) -> allows pid oid action gs) (actionsFor Zone.Library Face.gameStartActions pid gs)
  Event.inActiveTeamOrder
    (\gs -> Foldable.any (\pid -> not (Foldable.null (onOffer pid gs))))
    owners
    ( \pid () -> do
        offered <- State.gets (onOffer pid)
        Foldable.for_ (ListUtils.nubOrd (fmap (fst . fst) offered)) (Event.look pid)
        handWindow Zone.Library HandWindowCap.Repeatable Face.gameStartActions Prompt.DeckAction perform pid
    )
    ()

-- CR 103.5. `deciding` is the players who have NOT yet kept: keeping is terminal.
mulliganRounds :: HandActionPerformer.HandActionPerformer -> Map.Map PlayerId.PlayerId (Set.Set ObjectId.ObjectId) -> Map.Map PlayerId.PlayerId Numeric.Natural.Natural -> [PlayerId.PlayerId] -> Game.Type.Game ()
mulliganRounds perform begun counts deciding = do
  -- CR 103.5: `deciding` keeps the turn order of the original `owners`. A player
  -- whose hand is already zero cannot mulligan and is treated as Keep without
  -- being asked.
  decisions <- Traversable.for deciding $ \pid -> Restart.forPlayer pid (pid, MulliganDecision.Keep) $ do
    -- CR 103.5b: the window comes FIRST. Reading the hand size after it is
    -- load-bearing: an action that empties the hand makes this a forced keep.
    handWindow Zone.Hand HandWindowCap.Repeatable Face.mulliganActions Prompt.MulliganAction perform pid
    handSize <- State.gets (Foldable.length . Game.zoneMembers Zone.Hand pid)
    if handSize <= 0
      then pure (pid, MulliganDecision.Keep)
      else do
        decider <- State.gets (Decide.deciderFor pid)
        offer <- State.gets (offerFor counts pid)
        decision <- Game.choose (Prompt.DeclareMulligan decider pid offer)
        -- CR 103.5: a declaration is public, so it is logged as it is made; a
        -- forced keep above is no declaration (MulliganSpec's "CR 103.5 each
        -- declaration is logged, with the cards a mulligan bottoms").
        State.modify' (Event.recordEvent (GameEvent.MulliganDeclared (declared pid decision offer)))
        pure (pid, decision)
  let mulliganers = fmap fst (filter (\(_, d) -> d == MulliganDecision.Mulligan) decisions)
  case mulliganers of
    [] -> pure ()
    _ -> do
      -- CR 103.5 takes every mulligan simultaneously. parun is sequential;
      -- because a hand is hidden information, applying them in turn order is
      -- observably equivalent.
      counts2 <- Foldable.foldlM (takeMulligan begun) counts mulliganers
      mulliganRounds perform begun counts2 mulliganers

-- CR 103.5: the bottomed count is what the offer promised, the number
-- takeMulligan bottoms.
declared :: PlayerId.PlayerId -> MulliganDecision.MulliganDecision -> MulliganOffer.MulliganOffer -> MulliganDeclared.MulliganDeclared
declared pid decision offer =
  MulliganDeclared.MkMulliganDeclared
    { MulliganDeclared.player = pid,
      MulliganDeclared.decision = decision,
      MulliganDeclared.bottomCount = case decision of
        MulliganDecision.Keep -> 0
        MulliganDecision.Mulligan -> MulliganOffer.bottomCount offer
    }

-- CR 103.5c / CR 800.6.
--
-- A multiplayer game BEGINS with more than two players (CR 800.1), so this
-- counts GameState.seating: a game that drops to two players keeps its free
-- mulligan.
--
-- CR 903.12g and CR 103.5c make one disjunction and not a sum: a five-seat
-- Brawl game gets one free mulligan and not two.
freeMulligans :: GameState.GameState -> Numeric.Natural.Natural
freeMulligans gs =
  if Foldable.length (GameState.seating gs) > 2 || GameSettings.brawl (MatchScope.settings (GameState.match gs))
    then 1
    else 0

-- CR 103.5 / 103.5c. THE one place that turns a raw count into a cost: the
-- declaration prompt reports it and takeMulligan bottoms by it, so the two
-- cannot drift.
offerFor :: Map.Map PlayerId.PlayerId Numeric.Natural.Natural -> PlayerId.PlayerId -> GameState.GameState -> MulliganOffer.MulliganOffer
offerFor counts pid gs =
  let taken = Map.findWithDefault 0 pid counts
      free = freeMulligans gs
      count = taken + 1
   in MulliganOffer.MkMulliganOffer
        { MulliganOffer.taken = taken,
          -- CR 103.5c. Natural subtraction is partial below zero, so the
          -- comparison is explicit.
          MulliganOffer.bottomCount = if count > free then count - free else 0
        }

-- CR 103.5. The RAW count is what goes back into the map, since it is what CR
-- 103.5c subtracts FROM.
takeMulligan :: Map.Map PlayerId.PlayerId (Set.Set ObjectId.ObjectId) -> Map.Map PlayerId.PlayerId Numeric.Natural.Natural -> PlayerId.PlayerId -> Game.Type.Game (Map.Map PlayerId.PlayerId Numeric.Natural.Natural)
takeMulligan begun counts pid = Restart.forPlayer pid counts $ do
  handIds <- State.gets (Game.zoneMembers Zone.Hand pid)
  Foldable.for_ (filter (\oid -> Set.notMember oid (Map.findWithDefault Set.empty pid begun)) handIds) (\oid -> Event.changeZone Settle.none oid Zone.Library)
  Event.shuffleLibrary pid
  handSize <- State.gets (cardsDrawn begun pid)
  Monad.replicateM_ (Natural.toIntSaturating handSize) (drawOpeningCard pid)
  -- The SAME offer the declaration prompt reported -- offerFor is a pure
  -- function of `counts`, `pid` and the seat roster, none of which the redraw
  -- touches -- so this bottoms exactly what the player was promised.
  offer <- State.gets (offerFor counts pid)
  let count = MulliganOffer.taken offer + 1
      counted = MulliganOffer.bottomCount offer
  newHand <- State.gets (Game.zoneMembers Zone.Hand pid)
  let n = min counted (Natural.length newHand)
  bottomChosen <-
    if n > 0 && Foldable.length newHand >= 2
      then do
        decider <- State.gets (Decide.deciderFor pid)
        answer <- Game.choose (Prompt.Bottom decider pid newHand n)
        -- CR 103.5: filtered, not trusted; a short answer is topped up from the
        -- front of the hand. nub, not just filter: an answer naming one card twice
        -- would leave the hand one card too big, the second changeZone being a
        -- no-op.
        let kept = List.genericTake n (ListUtils.nubOrd (filter (\oid -> Foldable.elem oid newHand) answer))
            topUp = List.genericTake (n - Natural.length kept) (filter (\oid -> Foldable.notElem oid kept) newHand)
        pure (kept <> topUp)
      else -- CR 103.5: with nothing to bottom (a free mulligan, CR 103.5c) or a
      -- hand of 0 or 1, there is exactly one possible outcome; where the rules
      -- leave nothing to ask, don't prompt -- bottom whatever `n` names.
        pure (List.genericTake n newHand)
  Foldable.for_ bottomChosen (\oid -> Event.changeZone Settle.none oid Zone.Library)
  pure (Map.insert pid count counts)
