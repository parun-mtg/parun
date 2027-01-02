{-# LANGUAGE Safe #-}

-- Putting two cards onto the battlefield as one permanent: melded (CR 701.42), or
-- combined into one creature.
module Parun.Engine.Event.Meld where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.EntryRestriction as EntryRestriction
import qualified Parun.Engine.Event.Carry as Carry
import qualified Parun.Engine.Event.Caused as Caused
import qualified Parun.Engine.Event.Copy as Copy
import qualified Parun.Engine.Event.Core as Core
import qualified Parun.Engine.Event.Entry as Entry
import qualified Parun.Engine.Event.Leave as Leave
import qualified Parun.Engine.Event.Library as Library
import qualified Parun.Engine.Event.Merge as Merge
import qualified Parun.Engine.Event.Mint as Mint
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.EntryRefusal as EntryRefusal
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.MeldKind as MeldKind
import qualified Parun.Types.MeldSource as MeldSource
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Relocation as Relocation
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.ShownComponent as ShownComponent
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.Sight as Sight
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- CR 701.42a: meld these cards. Answers the id the melded permanent arrived
-- under, or Nothing where CR 701.42b refuses, which leaves every card where it
-- is (CR 701.42c), and where a redirect takes the entry (CR 614.6).
--
-- ONE permanent enters (CR 713.6), so runEntry runs for it. It is interned from
-- the COMBINED BACK FACE the ability carried (CR 713.5c), face up on its only
-- face.
--
-- The EXILE is the card's own earlier instruction, so a CR 701.42b refusal
-- needs no rollback.
meld :: Settle.Settle -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Card.Type.Card -> TapState.TapState -> Game.Type.Game (Maybe ObjectId.ObjectId)
meld settle controller victims resultCard tapState = do
  gs <- State.get
  case Merge.meldable victims gs of
    -- CR 701.42b/701.42c.
    Nothing -> pure Nothing
    Just (owner, origin, melding) -> do
      -- CR 713.5c: interned, so Game.cardOfSource answers every
      -- characteristic read past here from MeldSource.result.
      resultId <- State.state (Game.intern (Printing.ofCard resultCard))
      let source cards = Source.OfMeld (MeldSource.MkMeldSource {MeldSource.result = resultId, MeldSource.components = cards, MeldSource.kind = MeldKind.Melded})
      -- CR 110.2: the one owner all the cards share, which `meldable` checked.
      enterAsOne settle controller owner origin melding source id tapState

-- "Put them onto the battlefield combined into one creature": the cards among
-- `victims` enter as one permanent with the values Projection.withCombined
-- gives, and one alone enters as itself. Everything the rules say of a merged
-- permanent's components (CR 731) is then said of these.
-- docs/decisions/what-two-creature-cards-combined-into-one-become.md
--
-- The first card named is the topmost component, whose owner owns the permanent
-- (docs/decisions/where-the-cards-of-a-creature-combined-from-two-players-cards-go.md).
combine :: Settle.Settle -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> TapState.TapState -> Game.Type.Game (Maybe ObjectId.ObjectId)
combine settle controller victims tapState = do
  gs <- State.get
  let joining = do
        oid <- victims
        Just object <- [Game.lookupObject oid gs]
        Source.OfCard pid <- [Object.source object]
        -- CR 101.2: a card that can't enter stays where it is, asked of the card
        -- in the zone it is leaving (Grafdigger's Cage's ruling, 2019-07-12).
        -- (data/scenarios/combined-creatures/grafdiggers-cage-leaves-both-cards-in-their-graveyards.json)
        Monad.guard (Object.zone object /= Zone.Battlefield && not (EntryRestriction.prohibited oid (Object.zone object) gs))
        pure (oid, pid, object)
  case joining of
    [] -> pure Nothing
    [(oid, _, _)] -> Seq.lookup 0 <$> Core.changeZoneWithCause settle Nothing (Relocation.plain oid Zone.Battlefield) {Relocation.under = Just controller, Relocation.tapped = tapState}
    first@(_, _, object) : rest -> do
      let owner = Object.owner object
          sides = first :| rest
          -- CR 712.10's face, the one each card would have entered showing.
          shown (oid, _, side) = Game.cardOf oid gs >>= \card -> Card.enteringFace card (Object.face side)
          -- Each side as it is in its zone, folded onto the first.
          fold reading = Foldable.foldl' (flip Projection.withCombined) (reading first) (fmap reading rest)
          front (oid, _, _) = Copy.facedSnapshot oid gs
          -- CR 731.2i: every double-faced card turned over together.
          back (oid, _, _) = Copy.facedSnapshot oid (Game.withFaceTurned oid gs)
          values = fold front
          components cards = Source.OfMerge (NonEmpty.zipWith (\card side -> ShownComponent.MkShownComponent (MergeComponent.OfCard card) (shown side) Facing.FaceUp) cards sides)
          augmenting = case sides of
            one :| [other] -> Projection.augments (front one) (front other) || Projection.augments (front other) (front one)
            _ -> False
      entered <- enterAsOne settle controller owner (Object.zone object) (fmap (\(oid, pid, _) -> (oid, pid)) sides) components (Binding.setMergeCopy values (fold back) Nothing values) tapState
      -- docs/decisions/what-augmenting-a-creature-is.md
      Monad.when augmenting . Foldable.for_ entered $ \new ->
        State.modify' (Record.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Augment new Nothing Nothing [controller] Nothing)))
      pure entered

-- "That card becomes this creature's back face and that back face has
-- nightbound": `joining`, a card off the battlefield, becomes part of `host`,
-- which is a transforming double-faced permanent from then on (Werewhat's
-- ruling). Of a double-faced card `chooser` picks the face, and the other is as
-- though it did not exist. Answers whether it happened.
-- docs/decisions/what-a-card-that-becomes-a-back-face-gives-it.md
--
-- The double-faced card the two make is interned, so the rules for turning over
-- read it as any other, and each face's copiable values are stamped as a
-- double-faced token's are (CR 707.8a): the host's as they are, a copy effect's
-- included, and the card's own. The back face has the front's mana value (CR
-- 202.3b).
becomeBackFace :: PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game Bool
becomeBackFace chooser joining host = do
  gs <- State.get
  let parts = do
        permanent <- Game.lookupObject host gs
        hostCard <- Game.cardOf host gs
        front <- frontOf permanent
        object <- Game.lookupObject joining gs
        pid <- case Object.source object of
          Source.OfCard x -> Just x
          _ -> Nothing
        card <- Game.cardOf joining gs
        Just (permanent, hostCard, front, object, pid, card)
      -- What the permanent is made of before the card joins it, and whether a
      -- token heads it.
      frontOf permanent = case Object.source permanent of
        Source.OfCard pid -> Just (MeldKind.CardBacked, Game.componentCardOf permanent pid :| [])
        Source.OfToken pid -> Just (MeldKind.TokenBacked, Game.componentCardOf permanent pid :| [])
        source -> fmap ((,) MeldKind.CardBacked) (NonEmpty.nonEmpty (Maybe.mapMaybe Game.cardOfComponent (Foldable.toList (Game.componentsOf source))))
  case parts of
    Nothing -> pure False
    Just (permanent, hostCard, (kind, heads), object, pid, card) -> do
      picked <-
        if Card.isDoubleFaced card
          then Game.chooseAmong (\decider who -> Prompt.ChooseHalf decider who joining) chooser (fmap Face.name (NonEmpty.toList (Card.Type.faces card)))
          else pure Nothing
      let front = Card.frontFace hostCard
          chosen = Maybe.fromMaybe (Card.frontFace card) (picked >>= \name -> Card.faceNamed name card)
          nightbound :: Map.Map Keyword.Keyword Natural.Natural -> Map.Map Keyword.Keyword Natural.Natural
          nightbound = Map.insertWith (+) Keyword.Nightbound 1
          -- A face is referred to by its name, so two alike are told apart by
          -- the card's; the stamped values keep the name (Parun.Types.Card).
          apart name = if name == Face.name front then CardName.MkCardName (CardName.unwrap name <> Text.pack " (back face)") else name
          back = chosen {Face.name = apart (Face.name chosen), Face.keywords = nightbound (Face.keywords chosen)}
          facing name board = board {GameState.objects = Map.adjust (\o -> o {Object.face = name}) joining (GameState.objects board)}
          unflipped pc = pc {PC.flipped = Nothing}
          frontValues = unflipped (Copy.facedSnapshot host gs)
          ownValues = unflipped (Copy.facedSnapshot joining (facing (Just (Face.name chosen)) gs))
          backValues = ownValues {PC.keywords = nightbound (PC.keywords ownValues), PC.manaValue = PC.manaValue frontValues}
          joined = (Game.componentCardOf object pid) {ComponentCard.owner = if Object.owner object == Object.owner permanent then Nothing else Just (Object.owner object)}
      resultId <- State.state (Game.intern (Printing.ofCard hostCard {Card.Type.layout = Layout.Transforming, Card.Type.faces = front :| [back]}))
      State.modify' (\g -> Leave.forgetObject g joining)
      stickers <- State.state (Game.restampPlacements (Seq.sortOn StickerPlacement.timestamp (Object.stickers object)))
      State.modify' $ \g ->
        g
          { GameState.objects =
              Map.adjust
                ( \o ->
                    o
                      { Object.source = Source.OfMeld MeldSource.MkMeldSource {MeldSource.result = resultId, MeldSource.components = heads <> (joined :| []), MeldSource.kind = kind},
                        Object.face = Nothing,
                        Object.bindings = Binding.setTurnedCopy (Just backValues) (Binding.setOwnCopy frontValues (Object.bindings o)),
                        Object.stickers = Object.stickers o <> stickers
                      }
                )
                host
                (GameState.objects g)
          }
      Carry.perpetuate joining (Seq.singleton host)
      Carry.keepEnchanted joining (Seq.singleton host)
      pure True

-- CR 713.6: these cards, each with its printing, enter as the one permanent
-- `source` makes of them, `stamp` writing what its bindings say of its values.
-- One entry loop and one entry event, naming every card that left.
enterAsOne :: Settle.Settle -> PlayerId.PlayerId -> PlayerId.PlayerId -> Zone.Zone -> NonEmpty.NonEmpty (ObjectId.ObjectId, PrintingId.PrintingId) -> (NonEmpty.NonEmpty ComponentCard.ComponentCard -> Source.Source) -> (Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName Binding.Type.Binding) -> TapState.TapState -> Game.Type.Game (Maybe ObjectId.ObjectId)
enterAsOne settle controller owner origin melding source stamp tapState = do
  gs <- State.get
  -- CR 701.42a's "single object": the melded cards stop being objects
  -- BEFORE the entry loop, so nothing inside it finds two cards where one
  -- permanent is entering. Each one's CR 608.2h record is filed as it
  -- ceases: the melding ability's own source is one of these cards.
  --
  -- The fold is SEQUENTIAL, so each snapshot is taken against a board the
  -- cards before it have left. Unobservable of a meld: neither half of CR
  -- 713.2's pairs prints an ability that functions from another zone (CR
  -- 113.6).
  State.modify' (\g -> Foldable.foldl' Leave.forgetObject g (fmap fst melding))
  -- CR 108.3: each card as it was, read off `gs`, before forgetObject.
  let componentOf (oid, pid) = case Game.lookupObject oid gs of
        Nothing -> ComponentCard.MkComponentCard pid Nothing Nothing Nothing
        Just x -> (Game.componentCardOf x pid) {ComponentCard.owner = if Object.owner x == owner then Nothing else Just (Object.owner x)}
      cards = fmap componentOf melding
      mkObj ts =
        (Object.new owner (source cards) Zone.Battlefield ts)
          { -- CR 108.3: the first card's identity, read off the board before
            -- Leave.forgetObject; each card's own rides in `cards`.
            Object.identity = ComponentCard.identity (NonEmpty.head cards),
            Object.bindings = stamp Map.empty,
            -- CR 110.2a: the resolving controller, not the owner.
            Object.enteredUnder = Just controller,
            -- CR 110.5b's default unless the melding ability says otherwise.
            Object.tapped = tapState,
            -- CR 713.6; Object.face = Nothing is the interned face.
            Object.facing = Facing.FaceUp,
            -- CR 302.6, 400.7.
            Object.sickness = Sickness.Sick,
            -- CR 123.5a: every melded card's stickers, in timestamp order.
            Object.stickers = Seq.sortOn StickerPlacement.timestamp (foldMap (foldMap Object.stickers . flip Game.lookupObject gs . fst) melding)
          }
  newId <- Mint.placeObject owner mkObj Zone.Battlefield LibraryPosition.defaultValue
  -- CR 613.7k.
  State.modify' (Game.restampStickers newId)
  -- Alchemy's "perpetually", called by hand because this road mints an
  -- incarnation outside changeZoneWithCause. The melded permanent is the CR
  -- 400.7 new object EVERY component became, not the first alone (CR
  -- 713.8e). (data/scenarios/meld/'s perpetual-grant-naming-a-meld-component
  -- cases)
  --
  -- Before runEntry: CR 614.12 reads an entry replacement against the
  -- continuous effects that already apply to the permanent.
  Foldable.traverse_ (\component -> Carry.perpetuate (fst component) (Seq.singleton newId)) melding
  -- Commander enchantment on a card melding, likewise.
  Foldable.traverse_ (\component -> Carry.keepEnchanted (fst component) (Seq.singleton newId)) melding
  -- CR 713.6 / CR 616.1: ONE entry loop, with no simultaneously-entering
  -- sibling to exclude. The object is materialized first, because CR 614.12
  -- asks for the characteristics it would have on the battlefield.
  refusal <- Core.runEntry settle Nothing (Just origin) Nothing Set.empty newId
  case refusal of
    -- CR 614.6: a redirect takes the entry, so the permanent never existed
    -- and each card goes where the redirect says, as one event. A one-use
    -- row the entry loop spent first stays spent. (the cr-614-6 scenarios
    -- under data/scenarios/meld, the Mystic Reflection one for the use)
    Just (EntryRefusal.Diverted zone end shuffles) -> do
      let owners = Set.fromList (Foldable.toList (fmap (Maybe.fromMaybe owner . ComponentCard.owner) cards))
      State.modify' $ \g ->
        gs
          { GameState.stored = (GameState.stored gs) {StoredEffects.replacements = StoredEffects.replacements (GameState.stored g)},
            GameState.scratch = (GameState.scratch gs) {Scratch.heldUses = Scratch.heldUses (GameState.scratch g)}
          }
      asOf <- State.get
      Record.simultaneously . Foldable.for_ melding $ \(oid, _) ->
        Core.changeZoneWithCause settle Nothing (Relocation.plain oid zone) {Relocation.position = end, Relocation.asOf = Just asOf}
      Foldable.for_ shuffles (\cause -> Caused.causedBy cause (Foldable.traverse_ Library.shuffleForEntry owners))
      pure Nothing
    -- CR 731.2b: each card joins the permanent, in order.
    Just (EntryRefusal.Merged host) -> do
      State.put gs
      Nothing <$ Foldable.traverse_ (\(oid, _) -> Merge.stick oid host) melding
    -- CR 101.2 / 614.17d: a "can't enter" effect names the permanent as it
    -- would exist, so nothing has happened and both cards stay where they
    -- are (CR 701.42c). (data/scenarios/planechase's Bad Wolf Bay meld
    -- scenario) The other refusals are rows an entrant prints on itself, and
    -- no meld result or creature card in data/cards prints one.
    Just _ -> Nothing <$ State.put gs
    Nothing -> do
      -- For CR 603.6a, recorded after the entry loop so the snapshot
      -- describes a settled permanent.
      --
      -- EVERY card that left is named, the rest in Moved.otherDepartures: CR
      -- 400.7 gives each its own departure while CR 713.6 makes the entry
      -- one. (Parun.MeldSpec's "CR 701.42a a one-or-more-cards-leave-exile
      -- trigger counts both melded cards")
      placed <- State.get
      let snapshot = Projection.project newId placed
          -- Moved.sightLeaving is read by no look-back here: none reaches a
          -- battlefield destination, so the origin's zone answers.
          entry = (Moved.moved (ZoneChange.MkZoneChange (fst (NonEmpty.head melding)) newId origin Zone.Battlefield) snapshot) {Moved.otherDepartures = Seq.fromList (fmap fst (NonEmpty.tail melding)), Moved.sightLeaving = if Game.isHiddenZone origin then Sight.Unseen else Sight.Seen, Moved.seenArriving = Visibility.seenByEveryone newId placed, Moved.causedBy = Scratch.causing (GameState.scratch placed), Moved.arrived = Projection.objectSnapshot newId placed, Moved.whileActivating = Scratch.activating (GameState.scratch placed), Moved.putBy = fmap Cause.controller (Scratch.causing (GameState.scratch placed))}
      Entry.recordingAlongside settle (State.modify' (Record.recordEvent (GameEvent.Moved entry)))
      pure (Just newId)
