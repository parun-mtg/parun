{-# LANGUAGE Safe #-}

-- CR 702.139: CR 103.2b's pre-game reveal, and CR 116.2g's special action.
--
-- Outside the game is no zone (CR 400.11), so no object stands for the companion
-- and Parun.Engine.Event.Outside.bringChosen is the door rather than a zone
-- change.
module Parun.Engine.Companion where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Ante as Ante
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Conspiracy as Conspiracy
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Outside as Event
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.Companion as Companion
import qualified Parun.Types.CompanionCondition as CompanionCondition
import qualified Parun.Types.CompanionUse as CompanionUse
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.OutsideDestination as OutsideDestination
import qualified Parun.Types.OutsideObject as OutsideObject
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Prompt as Prompt

-- CR 116.2g. Minted here rather than read off Keyword.Companion: the rule fixes
-- this amount for every printing, and the keyword's own payload is the CONDITION
-- rather than a price.
actionCost :: Cost.Type.Cost Keyword.Keyword
actionCost =
  Cost.Type.MkCost
    { Cost.Type.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 3]),
      Cost.Type.components = []
    }

-- CR 702.139a's condition. The PRINTED face: a card outside the game has no
-- object to project (CR 400.11).
conditionOf :: PrintingId.PrintingId -> GameState.GameState -> Maybe (CompanionCondition.CompanionCondition Keyword.Keyword)
conditionOf printingId gs = do
  card <- Game.cardOfPrinting printingId gs
  conditionOn card

-- conditionOf, of a card in no game.
conditionOn :: Card.Type.Card -> Maybe (CompanionCondition.CompanionCondition Keyword.Keyword)
conditionOn = fmap snd . abilityOn

-- The companion ability a card prints.
abilityOn :: Card.Type.Card -> Maybe (CompanionUse.CompanionUse, CompanionCondition.CompanionCondition Keyword.Keyword)
abilityOn card =
  Maybe.listToMaybe
    ( Maybe.mapMaybe
        (\keyword -> case keyword of Keyword.Companion use predicate -> Just (use, predicate); _ -> Nothing)
        (Foldable.toList (Face.keywordSet (Game.resolveFaceFor Nothing card)))
    )

-- CR 702.139a: `met` by this player's starting deck.
--
-- Player.startingDeck and never the library (CR 702.139b): the deck once the
-- sideboard was set aside and before the commander was, not what is left after
-- opening hands.
fulfilled :: CompanionCondition.CompanionCondition Keyword.Keyword -> PlayerId.PlayerId -> GameState.GameState -> Bool
fulfilled condition pid gs =
  let held = maybe Map.empty Player.startingDeck (Map.lookup pid (GameState.players gs))
      deck = Maybe.mapMaybe (\(printingId, n) -> fmap (\printing -> (printing, n)) (Game.printingOf printingId gs)) (Map.toAscList held)
   in met (Filter.contextIn gs (Just pid) Nothing) (Conspiracy.minimumDeckSize pid gs) deck condition

