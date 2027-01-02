{-# LANGUAGE Safe #-}

-- Cards outside the game (CR 400.11) and the roads that bring one in.
module Parun.Engine.Event.Outside where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Ante as Ante
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Conspiracy as Conspiracy
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Carry as Carry
import qualified Parun.Engine.Event.Copy as Copy
import qualified Parun.Engine.Event.Leave as Leave
import qualified Parun.Engine.Event.Library as Library
import qualified Parun.Engine.Event.Mint as Mint
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Event.Reveal as Reveal
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.ActiveCopyCast as ActiveCopyCast
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.DifferingValue as DifferingValue
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameExit as GameExit
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.OutsideDestination as OutsideDestination
import qualified Parun.Types.OutsideObject as OutsideObject
import qualified Parun.Types.OutsidePick as OutsidePick
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.Zone as Zone

-- CR 400.11: outside the game is NOT a zone, so no object exists until something
-- takes a card out of the pool, Parun.Types.Player's outsideTheGame.
--
-- CR 309.2's dungeon cards are deliberately NOT in this pool: CR 309.2d forbids
-- anything but venturing from bringing one in (Parun.Engine.Dungeon).

-- CR 400.11c: which of a player's cards outside the game an effect's Filter
-- admits, in interning order: CR 103.2a's sideboard pool and, in a subgame, CR
-- 730.4's main-game objects.
--
-- The Filter is evaluated against the PRINTED FACE (Projection.viewOfCard), CR
-- 604.3's characteristic-defining abilities included: no object exists to
-- project, and CR 730.1b gives a main-game effect no meaning inside the subgame.
--
-- The Context carries no slot bindings: CR 400.11c keeps a spell or ability from
-- affecting a card outside the game, so no slot can name one
-- (Parun.FilterPositionLintSpec's "CR 400.11c no card asks IsBound in a wish's
-- filter"; Parun.OutsideTheGameSpec's "CR 400.11c a wish's filter cannot see
-- what the resolution bound").
--
-- A FACE-DOWN main-game object is offered as CR 708.2a's 2/2 with no name, face
-- down being a status (CR 110.5):
-- docs/decisions/how-a-subgames-wish-sees-a-face-down-main-game-object.md.
-- That leaks nothing CR 708.5 protects: every entry scanned is one the acting
-- player OWNS (CR 108.3b).
--
-- Barred whatever the filter admits: a conspiracy (CR 315.3), an ante card when
-- the game is not played for ante (CR 407.3), face down or not, and a
-- nontraditional card (CR 108.5), a dungeon by CR 309.2d.
-- (Parun.OutsideTheGameSpec's Ring of Ma'rûf pair, Burning Wish pair and Death
-- Wish case)
--
-- None while the player may not see them (`seesOutside`). Every offer of a card
-- outside the game reads this or `admissible`.
eligible :: Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [OutsideCard.OutsideCard]
eligible predicate source pid gs = if seesOutside pid gs then admissible predicate source pid gs else []

-- CR 724.4: not while another player decides for this one, who may not see
-- cards outside the game nor have the player choose any (the ruling on
-- Mindslaver, 2024-04-12).
-- docs/decisions/what-a-controlled-player-may-take-from-outside-the-game.md
-- (the scenarios named cr-724-4-mindslaver-s-controller-*)
seesOutside :: PlayerId.PlayerId -> GameState.GameState -> Bool
seesOutside pid gs = Decide.deciderFor pid gs == Decider.MkDecider pid

-- Does the filter admit this view of a card outside the game?
--
-- CR 608.2h: the source's power is as it is now, or as it last existed, for a
-- wish that compares against it.
matchesPrinted :: Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Filter.View -> Bool
matchesPrinted predicate source pid gs =
  let context = Projection.sourceContext gs (Just pid) source
   in \view -> Filter.matches context view predicate

-- `eligible`, whoever is to see the cards. None in a Commander game (CR 903.11),
-- but for an effect that says it reaches into one (`payloadOffer`, `offerOwned`).
admissible :: Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [OutsideCard.OutsideCard]
admissible predicate source pid gs = if Commander.isCommanderGame gs then [] else bringable predicate source pid gs

-- `admissible` in any game.
bringable :: Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [OutsideCard.OutsideCard]
bringable predicate source pid gs = ownedOutside (not . barredCard gs) predicate source pid gs

-- A card no effect brings into the game: a conspiracy (CR 315.3), a
-- nontraditional card (CR 108.5), or an ante card (CR 407.3).
barredCard :: GameState.GameState -> Card.Type.Card -> Bool
barredCard gs card =
  let face = Game.resolveFaceFor Nothing card
   in Conspiracy.isConspiracyFace face || Game.isNontraditional card || Ante.barred (MatchScope.settings (GameState.match gs)) face

-- CR 400.11: the cards `pid` owns outside the game whose card passes `allowed`
-- and which the filter admits.
ownedOutside :: (Card.Type.Card -> Bool) -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [OutsideCard.OutsideCard]
ownedOutside allowed predicate source pid gs =
  let pool = maybe Map.empty Player.outsideTheGame (Map.lookup pid (GameState.players gs))
      matches = matchesPrinted predicate source pid gs
      admits printingId = case Game.printingOf printingId gs of
        Nothing -> False
        Just printing -> allowed (Printing.card printing) && matches (Projection.viewOfPrinting printing)
      -- The face-down substitution Parun.Engine.Game.faceOfObject performs for
      -- an object in this game. Hidden (CR 712.14), it answers as one-faced, and
      -- as having no printing.
      admitsOutside entry = case OutsideObject.facing entry of
        Facing.FaceDown state -> Foldable.all allowed (Game.cardOfPrinting (OutsideObject.printing entry) gs) && matches (Projection.viewOfCard (Card.faceDownFace (FaceDownState.listed state)))
        Facing.FaceUp -> admits (OutsideObject.printing entry)
      fromPool = fmap (\(printingId, _) -> OutsideCard.InPool printingId) (filter (\(printingId, n) -> n > 0 && admits printingId) (Map.toAscList pool))
      -- CR 108.3b: the acting player's OWN cards, which the owner guard
      -- scopes to.
      fromOuter =
        fmap
          (\(oid, _) -> OutsideCard.InAnotherGame oid)
          ( filter
              (\(_, entry) -> OutsideObject.owner entry == pid && admitsOutside entry)
              (Map.toAscList (GameState.outsideObjects gs))
          )
   in fromPool <> fromOuter

-- CR 903.11a: may this player bring this card into a Commander game from
-- outside it? Its colour identity is held to CR 903.4 and 702.124c, and the
-- starting deck counts the commander (CR 702.139b).
--
-- The candidate's names are PRINTED, `eligible`'s reason; an owned card's are
-- projected. Only an object in a zone counts, which leaves
-- GameState.outsideCopies out. With no commander the identity is empty (CR
-- 903.4f).
commanderAdmits :: PlayerId.PlayerId -> OutsideCard.OutsideCard -> GameState.GameState -> Bool
commanderAdmits pid card gs
  | not (Commander.isCommanderGame gs) = True
  | otherwise =
      let printedNames printingId = maybe Set.empty (Game.namesFor Nothing) (Game.cardOfPrinting printingId gs)
          printingIds = case card of
            OutsideCard.InPool printingId -> [printingId]
            OutsideCard.InAnotherGame outerId -> fmap OutsideObject.printing (Maybe.maybeToList (Map.lookup outerId (GameState.outsideObjects gs)))
          candidate = foldMap printedNames printingIds
          candidateIdentity = foldMap (maybe Set.empty Commander.colorIdentity . (\x -> Game.printingOf x gs)) printingIds
          commanderIdentity = Foldable.fold (Commander.commanderColorIdentity pid gs)
          deck = maybe Map.empty Player.startingDeck (Map.lookup pid (GameState.players gs))
          inDeck = foldMap printedNames (Map.keys (Map.filter (> 0) deck))
          ownedCard oid obj = Object.owner obj == pid && Game.isCardObject oid gs && Maybe.isJust (Game.zoneOf oid gs)
          owned = foldMap (\x -> Projection.namesOf x gs) (Map.keys (Map.filterWithKey ownedCard (GameState.objects gs)))
       in Set.disjoint candidate (inDeck <> owned) && Set.isSubsetOf candidateIdentity commanderIdentity

-- CR 400.11c: put cards this player owns from outside the game matching the
-- Filter where the payload's destination says, showing each (CR 701.20a) where
-- its reveal says so. The cards are MINTED: their arrival is not a zone change.
-- The pool is SPENT (CR 400.11b), counted in copies.
--
-- CHOSEN, not targeted (CR 115.10a), and FILTERED, NOT TRUSTED
-- (`settleOutside`). Every card is chosen before any moves, so the cards arrive
-- together.
--
-- Not asked where the answer is forced: a count that takes every copy on offer,
-- offers of one printing alone, whose copies are indistinguishable, or, under
-- differentIn (CR 201.2b), a count that takes every offered card once. An "up
-- to" is always asked. Under differentIn the count is as many as the offered
-- cards can make together (CR 609.3), and under sharing as many as hold one value
-- in common. An answer is kept card by card while the cards on offer can still
-- complete it (`outsideReach`).
--
-- AT RANDOM nobody chooses, and nobody but the player sees the cards unless they
-- are revealed.
--
-- With no eligible card the library a destination shuffles is shuffled all the
-- same (CR 701.24d). The reveal is logged as the card ARRIVES, which nothing can
-- tell from before the move.
--
-- Under `sample` the offer is what `lookAtSample` showed the player, and a card
-- exiled face down is one they looked at, so they may go on looking (CR 406.3).
-- Answers the objects brought in.
bringInto :: FromOutsideTheGame.FromOutsideTheGame Keyword.Type.Keyword -> ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game [ObjectId.ObjectId]
bringInto payload source pid = do
  offer <- case FromOutsideTheGame.sample payload of
    Nothing -> State.gets (payloadOffer payload source pid)
    Just size -> lookAtSample (FromOutsideTheGame.filter payload) source pid size
  gs0 <- State.get
  let arrival = FromOutsideTheGame.destination payload
      axes = FromOutsideTheGame.differentIn payload
      (available, most) = availableAmong payload offer gs0
      atMost = min (FromOutsideTheGame.count payload) most
      atLeast = if FromOutsideTheGame.upTo payload then 0 else atMost
      kept cards = if maybe False (>= atLeast) (outsideReach payload available gs0 cards) then cards else []
      forced
        | atMost == 0 = True
        | Set.null axes = atMost == Foldable.sum (Map.elems available) || Map.size available == 1
        | otherwise = atMost == List.genericLength (Map.keys available)
  chosen <- case NonEmpty.nonEmpty (Map.toList available) of
    Nothing -> pure []
    Just candidates
      | FromOutsideTheGame.selection payload == CardSelection.AtRandom ->
          drawOutsideMany atMost (Foldable.concatMap (\(card, n) -> List.genericReplicate n card) candidates)
      | atLeast == atMost && forced ->
          pure (settleOutside kept available atLeast atMost [])
      | otherwise -> do
          answer <- Game.choose (Prompt.ChooseFromOutsideTheGame (Decide.deciderFor pid gs0) pid candidates atLeast atMost)
          pure (settleOutside kept available atLeast atMost answer)
  picked <- maybe (pure chosen) (pickOutside source pid chosen) (FromOutsideTheGame.pick payload)
  Monad.when (FromOutsideTheGame.reveal payload) (revealOutside pid (chosen List.\\ picked))
  brought <- bringUnlogged (arrivalOf arrival) (FromOutsideTheGame.reveal payload) pid picked
  -- Before the arrival is logged, so no watcher sees the card face up.
  Monad.when (FromOutsideTheGame.exiledFaceDown payload && arrival == OutsideDestination.Exile) $
    Foldable.for_ brought (State.modify' . Mint.conceal (Set.singleton pid))
  Record.recordPlaced False (fst (arrivalOf arrival)) brought
  Monad.when (arrivalShuffles arrival) (Library.shuffleLibrary pid)
  pure brought

-- CR 701.20a: show cards that stay outside the game, each through a `standIn`
-- that is gone once it is shown (CR 400.11). A melded or merged main-game
-- permanent shows every card of it.
revealOutside :: PlayerId.PlayerId -> [OutsideCard.OutsideCard] -> Game.Type.Game ()
revealOutside pid cards = do
  gs <- State.get
  let standInsFor card = case card of
        OutsideCard.InPool printingId -> [standIn Game.freshObjectId pid printingId card]
        OutsideCard.InAnotherGame outerId -> foldMap (fmap (standInComponent Game.freshObjectId pid card) . NonEmpty.toList . OutsideObject.cards) (Map.lookup outerId (GameState.outsideObjects gs))
  Foldable.for_ (foldMap standInsFor cards) $ \stand -> do
    oid <- State.state stand
    Reveal.reveal RevealCause.Ordinary pid oid
    State.modify' (forgetFound oid)

-- CR 400.11a: a player's sideboard, one entry per copy. A game on hold's cards
-- are outside a subgame but in no sideboard (CR 730.4), and a Commander game
-- uses none (CR 903.5f). Unlike `eligible` it holds cards that can't be brought
-- in, such as a conspiracy, which a look or a random reveal still meets.
sideboardOf :: PlayerId.PlayerId -> GameState.GameState -> [OutsideCard.OutsideCard]
sideboardOf pid gs
  | Commander.isCommanderGame gs = []
  | otherwise = Foldable.concatMap (\(printingId, n) -> List.genericReplicate n (OutsideCard.InPool printingId)) (Map.toAscList (foldMap Player.outsideTheGame (Map.lookup pid (GameState.players gs))))

-- One of these cards at random, each copy equally likely, and the rest.
drawOutside :: [OutsideCard.OutsideCard] -> Game.Type.Game (Maybe (OutsideCard.OutsideCard, [OutsideCard.OutsideCard]))
drawOutside cards =
  let placed = zip [0 :: Natural.Type.Natural ..] cards
      without place = fmap snd (filter ((/= place) . fst) placed)
   in fmap (\(place, card) -> (card, without place)) <$> Game.drawSelection placed

-- This many of these cards at random, or every one where there are no more.
drawOutsideMany :: Natural.Type.Natural -> [OutsideCard.OutsideCard] -> Game.Type.Game [OutsideCard.OutsideCard]
drawOutsideMany n cards
  | n >= List.genericLength cards = pure cards
  | n == 0 = pure []
  | otherwise = drawOutside cards >>= maybe (pure []) (\(card, rest) -> (card :) <$> drawOutsideMany (n - 1) rest)

-- CR 701.20e: `pid` looks at `size` cards of their sideboard at random, or at
-- all of them where it holds no more; answers those an effect may bring in,
-- with how many copies of each were seen. Nothing while `seesOutside` bars it.
lookAtSample :: Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game (Map.Map OutsideCard.OutsideCard Natural.Type.Natural)
lookAtSample predicate source pid size = do
  gs <- State.get
  if seesOutside pid gs
    then do
      seen <- drawOutsideMany size (sideboardOf pid gs)
      held <- lookOutside pid pid seen
      State.modify' (\g -> Foldable.foldl' (flip forgetFound) g held)
      let admitted = Set.fromList (admissible predicate source pid gs)
      pure (Map.restrictKeys (Map.fromListWith (+) (fmap (\card -> (card, 1)) seen)) admitted)
    else pure Map.empty

-- CR 701.20e: `looker` looks at these cards of `owner`'s outside the game, each
-- through a `standInLone`, which is answered.
lookOutside :: PlayerId.PlayerId -> PlayerId.PlayerId -> [OutsideCard.OutsideCard] -> Game.Type.Game [ObjectId.ObjectId]
lookOutside looker owner cards = do
  held <- Maybe.catMaybes <$> traverse (State.state . standInLone owner) cards
  Foldable.traverse_ (Reveal.look looker) held
  pure held

-- The cards `bringInto` offers, and how many of them can come together (CR
-- 609.3).
outsideAvailable :: FromOutsideTheGame.FromOutsideTheGame Keyword.Type.Keyword -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> (Map.Map OutsideCard.OutsideCard Natural.Type.Natural, Natural.Type.Natural)
outsideAvailable payload source pid gs = availableAmong payload (payloadOffer payload source pid gs) gs

-- `outsideOffer` as the payload reads it. For a random selection it is the same
-- whoever decides for `pid`: nobody looks at the cards or chooses among them, so
-- CR 724.4 bars nothing.
-- docs/decisions/what-a-controlled-player-may-take-from-outside-the-game.md
payloadOffer :: FromOutsideTheGame.FromOutsideTheGame Keyword.Type.Keyword -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Map.Map OutsideCard.OutsideCard Natural.Type.Natural
payloadOffer payload source pid gs =
  let predicate = FromOutsideTheGame.filter payload
      found
        | FromOutsideTheGame.intoCommanderGames payload = filter (\card -> commanderAdmits pid card gs) (bringable predicate source pid gs)
        | otherwise = admissible predicate source pid gs
      open = FromOutsideTheGame.selection payload == CardSelection.AtRandom || seesOutside pid gs
   in if open then copiesOutside pid gs found else Map.empty

-- `outsideAvailable` among these cards. A card no group admits (CR 201.2b's
-- nameless one, or one holding no value to share) is not offered, nor, where the
-- count is not "up to", one no group that large holds.
availableAmong :: FromOutsideTheGame.FromOutsideTheGame Keyword.Type.Keyword -> Map.Map OutsideCard.OutsideCard Natural.Type.Natural -> GameState.GameState -> (Map.Map OutsideCard.OutsideCard Natural.Type.Natural, Natural.Type.Natural)
availableAmong payload offer gs =
  let reach = outsideReach payload offer gs
      most = Maybe.fromMaybe 0 (reach [])
      least = if FromOutsideTheGame.upTo payload then 1 else min (FromOutsideTheGame.count payload) most
      joins card _ = maybe False (>= least) (reach [card])
   in (Map.filterWithKey joins offer, most)

-- CR 609.3: how many of these cards, up to the count, a group holding `taken` can
-- come to where no two share a value on the payload's differentIn axes (CR
-- 201.2b) and all hold one value of its sharing in common (the ruling on
-- Greatest Show in the Multiverse, 2022-10-07); Nothing where `taken` is no such
-- group itself. With neither stated, every copy counts and there is no cap.
outsideReach :: FromOutsideTheGame.FromOutsideTheGame Keyword.Type.Keyword -> Map.Map OutsideCard.OutsideCard Natural.Type.Natural -> GameState.GameState -> [OutsideCard.OutsideCard] -> Maybe Natural.Type.Natural
outsideReach payload offer gs taken =
  let axes = FromOutsideTheGame.differentIn payload
      count = FromOutsideTheGame.count payload
      valuesOf card = outsideDiffering axes card gs
      groups = case FromOutsideTheGame.sharing payload of
        Nothing -> [offer]
        Just trait ->
          let held = Map.mapWithKey (\card _ -> foldMap (Filter.traitValues trait) (outsideView card gs)) offer
           in fmap (\value -> Map.filterWithKey (\card _ -> maybe False (Set.member value) (Map.lookup card held)) offer) (Set.toList (Set.unions held))
      reachIn members
        | not (Foldable.all (\card -> Map.member card members) taken) = Nothing
        | Set.null axes = Just (Foldable.sum (Map.elems members))
        | otherwise = do
            values <- traverse valuesOf taken
            Monad.guard (differingKept valuesOf taken == taken)
            let apart card = maybe False (Set.disjoint (Set.unions values)) (valuesOf card)
                others = filter (\card -> Foldable.notElem card taken && apart card) (Map.keys members)
                size = Natural.length taken
            Just (size + mostDifferingOf (Natural.minusSaturating count size) (fmap valuesOf others))
   in Foldable.foldl' max Nothing (fmap reachIn groups)

-- CR 608.2d: can `bringInto` not reach the count the payload states?
outsideFallsShort :: FromOutsideTheGame.FromOutsideTheGame Keyword.Type.Keyword -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Bool
outsideFallsShort payload source pid gs = not (FromOutsideTheGame.upTo payload) && snd (outsideAvailable payload source pid gs) < FromOutsideTheGame.count payload

-- CR 608.2d: the seat the pick's relation names, chosen by the player bringing
-- the cards in where several stand in it (CR 801.5c's nearest where none is in
-- range), chooses which of the revealed cards come in; the rest stay outside
-- the game (Extrapolate the Impossible's ruling, 2026-08-21). Not asked where
-- the count takes every card, or where nobody stands in the relation (CR
-- 101.3), which brings in nothing.
pickOutside :: ObjectId.ObjectId -> PlayerId.PlayerId -> [OutsideCard.OutsideCard] -> OutsidePick.OutsidePick -> Game.Type.Game [OutsideCard.OutsideCard]
pickOutside source pid revealed (OutsidePick.MkOutsidePick relation count) = do
  gs <- State.get
  let wanted = min count (List.genericLength revealed)
      offered = Map.fromListWith (+) (fmap (\card -> (card, 1 :: Natural.Type.Natural)) revealed)
  if wanted == List.genericLength revealed
    then pure revealed
    else do
      seat <- Players.chooseOne pid source Nothing (Players.chooserOffer pid gs relation)
      case (seat, NonEmpty.nonEmpty (Map.toList offered)) of
        (Just who, Just candidates)
          | Map.size offered > 1 -> do
              gs1 <- State.get
              answer <- Game.choose (Prompt.ChooseFromOutsideTheGame (Decide.deciderFor who gs1) who candidates wanted wanted)
              pure (settleOutside id offered wanted wanted answer)
          | otherwise -> pure (settleOutside id offered wanted wanted [])
        _ -> pure []

-- CR 201.2b: one card's values on a FromOutsideTheGame's differentIn axes, read
-- off the face `eligible` reads (CR 604.3).
outsideDiffering :: Set.Set DifferentIn.DifferentIn -> OutsideCard.OutsideCard -> GameState.GameState -> Maybe (Set.Set (DifferentIn.DifferentIn, DifferingValue.DifferingValue))
outsideDiffering axes card gs = if Set.null axes then Just Set.empty else Filter.differingOf axes =<< outsideView card gs

-- A card outside the game as `ownedOutside` views it, face down as CR 708.2a's
-- 2/2 with no printing.
outsideView :: OutsideCard.OutsideCard -> GameState.GameState -> Maybe Filter.View
outsideView card gs =
  let printed printingId = Projection.viewOfPrinting <$> Game.printingOf printingId gs
   in case card of
        OutsideCard.InPool printingId -> printed printingId
        OutsideCard.InAnotherGame outerId -> do
          entry <- Map.lookup outerId (GameState.outsideObjects gs)
          case OutsideObject.facing entry of
            Facing.FaceDown state -> Just (Projection.viewOfCard (Card.faceDownFace (FaceDownState.listed state)))
            Facing.FaceUp -> printed (OutsideObject.printing entry)

-- The members, in order, that share no value with a member kept ahead of them.
differingKept :: (Ord v) => (a -> Maybe (Set.Set v)) -> [a] -> [a]
differingKept valuesOf =
  let go seen xs = case xs of
        [] -> []
        x : rest -> case valuesOf x of
          Just values | Set.disjoint values seen -> x : go (values <> seen) rest
          _ -> go seen rest
   in go Set.empty

-- CR 609.3: the most members, up to `cap`, that `differingKept` could keep
-- together. Searched exhaustively, not greedily, since a split card's two names
-- (CR 201.2a) can block two cards a greedy pass would have kept apart; no board
-- tests that. Members with the same values are one candidate, which keeps the
-- search small.
mostDifferingOf :: (Ord v) => Natural.Type.Natural -> [Maybe (Set.Set v)] -> Natural.Type.Natural
mostDifferingOf cap found =
  let admitted = Maybe.catMaybes found
      -- A member with no value shares none, so only the others collapse.
      distinct = ListUtils.nubOrd (filter (not . Set.null) admitted) <> filter Set.null admitted
      go seen n best rest
        | n >= cap = cap
        | n + List.genericLength rest <= best = best
        | otherwise = case rest of
            [] -> max n best
            values : more ->
              let taken = if Set.disjoint values seen then go (values <> seen) (n + 1) best more else best
               in if taken >= cap then cap else go seen n (max best taken) more
   in go Set.empty 0 0 distinct

-- CR 400.11c: what `eligible` admits, with how many copies of each the player
-- holds. `bringInto` and a search reaching outside the game (CR 701.23j) both
-- offer this, so the two cannot disagree.
outsideOffer :: Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Map.Map OutsideCard.OutsideCard Natural.Type.Natural
outsideOffer predicate source pid gs = copiesOutside pid gs (eligible predicate source pid gs)

-- These cards `pid` owns outside the game, with how many copies of each.
copiesOutside :: PlayerId.PlayerId -> GameState.GameState -> [OutsideCard.OutsideCard] -> Map.Map OutsideCard.OutsideCard Natural.Type.Natural
copiesOutside pid gs cards =
  let pool = maybe Map.empty Player.outsideTheGame (Map.lookup pid (GameState.players gs))
      copiesOf card = case card of
        OutsideCard.InPool printingId -> Map.findWithDefault 0 printingId pool
        OutsideCard.InAnotherGame _ -> 1
   in Map.fromList (fmap (\card -> (card, copiesOf card)) cards)

-- CR 108.3b: the cards `pid` could give another player from outside the game.
-- One that can't be brought in (`barredCard`) can still be given. None in a
-- Commander game, which uses no sideboard (CR 903.5f), nor while `seesOutside`
-- bars `pid` from seeing them.
givable :: Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Map.Map OutsideCard.OutsideCard Natural.Type.Natural
givable predicate source pid gs
  | seesOutside pid gs && not (Commander.isCommanderGame gs) = copiesOutside pid gs (ownedOutside (const True) predicate source pid gs)
  | otherwise = Map.empty

-- CR 108.3b: `pid` chooses an opponent, then a card of theirs outside the game,
-- which is that opponent's from then on and stays outside the game. Answers the
-- opponent and where the card is now; Nothing, having moved nothing, where there
-- is no card or no opponent to choose. Offers of one printing alone are not
-- asked about, their copies being indistinguishable.
-- docs/decisions/where-a-card-given-from-outside-the-game-goes.md
giveFromOutside :: Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game (Maybe (PlayerId.PlayerId, [PrintingId.PrintingId]))
giveFromOutside predicate source pid = do
  gs <- State.get
  case NonEmpty.nonEmpty (Map.toList (givable predicate source pid gs)) of
    Nothing -> pure Nothing
    Just offered -> do
      chosen <- Players.chooseOne pid source Nothing (Players.offer pid gs PlayerRelation.Opponent)
      Traversable.for chosen $ \recipient -> do
        answer <- case offered of
          _ :| [] -> pure []
          _ -> Game.choose (Prompt.ChooseFromOutsideTheGame (Decide.deciderFor pid gs) pid offered 1 1)
        given <- traverse (State.state . giveOutside pid recipient) (settleOutside id (Map.fromList (NonEmpty.toList offered)) 1 1 answer)
        pure (recipient, Foldable.concat given)

-- CR 108.3b: this card of `giver`'s outside the game is `recipient`'s, in their
-- pool. A main-game object in a subgame leaves the game on hold (`spendOutside`),
-- every card of a melded or merged one given. Answers the printings given.
giveOutside :: PlayerId.PlayerId -> PlayerId.PlayerId -> OutsideCard.OutsideCard -> GameState.GameState -> ([PrintingId.PrintingId], GameState.GameState)
giveOutside giver recipient card gs =
  let (fromPool, printings) = case card of
        OutsideCard.InPool printingId -> (True, [printingId])
        OutsideCard.InAnotherGame outerId -> (False, foldMap (fmap ComponentCard.printing . NonEmpty.toList . OutsideObject.cards) (Map.lookup outerId (GameState.outsideObjects gs)))
      given amount pid g =
        let tally p = p {Player.givenOutside = Map.filter (/= 0) (Map.unionWith (+) (Player.givenOutside p) (Map.fromListWith (+) (fmap (\x -> (x, amount)) printings)))}
         in g {GameState.players = Map.adjust tally pid (GameState.players g)}
      taken = (if fromPool then given (-1) giver else id) (spendOutside giver card gs)
   in (printings, given 1 recipient (Foldable.foldl' (flip (addToPool recipient)) taken printings))

-- CR 400.11 / 712.6a: the name of a card outside the game, its front face's.
nameOutside :: OutsideCard.OutsideCard -> GameState.GameState -> Maybe CardName.CardName
nameOutside card gs =
  let printed = case card of
        OutsideCard.InPool printingId -> Just printingId
        OutsideCard.InAnotherGame outerId -> OutsideObject.printing <$> Map.lookup outerId (GameState.outsideObjects gs)
   in Face.name . NonEmpty.head . Card.Type.faces <$> (printed >>= \printingId -> Game.cardOfPrinting printingId gs)

-- CR 400.11a: one more copy of this printing among the player's cards outside
-- the game.
addToPool :: PlayerId.PlayerId -> PrintingId.PrintingId -> GameState.GameState -> GameState.GameState
addToPool pid printingId gs =
  gs {GameState.players = Map.adjust (\p -> p {Player.outsideTheGame = Map.insertWith (+) printingId 1 (Player.outsideTheGame p)}) pid (GameState.players gs)}

-- CR 400.11: an effect puts an object of this game outside it, the card joining
-- its owner's others there. No zone receives it, so no zone change happens, but
-- it leaves the one it was in (GameExit.PutOutside). An object no card
-- represents ceases to exist.
putOutside :: ObjectId.ObjectId -> Game.Type.Game ()
putOutside oid = do
  gs <- State.get
  Foldable.for_ (Game.lookupObject oid gs) $ \obj -> do
    State.modify' $ \g -> Foldable.foldl' (\left (owner, (printingId, _)) -> addToPool owner printingId left) (Leave.leaveTheGame gs g oid) (Ante.ownedCardsOf obj)
    State.modify' (Record.recordEvent (GameEvent.LeftTheGame (LeftTheGame.MkLeftTheGame oid (Object.zone obj) GameExit.PutOutside (Reveal.leavingSeen gs oid))))

-- CR 400.11b: bring the chosen cards in at the zone and end `arrival` names,
-- showing each (CR 701.20a) where `reveal` says so, and answer the incarnations
-- minted. Against the LIVE state: the prompt that chose them wrote its answer
-- into the transcript, which minting off the earlier state would drop.
bringChosen :: (Zone.Zone, LibraryPosition.LibraryPosition) -> Bool -> PlayerId.PlayerId -> [OutsideCard.OutsideCard] -> Game.Type.Game [ObjectId.ObjectId]
bringChosen arrival revealIt pid chosen = do
  brought <- bringUnlogged arrival revealIt pid chosen
  Record.recordPlaced False (fst arrival) brought
  pure brought

-- `bringChosen` for a card an effect made outside the game, which is in no pool
-- to be spent from.
bringMade :: (Zone.Zone, LibraryPosition.LibraryPosition) -> PlayerId.PlayerId -> PrintingId.PrintingId -> Game.Type.Game ()
bringMade (zone, position) pid printingId = do
  oid <- State.state (Mint.mintCard pid Nothing printingId zone position TapState.Untapped)
  Record.recordPlaced False zone [oid]

-- `bringChosen` with no exile logged: Setup.exileBeforeShuffling's cards were put
-- there before the first turn (CR 103.8).
bringUnlogged :: (Zone.Zone, LibraryPosition.LibraryPosition) -> Bool -> PlayerId.PlayerId -> [OutsideCard.OutsideCard] -> Game.Type.Game [ObjectId.ObjectId]
bringUnlogged arrival revealIt pid chosen =
  let showIt oid = Monad.when revealIt (Reveal.reveal RevealCause.Ordinary pid oid)
      bring card = case card of
        OutsideCard.InPool printingId -> do
          oid <- State.state (bringIn arrival pid printingId)
          showIt oid
          pure [oid]
        OutsideCard.InAnotherGame outerId -> do
          arrangeOutside arrival pid outerId
          gs1 <- State.get
          case bringInFrom arrival pid outerId gs1 of
            (Nothing, _) -> pure []
            (Just oids, gs2) -> do
              State.put gs2
              Foldable.for_ oids showIt
              pure (NonEmpty.toList oids)
   in Foldable.concat <$> traverse bring chosen

-- CR 400.11 / 701.23j: an object standing for a card a search found outside the
-- game, for a later clause of the same resolution to choose among and move (CR
-- 608.2c). The card stays out there and nothing is spent until a move of the
-- object brings it in (`bringFound`), every card of a melded or merged permanent
-- (CR 713.8, 731.3). Nothing for a card in a game on hold no longer there.
holdFound :: (GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)) -> PlayerId.PlayerId -> OutsideCard.OutsideCard -> Game.Type.Game (Maybe ObjectId.ObjectId)
holdFound mint pid card = do
  gs <- State.get
  let printed = case card of
        OutsideCard.InPool printingId -> Just printingId
        OutsideCard.InAnotherGame outerId -> OutsideObject.printing <$> Map.lookup outerId (GameState.outsideObjects gs)
  Traversable.for printed $ \printingId -> State.state (standIn mint pid printingId card)

-- CR 400.11 / 608.2g: a `standInLone` object for each card `pid` owns outside
-- the game, one per copy, for an offer ranging over them to cast. A cast spends
-- its card, and `discardOutsideFinds` drops the rest as the resolution ends.
-- `eligible` admits the cards, so a Commander game offers none (CR 903.11).
holdOwned :: ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game [ObjectId.ObjectId]
holdOwned source pid = do
  gs <- State.get
  let copies = Map.toAscList (outsideOffer (Filter.Type.And []) source pid gs)
  Maybe.catMaybes <$> traverse (State.state . standInLone pid) (Foldable.concatMap (\(card, n) -> List.genericReplicate n card) copies)

-- CR 400.11a / 608.2g: `holdOwned` for the cards of `owner`'s sideboard `caster`
-- may be offered. Without a filter the caster looks at them all, so `seesOutside`
-- is asked of the caster. With one the owner reveals them at random until one
-- matches, and that card alone is held: every player has seen it, so who
-- decides for the caster is not asked. A card that can't be brought in
-- (`admissible`) is seen and not held.
--
-- The card keeps the owner whose sideboard it is in:
-- docs/decisions/who-owns-a-card-cast-from-another-players-sideboard.md.
holdSideboard :: ObjectId.ObjectId -> PlayerId.PlayerId -> Maybe (Filter.Type.Filter Keyword.Type.Keyword) -> PlayerId.PlayerId -> Game.Type.Game [ObjectId.ObjectId]
holdSideboard source caster until_ owner = do
  gs <- State.get
  let admitted = admissible (Filter.Type.And []) source owner gs
      stops predicate card = case card of
        OutsideCard.InPool printingId -> maybe False (matchesPrinted predicate source caster gs . Projection.viewOfPrinting) (Game.printingOf printingId gs)
        OutsideCard.InAnotherGame _ -> False
      revealUntil predicate cards =
        drawOutside cards >>= \drawn -> case drawn of
          Nothing -> pure Nothing
          Just (card, rest) -> do
            revealOutside owner [card]
            if stops predicate card then pure (Just card) else revealUntil predicate rest
  case until_ of
    Nothing
      | seesOutside caster gs -> do
          held <- lookOutside caster owner (sideboardOf owner gs)
          finds <- State.gets GameState.outsideFinds
          pure (filter (\oid -> Foldable.any (\card -> Foldable.elem card admitted) (Map.lookup oid finds)) held)
      | otherwise -> pure []
    Just predicate -> do
      found <- revealUntil predicate (sideboardOf owner gs)
      Maybe.catMaybes <$> traverse (State.state . standInLone owner) (filter (\card -> Foldable.elem card admitted) (Maybe.maybeToList found))

-- CR 601.2a / 305.1: a `standIn` for a card `pid` may cast or play from outside
-- the game, its id hidden as `offerOutside` says. A main-game card's keeps its
-- identity (CR 108.3); no scenario observes it.
--
-- A melded or merged main-game permanent is not stood in for: casting or playing
-- moves one card.
-- docs/decisions/whether-a-subgames-play-permission-reaches-a-merged-main-game-permanent.md
-- (Parun.OutsideTheGameSpec's Spawnsire of Ulamog case)
standInLone :: PlayerId.PlayerId -> OutsideCard.OutsideCard -> GameState.GameState -> (Maybe ObjectId.ObjectId, GameState.GameState)
standInLone pid card gs =
  let lone = case card of
        OutsideCard.InPool printingId -> Just (standIn Game.freshHiddenId pid printingId card)
        OutsideCard.InAnotherGame outerId -> case OutsideObject.cards <$> Map.lookup outerId (GameState.outsideObjects gs) of
          Just (one :| []) -> Just (standInComponent Game.freshHiddenId pid card one)
          _ -> Nothing
   in maybe (Nothing, gs) (\stand -> Bifunctor.first Just (stand gs)) lone

-- `standIn` for one card of a main-game object, keeping the card's identity.
standInComponent :: (GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)) -> PlayerId.PlayerId -> OutsideCard.OutsideCard -> ComponentCard.ComponentCard -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
standInComponent mint pid card one gs =
  let (oid, g1) = standIn mint pid (ComponentCard.printing one) card gs
   in (oid, g1 {GameState.objects = Map.adjust (Game.representComponent (MergeComponent.OfCard one)) oid (GameState.objects g1)})

-- `holdFound`'s object for one card outside the game, its id from `mint`, in no
-- zone's membership, Object.zone holding `mintOutside`'s placeholder.
standIn :: (GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)) -> PlayerId.PlayerId -> PrintingId.PrintingId -> OutsideCard.OutsideCard -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
standIn mint pid printingId card gs =
  let (oid, gs1) = mint gs
      (ts, gs2) = Game.freshTimestamp gs1
      obj = Object.new pid (Source.OfCard printingId) Zone.Graveyard ts
   in ( oid,
        gs2
          { GameState.objects = Map.insert oid obj (GameState.objects gs2),
            GameState.outsideCopies = Set.insert oid (GameState.outsideCopies gs2),
            GameState.outsideFinds = Map.insert oid card (GameState.outsideFinds gs2)
          }
      )

-- CR 400.11 / 601.3: as `pid` is asked for a priority action, one `standIn` for
-- each printing in their sideboard pool and, in a subgame, each main-game card
-- of theirs (CR 730.4), where a CastFrom permission opens their cards outside
-- the game (PlayerEffect.opensOutside). In a Commander game each meets CR
-- 903.11a (`commanderAdmits`).
--
-- Only `pid` is shown them, so their ids are Game.freshHiddenId's: the next
-- object every seat sees takes the id it would have, however many printings
-- their sideboard holds (CR 400.11a). (Parun.OutsideTheGameSpec's "CR 400.11a
-- gameplay" case)
--
-- A main-game card's stand-in is its printed card face up, whatever its facing
-- out there, since that is the spell CR 601.3 asks about.
offerOutside :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
offerOutside pid gs0 = standInCopies pid (offerOwned pid gs0)

-- CR 601.3 / 707.13: one copy outside the game for each of `pid`'s
-- StoredEffects.copyCasts rows, carrying the row's permission so the cast road
-- reads it as any held one, and filed under the row's stamp, so the cast spends
-- that row and an uncast copy is discarded with the stand-ins.
standInCopies :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
standInCopies pid gs =
  let held row = ExilePlayPermission.player (ActiveCopyCast.permission row) == pid
      standInRow g row =
        let (oid, g1) = Copy.mintOutside pid (ActiveCopyCast.printing row) g
         in g1
              { GameState.objects = Map.adjust (\o -> o {Object.playPermissions = [ActiveCopyCast.permission row]}) oid (GameState.objects g1),
                GameState.copyStandIns = Map.insert oid (ActiveCopyCast.timestamp row) (GameState.copyStandIns g1)
              }
   in Foldable.foldl' standInRow gs (filter held (StoredEffects.copyCasts (GameState.stored gs)))

-- `offerOutside`'s stand-ins for the cards `pid` owns outside the game.
offerOwned :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
offerOwned pid gs0 =
  let gs = discardOutsideFinds gs0
      offer g card = snd (standInLone pid card g)
      -- Before the grants, which cost a walk of the board.
      hasNone = Map.null (maybe Map.empty Player.outsideTheGame (Map.lookup pid (GameState.players gs))) && Map.null (GameState.outsideObjects gs)
   in case if hasNone then [] else PlayerEffect.outsideGrants pid gs of
        [] -> gs
        source : _ -> Foldable.foldl' offer gs (if seesOutside pid gs then filter (\card -> commanderAdmits pid card gs) (bringable (Filter.Type.And []) source pid gs) else [])

-- CR 400.11: `discardOutsideFinds`, sparing one stand-in.
keepOutsideFind :: Maybe ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
keepOutsideFind kept gs = Foldable.foldl' (flip forgetFound) gs (filter ((/= kept) . Just) (standIns gs))

-- CR 400.11b: a move of an object `holdFound` stands for brings its card in at
-- the zone and end the move names. Nothing leaves a zone, so no departure is
-- logged (Parun.OutsideTheGameSpec's Turtles Forever case).
bringFound :: ObjectId.ObjectId -> OutsideCard.OutsideCard -> PlayerId.PlayerId -> Zone.Zone -> LibraryPosition.LibraryPosition -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
bringFound oid card pid dest position = do
  State.modify' (forgetFound oid)
  Seq.fromList <$> bringChosen (dest, position) False pid [card]

-- CR 400.11: the objects no clause brought in, discarded, their cards still
-- outside the game.
discardOutsideFinds :: GameState.GameState -> GameState.GameState
discardOutsideFinds gs = Foldable.foldl' (flip forgetFound) gs (standIns gs)

standIns :: GameState.GameState -> [ObjectId.ObjectId]
standIns gs = Map.keys (GameState.outsideFinds gs) <> Map.keys (GameState.copyStandIns gs)

forgetFound :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
forgetFound oid gs =
  gs
    { GameState.objects = Map.delete oid (GameState.objects gs),
      GameState.outsideCopies = Set.delete oid (GameState.outsideCopies gs),
      GameState.outsideFinds = Map.delete oid (GameState.outsideFinds gs),
      GameState.copyStandIns = Map.delete oid (GameState.copyStandIns gs)
    }

-- CR 400.11c: the cards an answer to Prompt.ChooseFromOutsideTheGame brings in,
-- FILTERED against what was offered, `keep` and the count, and topped up from
-- the first offered that `keep` admits where it names too few.
settleOutside :: ([OutsideCard.OutsideCard] -> [OutsideCard.OutsideCard]) -> Map.Map OutsideCard.OutsideCard Natural.Type.Natural -> Natural.Type.Natural -> Natural.Type.Natural -> [OutsideCard.OutsideCard] -> [OutsideCard.OutsideCard]
settleOutside keep available atLeast atMost answer =
  let step limit (taken, left) card
        | List.genericLength taken >= limit = (taken, left)
        | Map.findWithDefault 0 card left > 0 && keep (taken <> [card]) == taken <> [card] = (taken <> [card], Map.adjust (subtract 1) card left)
        | otherwise = (taken, left)
      (named, rest) = Foldable.foldl' (step atMost) ([], available) answer
      spare = Foldable.concatMap (\(card, n) -> List.genericReplicate n card) (Map.toAscList rest)
   in fst (Foldable.foldl' (step atLeast) (named, rest) spare)

-- CR 400.11b: the zone, and the end of it, an OutsideDestination names. Every
-- road into the game reads that field here.
arrivalOf :: OutsideDestination.OutsideDestination -> (Zone.Zone, LibraryPosition.LibraryPosition)
arrivalOf destination = case destination of
  OutsideDestination.Hand -> (Zone.Hand, LibraryPosition.defaultValue)
  OutsideDestination.LibraryTop -> (Zone.Library, LibraryPosition.Top)
  -- Any end: the shuffle `arrivalShuffles` asks for follows.
  OutsideDestination.LibraryShuffled -> (Zone.Library, LibraryPosition.Top)
  OutsideDestination.Exile -> (Zone.Exile, LibraryPosition.defaultValue)

-- CR 701.24a: whether a destination shuffles the library once the cards are in.
arrivalShuffles :: OutsideDestination.OutsideDestination -> Bool
arrivalShuffles destination = case destination of
  OutsideDestination.Hand -> False
  OutsideDestination.LibraryTop -> False
  OutsideDestination.LibraryShuffled -> True
  OutsideDestination.Exile -> False

-- CR 400.11b: take one copy of this printing out of the player's pool and mint
-- the card where the destination says, revealing nothing.
bringIn :: (Zone.Zone, LibraryPosition.LibraryPosition) -> PlayerId.PlayerId -> PrintingId.PrintingId -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
bringIn (zone, position) pid printingId gs =
  let (oid, gs1) = Mint.mintCard pid Nothing printingId zone position TapState.Untapped gs
   in (oid, spendFromPool pid printingId gs1)

-- CR 601.3: the StoredEffects.copyCasts row stamped `stamp`, spent by the one
-- cast it allows.
dropCopyCast :: Timestamp.Timestamp -> GameState.GameState -> GameState.GameState
dropCopyCast stamp gs = gs {GameState.stored = (GameState.stored gs) {StoredEffects.copyCasts = filter ((/= stamp) . ActiveCopyCast.timestamp) (StoredEffects.copyCasts (GameState.stored gs))}}

-- CR 400.11b / 730.4a: spend a card `owner` brings in from outside the game:
-- one copy out of their pool, or the entry of a game on hold, dropped and its
-- outer id appended to GameState.broughtIn for the outer frame to apply.
spendOutside :: PlayerId.PlayerId -> OutsideCard.OutsideCard -> GameState.GameState -> GameState.GameState
spendOutside owner card gs = case card of
  OutsideCard.InPool printingId -> spendFromPool owner printingId gs
  OutsideCard.InAnotherGame outerId
    | Map.member outerId (GameState.outsideObjects gs) ->
        gs
          { GameState.outsideObjects = Map.delete outerId (GameState.outsideObjects gs),
            GameState.broughtIn = GameState.broughtIn gs |> outerId
          }
    | otherwise -> gs

-- CR 400.11b: take one copy of this printing out of the player's sideboard
-- pool. One copy, not the entry: CR 100.2a's four-card limit covers the combined
-- deck and sideboard (CR 100.4a), so copies are COUNTED.
spendFromPool :: PlayerId.PlayerId -> PrintingId.PrintingId -> GameState.GameState -> GameState.GameState
spendFromPool pid printingId gs =
  let spend n = if n <= 1 then Nothing else Just (n - 1)
      spent p = p {Player.outsideTheGame = Map.update spend printingId (Player.outsideTheGame p)}
   in gs {GameState.players = Map.adjust spent pid (GameState.players gs)}

-- CR 713.8a / 731.3a: the owner arranges the cards of a melded or merged
-- permanent a library destination receives, written back onto the entry
-- `bringInFrom` then spends. `arrangeComponents` asks only where there are two
-- cards and the zone is one the rule names.
arrangeOutside :: (Zone.Zone, LibraryPosition.LibraryPosition) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
arrangeOutside (zone, _) pid outerId = do
  gs <- State.get
  case Map.lookup outerId (GameState.outsideObjects gs) of
    Nothing -> pure ()
    Just entry -> do
      arranged <- Carry.arrangeComponents pid zone (Seq.fromList (fmap MergeComponent.OfCard (NonEmpty.toList (OutsideObject.cards entry))))
      case NonEmpty.nonEmpty (Maybe.mapMaybe Game.cardOfComponent (Foldable.toList arranged)) of
        Nothing -> pure ()
        Just cards -> State.modify' (\g -> g {GameState.outsideObjects = Map.insert outerId entry {OutsideObject.cards = cards} (GameState.outsideObjects g)})

-- CR 730.4a: bring in an object from a game that is on hold. The OUTER id
-- appended to GameState.broughtIn is the whole record the outer frame needs (CR
-- 730.1a). `Nothing` when the id no longer names an outside entry.
--
-- The entry's printing arrives FACE UP whatever its facing was (CR 400.7,
-- 708.9), and every card the entry lists, in its order (CR 713.8, CR 731.3).
bringInFrom :: (Zone.Zone, LibraryPosition.LibraryPosition) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> (Maybe (NonEmpty.NonEmpty ObjectId.ObjectId), GameState.GameState)
bringInFrom (zone, position) pid outerId gs = case Map.lookup outerId (GameState.outsideObjects gs) of
  Nothing -> (Nothing, gs)
  Just entry ->
    let -- CR 108.3: each card keeps the identity it had out there, and the
        -- fresh one stands only where it had none.
        kept card obj = (Game.representComponent (MergeComponent.OfCard card) obj) {Object.identity = Foldable.asum [ComponentCard.identity card, Object.identity obj]}
        mint card (oids, g) =
          let (oid, g1) = Mint.mintCard (Maybe.fromMaybe pid (ComponentCard.owner card)) Nothing (ComponentCard.printing card) zone position TapState.Untapped g
           in (oids <> [oid], g1 {GameState.objects = Map.adjust (kept card) oid (GameState.objects g1)})
        (minted, gs1) = Foldable.foldl' (flip mint) ([], gs) (OutsideObject.cards entry)
     in (NonEmpty.nonEmpty minted, spendOutside pid (OutsideCard.InAnotherGame outerId) gs1)
