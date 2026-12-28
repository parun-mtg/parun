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
import qualified Parun.Types.ActiveCopyCast as ActiveCopyCast
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.DifferingValue as DifferingValue
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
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
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.Zone as Zone

-- CR 400.11: the cards a player owns that are not in any of the game's zones,
-- and the roads that bring one in. Outside the game is NOT a zone (CR 400.11),
-- so nothing here holds a zone and no object exists until something takes a card
-- out of the pool; Parun.Types.Player's outsideTheGame is the pool, and CR 103.2a's
-- sideboard is what fills it through Parun.Engine.Setup.createDeck.
--
-- These sit below Parun.Engine.Event.Core because the draw replacement in
-- `apply` calls them (see #3100).
--
-- Parun.Engine.Dungeon is the sibling that does the same for CR 309.2's dungeon
-- cards, which are outside the game too and are deliberately NOT in this pool:
-- rule 309.2 keeps them out of deck and sideboard both, CR 701.49a chooses among
-- them by a rule of its own rather than by a card's filter, and CR 309.2d forbids
-- anything else from bringing one in. Parun.Types.Player says so at the field.
--
-- What these do NOT decide is which cards are eligible: the Filter comes from the
-- card, and every caller passes it through without asking what effect produced it.

-- CR 400.11c: which of a player's cards outside the game an effect's Filter
-- admits, in interning order.
--
-- The Filter is evaluated against the PRINTED FACE, which is the whole of what a
-- card outside the game has: CR 604.3 has a characteristic-defining ability
-- function out there, and Projection.viewOfCard reads it off the
-- face. No object exists to project (CR 400.11), so there is nothing else to ask.
--
-- A printing whose count has fallen to zero is not offered. `take` below deletes
-- such an entry rather than leaving it at zero, so the guard is a belt on top of
-- braces -- and cheap enough to keep, since a caller assembling this map by hand
-- would otherwise offer a card that is no longer out there.
--
-- The Context is Filter.contextFor with the source's power laid over it, and
-- carries no slot bindings even where a resolution is in flight -- and the
-- draw-replacement caller in `apply` has none to carry at all. Honest rather than silent: CR 400.11c keeps a spell or
-- ability from affecting a card outside the game, so no slot of
-- the resolution can name one, and the candidate view below is a printed FACE
-- with no `identity` for Filter.IsBound to compare in any case. Parun.CardSpec's
-- "CR 400.11c no card asks IsBound in a wish's filter" is what keeps a card out
-- of the position; Parun.OutsideTheGameSpec's "CR 400.11c a wish's filter cannot
-- see what the resolution bound" proves the atom answers nothing here.
--
-- Two sources feed this: CR 103.2a's sideboard pool (OutsideCard.InPool) and,
-- when this game is a subgame, CR 730.4's main-game objects held in
-- GameState.outsideObjects (OutsideCard.InAnotherGame). A face-up entry of
-- either kind is read through the PRINTED FACE, since CR 730.1b gives a
-- main-game effect no meaning inside the subgame -- a main-game object is read
-- as its card, not as its (subgame-invisible) projected characteristics, which
-- is why OutsideObject carries no characteristics of its own.
--
-- A FACE-DOWN main-game object is the one exception, and CR 708.2 is why: "face-
-- down spells and face-down permanents have no characteristics other than those
-- listed by the ability or rules that allowed the spell or permanent to be face
-- down", and those listed values are the object's own COPIABLE values. CR
-- 701.40a's defining effect has no meaning here (CR 730.1b), but CR 708.2a itself
-- gives a face-down permanent these values, and face down is a status (CR 110.5)
-- -- the same reason the entry's owner survives the
-- crossing -- and the object is offered as CR 708.2a's 2/2 creature with no
-- name. So Living Wish reaches a manifested sorcery and Burning Wish does not.
--
-- The alternative rejected: reading every entry through the printed face, on the
-- ground that a face-down permanent's characteristics come from a main-game
-- ability. That collapses CR 730.1b's bar on EFFECTS into a bar on what the
-- object IS -- an object's copiable values would then have to be recomputed from
-- its printing at every frame boundary, which no rule asks for -- and it makes
-- the wish able to name a card by a face the rules say the object does not have.
-- docs/decisions/how-a-subgames-wish-sees-a-face-down-main-game-object.md.
--
-- Reading it leaks nothing CR 708.5 protects, and less than the printed face
-- did: what the filter is matched against is CR 708.2a's public 2/2, and every
-- entry scanned is one the acting player OWNS (CR 108.3b's guard below), so it
-- is a card they already know even where another player controls it.
--
-- CR 315.3: "conspiracy cards that aren't in the game can't be brought into the
-- game", whatever the filter admits -- a card-type classification, read off the
-- printing. Parun.OutsideTheGameSpec's Ring of Ma'rûf pair proves it. CR 407.3
-- bars an ante card the same way when the game is not played for ante
-- (Parun.Engine.Ante.barred), face down or not; Parun.OutsideTheGameSpec's
-- Burning Wish pair proves it. CR 108.5 bars a nontraditional card
-- (Game.isNontraditional) likewise, a dungeon by CR 309.2d; its Death Wish case
-- proves it.
--
-- CR 724.4: nothing while another player decides for this one, who may not see
-- these cards nor have the player choose any (the ruling on Mindslaver,
-- 2024-04-12). Every offer of a card outside the game reads this, so none names
-- one. docs/decisions/what-a-controlled-player-may-take-from-outside-the-game.md;
-- the scenarios named cr-724-4-mindslaver-s-controller-* prove it.
eligible :: Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> [OutsideCard.OutsideCard]
eligible predicate source pid gs =
  let pool = maybe Map.empty Player.outsideTheGame (Map.lookup pid (GameState.players gs))
      -- CR 608.2h: the source's power as it is now, or as it last existed, for
      -- a wish that compares against it (Synthetic Wishful Djinn's "power less
      -- than this creature's"), with every other source-derived field.
      context = Projection.sourceContext gs (Just pid) source
      matchesFace doubleFaced face = Filter.matches context ((Projection.viewOfCard face) {Filter.doubleFaced = doubleFaced}) predicate
      admits printingId = case Game.cardOfPrinting printingId gs of
        Nothing -> False
        Just card -> let face = Game.resolveFaceFor Nothing card in not (Conspiracy.isConspiracyFace face) && not (barred card) && matchesFace (Card.isDoubleFaced card) face
      barred card = Game.isNontraditional card || Ante.barred (MatchScope.settings (GameState.match gs)) (Game.resolveFaceFor Nothing card)
      -- CR 108.5 and 407.3 whatever the facing: a face-down card is still what it is.
      barredPrinting printingId = maybe False barred (Game.cardOfPrinting printingId gs)
      -- Parun.Engine.Card.faceDownFace is the same substitution
      -- Parun.Engine.Game.faceOfObject performs for an object in this game, so
      -- the two frames cannot disagree about what a face-down object is. Hidden
      -- (CR 712.14), it answers as one-faced.
      admitsOutside entry = case OutsideObject.facing entry of
        Facing.FaceDown state -> not (barredPrinting (OutsideObject.printing entry)) && matchesFace False (Card.faceDownFace (FaceDownState.listed state))
        Facing.FaceUp -> admits (OutsideObject.printing entry)
      fromPool = fmap (\(printingId, _) -> OutsideCard.InPool printingId) (filter (\(printingId, n) -> n > 0 && admits printingId) (Map.toAscList pool))
      -- CR 108.3b scopes the reach to the acting player's OWN cards outside the
      -- game -- the owner guard below is that scope, not an ownership check on
      -- the pool (which is already per-player).
      fromOuter =
        fmap
          (\(oid, _) -> OutsideCard.InAnotherGame oid)
          ( filter
              (\(_, entry) -> OutsideObject.owner entry == pid && admitsOutside entry)
              (Map.toAscList (GameState.outsideObjects gs))
          )
      -- CR 903.11: no effect in the pool specifically brings a card into a
      -- Commander game, so a wish brings in nothing there. One that does
      -- (Playtest Wish) needs a classification on its payload, and still meets
      -- `commanderAdmits`.
      inCommander = Commander.isCommanderGame gs
      controlled = Decide.deciderFor pid gs /= Decider.MkDecider pid
   in if inCommander || controlled then [] else fromPool <> fromOuter

-- CR 903.11a: may this player bring this card into a Commander game from
-- outside it? Not if it shares a name with a card in their starting deck
-- (Player.startingDeck, which counts the commander, CR 702.139b), or with a
-- card they own in the game, read as it would come in, nor if its colour
-- identity strays outside their commanders' combined one (CR 903.4, 702.124c).
-- True outside a Commander game.
--
-- The candidate's names are PRINTED, `eligible`'s reason; an owned card's are
-- projected, so a Clone's is what it copied. Only an object in a zone counts,
-- which leaves GameState.outsideCopies out. With no commander the identity is
-- empty, so only a colourless card comes in (CR 903.4f).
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
-- Filter where the payload's destination says (CR 400.11b), as many as its
-- count allows, showing each (CR 701.20a) where the payload's reveal says the
-- card prints one -- Burning Wish's sentence, Death Wish's without the reveal,
-- The Raven's Warning's naming the top of a library instead of the hand,
-- Research's "up to four" shuffled into the library, and Extrapolate the
-- Impossible's two with different names (CR 201.2b), of which only an
-- opponent's pick comes in (`pickOutside`).
--
-- The cards are MINTED, Parun.Engine.Dungeon.enter's road: outside the game is
-- not a zone (CR 400.11), so no object stood for a card and its arrival is not
-- a zone change. `Mint.mintCard` is where that happens, and its haddock says
-- why the insertion does not go through `changeZone`.
--
-- The pool is SPENT, unlike Parun.Engine.Dungeon.enter's supply: CR 400.11b keeps
-- a card brought in "in the game until the game ends", so a second Burning Wish
-- cannot find the same copy. A second COPY of the same printing survives the
-- decrement, which is why Player.outsideTheGame counts rather than remembering a
-- set -- and why one answer may name one printing once per copy.
--
-- CHOSEN, not targeted (CR 115.10a): CR 601.2c would have announced a target as
-- the spell was cast, and CR 400.11c lets nothing target a card out there.
-- FILTERED, NOT TRUSTED, Parun.Engine.Dungeon.enter's posture: see `settleOutside`.
-- Every card is chosen before any moves, so the cards arrive together as the
-- one instruction prints them.
--
-- Not asked where the answer is forced: a count that takes every copy on offer,
-- offers of one printing alone, whose copies are indistinguishable, or, under
-- differentIn, a count that takes every offered card once. An "up to" is always
-- asked, since how many is itself the choice. Under differentIn the count is
-- as many as the offered cards can make together (CR 609.3), Search.exactly's
-- reading.
--
-- A player with no eligible card reveals nothing and puts nothing anywhere,
-- which is CR 609.3's "if an effect attempts to do something impossible, it
-- does only as much as possible" -- and is why this returns unit rather than
-- the ids: nothing about Burning Wish's sentence reads the card back. The
-- library a destination shuffles is shuffled all the same (CR 701.24d). The
-- reveal is logged as the card ARRIVES, which nothing can tell from before the
-- move; see #2450. A revealed card the pick leaves outside the game is shown as
-- the others come in (`revealOutside`).
bringInto :: FromOutsideTheGame.FromOutsideTheGame -> ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
bringInto payload source pid = do
  gs0 <- State.get
  let arrival = FromOutsideTheGame.destination payload
      axes = FromOutsideTheGame.differentIn payload
      (available, most) = outsideAvailable payload source pid gs0
      kept = differingKept (\card -> outsideDiffering axes card gs0)
      atMost = min (FromOutsideTheGame.count payload) most
      atLeast = if FromOutsideTheGame.upTo payload then 0 else atMost
      -- With no axis, taking every copy or choosing among copies of one
      -- printing is forced; under one, taking every offered card once is.
      forced
        | atMost == 0 = True
        | Set.null axes = atMost == Foldable.sum (Map.elems available) || Map.size available == 1
        | otherwise = atMost == List.genericLength (Map.keys available)
  chosen <- case NonEmpty.nonEmpty (Map.toList available) of
    Nothing -> pure []
    Just candidates
      | atLeast == atMost && forced ->
          pure (settleOutside kept available atLeast atMost [])
      | otherwise -> do
          answer <- Game.choose (Prompt.ChooseFromOutsideTheGame (Decide.deciderFor pid gs0) pid candidates atLeast atMost)
          pure (settleOutside kept available atLeast atMost answer)
  picked <- maybe (pure chosen) (pickOutside source pid chosen) (FromOutsideTheGame.pick payload)
  Monad.when (FromOutsideTheGame.reveal payload) (revealOutside pid (chosen List.\\ picked))
  _ <- bringChosen (arrivalOf arrival) (FromOutsideTheGame.reveal payload) pid picked
  Monad.when (arrivalShuffles arrival) (Library.shuffleLibrary pid)

-- CR 701.20a: show cards that stay outside the game, each through a `standIn`
-- that is gone once it is shown (CR 400.11). A melded or merged main-game
-- permanent shows every card of it, as `bringUnlogged` does.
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

-- The cards `bringInto` offers, and how many of them can come together (CR
-- 609.3). A card no group admits (CR 201.2b's nameless one) is not offered.
outsideAvailable :: FromOutsideTheGame.FromOutsideTheGame -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> (Map.Map OutsideCard.OutsideCard Natural.Type.Natural, Natural.Type.Natural)
outsideAvailable payload source pid gs =
  let axes = FromOutsideTheGame.differentIn payload
      valuesOf card = outsideDiffering axes card gs
      available = Map.filterWithKey (\card _ -> Maybe.isJust (valuesOf card)) (outsideOffer (FromOutsideTheGame.filter payload) source pid gs)
      most = if Set.null axes then Foldable.sum (Map.elems available) else mostDifferingOf (FromOutsideTheGame.count payload) (fmap valuesOf (Map.keys available))
   in (available, most)

-- CR 608.2d: can `bringInto` not reach the count the payload states? Never of an
-- "up to", which zero satisfies.
outsideFallsShort :: FromOutsideTheGame.FromOutsideTheGame -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Bool
outsideFallsShort payload source pid gs = not (FromOutsideTheGame.upTo payload) && snd (outsideAvailable payload source pid gs) < FromOutsideTheGame.count payload

-- CR 608.2d: the seat the pick's relation names, chosen by the player bringing
-- the cards in where several stand in it (CR 801.5c's nearest where none is in
-- range), chooses which of the revealed cards come in; the rest stay outside
-- the game (Extrapolate the Impossible's ruling). Not asked where the count
-- takes every card, or where nobody stands in the relation (CR 101.3), which
-- brings in nothing.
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
-- off the printed face for a card in the pool, or the face it shows out there for
-- one in a game on hold -- `eligible`'s reading, since CR 604.3 leaves nothing
-- else out there to read.
outsideDiffering :: Set.Set DifferentIn.DifferentIn -> OutsideCard.OutsideCard -> GameState.GameState -> Maybe (Set.Set (DifferentIn.DifferentIn, DifferingValue.DifferingValue))
outsideDiffering axes card gs =
  let printed printingId = Game.resolveFaceFor Nothing <$> Game.cardOfPrinting printingId gs
      face = case card of
        OutsideCard.InPool printingId -> printed printingId
        OutsideCard.InAnotherGame outerId -> do
          entry <- Map.lookup outerId (GameState.outsideObjects gs)
          case OutsideObject.facing entry of
            Facing.FaceDown state -> Just (Card.faceDownFace (FaceDownState.listed state))
            Facing.FaceUp -> printed (OutsideObject.printing entry)
   in if Set.null axes
        then Just Set.empty
        else Filter.differingOf axes . Projection.viewOfCard =<< face

-- The members, in order, that keep a group apart -- each shares no value with a
-- member kept ahead of it.
differingKept :: (Ord v) => (a -> Maybe (Set.Set v)) -> [a] -> [a]
differingKept valuesOf =
  let go seen xs = case xs of
        [] -> []
        x : rest -> case valuesOf x of
          Just values | Set.disjoint values seen -> x : go (values <> seen) rest
          _ -> go seen rest
   in go Set.empty

-- CR 609.3: the most members, up to `cap`, that `differingKept` could keep
-- together -- searched exhaustively rather than greedily, since a split card's two
-- names (CR 201.2a) can block two cards a greedy pass would have kept apart.
-- Members with the same values are one candidate, which keeps the search to the
-- distinct ones. Exhaustive rather than greedy is a REGRESSION FENCE: no board
-- pairs a split card with a card sharing one of its names, so a greedy count
-- reddens nothing.
mostDifferingOf :: (Ord v) => Natural.Type.Natural -> [Maybe (Set.Set v)] -> Natural.Type.Natural
mostDifferingOf cap found =
  let admitted = Maybe.catMaybes found
      -- A member with no value at all shares none, so only the others collapse.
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
-- holds -- one for a card in a game on hold. `bringInto` and a search reaching
-- outside the game (CR 701.23j) both offer this, so the two cannot disagree
-- about what is out there.
outsideOffer :: Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Map.Map OutsideCard.OutsideCard Natural.Type.Natural
outsideOffer predicate source pid gs =
  let pool = maybe Map.empty Player.outsideTheGame (Map.lookup pid (GameState.players gs))
      copiesOf card = case card of
        OutsideCard.InPool printingId -> Map.findWithDefault 0 printingId pool
        OutsideCard.InAnotherGame _ -> 1
   in Map.fromList (fmap (\card -> (card, copiesOf card)) (eligible predicate source pid gs))

-- CR 400.11b: bring the chosen cards in at the zone and end `arrival` names
-- (`arrivalOf` reads it off an OutsideDestination), showing each (CR 701.20a)
-- where `reveal` says the instruction prints one, and answer the incarnations
-- minted. Against the LIVE state, Parun.Engine.Dungeon.enter's care:
-- the prompt that chose them wrote its answer into the transcript, and minting
-- off the state from before it would drop that. A card exiled this way is logged
-- (Record.recordExiled).
bringChosen :: (Zone.Zone, LibraryPosition.LibraryPosition) -> Bool -> PlayerId.PlayerId -> [OutsideCard.OutsideCard] -> Game.Type.Game [ObjectId.ObjectId]
bringChosen arrival revealIt pid chosen = do
  brought <- bringUnlogged arrival revealIt pid chosen
  Record.recordExiled False (fst arrival) brought
  pure brought

-- `bringChosen` with no exile logged: Setup.exileBeforeShuffling's cards were put
-- there before the game's first turn (CR 103.8), so in no turn.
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

-- CR 400.11 / 701.23j: an object standing for a card a search found outside
-- the game, for a later clause of the same resolution to choose among and move
-- (CR 608.2c) -- Turtles Forever's "then reveal those cards". The card stays
-- out there: the object is in no zone's membership (GameState.outsideCopies,
-- `mintOutside`'s placement) and spends nothing, and GameState.outsideFinds
-- names the card, which a move of the object brings in (`bringFound`).
-- Nothing for a card in a game on hold that is no longer there. A melded or
-- merged main-game permanent is found whole, and a move brings every card of it
-- (CR 713.8, 731.3), as `bringChosen` does a wish's. `mint` draws the id:
-- Game.freshObjectId for a find every seat is shown.
holdFound :: (GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)) -> PlayerId.PlayerId -> OutsideCard.OutsideCard -> Game.Type.Game (Maybe ObjectId.ObjectId)
holdFound mint pid card = do
  gs <- State.get
  let printed = case card of
        OutsideCard.InPool printingId -> Just printingId
        OutsideCard.InAnotherGame outerId -> OutsideObject.printing <$> Map.lookup outerId (GameState.outsideObjects gs)
  Traversable.for printed $ \printingId -> State.state (standIn mint pid printingId card)

-- CR 400.11 / 608.2g: a `standInLone` object for each card `pid` owns outside
-- the game, one per copy, for an offer ranging over them to cast
-- (Parun.Types.OfferCast's outsideTheGame); a cast spends its card
-- (Event.castFromOutside) and `discardOutsideFinds` drops the rest as the
-- resolution ends. Only `pid` is shown them, so their ids are
-- Game.freshHiddenId's, `offerOutside`'s reason. `eligible` admits the cards,
-- so a Commander game offers none (CR 903.11).
holdOwned :: ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game [ObjectId.ObjectId]
holdOwned source pid = do
  gs <- State.get
  let copies = Map.toAscList (outsideOffer (Filter.Type.And []) source pid gs)
  Maybe.catMaybes <$> traverse (State.state . standInLone pid) (Foldable.concatMap (\(card, n) -> List.genericReplicate n card) copies)

-- CR 601.2a / 305.1: a `standIn` for a card `pid` may cast or play from outside
-- the game, its id Game.freshHiddenId's. A main-game card's keeps its identity
-- (Game.representComponent), kept because CR 108.3 states it, as
-- `bringInFrom`'s arrival does; no scenario observes it.
--
-- A melded or merged main-game permanent is not stood in for: it is one object
-- of several cards, and casting or playing moves one card.
-- docs/decisions/whether-a-subgames-play-permission-reaches-a-merged-main-game-permanent.md.
-- Parun.OutsideTheGameSpec's Spawnsire of Ulamog case proves it.
standInLone :: PlayerId.PlayerId -> OutsideCard.OutsideCard -> GameState.GameState -> (Maybe ObjectId.ObjectId, GameState.GameState)
standInLone pid card gs =
  let lone = case card of
        OutsideCard.InPool printingId -> Just (standIn Game.freshHiddenId pid printingId card)
        OutsideCard.InAnotherGame outerId -> case OutsideObject.cards <$> Map.lookup outerId (GameState.outsideObjects gs) of
          Just (one :| []) -> Just (standInComponent Game.freshHiddenId pid card one)
          _ -> Nothing
   in maybe (Nothing, gs) (\stand -> Bifunctor.first Just (stand gs)) lone

-- `standIn` for one card of a main-game object, keeping the card's identity
-- (Game.representComponent).
standInComponent :: (GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)) -> PlayerId.PlayerId -> OutsideCard.OutsideCard -> ComponentCard.ComponentCard -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
standInComponent mint pid card one gs =
  let (oid, g1) = standIn mint pid (ComponentCard.printing one) card gs
   in (oid, g1 {GameState.objects = Map.adjust (Game.representComponent (MergeComponent.OfCard one)) oid (GameState.objects g1)})

-- `holdFound`'s object for one card outside the game, of this printing, its id
-- from `mint`: in `objects`, GameState.outsideCopies and GameState.outsideFinds,
-- in no zone's membership, Object.zone holding `mintOutside`'s placeholder.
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
-- the game (The Holodeck), so the play and cast roads offer them as objects;
-- the copies of one printing are indistinguishable, so one stands for all. Any
-- stand-in left from before is discarded first. `eligible` admits the cards,
-- so a Commander game offers none (CR 903.11).
--
-- Only `pid` is shown them, so their ids are Game.freshHiddenId's: the next
-- object every seat sees takes the id it would have, however many printings
-- their sideboard holds (CR 400.11a). Parun.OutsideTheGameSpec's "CR 400.11a
-- gameplay" case proves it.
--
-- A main-game card's stand-in is its printed card face up, whatever its facing
-- out there: it is played face up, and CR 601.3 asks whether that spell may be
-- cast. `standInLone` makes each, so a melded or merged one has none.
--
-- Beside them, `standInCopies`'s copies for the player's StoredEffects.copyCasts
-- rows.
offerOutside :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
offerOutside pid gs0 = standInCopies pid (offerOwned pid gs0)

-- CR 601.3 / 707.13: one copy outside the game (`mintOutside`) for each of
-- `pid`'s StoredEffects.copyCasts rows, carrying the row's permission so the
-- cast road reads it as any held one (Expiry.openPermissions), and filed in
-- GameState.copyStandIns under the row's stamp, so the cast spends that row
-- (`castFromOutside`) and an uncast copy is discarded with the stand-ins.
standInCopies :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
standInCopies pid gs =
  let held row = ExilePlayPermission.player (ActiveCopyCast.permission row) == pid
      standInRow g row =
        let (oid, g1) = Mint.mintOutside pid (ActiveCopyCast.printing row) g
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
   in case PlayerEffect.outsideGrants pid gs of
        [] -> gs
        source : _ -> Foldable.foldl' offer gs (eligible (Filter.Type.And []) source pid gs)

-- CR 400.11: `discardOutsideFinds`, sparing the stand-in a chosen priority
-- action names.
keepOutsideFind :: Maybe ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
keepOutsideFind kept gs = Foldable.foldl' (flip forgetFound) gs (filter ((/= kept) . Just) (standIns gs))

-- CR 400.11b: a move of an object `holdFound` stands for brings its card in at
-- the zone and end the move names, through `bringChosen`, the road every card
-- from outside the game takes. Nothing leaves a zone, so no departure is
-- logged: Volatile Rift's "put into your hand from your library" does not see
-- it (Parun.OutsideTheGameSpec's Turtles Forever case).
bringFound :: ObjectId.ObjectId -> OutsideCard.OutsideCard -> PlayerId.PlayerId -> Zone.Zone -> LibraryPosition.LibraryPosition -> Game.Type.Game (Seq.Seq ObjectId.ObjectId)
bringFound oid card pid dest position = do
  State.modify' (forgetFound oid)
  Seq.fromList <$> bringChosen (dest, position) False pid [card]

-- CR 400.11: the objects `holdFound` left that no clause brought in, discarded
-- as the resolution ends, their cards still outside the game.
discardOutsideFinds :: GameState.GameState -> GameState.GameState
discardOutsideFinds gs = Foldable.foldl' (flip forgetFound) gs (standIns gs)

-- The objects `holdFound` and `offerOutside` stood in, `standInCopies`'s among
-- them.
standIns :: GameState.GameState -> [ObjectId.ObjectId]
standIns gs = Map.keys (GameState.outsideFinds gs) <> Map.keys (GameState.copyStandIns gs)

-- One `holdFound` or `offerOutside` object, gone.
forgetFound :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
forgetFound oid gs =
  gs
    { GameState.objects = Map.delete oid (GameState.objects gs),
      GameState.outsideCopies = Set.delete oid (GameState.outsideCopies gs),
      GameState.outsideFinds = Map.delete oid (GameState.outsideFinds gs),
      GameState.copyStandIns = Map.delete oid (GameState.copyStandIns gs)
    }

-- CR 400.11c: the cards an answer to Prompt.ChooseFromOutsideTheGame brings in,
-- FILTERED against what was offered. A name the offer did not hold, one past
-- its copies, or one `keep` drops (a FromOutsideTheGame's differentIn) is
-- dropped; past the count, ignored; and an answer naming fewer than the least
-- the instruction must bring is topped up from the first offered that `keep`
-- admits beside what was named.
settleOutside :: ([OutsideCard.OutsideCard] -> [OutsideCard.OutsideCard]) -> Map.Map OutsideCard.OutsideCard Natural.Type.Natural -> Natural.Type.Natural -> Natural.Type.Natural -> [OutsideCard.OutsideCard] -> [OutsideCard.OutsideCard]
settleOutside keep available atLeast atMost answer =
  let step limit (taken, left) card
        | List.genericLength taken >= limit = (taken, left)
        | Map.findWithDefault 0 card left > 0 && keep (taken <> [card]) == taken <> [card] = (taken <> [card], Map.adjust (subtract 1) card left)
        | otherwise = (taken, left)
      (named, rest) = Foldable.foldl' (step atMost) ([], available) answer
      spare = Foldable.concatMap (\(card, n) -> List.genericReplicate n card) (Map.toAscList rest)
   in fst (Foldable.foldl' (step atLeast) (named, rest) spare)

-- CR 400.11b: the zone, and the end of it, an OutsideDestination names. The one
-- place either road into the game reads that field, so a destination cannot mean
-- one thing for a card in the pool and another for one in a game on hold.
--
-- No case on effect identity: the question is which destination a payload
-- carries, not which opcode carried it.
arrivalOf :: OutsideDestination.OutsideDestination -> (Zone.Zone, LibraryPosition.LibraryPosition)
arrivalOf destination = case destination of
  OutsideDestination.Hand -> (Zone.Hand, LibraryPosition.defaultValue)
  OutsideDestination.LibraryTop -> (Zone.Library, LibraryPosition.Top)
  -- Any end: the shuffle `arrivalShuffles` asks for follows.
  OutsideDestination.LibraryShuffled -> (Zone.Library, LibraryPosition.Top)
  OutsideDestination.Exile -> (Zone.Exile, LibraryPosition.defaultValue)

-- CR 701.24a: whether a destination shuffles the library once the cards are in
-- -- Research's "shuffle ... into your library".
arrivalShuffles :: OutsideDestination.OutsideDestination -> Bool
arrivalShuffles destination = case destination of
  OutsideDestination.Hand -> False
  OutsideDestination.LibraryTop -> False
  OutsideDestination.LibraryShuffled -> True
  OutsideDestination.Exile -> False

-- CR 400.11b: take one copy of this printing out of the player's pool and mint
-- the card where the destination says. Split out from `bringInto` above, the half
-- that reveals nothing. CR 707.13's copy takes `mintOutside`
-- instead, since it is minted from nothing rather than spent from a pool. The
-- SPEND is the whole of what it adds over `mintCard`, which Alchemy's conjure
-- reaches with nothing to spend.
bringIn :: (Zone.Zone, LibraryPosition.LibraryPosition) -> PlayerId.PlayerId -> PrintingId.PrintingId -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
bringIn (zone, position) pid printingId gs =
  let (oid, gs1) = Mint.mintCard pid Nothing printingId zone position TapState.Untapped gs
   in (oid, spendFromPool pid printingId gs1)

-- CR 601.3: the StoredEffects.copyCasts row stamped `stamp`, spent by the one
-- cast it allows.
dropCopyCast :: Timestamp.Timestamp -> GameState.GameState -> GameState.GameState
dropCopyCast stamp gs = gs {GameState.stored = (GameState.stored gs) {StoredEffects.copyCasts = filter ((/= stamp) . ActiveCopyCast.timestamp) (StoredEffects.copyCasts (GameState.stored gs))}}

-- CR 400.11b / 730.4a: spend a card `owner` brings in from outside the game:
-- one copy out of their pool (`spendFromPool`), or the entry of a game on hold,
-- dropped and its outer id appended to GameState.broughtIn for the outer frame
-- to apply (`bringInFrom`'s record). Nothing for an entry no longer there.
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
-- pool. One copy, not the entry: CR 100.2a's four-card limit is applied to the
-- combined deck and sideboard (CR 100.4a), so copies of a card are COUNTED and a
-- player who set aside two can be brought the second one later. `bringIn` and
-- Parun.Engine.Setup's CR 315.2 conspiracy choice both spend through it.
spendFromPool :: PlayerId.PlayerId -> PrintingId.PrintingId -> GameState.GameState -> GameState.GameState
spendFromPool pid printingId gs =
  let spend n = if n <= 1 then Nothing else Just (n - 1)
      spent p = p {Player.outsideTheGame = Map.update spend printingId (Player.outsideTheGame p)}
   in gs {GameState.players = Map.adjust spent pid (GameState.players gs)}

-- CR 713.8a / 731.3a: the owner arranges the cards of a melded or merged
-- permanent a library destination receives, written back onto the entry
-- `bringInFrom` then spends, since that half is pure. `arrangeComponents` asks
-- only where there are two cards and the zone is one the rule names. The
-- Raven's Warning's top of a library is the destination that reaches it.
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

-- CR 730.4a: bring in an object from a game that is on hold. The entry is dropped
-- and the OUTER id is appended to GameState.broughtIn, which is the whole record
-- the outer frame needs: this game cannot reach that game's state, and must
-- not (CR 730.1a keeps the two apart while the subgame runs). `Nothing` when
-- the id no longer names an outside entry -- a second wish reaching for a card
-- something already brought in -- mirrors `bringIn`'s own belt-on-braces guard
-- for a spent InPool entry.
--
-- The card arrives FACE UP whatever the entry's facing was, and the entry's
-- printing is what is minted. CR 708.9 has the owner reveal a face-down
-- permanent as it leaves the battlefield, and CR 400.7 makes what arrives here a
-- new object; a wish that reaches a manifested card gets the card, not the 2/2
-- `eligible` offered it as.
--
-- Every card the entry lists arrives, in its order (CR 713.8, CR 731.3): a
-- melded permanent is two cards in the zone the wish names, and CR 713.8c's
-- "finds both cards" is the answer naming both new ids.
bringInFrom :: (Zone.Zone, LibraryPosition.LibraryPosition) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> (Maybe (NonEmpty.NonEmpty ObjectId.ObjectId), GameState.GameState)
bringInFrom (zone, position) pid outerId gs = case Map.lookup outerId (GameState.outsideObjects gs) of
  Nothing -> (Nothing, gs)
  Just entry ->
    let -- CR 108.3: each card keeps the identity it had out there, and the
        -- fresh one stands only where it had none.
        kept card obj = (Game.representComponent (MergeComponent.OfCard card) obj) {Object.identity = Foldable.asum [ComponentCard.identity card, Object.identity obj]}
        mint card (oids, g) =
          let (oid, g1) = Mint.mintCard pid Nothing (ComponentCard.printing card) zone position TapState.Untapped g
           in (oids <> [oid], g1 {GameState.objects = Map.adjust (kept card) oid (GameState.objects g1)})
        (minted, gs1) = Foldable.foldl' (flip mint) ([], gs) (OutsideObject.cards entry)
     in (NonEmpty.nonEmpty minted, spendOutside pid (OutsideCard.InAnotherGame outerId) gs1)