-- CR 702.139a's condition, of a deck and its minimum size, in a game or before
-- one.
--
-- DifferentNames counts a printing held twice as two cards and compares CR
-- 709.4a's names (Card.combinedNames), so a split card shares a name with a
-- card named for either half.
--
-- SharedCardType is vacuously true where the Filter matches no card.
--
-- CardsOverMinimum: the minimum of the game's format (CR 100.2), less what the
-- player's conspiracies take off it, and constructed's sixty (CR 100.2a) in a
-- game under no format, which Yorion, Sky Nomad's ruling of 2020-04-17 calls
-- casual freeform play.
--
-- Matched against the PRINTED face: nothing has changed a characteristic yet,
-- and a commander is already in the command zone (CR 903.6).
met :: Filter.Context -> Natural.Type.Natural -> [(Printing.Printing, Natural.Type.Natural)] -> CompanionCondition.CompanionCondition Keyword.Keyword -> Bool
met context minimum_ held condition =
  let deck = filter (\(_, n) -> n > 0) held
      admits predicate printing = Filter.matches context (Projection.viewOfPrinting printing) predicate
   in case condition of
        CompanionCondition.EachCard predicate -> Foldable.all (admits predicate . fst) deck
        CompanionCondition.DifferentNames predicate ->
          let named =
                Foldable.concat
                  ( do
                      (printing, n) <- deck
                      Monad.guard (admits predicate printing)
                      pure (replicate (Natural.toIntSaturating n) (Card.combinedNames (Printing.card printing)))
                  )
              go seen names = case names of
                [] -> True
                these : rest -> not (Set.null these) && Set.disjoint seen these && go (Set.union seen these) rest
           in go Set.empty named
        CompanionCondition.SharedCardType predicate ->
          case ( do
                   (printing, _) <- deck
                   Monad.guard (admits predicate printing)
                   pure (Filter.cardTypes (Projection.viewOfPrinting printing))
               ) of
            [] -> True
            first : rest -> not (Set.null (Foldable.foldl' Set.intersection first rest))
        CompanionCondition.CardsOverMinimum extra ->
          Foldable.sum (fmap snd deck) >= minimum_ + extra

-- CR 103.2b, in interning order.
--
-- In a subgame, CR 730.4's main-game objects (GameState.outsideObjects) are
-- offered too, but not a FACE-DOWN one, which CR 708.2 leaves no abilities.
revealable :: PlayerId.PlayerId -> GameState.GameState -> [OutsideCard.OutsideCard]
revealable pid gs =
  let pool = maybe Map.empty Player.outsideTheGame (Map.lookup pid (GameState.players gs))
      admits printingId = case conditionOf printingId gs of
        Nothing -> False
        Just condition -> not (barredPrinting printingId) && fulfilled condition pid gs
      -- CR 407.3. A regression fence: no companion prints the ante reminder
      -- (Scryfall o:"playing for ante" o:companion, 2026-10-08, no hit; a
      -- companion printing it would refute this).
      barredPrinting printingId = case Game.cardOfPrinting printingId gs of
        Nothing -> False
        Just card -> Ante.barred (MatchScope.settings (GameState.match gs)) (Game.resolveFaceFor Nothing card)
      fromPool = fmap (OutsideCard.InPool . fst) (filter (\(printingId, n) -> n > 0 && admits printingId) (Map.toAscList pool))
      admitsOuter entry =
        OutsideObject.owner entry == pid
          && not (Facing.isFaceDown (OutsideObject.facing entry))
          && admits (OutsideObject.printing entry)
      fromOuter = fmap (OutsideCard.InAnotherGame . fst) (filter (admitsOuter . snd) (Map.toAscList (GameState.outsideObjects gs)))
   in fromPool <> fromOuter

-- CR 116.2g.
stillOutside :: PlayerId.PlayerId -> OutsideCard.OutsideCard -> GameState.GameState -> Bool
stillOutside pid card gs = case card of
  OutsideCard.InPool printingId ->
    Map.findWithDefault 0 printingId (maybe Map.empty Player.outsideTheGame (Map.lookup pid (GameState.players gs))) > 0
  OutsideCard.InAnotherGame outerId -> Map.member outerId (GameState.outsideObjects gs)

-- CR 103.2b.
--
-- OPTIONAL, so the prompt is raised even for one card. FILTERED, NOT TRUSTED:
-- an answer naming a printing this player may not reveal is read as declining.
--
-- The card is NOT taken out of Player.outsideTheGame; CR 116.2g is what spends
-- it.
reveal :: PlayerId.PlayerId -> Game.Type.Game ()
reveal pid = do
  gs0 <- State.get
  case NonEmpty.nonEmpty (revealable pid gs0) of
    Nothing -> pure ()
    Just offered -> do
      answer <- Game.choose (Prompt.ChooseCompanion (Decide.deciderFor pid gs0) pid offered)
      let chosen = case answer of
            Nothing -> Nothing
            Just card ->
              if Foldable.elem card (NonEmpty.toList offered) then Just card else Nothing
      State.modify' $ \gs ->
        gs
          { GameState.players =
              Map.adjust (\p -> p {Player.companions = foldMap (Seq.singleton . ofCard False) chosen}) pid (GameState.players gs)
          }

-- CR 702.139a: the player's companions whose ability lets them do `use` with
-- the card, each once. One an effect made is always out there, and is for the
-- hand. In a Commander game CR 903.11a's limits apply to the card's coming in
-- (Event.commanderAdmits, CR 702.139d), not to the reveal.
usable :: CompanionUse.CompanionUse -> PlayerId.PlayerId -> GameState.GameState -> [Companion.Companion]
usable use pid gs =
  let printingOf card = case card of
        OutsideCard.InPool printingId -> Just printingId
        OutsideCard.InAnotherGame outerId -> OutsideObject.printing <$> Map.lookup outerId (GameState.outsideObjects gs)
      useOf companion
        | Companion.made companion = Just CompanionUse.PutIntoHand
        | otherwise = do
            printingId <- printingOf (Companion.card companion)
            card <- Game.cardOfPrinting printingId gs
            fst <$> abilityOn card
      open companion =
        not (Companion.taken companion)
          && useOf companion == Just use
          && (Companion.made companion || stillOutside pid (Companion.card companion) gs)
          && Event.commanderAdmits pid (Companion.card companion) gs
   in filter open (Foldable.toList (foldMap Player.companions (Map.lookup pid (GameState.players gs))))

-- CR 702.139a: the player has used this companion, which they do once.
markTaken :: Companion.Companion -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
markTaken companion pid gs =
  let taking x = if x == companion then x {Companion.taken = True} else x
   in gs {GameState.players = Map.adjust (\p -> p {Player.companions = fmap taking (Player.companions p)}) pid (GameState.players gs)}

-- CR 601.3 / 702.139a: as `pid` is asked for a priority action, a companion they
-- may cast from outside the game stands in as an object holding that permission,
-- the same object Event.offerOutside stood in where another permission opens the
-- card too. The cast under it is `markCast`.
-- docs/decisions/what-old-companion-lets-its-player-do.md
offer :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
offer pid before =
  let standing gs companion =
        let card = Companion.card companion
            finds = GameState.outsideFinds gs
            (stand, stood) = case filter (\oid -> Map.lookup oid finds == Just card) (Game.standInsOf pid gs) of
              oid : _ -> (Just oid, gs)
              [] -> Event.standInLone pid card gs
            permission oid = (ExilePlayPermission.defaultValue pid oid) {ExilePlayPermission.verb = PermissionVerb.Cast}
            permitted oid = stood {GameState.objects = Map.adjust (\o -> o {Object.playPermissions = [permission oid]}) oid (GameState.objects stood)}
         in maybe gs permitted stand
   in Foldable.foldl' standing before (usable CompanionUse.Cast pid before)

-- CR 702.139a: `pid` cast the stand-in `oid` under `offer`'s permission, asked
-- of the state `before` the cast.
markCast :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState -> GameState.GameState
markCast pid oid before gs =
  let cast companion = Just (Companion.card companion) == Map.lookup oid (GameState.outsideFinds before)
   in maybe gs (\companion -> markTaken companion pid gs) (Foldable.find cast (usable CompanionUse.Cast pid before))

-- CR 116.2g. The rule leaves implicit that the card is still outside the game: a
-- wish (CR 400.11b) spends the same pool entry or outside object.
--
-- Cost.canPay and NOT Cost.total's CR 601.2f adjustments, a special action
-- being neither a cast nor an activation. The PRIORITY clause has no
-- conjunct: legalActions is asked only of the priority holder.
takeable :: PlayerId.PlayerId -> GameState.GameState -> [Companion.Companion]
takeable pid gs =
  case usable CompanionUse.PutIntoHand pid gs of
    offered@(_ : _)
      | Turn.sorcerySpeedWindow pid gs
          && Cost.canPay (PaymentSubject.ForNeither Nothing ManaNarrowing.none) pid (Bookkeeping.nextObjectId (GameState.bookkeeping gs)) actionCost gs ->
          offered
    _ -> []

-- CR 702.139a: a companion not yet taken.
ofCard :: Bool -> OutsideCard.OutsideCard -> Companion.Companion
ofCard made card = Companion.MkCompanion {Companion.card = card, Companion.made = made, Companion.taken = False}

-- CR 702.139a: these printings join the player's companions, each a card made
-- for it and in no pool of theirs (The Keeper of Kaldra).
add :: PlayerId.PlayerId -> [PrintingId.PrintingId] -> GameState.GameState -> GameState.GameState
add pid printings gs =
  let joined p = p {Player.companions = Player.companions p <> Seq.fromList (fmap (ofCard True . OutsideCard.InPool) printings)}
   in gs {GameState.players = Map.adjust joined pid (GameState.players gs)}

-- CR 116.2g / 702.139a.
--
-- REJECT-NOT-REPAIR, and the payment first: a payment that fails restores the
-- state from before it was attempted and the card stays outside the game.
--
-- There is no source object to name (CR 400.11), so the cost is priced against
-- an id given to no object, whose every lookup answers Nothing. TAKEN off the
-- supply rather than peeked at, unlike takeable's: a mana ability activated to
-- pay this cost may mint an object, which would be given the peeked id.
--
-- Event.bringChosen spends the pool entry, or for a main-game object records CR
-- 730.4a's crossing, so a second action could not find it again (CR 702.139c). A
-- made companion is in no pool, so Event.bringMade spends nothing.
take :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> OutsideCard.OutsideCard -> Game.Type.Game ()
take perform pid card = do
  before <- State.get
  Foldable.for_ (Foldable.find ((== card) . Companion.card) (takeable pid before)) $ \companion -> do
    -- `before` is taken ahead of `freshObjectId`, so CR 734.1's reversal
    -- inside Cost.payAction puts the counter back with the rest.
    noSource <- State.state Game.freshObjectId
    paid <- Cost.payAction perform before (PaymentSubject.ForNeither Nothing ManaNarrowing.none) 0 pid noSource actionCost
    Foldable.for_ paid $ \_ -> do
      -- CR 702.139a names the hand.
      let arrival = Event.arrivalOf OutsideDestination.Hand
      case card of
        OutsideCard.InPool printingId | Companion.made companion -> Event.bringMade arrival pid printingId
        _ -> Monad.void (Event.bringChosen arrival False pid [card])
      State.modify' (markTaken companion pid)
