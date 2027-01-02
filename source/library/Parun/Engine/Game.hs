{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}

module Parun.Engine.Game where

import Control.Monad ((<=<))
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.Class as Trans
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import Data.Sequence (ViewR ((:>)), (<|), (|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.LoopTally as LoopTally
import qualified Parun.Engine.Loyalty as Loyalty
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.NameWords as NameWords
import qualified Parun.Engine.Subtype as Subtype.Engine
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Word64 as Word64
import qualified Parun.Types.AbilityFacts as AbilityFacts
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.ActiveCopy as ActiveCopy
import qualified Parun.Types.ActiveCopyCast as ActiveCopyCast
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackedDuring as AttackedDuring
import qualified Parun.Types.AttackerBlocked as AttackerBlocked
import qualified Parun.Types.AttackerDeclared as AttackerDeclared
import qualified Parun.Types.BecameTapped as BecameTapped
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.BlocksDeclared as BlocksDeclared
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardIdentity as CardIdentity
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.CombatPart as CombatPart
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.CommittedCrime as CommittedCrime
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControlChanged as ControlChanged
import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Departure as Departure
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.Discarded as Discarded
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.EnclosingEvent as EnclosingEvent
import qualified Parun.Types.EnteringTogether as EnteringTogether
import qualified Parun.Types.EntryOrigin as EntryOrigin
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Expended as Expended
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Game as Game
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameExit as GameExit
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.GraveyardOrder as GraveyardOrder
import qualified Parun.Types.History as History
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Instructed as Instructed
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KnownPrintings as KnownPrintings
import qualified Parun.Types.LandPlayed as LandPlayed
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.Links as Links
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LoopTally as LoopTally.Type
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.MeldKind as MeldKind
import qualified Parun.Types.MeldSource as MeldSource
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeInstance as ModeInstance
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.Noted as Noted
import qualified Parun.Types.NumberFloor as NumberFloor
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OwedLoyalty as OwedLoyalty
import qualified Parun.Types.PastTurn as PastTurn
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhasedOut as PhasedOut
import qualified Parun.Types.PlanarDieRolled as PlanarDieRolled
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingFacts as PrintingFacts
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Program as Program
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerated as Regenerated
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.ShownComponent as ShownComponent
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.Status as Status
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.StickerContent as StickerContent
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.StickerSheet as StickerSheet
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.StoredResult as StoredResult
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TappedForMana as TappedForMana
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TextBox as TextBox
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TokenCopy as TokenCopy
import qualified Parun.Types.TokenLot as TokenLot
import qualified Parun.Types.TrackerPlace as TrackerPlace
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnedFaceUp as TurnedFaceUp
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Undoing as Undoing
import qualified Parun.Types.VisitRoll as VisitRoll
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Types.ZonePosition as ZonePosition

-- Ask a player a question and wait for the answer. The ONE way the engine
-- suspends: every prompt goes through here, 'choose' below included.
--
-- Attaches the game the question came from: the interpreter cannot see StateT's
-- state at a suspension. `enclosing` starts empty; Engine.playSubgame pushes
-- onto it from the frame above (CR 730.1a).
ask :: Prompt.Prompt r -> Game.Game r
ask p = do
  gs <- State.get
  Trans.lift (Program.prompt (Asked.MkAsked {Asked.enclosing = [], Asked.game = gs, Asked.prompt = p}))

-- CR 106.4: this player's mana pool. Absent from the map means an empty pool,
-- which is why every reader goes through here rather than through the Map.
poolOf :: PlayerId.PlayerId -> GameState.GameState -> Mana.Mana
poolOf pid gs = Map.findWithDefault (Mana.MkMana []) pid (GameState.manaPool gs)

-- CR 107.14 / 118.3.
energyOf :: PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural
energyOf = playerCountersOf PlayerCounterKind.Energy

-- CR 122.1.
playerCountersOf :: PlayerCounterKind.PlayerCounterKind -> PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural
playerCountersOf kind pid gs =
  maybe 0 (Map.findWithDefault 0 kind . Player.counters) (Map.lookup pid (GameState.players gs))

lookupObject :: ObjectId.ObjectId -> GameState.GameState -> Maybe Object.Object
lookupObject oid gs = Map.lookup oid (GameState.objects gs)

-- | CR 607.2a: the cards in exile in `src`'s `pile`, as a reader named `reader`
-- that came with `acquisition` means it (Binding.isLinkedExile), in ascending
-- id and thus arrival order. THE one sweep of Links.exiledWith's piles.
-- Only cards in exile NOW: one that left is a new object (CR 400.7).
--
-- CR 607.2n's pile is read off Links.exiledBeforeGame for the player `you`,
-- the reading ability's controller, whatever `src` is
-- (data/scenarios/arcane-savant-copies-a-card-its-controller-exiled-before-the-game.json).
linkedPile :: Maybe PlayerId.PlayerId -> Maybe AbilityName.AbilityName -> Acquisition.Acquisition -> ExiledPile.ExiledPile -> ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
linkedPile you reader acquisition pile src gs =
  let linked o = case pile of
        ExiledPile.WithCardsNamed name -> Maybe.isJust you && Map.lookup o (Links.exiledBeforeGame (GameState.links gs)) == Just name && fmap Object.owner (lookupObject o gs) == you
        _ -> maybe False (Binding.isLinkedExile reader acquisition pile src) (Map.lookup o (Links.exiledWith (GameState.links gs)) >>= linkSeenBy src gs)
   in filter linked (Set.toAscList (GameState.exile gs))

-- | CR 607.2a: the cards `src`'s `pile`, read as linkedPile reads it, has ever
-- held, those that have left exile included, whose rows
-- Parun.Engine.LinkReaders.countsOwnExiles keeps. A card exiled twice is two
-- (CR 400.7).
everExiled :: Maybe AbilityName.AbilityName -> Acquisition.Acquisition -> ExiledPile.ExiledPile -> ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
everExiled reader acquisition pile src gs =
  Map.keysSet (Map.filter (maybe False (Binding.isLinkedExile reader acquisition pile src) . linkSeenBy src gs) (Links.exiledWith (GameState.links gs)))

-- | CR 607.1d: Binding.linkAsSeenBy, with the creator an emblem `src` records
-- (Object.creator).
linkSeenBy :: ObjectId.ObjectId -> GameState.GameState -> ExileLink.ExileLink -> Maybe ExileLink.ExileLink
linkSeenBy src gs = Binding.linkAsSeenBy src (lookupObject src gs >>= Object.creator)

-- | CR 707.10: `copy`, a copy of the spell `original`, whose abilities came
-- with `acquired`, refers to the cards exiled to pay for that spell
-- (docs/decisions/whether-a-copy-of-a-spell-has-the-cards-exiled-to-pay-for-it.md).
-- A spell's own link is to such a card alone (Parun.Engine.Cost.linkPaidExiles).
--
-- Unprinted: a permanent spell whose cast trigger exiles a card its permanent
-- refers to, which no cost paid; Parun.EffectLintSpec's "CR 707.10 no card
-- reads its exile pile beside a cast trigger of its own" keeps it out of card
-- data.
sharePaidExiles :: Acquisition.Acquisition -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
sharePaidExiles acquired original copy gs =
  let share link
        | Set.member original (Binding.linkHolders link) && ExileLink.acquisition link == acquired = link {ExileLink.copies = Set.insert copy (ExileLink.copies link)}
        | otherwise = link
   in gs {GameState.links = (GameState.links gs) {Links.exiledWith = fmap share (Links.exiledWith (GameState.links gs))}}

-- | CR 607.2d: `card` becomes the one chosen card among `pile`, cards in
-- exile linked to one source, whose earlier choice ends; Nothing leaves none
-- chosen.
markChosenExile :: Set.Set ObjectId.ObjectId -> Maybe ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
markChosenExile pile card gs =
  let mark o link = if Set.member o pile then link {ExileLink.chosen = Just o == card} else link
   in gs {GameState.links = (GameState.links gs) {Links.exiledWith = Map.mapWithKey mark (Links.exiledWith (GameState.links gs))}}

-- | CR 607.2a / 613.7d: the LAST of these cards to have been exiled, the one
-- with the latest timestamp. CR 713.8b and 731.3b let the exiler order two
-- cards exiled at once, and Parun.Engine.Event.Core.changeZoneWithCause stamps
-- the cards by that order, so the latest stamp is "last" there too.
lastExiled :: [ObjectId.ObjectId] -> GameState.GameState -> Maybe ObjectId.ObjectId
lastExiled cards gs =
  fmap
    snd
    ( Maybe.listToMaybe
        ( List.sortOn
            Ord.Down
            ( do
                o <- cards
                Just obj <- [lookupObject o gs]
                pure (Object.timestamp obj, o)
            )
        )
    )

-- CR 400.1 / 400.11: the zone an object is in, Nothing for an id naming no
-- object and for one outside the game (GameState.outsideCopies). The zone read
-- on CR 601.2a's offer and cast road, where a CR 707.13 copy's Object.zone is a
-- placeholder.
zoneOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Zone.Zone
zoneOf oid gs
  | Set.member oid (GameState.outsideCopies gs) = Nothing
  | otherwise = fmap Object.zone (lookupObject oid gs)

-- CR 400.11: the objects Parun.Engine.Event.Outside.offerOutside stood in for the cards
-- `pid` owns outside the game, and for the copies a StoredEffects.copyCasts row
-- lets them cast, which a priority action may play or cast.
standInsOf :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
standInsOf pid gs = filter (\oid -> fmap Object.owner (lookupObject oid gs) == Just pid) (Map.keys (GameState.outsideFinds gs) <> Map.keys (GameState.copyStandIns gs))

-- CR 601.3: the StoredEffects.copyCasts row a copy Parun.Engine.Event.Outside.offerOutside
-- stood in for (GameState.copyStandIns) permits; Nothing for any other object
-- and for a row no longer stored.
copyCastOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe ActiveCopyCast.ActiveCopyCast
copyCastOf oid gs = do
  stamp <- Map.lookup oid (GameState.copyStandIns gs)
  Foldable.find ((== stamp) . ActiveCopyCast.timestamp) (StoredEffects.copyCasts (GameState.stored gs))

-- CR 601.2a / 400.11: the origin of a cast out of what `zoneOf` answered for
-- the card being cast, no zone being outside the game.
castOrigin :: Maybe Zone.Zone -> CastOrigin.CastOrigin
castOrigin = maybe CastOrigin.OutsideTheGame CastOrigin.FromZone

-- CR 601.2a: is this object the card whose cast is being PROPOSED right now?
-- The card is on the stack before CR 601.2h pays, so no pool a payability gate
-- reads may count it.
--
-- Read off the STAMP: Parun.Engine.Cast.asProposed writes castFrom one step
-- ahead of the move, so a stamp naming the zone the object is STILL IN means
-- exactly this. After the move the zone is Stack, and CR 400.7 clears the field
-- on every other arrival. An activation stamps nothing: CR 602.2a's source
-- stays a legal candidate for its own cost.
-- (data/scenarios/cost's "CR 118.3 one fuel card in hand is one activation, and
-- {B}{B} does not pay {4}").
beingCast :: GameState.GameState -> ObjectId.ObjectId -> Bool
beingCast gs candidate = case lookupObject candidate gs of
  Nothing -> False
  Just object -> Object.castFrom object == Just (CastOrigin.FromZone (Object.zone object))

-- CR 121.8: a card drawn while a spell is being cast or an ability activated,
-- still in the hand it was drawn into, and so kept face down there with no
-- characteristics. The zone is asked too, so a card that leaves the hand leaves
-- the mark behind with its old id (CR 400.7).
--
-- Who may look at it (CR 708.5) is Parun.Engine.Visibility.sees.
keptFaceDown :: ObjectId.ObjectId -> GameState.GameState -> Bool
keptFaceDown oid gs =
  maybe False (Map.member oid) (Scratch.keptFaceDown (GameState.scratch gs))
    && fmap Object.zone (lookupObject oid gs) == Just Zone.Hand

-- CR 601.2a's move, as far as a board condition can see it: the state a cast
-- gate was handed, with every object `beingCast` taken out of the zone it is
-- leaving. The same state wherever nothing is stamped.
--
-- NOT put on TurnRegisters.stack: no mana ability prints a rider reading the
-- stack beyond CR 307.5's, which ActivationRestriction.needsEmptyStack owns.
withoutBeingCast :: GameState.GameState -> GameState.GameState
withoutBeingCast gs =
  Map.foldrWithKey
    (\oid object acc -> if Object.castFrom object == Just (CastOrigin.FromZone (Object.zone object)) then removeFromZones oid acc else acc)
    gs
    (GameState.objects gs)

-- CR 601.2a / 601.2f: a card whose cast is being proposed (beingCast) is still
-- in its old zone on a gate's board, but its total is determined with it on the
-- stack under its caster (CR 112.2), so its abilities are projected there
-- (data/scenarios/cost's "CR 601.2f undaunted the graveyard card lost applies to
-- the spell"). Every other board is returned unchanged.
asSpell :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
asSpell pid oid gs
  | beingCast gs oid =
      let moved = withoutBeingCast gs
          turn = GameState.turn moved
       in moved
            { GameState.objects = Map.adjust (\o -> o {Object.zone = Zone.Stack, Object.enteredUnder = Just pid}) oid (GameState.objects moved),
              GameState.turn = turn {TurnRegisters.stack = oid : TurnRegisters.stack turn}
            }
  | otherwise = gs

-- CR 109.5: the board with `pid` the would-be controller of a card they would
-- cast, which is still where it lies (the scenarios
-- a-stolen-crashing-tide-has-*).
underCaster :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
underCaster pid oid gs = case lookupObject oid gs of
  Just object
    | Maybe.fromMaybe (Object.owner object) (Object.enteredUnder object) /= pid ->
        gs {GameState.objects = Map.insert oid object {Object.enteredUnder = Just pid} (GameState.objects gs)}
  _ -> gs

objectCount :: GameState.GameState -> Int
objectCount gs = Map.size (GameState.objects gs)

freshObjectId :: GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
freshObjectId gs =
  let ObjectId.MkObjectId n = Bookkeeping.nextObjectId (GameState.bookkeeping gs)
   in (ObjectId.MkObjectId n, gs {GameState.bookkeeping = (GameState.bookkeeping gs) {Bookkeeping.nextObjectId = ObjectId.MkObjectId (n + 1)}})

-- An id for an object only one seat is shown, drawn above every id
-- `freshObjectId` will mint and past the highest such id live, so how many
-- there are moves no id another seat sees.
freshHiddenId :: GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
freshHiddenId gs = case Map.lookupMax (GameState.objects gs) of
  Just (ObjectId.MkObjectId n, _) | n >= hiddenIdFloor -> (ObjectId.MkObjectId (n + 1), gs)
  _ -> (ObjectId.MkObjectId hiddenIdFloor, gs)

-- `freshHiddenId`'s least id: 2^52, under 2^53 so a client reading ids as
-- doubles still tells them apart.
hiddenIdFloor :: Word.Word64
hiddenIdFloor = 2 ^ (52 :: Int)

freshTimestamp :: GameState.GameState -> (Timestamp.Timestamp, GameState.GameState)
freshTimestamp gs =
  let Timestamp.MkTimestamp n = Bookkeeping.nextTimestamp (GameState.bookkeeping gs)
   in (Timestamp.MkTimestamp n, gs {GameState.bookkeeping = (GameState.bookkeeping gs) {Bookkeeping.nextTimestamp = Timestamp.MkTimestamp (n + 1)}})

-- CR 613.7k. Called right after the object is stamped, so nothing is minted in
-- between.
restampStickers :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
restampStickers oid gs = case lookupObject oid gs of
  Nothing -> gs
  Just obj ->
    let (restamped, stamped) = restampPlacements (Object.stickers obj) gs
     in stamped {GameState.objects = Map.adjust (\o -> o {Object.stickers = restamped}) oid (GameState.objects stamped)}

-- | CR 613.7k, in their order.
restampPlacements :: Seq.Seq StickerPlacement.StickerPlacement -> GameState.GameState -> (Seq.Seq StickerPlacement.StickerPlacement, GameState.GameState)
restampPlacements placements gs =
  let step (acc, g) placement =
        let (ts, g') = freshTimestamp g
         in (acc |> placement {StickerPlacement.timestamp = ts}, g')
   in Foldable.foldl' step (Seq.empty, gs) placements

-- | CR 123.2.
stickerSheetOf :: StickerRef.StickerRef -> GameState.GameState -> Maybe StickerSheet.StickerSheet
stickerSheetOf ref gs = do
  player <- Map.lookup (StickerRef.owner ref) (GameState.players gs)
  slot <- Natural.toInt (StickerRef.sheet ref)
  Seq.lookup slot (Player.stickerSheets player)

-- | CR 123.1: what each of these stickers says, oldest first, skipping any its
-- sheet does not print.
stickerContents :: Seq.Seq StickerPlacement.StickerPlacement -> GameState.GameState -> Seq.Seq StickerContent.StickerContent
stickerContents placements gs = Seq.fromList (Maybe.mapMaybe (\p -> stickerContent (StickerPlacement.sticker p) gs) (Foldable.toList placements))

-- | CR 123.1, oldest first; none for an id naming no object.
stickersOn :: ObjectId.ObjectId -> GameState.GameState -> Seq.Seq StickerContent.StickerContent
stickersOn oid gs = foldMap (\o -> stickerContents (Object.stickers o) gs) (lookupObject oid gs)

-- | CR 123.2 / 123.6-123.9.
stickerContent :: StickerRef.StickerRef -> GameState.GameState -> Maybe StickerContent.StickerContent
stickerContent ref gs = do
  sheet <- stickerSheetOf ref gs
  sheetContent sheet (StickerRef.kind ref) (StickerRef.index ref)

-- | CR 123.3a: the sticker of that kind at that position on the sheet, if the
-- sheet prints one.
sheetContent :: StickerSheet.StickerSheet -> StickerKind.StickerKind -> Natural.Type.Natural -> Maybe StickerContent.StickerContent
sheetContent sheet kind index = do
  i <- Natural.toInt index
  case kind of
    StickerKind.Name -> StickerContent.Name <$> Seq.lookup i (StickerSheet.names sheet)
    StickerKind.Ability -> StickerContent.Ability <$> Seq.lookup i (StickerSheet.abilities sheet)
    StickerKind.PowerToughness -> StickerContent.PowerToughness <$> Seq.lookup i (StickerSheet.powerToughness sheet)
    StickerKind.Art -> StickerContent.Art <$ Monad.guard (index < StickerSheet.art sheet)

-- CR 111.2 / 707.2: the token a lot mints, with the copied permanent's copiable
-- values in the layer-1 snapshot where the lot is a copy. Stamped at the mint,
-- not after the entry loop: CR 614.12 asks for the characteristics it would have
-- on the battlefield. The creation's own status (CR 110.5b) is the caller's. A
-- double-faced copy shows the face its original showed, and its other face is
-- stamped beside it (CR 707.8a) for `turnedObject` to swap in.
tokenOfLot :: PlayerId.PlayerId -> PrintingId.PrintingId -> TokenLot.TokenLot -> Timestamp.Timestamp -> Object.Object
tokenOfLot owner printing lot ts =
  (Object.new owner (Source.OfToken printing) Zone.Battlefield ts)
    { Object.bindings = maybe Map.empty (\copied -> Binding.setTurnedCopy (TokenCopy.turned copied) (Binding.setOwnCopy (TokenCopy.values copied) Map.empty)) (TokenLot.copy lot),
      Object.face = TokenCopy.face =<< TokenLot.copy lot,
      Object.die = TokenLot.die lot
    }

-- The permanents that ARE a die (Object.die), in id order: what "reroll any
-- die" reaches outside a roll (Pippa, Duchess of Dice's rulings).
diceOnBattlefield :: GameState.GameState -> [ObjectId.ObjectId]
diceOnBattlefield gs = do
  oid <- Set.toAscList (GameState.battlefield gs)
  Just obj <- [lookupObject oid gs]
  Monad.guard (Maybe.isJust (Object.die obj))
  pure oid

freshPrintingId :: GameState.GameState -> (PrintingId.PrintingId, GameState.GameState)
freshPrintingId gs =
  let PrintingId.MkPrintingId n = Bookkeeping.nextPrintingId (GameState.bookkeeping gs)
   in (PrintingId.MkPrintingId n, gs {GameState.bookkeeping = (GameState.bookkeeping gs) {Bookkeeping.nextPrintingId = PrintingId.MkPrintingId (n + 1)}})

-- Put a printing in the table and answer with the id that names it. The ONLY
-- way to obtain a PrintingId, which makes a dangling one unconstructible.
--
-- IDEMPOTENT, so a caller may intern wherever it is convenient and the table is
-- bounded by DISTINCT printings. The cost is a deep Ord Card per intern, never
-- on a read.
intern :: Printing.Printing -> GameState.GameState -> (PrintingId.PrintingId, GameState.GameState)
intern printing gs = case Map.lookup printing (Bookkeeping.printingIds (GameState.bookkeeping gs)) of
  Just pid -> (pid, gs)
  Nothing ->
    let (pid, gs1) = freshPrintingId gs
     in ( pid,
          gs1
            { GameState.bookkeeping =
                (GameState.bookkeeping gs1)
                  { Bookkeeping.printings = KnownPrintings.fromMap (Map.insert pid printing (KnownPrintings.byId (Bookkeeping.printings (GameState.bookkeeping gs1)))),
                    Bookkeeping.printingIds = Map.insert printing pid (Bookkeeping.printingIds (GameState.bookkeeping gs1))
                  }
            }
        )

printingOf :: PrintingId.PrintingId -> GameState.GameState -> Maybe Printing.Printing
printingOf pid gs = Map.lookup pid (KnownPrintings.byId (Bookkeeping.printings (GameState.bookkeeping gs)))

-- The PRINTING behind an object. Enumerated rather than delegated to
-- printingIdOfSource below, which allocates on the layer fold's hot path. No
-- wildcard arm, so -Werror reports both sites when a card-shaped Source
-- constructor is added.
printingOfObject :: ObjectId.ObjectId -> GameState.GameState -> Maybe Printing.Printing
printingOfObject oid gs = case fmap Object.source (lookupObject oid gs) of
  Nothing -> Nothing
  Just (Source.OfCard pid) -> printingOf pid gs
  -- CR 713.5c: the combined back face.
  Just (Source.OfMeld meld) -> printingOf (MeldSource.result meld) gs
  -- CR 731.2a: only the topmost component's characteristics.
  Just (Source.OfMerge components) -> printingOf (printingOfComponent (ShownComponent.component (NonEmpty.head components))) gs
  Just (Source.OfToken pid) -> printingOf pid gs
  Just (Source.OfAbility _) -> Nothing
  Just (Source.OfTrigger _) -> Nothing
  Just (Source.OfEmblem pid) -> printingOf pid gs
  Just (Source.OfSpellCopy pid) -> printingOf pid gs
  -- CR 723.3c's interned prepare spell, or CR 707.12's copied card's own.
  Just (Source.OfCardCopy pid) -> printingOf pid gs
  Just (Source.OfInherentTrigger _) -> Nothing

-- | CR 718.2 / 901.3 / 904.3: every player's supplementary deck of this kind.
sideDecksOf :: SideDeck.SideDeck -> GameState.GameState -> Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId)
sideDecksOf kind gs = Map.findWithDefault Map.empty kind (GameState.sideDecks gs)

-- | CR 100.2d / 730.2a: every card in every player's Attraction (CR 718.2),
-- Contraption (the Unstable FAQ), planar (CR 901.3) and scheme (CR 904.3) deck.
supplementaryDeckIds :: GameState.GameState -> Set.Set ObjectId.ObjectId
supplementaryDeckIds gs =
  Set.fromList (foldMap (foldMap Foldable.toList) (GameState.sideDecks gs))

-- | Top first.
sideDeckOf :: SideDeck.SideDeck -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
sideDeckOf kind pid gs = foldMap Foldable.toList (Map.lookup pid (sideDecksOf kind gs))

-- | Rewrite every player's supplementary deck of this kind, dropping the kind
-- once nobody holds one.
overSideDecks :: SideDeck.SideDeck -> (Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId) -> Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId)) -> GameState.GameState -> GameState.GameState
overSideDecks kind f gs =
  let rewritten = f (sideDecksOf kind gs)
   in gs {GameState.sideDecks = if Map.null rewritten then Map.delete kind (GameState.sideDecks gs) else Map.insert kind rewritten (GameState.sideDecks gs)}

blankBookkeeping :: Bookkeeping.Bookkeeping
blankBookkeeping =
  Bookkeeping.MkBookkeeping
    { Bookkeeping.nextObjectId = ObjectId.MkObjectId 0,
      Bookkeeping.nextPrintingId = PrintingId.MkPrintingId 0,
      Bookkeeping.nextTimestamp = Timestamp.MkTimestamp 0,
      Bookkeeping.nextEventGroup = EventGroup.first,
      Bookkeeping.eventGroupDepth = 0,
      Bookkeeping.printings = KnownPrintings.empty,
      Bookkeeping.printingIds = Map.empty,
      Bookkeeping.lookedUp = Set.empty,
      Bookkeeping.referenceNames = Map.empty,
      Bookkeeping.referenceCards = Map.empty,
      Bookkeeping.sinceQuestion = LoopTally.Type.empty,
      Bookkeeping.sinceChoice = LoopTally.Type.empty,
      Bookkeeping.repeatPicks = Nothing,
      Bookkeeping.undone = Map.empty,
      Bookkeeping.drawnModes = Map.empty,
      Bookkeeping.drawnTargets = Map.empty,
      Bookkeeping.fellShort = 0,
      Bookkeeping.drawingFromBottom = False,
      Bookkeeping.loopGroups = Map.empty,
      Bookkeeping.turnOrderReversedByStatic = False,
      Bookkeeping.librariesTurnedOver = Set.empty
    }

blankSnapshots :: Snapshots.Snapshots GameState.GameState
blankSnapshots =
  Snapshots.MkSnapshots
    { Snapshots.lastKnown = Map.empty,
      Snapshots.departedHoldings = Map.empty,
      Snapshots.stackArchive = Map.empty,
      Snapshots.battlefieldWhenTriggered = Map.empty,
      Snapshots.boardAfterEvent = Map.empty,
      Snapshots.boardBeforeEvent = Map.empty,
      Snapshots.controlSample = Map.empty,
      Snapshots.boardAtControlSample = Nothing,
      Snapshots.controlBarred = Map.empty,
      Snapshots.heldBoards = [],
      Snapshots.boardAsCast = Map.empty,
      Snapshots.enclosingEvent = Nothing,
      Snapshots.boardAsEntryBegan = Nothing,
      Snapshots.unbegunRows = Nothing,
      Snapshots.waitingPeriods = Map.empty,
      Snapshots.handSights = Map.empty
    }

blankScratch :: Scratch.Scratch
blankScratch =
  Scratch.MkScratch
    { Scratch.enteringTogether = Nothing,
      Scratch.arrivals = Nothing,
      Scratch.owedDraws = Nothing,
      Scratch.payingOnResolution = False,
      Scratch.causing = Nothing,
      Scratch.rollCause = Nothing,
      Scratch.payingFor = Nothing,
      Scratch.removing = Nothing,
      Scratch.contested = Map.empty,
      Scratch.ambientAmounts = Map.empty,
      Scratch.enteringBeside = Set.empty,
      Scratch.enteringSubjects = Map.empty,
      Scratch.enteringSpells = Map.empty,
      Scratch.enteredFrom = Map.empty,
      Scratch.enteringPutters = Map.empty,
      Scratch.putting = Nothing,
      Scratch.merging = Map.empty,
      Scratch.enteringPending = Map.empty,
      Scratch.enteringSince = Nothing,
      Scratch.deferredLots = Nothing,
      Scratch.heldUses = Set.empty,
      Scratch.refusedEntries = Nothing,
      Scratch.enteringCounters = Map.empty,
      Scratch.copyExceptionCounters = Map.empty,
      Scratch.owedLoyalty = Seq.empty,
      Scratch.keptFaceDown = Nothing,
      Scratch.announcedTops = Nothing,
      Scratch.actionTops = Nothing,
      Scratch.loopPicks = Nothing,
      Scratch.choosingLoops = Set.empty,
      Scratch.loopPool = Nothing,
      Scratch.throwing = [],
      Scratch.thrownBeside = Seq.empty,
      Scratch.thrownFor = Nothing,
      Scratch.rerolling = Set.empty,
      Scratch.subgame = Nothing,
      Scratch.pendingShuffles = Seq.empty,
      Scratch.openSearches = Seq.empty,
      Scratch.offeredTargets = Nothing,
      Scratch.activating = [],
      Scratch.casting = [],
      Scratch.mustCast = Set.empty,
      Scratch.replacementAcquisitions = Map.empty,
      Scratch.substituting = Map.empty,
      Scratch.spentReplacements = Set.empty,
      Scratch.bracketsAroundReplacement = 0,
      Scratch.manaFrame = Nothing
    }

-- | The loyalty this permanent gained less what it lost, its permanents not yet
-- created or sacrificed (Scratch.owedLoyalty).
owedLoyaltyOf :: ObjectId.ObjectId -> GameState.GameState -> Integer
owedLoyaltyOf oid gs = Foldable.sum (fmap OwedLoyalty.change (Seq.filter ((== oid) . OwedLoyalty.planeswalker) (Scratch.owedLoyalty (GameState.scratch gs))))

-- | CR 702.55b: is this permanent haunted, by a card still in exile (Kaya,
-- Ghost Haunter's 2019-11-12 rulings)?
isHaunted :: ObjectId.ObjectId -> GameState.GameState -> Bool
isHaunted oid gs =
  Set.member oid (GameState.battlefield gs)
    && Foldable.elem oid (Map.restrictKeys (Links.haunting (GameState.links gs)) (GameState.exile gs))

blankLinks :: Links.Links
blankLinks =
  Links.MkLinks
    { Links.movedUntil = Map.empty,
      Links.haunting = Map.empty,
      Links.encoded = Map.empty,
      Links.hostedAt = Map.empty,
      Links.phasedOutWith = Map.empty,
      Links.exiledWith = Map.empty,
      Links.enteredWith = Map.empty,
      Links.counteredWith = Map.empty,
      Links.exilePiles = Map.empty,
      Links.exiledBeforeGame = Map.empty,
      Links.notes = Map.empty,
      Links.notedCards = Map.empty,
      Links.namedCopyChoices = Map.empty,
      Links.cardsPlayed = Map.empty,
      Links.damagePreventedBy = Map.empty
    }

blankHistory :: History.History
blankHistory =
  History.MkHistory
    { History.pastTurns = Seq.empty,
      History.expiredLastTurns = Set.empty,
      History.triggeredThisGame = Seq.empty,
      History.resolvedNames = Map.empty,
      History.endedGames = Map.empty
    }

overTurn :: (TurnRegisters.TurnRegisters -> TurnRegisters.TurnRegisters) -> GameState.GameState -> GameState.GameState
overTurn f gs = gs {GameState.turn = f (GameState.turn gs)}

-- | CR 807.5b: run `body` as the casting, activation, placement or resolution
-- of an object on the worked turn's stack, noting the groups of the events it
-- logs there in TurnRegisters.stackCaused. Grand Melee only, the one variant
-- with several stacks.
byStackObject :: Game.Game a -> Game.Game a
byStackObject body = do
  begun <- State.gets (Seq.length . TurnRegisters.events . GameState.turn)
  result <- body
  State.modify' $ \gs ->
    if GameSettings.grandMelee (MatchScope.settings (GameState.match gs))
      then
        let logged = Seq.drop begun (TurnRegisters.events (GameState.turn gs))
         in overTurn (\t -> t {TurnRegisters.stackCaused = Foldable.foldr (Set.insert . LoggedEvent.group) (TurnRegisters.stackCaused t) logged}) gs
      else gs
  pure result

overBookkeeping :: (Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping) -> GameState.GameState -> GameState.GameState
overBookkeeping f gs = gs {GameState.bookkeeping = f (GameState.bookkeeping gs)}

-- | CR 103.3a. A player with none is not asked: there is nothing to shuffle.
shuffleSideDeck :: SideDeck.SideDeck -> PlayerId.PlayerId -> Game.Game ()
shuffleSideDeck kind pid = do
  gs <- State.get
  let ids = sideDeckOf kind pid gs
  Monad.unless (Foldable.null ids) $ do
    answer <- ask (Prompt.Shuffle ids)
    let shuffled = honourShuffle ids answer
    State.modify' (overSideDecks kind (Map.insert pid (Seq.fromList shuffled)))

-- | CR 718.1: the numbers lit up on this object's card, empty for anything that
-- is not a card. The PHYSICAL card's printing, never the projection: CR 109.3
-- makes the lights no characteristic, so a copy of an Attraction lights nothing.
lightsOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set Natural.Type.Natural
lightsOf oid gs = case fmap Object.source (lookupObject oid gs) of
  Just (Source.OfCard pid) -> foldMap Printing.lights (printingOf pid gs)
  _ -> Set.empty

-- | CR 718.1 / 718.6 and the Unstable FAQ: the supplementary deck this
-- object's card back belongs to, Nothing for a traditional back or for no card.
-- The printed type line is the answer and the projection is not, the back being
-- the physical card's.
sideDeckBack :: ObjectId.ObjectId -> GameState.GameState -> Maybe SideDeck.SideDeck
sideDeckBack oid gs = case fmap Object.source (lookupObject oid gs) of
  Just (Source.OfCard pid) -> sideDeckBackOf . Printing.card =<< printingOf pid gs
  _ -> Nothing

sideDeckBackOf :: Card.Type.Card -> Maybe SideDeck.SideDeck
sideDeckBackOf card =
  let printed subtype = Foldable.any (Foldable.elem subtype . TypeLine.subtypes . Face.typeLine) (Card.Type.faces card)
   in Maybe.listToMaybe
        (fmap snd (filter (\(subtype, _) -> printed subtype) [(Subtype.Listed ListedSubtype.Attraction, SideDeck.Attraction), (Subtype.Listed ListedSubtype.Contraption, SideDeck.Contraption)]))

-- | CR 108.2a: is this a nontraditional card? A card type CR 309.1, 311.1,
-- 312.1, 313.1 and 314.1 see only on one, or a supplementary deck's back.
isNontraditional :: Card.Type.Card -> Bool
isNontraditional card =
  let nontraditional = Set.fromList [CardType.Dungeon, CardType.Plane, CardType.Phenomenon, CardType.Vanguard, CardType.Scheme]
   in Maybe.isJust (sideDeckBackOf card) || not (Foldable.all (Set.disjoint nontraditional . TypeLine.types . Face.typeLine) (Card.Type.faces card))

-- Reject-not-repair: anything but a permutation of the offered indices leaves
-- the canonical order standing rather than dropping or duplicating an entry.
-- Prompt.Shuffle answers with object ids and goes through honourShuffle instead.
permute :: [a] -> [Natural.Type.Natural] -> [a]
permute xs order =
  let canonical :: [Natural.Type.Natural]
      canonical = zipWith const [0 ..] xs
      at i = case List.genericDrop i xs of
        h : _ -> Just h
        [] -> Nothing
   in if List.sort order == canonical
        then Maybe.mapMaybe at order
        else xs

-- Ask a player something they could have answered more than one way, and record
-- that they were asked (Bookkeeping.sinceQuestion). Being asked this is the
-- engine's whole definition of CR 104.4b's optional action, so a prompt site
-- that bypassed it would make a loop containing it look mandatory.
--
-- Some prompts are deliberately asked with a bare 'ask' instead:
--
-- - Prompt.Concede, because CR 104.3a lets a player concede at any time: if
--   conceding counted, no loop would ever be mandatory.
-- - Prompt.ChooseAction when Pass is the only legal action, since passing is
--   not a decision. Engine.priorityLoop makes that call.
-- - Prompt.Shuffle, Prompt.RollDie, Prompt.FlipCoin and the Prompt.Random*
--   family, which ask for RANDOMNESS rather than a choice (CR 701.9b).
--   Prompt.CallCoin is NOT among them: CR 705.2's call is a choice.
--
-- Three prompts come through here and yet offer no optional action, since the
-- rules require the order they ask for (CR 603.3b, 613.7m, 401.4): they restart
-- only Bookkeeping.sinceQuestion, so a loop asking nothing else is still a
-- draw, at a higher limit.
-- docs/decisions/when-a-game-running-by-itself-is-a-mandatory-loop.md.
--
-- Written once the question is ANSWERED, so a replay stopped at any prompt of
-- one decision holds the same state (Parun.RecordSpec's "a game cut short
-- replays to where it stopped").
choose :: Prompt.Prompt a -> Game.Game a
choose p = flip chooseRestarting p . const $ case p of
  Prompt.OrderTriggers {} -> LoopTally.restartOrdered
  Prompt.OrderTimestamps {} -> LoopTally.restartOrdered
  Prompt.ArrangeLibraryArrivals {} -> LoopTally.restartOrdered
  _ -> LoopTally.restart

-- | `choose`, where the answer decides what restarts: an "unless" payment is an
-- optional action only once it is made (CR 733.6,
-- Parun.Engine.Resolve.Common.payGateAgreed).
chooseRestarting :: (a -> Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping) -> Prompt.Prompt a -> Game.Game a
chooseRestarting restarting p = do
  answer <- ask p
  State.modify' (overBookkeeping (restarting answer))
  pure answer

-- | Puts back an earlier state, except that what a player was asked since still
-- counts (CR 104.4b).
rollBackTo :: GameState.GameState -> Game.Game ()
rollBackTo before = State.modify' (\live -> overBookkeeping (LoopTally.carriedFrom (GameState.bookkeeping live)) before)

-- | CR 734.1: notes why `pid`'s action at priority or combat declaration was
-- reversed, once the reversal has put back the state the action began in
-- (Bookkeeping.undone).
noteUndoing :: PlayerId.PlayerId -> Undoing.Undoing -> Game.Game ()
noteUndoing pid why = State.modify' (\gs -> gs {GameState.bookkeeping = (GameState.bookkeeping gs) {Bookkeeping.undone = Map.insert pid why (Bookkeeping.undone (GameState.bookkeeping gs))}})

-- | CR 734.1: `noteUndoing`'s note is news only until `pid` answers the next
-- choice it explains.
clearUndoing :: PlayerId.PlayerId -> Game.Game ()
clearUndoing pid = State.modify' (\gs -> gs {GameState.bookkeeping = (GameState.bookkeeping gs) {Bookkeeping.undone = Map.delete pid (Bookkeeping.undone (GameState.bookkeeping gs))}})

-- What this act does to this board under each order its replacement effects could
-- be applied in (CR 616.1); nothing where it asks a player anything else.
everyOrder :: Game.Game a -> GameState.GameState -> [(a, GameState.GameState)]
everyOrder act =
  let ordered :: Program.Program (Asked.Asked GameState.GameState) b -> [b]
      ordered program = case program of
        Program.Return outcome -> [outcome]
        Program.Then asked _ continue -> case Asked.prompt asked of
          Prompt.ChooseReplacement _ _ entries -> Foldable.concatMap (ordered . continue . fst) (zip [0 ..] entries)
          _ -> []
   in ordered . State.runStateT act

-- | @chooser@ picks one of @candidates@ through the prompt @question@ builds.
-- Nothing at no candidate (CR 101.3); elided at one, the options being
-- indistinguishable. The answer is FILTERED rather than trusted, falling back
-- to the first candidate, since every caller's choice is mandatory. The
-- candidates are the caller's, CR 801.5a's range cut included.
chooseAmong :: (Eq a) => (Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty a -> Prompt.Prompt a) -> PlayerId.PlayerId -> [a] -> Game.Game (Maybe a)
chooseAmong question chooser candidates = do
  gs <- State.get
  among choose (question (Decide.deciderFor chooser gs) chooser) candidates

-- | chooseAmong's optional twin: Nothing at no candidate, and ASKED at one, since
-- declining makes even one a real choice. An answer outside the offer declines.
mayChooseAmong :: (Eq a) => (Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty a -> Prompt.Prompt (Maybe a)) -> PlayerId.PlayerId -> [a] -> Game.Game (Maybe a)
mayChooseAmong question chooser candidates = case NonEmpty.nonEmpty candidates of
  Nothing -> pure Nothing
  Just offered -> do
    gs <- State.get
    answer <- choose (question (Decide.deciderFor chooser gs) chooser offered)
    pure (Foldable.find (\candidate -> Just candidate == answer) candidates)

-- | One of @candidates@ drawn at random: chooseAmong's shape for RANDOMNESS, so
-- through `ask` and not `choose` (CR 701.9b).
drawAmong :: (Eq a) => (NonEmpty.NonEmpty a -> Prompt.Prompt a) -> [a] -> Game.Game (Maybe a)
drawAmong = among ask

-- | Up to @count@ of @candidates@, each dropped before the next draw. Stops
-- early when the candidates run out (CR 609.3).
drawDistinct :: (Eq a) => (NonEmpty.NonEmpty a -> Prompt.Prompt a) -> Natural.Type.Natural -> [a] -> Game.Game [a]
drawDistinct question count candidates
  | count <= 0 = pure []
  | otherwise =
      drawAmong question candidates
        >>= maybe (pure []) (\drawn -> (drawn :) <$> drawDistinct question (count - 1) (filter (/= drawn) candidates))

-- | CR 701.9b: one of these options, each equally likely, drawn by its position.
drawSelection :: [a] -> Game.Game (Maybe a)
drawSelection offered =
  fmap
    (>>= \n -> Seq.lookup (Natural.toIntSaturating n - 1) (Seq.fromList offered))
    (drawAmong (Prompt.RandomNumber 1 . Foldable.maximum) [1 .. Natural.length offered])

-- | CR 700.2a / 700.2b: one of these selections of `source`'s modes, drawn at
-- random. Where an effect lets its controller choose how many are drawn, they
-- say so first and the draw is among those (Far Out's ruling of 2022-10-07). A
-- number none of them has is the fewest.
drawModes :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [Seq.Seq ModeIndex.ModeIndex] -> Game.Game (Maybe (Seq.Seq ModeIndex.ModeIndex))
drawModes decider pid source offered = case NonEmpty.nonEmpty (Set.toAscList (Set.fromList (fmap Natural.length offered))) of
  Just sizes@(fewest NonEmpty.:| _ : _) -> do
    let most = NonEmpty.last sizes
        gaps = Set.difference (Set.fromList [fewest .. most]) (Set.fromList (NonEmpty.toList sizes))
    answer <- choose (Prompt.ChooseNumber decider pid source fewest NumberFloor.Least (Just most) gaps)
    let size = if Foldable.elem answer sizes then answer else fewest
    drawSelection (filter ((== size) . Natural.length) offered)
  _ -> drawSelection offered

-- | CR 734.1: the state a reversal returns to, with the modes and targets drawn
-- at random up to `since` still known (Bookkeeping.drawnModes and
-- drawnTargets), so that casting the spell or activating the ability again draws
-- nothing anew.
keepingDraws :: GameState.GameState -> GameState.GameState -> GameState.GameState
keepingDraws since gs =
  gs
    { GameState.bookkeeping =
        (GameState.bookkeeping gs)
          { Bookkeeping.drawnModes = Bookkeeping.drawnModes (GameState.bookkeeping since),
            Bookkeeping.drawnTargets = Bookkeeping.drawnTargets (GameState.bookkeeping since)
          }
    }

among :: (Eq a) => (Prompt.Prompt a -> Game.Game a) -> (NonEmpty.NonEmpty a -> Prompt.Prompt a) -> [a] -> Game.Game (Maybe a)
among put question candidates = case candidates of
  [] -> pure Nothing
  [sole] -> pure (Just sole)
  first : second : rest -> do
    let offered = first :| (second : rest)
    answer <- put (question offered)
    pure (Just (if Foldable.elem answer offered then answer else first))

-- CR 801.16: record that an object this player controls took part in what the
-- game is doing now (GameState.loopInvolvement). Every cycle of a mandatory
-- loop must reach a call: a triggered ability put on the stack does, and so
-- does a repeated process ending a run. Under limited range every recorded
-- event and applied replacement effect names its controllers too.
involve :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
involve pid gs = gs {GameState.loopInvolvement = Map.insert pid (Bookkeeping.nextTimestamp (GameState.bookkeeping gs)) (GameState.loopInvolvement gs)}

-- CR 108.1: a name a player just chose (CR 201.4), looked up in the Oracle card
-- reference and remembered in Bookkeeping.lookedUp. Every Prompt.ChooseCardName
-- answer goes through here but one from
-- Parun.Engine.Resolve.Common.chooseNameAmong's list, whose cards need no
-- lookup.
--
-- Asked, not chosen: nobody decides what the reference says, so CR 104.4b's
-- tallies do not restart. Filtered, not trusted: a card with no face of that
-- name is dropped, a regression fence.
lookUpChosenName :: CardName.CardName -> Game.Game CardName.CardName
lookUpChosenName name = name <$ lookUpCard name

-- CR 108.1: `lookUpChosenName`'s lookup, answering the printing the reference
-- gave, which CR 707.13's copy is made from. Nothing where it gave none. A
-- reference pick names a card whose name fetches another by its
-- Card.lookupName.
lookUpCard :: CardName.CardName -> Game.Game (Maybe PrintingId.PrintingId)
lookUpCard name = do
  found <- ask (Prompt.LookUpCard name)
  case found of
    Just card
      | Maybe.isJust (Card.faceNamed name card) || name == Card.lookupName card -> do
          gs <- State.get
          let (pid, gs1) = intern (Printing.ofCard card) gs
          State.put gs1 {GameState.bookkeeping = (GameState.bookkeeping gs1) {Bookkeeping.lookedUp = Set.insert pid (Bookkeeping.lookedUp (GameState.bookkeeping gs1))}}
          pure (Just pid)
    _ -> pure Nothing

-- CR 400.2: a property of the ZONE and never of the card. Exhaustive so a new
-- Zone constructor cannot join the public side by default.
isHiddenZone :: Zone.Zone -> Bool
isHiddenZone zone = case zone of
  Zone.Library -> True
  Zone.Hand -> True
  Zone.Graveyard -> False
  Zone.Battlefield -> False
  Zone.Stack -> False
  Zone.Exile -> False
  Zone.Command -> False
  Zone.Ante -> False

-- CR 400.7: whether a logged move left the zone it names as its origin. One
-- whose two ends are the same zone did only between two players' piles (CR
-- 400.1; Parun.Engine.Event.Entry.alreadyIn logs nothing within one pile). CR
-- 400.8 and CR 400.10's object doesn't change zones though it is a new one, and
-- a token created or a card conjured (CR 701.7a,
-- Parun.Engine.Event.Record.recordMintedArrival) left nothing.
leftOrigin :: ZoneChange.ZoneChange -> Bool
leftOrigin zc
  | ZoneChange.departed zc == ZoneChange.object zc = False
  | ZoneChange.from zc /= ZoneChange.to zc = True
  | otherwise = case ZoneChange.from zc of
      Zone.Library -> True
      Zone.Hand -> True
      Zone.Graveyard -> True
      Zone.Battlefield -> False
      Zone.Stack -> False
      Zone.Exile -> False
      Zone.Command -> False
      Zone.Ante -> False

-- The objects in a zone that `owner` owns, or every owner's for Nothing (CR
-- 400.1), and every stack's for the stack.
ownedMembers :: Zone.Zone -> Maybe PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
ownedMembers zone owner gs =
  let piles m = foldMap (Foldable.foldr (:) []) (maybe (Map.elems m) (\pid -> Maybe.maybeToList (Map.lookup pid m)) owner)
      ownedBy oid = case owner of
        Nothing -> True
        Just pid -> maybe False (\obj -> Object.owner obj == pid) (lookupObject oid gs)
      shared = filter ownedBy
   in case zone of
        Zone.Library -> piles (GameState.library gs)
        Zone.Hand -> piles (GameState.hand gs)
        Zone.Graveyard -> piles (GameState.graveyard gs)
        Zone.Battlefield -> shared (Set.toList (GameState.battlefield gs))
        Zone.Exile -> shared (Set.toList (GameState.exile gs))
        Zone.Command -> shared (Set.toList (GameState.command gs))
        Zone.Ante -> shared (Set.toList (GameState.ante gs))
        Zone.Stack -> shared (allStacks gs)

zoneMembers :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
zoneMembers zone pid = ownedMembers zone (Just pid)

-- The objects among every permanent and, beside them, a
-- Parun.Types.PermanentPartner. A player is no object, so Players adds none, and
-- Parun.Codec.CountersFromPermanents refuses Commanders and Trackers.
permanentsAnd :: Maybe PermanentPartner.PermanentPartner -> GameState.GameState -> [ObjectId.ObjectId]
permanentsAnd partner gs =
  ownedMembers Zone.Battlefield Nothing gs <> case partner of
    Nothing -> []
    Just PermanentPartner.ExiledCards -> ownedMembers Zone.Exile Nothing gs
    Just PermanentPartner.Players -> []
    Just PermanentPartner.Commanders -> []
    Just PermanentPartner.Trackers -> []

-- CR 602.2's off-battlefield candidates, whose owner activates them (CR 108.4a).
activationZoneMembers :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
activationZoneMembers pid gs = foldMap (\zone -> zoneMembers zone pid gs) [Zone.Hand, Zone.Graveyard, Zone.Command, Zone.Exile]

-- CR 404.1.
topOfGraveyard :: PlayerId.PlayerId -> GameState.GameState -> Maybe ObjectId.ObjectId
topOfGraveyard = topOf Zone.Graveyard

-- CR 401.2 / 404.1: a player's library or graveyard from the top down: a library's
-- top is its FIRST member, a graveyard's its LAST (insertIntoZone appends). Empty
-- for every other zone: no rule orders a hand or a shared zone's cards by player.
-- A token is no card in either (CR 108.2b;
-- vampire-nocturnus-keeps-its-bonus-while-a-token-lies-over-a-black-top-card).
topDown :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
topDown zone pid gs = case zone of
  Zone.Library -> cardsIn Zone.Library pid gs
  Zone.Graveyard -> reverse (cardsIn Zone.Graveyard pid gs)
  Zone.Hand -> []
  Zone.Battlefield -> []
  Zone.Stack -> []
  Zone.Exile -> []
  Zone.Command -> []
  Zone.Ante -> []

-- CR 401.2 / 404.1.
topOf :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> Maybe ObjectId.ObjectId
topOf zone pid gs = Maybe.listToMaybe (topDown zone pid gs)

-- The cards a Parun.Types.Scope's InPosition names in one player's zone, the source
-- being the object asking. A library's top card is the shown one (shownTop), per
-- docs/decisions/whether-a-librarys-held-back-top-card-is-its-top-card.md.
atPosition :: ZonePosition.ZonePosition -> Maybe ObjectId.ObjectId -> Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
atPosition position source zone pid gs =
  let pile = topDown zone pid gs
   in case position of
        ZonePosition.Top -> case zone of
          Zone.Library -> Maybe.maybeToList (shownTop pid gs)
          _ -> take 1 pile
        ZonePosition.AboveSource -> case source of
          Just oid | Foldable.elem oid pile -> takeWhile (/= oid) pile
          _ -> []
        ZonePosition.DirectlyAboveSource -> case source of
          Just oid | Foldable.elem oid pile -> take 1 (reverse (takeWhile (/= oid) pile))
          _ -> []

-- Each library's top card, by its player; a player with an empty library is
-- absent.
libraryTops :: GameState.GameState -> Map.Map PlayerId.PlayerId ObjectId.ObjectId
libraryTops gs =
  Map.fromList
    ( do
        pid <- Map.keys (GameState.players gs)
        Just top <- [topOf Zone.Library pid gs]
        pure (pid, top)
    )

-- | CR 401.5: the top card of a player's library, unless it became the top while
-- a spell is being cast or an ability activated (Scratch.announcedTops) or
-- while a special action is taken (Scratch.actionTops).
shownTop :: PlayerId.PlayerId -> GameState.GameState -> Maybe ObjectId.ObjectId
shownTop pid gs = case topOf Zone.Library pid gs of
  Just top | Foldable.any (Foldable.any (\tops -> Map.lookup pid tops /= Just top)) [Scratch.announcedTops (GameState.scratch gs), Scratch.actionTops (GameState.scratch gs)] -> Nothing
  top -> top

-- CR 404.3: set a player's standing graveyard-order setting. The player's to
-- change, not the rules': a client writes it at setup or between engine calls,
-- and no game action changes it.
setGraveyardOrder :: PlayerId.PlayerId -> GraveyardOrder.GraveyardOrder -> GameState.GameState -> GameState.GameState
setGraveyardOrder pid order gs =
  gs {GameState.players = Map.adjust (\p -> p {Player.graveyardOrder = order}) pid (GameState.players gs)}

-- CR 506.4: remove a permanent from combat.
--
-- `joinedUnder` loses its entry too: that map is CR 506.4's comparand for the
-- creatures currently in combat.
--
-- The blockers map is edited two different ways on purpose, since a creature
-- remains blocked even once everything blocking it has left combat (CR 509.1h):
--
-- - As an ATTACKER (the key), Map.delete drops the whole entry.
-- - As a BLOCKER (a member of some attacker's set), Set.delete removes only the
--   membership. A surviving key with an empty set is how "blocked, but nothing
--   is currently blocking it" is spelled (Combat.isBlocked, CR 510.1c), so
--   filtering emptied entries away would let the attacker's damage through.
--
-- A blocker left blocking no attacker still in combat goes on blocking (CR
-- 509.1g) and moves to Combat.blockingNothing
-- (data/scenarios/combat-effect/cr-509-1g-a-blocker-stays-blocking-once-its-attacker-is-removed.json).
removeFromCombat :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
removeFromCombat oid gs =
  let c = TurnRegisters.combat (GameState.turn gs)
      blockers = fmap (Set.delete oid) (Map.delete oid (Combat.blockers c))
      stillBlocking = Set.unions (Map.elems blockers)
      orphaned = Set.difference (Map.findWithDefault Set.empty oid (Combat.blockers c)) stillBlocking
      c1 =
        (recordDefending oid c)
          { Combat.attackers = Map.delete oid (Combat.attackers c),
            Combat.blockers = blockers,
            Combat.blockingNothing = Set.delete oid (Set.union orphaned (Combat.blockingNothing c)),
            Combat.joinedUnder = Map.delete oid (Combat.joinedUnder c),
            -- This and the three below are CLEANLINESS rather than a proven
            -- behavior: every reader looks the attacker up in Combat.attackers
            -- first, and an object id is never reused.
            Combat.attackingNothing = Set.delete oid (Combat.attackingNothing c),
            Combat.attackedUnder = Map.delete oid (Combat.attackedUnder c),
            Combat.attackedControlledBy = Map.delete oid (Combat.attackedControlledBy c),
            Combat.attackedProtectedBy = Map.delete oid (Combat.attackedProtectedBy c)
          }
   in gs
        { GameState.turn =
            (GameState.turn gs)
              { TurnRegisters.combat = c1
              }
        }

-- CR 506.4's first clause for an object that CEASES: a permanent that leaves
-- the battlefield, whose id Parun.Engine.Event.Core.changeZoneWithCause deletes
-- from GameState.objects in the same write. CR 704.5x's "currently attacking"
-- and CR 509.3e's count of blockers both stop seeing it
-- (data/scenarios/card-trigger/cr-509-3e-godsend-exiles-a-saproling-put-onto-the-battlefield-blocking-its-host.json).
--
-- NOT removeFromCombat above: that deletes the attacker's KEY from the blockers
-- map, but the key also records what each blocker is blocking, and a blocker
-- stays one when its attacker departs (CR 509.1g). So a ceasing attacker's key
-- is left alone, and a ceasing blocker loses only its membership (CR 509.1h).
-- What it was blocking survives as CR 608.2h's LastKnown.blocking, sampled
-- before this runs.
--
-- No board observes the Combat.blockingNothing prune: every reader asks of a
-- creature on the battlefield, or projects it. The records keyed by the
-- attacker are left alone, since every reader looks the attacker up in
-- Combat.attackers first and an object id is never reused. CR 508.8's history
-- (Combat.attacked) and CR 509.1h's (Combat.blockedBy) survive: the declaration
-- happened.
ceaseCombat :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
ceaseCombat oid gs =
  let c = recordDefending oid (TurnRegisters.combat (GameState.turn gs))
   in gs
        { GameState.turn =
            (GameState.turn gs)
              { TurnRegisters.combat =
                  c
                    { Combat.attackers = Map.delete oid (Combat.attackers c),
                      Combat.blockers = fmap (Set.delete oid) (Combat.blockers c),
                      Combat.blockingNothing = Set.delete oid (Combat.blockingNothing c)
                    }
              }
        }

-- CR 508.5's second sentence, written as an attacker leaves combat: the player
-- it was attacking, or the one CR 802.2a seated for its planeswalker or battle
-- (Combat.attackedUnder). A no-op for a creature that is not attacking, so a
-- second removal keeps the first answer.
recordDefending :: ObjectId.ObjectId -> Combat.Combat -> Combat.Combat
recordDefending oid c =
  let defending = case Map.lookup oid (Combat.attackers c) of
        Just (AttackTarget.OfPlayer pid) -> Just pid
        Just _ -> Map.lookup oid (Combat.attackedUnder c)
        Nothing -> Nothing
   in maybe c (\pid -> c {Combat.removedDefending = Map.insert oid pid (Combat.removedDefending c)}) defending

-- CR 508.1k. A key lookup: the map is keyed by ATTACKER.
isAttacking :: ObjectId.ObjectId -> GameState.GameState -> Bool
isAttacking oid gs = Map.member oid (Combat.attackers (TurnRegisters.combat (GameState.turn gs)))

-- CR 506.5 / 506.6: the AloneAmong groups among which this creature is attacking
-- alone; empty for a creature that is not attacking.
attackingAloneAmong :: ObjectId.ObjectId -> GameState.GameState -> Set.Set AloneAmong.AloneAmong
attackingAloneAmong oid gs =
  let attackers = Combat.attackers (TurnRegisters.combat (GameState.turn gs))
   in case Map.lookup oid attackers of
        Nothing -> Set.empty
        Just target ->
          let others = Map.delete oid attackers
              alone group = case group of
                AloneAmong.EveryAttacker -> Map.null others
                AloneAmong.AttackersOfItsPlayer -> case target of
                  AttackTarget.OfPlayer _ -> Foldable.notElem target (Map.elems others)
                  _ -> False
           in Set.fromList (filter alone [minBound .. maxBound])

-- CR 508.1b: what this creature is attacking. Nothing for a creature CR 506.4c
-- has left attacking nothing (Combat.attackingNothing), whose Combat.attackers
-- entry stands.
attackTargetOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe AttackTarget.AttackTarget
attackTargetOf oid gs =
  let c = TurnRegisters.combat (GameState.turn gs)
   in if Set.member oid (Combat.attackingNothing c) then Nothing else Map.lookup oid (Combat.attackers c)

-- attackTargetOf through CR 608.2h: for an object that has left, as it left.
attackTargetWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe AttackTarget.AttackTarget
attackTargetWithLastKnown oid gs = Monad.join (liveOrLastKnown (const (attackTargetOf oid gs)) LastKnown.attackTarget oid gs)

-- | CR 607.5 / 608.2h: the choice `field` holds for the abilities acquired as
-- `acquisition` -- the live object's, else the ones its last known information
-- kept as it left
-- (data/scenarios/activate/cr-608-2h-kindred-boon-destroyed-in-response-still-reads-the-chosen-type.json).
-- Nothing for a choice those abilities never made (CR 607.5a).
choiceWithLastKnown :: Chosen.Chosen a -> Acquisition.Acquisition -> ObjectId.ObjectId -> GameState.GameState -> Maybe a
choiceWithLastKnown field acquisition oid gs = Map.lookup acquisition =<< liveOrLastKnown (choicesIn field . Object.chosen) (choicesIn field . LastKnown.chosen) oid gs

-- | CR 607.1: the players slot `target` of `oid`'s triggered ability `ability`,
-- acquired as `acquisition`, targets: each instance still on the stack, live,
-- so a change of target counts, and each that has left it, off
-- Snapshots.stackArchive, resolved, countered or removed. Laquatus's Champion's
-- ruling reads "that player" so. Every instance counts:
-- docs/decisions/that-player-is-every-player-the-linked-ability-targeted.md.
targetedBy :: AbilityName.AbilityName -> SlotName.SlotName -> Acquisition.Acquisition -> ObjectId.ObjectId -> GameState.GameState -> [PlayerId.PlayerId]
targetedBy ability target acquisition oid =
  Set.toList . Map.findWithDefault Set.empty target . Map.findWithDefault Map.empty (acquisition, ability) . Map.findWithDefault Map.empty oid . playersTargeted

-- | CR 607.1: every player each slot of each named triggered ability targets,
-- keyed by its source, then acquisition and ability: all targetedBy reads,
-- live and archived alike. Only the slots the ability declares as targets,
-- and only those naming a player, so a trigger that targeted no player does not
-- tell its source apart (Interchangeable's loneTargeted).
playersTargeted :: GameState.GameState -> Map.Map ObjectId.ObjectId (Map.Map (Acquisition.Acquisition, AbilityName.AbilityName) (Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId)))
playersTargeted gs =
  let instanceOf obj = case Object.source obj of
        Source.OfTrigger t -> do
          let ability = TriggeredAbilitySource.ability t
          name <- TriggeredAbility.name ability
          let declared = Map.keysSet (Modal.allTargetSlots (TriggeredAbility.modal ability))
              slots = Map.filter (not . Set.null) (Map.restrictKeys (Binding.slotPlayers (Object.bindings obj)) declared)
          Monad.guard (not (Map.null slots))
          pure (TriggeredAbilitySource.source t, Map.singleton (TriggeredAbilitySource.acquisition t, name) slots)
        _ -> Nothing
   in Map.fromListWith (Map.unionWith (Map.unionWith Set.union)) (Maybe.mapMaybe instanceOf (Map.elems (GameState.objects gs) <> Map.elems (Snapshots.stackArchive (GameState.snapshots gs))))

-- | CR 607.5: the choice `field` holds for the abilities the LIVE object has
-- now (acquisitionOf). Nothing for an id naming no object, and for a choice
-- those abilities never made (CR 607.5a).
currentChoice :: Chosen.Chosen a -> ObjectId.ObjectId -> GameState.GameState -> Maybe a
currentChoice field oid gs = Map.lookup (acquisitionOf oid gs) . choicesIn field . Object.chosen =<< lookupObject oid gs

-- | CR 607.2d: the first "chosen player" of this object's current abilities,
-- Nothing where it chose nobody.
chosenPlayerOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
chosenPlayerOf oid gs = firstChosenPlayer =<< currentChoice Chosen.Players oid gs

firstChosenPlayer :: Map.Map PlayerChoice.PlayerChoice PlayerId.PlayerId -> Maybe PlayerId.PlayerId
firstChosenPlayer = Map.lookup (PlayerChoice.ChosenPlayer ChoiceOrdinal.First)

-- | CR 607.2d, one per ordinal.
chosenPlayersAmong :: Map.Map PlayerChoice.PlayerChoice PlayerId.PlayerId -> Set.Set PlayerId.PlayerId
chosenPlayersAmong choices = Set.fromList (Maybe.mapMaybe (\ordinal -> Map.lookup (PlayerChoice.ChosenPlayer ordinal) choices) [minBound .. maxBound])

-- | CR 607.5: `change` the choice `field` holds for the abilities acquired as
-- `acquisition`, on the live object, else on its last known information (CR
-- 608.2h).
recordChoice :: Chosen.Chosen a -> Acquisition.Acquisition -> (Maybe a -> Maybe a) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
recordChoice field acquisition change =
  let changed = overChoicesIn field (Map.alter change acquisition)
   in overLiveOrLastKnown (\o -> o {Object.chosen = changed (Object.chosen o)}) (\lk -> lk {LastKnown.chosen = changed (LastKnown.chosen lk)})

-- | CR 607.2d: the choice `field` holds on `oid` for the abilities acquired as
-- `acquisition`, put back as `before` held it: the end of a choice that was
-- one resolution's own.
restoreChoice :: Chosen.Chosen a -> Acquisition.Acquisition -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState -> GameState.GameState
restoreChoice field acquisition oid before = recordChoice field acquisition (const (choiceWithLastKnown field acquisition oid before)) oid

-- | CR 607.2d: the choices `from`'s abilities acquired as `acquisition` have
-- made, handed to `to`, an object those abilities made whose own text reads
-- them, under the acquisition `to` reads its choices by.
handChoices :: Acquisition.Acquisition -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
handChoices acquisition from to gs =
  let hand :: Chosen.Chosen a -> GameState.GameState -> GameState.GameState
      hand field = recordChoice field (acquisitionOf to gs) (const (choiceWithLastKnown field acquisition from gs)) to
   in everyChoice hand gs

-- | CR 707.10: `o`'s choices made under `from`, kept under `to` alone, for a
-- copy of `o` that reads its choices as `to`.
rekeyChoices :: Acquisition.Acquisition -> Acquisition.Acquisition -> Object.Object -> Object.Object
rekeyChoices from to =
  let rekey :: Chosen.Chosen a -> ObjectChoices.ObjectChoices -> ObjectChoices.ObjectChoices
      rekey field = overChoicesIn field (maybe Map.empty (Map.singleton to) . Map.lookup from)
   in \o -> o {Object.chosen = everyChoice rekey (Object.chosen o)}

everyChoice :: (forall a. Chosen.Chosen a -> b -> b) -> b -> b
everyChoice f = f Chosen.Colors . f Chosen.Colorless . f Chosen.Subtype . f Chosen.CardType . f Chosen.Names . f Chosen.Players . f Chosen.Number . f Chosen.NumberBy . f Chosen.Objects . f Chosen.Keyword . f Chosen.Printed . f Chosen.Card

choicesIn :: Chosen.Chosen a -> ObjectChoices.ObjectChoices -> Map.Map Acquisition.Acquisition a
choicesIn field = case field of
  Chosen.Colors -> ObjectChoices.colors
  Chosen.Colorless -> ObjectChoices.colorless
  Chosen.Subtype -> ObjectChoices.subtype
  Chosen.CardType -> ObjectChoices.cardType
  Chosen.Names -> ObjectChoices.names
  Chosen.Players -> ObjectChoices.players
  Chosen.Number -> ObjectChoices.number
  Chosen.NumberBy -> ObjectChoices.numberBy
  Chosen.Objects -> ObjectChoices.objects
  Chosen.Keyword -> ObjectChoices.keyword
  Chosen.Printed -> ObjectChoices.printed
  Chosen.Card -> ObjectChoices.card

overChoicesIn :: Chosen.Chosen a -> (Map.Map Acquisition.Acquisition a -> Map.Map Acquisition.Acquisition a) -> ObjectChoices.ObjectChoices -> ObjectChoices.ObjectChoices
overChoicesIn field f o = case field of
  Chosen.Colors -> o {ObjectChoices.colors = f (ObjectChoices.colors o)}
  Chosen.Colorless -> o {ObjectChoices.colorless = f (ObjectChoices.colorless o)}
  Chosen.Subtype -> o {ObjectChoices.subtype = f (ObjectChoices.subtype o)}
  Chosen.CardType -> o {ObjectChoices.cardType = f (ObjectChoices.cardType o)}
  Chosen.Names -> o {ObjectChoices.names = f (ObjectChoices.names o)}
  Chosen.Players -> o {ObjectChoices.players = f (ObjectChoices.players o)}
  Chosen.Number -> o {ObjectChoices.number = f (ObjectChoices.number o)}
  Chosen.NumberBy -> o {ObjectChoices.numberBy = f (ObjectChoices.numberBy o)}
  Chosen.Objects -> o {ObjectChoices.objects = f (ObjectChoices.objects o)}
  Chosen.Keyword -> o {ObjectChoices.keyword = f (ObjectChoices.keyword o)}
  Chosen.Printed -> o {ObjectChoices.printed = f (ObjectChoices.printed o)}
  Chosen.Card -> o {ObjectChoices.card = f (ObjectChoices.card o)}

-- CR 509.1g.
isBlocking :: ObjectId.ObjectId -> GameState.GameState -> Bool
isBlocking oid = Maybe.isJust . blockingOf oid

-- CR 506.5. A creature left blocking nothing (Combat.blockingNothing) still
-- counts, as itself or as the other.
isBlockingAlone :: ObjectId.ObjectId -> GameState.GameState -> Bool
isBlockingAlone oid gs =
  let c = TurnRegisters.combat (GameState.turn gs)
   in Set.unions (Combat.blockingNothing c : Map.elems (Combat.blockers c)) == Set.singleton oid

-- CR 509.1g: WHICH attackers this creature is blocking, Nothing where it is not
-- blocking. An empty set is a creature in Combat.blockingNothing, still
-- blocking once every attacker it blocked has left combat.
blockingOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Set.Set ObjectId.ObjectId)
blockingOf oid gs =
  let c = TurnRegisters.combat (GameState.turn gs)
      blocked = Map.keysSet (Map.filter (Set.member oid) (Combat.blockers c))
   in if Set.null blocked && not (Set.member oid (Combat.blockingNothing c)) then Nothing else Just blocked

-- blockingOf through CR 608.2h: for an object that has left, as it left.
blockingWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Set.Set ObjectId.ObjectId)
blockingWithLastKnown oid gs = Monad.join (liveOrLastKnown (const (blockingOf oid gs)) LastKnown.blocking oid gs)

-- CR 702.22f: each announced band's creatures still attacking.
standingBands :: Combat.Combat -> [Set.Set ObjectId.ObjectId]
standingBands c = fmap (Set.intersection (Map.keysSet (Combat.attackers c))) (Combat.bands c)

-- CR 702.22c / 702.22f: the other creatures in this attacker's band that are
-- still attacking; empty when it is in none.
bandmatesOf :: ObjectId.ObjectId -> Combat.Combat -> Set.Set ObjectId.ObjectId
bandmatesOf oid c =
  Set.delete oid (Set.unions (filter (Set.member oid) (standingBands c)))

-- CR 303.4b: WHICH object this one is attached to. Nothing also where it is
-- attached to a PLAYER (enchantedPlayerOf). No projection at all, so a caller
-- inside the layer fold may ask it.
hostOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
hostOf oid gs = lookupObject oid gs >>= Object.attachedTo >>= Recipient.objectOf

-- CR 303.4b: WHICH PLAYER this object is attached to, likewise with no
-- projection.
enchantedPlayerOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
enchantedPlayerOf oid gs = lookupObject oid gs >>= Object.attachedTo >>= Recipient.playerOf

-- CR 607.2f: the choosers whose last word (ObjectChoices.numberBy) is the one at position `n`.
lastChoseWord :: Natural.Type.Natural -> Maybe (Map.Map PlayerId.PlayerId Natural.Type.Natural) -> Set.Set PlayerId.PlayerId
lastChoseWord n = foldMap (Map.keysSet . Map.filter (== n))

-- hostOf through CR 608.2h: for an object that has left, as it left.
hostWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
hostWithLastKnown oid gs = Monad.join (liveOrLastKnown (const (hostOf oid gs)) (Recipient.objectOf <=< LastKnown.host) oid gs)

-- enchantedPlayerOf through CR 608.2h: for an Aura that has left, as it left
-- (CR 603.10a).
enchantedPlayerWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
enchantedPlayerWithLastKnown oid gs = Monad.join (liveOrLastKnown (const (enchantedPlayerOf oid gs)) (Recipient.playerOf <=< LastKnown.host) oid gs)

-- CR 303.4b / 301.5a: the permanents attached to this one. Compared through
-- Recipient.objectOf: a host is the same host whichever tag Object.attachedTo
-- carries.
attachments :: ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
attachments oid gs =
  Set.filter
    (\attacher -> hostOf attacher gs == Just oid)
    (GameState.battlefield gs)

-- CR 400.1: the player whose library, hand or graveyard holds this card -- its
-- owner (CR 400.3) except between an ownership change and a later move (CR
-- 407.3) -- in every pool card, the next instruction of the same resolution.
-- Found by search for that reason, in the one zone Object.zone names and the
-- owner's pile first; Nothing for an object in no player's pile.
pileHolderOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
pileHolderOf oid gs = case lookupObject oid gs of
  Just obj -> case Object.zone obj of
    Zone.Library -> pileHolderIn (Just (Object.owner obj)) oid (GameState.library gs)
    Zone.Hand -> pileHolderIn (Just (Object.owner obj)) oid (GameState.hand gs)
    Zone.Graveyard -> pileHolderIn (Just (Object.owner obj)) oid (GameState.graveyard gs)
    _ -> Nothing
  Nothing -> Foldable.asum (fmap (pileHolderIn Nothing oid) [GameState.library gs, GameState.hand gs, GameState.graveyard gs])

-- The hinted player's pile first, then every pile.
pileHolderIn :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId) -> Maybe PlayerId.PlayerId
pileHolderIn hint oid piles = case hint of
  Just pid | maybe False (Foldable.elem oid) (Map.lookup pid piles) -> Just pid
  _ -> fmap fst (Foldable.find (Foldable.elem oid . snd) (Map.toList piles))

-- | CR 108.3: a card's identity as it is first minted under `oid`, owned by
-- `pid` -- the player who started the game with it or brought it in.
mintIdentity :: ObjectId.ObjectId -> PlayerId.PlayerId -> CardIdentity.CardIdentity
mintIdentity oid pid = CardIdentity.MkCardIdentity {CardIdentity.serial = Word64.toNatural (ObjectId.unwrap oid), CardIdentity.startingOwner = pid}

-- | Object.new with the card's identity minted.
cardObject :: ObjectId.ObjectId -> PlayerId.PlayerId -> PrintingId.PrintingId -> Zone.Zone -> Timestamp.Timestamp -> Object.Object
cardObject oid pid printingId zone ts =
  (Object.new pid (Source.OfCard printingId) zone ts) {Object.identity = Just (mintIdentity oid pid)}

-- CR 108.3 / 407.3: this player now owns the object. A write on the object as
-- it stands and not a zone change, so CR 400.7 mints nothing.
--
-- CR 110.2: control does not follow. A permanent or spell whose default
-- controller is the owner fallback (Object.enteredUnder Nothing) has that
-- controller pinned first
-- (data/scenarios/ante/ante-timmerian-fiends-the-artifact-dies-under-its-old-owners-control.json).
--
-- Every card a permanent represents is theirs, one combined with another
-- player's host included, and for good: one lent until the game ends
-- (Parun.Engine.Ante.lend) is theirs after it too.
setOwner :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
setOwner oid pid gs =
  let pinned obj
        | Maybe.isNothing (Object.enteredUnder obj) && Foldable.elem (Object.zone obj) [Zone.Battlefield, Zone.Stack] = obj {Object.enteredUnder = Just (Object.owner obj)}
        | otherwise = obj
      disowned component = case component of
        MergeComponent.OfCard card -> MergeComponent.OfCard card {ComponentCard.owner = Nothing}
        _ -> component
      cards = foldMap identitiesOf (lookupObject oid gs)
   in gs
        { GameState.objects = Map.adjust (\obj -> withComponents (Just . disowned) (pinned obj) {Object.owner = pid}) oid (GameState.objects gs),
          GameState.loanedCards = Map.withoutKeys (GameState.loanedCards gs) cards
        }

-- CR 108.3: every card an object is, by identity.
identitiesOf :: Object.Object -> Set.Set CardIdentity.CardIdentity
identitiesOf obj =
  Set.fromList (Maybe.maybeToList (Object.identity obj) <> Maybe.mapMaybe (ComponentCard.identity Monad.<=< cardOfComponent) (Foldable.toList (componentsOf (Object.source obj))))

-- Remove an object from the game: out of its zone AND the object table. No zone
-- change happens; what the object leaves behind (its CR 608.2h record, its
-- combat entries, its side tables) is the caller's.
deleteObject :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
deleteObject oid gs = case lookupObject oid gs of
  Nothing -> gs
  Just _ ->
    let g1 = removeFromZones oid gs
     in g1 {GameState.objects = Map.delete oid (GameState.objects g1)}

-- CR 614.12 / 614.17d: the board with `oid` on the battlefield as it now is,
-- under `under`, or where it is already there, unmoved.
arrivingUnder :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
arrivingUnder under oid gs = case lookupObject oid gs of
  Just obj
    | Object.zone obj /= Zone.Battlefield ->
        let left = removeFromZones oid gs
            arrived = obj {Object.zone = Zone.Battlefield, Object.enteredUnder = under}
         in insertIntoZone Zone.Battlefield LibraryPosition.defaultValue (Object.owner obj) oid left {GameState.objects = Map.insert oid arrived (GameState.objects left)}
  _ -> gs

-- CR 608.2f / 614.4 / 614.17a: the live board with the permanents an earlier
-- instruction of the event under way took off the battlefield
-- (EnclosingEvent.departed) put back: their effects existed before the event,
-- so an entry or damage it contains is subject to them
-- (goblin-welder-sacrificing-orb-of-dreams-returns-an-artifact-tapped). Nothing
-- where there are none. What an entry of the event itself takes (devour) is
-- withEntryDeparted's.
withDeparted :: GameState.GameState -> Maybe GameState.GameState
withDeparted gs = do
  enclosing <- Snapshots.enclosingEvent (GameState.snapshots gs)
  let departed = EnclosingEvent.departed enclosing
  Monad.guard (not (Set.null departed))
  pure (putBack departed (EnclosingEvent.board enclosing) gs)

putBack :: Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState -> GameState.GameState
putBack departed board gs =
  gs
    { GameState.battlefield = Set.union departed (GameState.battlefield gs),
      GameState.objects = Map.union (GameState.objects gs) (Map.restrictKeys (GameState.objects board) departed)
    }

-- CR 614.4 / 614.17a: withDeparted's board with what the entries of the event
-- under way have themselves taken off the battlefield back as well, for
-- everything entering in that event. Nothing where they took nothing. One
-- turned face down before it was taken stays gone, having had no text to
-- outlast it (CR 708.2a;
-- cr-614-4-bears-beside-an-elder-devouring-a-face-down-imposing-sovereign-enter-untapped).
-- docs/decisions/whether-an-entry-s-effects-outlast-what-the-same-event-removes.md.
withEntryDeparted :: GameState.GameState -> Maybe GameState.GameState
withEntryDeparted gs = do
  began <- Snapshots.boardAsEntryBegan (GameState.snapshots gs)
  let faceUpIn = maybe False (not . Facing.isFaceDown . Object.facing) . flip lookupObject began
      silenced oid = faceUpIn oid && maybe False LastKnown.faceDown (lastKnownOf oid gs)
      taken = Set.filter (\oid -> Maybe.isNothing (lookupObject oid gs) && not (silenced oid)) (GameState.battlefield began)
  Monad.guard (not (Set.null taken))
  pure (putBack taken began (eventBoard gs))

-- CR 614.12: note the board the event of `oid`'s entry began on
-- (Snapshots.boardAsEntryBegan), where no earlier entry of the event has.
beginEntryEvent :: Set.Set ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
beginEntryEvent batch oid gs = case Snapshots.boardAsEntryBegan (GameState.snapshots gs) of
  Just _ -> gs
  Nothing -> gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.boardAsEntryBegan = Just gs {GameState.battlefield = Set.difference (GameState.battlefield gs) (Set.insert oid batch)}}}

-- CR 608.2f: the event is over, unless this is only a move inside a running
-- entry (a devour's sacrifice) or one call of an action's several
-- (Parun.Engine.Event.Record.together).
endEntryEvent :: GameState.GameState -> GameState.GameState
endEntryEvent gs =
  let scratch = GameState.scratch gs
   in if Map.null (Scratch.enteringSubjects scratch) && Maybe.isNothing (Scratch.enteringTogether scratch) && Maybe.isNothing (Scratch.arrivals scratch)
        then gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.boardAsEntryBegan = Nothing}}
        else gs

-- CR 614.12: `gs` with the life totals, and the life changes on record, of
-- the board the event's first entry began on, which is what an entry's
-- condition reads (Lakeside Shack's ruling, 2024-09-20). An amount reads them
-- live.
-- docs/decisions/whether-an-entry-s-effects-outlast-what-the-same-event-removes.md
-- (the cr-614-12-lakeside-shack-* and -mounted-dreadknight-* scenarios in
-- data/scenarios/entry-replacement).
lifeAsEntryBegan :: GameState.GameState -> GameState.GameState
lifeAsEntryBegan gs = case Snapshots.boardAsEntryBegan (GameState.snapshots gs) of
  Just began
    | not (Map.null (Scratch.enteringSubjects (GameState.scratch gs))) ->
        let (earlier, since) = Seq.splitAt (Seq.length (TurnRegisters.events (GameState.turn began))) (TurnRegisters.events (GameState.turn gs))
            changesLife logged = Foldable.any (\direction -> Maybe.isJust (lifeChangeOf direction (LoggedEvent.event logged))) [LifeDirection.Gained, LifeDirection.Lost]
            restored now before = now {Player.life = Player.life before}
         in gs
              { GameState.players = Map.union (Map.intersectionWith restored (GameState.players gs) (GameState.players began)) (GameState.players gs),
                GameState.turn = (GameState.turn gs) {TurnRegisters.events = earlier <> Seq.filter (not . changesLife) since}
              }
  _ -> gs

-- CR 614.12a / 614.17a: the board what an entry asks is judged on while its
-- loop runs, the live one where nothing departed or nothing is entering (the
-- cr-614-17a-goblin-welder-* scenarios).
entryBoard :: GameState.GameState -> GameState.GameState
entryBoard gs
  | Map.null (Scratch.enteringSubjects (GameState.scratch gs)) = gs
  | otherwise = Maybe.fromMaybe (eventBoard gs) (withEntryDeparted gs)

-- CR 614.4 / 615.12: the board what damage asks is judged on.
eventBoard :: GameState.GameState -> GameState.GameState
eventBoard gs = Maybe.fromMaybe gs (withDeparted gs)

-- CR 608.2f / 614.12: what enters beside `oid`: the `given` siblings, and
-- inside one action (Parun.Engine.Event.Record.together) what an EARLIER call
-- put onto the battlefield (data/scenarios/restamp's cr-614-12-608-2f-*).
entryBatch :: Set.Set ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
entryBatch given oid gs =
  Set.delete oid (given <> foldMap (Set.fromList . Foldable.toList . EnteringTogether.arrivals) (Scratch.enteringTogether (GameState.scratch gs)))

-- CR 614.12 / 614.17d: `gs` with `oid` entering beside `batch`, from
-- `origin` if anywhere: materialized, but not on the battlefield yet
-- (Scratch.enteringBeside, Scratch.enteringSubjects). INSERTED among the
-- subjects rather than written, so a nested entry leaves the outer subject
-- uncountable too.
amidEntry :: Maybe EntryOrigin.EntryOrigin -> Set.Set ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
amidEntry origin batch oid gs =
  let scratch = GameState.scratch gs
   in gs {GameState.scratch = scratch {Scratch.enteringBeside = batch, Scratch.enteringSubjects = Map.insert oid origin (Scratch.enteringSubjects scratch)}}

removeFromZones :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
removeFromZones oid gs =
  let found = lookupObject oid gs
      owner = fmap Object.owner found
      searched zone = maybe True ((== zone) . Object.zone) found
      -- CR 400.1: out of the pile that holds it, never Object.owner's, which an
      -- ownership change can have moved first. The owner's pile is only probed
      -- first.
      fromPile zone piles
        | searched zone = case pileHolderIn owner oid piles of
            Just pid -> Map.adjust (Seq.filter (/= oid)) pid piles
            Nothing -> piles
        | otherwise = piles
   in gs
        { GameState.library = fromPile Zone.Library (GameState.library gs),
          GameState.hand = fromPile Zone.Hand (GameState.hand gs),
          GameState.graveyard = fromPile Zone.Graveyard (GameState.graveyard gs),
          GameState.battlefield = Set.delete oid (GameState.battlefield gs),
          -- CR 702.26k: a phased-out permanent leaves with its owner too, and the
          -- battlefield line above does not reach it.
          GameState.phasedOut = Map.delete oid (GameState.phasedOut gs),
          GameState.exile = Set.delete oid (GameState.exile gs),
          GameState.command = Set.delete oid (GameState.command gs),
          GameState.ante = Set.delete oid (GameState.ante gs),
          GameState.sideDecks = fmap (fromPile Zone.Command) (GameState.sideDecks gs),
          GameState.turn =
            (GameState.turn gs)
              { TurnRegisters.stack = filter (/= oid) (TurnRegisters.stack (GameState.turn gs))
              },
          -- CR 807.5: and off whichever stack holds it.
          GameState.parkedTurns = fmap (\r -> r {TurnRegisters.stack = filter (/= oid) (TurnRegisters.stack r)}) (GameState.parkedTurns gs)
        }

-- CR 614.12: where an object is, so that an entry it is about to make can
-- still count it there (Projection.boardAsEntering). Nothing on the
-- battlefield, in a side deck, and on the stack: a resolving permanent spell
-- becomes the permanent (CR 608.3a-b), and no entry in the pool counts the stack.
entryOriginOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe EntryOrigin.EntryOrigin
entryOriginOf oid gs = do
  obj <- lookupObject oid gs
  let zone = Object.zone obj
      inPile piles = do
        pid <- pileHolderOf oid gs
        index <- Map.lookup pid (piles gs) >>= Seq.elemIndexL oid
        pure (EntryOrigin.MkEntryOrigin zone (Just pid) (Int.toNaturalSaturating index) (Object.counters obj))
      inShared members = if Set.member oid (members gs) then Just (EntryOrigin.MkEntryOrigin zone Nothing 0 (Object.counters obj)) else Nothing
  case zone of
    Zone.Library -> inPile GameState.library
    Zone.Hand -> inPile GameState.hand
    Zone.Graveyard -> inPile GameState.graveyard
    Zone.Exile -> inShared GameState.exile
    Zone.Command -> inShared GameState.command
    Zone.Ante -> inShared GameState.ante
    Zone.Battlefield -> Nothing
    Zone.Stack -> Nothing

-- CR 614.12: an object back where entryOriginOf found it, at its index in a
-- pile, beside whatever it left there. Writes the zone index only.
returnToOrigin :: ObjectId.ObjectId -> EntryOrigin.EntryOrigin -> GameState.GameState -> GameState.GameState
returnToOrigin oid origin gs =
  let into piles = case EntryOrigin.holder origin of
        Just pid -> Map.alter (Just . Seq.insertAt (Natural.toIntSaturating (EntryOrigin.index origin)) oid . Maybe.fromMaybe Seq.empty) pid piles
        Nothing -> piles
   in case EntryOrigin.zone origin of
        Zone.Library -> gs {GameState.library = into (GameState.library gs)}
        Zone.Hand -> gs {GameState.hand = into (GameState.hand gs)}
        Zone.Graveyard -> gs {GameState.graveyard = into (GameState.graveyard gs)}
        Zone.Exile -> gs {GameState.exile = Set.insert oid (GameState.exile gs)}
        Zone.Command -> gs {GameState.command = Set.insert oid (GameState.command gs)}
        Zone.Ante -> gs {GameState.ante = Set.insert oid (GameState.ante gs)}
        Zone.Battlefield -> gs
        Zone.Stack -> gs

-- CR 401.2: a library is an ORDERED pile, so an arrival needs the END it
-- arrives at. The Seq's HEAD is the top (CR 121.1).
--
-- Every other zone ignores the position: the shared zones here are unordered
-- Sets, a hand's order is its player's (CR 402.3), and the graveyard and the
-- stack each take arrivals on top (CR 404.1, 405.2).
insertIntoZone :: Zone.Zone -> LibraryPosition.LibraryPosition -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
insertIntoZone zone position pid oid gs = case zone of
  Zone.Library ->
    let onto = case position of
          LibraryPosition.Top -> (<>)
          LibraryPosition.Bottom -> flip (<>)
     in gs {GameState.library = Map.insertWith onto pid (Seq.singleton oid) (GameState.library gs)}
  Zone.Hand -> gs {GameState.hand = Map.insertWith (flip (<>)) pid (Seq.singleton oid) (GameState.hand gs)}
  Zone.Graveyard -> gs {GameState.graveyard = Map.insertWith (flip (<>)) pid (Seq.singleton oid) (GameState.graveyard gs)}
  Zone.Battlefield -> gs {GameState.battlefield = Set.insert oid (GameState.battlefield gs)}
  Zone.Exile -> gs {GameState.exile = Set.insert oid (GameState.exile gs)}
  Zone.Command -> gs {GameState.command = Set.insert oid (GameState.command gs)}
  Zone.Ante -> gs {GameState.ante = Set.insert oid (GameState.ante gs)}
  Zone.Stack -> putOnStack (Bookkeeping.nextEventGroup (GameState.bookkeeping gs)) oid gs

-- | CR 405.1 / 807.5: every stack's objects, top first -- TurnRegisters.stack,
-- then each parked Grand Melee turn's by marker number -- which a read about
-- an object on "the stack" with no stack of its own ranges over.
allStacks :: GameState.GameState -> [ObjectId.ObjectId]
allStacks gs = TurnRegisters.stack (GameState.turn gs) <> foldMap TurnRegisters.stack (GameState.parkedTurns gs)

-- CR 405.2: put an object on top of the stack, noting `since`, the first event
-- group that counts as after it (TurnRegisters.stackedIn): for CR 610.3a the
-- group current as it arrives, for CR 610.3b the one after its trigger event's
-- (Engine.placeOne). Every arrival goes through here, so CR 104.4b's chains are
-- counted here.
putOnStack :: EventGroup.EventGroup -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
putOnStack since oid gs =
  gs
    { GameState.bookkeeping = LoopTally.stacked oid (GameState.bookkeeping gs),
      GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.stack = oid : TurnRegisters.stack (GameState.turn gs),
            TurnRegisters.stackedIn = Map.insert oid since (TurnRegisters.stackedIn (GameState.turn gs))
          }
    }

-- Move a card already in a library to this many cards down from its top, 0
-- being the top; a depth past the bottom lands on the bottom (Seq.insertAt's
-- clamp, which is CR 401.7).
sinkInLibrary :: Int -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
sinkInLibrary depth pid oid gs = gs {GameState.library = Map.adjust (Seq.insertAt depth oid . Seq.filter (/= oid)) pid (GameState.library gs)}

-- CR 608.2n: an ability leaves the stack and CEASES TO EXIST. NOT a zone
-- change, so it never goes through Parun.Engine.Event.Core.changeZone: nothing
-- arrives, so CR 400.7 mints no new incarnation and CR 614 has no destination
-- to replace. The one way a stack object not represented by a card ceases to
-- exist.
--
-- An ability is filed in Snapshots.stackArchive as it ceases, CR 608.2h's last
-- known information for an effect that names it afterwards
-- (data/scenarios/event-trigger's "CR 608.2h Rings of Brighthearth copies an
-- ability countered while its trigger waits").
cease :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
cease oid gs =
  let archived = case lookupObject oid gs of
        Just obj | isAbility oid gs -> gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.stackArchive = Map.insertWith (\_ old -> old) oid obj (Snapshots.stackArchive (GameState.snapshots gs))}}
        _ -> gs
   in deleteObject oid archived

cardOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Card.Type.Card
cardOf oid gs = cardOfSource gs (fmap Object.source (lookupObject oid gs))

-- CR 608.2h: `cardOf` for an object that may already be gone. For the printed
-- card, whose CR 603.7 delayed-ability declarations are never projected.
--
-- Not a widening of `cardOf`, which would quietly resurrect a departed permanent
-- for every projection and quantity read through it.
cardOfWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe Card.Type.Card
cardOfWithLastKnown oid gs = cardOfSource gs (sourceOfWithLastKnown oid gs)

-- An ability on the stack has none: it is an object in its own right (CR 113.1c),
-- and the card is its SOURCE's.
cardOfSource :: GameState.GameState -> Maybe Source.Source -> Maybe Card.Type.Card
cardOfSource gs mSource = case mSource of
  Nothing -> Nothing
  Just source -> case source of
    Source.OfCard pid -> cardOfPrinting pid gs
    -- CR 713.5c: the combined back face.
    Source.OfMeld meld -> cardOfPrinting (MeldSource.result meld) gs
    -- CR 731.2a: the topmost component, which is the head of the list. CR
    -- 702.140e's added abilities are
    -- Parun.Engine.Projection.View.withMergedAbilities's.
    Source.OfMerge components -> cardOfPrinting (printingOfComponent (ShownComponent.component (NonEmpty.head components))) gs
    Source.OfToken pid -> cardOfPrinting pid gs
    Source.OfAbility _ -> Nothing
    Source.OfTrigger _ -> Nothing
    Source.OfEmblem pid -> cardOfPrinting pid gs
    -- CR 707.10 / 707.2: the copied spell's printing. What the copy is a copy OF
    -- is the snapshot at Binding.copyOf, layer 1 (CR 613.1a).
    Source.OfSpellCopy pid -> cardOfPrinting pid gs
    -- CR 723.3c: the interned one-faced printing IS that copy's card. CR 707.12's
    -- copy names the copied card's printing instead, and carries a snapshot only
    -- where the card it copied had one.
    Source.OfCardCopy pid -> cardOfPrinting pid gs
    Source.OfInherentTrigger _ -> Nothing

cardOfPrinting :: PrintingId.PrintingId -> GameState.GameState -> Maybe Card.Type.Card
cardOfPrinting pid gs = case printingOf pid gs of
  Nothing -> Nothing
  Just printing -> Just $! Printing.card printing

-- `cardOfSource` above as an ID, to hand the same printing to a NEW object (CR
-- 707.12).
printingIdOfSource :: Source.Source -> Maybe PrintingId.PrintingId
printingIdOfSource source = case source of
  Source.OfCard pid -> Just pid
  Source.OfMeld meld -> Just (MeldSource.result meld)
  Source.OfMerge components -> Just (printingOfComponent (ShownComponent.component (NonEmpty.head components)))
  Source.OfToken pid -> Just pid
  Source.OfAbility _ -> Nothing
  Source.OfTrigger _ -> Nothing
  Source.OfEmblem pid -> Just pid
  Source.OfSpellCopy pid -> Just pid
  Source.OfCardCopy pid -> Just pid
  Source.OfInherentTrigger _ -> Nothing

-- Which cards represent this object, for the rules that look past the
-- characteristics `cardOfSource` answers with to the cards themselves (CR
-- 713.8, 731.3, 202.3c, 701.27h). Empty for every source but a melded permanent
-- and a merged one, whose components it lists in the order the meld or the
-- merge recorded them.
--
-- EMPTY rather than a singleton for OfCard: a one-card object has nothing for
-- CR 713.8's split to do. COMPONENTS rather than bare printings, since CR 731.2d
-- and 731.3 ask which of them is a token.
--
-- FLATTENED past a melded component (CR 731.2's mutate onto a melded
-- permanent), CR 731.3 moving each individual component; `mergeComponentsOf`
-- below is the unflattened list.
componentsOf :: Source.Source -> Seq.Seq MergeComponent.MergeComponent
componentsOf source = case source of
  -- CR 701.42b keeps a token out of a meld pair, so both components are cards.
  Source.OfMeld meld -> meldCardComponents meld
  -- CR 731.2, in top-to-bottom order.
  Source.OfMerge components -> foldMap (cardComponentsOf . ShownComponent.component) (Seq.fromList (NonEmpty.toList components))
  Source.OfCard _ -> Seq.empty
  Source.OfToken _ -> Seq.empty
  Source.OfAbility _ -> Seq.empty
  Source.OfTrigger _ -> Seq.empty
  Source.OfEmblem _ -> Seq.empty
  Source.OfSpellCopy _ -> Seq.empty
  Source.OfCardCopy _ -> Seq.empty
  Source.OfInherentTrigger _ -> Seq.empty

-- `componentsOf`'s flattening one component at a time: a melded component is CR
-- 713.8's two cards.
cardComponentsOf :: MergeComponent.MergeComponent -> Seq.Seq MergeComponent.MergeComponent
cardComponentsOf component = case component of
  MergeComponent.OfMeld meld -> meldCardComponents meld
  MergeComponent.OfCard _ -> Seq.singleton component
  MergeComponent.OfToken _ _ -> Seq.singleton component

-- CR 701.42a's two cards as components of their own, and a card with the one
-- that became its back face likewise.
meldCardComponents :: MeldSource.MeldSource -> Seq.Seq MergeComponent.MergeComponent
meldCardComponents meld =
  let first NonEmpty.:| rest = MeldSource.components meld
      front = case MeldSource.kind meld of
        MeldKind.Melded -> MergeComponent.OfCard first
        MeldKind.CardBacked -> MergeComponent.OfCard first
        MeldKind.TokenBacked -> MergeComponent.OfToken (ComponentCard.printing first) (ComponentCard.identity first)
   in front <| Seq.fromList (fmap MergeComponent.OfCard rest)

-- Did a card become this permanent's back face (Combine, NightboundBack)? It is
-- then a double-faced permanent (Werewhat's ruling) and no melded one.
sourceIsBacked :: Source.Source -> Bool
sourceIsBacked source = case source of
  Source.OfMeld meld -> MeldSource.kind meld /= MeldKind.Melded
  _ -> False

-- The printing one component's characteristics are read off: the card or token
-- itself, or a melded component's combined back face (CR 713.5c). The MELD arm is
-- a regression fence: a merged permanent's characteristics are read off the
-- copiable record CR 731.2a stamps.
printingOfComponent :: MergeComponent.MergeComponent -> PrintingId.PrintingId
printingOfComponent component = case component of
  -- The printed card; a conjured duplicate's copiable values are read off
  -- Object.duplicate, which `representComponent` writes back.
  MergeComponent.OfCard card -> ComponentCard.printing card
  MergeComponent.OfToken pid _ -> pid
  MergeComponent.OfMeld meld -> MeldSource.result meld

-- `cardOf` for a member of a HAND. An emblem answers Nothing (CR 114.1, 114.5),
-- a case no hand can reach.
--
-- The PRINTED card: an effect that changes a card in hand is read off the
-- projection by the caller.
cardOfHandMember :: ObjectId.ObjectId -> GameState.GameState -> Maybe Card.Type.Card
cardOfHandMember oid gs = do
  obj <- lookupObject oid gs
  case Object.source obj of
    Source.OfEmblem _ -> Nothing
    source -> cardOfSource gs (Just source)

-- Narrow a card down to the face a (possibly absent) chosen name picks out (CR
-- 709.3b), looked up against the object's own STORED card, never a projected
-- one. Nothing answers with the layout's own view (CR 709.4 / 712.6a).
resolveFace :: Maybe CardName.CardName -> Card.Type.Card -> Face.Face Card.Type.Card
resolveFace mName card = case mName of
  Nothing -> Card.combined card
  -- A name that does not resolve falls back to the combined view rather than
  -- failing. Every writer stores a name read from this card's own faces, which
  -- Parun.EffectLintSpec's "no two cards own one name" makes unique,
  -- but for the card's FUSED view's, which the arm below is for, and a copy
  -- stamp's half, which resolveFaceFor answers before asking this.
  Just n -> case Card.faceNamed n card of
    Just face -> face
    -- CR 702.102b: a FUSED split spell's combined name (CR 709.4a) is none of
    -- the card's own faces. It resolves to the combined characteristics plus
    -- both halves' payload (CR 702.102d). Asked of the name alone and never of
    -- fuse, which an effect may have granted only while the card lay in a hand.
    Nothing -> case Card.fusedFace card of
      Just fused | Face.name fused == n -> fused
      _ -> Card.combined card

-- resolveFace for a reader that has the OBJECT and not just its chosen half. A
-- Room on the battlefield has its halves combined MINUS every locked one's name,
-- mana cost and rules text (CR 709.5, Card.roomFace). Gated on the BATTLEFIELD,
-- CR 709.5c's own scope: elsewhere a Room has no unlocked designations, and
-- reading that as no unlocked halves would leave it no name and no text.
resolveFaceFor :: Maybe Object.Object -> Card.Type.Card -> Face.Face Card.Type.Card
resolveFaceFor mObj card = case mObj of
  -- CR 707.3 / 110.5c: ahead of the flip arm below, because a flipped permanent
  -- that became a copy of a Room has the copied halves (data/scenarios/flip's "CR
  -- 110.5c a flipped Tok-Tok Mirrorweave makes a copy of an animated Room is that
  -- Room").
  Just obj
    | Just halves <- halvesCardOf obj card,
      Object.zone obj == Zone.Battlefield ->
        Card.roomFace (Object.unlockedHalves obj) halves
  -- CR 710.2: a FLIPPED permanent's alternative characteristics. Ahead of CR
  -- 709.3b's chosen half, which cannot arise beside it: a Flip card offers only
  -- its normal half to a cast.
  --
  -- No battlefield gate of its own, where the Room arm above needs one: only
  -- permanents have status (CR 110.5d), so Object.flipped is written nowhere
  -- else and CR 400.7 clears it -- except on `withFlipped`'s counterfactual
  -- board, where copiedSnapshot asks what a copy of a flip card in a graveyard
  -- would flip to.
  Just obj
    | Object.flipped obj,
      Just flipped <- Card.flippedFace card ->
        flipped
  -- CR 707.2 / 709.3b / 716.3b: a half its copiable values have and its printed
  -- card lacks, which is the only place the chosen name then resolves.
  Just obj
    | Just half <- copiedHalfOf obj ->
        half
  _ -> resolveFace (mObj >>= shownFace) card

-- CR 709.4a: the NAMES the object shows, one arm for each of resolveFaceFor's, in
-- the same order: the two must not disagree about which halves are showing.
-- Face.name is the halves' names joined for rendering, which is not a name the
-- object has. A blank is none either (NameWords.printed).
namesFor :: Maybe Object.Object -> Card.Type.Card -> Set.Set CardName.CardName
namesFor mObj card = foldMap NameWords.printed $ case mObj of
  Just obj
    | Just halves <- halvesCardOf obj card,
      Object.zone obj == Zone.Battlefield ->
        Card.roomNames (Object.unlockedHalves obj) halves
  -- CR 710.2. CR 710.5's CHOICE of that name off an unflipped card is
  -- Prompt.ChooseCardName's, which offers no candidate list.
  Just obj
    | Object.flipped obj,
      Just flipped <- Card.flippedFace card ->
        Set.singleton (Face.name flipped)
  Just obj
    | Just half <- copiedHalfOf obj ->
        Set.singleton (Face.name half)
  _ -> case mObj >>= shownFace of
    -- CR 709.4 / 712.6a / 716.4: the layout's own view.
    Nothing -> Card.combinedNames card
    -- CR 709.3b, with resolveFace's fallback for a name that resolves to no face.
    Just n -> maybe (Card.combinedNames card) (Set.singleton . Face.name) (Card.faceNamed n card)

-- CR 709.5 / 709.5b: the card whose HALVES this object has, a copiable value: the
-- copy snapshot's when it is copying something, its own printed card's otherwise.
-- The unlocked designations are not copied (CR 709.5d; data/scenarios/room's "CR
-- 709.5 a permanent that copied a Room enters with neither door unlocked").
halvesCardOf :: Object.Object -> Card.Type.Card -> Maybe Card.Type.Card
halvesCardOf = copiableOf PC.halves (\card -> if Card.hasSharedTypeLine card then Just card else Nothing)

-- CR 707.2: an alternative characteristic this object has -- its copy stamp's
-- (`fromStamp`) when it has one, its printed card's (`fromCard`) otherwise. A
-- stamp lacking it ends the question rather than falling back to the printed
-- card.
copiableOf :: (PC.ProjectedCharacteristics -> Maybe a) -> (Card.Type.Card -> Maybe a) -> Object.Object -> Card.Type.Card -> Maybe a
copiableOf fromStamp fromCard obj card = maybe (fromCard card) fromStamp (copyStampOf obj)

-- `value` for a caller that holds only the id, asked of the object as layer 1a
-- leaves it (`lookupLayerOne`). FACE UP only (CR 708.2; data/scenarios/room's "CR
-- 708.2 a manifested Room has no doors to unlock").
faceUpCopiable :: (Object.Object -> Card.Type.Card -> Maybe a) -> ObjectId.ObjectId -> GameState.GameState -> Maybe a
faceUpCopiable value oid gs = do
  obj <- lookupLayerOne oid gs
  case Object.facing obj of
    Facing.FaceDown _ -> Nothing
    Facing.FaceUp -> cardOf oid gs >>= value obj

-- CR 707.2: the copiable record stamped on this object -- a copy effect's
-- (Binding.copyOf) over the values a conjured duplicate was minted with
-- (Object.duplicate), which outlive CR 400.7 where a stamp does not. Every read
-- of an object's stamp goes through here, so the two cannot drift.
copyStampOf :: Object.Object -> Maybe PC.ProjectedCharacteristics
copyStampOf obj = case Binding.copyOf (Object.bindings obj) of
  Nothing -> Object.duplicate obj
  stamped -> stamped

-- CR 707.2 / 601.2a-f / 601.3: `face` with the cast-time values its copy stamp
-- carries laid over it, so a card carrying copiable values other than its
-- printing's is cast at the copied card's price, under its rules and as it
-- (data/scenarios/conjure's "a duplicate of a Clone costs / owes / offers /
-- takes / has" cases). A stored copy row's stamp is laid in by `lookupLayerOne`,
-- so a card that is a Missile drops its printed ones
-- (bombardment-lifts-serra-avengers-casting-restriction).
--
-- The stamp describes the card's NORMAL characteristics, so it is laid over the
-- front face alone: an Adventure (CR 716.3a) and a face-down spell (CR 708.4)
-- are cast with only their own (data/scenarios/conjure's "CR 716.3a a duplicate
-- of Flaxen Intruder"). A stamp's halves and Adventure or Omen half are already
-- the copied card's own faces.
castingFaceOf :: Object.Object -> Card.Type.Card -> Face.Face Card.Type.Card -> Face.Face Card.Type.Card
castingFaceOf obj card face = case copyStampOf obj of
  Just stamp
    | Maybe.isNothing (PC.halves stamp) && Face.name face == Face.name (Card.frontFace card) ->
        face
          { Face.manaCost = PC.manaCost stamp,
            Face.keywords = PC.keywords stamp,
            Face.castingCosts = PC.castingCosts stamp,
            Face.castingRestrictions = PC.castingRestrictions stamp,
            Face.spell = PC.spell stamp,
            Face.typeLine = TypeLine.MkTypeLine (PC.supertypes stamp) (PC.cardTypes stamp) (Subtype.Engine.inPrintedOrder stamp)
          }
  _ -> face

-- CR 707.2 / 709.3 / 716.3 / 721.3: the faces this object may be cast as. Off
-- its copy stamp when it has one, since the halves (CR 709.5b) and the
-- Adventure or Omen half (CR 716.2b, 721.2b) are copiable values
-- (data/scenarios/conjure's "CR 707.2/709.5b a duplicate of a copied Room is
-- cast as a door" and "CR 707.2/716.2b a duplicate of a Clone of Flaxen
-- Intruder is cast as Welcome Home").
castableFacesOf :: Object.Object -> Card.Type.Card -> [Face.Face Card.Type.Card]
castableFacesOf obj card = case copyStampOf obj of
  Nothing -> Card.castableFaces card
  Just stamp -> case PC.halves stamp of
    Just halves -> Card.castableFaces halves
    Nothing -> castingFaceOf obj card (Card.frontFace card) : Maybe.maybeToList (PC.alternativeSpell stamp)

-- CR 305.1 / 707.2: the faces this object may be PLAYED as a land. A copy
-- stamp's card types decide: a card carrying a land's copiable values plays as
-- that land (data/scenarios/conjure's "CR 707.2/305.1 a duplicate of a Clone of
-- Dryad Arbor"), and one carrying anything else offers no land face, the printed
-- card's back face included (CR 707.8;
-- bombardment-leaves-a-forest-no-land-to-play).
landFacesOf :: Object.Object -> Card.Type.Card -> [(Maybe CardName.CardName, Face.Face Card.Type.Card)]
landFacesOf obj card = case copyStampOf obj of
  Nothing -> Card.landFaces card
  Just stamp
    | Set.member CardType.Land (PC.cardTypes stamp) -> [(Nothing, castingFaceOf obj card (Card.frontFace card))]
    | otherwise -> []

-- castableFacesOf of the object as layer 1a leaves it
-- (bombardment-leaves-a-split-card-no-half-to-cast-for-its-own-cost).
castableFacesOfId :: ObjectId.ObjectId -> GameState.GameState -> [Face.Face Card.Type.Card]
castableFacesOfId oid gs = case (lookupLayerOne oid gs, cardOf oid gs) of
  (Just obj, Just card) -> castableFacesOf obj card
  _ -> []

-- CR 601.2b-f: the face `name` names among castableFacesOf's, with the stamp's
-- cast-time values laid over it -- what a proposed cast is gated and priced on.
castingFaceNamed :: Object.Object -> Card.Type.Card -> CardName.CardName -> Face.Face Card.Type.Card
castingFaceNamed obj card name = case copyStampOf obj >>= stampHalfNamed name of
  Just half -> half
  Nothing -> castingFaceOf obj card (resolveFace (Just name) card)

stampHalfNamed :: CardName.CardName -> PC.ProjectedCharacteristics -> Maybe (Face.Face Card.Type.Card)
stampHalfNamed name stamp =
  Foldable.asum
    [ PC.halves stamp >>= Card.faceNamed name,
      Foldable.find ((== name) . Face.name) (Maybe.maybeToList (PC.alternativeSpell stamp))
    ]

-- CR 709.3b / 716.3b / 721.3b: the stamp's half this object's chosen name
-- (Object.face) singles out.
copiedHalfOf :: Object.Object -> Maybe (Face.Face Card.Type.Card)
copiedHalfOf obj = do
  name <- shownFace obj
  stamp <- copyStampOf obj
  stampHalfNamed name stamp

-- CR 716.2b / 721.2b: the Adventure or Omen half this object has, a copiable
-- value.
alternativeSpellOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
alternativeSpellOf = faceUpCopiable (copiableOf PC.alternativeSpell Card.alternativeSpellFace)

-- CR 723.2a / 723.2b: the PREPARE SPELL this object has, a copiable value, in
-- every zone. CR 723.3c's "ignoring other exceptions" is about CR 707.9's riders
-- and does not license reading the printed card (data/scenarios/preparation's "CR
-- 723.2b a Clone of the Aviator becomes prepared and mints a Jump copy").
prepareSpellOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
prepareSpellOf = faceUpCopiable (copiableOf PC.prepare Card.prepareFace)

-- halvesCardOf by id. Every zone, unlike resolveFaceFor's own gate: CR 709.5b
-- makes the halves copiable on the stack too, where CR 709.5c's designations are
-- the battlefield's alone.
halvesOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Card.Type.Card
halvesOf = faceUpCopiable halvesCardOf

-- CR 709.5 / 709.5c: is this object's copiable rules text a set of HALVES it
-- copied, to be read against its own unlocked designations? One fork for the
-- values and for the mana value (`manaCostFacesOf`), so they agree.
--
-- The BATTLEFIELD conjunct is resolveFaceFor's own: only there do CR 709.5c's
-- designations exist, so a card in a graveyard that became a copy of a Room
-- keeps CR 709.4's combined view.
--
-- The second disjunct is a spell cast as one of its stamp's halves, or as its
-- Adventure or Omen half (CR 709.3b, 716.3b, 721.3b), which has only that
-- half's characteristics.
--
-- `obj` is the object as stored, and `snapshot` its stamp as layer 1a leaves
-- it.
derivesFromCopiedHalves :: Object.Object -> PC.ProjectedCharacteristics -> Bool
derivesFromCopiedHalves obj snapshot =
  (Maybe.isJust (PC.halves snapshot) && Object.zone obj == Zone.Battlefield)
    || Maybe.isJust (copiedHalfOf obj)

-- The face of the card an object is showing. Nothing when the id is unknown or
-- the object has no card behind it (CR 405.1).
--
-- The seam every characteristic read goes through, so CR 708.2's substitution is
-- HERE and nowhere else: a face-down object's listed values are its COPIABLE
-- values (CR 613.2b's layer 1b), not a continuous effect.
faceOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
faceOf oid gs = faceOfObject gs =<< lookupLayerOne oid gs

-- `faceOf` for a caller that already holds the object: ONE lookup, since the
-- projection's CR 113.6 walks read a face per card in every hand and library.
faceOfObject :: GameState.GameState -> Object.Object -> Maybe (Face.Face Card.Type.Card)
faceOfObject gs obj = case Object.facing obj of
  Facing.FaceDown state -> Just (Card.faceDownFace (FaceDownState.listed state))
  Facing.FaceUp -> case cardOfSource gs (Just (Object.source obj)) of
    Nothing -> Nothing
    Just card -> Just $! resolveFaceFor (Just obj) card

-- CR 201.1 / 709.4a. EMPTY for a face-down object (CR 708.2a) and for an id with
-- no card behind it (CR 405.1).
namesOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set CardName.CardName
namesOf oid gs = case fmap Object.facing (lookupObject oid gs) of
  Just (Facing.FaceDown _) -> Set.empty
  _ -> maybe Set.empty (namesFor (lookupLayerOne oid gs) . Printing.card) (printingOfObject oid gs)

-- CR 207.5: the colours circled on the printing behind an object. None for a
-- face-down object (CR 708.2a).
circledOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set Color.Color
circledOf oid gs = case fmap Object.facing (lookupObject oid gs) of
  Just (Facing.FaceDown _) -> Set.empty
  _ -> foldMap Printing.circled (printingOfObject oid gs)

-- `faceOf` IGNORING CR 708.2's substitution, for the morph and disguise costs a
-- face-down permanent would have face up (CR 702.37e, 702.168d) and for CR
-- 708.8's turning face up. Any other characteristic read wants faceOf.
faceUpFaceOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
faceUpFaceOf oid gs = do
  printing <- printingOfObject oid gs
  Just (resolveFaceFor (lookupObject oid gs) (Printing.card printing))

-- The faces a mana value is read off, which the caller adds up. Every mana
-- value read goes through here rather than faceOf: CR 712.6d takes a
-- transformed permanent's from its FRONT face.
--
-- SEVERAL faces because a melded permanent sums its cards' front faces (CR
-- 202.3c, 713.5c); an object with no card behind it answers none.
--
-- CR 708.2a's "no mana cost" is asked FIRST, ahead of the meld read and of CR
-- 712.6d. An object rebuilt from copied halves (CR 707.2 / 709.5) has the mana
-- costs those halves leave showing and none of its own card's, so it too is
-- asked ahead of them (data/scenarios/room's "CR 709.5, 202.3a" and "CR 709.5,
-- 202.3c", data/scenarios/conjure's "CR 709.3b, 202.3d").
manaCostFacesOf :: ObjectId.ObjectId -> GameState.GameState -> Seq.Seq (Face.Face Card.Type.Card)
manaCostFacesOf oid gs =
  let copiedHalvesFace = do
        obj <- lookupObject oid gs
        layered <- lookupLayerOne oid gs
        stamp <- copyStampOf layered
        Monad.guard (derivesFromCopiedHalves obj stamp)
        faceOfObject gs layered
   in case fmap Object.facing (lookupObject oid gs) of
        Just (Facing.FaceDown state) -> Seq.singleton (Card.faceDownFace (FaceDownState.listed state))
        _ | Just face <- copiedHalvesFace -> Seq.singleton face
        _ -> case fmap (meldComponentsOf . Object.source) (lookupObject oid gs) of
          -- CR 202.3c: each COMPONENT's front face, and never the combined face
          -- (CR 713.5c), which prints no mana cost.
          Just components | not (Seq.null components) -> foldMap (frontFaceOfPrinting gs) components
          _ -> Seq.fromList . Maybe.maybeToList $ do
            printing <- printingOfObject oid gs
            let card = Printing.card printing
            Just (Card.manaCostFace card (resolveFaceFor (lookupLayerOne oid gs) card))

-- `componentsOf` NARROWED to a merged permanent (CR 731.2), TOP TO BOTTOM, for
-- CR 702.140e's abilities. UNFLATTENED: CR 713.5c gives a melded component only
-- its combined back face's abilities, and for the same reason a melded permanent
-- itself answers empty.
mergeComponentsOf :: Source.Source -> Seq.Seq PrintingId.PrintingId
mergeComponentsOf source = case source of
  Source.OfMerge components -> fmap (printingOfComponent . ShownComponent.component) (Seq.fromList (NonEmpty.toList components))
  Source.OfMeld _ -> Seq.empty
  -- No copy of a card is on the battlefield to be merged INTO.
  Source.OfCardCopy _ -> Seq.empty
  Source.OfCard _ -> Seq.empty
  Source.OfToken _ -> Seq.empty
  Source.OfAbility _ -> Seq.empty
  Source.OfTrigger _ -> Seq.empty
  Source.OfEmblem _ -> Seq.empty
  Source.OfSpellCopy _ -> Seq.empty
  Source.OfInherentTrigger _ -> Seq.empty

-- `componentsOf` NARROWED to a melded permanent (CR 202.3c), which one whose
-- back face a card became is not: it has its front face's mana value (CR 202.3b)
-- and turns over.
meldComponentsOf :: Source.Source -> Seq.Seq PrintingId.PrintingId
meldComponentsOf source = case source of
  Source.OfMeld meld
    | MeldSource.kind meld == MeldKind.Melded -> Seq.fromList (fmap ComponentCard.printing (NonEmpty.toList (MeldSource.components meld)))
    | otherwise -> Seq.empty
  -- Empty even when the topmost component is a MELDED one: CR 731.2a's copiable
  -- effect carries that component's mana value onto the permanent at the merge
  -- (Parun.Engine.Binding.setMergeCopy).
  Source.OfMerge _ -> Seq.empty
  Source.OfCard _ -> Seq.empty
  Source.OfToken _ -> Seq.empty
  Source.OfAbility _ -> Seq.empty
  Source.OfTrigger _ -> Seq.empty
  Source.OfEmblem _ -> Seq.empty
  Source.OfSpellCopy _ -> Seq.empty
  Source.OfCardCopy _ -> Seq.empty
  Source.OfInherentTrigger _ -> Seq.empty

-- CR 108.1's Oracle card reference, as far as this game knows it: every face of
-- every card an object is or is represented by (CR 108.2, 713.8, 731.2), every
-- card a player holds outside the game (CR 400.11a), and every card
-- Prompt.LookUpCard answered with (Bookkeeping.lookedUp). Keyed by name, each
-- paired with the view it is judged by (Card.referenceViews).
--
-- A token, an emblem and a copy are no card (CR 108.2) and are left out. A
-- melded permanent brings its combined back face too (CR 713.1a); the card made
-- of a card and its new back face is no card of the reference.
referenceFaces :: GameState.GameState -> Map.Map CardName.CardName (Face.Face Card.Type.Card)
referenceFaces gs =
  let ofSource source = case source of
        Source.OfCard pid -> Seq.singleton pid
        Source.OfMeld meld
          | sourceIsBacked source -> cardPrintings source
          | otherwise -> MeldSource.result meld <| cardPrintings source
        Source.OfMerge _ -> cardPrintings source
        Source.OfToken _ -> Seq.empty
        Source.OfAbility _ -> Seq.empty
        Source.OfTrigger _ -> Seq.empty
        Source.OfEmblem _ -> Seq.empty
        Source.OfSpellCopy _ -> Seq.empty
        Source.OfCardCopy _ -> Seq.empty
        Source.OfInherentTrigger _ -> Seq.empty
      cardPrintings source = foldMap cardPrinting (componentsOf source)
      cardPrinting component = case component of
        MergeComponent.OfCard card -> Seq.singleton (ComponentCard.printing card)
        MergeComponent.OfMeld meld -> foldMap cardPrinting (meldCardComponents meld)
        MergeComponent.OfToken _ _ -> Seq.empty
      pids =
        Set.unions
          [ Set.fromList (foldMap (Foldable.toList . ofSource . Object.source) (Map.elems (GameState.objects gs))),
            foldMap (Map.keysSet . Player.outsideTheGame) (GameState.players gs),
            Bookkeeping.lookedUp (GameState.bookkeeping gs)
          ]
   in Map.fromList (foldMap (\pid -> foldMap Card.referenceViews (cardOfPrinting pid gs)) (Set.toList pids))

-- CR 202.3c. Empty for a printing the game does not know.
frontFaceOfPrinting :: GameState.GameState -> PrintingId.PrintingId -> Seq.Seq (Face.Face Card.Type.Card)
frontFaceOfPrinting gs pid = maybe Seq.empty (Seq.singleton . Card.frontFace . Printing.card) (printingOf pid gs)

-- CR 702.47c: the rules text each card spliced onto a spell gave it, as mode
-- instances after the spell's own (CR 702.47b), numbered in the order its
-- controller chose. The one reader of the spell text Object.spliced adds, so the
-- announcement's targets, CR 608.2b's re-check and the resolution see the same
-- text.
--
-- Unprinted: a modal card with splice, which would need CR 700.2's choice made
-- for its added text. Every mode is taken, each once.
splicedModes :: Object.Object -> GameState.GameState -> [(ModeInstance.ModeInstance, Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
splicedModes obj gs =
  let spliceOf k face =
        let modal = Face.spell face
            every = Seq.fromList (fmap ModeIndex.MkModeIndex (List.genericTake (Modal.modeCount modal) [0 ..]))
         in fmap (\(mi, mode) -> (mi {ModeInstance.splice = k}, mode)) (Card.chosenModes every face)
   in Foldable.concat (zipWith spliceOf [1 ..] (Foldable.concatMap (Foldable.toList . frontFaceOfPrinting gs) (Object.spliced obj)))

-- CR 702.47c: the keywords each card spliced onto a spell gave it, every
-- instance counting. Splice itself is left out: it functions only in a hand (CR
-- 702.47a).
--
-- Unprinted: a card with splice and an ability that is neither a keyword nor a
-- spell ability, which the spell would gain as well; Parun.CardSpec's "CR
-- 702.47c no card writes splice beside an ability no spell gains" keeps it out
-- of card data.
splicedKeywords :: Object.Object -> GameState.GameState -> Map.Map Keyword.Keyword Natural.Type.Natural
splicedKeywords obj gs =
  let isSplice keyword = case keyword of
        Keyword.Splice _ -> True
        _ -> False
      handed face = Map.filterWithKey (\keyword _ -> not (isSplice keyword)) (Face.keywords face)
   in Map.unionsWith (+) (fmap handed (splicedFaces obj gs))

-- CR 702.47a: the front face of each card spliced onto a spell, in the order
-- chosen (CR 702.47b).
splicedFaces :: Object.Object -> GameState.GameState -> [Face.Face Card.Type.Card]
splicedFaces obj gs = Foldable.concatMap (Foldable.toList . frontFaceOfPrinting gs) (Object.spliced obj)

-- CR 702.47a / 608.2h: the names of the cards spliced onto the spell this id
-- names, live or as it last existed, so a countered spell still answers. Each
-- card's names as it is in the hand it stayed in (CR 709.4a).
splicedNamesOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set CardName.CardName
splicedNamesOf oid gs =
  let printings = Maybe.fromMaybe Seq.empty (liveOrLastKnown Object.spliced LastKnown.spliced oid gs)
   in foldMap (\pid -> foldMap (Card.combinedNames . Printing.card) (printingOf pid gs)) printings

-- CR 702.47d: the target slots the spliced text adds, under the names
-- Modal.instanceSlot gives them apart from the spell's own.
splicedTargetSlots :: Object.Object -> GameState.GameState -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
splicedTargetSlots obj gs = Map.unions (fmap (uncurry Modal.modeInstanceTargetSlots) (splicedModes obj gs))

-- `faceOf` for an object that may already be gone (CR 608.2h). A live object
-- answers as faceOf does, CR 708.2's substitution included; a departed one
-- falls back to the combined view, LastKnown.face not being asked (#654). A
-- departed face-down permanent was revealed as it left anyway (CR 708.9).
faceOfWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
faceOfWithLastKnown oid gs = case fmap Object.facing (lookupObject oid gs) of
  Just (Facing.FaceDown state) -> Just (Card.faceDownFace (FaceDownState.listed state))
  _ -> do
    card <- cardOfWithLastKnown oid gs
    Just (resolveFaceFor (lookupLayerOne oid gs) card)

-- CR 603.7: the delayed triggered abilities declared on the PRINTED face `oid`
-- is showing, departed or not (CR 608.2h). A copy's are its copiable values'
-- instead (CR 707.2), which PC.delayedAbilities carries.
--
-- The face-up face only, unlike declaredDelayedAbility: a zone-functioning
-- question is asked of the face the ability was read off.
--
-- Over EVERY card representing the object (CR 702.140e), left-biased to the
-- topmost. Parun.CardSpec's D4 dataflow lint keeps a name local to the face
-- that arms it.
delayedAbilitiesOf :: ObjectId.ObjectId -> GameState.GameState -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
delayedAbilitiesOf oid gs = Map.unions (fmap Face.delayedAbilities (facesOfWithLastKnown oid gs))

-- CR 603.7: the text an Effect.ArmDelayedTrigger's or a Parun.Types.WhenSpent's
-- name resolves to, off the PRINTED card. The fallback behind
-- Parun.Engine.Projection.declaredDelayedAbility, which reads the projected
-- text first (CR 707.2).
--
-- The face that is up first, then the card's other faces: Ratchet, Field Medic
-- converts and arms its reflexive in ONE clause, so by the time the arm runs
-- the face that declared the ability is no longer the one up. Parun.CardSpec's
-- per-FACE D4 dataflow lint keeps the fallback from picking up another face's
-- ability.
declaredDelayedAbility :: ObjectId.ObjectId -> AbilityName.AbilityName -> GameState.GameState -> Maybe (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
declaredDelayedAbility source name gs =
  let onFace = Map.lookup name (delayedAbilitiesOf source gs)
      onCard =
        Maybe.listToMaybe
          ( Foldable.concatMap
              (Maybe.mapMaybe (Map.lookup name . Face.delayedAbilities) . NonEmpty.toList . Card.Type.faces)
              (cardsOfWithLastKnown source gs)
          )
   in Foldable.asum [onFace, onCard]

-- CR 603.7a: the delayed ability an arm CARRIES, which a quoted ability's arm
-- does so the text travels with every grant and copy of the quotation (CR
-- 613.1f, CR 707.9a). Nothing for an arm that only names one, and for a carried
-- ability of any other kind, which Parun.AbilitySlotLintSpec rejects.
carriedDelayedAbility :: ArmDelayedTrigger.ArmDelayedTrigger (GrantedAbility.GrantedAbility card) -> Maybe (TriggeredAbility.TriggeredAbility card (GrantedAbility.GrantedAbility card))
carriedDelayedAbility arm = case ArmDelayedTrigger.ability arm of
  Just (GrantedAbility.Triggered ability) -> Just ability
  _ -> Nothing

-- CR 702.140e: the faces of every card representing `oid`, topmost first. For CR
-- 603.7, whose declarations are card data rather than a characteristic.
facesOfWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> [Face.Face Card.Type.Card]
facesOfWithLastKnown oid gs =
  Maybe.maybeToList (faceOfWithLastKnown oid gs)
    <> Maybe.mapMaybe
      (fmap (resolveFaceFor (lookupObject oid gs)) . flip cardOfPrinting gs)
      -- The head is the topmost component, which faceOfWithLastKnown already
      -- answered with, CR 708.2's substitution applied.
      (drop 1 (Foldable.toList (foldMap mergeComponentsOf (sourceOfWithLastKnown oid gs))))

-- CR 702.140e: `cardOfWithLastKnown` over every card representing `oid`, topmost
-- first.
cardsOfWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> [Card.Type.Card]
cardsOfWithLastKnown oid gs =
  Maybe.maybeToList (cardOfWithLastKnown oid gs)
    <> Maybe.mapMaybe
      (\x -> cardOfPrinting x gs)
      (drop 1 (Foldable.toList (foldMap mergeComponentsOf (sourceOfWithLastKnown oid gs))))

sourceOfWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe Source.Source
sourceOfWithLastKnown = liveOrLastKnown Object.source LastKnown.source

-- The face an object shows or last showed, as shownFace names it.
shownFaceWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe CardName.CardName
shownFaceWithLastKnown oid gs = Monad.join (liveOrLastKnown shownFace LastKnown.face oid gs)

-- CR 108.3 / 608.2h (data/scenarios/count's cr-108-3-* scenarios). Read off the
-- object rather than a projected view, since nothing moves ownership.
ownerWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
ownerWithLastKnown = liveOrLastKnown Object.owner LastKnown.owner

-- CR 113.7a / 608.2h: `live` of the object while the id names one, else
-- `remembered` of the record filed under it as it left. THE liveness test every
-- last-known reader shares (Parun.DamageSpec's "CR 608.2h a live source reads
-- LIVE, even with a last-known entry filed under its id").
liveOrLastKnown :: (Object.Object -> a) -> (LastKnown.LastKnown -> a) -> ObjectId.ObjectId -> GameState.GameState -> Maybe a
liveOrLastKnown live remembered oid gs = case lookupObject oid gs of
  Just obj -> Just (live obj)
  Nothing -> fmap remembered (Map.lookup oid (Snapshots.lastKnown (GameState.snapshots gs)))

-- CR 113.7a / 608.2h: liveOrLastKnown's writer, so what is written is what is
-- read back.
overLiveOrLastKnown :: (Object.Object -> Object.Object) -> (LastKnown.LastKnown -> LastKnown.LastKnown) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
overLiveOrLastKnown live remembered oid gs = case lookupObject oid gs of
  Just _ -> gs {GameState.objects = Map.adjust live oid (GameState.objects gs)}
  Nothing -> gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.lastKnown = Map.adjust remembered oid (Snapshots.lastKnown (GameState.snapshots gs))}}

-- CR 608.2h: only when the id names nothing, so a caller falls through to its
-- live reader.
lastKnownOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe LastKnown.LastKnown
lastKnownOf oid gs = Monad.join (liveOrLastKnown (const Nothing) Just oid gs)

-- CR 107.3m: the value of X announced for the spell that became this object,
-- and 0 for every object no such spell stands behind. Read off the OBJECT, not
-- the projection: an announcement is not a characteristic, and CR 707.2 copies
-- X only for an object on the stack, so an entry copy clears it (CR 107.3j). A
-- source already gone answers from its last known information (CR 113.7a;
-- cr-107-3m-a-gadwick-lost-to-the-legend-rule-still-draws-its-x).
announcedXOf :: ObjectId.ObjectId -> GameState.GameState -> Natural.Type.Natural
announcedXOf oid gs = Maybe.fromMaybe 0 (Monad.join (liveOrLastKnown Object.announcedX LastKnown.announcedX oid gs))

-- CR 708.2 / 708.8 over ONE object: write which face it is showing, and give it
-- CR 613.7f's new timestamp.
--
-- The STAMP is written on the battlefield (CR 110.1) and, for CR 613.7j, on a
-- command-zone card turning face up (CR 702.106c;
-- data/scenarios/conspiracy's cr-613-7j). The gate keeps any other road from
-- silently restamping a face-down card in exile, whose stamp names its
-- Parun.Types.Pile.
--
-- CR 613.7k: the stickers on it take new timestamps right after its own
-- (data/scenarios/sticker/cr-613-7k-a-turned-up-permanent-s-name-sticker-restamps-after-an-earlier-witness-protection.json).
turnFacing :: Facing.Facing -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
turnFacing facing oid gs =
  let (ts, stamped) = freshTimestamp gs
      restamps = Set.member oid (GameState.battlefield gs) || (Set.member oid (GameState.command gs) && facing == Facing.FaceUp)
      next = if restamps then stamped else gs
      adjust o = (withFacing facing o) {Object.timestamp = if restamps then ts else Object.timestamp o}
      turned = (unstashStoredCopies oid next) {GameState.objects = Map.adjust adjust oid (GameState.objects next)}
   in if restamps then restampStickers oid turned else turned

-- CR 731.2f: `object` showing `facing`, and for a merged permanent every
-- component with it (Parun.MutateSpec's "CR 731.2i a merged permanent that was
-- face down transforms once turned face up").
--
-- A component turned face up gives the pile its abilities from then on
-- (Binding.unstashMergeCopy; data/scenarios/mutate's "CR 708.2 a face-down
-- component gives its face-up pile none of its card's abilities").
withFacing :: Facing.Facing -> Object.Object -> Object.Object
withFacing facing object = case Object.source object of
  Source.OfMerge components ->
    object
      { Object.facing = facing,
        Object.source = Source.OfMerge (fmap (\shown -> shown {ShownComponent.facing = facing}) components),
        Object.bindings = Binding.unstashMergeCopy (Object.bindings object)
      }
  _ -> object {Object.facing = facing}

-- CR 712.13 / 713.7 / 731.2j: may this permanent not be turned face down? Read
-- off the cards (cardOf, componentsOf), never the projection: a Clone copying a
-- double-faced permanent is one-faced (CR 701.27d).
isDoubleFacedPermanent :: ObjectId.ObjectId -> GameState.GameState -> Bool
isDoubleFacedPermanent oid gs = case lookupObject oid gs of
  Nothing -> False
  Just object ->
    let components = componentsOf (Object.source object)
        cards =
          if Seq.null components
            then Foldable.toList (cardOf oid gs)
            else Maybe.mapMaybe (cardOfSource gs . Just . sourceOfComponent) (Foldable.toList components)
     in Foldable.any Card.refusesFaceDown cards

-- CR 701.27a over ONE object: turn it over, or leave the map as it was. The
-- opcode adds CR 701.27g's already-turned gate.
--
-- TWO stamps: Object.turnedOverAt takes the caller's `now`, one for every
-- permanent turned at once (CR 608.2f), so CR 701.27g cannot tell simultaneous
-- victims apart; Object.timestamp takes a fresh one PER PERMANENT (CR 613.7g),
-- because Projection's abilityRemovalAfter rests on two objects never sharing
-- one. The callers order the ids first (CR 613.7m, Parun.Engine.Restamp.order).
--
-- CR 613.7k: the stickers on it take new timestamps right after its own. A
-- regression fence: no test transforms a stickered permanent.
--
-- A MERGED permanent takes Object.turnedOverAt alone, and no sticker restamp
-- (CR 731.2i, `takesTurnStamp`).
turnFaceOver :: Timestamp.Timestamp -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
turnFaceOver now oid gs = case turnsTo oid gs of
  Just turned
    | takesTurnStamp oid gs ->
        let (ts, stamped) = freshTimestamp gs
         in restampStickers oid stamped {GameState.objects = Map.insert oid turned {Object.turnedOverAt = Just now, Object.timestamp = ts} (GameState.objects stamped)}
    | otherwise -> (turnStoredCopies oid gs) {GameState.objects = Map.insert oid turned {Object.turnedOverAt = Just now} (GameState.objects gs)}
  Nothing -> gs

-- This board with `side` the third side of the transformed token `oid`, which
-- Card.nextFace turns it to. Nothing for a permanent that is no transformed
-- token. One that shows a third side turns to nothing, so no caller gives it
-- another (docs/decisions/what-a-tokens-third-side-is.md).
--
-- A token copy's own stamps are of the two faces it was created with, so they
-- go and its card answers; a copy effect over it stays (CR 701.27c).
withThirdSide :: Card.Type.Card -> ObjectId.ObjectId -> GameState.GameState -> Maybe GameState.GameState
withThirdSide side oid gs = do
  object <- lookupObject oid gs
  pid <- case Object.source object of
    Source.OfToken x -> Just x
    _ -> Nothing
  card <- cardOfPrinting pid gs
  Monad.guard (isTransformedPermanent oid gs)
  let (sided, interned) = intern (Printing.ofCard card {Card.Type.faces = Card.Type.faces card <> Card.Type.faces side}) gs
  pure interned {GameState.objects = Map.insert oid object {Object.source = Source.OfToken sided, Object.bindings = Binding.withoutCreatedCopy (Object.bindings object)} (GameState.objects interned)}

-- CR 613.7g: a merged permanent takes no new timestamp, CR 731.2i saying it is
-- not double-faced (Parun.MutateSpec's "CR 731.2i each double-faced component
-- of a merged permanent turns over on its own").
takesTurnStamp :: ObjectId.ObjectId -> GameState.GameState -> Bool
takesTurnStamp oid gs = case fmap Object.source (lookupObject oid gs) of
  Just (Source.OfMerge _) -> False
  _ -> True

-- `turnFaceOver`'s write as a counterfactual board, with no battlefield gate
-- and no stamp. For CR 731.2i.
--
-- Asked of the object FACE UP: a face-down merge target turns face up, every
-- component with it, before it can transform (CR 731.2f), so CR 712.12a's
-- refusal in `turnedObject` is not this reading's (Parun.MutateSpec's "CR 731.2i
-- a merged permanent that was face down transforms once turned face up"). A
-- face-up pile's face-down component stays face down here and does not turn
-- (`componentTurnsTo`).
withFaceTurned :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
withFaceTurned oid gs =
  let up = gs {GameState.objects = Map.adjust (\o -> if Facing.isFaceDown (Object.facing o) then withFacing Facing.FaceUp o else o) oid (GameState.objects gs)}
   in case lookupObject oid up >>= \object -> turnedObject object up of
        Just turned -> (turnStoredCopies oid up) {GameState.objects = Map.insert oid turned (GameState.objects up)}
        Nothing -> up

-- CR 731.2i under a stored copy row: a merge applied over the row turns with
-- the permanent, so each row covering `oid` that carries a turned reading
-- swaps it in. Only a merge writes that reading
-- (Parun.Engine.Event.Merge.merge), on a row carved out for its permanent alone,
-- so no other object's row is touched.
turnStoredCopies :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
turnStoredCopies oid gs =
  let turn row = case ActiveCopy.turned row of
        Just turned | copyCovers gs oid row -> row {ActiveCopy.snapshot = turned, ActiveCopy.turned = Just (ActiveCopy.snapshot row)}
        _ -> row
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.copyEffects = fmap turn (StoredEffects.copyEffects (GameState.stored gs))}}

-- CR 731.2f under a stored copy row: a merge applied over the row turns its
-- face-down components up with the permanent, so each row covering `oid` that
-- carries a face-up reading swaps it in. Only a merge writes that reading, on a
-- row carved out for its permanent alone (data/scenarios/mutate's "CR 731.2f a
-- pile under Mirrorweave's copy gains its face-down component's abilities on its
-- turn").
unstashStoredCopies :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
unstashStoredCopies oid gs =
  let unstash row = case ActiveCopy.up row of
        Just up | copyCovers gs oid row -> row {ActiveCopy.snapshot = up, ActiveCopy.turned = Nothing, ActiveCopy.up = Nothing}
        _ -> row
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.copyEffects = fmap unstash (StoredEffects.copyEffects (GameState.stored gs))}}

-- CR 710.2 over ONE object. No timestamp, unlike `turnFaceOver` above: CR 613.7
-- names no rule for flipping. Idempotent (CR 710.4).
flipPermanent :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
flipPermanent oid gs
  | flipsOver oid gs = withFlipped True oid gs
  | otherwise = gs

-- | CR 710.2 asked rather than performed: may this permanent flip? Not off the
-- battlefield (CR 710.1b, 110.5d).
--
-- Off the COPIABLE values and not the printed card (CR 707.3; the flip scenario
-- "CR 707.3 a Clone of Akki Lavarunner flips into Tok-Tok, and a Clone of that is
-- Akki"). A flip card merged UNDER another component counts too (CR 731.2h; the
-- mutate scenario "CR 731.2h a merged permanent flips for a flip component that
-- is not its topmost one").
flipsOver :: ObjectId.ObjectId -> GameState.GameState -> Bool
flipsOver oid gs = Set.member oid (GameState.battlefield gs) && hasFlipHalf oid gs

-- | CR 613.1a / 611.2: the copiable values a STORED copy effect is giving this
-- object; Nothing where no row covers it. The object reverts to the stamp
-- underneath once the row is swept.
--
-- The LATEST row wins (CR 613.7), because a copy effect REPLACES copiable
-- values, and a row that ends first reveals an older one still running. A row
-- still covering an object always outranks its stamp: `supersedeStoredCopies`
-- below takes the object out of every row as a later stamp is written, and a
-- merge re-reads each row it keeps.
storedCopyOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PC.ProjectedCharacteristics
storedCopyOf oid = fmap ActiveCopy.snapshot . latestStoredCopy oid

-- CR 707.2: `face` with the spell abilities and type line of the stored copy
-- row covering the spell `oid` laid over it. The face a card that is a Missile
-- is cast as and, once Parun.Engine.Cast.followCopyIntoSpell has carried the row
-- onto the spell, resolved as.
storedCopyFace :: ObjectId.ObjectId -> GameState.GameState -> Face.Face Card.Type.Card -> Face.Face Card.Type.Card
storedCopyFace oid gs face = case storedCopyOf oid gs of
  Nothing -> face
  Just copied -> face {Face.spell = PC.spell copied, Face.typeLine = TypeLine.MkTypeLine (PC.supertypes copied) (PC.cardTypes copied) (Subtype.Engine.inPrintedOrder copied)}

latestStoredCopy :: ObjectId.ObjectId -> GameState.GameState -> Maybe ActiveCopy.ActiveCopy
latestStoredCopy oid gs = case StoredEffects.copyEffects (GameState.stored gs) of
  -- Nearly every state, on a read every walk makes of every object.
  [] -> Nothing
  rows -> Maybe.listToMaybe . List.sortOn (Ord.Down . copyRowTimestamp gs) $ filter (copyCovers gs oid) rows

-- | Does this stored copy effect cover the object right now? A fixed set's
-- member (CR 611.2c), or what the row's source is attached to while the source
-- is phased in on the battlefield (CR 611.3a, 611.3b, 702.26b), where no later
-- copy effect took it over since the source was last restamped (CR 613.7,
-- 613.7e) -- or, for one attachment carved off such a row, where the source
-- has not been restamped since.
copyCovers :: GameState.GameState -> ObjectId.ObjectId -> ActiveCopy.ActiveCopy -> Bool
copyCovers gs oid row =
  let hostedUnder current = case lookupObject (ActiveCopy.source row) gs of
        Just src ->
          Set.member (ActiveCopy.source row) (GameState.battlefield gs)
            && hostOf (ActiveCopy.source row) gs == Just oid
            && current (Object.timestamp src)
        Nothing -> False
   in case ActiveCopy.covers row of
        CopyCoverage.These oids -> Set.member oid oids
        CopyCoverage.SourceHost overtaken -> hostedUnder (\ts -> Map.lookup oid overtaken /= Just ts)
        -- The timestamp check is a regression fence: once the source is attached
        -- again, its own row covers the host under a later timestamp and outranks
        -- this one (CR 613.7e).
        CopyCoverage.Attachment host -> oid == host && hostedUnder (== ActiveCopy.timestamp row)

-- | CR 613.7: the timestamp a stored copy effect is ordered by -- its own, or
-- for a static ability's following its source's attachment, the source's (CR
-- 613.7a), which CR 613.7e renews each time it becomes attached and CR 613.7m
-- may reorder (Parun.Engine.Restamp).
copyRowTimestamp :: GameState.GameState -> ActiveCopy.ActiveCopy -> Timestamp.Timestamp
copyRowTimestamp gs row = case ActiveCopy.covers row of
  CopyCoverage.These _ -> ActiveCopy.timestamp row
  CopyCoverage.Attachment _ -> ActiveCopy.timestamp row
  CopyCoverage.SourceHost _ -> maybe (ActiveCopy.timestamp row) Object.timestamp (lookupObject (ActiveCopy.source row) gs)

-- | CR 607.5: the acquisition of the abilities layer 1a leaves this object: the
-- latest stored copy effect covering it, named by its timestamp, and otherwise
-- the one its copy binding records (Object.acquisition), through CR 608.2h's
-- last known information. Own for an id naming neither.
--
-- Another object's text box on it (CR 612.5) came with the exchange, by its
-- timestamp
-- (data/scenarios/projection/cr-607-5-a-kicked-ardent-soldier-with-skizzik-s-text-is-sacrificed.json).
-- One an exchange gave back keeps the acquisition it was taken with, whatever
-- copy effect lies under it (CR 613.1;
-- data/scenarios/projection/cr-607-5-a-kicked-skizzik-given-its-own-text-back-under-cytoshape-is-still-kicked.json,
-- and departed,
-- cr-607-5-a-dead-hoarding-dragon-given-its-own-text-back-under-cytoshape-returns-its-artifact).
acquisitionOf :: ObjectId.ObjectId -> GameState.GameState -> Acquisition.Acquisition
acquisitionOf oid gs = case lookupObject oid gs of
  Nothing -> maybe Acquisition.Own LastKnown.acquisition (lastKnownOf oid gs)
  Just obj -> case textBoxOn oid gs of
    Just (moved, box)
      | TextBox.holder box == oid -> TextBox.acquisition box
      | otherwise -> Acquisition.Copied moved
    Nothing -> maybe (Object.acquisition obj) (Acquisition.Copied . copyRowTimestamp gs) (latestStoredCopy oid gs)

-- CR 612.5: the text box the latest effect to replace `oid`'s put on it (CR
-- 613.7), as that effect took it, with its timestamp. Stored effects alone,
-- which keeps this PROJECTION-FREE for Parun.Engine.Projection.View's
-- ability-list readers.
textBoxOn :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Timestamp.Timestamp, TextBox.TextBox)
textBoxOn oid gs =
  let later a b = if fst b > fst a then b else a
   in case filter (not . TextBox.beside . snd) (textBoxesPutOn oid gs) of
        [] -> Nothing
        first : rest -> Just (Foldable.foldl' later first rest)

-- CR 613.7: the text boxes `oid` gained beside the one it has (textBoxOn),
-- oldest first. One gained before its text box was replaced went with it.
textBoxesBeside :: ObjectId.ObjectId -> GameState.GameState -> [(Timestamp.Timestamp, TextBox.TextBox)]
textBoxesBeside oid gs = case filter (TextBox.beside . snd) (textBoxesPutOn oid gs) of
  [] -> []
  gained -> List.sortOn fst (filter (\(ts, _) -> maybe True ((< ts) . fst) (textBoxOn oid gs)) gained)

textBoxesPutOn :: ObjectId.ObjectId -> GameState.GameState -> [(Timestamp.Timestamp, TextBox.TextBox)]
textBoxesPutOn oid gs =
  let putOn eff = case ContinuousEffect.affected eff of
        Affected.TheseObjects held | Set.member oid held -> fmap ((,) (ContinuousEffect.timestamp eff)) (Map.lookup oid =<< ContinuousEffect.textBoxes eff)
        _ -> Nothing
   in Maybe.mapMaybe putOn (StoredEffects.continuousEffects (GameState.stored gs))

-- The artist and the expansion symbol effects gave `oid`, the latest of each
-- standing (CR 613.7). Stored effects alone, no static ability making one. No
-- characteristic (CR 109.3), so read here and not in a layer, and not copiable
-- (CR 707.2).
printedChanges :: ObjectId.ObjectId -> GameState.GameState -> Map.Map PrintedQuality.PrintedQuality Text.Text
printedChanges oid gs =
  let change eff = case (ContinuousEffect.modification eff, ContinuousEffect.affected eff) of
        (Modification.SetPrinted quality (Just value), Affected.TheseObjects held) | Set.member oid held -> Just (quality, (ContinuousEffect.timestamp eff, value))
        _ -> Nothing
      later new old = if fst new > fst old then new else old
   in Map.map snd (Map.fromListWith later (Maybe.mapMaybe change (StoredEffects.continuousEffects (GameState.stored gs))))

-- CR 612.5: Nothing where `oid` carries its own text box.
textBoxMovedAt :: ObjectId.ObjectId -> GameState.GameState -> Maybe Timestamp.Timestamp
textBoxMovedAt oid gs = case textBoxOn oid gs of
  Just (moved, box) | TextBox.holder box /= oid -> Just moved
  _ -> Nothing

-- | CR 607.5: the acquisition the ability named `reader` of `oid` comes with:
-- Own for one a copy effect's exception let it keep (Binding.isKeptOn), which
-- CR 607.1a treats as printed on it, Lent for one other objects lent it, else
-- acquisitionOf. One `oid` granted itself is named for it too, and is its own
-- (CR 607.1a).
acquisitionFor :: Maybe AbilityName.AbilityName -> ObjectId.ObjectId -> GameState.GameState -> Acquisition.Acquisition
acquisitionFor reader oid gs
  | maybe False (Binding.isKeptOn oid) reader = Acquisition.Own
  | Just lenders <- NonEmpty.nonEmpty (foldMap Binding.acquiredSources reader), NonEmpty.head lenders /= oid = Acquisition.Lent lenders
  | otherwise = acquisitionOf oid gs

-- | CR 113.2c: the acquisition a memory of the ability named `reader` is kept
-- under -- how often it was used, and which modes it chose -- given the one it
-- came with. One a granter gave is that granter's whatever its bearer has since
-- become, a self-granted one among them
-- (docs/decisions/a-rider-ability-regained-from-one-granter-stays-spent.md).
rememberedUnder :: Maybe AbilityName.AbilityName -> Acquisition.Acquisition -> Acquisition.Acquisition
rememberedUnder reader acquired = maybe acquired Acquisition.Lent (NonEmpty.nonEmpty (foldMap Binding.acquiredSources reader))

-- | CR 607.5: the acquisition whose choices, stored results and entrants the
-- object resolving as `resolving`, a spell or an ability of `source`, reads off
-- `oid`. An ability reading its own source uses the one it froze as it went on
-- the stack, since it stays linked to the abilities it came with whatever that
-- source has since become, and a replacement's effects, which run as their
-- source (Scratch.replacementAcquisitions), the one it had as they began.
readingAcquisition :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> Acquisition.Acquisition
readingAcquisition resolving source gs oid
  | oid == source, Just frozen <- frozenAcquisition . Object.source =<< lookupObject resolving gs = frozen
  | oid == source, resolving == source, Just applying <- Map.lookup source (Scratch.replacementAcquisitions (GameState.scratch gs)) = applying
  | otherwise = acquisitionOf oid gs

-- | CR 607.5: the acquisition an ability on the stack froze as it went there;
-- Nothing for a spell or an inherent trigger.
frozenAcquisition :: Source.Source -> Maybe Acquisition.Acquisition
frozenAcquisition source = case source of
  Source.OfTrigger triggered -> Just (TriggeredAbilitySource.acquisition triggered)
  Source.OfAbility activated -> Just (ActivatedAbilitySource.acquisition activated)
  _ -> Nothing

-- | CR 607.5.
storedResultsUnder :: Acquisition.Acquisition -> Object.Object -> Map.Map StoredResult.StoredResult Natural.Type.Natural
storedResultsUnder acquisition = Map.findWithDefault Map.empty acquisition . Object.storedResults

-- | The marks the abilities acquired as `acquisition` made on the object's
-- tracker (CR 607.5), or had as it left (CR 608.2h).
trackerUnder :: Acquisition.Acquisition -> ObjectId.ObjectId -> GameState.GameState -> Map.Map (TrackerPlace.TrackerPlace PlayerId.PlayerId Natural.Type.Natural) Natural.Type.Natural
trackerUnder acquisition oid = Maybe.fromMaybe Map.empty . (Map.lookup acquisition Monad.<=< liveOrLastKnown Object.tracker LastKnown.tracker oid)

-- | The object with so many of each of these results stored on it no more
-- (CR 706.8b).
unstoring :: Acquisition.Acquisition -> Map.Map StoredResult.StoredResult Natural.Type.Natural -> Object.Object -> Object.Object
unstoring acquisition gone obj =
  let left have taken = if have > taken then Just (have - taken) else Nothing
   in obj {Object.storedResults = Map.filter (not . Map.null) (Map.adjust (\held -> Map.differenceWith left held gone) acquisition (Object.storedResults obj))}

-- | CR 607.2e / 607.5.
noteUnder :: Acquisition.Acquisition -> ObjectId.ObjectId -> GameState.GameState -> Maybe Noted.Noted
noteUnder acquisition oid gs = Map.lookup acquisition =<< Map.lookup oid (Links.notes (GameState.links gs))

-- CR 613.1a: the object as layer 1a leaves it -- `storedCopyOf`'s row laid into
-- its copy binding, and the object itself where no row covers it
-- (data/scenarios/room's "CR 709.5b a creature Mirrorweave makes a copy of an
-- animated Room has its halves"). A read only, never written back:
-- Parun.Engine.Expiry ends the copy by sweeping the row.
lookupLayerOne :: ObjectId.ObjectId -> GameState.GameState -> Maybe Object.Object
lookupLayerOne oid gs = (\obj -> Maybe.fromMaybe obj (storedLayerOneOf oid gs obj)) <$> lookupObject oid gs

-- `lookupLayerOne` for a caller already holding the object `oid` names, and
-- Nothing where no row covers it. A Maybe rather than the object itself, so
-- that GHC's CPR never rebuilds the whole record at a caller.
storedLayerOneOf :: ObjectId.ObjectId -> GameState.GameState -> Object.Object -> Maybe Object.Object
storedLayerOneOf oid gs obj = fmap (\stored -> obj {Object.bindings = Binding.setCopy stored (Object.bindings obj)}) (storedCopyOf oid gs)

-- CR 613.7: a copy effect stamped now is later than every stored row covering
-- these objects, and replaces their copiable values, so no such row is
-- observable on them again. Taken out of each row's coverage rather than
-- ordered at the read, because a stamp carries no timestamp; the rows stand for
-- whatever else they cover.
--
-- A row following its source's host notes the source's timestamp beside the
-- object, so the row covers it again once a re-attachment restamps the source
-- (CR 613.7e). A row covering one attachment is dropped, its timestamp being
-- fixed (data/scenarios/mutate's "a copy effect made after a merge onto
-- Metamorphic Alteration's copy outranks both").
supersedeStoredCopies :: Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
supersedeStoredCopies oids gs =
  let overtake row = case ActiveCopy.covers row of
        CopyCoverage.These covered -> Just row {ActiveCopy.covers = CopyCoverage.These (Set.difference covered oids)}
        CopyCoverage.SourceHost overtaken -> case lookupObject (ActiveCopy.source row) gs of
          Just src -> Just row {ActiveCopy.covers = CopyCoverage.SourceHost (Map.union (Map.fromSet (const (Object.timestamp src)) (Set.filter (\oid -> copyCovers gs oid row) oids)) overtaken)}
          Nothing -> Just row
        CopyCoverage.Attachment host -> if Set.member host oids then Nothing else Just row
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.copyEffects = Maybe.mapMaybe overtake (StoredEffects.copyEffects (GameState.stored gs))}}

-- | CR 710.1b / 707.3: do this object's COPIABLE values include a flip card's
-- alternative half? A copy of anything else has none whatever card is printed
-- underneath it, and a stored copy effect's row replaces the merge's stamp,
-- flipped reading and all
-- (data/scenarios/mutate/cr-707-3-mirrorweave-makes-a-flipped-merged-permanent-a-copy-of-a-creature-with-.json).
--
-- Every zone, since a copy effect may read a card in a graveyard.
hasFlipHalf :: ObjectId.ObjectId -> GameState.GameState -> Bool
hasFlipHalf oid gs =
  let flipHalf = copiableOf (Monad.void . PC.flipped) (Monad.void . Card.flippedFace)
   in Maybe.isJust (faceUpCopiable flipHalf oid gs)

-- CR 110.5: `flipPermanent`'s write, and a counterfactual board copy readers ask.
withFlipped :: Bool -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
withFlipped status oid gs = gs {GameState.objects = Map.adjust (\o -> o {Object.flipped = status}) oid (GameState.objects gs)}

-- | CR 701.27a asked rather than performed: this permanent as it WOULD be once
-- turned over. Nothing where the turn is declined: off the battlefield (CR
-- 110.1), no card behind it (CR 405.1), a face Card.turnedOver declines (CR
-- 701.27d, 701.27e), melded (CR 713.1c) or face down (CR 712.12a).
--
-- A road that restamps a batch reads it ahead of the act: a permanent that
-- declines takes no CR 613.7m stamp and so is no part of its controller's
-- ordering choice.
turnsTo :: ObjectId.ObjectId -> GameState.GameState -> Maybe Object.Object
turnsTo oid gs
  | not (Set.member oid (GameState.battlefield gs)) = Nothing
  | otherwise = lookupObject oid gs >>= \object -> turnedObject object gs

-- `turnsTo` without its battlefield gate.
--
-- CR 731.2i for a merged permanent: each component turns from the face IT
-- shows, the pile turns if any component does, and the merge's turned reading
-- becomes the current one (Binding.turnCopy; Parun.MutateSpec's "CR 731.2i each
-- double-faced component of a merged permanent turns over on its own").
--
-- CR 707.8a / 707.10g for a double-faced token copy or a copy of a double-faced
-- spell: its other face's values, stamped as it was created, become the current
-- ones the same way
-- (reflection-of-kiki-jiki-copy-of-enduring-angel-transforms-into-angelic-enforcer).
turnedObject :: Object.Object -> GameState.GameState -> Maybe Object.Object
turnedObject object gs
  -- CR 713.1c / 712.7: a melded permanent doesn't turn. Asked of the OBJECT:
  -- its own card is the interned combined face (CR 713.5c), whose layout says
  -- nothing about the pair it came from (Parun.MeldSpec's "CR 713.1c a melded
  -- permanent refuses the turn its own card would allow").
  | not (Seq.null (meldComponentsOf (Object.source object))) = Nothing
  -- CR 712.12a, and CR 731.2f for a merged permanent
  -- (data/scenarios/transform/cr-712-12a-moonmist-does-not-transform-a-face-down-thallid-that-maskwood-nexus-made-a-human.json).
  | Facing.isFaceDown (Object.facing object) = Nothing
  | otherwise = case Object.source object of
      Source.OfMerge components ->
        let turns = fmap (\shown -> (shown, componentTurnsTo shown gs)) components
            turnOne (shown, turned) = maybe shown (\name -> shown {ShownComponent.face = Just name}) turned
         in if Foldable.all (Maybe.isNothing . snd) turns
              then Nothing
              else Just object {Object.source = Source.OfMerge (fmap turnOne turns), Object.bindings = Binding.turnCopy (Object.bindings object)}
      source -> cardOfSource gs (Just source) >>= Card.turnedOver (Object.face object) >>= \name -> Just object {Object.face = Just name, Object.bindings = Binding.turnCopy (Object.bindings object)}

-- The face one component of a merged permanent would turn to (CR 731.2i), off
-- its printed card. Nothing for a melded component (CR 713.1c) -- a regression
-- fence, since no printed combined face is double-faced, and one a card became
-- the back face of does turn -- and for a face-down
-- one under a face-up topmost one (CR 712.12a, 731.2e;
-- data/scenarios/mutate/cr-712-12a-moonmist-does-not-turn-a-face-down-component-of-a-face-up-pile-cr-701.json).
componentTurnsTo :: ShownComponent.ShownComponent -> GameState.GameState -> Maybe CardName.CardName
componentTurnsTo shown gs = case ShownComponent.component shown of
  _ | Facing.isFaceDown (ShownComponent.facing shown) -> Nothing
  MergeComponent.OfMeld meld | MeldSource.kind meld == MeldKind.Melded -> Nothing
  component -> cardOfSource gs (Just (sourceOfComponent component)) >>= Card.turnedOver (ShownComponent.face shown)

-- The face this object shows, by name, for a merged permanent its topmost
-- component's (CR 731.2a, 731.2i).
shownFace :: Object.Object -> Maybe CardName.CardName
shownFace object = case Object.source object of
  Source.OfMerge components -> ShownComponent.face (NonEmpty.head components)
  _ -> Object.face object

-- Top to bottom.
shownFaces :: Object.Object -> [Maybe CardName.CardName]
shownFaces object = case Object.source object of
  Source.OfMerge components -> fmap ShownComponent.face (NonEmpty.toList components)
  _ -> [Object.face object]

-- The face `isFrontFaceUp` below asks about, and the printed card it is a face
-- of: the object's own, and for a merged permanent its topmost
-- double-faced component, which need not be its topmost component.
frontFaceQuestion :: Object.Object -> GameState.GameState -> Maybe (Maybe CardName.CardName, Card.Type.Card)
frontFaceQuestion object gs = case Object.source object of
  Source.OfMerge components ->
    let doubleFaced shown = case ShownComponent.component shown of
          MergeComponent.OfMeld meld | MeldSource.kind meld == MeldKind.Melded -> Nothing
          component -> fmap ((,) (ShownComponent.face shown)) (Monad.mfilter Card.isDoubleFaced (cardOfSource gs (Just (sourceOfComponent component))))
     in Maybe.listToMaybe (Maybe.mapMaybe doubleFaced (NonEmpty.toList components))
  source -> fmap ((,) (Object.face object)) (cardOfSource gs (Just source))

-- CR 701.27a: which of these ids ACTUALLY turned over, read off the write rather
-- than off a second list of the ways a turn is declined. The faces shown are
-- the whole comparison because they are the whole write (`shownFaces`).
facesTurned :: Map.Map ObjectId.ObjectId Object.Object -> Map.Map ObjectId.ObjectId Object.Object -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
facesTurned before after =
  let faceIn objects oid = fmap shownFaces (Map.lookup oid objects)
   in filter (\oid -> faceIn before oid /= faceIn after oid)

-- CR 712.8: is this object showing the FRONT face of its card? For CR 702.145c,
-- 702.145f and 701.27h. Nothing in Object.face IS the front face, not an unknown
-- one.
--
-- A merged permanent answers for its topmost double-faced component and not its
-- topmost one
-- (docs/decisions/which-component-of-a-merged-permanent-answers-for-day-and-night.md;
-- the mutate scenario "CR 731.2i/702.145c a Cubwarden over a nightbound Werewolf
-- turns with the day and back with the night").
--
-- Unprinted: a pile whose double-faced components show different faces; the
-- topmost double-faced one decides.
isFrontFaceUp :: ObjectId.ObjectId -> GameState.GameState -> Bool
isFrontFaceUp oid gs = case lookupObject oid gs of
  Nothing -> True
  Just object -> case frontFaceQuestion object gs of
    Just (Just name, card) -> Face.name (NonEmpty.head (Card.Type.faces card)) == name
    _ -> True

-- CR 701.27h: a "transformed permanent", back face up on the battlefield and
-- represented by one card, or by one and the card that became its back face
-- (Werewhat's ruling: "a transforming double-faced card").
-- Parun.Engine.Projection.View's Filter.transformed
-- says what proves each conjunct.
isTransformedPermanent :: ObjectId.ObjectId -> GameState.GameState -> Bool
isTransformedPermanent oid gs =
  Set.member oid (GameState.battlefield gs)
    && not (isFrontFaceUp oid gs)
    && maybe True ((\source -> sourceIsBacked source || Seq.null (componentsOf source)) . Object.source) (lookupObject oid gs)

-- CR 712.11a: did this permanent, just arrived, "enter transformed"? `chosen` is
-- the face it brought without being told to enter transformed: a modal
-- double-faced card showing that one did not (CR 712.9, 712.10;
-- corruption-of-towashi-ignores-a-modal-double-faced-permanent-played-or-cast-back-face-up).
-- docs/decisions/which-permanents-enter-transformed.md.
entersTransformed :: Maybe CardName.CardName -> ObjectId.ObjectId -> GameState.GameState -> Bool
entersTransformed chosen oid gs =
  let modal = fmap Card.Type.layout (cardOf oid gs) == Just Layout.ModalDoubleFaced
      showing = Object.face =<< lookupObject oid gs
   in isTransformedPermanent oid gs && not (modal && showing == chosen)

-- CR 112.1.
isSpell :: ObjectId.ObjectId -> GameState.GameState -> Bool
isSpell oid gs = case lookupObject oid gs of
  Nothing -> False
  Just obj ->
    Object.zone obj == Zone.Stack && case Object.source obj of
      Source.OfCard _ -> True
      Source.OfMeld _ -> False
      Source.OfMerge _ -> False
      Source.OfToken _ -> False
      Source.OfAbility _ -> False
      Source.OfTrigger _ -> False
      Source.OfEmblem _ -> False
      -- CR 112.1a.
      Source.OfSpellCopy _ -> True
      -- CR 723.3c calls it one.
      Source.OfCardCopy _ -> True
      Source.OfInherentTrigger _ -> False

-- CR 113.9. The SIBLING of isSpell above and never its complement. CR 726.2's
-- sourceless inherent monarch triggers are triggered abilities all the same.
isAbility :: ObjectId.ObjectId -> GameState.GameState -> Bool
isAbility oid gs = case lookupObject oid gs of
  Nothing -> False
  Just obj ->
    Object.zone obj == Zone.Stack && case Object.source obj of
      Source.OfCard _ -> False
      Source.OfMeld _ -> False
      Source.OfMerge _ -> False
      Source.OfToken _ -> False
      Source.OfAbility _ -> True
      Source.OfTrigger _ -> True
      Source.OfEmblem _ -> False
      Source.OfSpellCopy _ -> False
      Source.OfCardCopy _ -> False
      Source.OfInherentTrigger _ -> True

-- CR 113.3b: isAbility above narrowed to an ACTIVATED ability on the stack. CR
-- 605.3b keeps a mana ability off the stack, so the facts say non-mana.
activatedAbilityFacts :: ObjectId.ObjectId -> GameState.GameState -> Maybe AbilityFacts.AbilityFacts
activatedAbilityFacts oid gs = case lookupObject oid gs of
  Nothing -> Nothing
  Just obj
    | Object.zone obj /= Zone.Stack -> Nothing
    | otherwise -> case Object.source obj of
        Source.OfAbility activated -> Just (abilityFacts AbilityKind.NonManaAbility (Just (ActivatedAbilitySource.ability activated)))
        Source.OfTrigger _ -> Nothing
        Source.OfInherentTrigger _ -> Nothing
        Source.OfCard _ -> Nothing
        Source.OfMeld _ -> Nothing
        Source.OfMerge _ -> Nothing
        Source.OfToken _ -> Nothing
        Source.OfEmblem _ -> Nothing
        Source.OfSpellCopy _ -> Nothing
        Source.OfCardCopy _ -> Nothing

-- What Parun.Types.ActivationCriteria asks of an activated ability, CR 606.2's
-- side read off its PRINTED cost for Parun.Engine.Loyalty.loyaltyKindOf's
-- reason. Nothing is CR 305.6's intrinsic mana route, no printed ability, with
-- {T} in its cost.
abilityFacts :: AbilityKind.AbilityKind -> Maybe (ActivatedAbility.ActivatedAbility card ability) -> AbilityFacts.AbilityFacts
abilityFacts kind ability =
  AbilityFacts.MkAbilityFacts
    { AbilityFacts.keyword = ActivatedAbility.keyword =<< ability,
      AbilityFacts.name = ActivatedAbility.name =<< ability,
      AbilityFacts.kind = kind,
      AbilityFacts.loyalty = maybe LoyaltyKind.NonLoyaltyAbility (Loyalty.loyaltyKindOf . ActivatedAbility.cost) ability,
      AbilityFacts.costs = costsReaching (maybe True (Foldable.elem CostComponent.TapThis . Cost.components . ActivatedAbility.cost) ability)
    }

-- CR 602.2b / 601.2i: the activation of an ability of `srcId` by `pid` as it is
-- recorded, naming its stack object where it has one (CR 605.3b).
activationBy :: AbilityKind.AbilityKind -> PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> ObjectId.ObjectId -> Maybe (ActivatedAbility.ActivatedAbility card ability) -> AbilityWasActivated.AbilityWasActivated
activationBy kind pid onStack srcId ability =
  AbilityWasActivated.MkAbilityWasActivated
    { AbilityWasActivated.player = pid,
      AbilityWasActivated.ability = onStack,
      AbilityWasActivated.source = srcId,
      AbilityWasActivated.facts = abilityFacts kind ability,
      AbilityWasActivated.activationCost = Cost.mana . ActivatedAbility.cost =<< ability,
      AbilityWasActivated.lifePaid = 0,
      AbilityWasActivated.sacrificed = Set.empty
    }

-- CR 601.2h via 602.2b: the activation with what its payment bound.
activationPaidFor :: Map.Map SlotName.SlotName Binding.Type.Binding -> AbilityWasActivated.AbilityWasActivated -> AbilityWasActivated.AbilityWasActivated
activationPaidFor paid activation =
  activation
    { AbilityWasActivated.lifePaid = Maybe.fromMaybe 0 (Binding.amountOf Binding.lifePaid paid),
      AbilityWasActivated.sacrificed = sacrificedToPay paid
    }

-- CR 601.2h: every permanent a payment sacrificed, off the slots it bound,
-- another effect's added cost's included.
sacrificedToPay :: Map.Map SlotName.SlotName Binding.Type.Binding -> Set.Set ObjectId.ObjectId
sacrificedToPay paid =
  let taken slot = foldMap (Set.fromList . Maybe.mapMaybe Recipient.objectOf . Set.toList) (Map.lookup slot (Binding.targetsOf paid))
   in Set.union (taken Binding.sacrificedPermanent) (taken Binding.sacrificedBeside)

-- | Every ProhibitedCost reaching a printed activation cost with or without
-- {T} (Filter.reachesTapping), AbilityFacts.costs.
costsReaching :: Bool -> Set.Set ProhibitedCost.ProhibitedCost
costsReaching tapping = Set.fromList (filter (\reach -> Filter.reachesTapping reach tapping) [minBound .. maxBound])

-- CR 602.2b. Nothing for every object but an activated ability on the stack, and
-- for a cost with no mana.
activationCost :: ObjectId.ObjectId -> GameState.GameState -> Maybe ManaCost.ManaCost
activationCost oid gs = do
  obj <- lookupObject oid gs
  Monad.guard (Object.zone obj == Zone.Stack)
  case Object.source obj of
    Source.OfAbility activated -> Cost.mana (ActivatedAbility.cost (ActivatedAbilitySource.ability activated))
    Source.OfTrigger _ -> Nothing
    Source.OfInherentTrigger _ -> Nothing
    Source.OfCard _ -> Nothing
    Source.OfMeld _ -> Nothing
    Source.OfMerge _ -> Nothing
    Source.OfToken _ -> Nothing
    Source.OfEmblem _ -> Nothing
    Source.OfSpellCopy _ -> Nothing
    Source.OfCardCopy _ -> Nothing

-- CR 609.1: the spell or ability one of whose instructions is being performed,
-- in its effect (Scratch.causing) or in the cost being paid for it
-- (Scratch.payingFor), Firesong and Sunspeaker's ruling of 2018-04-27's "its
-- cost or effect". Only a life change or a draw, and what replaces a move, asks
-- after the cost: whatever else a cost does reads Scratch.causing (Guerrilla
-- Tactics' ruling of 2004-10-04).
instructionCause :: GameState.GameState -> Maybe Cause.Cause
instructionCause gs = Foldable.asum [Scratch.causing (GameState.scratch gs), Scratch.payingFor (GameState.scratch gs)]

-- CR 609.1 / 614.1a: the cause of a life gain, loss or draw being made:
-- instructionCause's, or for one a replacement's queued effects make, the cause
-- of the event they substitute for (Scratch.substituting).
-- docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md.
gainOrDrawCause :: GameState.GameState -> Maybe Cause.Cause
gainOrDrawCause gs =
  let substituted = do
        causing <- Scratch.causing (GameState.scratch gs)
        Map.lookup (Cause.source causing) (Scratch.substituting (GameState.scratch gs))
   in Foldable.asum [substituted, instructionCause gs]

-- CR 112.1 / 113.3b / 113.3c: which of CR 115.1's three kinds a spell or ability
-- is, isSpell's and isAbility's reading without their zone conjunct: CR 608.2h's
-- last-known original (Parun.Engine.Resolve.Slots.lastKnownOriginal) is asked too.
stackObjectKind :: ObjectId.ObjectId -> GameState.GameState -> Maybe StackObjectKind.StackObjectKind
stackObjectKind oid gs = case fmap Object.source (lookupObject oid gs) of
  Nothing -> Nothing
  Just src -> case src of
    Source.OfCard _ -> Just StackObjectKind.Spell
    Source.OfSpellCopy _ -> Just StackObjectKind.Spell
    Source.OfCardCopy _ -> Just StackObjectKind.Spell
    Source.OfAbility _ -> Just StackObjectKind.ActivatedAbility
    Source.OfTrigger _ -> Just StackObjectKind.TriggeredAbility
    Source.OfInherentTrigger _ -> Just StackObjectKind.TriggeredAbility
    Source.OfMeld _ -> Nothing
    Source.OfMerge _ -> Nothing
    Source.OfToken _ -> Nothing
    Source.OfEmblem _ -> Nothing

-- CR 114.5.
isEmblem :: ObjectId.ObjectId -> GameState.GameState -> Bool
isEmblem oid gs = case lookupObject oid gs of
  Nothing -> False
  Just obj -> case Object.source obj of
    Source.OfEmblem _ -> True
    Source.OfCard _ -> False
    Source.OfMeld _ -> False
    Source.OfMerge _ -> False
    Source.OfToken _ -> False
    Source.OfAbility _ -> False
    Source.OfTrigger _ -> False
    Source.OfSpellCopy _ -> False
    Source.OfCardCopy _ -> False
    Source.OfInherentTrigger _ -> False

-- CR 113.7. Nothing for CR 726.2's inherent trigger, which has no source. The id
-- alone: once the source has left, CR 113.7a's last known information is filed
-- under it.
abilitySourceOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
abilitySourceOf oid gs = case lookupObject oid gs of
  Nothing -> Nothing
  Just obj
    | Object.zone obj /= Zone.Stack -> Nothing
    | otherwise -> case Object.source obj of
        Source.OfAbility a -> Just (ActivatedAbilitySource.source a)
        Source.OfTrigger t -> Just (TriggeredAbilitySource.source t)
        Source.OfInherentTrigger _ -> Nothing
        Source.OfCard _ -> Nothing
        Source.OfMeld _ -> Nothing
        Source.OfMerge _ -> Nothing
        Source.OfToken _ -> Nothing
        Source.OfEmblem _ -> Nothing
        Source.OfSpellCopy _ -> Nothing
        Source.OfCardCopy _ -> Nothing

-- CR 110.5. Untapped for an unknown id and off the battlefield (CR 110.5d).
isTapped :: ObjectId.ObjectId -> GameState.GameState -> Bool
isTapped oid gs = case lookupObject oid gs of
  Nothing -> False
  Just obj -> Object.tapped obj == TapState.Tapped

-- CR 110.5d / 708.2: is this a face-down permanent? False for a face-down spell
-- (CR 708.4). Read off Object.facing, never the projection (CR 110.5a), and
-- never Object.exiledFaceDown (CR 110.5d).
isFaceDownPermanent :: ObjectId.ObjectId -> GameState.GameState -> Bool
isFaceDownPermanent oid gs = Set.member oid (GameState.battlefield gs) && maybe False (Facing.isFaceDown . Object.facing) (lookupObject oid gs)

-- CR 111.1 / 111.6.
isToken :: ObjectId.ObjectId -> GameState.GameState -> Bool
isToken oid gs = maybe False (sourceIsToken . Object.source) (lookupObject oid gs)

-- CR 108.2: is this object a card? A token (CR 108.2b), a copy of a spell or of
-- a card and an ability on the stack are not; both cards a melded permanent is
-- represented by are, and a merged permanent is one whose topmost component is
-- not a token (CR 731.2d).
isCardObject :: ObjectId.ObjectId -> GameState.GameState -> Bool
isCardObject oid gs = maybe False (sourceIsCard . Object.source) (lookupObject oid gs)

-- CR 712.1: is this object represented by a double-faced card or token (CR
-- 111.10i, 707.8a)? Read off the card behind Object.source (cardOf), never the
-- projection (CR 701.27d's first Example).
--
-- Implementation-defined: a merged permanent answers by its topmost component
-- (CR 731.2a), and a copy of a spell or card by the printing it names.
isDoubleFacedCard :: ObjectId.ObjectId -> GameState.GameState -> Bool
isDoubleFacedCard oid gs = maybe False Card.isDoubleFaced (cardOf oid gs)

-- The printing an object's own card is, for Filter.Printed: shownPrinting of
-- what represents it, in whatever zone.
shownPrintingOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Printing.Printing
shownPrintingOf oid gs = do
  obj <- lookupObject oid gs
  shownPrinting (Facing.isFaceDown (Object.facing obj)) (shownFace obj) (Object.source obj) gs

-- The printing behind a Source, live or in CR 608.2h's record, given whether the
-- object is face down, which has none to show, and the face it shows
-- (shownFace), which `printingShowing` cuts the art to. Not printingOfObject,
-- which answers a copy by the printing it copies: a copy of a card is no card (CR
-- 707.10), and a printing is not copiable (CR 707.2).
--
-- A merged permanent answers by its topmost component (CR 731.2a) and a melded
-- one by its first card
-- (docs/decisions/what-has-no-printing-for-a-card-that-asks.md).
shownPrinting :: Bool -> Maybe CardName.CardName -> Source.Source -> GameState.GameState -> Maybe Printing.Printing
shownPrinting isFaceDown face source gs =
  let meldCard = ComponentCard.printing . NonEmpty.head . MeldSource.components
      showing = fmap (printingShowing face) . flip printingOf gs
      -- CR 713.1a: the combined back face is by its cards' artist, and no land.
      melded = fmap (\held -> held {Printing.facts = fmap (\facts -> facts {PrintingFacts.illustrations = []}) (Printing.facts held)}) . flip printingOf gs . meldCard
      ownPrinting = case source of
        Source.OfCard pid -> showing pid
        Source.OfMeld meld -> melded meld
        Source.OfMerge components -> case ShownComponent.component (NonEmpty.head components) of
          MergeComponent.OfCard card -> showing (ComponentCard.printing card)
          MergeComponent.OfMeld meld -> melded meld
          MergeComponent.OfToken _ _ -> Nothing
        Source.OfToken _ -> Nothing
        Source.OfAbility _ -> Nothing
        Source.OfTrigger _ -> Nothing
        Source.OfEmblem _ -> Nothing
        Source.OfSpellCopy _ -> Nothing
        Source.OfCardCopy _ -> Nothing
        Source.OfInherentTrigger _ -> Nothing
   in if isFaceDown then Nothing else ownPrinting

-- A printing with the artists and illustrations of the one face a double-faced
-- card shows, its front where none is named. Any other card shows its every face
-- (CR 709.1, 716.2;
-- docs/decisions/which-artists-credits-name-the-same-person.md).
printingShowing :: Maybe CardName.CardName -> Printing.Printing -> Printing.Printing
printingShowing face held =
  let names = fmap Face.name (NonEmpty.toList (Card.Type.faces (Printing.card held)))
      place = Maybe.fromMaybe 0 (face >>= flip List.elemIndex names)
      shown :: [a] -> [a]
      shown each = case each of
        _ : _ : _ | Card.isDoubleFaced (Printing.card held) -> take 1 (drop place each)
        _ -> each
      cut facts = facts {PrintingFacts.artists = shown (PrintingFacts.artists facts), PrintingFacts.illustrations = shown (PrintingFacts.illustrations facts)}
   in held {Printing.facts = fmap cut (Printing.facts held)}

-- CR 108.2: the cards among a player's zone's members: a token awaiting CR
-- 704.5d sits in the zone without being one
-- (data/scenarios/deadly-brew-offers-no-token-a-thief-sacrificed.json).
cardsIn :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
cardsIn zone pid gs = filter (\x -> isCardObject x gs) (zoneMembers zone pid gs)

-- cardsIn over the whole of exile (CR 400.1), ascending
-- (cr-108-2b-processor-assault-is-not-cast-with-only-a-token-in-exile).
cardsInExile :: GameState.GameState -> [ObjectId.ObjectId]
cardsInExile gs = filter (\x -> isCardObject x gs) (Set.toAscList (GameState.exile gs))

-- Is this object an Un-card (Card.unCard)? Asked of the card it is and never of
-- what it copies: no border or stamp is copiable (CR 707.2).
isUnCard :: ObjectId.ObjectId -> GameState.GameState -> Bool
isUnCard oid gs = maybe False (sourceIsUnCard gs . Object.source) (lookupObject oid gs)

sourceIsUnCard :: GameState.GameState -> Source.Source -> Bool
sourceIsUnCard gs source = sourceIsCard source && maybe False Card.Type.unCard (cardOfSource gs (Just source))

sourceIsCard :: Source.Source -> Bool
sourceIsCard source = case source of
  Source.OfMerge _ -> not (sourceIsToken source)
  Source.OfCard _ -> True
  Source.OfMeld _ -> not (sourceIsToken source)
  _ -> False

-- CR 108.2: the object made to be represented by @source@. CR 108.3's identity
-- is a card's, so it survives only where the new source is still a card: a token
-- (CR 111.6) and a copy (CR 707.10, 707.12) carry none. Each card of a merged
-- or melded permanent keeps its own in Parun.Types.ComponentCard, which
-- representComponent hands back at CR 713.8's and CR 731.3's split.
setSource :: Source.Source -> Object.Object -> Object.Object
setSource source object =
  object
    { Object.source = source,
      Object.identity = if sourceIsCard source then Object.identity object else Nothing
    }

-- The same question of a bare Source, live or in CR 608.2h's record
-- (LastKnown.source).
sourceIsToken :: Source.Source -> Bool
sourceIsToken source = case source of
  Source.OfToken _ -> True
  Source.OfCard _ -> False
  -- CR 108.2 / 108.2b / 701.42b.
  Source.OfMeld meld -> MeldSource.kind meld == MeldKind.TokenBacked
  -- CR 731.2d: the topmost component alone decides (CR 731.2a). Object.source
  -- and not the merge's copiable record: token-ness is no copiable value (CR
  -- 707.2, 111.1) but a fact about what REPRESENTS the permanent.
  Source.OfMerge components -> componentIsToken (ShownComponent.component (NonEmpty.head components))
  Source.OfAbility _ -> False
  Source.OfTrigger _ -> False
  Source.OfEmblem _ -> False
  -- CR 707.10f: a copy of a permanent spell becomes a token as it RESOLVES, and
  -- until then it is a spell.
  Source.OfSpellCopy _ -> False
  -- CR 723.3c creates a copy of a card, not a token (CR 111.3).
  Source.OfCardCopy _ -> False
  Source.OfInherentTrigger _ -> False

-- CR 731.2d / 111.1.
componentIsToken :: MergeComponent.MergeComponent -> Bool
componentIsToken component = case component of
  MergeComponent.OfToken _ _ -> True
  MergeComponent.OfCard _ -> False
  -- CR 108.2b / 701.42b.
  MergeComponent.OfMeld meld -> MeldSource.kind meld == MeldKind.TokenBacked

-- CR 108.2: the card one component of `componentsOf` is. Nothing for a token, and
-- for a melded component, which `componentsOf` has already expanded into its
-- cards.
cardOfComponent :: MergeComponent.MergeComponent -> Maybe ComponentCard.ComponentCard
cardOfComponent component = case component of
  MergeComponent.OfCard card -> Just card
  MergeComponent.OfMeld _ -> Nothing
  MergeComponent.OfToken _ _ -> Nothing

-- A merged or melded permanent, or one whose back face a card became, with each
-- of its components rewritten, or dropped; one left with none is as it was.
withComponents :: (MergeComponent.MergeComponent -> Maybe MergeComponent.MergeComponent) -> Object.Object -> Object.Object
withComponents rewrite obj = case Object.source obj of
  Source.OfMerge components
    | Just kept <- NonEmpty.nonEmpty (Maybe.mapMaybe (\shown -> fmap (\component -> shown {ShownComponent.component = component}) (rewrite (ShownComponent.component shown))) (NonEmpty.toList components)) ->
        obj {Object.source = Source.OfMerge kept}
  Source.OfMeld meld
    | Just kept <- NonEmpty.nonEmpty (Maybe.mapMaybe (fmap componentAsCard . rewrite) (Foldable.toList (meldCardComponents meld))) ->
        obj {Object.source = Source.OfMeld meld {MeldSource.components = kept}}
  _ -> obj

-- One of `meldCardComponents` as MeldSource.components holds it, a token there
-- told from a card by the MeldKind.
componentAsCard :: MergeComponent.MergeComponent -> ComponentCard.ComponentCard
componentAsCard component = case component of
  MergeComponent.OfCard card -> card
  MergeComponent.OfToken pid identity -> ComponentCard.MkComponentCard {ComponentCard.printing = pid, ComponentCard.identity = identity, ComponentCard.duplicate = Nothing, ComponentCard.owner = Nothing}
  -- Unreachable: meldCardComponents lists no melded component.
  MergeComponent.OfMeld meld -> NonEmpty.head (MeldSource.components meld)

-- CR 108.3: whose zone a component goes to, `owner` being the permanent's.
ownerOfComponent :: PlayerId.PlayerId -> MergeComponent.MergeComponent -> PlayerId.PlayerId
ownerOfComponent owner = Maybe.fromMaybe owner . (ComponentCard.owner Monad.<=< cardOfComponent)

-- CR 731.2 / 731.3: what a component of a merged permanent represents once it is
-- an object of its own again (CR 108.2, 111.3).
sourceOfComponent :: MergeComponent.MergeComponent -> Source.Source
sourceOfComponent component = case component of
  MergeComponent.OfCard card -> Source.OfCard (ComponentCard.printing card)
  MergeComponent.OfToken pid _ -> Source.OfToken pid
  -- The melded permanent it still is (CR 731.2c).
  MergeComponent.OfMeld meld -> Source.OfMeld meld

-- CR 731.3 / 400.7: `object` made to represent this component alone: its
-- Source, and for a card the card-level facts the component kept
-- (Parun.Types.ComponentCard), its own identity (CR 108.3;
-- data/scenarios/ante/ante-a-merged-permanents-cards-come-apart-each-with-its-own-identity.json)
-- and a conjured duplicate's copiable values, which no other component shares.
representComponent :: MergeComponent.MergeComponent -> Object.Object -> Object.Object
representComponent component object =
  let represented = setSource (sourceOfComponent component) object
   in case component of
        MergeComponent.OfCard card -> represented {Object.owner = ownerOfComponent (Object.owner object) component, Object.identity = ComponentCard.identity card, Object.duplicate = ComponentCard.duplicate card}
        MergeComponent.OfToken _ identity -> represented {Object.duplicate = Nothing, Object.identity = identity}
        MergeComponent.OfMeld _ -> represented {Object.duplicate = Nothing}

-- CR 731.2 / 701.42a: the card a CARD object is as it becomes one of a merged
-- or melded permanent's components -- its printing with the card-level facts
-- Object.newIncarnation keeps.
componentCardOf :: Object.Object -> PrintingId.PrintingId -> ComponentCard.ComponentCard
componentCardOf object pid =
  ComponentCard.MkComponentCard
    { ComponentCard.printing = pid,
      ComponentCard.identity = Object.identity object,
      ComponentCard.duplicate = Object.duplicate object,
      ComponentCard.owner = Nothing
    }

-- "A combined creature": a melded permanent, or a merged one -- a card combined
-- with a host, or two creature cards combined into one, among them (Grusilda,
-- Monster Masher's ruling, 2018-01-19).
sourceIsCombined :: Source.Source -> Bool
sourceIsCombined source = case source of
  Source.OfMeld _ -> not (sourceIsBacked source)
  Source.OfMerge _ -> True
  Source.OfCard _ -> False
  Source.OfToken _ -> False
  Source.OfAbility _ -> False
  Source.OfTrigger _ -> False
  Source.OfEmblem _ -> False
  Source.OfSpellCopy _ -> False
  Source.OfCardCopy _ -> False
  Source.OfInherentTrigger _ -> False

-- CR 111.8 / 704.5d: a token that has LEFT the battlefield.
--
-- Object.zone and NOT GameState.battlefield: a phased-out token is absent from
-- that set (CR 702.26b, 702.26d), so reading the set would make it cease to
-- exist as it phased out.
tokenHasLeftTheBattlefield :: Object.Object -> Bool
tokenHasLeftTheBattlefield obj = sourceIsToken (Object.source obj) && Object.zone obj /= Zone.Battlefield

-- CR 104.2a. In PlayerId order.
stillPlaying :: GameState.GameState -> [PlayerId.PlayerId]
stillPlaying gs =
  let isPlaying entry = Player.status (snd entry) == Status.Playing
   in fmap fst (filter isPlaying (Map.toList (GameState.players gs)))

-- CR 104.3, 104.3a and 104.5.
hasLost :: PlayerId.PlayerId -> GameState.GameState -> Bool
hasLost pid gs = case fmap Player.status (Map.lookup pid (GameState.players gs)) of
  Just (Status.Departed why) -> case why of
    Departure.Lost -> True
    Departure.Conceded -> True
    Departure.Drew -> False
  Just Status.Playing -> False
  Nothing -> False

-- Who is still in the game, in SEATING order (CR 800.5, CR 806.3), where
-- stillPlaying comes back in PlayerId order. The order is load-bearing: CR 103.5
-- declares mulligans in it, and CR 728.1a / CR 730.2 rotate it.
stillPlayingInOrder :: GameState.GameState -> [PlayerId.PlayerId]
stillPlayingInOrder gs =
  let playing = stillPlaying gs
   in filter (\pid -> Foldable.elem pid playing) (GameState.seating gs)

-- CR 808.1: which team each player in this game is on, or CR 102.4's empty map
-- for a game not played between teams.
teams :: GameState.GameState -> Teams.Teams
teams = GameSettings.teams . MatchScope.settings . GameState.match

-- CR 102.3. Never `pid /= you`, which is exact only while nobody has a teammate
-- (CR 806.1).
areOpponents :: GameState.GameState -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
areOpponents gs = Teams.areOpponents (teams gs)

-- CR 810.4 / 904.13b: the players whose life total is this player's. A departed
-- teammate is still one: CR 810.9 shares the TEAM's total, and keeping their row
-- equal keeps every member's Player.life the team's.
lifeSharers :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
lifeSharers pid gs =
  pid : filter (\other -> GameSettings.sharedTeamLife (MatchScope.settings (GameState.match gs)) && Teams.sameTeam (teams gs) pid other) (Map.keys (GameState.players gs))

-- CR 810.10: the players whose counters of this kind are this player's. Every
-- sharer's Player.counters holds the team's count, so a read of any member's
-- poison is CR 810.10a's read of the team's and CR 810.10d's "poisoned" with no
-- reader rerouted. Never CR 904.13c's Archenemy Commander, whose teams share life
-- but not poison.
counterSharers :: PlayerCounterKind.PlayerCounterKind -> PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
counterSharers kind pid gs =
  pid : filter (\other -> (kind == PlayerCounterKind.Poison) && GameSettings.twoHeadedGiant (MatchScope.settings (GameState.match gs)) && Teams.sameTeam (teams gs) pid other) (Map.keys (GameState.players gs))

-- CR 119.3 / 810.9: move this player's life total by this much. The result
-- happens to every sharer's Player.life (lifeSharers), so a read of any member's
-- total is CR 810.9a's read of the team's with no reader rerouted. Every write
-- of a life total in play goes through here.
adjustLife :: PlayerId.PlayerId -> Integer -> GameState.GameState -> GameState.GameState
adjustLife pid delta gs =
  let sharers = lifeSharers pid gs
   in gs {GameState.players = Map.mapWithKey (\other p -> if Foldable.elem other sharers then p {Player.life = Player.life p + delta} else p) (GameState.players gs)}

-- CR 801.2 / 801.2b: is @candidate@ within @you@'s range of influence, counted
-- in seats either way round the table? Always for yourself, and always under an
-- unlimited range (CR 801.1).
--
-- CR 801.2c: seats are counted over the players in the game as this turn began,
-- so a seat emptied mid-turn closes up only when the next turn begins
-- (GameState.departedThisTurn). A departed player is in nobody's range; their
-- own range is their seat's for the rest of the turn they left, then nobody's
-- (docs/decisions/what-range-a-departed-players-effects-reach.md).
inRangeOf :: PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> Bool
inRangeOf you candidate gs = inRangeSeated (Foldable.elem candidate (stillPlaying gs)) you candidate gs

-- CR 801.7a: inRangeOf asked of an event that has already happened, so a
-- candidate who left the game this turn is judged by the seat they held.
wasInRangeOf :: PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> Bool
wasInRangeOf you candidate gs =
  inRangeSeated (Foldable.elem candidate (stillPlaying gs) || Set.member candidate (GameState.departedThisTurn gs)) you candidate gs

-- CR 801.2d: is this object within @you@'s range of influence, with the seat
-- check (inRangeOf, wasInRangeOf) and the controllers supplied. Nothing is asked
-- under an unlimited range, so `ctrl` is never forced there. `protector`
-- answers a battle's protector: Battle.protectorOf for a live object, the
-- record's for a departed one (CR 113.7a).
objectInRangeBy :: (PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> Bool) -> (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
objectInRangeBy seated ctrl protector you oid = anyInRangeBy seated [ctrl oid, protector oid] you

-- | CR 801.2d, over an object's controller and protector. An unlimited range
-- looks at none of them.
anyInRangeBy :: (PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> Bool) -> [Maybe PlayerId.PlayerId] -> PlayerId.PlayerId -> GameState.GameState -> Bool
anyInRangeBy seated holders you gs = case RangeOfInfluence.rangeOf (GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs))) you of
  Nothing -> True
  Just _ -> Foldable.any (\pid -> seated you pid gs) (Maybe.catMaybes holders)

-- inRangeOf's seat count, the caller answering whether the candidate still
-- counts as seated.
inRangeSeated :: Bool -> PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> Bool
inRangeSeated seated you candidate gs =
  candidate == you || case RangeOfInfluence.rangeOf (GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs))) you of
    Nothing -> True
    Just range ->
      let seats = seatsThisTurn gs
       in case (List.elemIndex you seats, List.elemIndex candidate seats) of
            (Just mine, Just theirs)
              | seated ->
                  let apart = abs (mine - theirs)
                   in toInteger (min apart (Foldable.length seats - apart)) <= toInteger range
            _ -> False

-- CR 801.2c: the seats as this turn began, in seating order.
seatsThisTurn :: GameState.GameState -> [PlayerId.PlayerId]
seatsThisTurn gs =
  let playing = stillPlaying gs
   in filter (\pid -> Foldable.elem pid playing || Set.member pid (GameState.departedThisTurn gs)) (GameState.seating gs)

-- CR 809.3c: the players seated immediately next to @you@, either side, over
-- seatsThisTurn (CR 801.2c). A departed neighbour is still named; a caller
-- filters with stillPlaying. Nobody for a player not seated.
neighbours :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
neighbours you gs = case List.break (== you) (seatsThisTurn gs) of
  (before, _ : after) ->
    let others = after <> before
     in Set.toList (Set.fromList (Maybe.maybeToList (Maybe.listToMaybe others) <> Maybe.maybeToList (Maybe.listToMaybe (reverse others))))
  (_, []) -> []

-- CR 102.3 with CR 104.2a, in PlayerId order. A caller wanting the seating order
-- filters turnOrderFrom through areOpponents instead.
opponentsOf :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
opponentsOf you gs = filter (areOpponents gs you) (stillPlaying gs)

-- CR 101.4: the turn order rotated to APNAP order.
--
-- SEATS, not survival: a departed seat is still named here (CR 800.5), and a
-- caller that must not name one filters with stillPlaying. An active player
-- absent from the roster degrades to the roster itself rather than to nobody.
--
-- CR 805.6: under the shared team turns option the whole active team comes
-- first, then each nonactive team in turn order, each team's players together.
--
-- The callers where a team's order can matter ask the team instead:
-- Parun.Engine.Resolve.Arms.Zones.forEach, Event.inDrawOrder,
-- Event.orderEntries, Event.settleThreads and Parun.Engine.Sba.askInTurn.
-- Event.settleLosses' life losses settle in seat order
-- (docs/decisions/how-teammates-life-floors-share-one-damage-event.md), unless
-- which teammate picks a row replacing both losses depends on it.
--
-- Every other caller takes a team's players in seat order from the active
-- player's for CR 805.6's "in whatever order they like": no printed card's
-- outcome or legal choices depend on that order there.
apnapOrder :: GameState.GameState -> [PlayerId.PlayerId]
apnapOrder gs =
  let rotated = turnOrderFrom (TurnRegisters.activePlayer (GameState.turn gs)) gs
   in List.sortOn (\pid -> List.findIndex (Turn.sharesTurn gs pid) rotated) rotated

-- CR 805.2: the primary player of this player's team: the still-playing
-- teammate in the team's rightmost seat, the one whose previous seat in
-- GameState.seating is off the team. A seat, so a reversed turn order
-- (Turn.turnOrder) does not move it.
--
-- A departed opponent's seat still bounds the team, so the rightmost seat is
-- found once every opponent has left too.
primaryOf :: GameState.GameState -> PlayerId.PlayerId -> PlayerId.PlayerId
primaryOf gs pid =
  let seats = filter (\p -> Foldable.elem p (stillPlaying gs) || not (mate p)) (GameState.seating gs)
      mate = Turn.sharesTurn gs pid
      before = drop (Foldable.length seats - 1) seats <> seats
   in case ( do
               (previous, seat) <- zip before seats
               Monad.guard (mate seat)
               Monad.guard (not (mate previous))
               pure seat
           ) of
        primary : _ -> primary
        [] -> pid

-- CR 726.4 / 727.4: who a departing holder's monarch or initiative passes to:
-- the active player, else the next player in turn order, `eligible` answering
-- who may take it. Called with the holder ALREADY marked departed.
--
-- Under shared team turns the active team decides, and CR 805.2 gives its
-- unsettled choice to its primary player (the team scenario "CR 726.4 the
-- active team's primary player names the new monarch").
-- docs/decisions/which-active-player-takes-the-monarch-or-initiative-under-shared-team-turns.md.
--
-- No range cut: the choosing team holds every candidate, each in their own
-- range (CR 801.2b;
-- docs/decisions/whose-range-of-influence-cuts-a-teams-choice.md; the range
-- scenario "CR 801.5a / 805.2 the primary player crowns a teammate outside
-- their own range").
--
-- The walk anchors on the ACTIVE seat and excludes it, unlike
-- Engine.nextStillPlaying's CR 800.4a walk, which anchors on the departing
-- seat. CR 800.4j keeps TurnRegisters.activePlayer naming a departed seat, so
-- "there is no active player" is that seat failing `eligible`.
heirOnDeparture :: (PlayerId.PlayerId -> Bool) -> Game.Game (Maybe PlayerId.PlayerId)
heirOnDeparture eligible = do
  gs <- State.get
  let active = TurnRegisters.activePlayer (GameState.turn gs)
      live = filter eligible (Turn.activePlayers gs)
      walk = case List.break (== active) (Turn.turnOrder gs) of
        (before, _ : after) -> after <> before
        (before, []) -> before
  case live of
    [] -> pure (Foldable.find eligible walk)
    _ -> chooseAmong Prompt.ChooseActivePlayer (primaryOf gs active) live

-- The turn order (Turn.turnOrder) rotated to start with the player NAMED.
--
-- SEATS, not survival: a caller that must not name a departed seat filters with
-- stillPlaying. A player absent from the roster degrades to the roster itself
-- rather than to nobody.
turnOrderFrom :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
turnOrderFrom start = rotateTo start . Turn.turnOrder

-- CR 801.5c / 803.1a: the seating roster rotated to start with this player,
-- then each seat to the side named in turn. A left or a right is a seat, so this
-- ignores a turn order reversal, unlike turnOrderFrom. A player absent from the
-- roster degrades to the roster itself.
seatsFrom :: SeatSide.SeatSide -> PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
seatsFrom side start gs = rotateTo start $ case side of
  SeatSide.Leftward -> GameState.seating gs
  SeatSide.Rightward -> reverse (GameState.seating gs)

walkFrom :: Maybe SeatSide.SeatSide -> PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
walkFrom = maybe turnOrderFrom seatsFrom

-- CR 103 / 728.1a. Total: a `starter` not in the order leaves it as-is.
rotateTo :: PlayerId.PlayerId -> [PlayerId.PlayerId] -> [PlayerId.PlayerId]
rotateTo starter order = case break (== starter) order of
  (before, after) -> after <> before

-- CR 800.4h. A site where a RULE asks somebody funnels through this rather than
-- testing survival itself.
--
-- Nothing when no seat is left, CR 104.2a having ended the game by then: a
-- caller asks nobody rather than making the choice itself.
--
-- NOT CR 800.4g, which reassigns the choice an OBJECT requires
-- (Parun.Engine.Resolve.Common.askedChooser), nor CR 800.4a's priority walk
-- (Parun.Engine.Engine.nextStillPlaying), which always leaves the seat it
-- counts from.
ruleChooser :: GameState.GameState -> PlayerId.PlayerId -> Maybe PlayerId.PlayerId
ruleChooser gs pid =
  let playing = stillPlaying gs
   in Foldable.find (\p -> Foldable.elem p playing) (turnOrderFrom pid gs)

-- CR 701.24a. FILTERED, NOT TRUSTED: a shuffle answer BECOMES the zone, so an
-- unchecked one could invent or destroy objects. Reject, not repair.
honourShuffle :: [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
honourShuffle offered answer =
  if List.sort answer == List.sort offered
    then answer
    else offered

-- CR 601.2i.
castOf :: GameEvent.GameEvent -> Maybe SpellWasCast.SpellWasCast
castOf event = case event of
  GameEvent.SpellCast cast -> Just cast
  -- CR 707.10: a copy is not cast.
  GameEvent.SpellCopied _ -> Nothing
  GameEvent.AbilityPutOntoStack _ -> Nothing
  GameEvent.HalfUnlocked {} -> Nothing
  GameEvent.TurnedFaceUp _ -> Nothing
  GameEvent.PermanentActed _ -> Nothing
  GameEvent.Transformed {} -> Nothing
  GameEvent.BecameDesignated {} -> Nothing
  GameEvent.Mentored {} -> Nothing
  GameEvent.Exploited {} -> Nothing
  GameEvent.BecameCrewed _ -> Nothing
  GameEvent.Convoked _ -> Nothing
  GameEvent.TappedForKeyword _ -> Nothing
  GameEvent.Enlisted {} -> Nothing
  GameEvent.PermanentSacrificed {} -> Nothing
  GameEvent.AbilityTriggered {} -> Nothing
  GameEvent.Moved {} -> Nothing
  GameEvent.DamageDealt _ -> Nothing
  GameEvent.DamagePrevented {} -> Nothing
  GameEvent.Regenerated {} -> Nothing
  GameEvent.StepBegan {} -> Nothing
  GameEvent.BecameMonarch _ -> Nothing
  GameEvent.TookInitiative _ -> Nothing
  GameEvent.MulliganDeclared _ -> Nothing
  GameEvent.PickedToChooseStarter _ -> Nothing
  GameEvent.StartingPlayerDetermined _ -> Nothing
  GameEvent.Discarded {} -> Nothing
  GameEvent.Drew {} -> Nothing
  GameEvent.Revealed {} -> Nothing
  GameEvent.KeptDrawUnrevealed {} -> Nothing
  GameEvent.Looked {} -> Nothing
  GameEvent.Voted {} -> Nothing
  GameEvent.VoteFinished {} -> Nothing
  GameEvent.ChoseSecretly {} -> Nothing
  GameEvent.Announced {} -> Nothing
  GameEvent.ChoiceRevealed {} -> Nothing
  GameEvent.AttackerDeclared {} -> Nothing
  GameEvent.BecameBlocking {} -> Nothing
  GameEvent.BlocksDeclared {} -> Nothing
  GameEvent.AttackerBlocked {} -> Nothing
  GameEvent.AttackerUnblocked _ -> Nothing
  GameEvent.SpellCountered _ -> Nothing
  GameEvent.AbilityCountered _ -> Nothing
  GameEvent.AbilityActivated _ -> Nothing
  GameEvent.LifeLost {} -> Nothing
  GameEvent.LifeGained {} -> Nothing
  GameEvent.CountersPut {} -> Nothing
  GameEvent.PlayerCountersPut {} -> Nothing
  GameEvent.PlayerCountersRemoved {} -> Nothing
  GameEvent.CountersRemoved {} -> Nothing
  GameEvent.ControlChanged {} -> Nothing
  GameEvent.VentureMarkerEntered {} -> Nothing
  GameEvent.BecameTarget {} -> Nothing
  GameEvent.BecameAttached {} -> Nothing
  GameEvent.BecameUnattached {} -> Nothing
  GameEvent.LeftTheGame _ -> Nothing
  GameEvent.ArrivedUnseen _ -> Nothing
  GameEvent.Milled {} -> Nothing
  GameEvent.PlayerActed _ -> Nothing
  GameEvent.CountedAct _ -> Nothing
  GameEvent.LandPlayed {} -> Nothing
  GameEvent.LostTheGame _ -> Nothing
  GameEvent.ManifestedDread {} -> Nothing
  GameEvent.Instructed {} -> Nothing
  GameEvent.CommittedCrime {} -> Nothing
  GameEvent.Expended {} -> Nothing
  GameEvent.CostAnswered {} -> Nothing
  GameEvent.DieResultSettled _ -> Nothing
  GameEvent.RolledToVisit _ -> Nothing
  GameEvent.PlanarDieRolled _ -> Nothing
  GameEvent.TurnedUpOffDeck _ -> Nothing
  GameEvent.ChaosEnsued _ -> Nothing
  GameEvent.DaytimeChanged _ -> Nothing
  GameEvent.GameBegan -> Nothing
  GameEvent.ClassLevelSet _ -> Nothing
  GameEvent.TrackerChanged _ -> Nothing
  GameEvent.Plotted _ -> Nothing
  GameEvent.BecameAttacked _ -> Nothing
  GameEvent.AttackersDeclared _ -> Nothing
  GameEvent.BandDeclared _ -> Nothing
  GameEvent.BecameTapped _ -> Nothing
  GameEvent.TappedToPay _ -> Nothing
  GameEvent.BecameUntapped _ -> Nothing
  GameEvent.TappedForMana _ -> Nothing
  GameEvent.ManaAdded _ -> Nothing
  GameEvent.ManaAbilityResolved _ -> Nothing
  GameEvent.CoinFlipped {} -> Nothing
  GameEvent.StickerPut _ -> Nothing
  GameEvent.ActivatedAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityFinished _ -> Nothing
  GameEvent.Resolving _ -> Nothing
  GameEvent.CardArrived _ -> Nothing

-- CR 601.2i: the casts this turn's log holds before `spell`'s own, earliest
-- first. POSITIONAL, so a spell cast after it -- in response to its storm
-- trigger, or later in one CR 117.5 window -- is not counted. Nothing where the
-- log holds no cast of `spell`, a spell that was never cast (CR 707.10's copy).
castsBefore :: ObjectId.ObjectId -> GameState.GameState -> Maybe [SpellWasCast.SpellWasCast]
castsBefore spell = castsBeforeEvent (maybe False ((== spell) . SpellWasCast.spell) . castOf)

-- CR 305.1: castsBefore for a land, which is no spell, by its play
-- (docs/decisions/how-storm-works-on-a-land.md).
castsBeforeLandPlay :: ObjectId.ObjectId -> GameState.GameState -> Maybe [SpellWasCast.SpellWasCast]
castsBeforeLandPlay land =
  castsBeforeEvent $ \event -> case event of
    GameEvent.LandPlayed played -> LandPlayed.land played == land
    _ -> False

castsBeforeEvent :: (GameEvent.GameEvent -> Bool) -> GameState.GameState -> Maybe [SpellWasCast.SpellWasCast]
castsBeforeEvent isIt gs = case break isIt (fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs))) of
  (_, []) -> Nothing
  (before, _) -> Just (Maybe.mapMaybe castOf before)

-- CR 601.2i: `spell`'s place among every spell cast this turn, itself
-- included; Nothing where castsBefore is.
castOrdinalOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Natural.Type.Natural
castOrdinalOf spell = fmap ((1 +) . Natural.length) . castsBefore spell

-- CR 601.2i / 400.7d: who cast `spell`, or the spell a permanent was:
-- Object.castBy's stamp on the permanent, else the turn's log, which outlives
-- the spell's leaving the stack (CR 603.10e's look-back at a countered spell).
--
-- Nothing for a spell that was never cast (CR 707.10's copy). The turn's log is
-- enough: CR 500.2 ends a step only with the stack empty, so a spell still on
-- the stack was cast this turn.
casterOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
casterOf spell gs =
  let logged =
        fmap SpellWasCast.player
          . Foldable.find ((== spell) . SpellWasCast.spell)
          . Maybe.mapMaybe (castOf . LoggedEvent.event)
          . Foldable.toList
          $ Turn.eventsThisTurn gs
   in Foldable.asum [Object.castBy =<< lookupObject spell gs, logged]

-- CR 601.2i: how many spells each player cast during the turn this log holds.
-- SPARSE: a player who cast nothing has no entry.
castsPerPlayer :: Seq.Seq LoggedEvent.LoggedEvent -> Map.Map PlayerId.PlayerId Natural.Type.Natural
castsPerPlayer events =
  Map.fromListWith
    (+)
    (fmap (\cast -> (SpellWasCast.player cast, 1)) (Maybe.mapMaybe (castOf . LoggedEvent.event) (Foldable.toList events)))

-- CR 608.2i: the log of the turn a tally names. The newest of History.pastTurns
-- is the turn before, whoever's it was; none on the game's first turn. What
-- came before that turn (CR 103.8) is part of no turn, so only a window
-- reaching back over the whole game holds it.
--
-- `perspective` is the player a relative window names (Filter.windowPlayer); a
-- reading naming nobody gets an empty log. SinceOwnLastTurn is every turn after
-- that player's own last one, then the live log; the whole game before their
-- first turn has ended
-- (docs/decisions/what-since-your-last-turn-ended-spans-before-your-first-turn.md).
turnLog :: WhichTurn.WhichTurn -> Maybe PlayerId.PlayerId -> GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent
turnLog which perspective gs =
  let past = History.pastTurns (GameState.history gs)
      live = Turn.runningLog gs
   in case which of
        WhichTurn.ThisTurn -> Turn.eventsThisTurn gs
        WhichTurn.LastTurn -> Turn.duringTurn (newestFinishedLog gs)
        WhichTurn.SinceOwnLastTurn -> case perspective of
          Just you -> foldMap PastTurn.events (Seq.drop (maybe 0 (+ 1) (ownLastTurn you gs)) past) <> live
          Nothing -> Seq.empty
        WhichTurn.TheirLastTurn -> maybe Seq.empty (Turn.duringTurn . PastTurn.events) (perspective >>= \them -> lastTurnOf them gs)
        WhichTurn.ThisGame -> foldMap PastTurn.events past <> live

-- | CR 608.2i: the newest of History.pastTurns' log whole, the first turn's
-- with what came before it.
newestFinishedLog :: GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent
newestFinishedLog gs = case Seq.viewr (History.pastTurns (GameState.history gs)) of
  _ :> newest -> PastTurn.events newest
  Seq.EmptyR -> Seq.empty

-- CR 500.1: this player's own most recent finished turn, none before it has
-- ended or once a departed player's next turn would have begun (CR 800.4i,
-- History.expiredLastTurns).
lastTurnOf :: PlayerId.PlayerId -> GameState.GameState -> Maybe PastTurn.PastTurn
lastTurnOf pid gs =
  let history = GameState.history gs
   in if Set.member pid (History.expiredLastTurns history)
        then Nothing
        else fmap (Seq.index (History.pastTurns history)) (ownLastTurn pid gs)

-- | CR 121.1: how many cards the player drew during the turn named.
--
-- Unprinted: a draw tally reading WhichTurn.SinceOwnLastTurn or ThisGame; Parun.EffectLintSpec's "no card writes a tally window nothing
-- prints" keeps it out of card data.
drawsDuring :: WhichTurn.WhichTurn -> Maybe PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural
drawsDuring which perspective pid gs =
  let past = History.pastTurns (GameState.history gs)
      drawn = Map.findWithDefault 0 pid . PastTurn.draws
      live = Natural.length (Map.findWithDefault Seq.empty pid (Turn.drawsThisTurn gs))
   in case which of
        WhichTurn.ThisTurn -> live
        WhichTurn.LastTurn -> case Seq.viewr past of
          _ :> newest -> drawn newest
          Seq.EmptyR -> 0
        WhichTurn.SinceOwnLastTurn -> case perspective of
          Just you -> Foldable.sum (fmap drawn (Seq.drop (maybe 0 (+ 1) (ownLastTurn you gs)) past)) + live
          Nothing -> 0
        WhichTurn.TheirLastTurn -> maybe 0 drawn (perspective >>= \them -> lastTurnOf them gs)
        WhichTurn.ThisGame -> Foldable.sum (fmap drawn past) + live

-- CR 102.1 / 805.4: the player's own most recent finished turn, as its index
-- in History.pastTurns. The one answer to "your last turn".
ownLastTurn :: PlayerId.PlayerId -> GameState.GameState -> Maybe Int
ownLastTurn pid gs = Seq.findIndexR (Foldable.elem pid . PastTurn.activePlayers) (History.pastTurns (GameState.history gs))

-- CR 502.2 / 732.2: how many spells the previous turn's active player cast
-- during it. CR 502.2a / 732.2a-b: under the shared team turns option the rule
-- asks whether NO player on the previous active team cast a spell and whether ANY
-- cast two or more, and the most any one of them cast answers both.
spellsCastLastTurn :: GameState.GameState -> Natural.Type.Natural
spellsCastLastTurn gs = case Seq.viewr (History.pastTurns (GameState.history gs)) of
  _ :> newest ->
    let casts = castsPerPlayer (PastTurn.events newest)
     in Foldable.foldl' max 0 (fmap (\p -> Map.findWithDefault 0 p casts) (PastTurn.activePlayers newest))
  Seq.EmptyR -> 0

-- CR 601.2i.
castsInLog :: Seq.Seq LoggedEvent.LoggedEvent -> Seq.Seq SpellWasCast.SpellWasCast
castsInLog = Seq.fromList . Maybe.mapMaybe (castOf . LoggedEvent.event) . Foldable.toList

-- CR 601.2i / 608.2i: every spell cast this game, oldest first
-- (cr-104-2b-the-second-cast-from-hand-on-a-later-turn-wins).
castsThisGame :: GameState.GameState -> Seq.Seq SpellWasCast.SpellWasCast
castsThisGame gs =
  foldMap (castsInLog . PastTurn.events) (History.pastTurns (GameState.history gs))
    <> castsInLog (Turn.eventsThisTurn gs)

-- CR 601.2i / 608.2i: every spell cast since this player's most recent finished
-- turn began, oldest first; before one has, every spell cast this game
-- (docs/decisions/what-since-your-last-turn-ended-spans-before-your-first-turn.md).
castsSinceLastTurnBegan :: PlayerId.PlayerId -> GameState.GameState -> Seq.Seq SpellWasCast.SpellWasCast
castsSinceLastTurnBegan pid gs =
  let earlier = maybe 0 (Foldable.length . foldMap (castsInLog . PastTurn.events) . flip Seq.take (History.pastTurns (GameState.history gs))) (ownLastTurn pid gs)
   in Seq.drop earlier (castsThisGame gs)

-- CR 120.1: the damage events a log holds, oldest first, behind
-- damageRecipient's CR 120.8 fence.
damageInLog :: Seq.Seq LoggedEvent.LoggedEvent -> Seq.Seq DamageEvent.DamageEvent
damageInLog =
  let dealt event = case event of
        GameEvent.DamageDealt ev | Maybe.isJust (damageRecipient event) -> Just ev
        _ -> Nothing
   in Seq.fromList . Maybe.mapMaybe (dealt . LoggedEvent.event) . Foldable.toList

-- CR 120.1 / 608.2i: every damage event dealt this game BEFORE the turn in
-- progress, oldest first
-- (palladia-mors-loses-hexproof-for-good-once-it-deals-damage). The live log's
-- is the caller's to join.
damageBeforeThisTurn :: GameState.GameState -> Seq.Seq DamageEvent.DamageEvent
damageBeforeThisTurn gs = foldMap (damageInLog . PastTurn.events) (History.pastTurns (GameState.history gs))

-- CR 608.2i / 707.10b: do two Sources name the same ability on the stack, for
-- an effect counting what it did earlier? The source object, the ability as
-- printed (CR 612.1, TriggeredAbilitySource.printed), a delayed ability's
-- creation (CR 603.7a), and the acquisition it came with, an ability copied
-- again being a new one
-- (docs/decisions/an-ability-copied-again-is-a-new-ability-for-what-is-remembered-of-it.md).
-- Not the frozen `delayed` declarations, which another object's text can change
-- on an object lent abilities. The ability's name keeps two granters' grants
-- apart (Binding.acquiredFrom, CR 113.2c;
-- necrotic-ooze-counts-ashling-s-third-resolution-after-an-unrelated-creature-dies).
-- False where either is no ability (stackedAbilityOf).
--
-- Unprinted: an activated ability reading its own history whose text a text
-- change could rewrite, which would need its printed form frozen here and in
-- PastActivation; Parun.EffectLintSpec's "no activated ability counting its own
-- history holds a changeable word" keeps it out of card data.
sameAbility :: Source.Source -> Source.Source -> Bool
sameAbility x y =
  let key source = (,) (createdAt source) <$> stackedAbilityOf source
      createdAt source = case source of
        Source.OfTrigger triggered -> TriggeredAbilitySource.createdAt triggered
        _ -> Nothing
   in Maybe.isJust (key x) && key x == key y

-- CR 113.2c: the object an ability on the stack came from, and the key a memory
-- of the ability is kept under there (Object.chosenModes), as frozen when it
-- went on the stack; Nothing for what is no ability.
stackedAbilityOf :: Source.Source -> Maybe (ObjectId.ObjectId, (Acquisition.Acquisition, StackedAbility.StackedAbility))
stackedAbilityOf source = case source of
  Source.OfAbility activated ->
    let ability = ActivatedAbilitySource.ability activated
     in Just (ActivatedAbilitySource.source activated, (rememberedUnder (ActivatedAbility.name ability) (ActivatedAbilitySource.acquisition activated), StackedAbility.Activated ability))
  Source.OfTrigger triggered ->
    let ability = TriggeredAbilitySource.ability triggered
     in Just (TriggeredAbilitySource.source triggered, (rememberedUnder (TriggeredAbility.name ability) (TriggeredAbilitySource.acquisition triggered), StackedAbility.Triggered (Maybe.fromMaybe ability (TriggeredAbilitySource.printed triggered))))
  _ -> Nothing

-- CR 608.2n: the ABILITY an event describes RESOLVING, if it describes one, as
-- the Source its object on the stack carried, which `sameAbility` above compares.
abilityResolved :: GameEvent.GameEvent -> Maybe Source.Source
abilityResolved event = case event of
  GameEvent.SpellCast {} -> Nothing
  GameEvent.SpellCopied _ -> Nothing
  GameEvent.AbilityPutOntoStack _ -> Nothing
  GameEvent.HalfUnlocked {} -> Nothing
  GameEvent.TurnedFaceUp _ -> Nothing
  GameEvent.PermanentActed _ -> Nothing
  GameEvent.Transformed {} -> Nothing
  GameEvent.BecameDesignated {} -> Nothing
  GameEvent.Mentored {} -> Nothing
  GameEvent.Exploited {} -> Nothing
  GameEvent.BecameCrewed _ -> Nothing
  GameEvent.Convoked _ -> Nothing
  GameEvent.TappedForKeyword _ -> Nothing
  GameEvent.Enlisted {} -> Nothing
  GameEvent.PermanentSacrificed {} -> Nothing
  GameEvent.AbilityTriggered {} -> Nothing
  GameEvent.Moved {} -> Nothing
  GameEvent.DamageDealt _ -> Nothing
  GameEvent.DamagePrevented {} -> Nothing
  GameEvent.Regenerated {} -> Nothing
  GameEvent.StepBegan {} -> Nothing
  GameEvent.BecameMonarch _ -> Nothing
  GameEvent.TookInitiative _ -> Nothing
  GameEvent.MulliganDeclared _ -> Nothing
  GameEvent.PickedToChooseStarter _ -> Nothing
  GameEvent.StartingPlayerDetermined _ -> Nothing
  GameEvent.Discarded {} -> Nothing
  GameEvent.Drew {} -> Nothing
  GameEvent.Revealed {} -> Nothing
  GameEvent.KeptDrawUnrevealed {} -> Nothing
  GameEvent.Looked {} -> Nothing
  GameEvent.Voted {} -> Nothing
  GameEvent.VoteFinished {} -> Nothing
  GameEvent.ChoseSecretly {} -> Nothing
  GameEvent.Announced {} -> Nothing
  GameEvent.ChoiceRevealed {} -> Nothing
  GameEvent.AttackerDeclared {} -> Nothing
  GameEvent.BecameBlocking {} -> Nothing
  GameEvent.BlocksDeclared {} -> Nothing
  GameEvent.AttackerBlocked {} -> Nothing
  GameEvent.AttackerUnblocked _ -> Nothing
  GameEvent.SpellCountered _ -> Nothing
  GameEvent.AbilityCountered _ -> Nothing
  GameEvent.AbilityActivated _ -> Nothing
  GameEvent.LifeLost {} -> Nothing
  GameEvent.LifeGained {} -> Nothing
  GameEvent.CountersPut {} -> Nothing
  GameEvent.PlayerCountersPut {} -> Nothing
  GameEvent.PlayerCountersRemoved {} -> Nothing
  GameEvent.CountersRemoved {} -> Nothing
  GameEvent.ControlChanged {} -> Nothing
  GameEvent.VentureMarkerEntered {} -> Nothing
  GameEvent.BecameTarget {} -> Nothing
  GameEvent.BecameAttached {} -> Nothing
  GameEvent.BecameUnattached {} -> Nothing
  GameEvent.LeftTheGame _ -> Nothing
  GameEvent.ArrivedUnseen _ -> Nothing
  GameEvent.Milled {} -> Nothing
  GameEvent.PlayerActed _ -> Nothing
  GameEvent.CountedAct _ -> Nothing
  GameEvent.LandPlayed {} -> Nothing
  GameEvent.LostTheGame _ -> Nothing
  GameEvent.ManifestedDread {} -> Nothing
  GameEvent.Instructed {} -> Nothing
  GameEvent.CommittedCrime {} -> Nothing
  GameEvent.Expended {} -> Nothing
  GameEvent.CostAnswered {} -> Nothing
  GameEvent.DieResultSettled _ -> Nothing
  GameEvent.RolledToVisit _ -> Nothing
  GameEvent.PlanarDieRolled _ -> Nothing
  GameEvent.TurnedUpOffDeck _ -> Nothing
  GameEvent.ChaosEnsued _ -> Nothing
  GameEvent.DaytimeChanged _ -> Nothing
  GameEvent.GameBegan -> Nothing
  GameEvent.ClassLevelSet _ -> Nothing
  GameEvent.TrackerChanged _ -> Nothing
  GameEvent.Plotted _ -> Nothing
  GameEvent.BecameAttacked _ -> Nothing
  GameEvent.AttackersDeclared _ -> Nothing
  GameEvent.BandDeclared _ -> Nothing
  GameEvent.BecameTapped _ -> Nothing
  GameEvent.TappedToPay _ -> Nothing
  GameEvent.BecameUntapped _ -> Nothing
  GameEvent.TappedForMana _ -> Nothing
  GameEvent.ManaAdded _ -> Nothing
  GameEvent.ManaAbilityResolved _ -> Nothing
  GameEvent.CoinFlipped {} -> Nothing
  GameEvent.StickerPut _ -> Nothing
  GameEvent.ActivatedAbilityResolved activated -> Just (Source.OfAbility activated)
  GameEvent.TriggeredAbilityResolved triggered -> Just (Source.OfTrigger triggered)
  GameEvent.TriggeredAbilityFinished _ -> Nothing
  GameEvent.Resolving _ -> Nothing
  GameEvent.CardArrived _ -> Nothing

-- The discard an event describes, if it is one (CR 701.9a).
--
-- Not the Moved event the same discard files: a move no effect performed as a
-- discard is not one (CR 701.9a), and a redirected discard is still one (CR
-- 701.9c). The CAUSE is not consulted (CR 702.29a).
discardOf :: GameEvent.GameEvent -> Maybe Discarded.Discarded
discardOf event = case event of
  GameEvent.Discarded discarded -> Just discarded
  GameEvent.Drew {} -> Nothing
  GameEvent.SpellCast {} -> Nothing
  GameEvent.SpellCopied _ -> Nothing
  GameEvent.AbilityPutOntoStack _ -> Nothing
  GameEvent.HalfUnlocked {} -> Nothing
  GameEvent.TurnedFaceUp _ -> Nothing
  GameEvent.PermanentActed _ -> Nothing
  GameEvent.Transformed {} -> Nothing
  GameEvent.BecameDesignated {} -> Nothing
  GameEvent.Mentored {} -> Nothing
  GameEvent.Exploited {} -> Nothing
  GameEvent.BecameCrewed _ -> Nothing
  GameEvent.Convoked _ -> Nothing
  GameEvent.TappedForKeyword _ -> Nothing
  GameEvent.Enlisted {} -> Nothing
  GameEvent.PermanentSacrificed {} -> Nothing
  GameEvent.AbilityTriggered {} -> Nothing
  GameEvent.Moved {} -> Nothing
  GameEvent.DamageDealt _ -> Nothing
  GameEvent.DamagePrevented {} -> Nothing
  GameEvent.Regenerated {} -> Nothing
  GameEvent.StepBegan {} -> Nothing
  GameEvent.BecameMonarch _ -> Nothing
  GameEvent.TookInitiative _ -> Nothing
  GameEvent.MulliganDeclared _ -> Nothing
  GameEvent.PickedToChooseStarter _ -> Nothing
  GameEvent.StartingPlayerDetermined _ -> Nothing
  GameEvent.Revealed {} -> Nothing
  GameEvent.KeptDrawUnrevealed {} -> Nothing
  GameEvent.Looked {} -> Nothing
  GameEvent.Voted {} -> Nothing
  GameEvent.VoteFinished {} -> Nothing
  GameEvent.ChoseSecretly {} -> Nothing
  GameEvent.Announced {} -> Nothing
  GameEvent.ChoiceRevealed {} -> Nothing
  GameEvent.AttackerDeclared {} -> Nothing
  GameEvent.BecameBlocking {} -> Nothing
  GameEvent.BlocksDeclared {} -> Nothing
  GameEvent.AttackerBlocked {} -> Nothing
  GameEvent.AttackerUnblocked _ -> Nothing
  GameEvent.SpellCountered _ -> Nothing
  GameEvent.AbilityCountered _ -> Nothing
  GameEvent.AbilityActivated _ -> Nothing
  GameEvent.LifeLost {} -> Nothing
  GameEvent.LifeGained {} -> Nothing
  GameEvent.CountersPut {} -> Nothing
  GameEvent.PlayerCountersPut {} -> Nothing
  GameEvent.PlayerCountersRemoved {} -> Nothing
  GameEvent.CountersRemoved {} -> Nothing
  GameEvent.ControlChanged {} -> Nothing
  GameEvent.VentureMarkerEntered {} -> Nothing
  GameEvent.BecameTarget {} -> Nothing
  GameEvent.BecameAttached {} -> Nothing
  GameEvent.BecameUnattached {} -> Nothing
  GameEvent.LeftTheGame _ -> Nothing
  GameEvent.ArrivedUnseen _ -> Nothing
  GameEvent.Milled {} -> Nothing
  GameEvent.PlayerActed _ -> Nothing
  GameEvent.CountedAct _ -> Nothing
  GameEvent.LandPlayed {} -> Nothing
  GameEvent.LostTheGame _ -> Nothing
  GameEvent.ManifestedDread {} -> Nothing
  GameEvent.Instructed {} -> Nothing
  GameEvent.CommittedCrime {} -> Nothing
  GameEvent.Expended {} -> Nothing
  GameEvent.CostAnswered {} -> Nothing
  GameEvent.DieResultSettled _ -> Nothing
  GameEvent.RolledToVisit _ -> Nothing
  GameEvent.PlanarDieRolled _ -> Nothing
  GameEvent.TurnedUpOffDeck _ -> Nothing
  GameEvent.ChaosEnsued _ -> Nothing
  GameEvent.DaytimeChanged _ -> Nothing
  GameEvent.GameBegan -> Nothing
  GameEvent.ClassLevelSet _ -> Nothing
  GameEvent.TrackerChanged _ -> Nothing
  GameEvent.Plotted _ -> Nothing
  GameEvent.BecameAttacked _ -> Nothing
  GameEvent.AttackersDeclared _ -> Nothing
  GameEvent.BandDeclared _ -> Nothing
  GameEvent.BecameTapped _ -> Nothing
  GameEvent.TappedToPay _ -> Nothing
  GameEvent.BecameUntapped _ -> Nothing
  GameEvent.TappedForMana _ -> Nothing
  GameEvent.ManaAdded _ -> Nothing
  GameEvent.ManaAbilityResolved _ -> Nothing
  GameEvent.CoinFlipped {} -> Nothing
  GameEvent.StickerPut _ -> Nothing
  GameEvent.ActivatedAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityFinished _ -> Nothing
  GameEvent.Resolving _ -> Nothing
  GameEvent.CardArrived _ -> Nothing

-- | CR 701.9a: does the discard happen the way named? CR 702.29a makes cycling
-- a discard, so AnyDiscard admits a cycle; Cycled is CR 702.29c's.
-- ExiledForMadness is CR 702.35a's "this way", read off Discarded.madness rather
-- than the destination, since another replacement chosen over madness's under CR
-- 616.1 can exile the card just the same.
discardAdmits :: DiscardWay.DiscardWay -> Discarded.Discarded -> Bool
discardAdmits way discarded = case way of
  DiscardWay.AnyDiscard -> True
  DiscardWay.Cycled -> Discarded.cause discarded == DiscardCause.ToPayCyclingCost
  DiscardWay.ExiledForMadness -> Maybe.isJust (Discarded.madness discarded)

-- CR 400.7 / 608.2i.
enteredThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Bool
enteredThisTurn oid gs = fmap MovedBetween.to (arrivalThisTurn oid gs) == Just Zone.Battlefield

-- CR 614.1a: would this player have created one or more tokens in an earlier
-- action this turn, whether or not a token came of it
-- (mirrormind-crown-is-spent-by-tokens-hallowed-moonlight-exiles)? Never asked of
-- the tokens: one may since have stopped being a token (CR 731.2d), ceased to
-- exist (CR 111.7), gone elsewhere (CR 701.7b) or never been created (CR 111.5).
wouldCreateTokensThisTurn :: PlayerId.PlayerId -> GameState.GameState -> Bool
wouldCreateTokensThisTurn pid gs = Set.member pid (Turn.tallyThisTurn TurnRegisters.wouldCreateTokens gs)

-- CR 121.2 / 614.1a: which draws this player would have made this turn, whether
-- or not a card came of them.
wouldDrawThisTurn :: PlayerId.PlayerId -> GameState.GameState -> Set.Set DrawKind.DrawKind
wouldDrawThisTurn pid gs = Set.map snd (Set.filter ((== pid) . fst) (Turn.tallyThisTurn TurnRegisters.wouldDraw gs))

-- CR 110.2 / 608.2i: this turn's control changes of this permanent, oldest
-- first. The first one's `before` is the player it entered under, if it
-- entered this turn: an entry mints none (Parun.Engine.Event.Record.sampleControl).
controlChangesThisTurn :: ObjectId.ObjectId -> GameState.GameState -> [ControlChanged.ControlChanged]
controlChangesThisTurn oid gs =
  do
    GameEvent.ControlChanged change <- fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs))
    Monad.guard (ControlChanged.object change == oid)
    pure change

-- CR 110.2 / 608.2i: this object's first controller this turn: the `before`
-- of its first control change, else `current`, the controller it has or last
-- had. For an entrant, the player it entered under.
firstControllerThisTurn :: ObjectId.ObjectId -> Maybe PlayerId.PlayerId -> GameState.GameState -> Maybe PlayerId.PlayerId
firstControllerThisTurn oid current gs = maybe current (Just . ControlChanged.before) (Maybe.listToMaybe (controlChangesThisTurn oid gs))

-- CR 110.2 / 608.2i: the player this object entered the battlefield under, if
-- it entered this turn.
enteredUnderThisTurn :: ObjectId.ObjectId -> Maybe PlayerId.PlayerId -> GameState.GameState -> Maybe PlayerId.PlayerId
enteredUnderThisTurn oid current gs
  | enteredThisTurn oid gs = firstControllerThisTurn oid current gs
  | otherwise = Nothing

-- CR 701.9a / 608.2i: whether a discard this turn made this object the object
-- it is now (the event names the id the move minted, so a card that left and
-- came back answers False, CR 400.7), or, CR 400.7k, exiled the madness card
-- whose declined trigger moved it here. That move is the trigger's own, its
-- cause's source the exiled card (see
-- docs/decisions/what-moved-a-madness-card.md).
discardedThisTurn :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
discardedThisTurn discarder oid gs =
  let events = fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs))
      discards = do
        GameEvent.Discarded d <- events
        Monad.guard (Foldable.all (== Discarded.player d) discarder)
        pure d
      exiledForMadness =
        Set.fromList
          (fmap Discarded.card (filter (Maybe.isJust . Discarded.madness) discards))
      declined moved =
        let change = Moved.change moved
         in ZoneChange.object change == oid
              && ZoneChange.from change == Zone.Exile
              && Set.member (ZoneChange.departed change) exiledForMadness
              && fmap Cause.source (Moved.causedBy moved) == Just (ZoneChange.departed change)
   in Foldable.any ((== oid) . Discarded.card) discards
        || Foldable.any
          declined
          ( do
              GameEvent.Moved m <- events
              pure m
          )

-- CR 400.7 / 608.2i: the zone change this turn that made this object the object
-- it is now, keyed on the ARRIVAL's id. Every arrival counts: a move's leading
-- one, and each further card a melded permanent's departure put into a zone (CR
-- 713.8), which GameEvent.CardArrived names.
arrivalThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Maybe MovedBetween.MovedBetween
arrivalThisTurn oid gs = fmap movedBetween (arrivalIn (Turn.eventsThisTurn gs) oid)

-- CR 400.7: the id the object had before that same zone change.
departedThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
departedThisTurn oid gs = fmap ZoneChange.departed (arrivalIn (Turn.eventsThisTurn gs) oid)

-- The same entry, over the combat phase in progress alone.
arrivalThisCombat :: ObjectId.ObjectId -> GameState.GameState -> Maybe MovedBetween.MovedBetween
arrivalThisCombat oid gs = fmap movedBetween (arrivalIn (Turn.eventsThisCombat gs) oid)

-- The same entry, over every turn since each player's own most recent turn
-- ended (ownLastTurn), the live one included, keyed by each player still in the
-- game it falls within. A player whose first turn has not ended reads the whole
-- game: see
-- docs/decisions/what-since-your-last-turn-ended-spans-before-your-first-turn.md.
--
-- One search, newest turn first: the newest arrival is the one that made the
-- object (CR 400.7), and a player's window holds it when their last turn is
-- older than the turn it happened in.
arrivalSinceOwnLastTurn :: ObjectId.ObjectId -> GameState.GameState -> Map.Map PlayerId.PlayerId MovedBetween.MovedBetween
arrivalSinceOwnLastTurn oid gs =
  let past = History.pastTurns (GameState.history gs)
      lastTurns = Map.fromList (fmap (\p -> (p, ownLastTurn p gs)) (stillPlaying gs))
      opens = Foldable.foldl' min (Seq.length past) (fmap (maybe 0 (+ 1)) (Map.elems lastTurns))
      turns = (Seq.length past, Turn.runningLog gs) : reverse (zip [opens ..] (fmap PastTurn.events (Foldable.toList (Seq.drop opens past))))
      found = Maybe.listToMaybe (Maybe.mapMaybe (\(i, events) -> fmap ((,) i . movedBetween) (arrivalIn events oid)) turns)
      within i = maybe True (< i)
   in case found of
        Just (i, moved) -> Map.mapMaybe (\lastTurn -> if within i lastTurn then Just moved else Nothing) lastTurns
        Nothing -> Map.empty

arrivalIn :: Seq.Seq LoggedEvent.LoggedEvent -> ObjectId.ObjectId -> Maybe ZoneChange.ZoneChange
arrivalIn events oid =
  let arrival event = case event of
        GameEvent.CardArrived change -> Just change
        _ -> movedChange event
      mine = filter ((== oid) . ZoneChange.object) (Maybe.mapMaybe (arrival . LoggedEvent.event) (Foldable.toList events))
   in Maybe.listToMaybe (reverse mine)

movedBetween :: ZoneChange.ZoneChange -> MovedBetween.MovedBetween
movedBetween change = MovedBetween.MkMovedBetween {MovedBetween.from = ZoneChange.from change, MovedBetween.to = ZoneChange.to change}

-- CR 601.2a / 400.7: the card a spell was before casting it moved it to the
-- stack this turn; the object itself when no cast made it (a permanent, a copy,
-- CR 707.10). The departed id names nothing live, so its reader takes the CR
-- 608.2h record the move filed.
castCardOf :: ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId
castCardOf oid gs = case arrivalIn (Turn.eventsThisTurn gs) oid of
  Just change | ZoneChange.to change == Zone.Stack -> ZoneChange.departed change
  _ -> oid

-- The zone change of a permanent ENTERING THE BATTLEFIELD, if the event is one.
-- The entrant is ZoneChange.object, CR 400.7's NEW object, and not
-- ZoneChange.departed.
enteredBattlefieldChange :: GameEvent.GameEvent -> Maybe ZoneChange.ZoneChange
enteredBattlefieldChange event = do
  change <- movedChange event
  if ZoneChange.to change == Zone.Battlefield then Just change else Nothing

entryGroup :: ObjectId.ObjectId -> GameState.GameState -> Maybe EventGroup.EventGroup
entryGroup oid gs =
  let entered logged = maybe False ((== oid) . ZoneChange.object) (enteredBattlefieldChange (LoggedEvent.event logged))
   in fmap (LoggedEvent.group . Seq.index (Turn.runningLog gs)) (Seq.findIndexR entered (Turn.runningLog gs))

-- CR 700.4. ONE per departure even where CR 713.8 put two cards into the
-- graveyard: CR 702.69a counts PERMANENTS, which GameEvent.Moved carries and
-- GameEvent.CardArrived does not.
diedChange :: GameEvent.GameEvent -> Maybe ZoneChange.ZoneChange
diedChange = Monad.mfilter dies . movedChange

-- CR 700.4. A GameEvent.CardArrived's can be (CR 713.8, 731.3), though diedChange
-- reads only the Moved event's.
dies :: ZoneChange.ZoneChange -> Bool
dies change = ZoneChange.from change == Zone.Battlefield && ZoneChange.to change == Zone.Graveyard

-- CR 400.7j's finding, read back for a card that says "from anywhere": the
-- objects this id is now, following each logged zone change from the id that
-- left to every id that arrived -- several where a merged or melded permanent
-- came apart (CR 731.3c, 713.8c). None once every trail reaches an id that is
-- gone with no successor. A library card re-minted where it lay (CR 701.24a) is
-- followed too, through LastKnown.remintedAs
-- (ante-tempest-efreet-shuffled-into-a-library-in-response-is-still-traded).
-- The log is the whole game's: a delayed ability can read a slot bound on an
-- earlier turn (CR 603.7c).
currentIncarnations :: ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
currentIncarnations oid gs
  | Map.member oid (GameState.objects gs) = [oid]
  | otherwise =
      let reminted = Map.lookup oid (Snapshots.lastKnown (GameState.snapshots gs)) >>= LastKnown.remintedAs
       in Foldable.concatMap (\x -> currentIncarnations x gs) (arrivalsOf WhichTurn.ThisGame oid gs <> Foldable.toList reminted)

-- CR 400.7j with no "from anywhere": the object this id is, or what its one
-- logged zone change made of it in a public zone (CR 400.2). One change and no
-- further, since a second makes another new object (CR 400.7) that neither
-- sentence of the rule reaches.
publicIncarnations :: ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
publicIncarnations oid gs
  | Map.member oid (GameState.objects gs) = [oid]
  | otherwise = publicArrivalsOf oid gs

-- CR 400.7 / 400.2: the ids this one's logged zone change made of it in a
-- public zone; none while it has not moved. Over the whole game's log, as
-- currentIncarnations
-- (rescue-from-the-underworld-returns-the-target-and-the-sacrificed-card-at-your-next-upkeep).
publicArrivalsOf :: ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
publicArrivalsOf oid gs =
  let public arrival = case zoneOf arrival gs of
        Just zone -> not (isHiddenZone zone)
        Nothing -> False
   in filter public (arrivalsOf WhichTurn.ThisGame oid gs)

-- CR 400.7: the ids a logged Moved entry naming this one as its DEPARTURE
-- arrived as -- none for CR 111.7's token, several for a melded or merged
-- permanent's split.
arrivalsOf :: WhichTurn.WhichTurn -> ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
arrivalsOf which oid gs =
  let arrivedFrom event = case event of
        GameEvent.Moved m | ZoneChange.departed (Moved.change m) == oid -> Foldable.toList (Moved.arrivals m)
        _ -> []
   in Foldable.concatMap (arrivedFrom . LoggedEvent.event) (turnLog which Nothing gs)

-- CR 110.2a / 713.8e: who put this arrival onto the battlefield, a melded
-- permanent's later cards included.
putterOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
putterOf oid gs =
  let putter event = case event of
        GameEvent.Moved m | Foldable.elem oid (Moved.arrivals m) -> Moved.putBy m
        _ -> Nothing
   in Foldable.asum (fmap (putter . LoggedEvent.event) (Foldable.toList (turnLog WhichTurn.ThisGame Nothing gs)))

-- CR 400.7: arrivalsOf read from the other end, each logged arrival keyed to
-- the id it departed as.
departures :: WhichTurn.WhichTurn -> GameState.GameState -> Map.Map ObjectId.ObjectId ObjectId.ObjectId
departures which gs =
  let departed event = case event of
        GameEvent.Moved m -> fmap (\arrival -> (arrival, ZoneChange.departed (Moved.change m))) (Foldable.toList (Moved.arrivals m))
        _ -> []
   in Map.fromList (Foldable.concatMap (departed . LoggedEvent.event) (turnLog which Nothing gs))

-- CR 701.24a: each library card re-minted where it lay, keyed to the id it had
-- before.
remintedFrom :: GameState.GameState -> Map.Map ObjectId.ObjectId ObjectId.ObjectId
remintedFrom gs =
  Map.fromList
    ( do
        (oid, known) <- Map.toList (Snapshots.lastKnown (GameState.snapshots gs))
        fresh <- Foldable.toList (LastKnown.remintedAs known)
        pure (fresh, oid)
    )

-- CR 603.6c / 730.4a: whether an object leaving the game left its zone as a
-- zone-change trigger event, and so as a count of such departures reads it.
-- Only a phased-in permanent does when its owner leaves (CR 603.6c); a card
-- that left another zone with its owner did not (Erebos's Titan's ruling,
-- 2015-06-22;
-- ereboss-titan-does-not-return-when-an-opponent-leaves-with-a-creature-card-in-their-graveyard).
-- A card an effect brought into a subgame always did (CR 730.4a), and so did one
-- that became part of a permanent (CR 731.2b) or that an effect put outside the
-- game.
leftItsZone :: LeftTheGame.LeftTheGame -> Bool
leftItsZone l = case LeftTheGame.cause l of
  GameExit.OwnerLeft -> LeftTheGame.from l == Zone.Battlefield
  GameExit.IntoSubgame -> True
  GameExit.PutOutside -> True
  GameExit.IntoPermanent -> True

-- CR 400.7: the event group this turn in which this id stopped existing: the
-- first logged GameEvent.Moved naming it among Moved.departures, or CR 800.4a's
-- GameEvent.LeftTheGame. A move naming it among its own arrivals is
-- Event.Record.recordMintedArrival's pseudo-move minting it, not a departure
-- (banisher-priest-token-copy-and-its-card-return-their-prisoners-together).
departedIn :: ObjectId.ObjectId -> GameState.GameState -> Maybe EventGroup.EventGroup
departedIn oid gs =
  let left event = case event of
        GameEvent.Moved m -> Foldable.elem oid (Moved.departures m) && Foldable.notElem oid (Moved.arrivals m)
        GameEvent.LeftTheGame l -> LeftTheGame.object l == oid
        _ -> False
   in fmap LoggedEvent.group (Foldable.find (left . LoggedEvent.event) (Turn.eventsThisTurn gs))

-- CR 608.2h / 303.4b: hostWithLastKnown, kept only while the host was still
-- that object as the bearer last existed. A host that left before its bearer
-- did left it attached to nothing (CR 400.7, 704.5m; Spellweaver Volute's
-- ruling, 2007-05-01;
-- spellweaver-volute-copies-nothing-when-its-card-is-exiled-in-response); one
-- that left with it or after it did not. Both leave after the ability triggers,
-- so departedIn's turn holds both departures.
hostAsLastExisted :: ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
hostAsLastExisted bearer gs = do
  host <- hostWithLastKnown bearer gs
  let present = Maybe.isJust (lookupObject host gs)
      leftNoEarlier = case (departedIn host gs, departedIn bearer gs) of
        (Just hostLeft, Just bearerLeft) -> hostLeft >= bearerLeft
        _ -> False
  Monad.guard (present || leftNoEarlier)
  pure host

-- CR 400.7's zone change itself, whatever its ends.
movedChange :: GameEvent.GameEvent -> Maybe ZoneChange.ZoneChange
movedChange event = case event of
  GameEvent.Moved (Moved.MkMoved change _ _ _ _ _ _ _ _ _ _ _ _ _) -> Just change
  GameEvent.Discarded {} -> Nothing
  GameEvent.Drew {} -> Nothing
  GameEvent.SpellCast {} -> Nothing
  GameEvent.SpellCopied _ -> Nothing
  GameEvent.AbilityPutOntoStack _ -> Nothing
  GameEvent.HalfUnlocked {} -> Nothing
  GameEvent.TurnedFaceUp _ -> Nothing
  GameEvent.PermanentActed _ -> Nothing
  GameEvent.Transformed {} -> Nothing
  GameEvent.BecameDesignated {} -> Nothing
  GameEvent.Mentored {} -> Nothing
  GameEvent.Exploited {} -> Nothing
  GameEvent.BecameCrewed _ -> Nothing
  GameEvent.Convoked _ -> Nothing
  GameEvent.TappedForKeyword _ -> Nothing
  GameEvent.Enlisted {} -> Nothing
  GameEvent.PermanentSacrificed {} -> Nothing
  GameEvent.AbilityTriggered {} -> Nothing
  GameEvent.DamageDealt _ -> Nothing
  GameEvent.DamagePrevented {} -> Nothing
  GameEvent.Regenerated {} -> Nothing
  GameEvent.StepBegan {} -> Nothing
  GameEvent.BecameMonarch _ -> Nothing
  GameEvent.TookInitiative _ -> Nothing
  GameEvent.MulliganDeclared _ -> Nothing
  GameEvent.PickedToChooseStarter _ -> Nothing
  GameEvent.StartingPlayerDetermined _ -> Nothing
  GameEvent.Revealed {} -> Nothing
  GameEvent.KeptDrawUnrevealed {} -> Nothing
  GameEvent.Looked {} -> Nothing
  GameEvent.Voted {} -> Nothing
  GameEvent.VoteFinished {} -> Nothing
  GameEvent.ChoseSecretly {} -> Nothing
  GameEvent.Announced {} -> Nothing
  GameEvent.ChoiceRevealed {} -> Nothing
  GameEvent.AttackerDeclared {} -> Nothing
  GameEvent.BecameBlocking {} -> Nothing
  GameEvent.BlocksDeclared {} -> Nothing
  GameEvent.AttackerBlocked {} -> Nothing
  GameEvent.AttackerUnblocked _ -> Nothing
  GameEvent.SpellCountered _ -> Nothing
  GameEvent.AbilityCountered _ -> Nothing
  GameEvent.AbilityActivated _ -> Nothing
  GameEvent.LifeLost {} -> Nothing
  GameEvent.LifeGained {} -> Nothing
  GameEvent.CountersPut {} -> Nothing
  GameEvent.PlayerCountersPut {} -> Nothing
  GameEvent.PlayerCountersRemoved {} -> Nothing
  GameEvent.CountersRemoved {} -> Nothing
  GameEvent.ControlChanged {} -> Nothing
  GameEvent.VentureMarkerEntered {} -> Nothing
  GameEvent.BecameTarget {} -> Nothing
  GameEvent.BecameAttached {} -> Nothing
  GameEvent.BecameUnattached {} -> Nothing
  GameEvent.LeftTheGame _ -> Nothing
  GameEvent.ArrivedUnseen _ -> Nothing
  GameEvent.Milled {} -> Nothing
  GameEvent.PlayerActed _ -> Nothing
  GameEvent.CountedAct _ -> Nothing
  GameEvent.LandPlayed {} -> Nothing
  GameEvent.LostTheGame _ -> Nothing
  GameEvent.ManifestedDread {} -> Nothing
  GameEvent.Instructed {} -> Nothing
  GameEvent.CommittedCrime {} -> Nothing
  GameEvent.Expended {} -> Nothing
  GameEvent.CostAnswered {} -> Nothing
  GameEvent.DieResultSettled _ -> Nothing
  GameEvent.RolledToVisit _ -> Nothing
  GameEvent.PlanarDieRolled _ -> Nothing
  GameEvent.TurnedUpOffDeck _ -> Nothing
  GameEvent.ChaosEnsued _ -> Nothing
  GameEvent.DaytimeChanged _ -> Nothing
  GameEvent.GameBegan -> Nothing
  GameEvent.ClassLevelSet _ -> Nothing
  GameEvent.TrackerChanged _ -> Nothing
  GameEvent.Plotted _ -> Nothing
  GameEvent.BecameAttacked _ -> Nothing
  GameEvent.AttackersDeclared _ -> Nothing
  GameEvent.BandDeclared _ -> Nothing
  GameEvent.BecameTapped _ -> Nothing
  GameEvent.TappedToPay _ -> Nothing
  GameEvent.BecameUntapped _ -> Nothing
  GameEvent.TappedForMana _ -> Nothing
  GameEvent.ManaAdded _ -> Nothing
  GameEvent.ManaAbilityResolved _ -> Nothing
  GameEvent.CoinFlipped {} -> Nothing
  GameEvent.StickerPut _ -> Nothing
  GameEvent.ActivatedAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityFinished _ -> Nothing
  GameEvent.Resolving _ -> Nothing
  GameEvent.CardArrived _ -> Nothing

-- The RECIPIENT an event describes damage being dealt to (CR 120.1).
--
-- The `amount > 0` test below is CR 120.8, a regression fence: every producer
-- already drops a 0 (CR 510.1a, 615.6).
--
-- The LifeLost event the same damage also files is deliberately not an arm: the
-- life loss is a RESULT of the damage (CR 120.3a), so reading it would count a
-- bare "loses 2 life" as damage, and infect damage causes none (CR 120.3b).
damageRecipient :: GameEvent.GameEvent -> Maybe Recipient.Recipient
damageRecipient = fmap fst . damageDealt

-- damageRecipient's answer with the AMOUNT alongside it.
damageDealt :: GameEvent.GameEvent -> Maybe (Recipient.Recipient, Natural.Type.Natural)
damageDealt event = case event of
  GameEvent.DamageDealt ev ->
    if DamageEvent.amount ev > 0
      then Just (DamageEvent.target ev, DamageEvent.amount ev)
      else Nothing
  GameEvent.DamagePrevented {} -> Nothing
  GameEvent.Regenerated {} -> Nothing
  GameEvent.LifeLost {} -> Nothing
  GameEvent.LifeGained {} -> Nothing
  GameEvent.Discarded {} -> Nothing
  GameEvent.Drew {} -> Nothing
  GameEvent.SpellCast {} -> Nothing
  GameEvent.SpellCopied _ -> Nothing
  GameEvent.AbilityPutOntoStack _ -> Nothing
  GameEvent.HalfUnlocked {} -> Nothing
  GameEvent.TurnedFaceUp _ -> Nothing
  GameEvent.PermanentActed _ -> Nothing
  GameEvent.Transformed {} -> Nothing
  GameEvent.BecameDesignated {} -> Nothing
  GameEvent.Mentored {} -> Nothing
  GameEvent.Exploited {} -> Nothing
  GameEvent.BecameCrewed _ -> Nothing
  GameEvent.Convoked _ -> Nothing
  GameEvent.TappedForKeyword _ -> Nothing
  GameEvent.Enlisted {} -> Nothing
  GameEvent.PermanentSacrificed {} -> Nothing
  GameEvent.AbilityTriggered {} -> Nothing
  GameEvent.Moved {} -> Nothing
  GameEvent.StepBegan {} -> Nothing
  GameEvent.BecameMonarch _ -> Nothing
  GameEvent.TookInitiative _ -> Nothing
  GameEvent.MulliganDeclared _ -> Nothing
  GameEvent.PickedToChooseStarter _ -> Nothing
  GameEvent.StartingPlayerDetermined _ -> Nothing
  GameEvent.Revealed {} -> Nothing
  GameEvent.KeptDrawUnrevealed {} -> Nothing
  GameEvent.Looked {} -> Nothing
  GameEvent.Voted {} -> Nothing
  GameEvent.VoteFinished {} -> Nothing
  GameEvent.ChoseSecretly {} -> Nothing
  GameEvent.Announced {} -> Nothing
  GameEvent.ChoiceRevealed {} -> Nothing
  GameEvent.AttackerDeclared {} -> Nothing
  GameEvent.BecameBlocking {} -> Nothing
  GameEvent.BlocksDeclared {} -> Nothing
  GameEvent.AttackerBlocked {} -> Nothing
  GameEvent.AttackerUnblocked _ -> Nothing
  GameEvent.SpellCountered _ -> Nothing
  GameEvent.AbilityCountered _ -> Nothing
  GameEvent.AbilityActivated _ -> Nothing
  GameEvent.CountersPut {} -> Nothing
  GameEvent.PlayerCountersPut {} -> Nothing
  GameEvent.PlayerCountersRemoved {} -> Nothing
  GameEvent.CountersRemoved {} -> Nothing
  GameEvent.ControlChanged {} -> Nothing
  GameEvent.VentureMarkerEntered {} -> Nothing
  GameEvent.BecameTarget {} -> Nothing
  GameEvent.BecameAttached {} -> Nothing
  GameEvent.BecameUnattached {} -> Nothing
  GameEvent.LeftTheGame _ -> Nothing
  GameEvent.ArrivedUnseen _ -> Nothing
  GameEvent.Milled {} -> Nothing
  GameEvent.PlayerActed _ -> Nothing
  GameEvent.CountedAct _ -> Nothing
  GameEvent.LandPlayed {} -> Nothing
  GameEvent.LostTheGame _ -> Nothing
  GameEvent.ManifestedDread {} -> Nothing
  GameEvent.Instructed {} -> Nothing
  GameEvent.CommittedCrime {} -> Nothing
  GameEvent.Expended {} -> Nothing
  GameEvent.CostAnswered {} -> Nothing
  GameEvent.DieResultSettled _ -> Nothing
  GameEvent.RolledToVisit _ -> Nothing
  GameEvent.PlanarDieRolled _ -> Nothing
  GameEvent.TurnedUpOffDeck _ -> Nothing
  GameEvent.ChaosEnsued _ -> Nothing
  GameEvent.DaytimeChanged _ -> Nothing
  GameEvent.GameBegan -> Nothing
  GameEvent.ClassLevelSet _ -> Nothing
  GameEvent.TrackerChanged _ -> Nothing
  GameEvent.Plotted _ -> Nothing
  GameEvent.BecameAttacked _ -> Nothing
  GameEvent.AttackersDeclared _ -> Nothing
  GameEvent.BandDeclared _ -> Nothing
  GameEvent.BecameTapped _ -> Nothing
  GameEvent.TappedToPay _ -> Nothing
  GameEvent.BecameUntapped _ -> Nothing
  GameEvent.TappedForMana _ -> Nothing
  GameEvent.ManaAdded _ -> Nothing
  GameEvent.ManaAbilityResolved _ -> Nothing
  GameEvent.CoinFlipped {} -> Nothing
  GameEvent.StickerPut _ -> Nothing
  GameEvent.ActivatedAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityResolved _ -> Nothing
  GameEvent.TriggeredAbilityFinished _ -> Nothing
  GameEvent.Resolving _ -> Nothing
  GameEvent.CardArrived _ -> Nothing

-- Damage to a permanent a player controls is not damage to them (CR 120.3c, CR
-- 120.3h).
damagedPlayer :: GameEvent.GameEvent -> Maybe PlayerId.PlayerId
damagedPlayer event = damageRecipient event >>= Recipient.playerOf

-- Recipient.objectOf rather than a ToCreature-only case: the question is whether
-- the object was dealt damage, not which card type it had when it was.
damagedObject :: GameEvent.GameEvent -> Maybe ObjectId.ObjectId
damagedObject event = damageRecipient event >>= Recipient.objectOf

-- CR 702.117a / 608.2i: has this player or one of their teammates cast a spell
-- this turn? CR 702.117a's "another" needs no exclusion here: CR 601.2i files
-- the cast event at the END of casting, and this is asked at CR 601.2b.
yourTeamCastASpellThisTurn :: PlayerId.PlayerId -> GameState.GameState -> Bool
yourTeamCastASpellThisTurn pid gs =
  let castByYours event = case castOf event of
        Just cast -> not (areOpponents gs pid (SpellWasCast.player cast))
        Nothing -> False
   in Foldable.any (castByYours . LoggedEvent.event) (Turn.eventsThisTurn gs)

-- CR 702.137a / 608.2i: did an opponent of this player lose life this turn? CR
-- 119.3's loss and not a negative total: life back where it started leaves the
-- loss on the log. Damage files its own GameEvent.LifeLost (CR 120.3a).
opponentLostLifeThisTurn :: PlayerId.PlayerId -> GameState.GameState -> Bool
opponentLostLifeThisTurn pid gs =
  lifeChangedAmong LifeDirection.Lost (Turn.eventsThisTurn gs) (areOpponents gs pid) > 0

-- CR 702.76a / 608.2i. The caller passes the SPELL's creature types.
--
-- Every clause is read off the DamageEvent's deal-time riders, not the board
-- now. `pid` exactly and not the team, unlike CR 702.117a.
prowlDamageThisTurn :: PlayerId.PlayerId -> Set.Set Subtype.Subtype -> GameState.GameState -> Bool
prowlDamageThisTurn pid types gs =
  let prowled logged = case LoggedEvent.event logged of
        GameEvent.DamageDealt ev ->
          DamageEvent.kind ev == DamageKind.Combat
            && Maybe.isJust (damagedPlayer (LoggedEvent.event logged))
            && DamageEvent.dealtByController ev == Just pid
            && not (Set.disjoint types (DamageEvent.dealtByCreatureTypes ev))
        _ -> False
   in Foldable.any prowled (Turn.eventsThisTurn gs)

-- CR 702.173a / 608.2i. "Under your control" governs BOTH halves, so the
-- controller test sits ahead of the disjunction. "By a CREATURE" is not
-- re-asked: only creatures assign combat damage (CR 510.1a).
freerunningDamageThisTurn :: PlayerId.PlayerId -> GameState.GameState -> Bool
freerunningDamageThisTurn pid gs =
  let freeran logged = case LoggedEvent.event logged of
        GameEvent.DamageDealt ev ->
          DamageEvent.kind ev == DamageKind.Combat
            && Maybe.isJust (damagedPlayer (LoggedEvent.event logged))
            && DamageEvent.dealtByController ev == Just pid
            && (Set.member (Subtype.Listed ListedSubtype.Assassin) (DamageEvent.dealtByCreatureTypes ev) || DamageEvent.dealtByCommander ev)
        _ -> False
   in Foldable.any freeran (Turn.eventsThisTurn gs)

-- CR 120.1 / 608.2i: was this PLAYER dealt damage during the turn named?
wasDealtDamage :: WhichTurn.WhichTurn -> Maybe PlayerId.PlayerId -> Maybe DamageKind.DamageKind -> Maybe CardType.CardType -> GameState.GameState -> PlayerId.PlayerId -> Bool
wasDealtDamage which perspective kind by gs pid =
  let counts event = damagedPlayer event == Just pid && eventCounts kind by event
   in Foldable.any (counts . LoggedEvent.event) (turnLog which perspective gs)

-- Parun.Types.DealtDamage's "which damage counts": `by` is a permanent's card
-- type (CR 109.2) and so never a cycled card's. Nothing admits every event.
damageCounts :: Maybe DamageKind.DamageKind -> Maybe CardType.CardType -> DamageEvent.DamageEvent -> Bool
damageCounts kind by ev =
  Foldable.all (== DamageEvent.kind ev) kind
    && Foldable.all (\x -> Set.member x (DamageEvent.dealtByCardTypes ev) && DamageEvent.dealtFromZone ev == Just Zone.Battlefield) by

eventCounts :: Maybe DamageKind.DamageKind -> Maybe CardType.CardType -> GameEvent.GameEvent -> Bool
eventCounts kind by event = case event of
  GameEvent.DamageDealt ev -> damageCounts kind by ev
  _ -> Maybe.isNothing kind && Maybe.isNothing by

-- CR 120.1 / 608.2i.
damageDealtToPlayerThisTurn :: Maybe DamageKind.DamageKind -> Maybe CardType.CardType -> GameState.GameState -> PlayerId.PlayerId -> Natural.Type.Natural
damageDealtToPlayerThisTurn kind by gs pid =
  Foldable.sum
    ( Maybe.mapMaybe
        ( \logged -> case damageDealt (LoggedEvent.event logged) of
            Just (recipient, amount) | Recipient.playerOf recipient == Just pid && eventCounts kind by (LoggedEvent.event logged) -> Just amount
            _ -> Nothing
        )
        (Foldable.toList (Turn.eventsThisTurn gs))
    )

-- CR 120.1 / 608.2i: how much damage was dealt to, or by, this OBJECT this
-- turn, keyed by the event's other side: each source, or each recipient by
-- Recipient.referent, so one permanent hit under two CR 115.4 tags is one key.
--
-- The LOG and not Object.damage: regeneration removes every mark (CR 120.6) and
-- wither and infect leave none (CR 120.3d), yet the creature was dealt the
-- damage. The log also outlives the id CR 400.7 deletes as the creature dies.
-- `measure` is what each event adds: its amount, or its CR 120.10 excess.
damageDealtThisTurn :: DamageDirection.DamageDirection -> (DamageEvent.DamageEvent -> Natural.Type.Natural) -> (DamageEvent.DamageEvent -> Bool) -> GameState.GameState -> ObjectId.ObjectId -> Map.Map Recipient.Recipient Natural.Type.Natural
damageDealtThisTurn direction measure admits gs oid =
  let source ev = Recipient.ToObject (DamageEvent.source ev)
      ends recipient ev = case direction of
        DamageDirection.DealtTo -> (Recipient.referent recipient, source ev)
        DamageDirection.DealtBy -> (source ev, Recipient.referent recipient)
   in Map.fromListWith
        (+)
        ( Maybe.mapMaybe
            ( \logged -> case (damageDealt (LoggedEvent.event logged), LoggedEvent.event logged) of
                (Just (recipient, _), GameEvent.DamageDealt ev)
                  | (this, other) <- ends recipient ev, this == Recipient.ToObject oid, admits ev -> Just (other, measure ev)
                _ -> Nothing
            )
            (Foldable.toList (Turn.eventsThisTurn gs))
        )

-- The player an event describes gaining or losing life, as the direction asks,
-- and how much (CR 119.3). The AMOUNT, because CR 702.15e keeps two
-- simultaneous lifelink gains separate EVENTS, the wrong unit for a total.
lifeChangeOf :: LifeDirection.LifeDirection -> GameEvent.GameEvent -> Maybe (PlayerId.PlayerId, Natural.Type.Natural)
lifeChangeOf direction event =
  let toward side (LifeChange.MkLifeChange pid amount _ _ _) = if side == direction then Just (pid, amount) else Nothing
   in case event of
        GameEvent.LifeGained change -> toward LifeDirection.Gained change
        -- A loss is not a negative gain, and stays a loss whatever is gained after
        -- it (First Response's ruling, 2020-11-10).
        GameEvent.LifeLost change -> toward LifeDirection.Lost change
        GameEvent.Moved {} -> Nothing
        GameEvent.Discarded {} -> Nothing
        GameEvent.Drew {} -> Nothing
        GameEvent.SpellCast {} -> Nothing
        GameEvent.SpellCopied _ -> Nothing
        GameEvent.AbilityPutOntoStack _ -> Nothing
        GameEvent.HalfUnlocked {} -> Nothing
        GameEvent.TurnedFaceUp _ -> Nothing
        GameEvent.PermanentActed _ -> Nothing
        GameEvent.Transformed {} -> Nothing
        GameEvent.BecameDesignated {} -> Nothing
        GameEvent.Mentored {} -> Nothing
        GameEvent.Exploited {} -> Nothing
        GameEvent.BecameCrewed _ -> Nothing
        GameEvent.Convoked _ -> Nothing
        GameEvent.TappedForKeyword _ -> Nothing
        GameEvent.Enlisted {} -> Nothing
        GameEvent.PermanentSacrificed {} -> Nothing
        GameEvent.AbilityTriggered {} -> Nothing
        GameEvent.DamageDealt _ -> Nothing
        GameEvent.DamagePrevented {} -> Nothing
        GameEvent.Regenerated {} -> Nothing
        GameEvent.StepBegan {} -> Nothing
        GameEvent.BecameMonarch _ -> Nothing
        GameEvent.TookInitiative _ -> Nothing
        GameEvent.MulliganDeclared _ -> Nothing
        GameEvent.PickedToChooseStarter _ -> Nothing
        GameEvent.StartingPlayerDetermined _ -> Nothing
        GameEvent.Revealed {} -> Nothing
        GameEvent.KeptDrawUnrevealed {} -> Nothing
        GameEvent.Looked {} -> Nothing
        GameEvent.Voted {} -> Nothing
        GameEvent.VoteFinished {} -> Nothing
        GameEvent.ChoseSecretly {} -> Nothing
        GameEvent.Announced {} -> Nothing
        GameEvent.ChoiceRevealed {} -> Nothing
        GameEvent.AttackerDeclared {} -> Nothing
        GameEvent.BecameBlocking {} -> Nothing
        GameEvent.BlocksDeclared {} -> Nothing
        GameEvent.AttackerBlocked {} -> Nothing
        GameEvent.AttackerUnblocked _ -> Nothing
        GameEvent.SpellCountered _ -> Nothing
        GameEvent.AbilityCountered _ -> Nothing
        GameEvent.AbilityActivated _ -> Nothing
        GameEvent.CountersPut {} -> Nothing
        GameEvent.PlayerCountersPut {} -> Nothing
        GameEvent.PlayerCountersRemoved {} -> Nothing
        GameEvent.CountersRemoved {} -> Nothing
        GameEvent.ControlChanged {} -> Nothing
        GameEvent.VentureMarkerEntered {} -> Nothing
        GameEvent.BecameTarget {} -> Nothing
        GameEvent.BecameAttached {} -> Nothing
        GameEvent.BecameUnattached {} -> Nothing
        GameEvent.LeftTheGame _ -> Nothing
        GameEvent.ArrivedUnseen _ -> Nothing
        GameEvent.Milled {} -> Nothing
        GameEvent.PlayerActed _ -> Nothing
        GameEvent.CountedAct _ -> Nothing
        GameEvent.LandPlayed {} -> Nothing
        GameEvent.LostTheGame _ -> Nothing
        GameEvent.ManifestedDread {} -> Nothing
        GameEvent.Instructed {} -> Nothing
        GameEvent.CommittedCrime {} -> Nothing
        GameEvent.Expended {} -> Nothing
        GameEvent.CostAnswered {} -> Nothing
        GameEvent.DieResultSettled _ -> Nothing
        GameEvent.RolledToVisit _ -> Nothing
        GameEvent.PlanarDieRolled _ -> Nothing
        GameEvent.TurnedUpOffDeck _ -> Nothing
        GameEvent.ChaosEnsued _ -> Nothing
        GameEvent.DaytimeChanged _ -> Nothing
        GameEvent.GameBegan -> Nothing
        GameEvent.ClassLevelSet _ -> Nothing
        GameEvent.TrackerChanged _ -> Nothing
        GameEvent.Plotted _ -> Nothing
        GameEvent.BecameAttacked _ -> Nothing
        GameEvent.AttackersDeclared _ -> Nothing
        GameEvent.BandDeclared _ -> Nothing
        GameEvent.BecameTapped _ -> Nothing
        GameEvent.TappedToPay _ -> Nothing
        GameEvent.BecameUntapped _ -> Nothing
        GameEvent.TappedForMana _ -> Nothing
        GameEvent.ManaAdded _ -> Nothing
        GameEvent.ManaAbilityResolved _ -> Nothing
        GameEvent.CoinFlipped {} -> Nothing
        GameEvent.StickerPut _ -> Nothing
        GameEvent.ActivatedAbilityResolved _ -> Nothing
        GameEvent.TriggeredAbilityResolved _ -> Nothing
        GameEvent.TriggeredAbilityFinished _ -> Nothing
        GameEvent.Resolving _ -> Nothing
        GameEvent.CardArrived _ -> Nothing

-- CR 119.3 / 608.2i. SUMMED over the amounts rather than counted over the
-- events.
lifeChangedIn :: LifeDirection.LifeDirection -> Seq.Seq LoggedEvent.LoggedEvent -> PlayerId.PlayerId -> Natural.Type.Natural
lifeChangedIn direction events pid = lifeChangedAmong direction events (== pid)

lifeChangedAmong :: LifeDirection.LifeDirection -> Seq.Seq LoggedEvent.LoggedEvent -> (PlayerId.PlayerId -> Bool) -> Natural.Type.Natural
lifeChangedAmong direction events admits =
  Foldable.sum (fmap snd (filter (admits . fst) (Maybe.mapMaybe (lifeChangeOf direction . LoggedEvent.event) (Foldable.toList events))))

-- | The acts recorded as GameEvent.CountedAct rather than GameEvent.PlayerActed:
-- each carries a count, which a trigger watching it binds as its event amount.
-- PlayerAction.RollDice is a CountedAct only for a numbered die (CR 901.9d), so
-- it is not here (Parun.Engine.Event.Binding.eventBindingSlotsSometimes).
countedActions :: Set.Set PlayerAction.PlayerAction
countedActions = Set.fromList [PlayerAction.Clash, PlayerAction.CollectEvidence, PlayerAction.Conjure, PlayerAction.Discover, PlayerAction.Scry, PlayerAction.ScryToBottom, PlayerAction.Seek]

-- | Those whose event names the cards as they arrived (CountedAct.cards), which a
-- trigger watching one binds under Binding.became. CollectEvidence's are named as
-- they left, so they are not here.
cardedActions :: Set.Set PlayerAction.PlayerAction
cardedActions = Set.fromList [PlayerAction.Conjure, PlayerAction.Seek]

-- | CR 603.2.
actOf :: GameEvent.GameEvent -> Maybe (PlayerActed.PlayerActed () PlayerId.PlayerId)
actOf event = case event of
  GameEvent.PlayerActed acted -> Just acted {PlayerActed.causedBy = ()}
  GameEvent.CountedAct counted -> Just PlayerActed.MkPlayerActed {PlayerActed.action = CountedAct.action counted, PlayerActed.player = CountedAct.player counted, PlayerActed.causedBy = ()}
  _ -> Nothing

-- | CR 603.2 / 708.7.
permanentActOf :: GameEvent.GameEvent -> Maybe (PermanentAction.PermanentAction, ObjectId.ObjectId)
permanentActOf event = case event of
  GameEvent.PermanentActed acted -> Just (PermanentActed.action acted, PermanentActed.permanent acted)
  GameEvent.TurnedFaceUp turned -> Just (PermanentAction.TurnFaceUp, TurnedFaceUp.object turned)
  _ -> Nothing

-- CR 603.1b / 608.2i: how many DISTINCT acts of these this player has done this
-- turn.
actionsDoneThisTurn :: Set.Set PlayerAction.PlayerAction -> GameState.GameState -> PlayerId.PlayerId -> Int
actionsDoneThisTurn acts gs pid =
  let actionOf event = case actOf event of
        Just acted | PlayerActed.player acted == pid -> Just (PlayerActed.action acted)
        _ -> Nothing
   in Set.size (Set.intersection acts (Set.fromList (Maybe.mapMaybe (actionOf . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs)))))

-- | How many of this turn's events the player is the one doing (CR 700.13,
-- 700.17).
doneThisTurn :: (GameEvent.GameEvent -> Maybe PlayerId.PlayerId) -> GameState.GameState -> PlayerId.PlayerId -> Int
doneThisTurn doer gs pid =
  Foldable.length (filter ((== Just pid) . doer . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs)))

-- | CR 700.17.
dilemmaFacer :: GameEvent.GameEvent -> Maybe PlayerId.PlayerId
dilemmaFacer event = case event of
  GameEvent.Instructed faced | Instructed.act faced == InstructedAct.FaceDilemma -> Instructed.player faced
  _ -> Nothing

-- | CR 608.2i: how many spells and abilities had a player do any of these this
-- turn, one that had several done counting once.
instructedThisTurn :: Set.Set InstructedAct.InstructedAct -> GameState.GameState -> Int
instructedThisTurn acts gs =
  Set.size (Set.fromList (fmap Instructed.object (Maybe.mapMaybe (instructedAmong acts . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs)))))

instructedAmong :: Set.Set InstructedAct.InstructedAct -> GameEvent.GameEvent -> Maybe Instructed.Instructed
instructedAmong acts event = case event of
  GameEvent.Instructed instructed | Set.member (Instructed.act instructed) acts -> Just instructed
  _ -> Nothing

-- | CR 700.13.
criminal :: GameEvent.GameEvent -> Maybe PlayerId.PlayerId
criminal event = case event of
  GameEvent.CommittedCrime crime -> Just (CommittedCrime.player crime)
  _ -> Nothing

-- | CR 706.2: who rolled a die with such a result, after every modifier.
rollerOf :: (Natural.Type.Natural -> Bool) -> GameEvent.GameEvent -> Maybe PlayerId.PlayerId
rollerOf admits event = case event of
  GameEvent.DieResultSettled settled | DieResult.reading settled == RollReading.FinalResult && admits (DieResult.result settled) -> Just (DieResult.roller settled)
  _ -> Nothing

-- | CR 706.7: who rolled a die, whatever it showed, the planar die included. A
-- reroll replaces the die it rerolls and is none of its own (Resolute
-- Veggiesaur's ruling).
dieRoller :: GameEvent.GameEvent -> Maybe PlayerId.PlayerId
dieRoller event = case event of
  GameEvent.PlanarDieRolled rolled -> PlanarDieRolled.roller rolled <$ PlanarDieRolled.face rolled
  _ -> rollerOf (const True) event

-- | The place among this player's dice this turn the next one they roll takes.
nextDie :: PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural
nextDie pid gs = Int.toNaturalSaturating (doneThisTurn dieRoller gs pid) + 1

-- | CR 701.52a: the Attractions this player visited this turn, gone or not.
visitedThisTurn :: GameState.GameState -> PlayerId.PlayerId -> Set.Set ObjectId.ObjectId
visitedThisTurn gs pid =
  let visitedBy event = case event of
        GameEvent.RolledToVisit roll | DieResult.roller (VisitRoll.rolled roll) == pid -> VisitRoll.visited roll
        _ -> Set.empty
   in foldMap (visitedBy . LoggedEvent.event) (Turn.eventsThisTurn gs)

-- | CR 901.9.
planarRoller :: GameEvent.GameEvent -> Maybe PlayerId.PlayerId
planarRoller event = case event of
  GameEvent.PlanarDieRolled rolled -> Just (PlanarDieRolled.roller rolled)
  _ -> Nothing

-- | CR 700.14: off the player's latest GameEvent.Expended.
manaExpendedThisTurn :: GameState.GameState -> PlayerId.PlayerId -> Natural.Type.Natural
manaExpendedThisTurn gs pid =
  let reached event = case event of
        GameEvent.Expended expended | Expended.player expended == pid -> Just (Expended.after expended)
        _ -> Nothing
   in Maybe.fromMaybe 0 (Foldable.foldl' (\latest logged -> Foldable.asum [reached (LoggedEvent.event logged), latest]) Nothing (Turn.eventsThisTurn gs))

-- | CR 702.132a: a player chosen to assist who paid nothing has no
-- GameEvent.Expended and so is none.
assistantOf :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Maybe PlayerId.PlayerId
assistantOf spell caster gs =
  let helped event = case event of
        GameEvent.Expended expended | Expended.spell expended == spell && Expended.player expended /= caster -> Just (Expended.player expended)
        _ -> Nothing
   in Foldable.asum (fmap (helped . LoggedEvent.event) (Turn.eventsThisTurn gs))

-- CR 508.1a / 608.2i: how many distinct creatures this player declared as
-- attackers this turn, one declared in two combat phases once (Windbrisk
-- Heights' ruling, 2007-10-01).
--
-- The ATTACKING PLAYER is read off the event rather than resolved through CR
-- 506.2 (CR 805.10a, 805.10c). CR 508.4's creature put onto the battlefield
-- attacking stays out, only Parun.Engine.Combat.declareAttackers appending the
-- event.
attackersDeclaredThisTurn :: GameState.GameState -> PlayerId.PlayerId -> Natural.Type.Natural
attackersDeclaredThisTurn gs pid =
  Natural.length
    ( Set.toList
        ( Set.fromList
            (fmap AttackerDeclared.attacker (filter (\declared -> AttackerDeclared.attackingPlayer declared == pid) (Foldable.toList (attacksInLog (Turn.eventsThisTurn gs)))))
        )
    )

-- CR 508.1b / 508.3b: a target attacked in an earlier combat phase (CR 500.8)
-- stays, where Combat.declaredAttackedBy is cleared by CR 511.3.
attackedThisTurnBy :: GameState.GameState -> PlayerId.PlayerId -> Set.Set AttackTarget.AttackTarget
attackedThisTurnBy gs pid =
  Set.fromList
    (fmap AttackerDeclared.target (filter (\declared -> AttackerDeclared.attackingPlayer declared == pid) (Foldable.toList (attacksInLog (Turn.eventsThisTurn gs)))))

-- CR 508.1a.
attacksInLog :: Seq.Seq LoggedEvent.LoggedEvent -> Seq.Seq AttackerDeclared.AttackerDeclared
attacksInLog events =
  let attackOf event = case event of
        GameEvent.AttackerDeclared x -> Just x
        _ -> Nothing
   in Seq.fromList (Maybe.mapMaybe (attackOf . LoggedEvent.event) (Foldable.toList events))

-- CR 508.1a / 800.4i: every attacking player's declarations on this player's
-- own most recent turn (CR 805.4).
attacksInOwnLastTurn :: GameState.GameState -> PlayerId.PlayerId -> Seq.Seq AttackerDeclared.AttackerDeclared
attacksInOwnLastTurn gs = attacksInLog . declarationWindow gs AttackedDuring.TheirLastTurn

-- CR 508.1a / 509.1a: the log a window relative to this player spans.
--
-- Unprinted: PlayerScope.AttackedYou since an upkeep or during a last combat,
-- and Quantity.DeclaredDuring during a last combat, this turn or over no parts;
-- Parun.EffectLintSpec's "no card writes a combat-declaration window nothing
-- prints" keeps them out of card data.
declarationWindow :: GameState.GameState -> AttackedDuring.AttackedDuring -> PlayerId.PlayerId -> Seq.Seq LoggedEvent.LoggedEvent
declarationWindow gs during pid = case during of
  AttackedDuring.TheirLastTurn -> maybe Seq.empty PastTurn.events (lastTurnOf pid gs)
  AttackedDuring.ThisTurn -> Turn.eventsThisTurn gs
  AttackedDuring.SinceTheirLastUpkeep -> sinceLastUpkeep gs pid
  AttackedDuring.TheirLastCombat -> foldMap snd (lastCombat gs pid)

-- CR 503.1 / 608.2i: the game's log after the beginning of this player's most
-- recent upkeep that has ended. An upkeep is theirs when its turn is (CR 805.4,
-- StepBegan.player), and has ended once a later step of that turn's player has
-- begun: one in progress is not their "last". Grand Melee's finished turns sit
-- in the order they closed rather than event order (CR 807.4b), which no board
-- tells apart: running turns sit four seats apart under a range of influence of
-- 1 (CR 807.2a, 807.4d).
--
-- With no such upkeep, the whole game's log
-- (docs/decisions/what-since-your-last-turn-ended-spans-before-your-first-turn.md).
sinceLastUpkeep :: GameState.GameState -> PlayerId.PlayerId -> Seq.Seq LoggedEvent.LoggedEvent
sinceLastUpkeep gs pid =
  let logs = gameLog gs
      -- Newest first, so the scan stops at the upkeep it is after; `later`
      -- holds the players whose turns have begun a step since.
      scan later kept rest = case rest of
        [] -> kept
        entry : older -> case LoggedEvent.event entry of
          GameEvent.StepBegan step
            | StepBegan.phase step == Phase.Beginning BeginningStep.Upkeep && Turn.sharesTurn gs pid (StepBegan.player step) && Set.member (StepBegan.player step) later -> kept
            | otherwise -> scan (Set.insert (StepBegan.player step) later) (entry : kept) older
          _ -> scan later (entry : kept) older
   in Seq.fromList (scan Set.empty [] (Foldable.toList (Seq.reverse logs)))

-- CR 608.2i: oldest first.
gameLog :: GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent
gameLog gs = foldMap PastTurn.events (History.pastTurns (GameState.history gs)) <> Turn.runningLog gs

-- CR 506.1 / 500.8 / 608.2i: the log of this player's most recent combat phase
-- that has ended, after the entry that began it, none before their first. One in
-- progress is not their "last"; one with no attack declared is, Territorial
-- Hellkite's ruling (the territorial-hellkite scenarios). A combat phase is
-- theirs when its turn is (CR 805.4), and another player's between is no part of
-- it.
lastCombat :: GameState.GameState -> PlayerId.PlayerId -> Maybe (LoggedEvent.LoggedEvent, Seq.Seq LoggedEvent.LoggedEvent)
lastCombat gs pid =
  -- Newest first: `ended` once a step after the combat being read is seen,
  -- `kept` the events since the last step read as outside it.
  let scan ended kept rest = case rest of
        [] -> Nothing
        entry : older -> case LoggedEvent.event entry of
          GameEvent.StepBegan step -> case StepBegan.phase step of
            Phase.Combat CombatStep.BeginningOfCombat
              | ended && Turn.sharesTurn gs pid (StepBegan.player step) -> Just (entry, Seq.fromList kept)
              | otherwise -> scan True [] older
            Phase.Combat _ -> scan ended (entry : kept) older
            _ -> scan True [] older
          _ -> scan ended (entry : kept) older
   in scan False [] (Foldable.toList (Seq.reverse (gameLog gs)))

-- CR 508.1a / 509.1a / 509.1h: did this object play one of these parts in
-- combat in this player's window? Attacking and blocking are declarations only:
-- CR 508.4's creature put onto the battlefield attacking, or CR 509.4's
-- blocking, never did. Becoming blocked is any road onto the status.
declaredDuring :: GameState.GameState -> AttackedDuring.AttackedDuring -> Set.Set CombatPart.CombatPart -> PlayerId.PlayerId -> ObjectId.ObjectId -> Bool
declaredDuring gs during parts pid oid =
  let playedAs event = case event of
        GameEvent.AttackerDeclared declared | AttackerDeclared.attacker declared == oid -> Just CombatPart.Attacker
        GameEvent.BlocksDeclared declared | BlocksDeclared.blocker declared == oid -> Just CombatPart.Blocker
        _ | blockedAttacker event == Just oid -> Just CombatPart.BlockedCreature
        _ -> Nothing
   in Foldable.any (maybe False (\part -> Set.member part parts) . playedAs . LoggedEvent.event) (declarationWindow gs during pid)

-- CR 508.1a: the players during whose own most recent turn this object was
-- declared as an attacker.
attackedInOwnLastTurns :: ObjectId.ObjectId -> GameState.GameState -> Set.Set PlayerId.PlayerId
attackedInOwnLastTurns oid gs = Set.fromList (filter (\pid -> declaredDuring gs AttackedDuring.TheirLastTurn (Set.singleton CombatPart.Attacker) pid oid) (GameState.seating gs))

-- CR 508.1b / 800.4i: how many of these players attacked this player during
-- their OWN most recent turn. A departed player among them counts until
-- lastTurnOf expires it.
attackersInTheirLastTurn :: GameState.GameState -> [PlayerId.PlayerId] -> PlayerId.PlayerId -> Natural.Type.Natural
attackersInTheirLastTurn gs attackers victim = Natural.length (filter (\attacking -> attacked gs AttackedDuring.TheirLastTurn (Set.singleton AttackTargetKind.OfPlayer) attacking victim) attackers)

-- CR 508.1b / 508.5: did @attacking@ declare an attacker, in the window, at
-- @victim@ or at a permanent of one of these kinds @victim@ defended? The
-- defender is the one the declaration recorded, so "you control" is read as the
-- attack was declared
-- (docs/decisions/whose-planeswalker-an-opponent-attacked-this-turn.md;
-- data/scenarios/sandswirl-wanderglyph/cr-508-5-sandswirl-wanderglyph-stops-an-opponent-who-took-the-planeswalker-they-attacked.json).
-- Declarations only: CR 508.4's creature put onto the battlefield attacking
-- never "attacked".
attacked :: GameState.GameState -> AttackedDuring.AttackedDuring -> Set.Set AttackTargetKind.AttackTargetKind -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
attacked gs during kinds attacking victim =
  let rows = attacksInLog (declarationWindow gs during attacking)
   in Foldable.any
        (\row -> AttackerDeclared.attackingPlayer row == attacking && AttackerDeclared.defender row == victim && Set.member (attackTargetKind (AttackerDeclared.target row)) kinds)
        rows

-- CR 506.3.
attackTargetKind :: AttackTarget.AttackTarget -> AttackTargetKind.AttackTargetKind
attackTargetKind target = case target of
  AttackTarget.OfPlayer {} -> AttackTargetKind.OfPlayer
  AttackTarget.OfPlaneswalker {} -> AttackTargetKind.OfPlaneswalker
  AttackTarget.OfBattle {} -> AttackTargetKind.OfBattle

-- CR 509.1h / 608.2i: did this OBJECT become a blocked creature this turn?
--
-- The LOG and not Combat.blockers: that record is emptied at the end of combat,
-- and the log also outlives the id CR 400.7 deletes as the creature dies. Every
-- road onto the blocked status records the event.
wasBlockedThisTurn :: GameState.GameState -> ObjectId.ObjectId -> Bool
wasBlockedThisTurn gs oid = Foldable.any ((== Just oid) . blockedAttacker . LoggedEvent.event) (Turn.eventsThisTurn gs)

-- CR 608.2i.
timesIn :: Seq.Seq LoggedEvent.LoggedEvent -> (GameEvent.GameEvent -> Maybe ObjectId.ObjectId) -> ObjectId.ObjectId -> Integer
timesIn events happenedTo oid = toInteger (Foldable.length (Seq.filter ((== Just oid) . happenedTo . LoggedEvent.event) events))

-- CR 701.26a: who tapped a permanent that was none of these card types as it
-- became tapped (CR 608.2i).
tapperOf :: Set.Set CardType.CardType -> GameEvent.GameEvent -> Maybe PlayerId.PlayerId
tapperOf excluding event = case event of
  GameEvent.BecameTapped t | Set.disjoint excluding (BecameTapped.cardTypes t) -> Just (BecameTapped.tapper t)
  _ -> Nothing

-- CR 701.26a.
tappedOf :: GameEvent.GameEvent -> Maybe ObjectId.ObjectId
tappedOf event = case event of
  GameEvent.BecameTapped t -> Just (BecameTapped.permanent t)
  _ -> Nothing

-- CR 702.140d.
mutatedOf :: GameEvent.GameEvent -> Maybe ObjectId.ObjectId
mutatedOf event = case event of
  GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Mutate oid _ _ _ _) -> Just oid
  _ -> Nothing

-- CR 701.19a.
regeneratedOf :: GameEvent.GameEvent -> Maybe ObjectId.ObjectId
regeneratedOf event = case event of
  GameEvent.Regenerated r -> Just (Regenerated.permanent r)
  _ -> Nothing

-- CR 508.1a.
declaredAttackerOf :: GameEvent.GameEvent -> Maybe ObjectId.ObjectId
declaredAttackerOf event = case event of
  GameEvent.AttackerDeclared x -> Just (AttackerDeclared.attacker x)
  _ -> Nothing

-- CR 106.12a.
tappedForManaOf :: GameEvent.GameEvent -> Maybe TappedForMana.TappedForMana
tappedForManaOf event = case event of
  GameEvent.TappedForMana tapped -> Just tapped
  _ -> Nothing

-- CR 509.1h. GameEvent.BecameBlocking names the creature that became BLOCKING
-- (CR 509.1g), a different object.
blockedAttacker :: GameEvent.GameEvent -> Maybe ObjectId.ObjectId
blockedAttacker event = case event of
  GameEvent.AttackerBlocked x -> Just (AttackerBlocked.attacker x)
  _ -> Nothing

-- | One ask for up to `ceiling_` of `candidates`, through a prompt whose answer
-- `member` reads. FILTERED, not trusted: an answer naming an object never
-- offered is dropped. One naming more than the ceiling is CR 608.2d's illegal
-- option, so it is asked again rather than trimmed; a repeat of a refused
-- answer, which a pure decider gives, is taken as the empty answer. Keyed on
-- the answer narrowed to the offer, so the recursion terminates. The list
-- carries the offer's order, CR 608.2f's APNAP order where a Set does not.
chooseUpTo :: (r -> ObjectId.ObjectId -> Bool) -> Maybe Natural.Type.Natural -> [ObjectId.ObjectId] -> Prompt.Prompt r -> Game.Game [ObjectId.ObjectId]
chooseUpTo member ceiling_ = chooseGroup member (\given -> maybe True (Natural.length given <=) ceiling_)

-- | chooseUpTo for a group held to more than a count: `admitted` says which
-- groups are legal, the empty one always being so.
chooseGroup :: (r -> ObjectId.ObjectId -> Bool) -> ([ObjectId.ObjectId] -> Bool) -> [ObjectId.ObjectId] -> Prompt.Prompt r -> Game.Game [ObjectId.ObjectId]
chooseGroup member admitted candidates prompt =
  let again rejected = do
        answer <- choose prompt
        let given = filter (member answer) candidates
        if admitted given
          then pure given
          else
            if Set.member given rejected
              then pure []
              else again (Set.insert given rejected)
   in again Set.empty

-- | Picks one at a time, each ask through `pickOne` over the candidates
-- `admitted` lets join the picks so far, until it declines, nothing fits, or
-- `left` runs out, so that no answer can break the bound and every set within
-- it is reachable. The picks in the order made.
pickWithin ::
  ([ObjectId.ObjectId] -> Game.Game [ObjectId.ObjectId]) ->
  ([ObjectId.ObjectId] -> ObjectId.ObjectId -> Bool) ->
  Maybe Natural.Type.Natural ->
  [ObjectId.ObjectId] ->
  Game.Game [ObjectId.ObjectId]
pickWithin pickOne admitted =
  let go taken left available =
        let fits = filter (admitted taken) available
         in if Foldable.null fits || left == Just 0
              then pure []
              else do
                picked <- pickOne fits
                case picked of
                  [] -> pure []
                  next : _ -> (next :) <$> go (next : taken) (fmap (subtract 1) left) (List.delete next available)
   in go []

-- | CR 608.2d's choice of objects out of candidates, at a count read through
-- `amount`. A chooser ref naming no seat, or several, picks nothing (CR 101.3)
-- whatever the count; one naming a seat is asked through `chooser` only where a
-- real choice remains, so CR 800.4g's reassignment is never asked for a choice
-- with one answer.
--
-- Exactly: every candidate where there are as many as the count or fewer (CR
-- 608.2d, 609.3), and otherwise ONE ask per pick, each over the candidates the
-- earlier picks left. That is the same decision as one simultaneous choice, CR
-- 101.4c leaving the order to that player.
--
-- UpTo: ONE ask over every candidate, skipped at none and at a ceiling of zero,
-- and asked at one, where declining is a second answer.
--
-- Exactly under `admits` (the picks so far, and whether a candidate may join
-- them): each ask offers only the candidates the earlier picks admit, the rest
-- are taken unasked once they all fit together, and the picks stop short of the
-- count where none is left (CR 609.3; the scenario "Celestial Judgment offers no
-- second creature of a power already spared"). A bound under which an early pick
-- could strand the count is kept out of card data by Parun.EffectLintSpec's "no
-- chosen card states a total its pick cannot read".
--
-- UpTo under `admits`: one ask PER PICK through pickWithin, each declinable, so
-- no answer can break the bound and every set within it is reachable, in any
-- order, but that a pick weighing less than nothing (CR 107.1b) comes before
-- the one it makes room for (the scenario "Michelangelo's Technique offers a
-- second card only within the mana value left").
--
-- Beside the picks, the seat that was asked: Nothing where nobody was.
pickCounted ::
  Bool ->
  Game.Game (Maybe PlayerId.PlayerId) ->
  (PlayerId.PlayerId -> [ObjectId.ObjectId] -> Game.Game (Maybe ObjectId.ObjectId)) ->
  (Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Maybe Natural.Type.Natural -> Prompt.Prompt (Set.Set ObjectId.ObjectId)) ->
  (Quantity.Quantity -> Natural.Type.Natural) ->
  HowMany.HowMany ->
  Maybe ([ObjectId.ObjectId] -> ObjectId.ObjectId -> Bool) ->
  [ObjectId.ObjectId] ->
  Game.Game (Maybe PlayerId.PlayerId, [ObjectId.ObjectId])
pickCounted named chooser one_ several amount count admits candidates =
  let asking body = chooser >>= maybe (pure (Nothing, [])) (\who -> (,) (Just who) <$> body who)
      upTo who ceiling_ available = do
        gs <- State.get
        chooseUpTo (flip Set.member) ceiling_ available (several (Decide.deciderFor who gs) who available ceiling_)
      fits = Maybe.fromMaybe (\_ _ -> True) admits
      settled taken left offer = Natural.length offer <= left && Foldable.and (zipWith (\earlier -> fits (earlier <> taken)) (List.inits offer) offer)
      pick who taken left available =
        let offer = filter (fits taken) available
         in if settled taken left offer
              then pure offer
              else
                if left == (0 :: Natural.Type.Natural)
                  then pure []
                  else do
                    picked <- one_ who offer
                    case picked of
                      Nothing -> pure []
                      Just next -> (next :) <$> pick who (next : taken) (left - 1) (List.delete next offer)
   in case count of
        HowMany.Exactly q
          | not named -> pure (Nothing, [])
          | settled [] (amount q) candidates -> pure (Nothing, candidates)
          | otherwise -> asking (\who -> pick who [] (amount q) candidates)
        HowMany.UpTo q ->
          let ceiling_ = fmap amount q
              offer = filter (fits []) candidates
           in if Foldable.null offer || ceiling_ == Just 0
                then pure (Nothing, [])
                else asking $ \who -> case admits of
                  Nothing -> upTo who ceiling_ offer
                  Just admitted -> pickWithin (upTo who (Just 1)) admitted ceiling_ candidates

-- CR 702.103b: the bestowed designation the projection mints its modifications
-- from (Projection.bestowGathered). Parun.Engine.Cast.proposedUnder and
-- Parun.Engine.Cost.withOptionalAdditions stamp a board they only read.
--
-- The rule stamps one step earlier, as the spell is put onto the stack (CR
-- 601.2a). Nothing can observe the difference: every rule that asks whether the
-- spell is an Aura asks after CR 601.2b, and a rewound proposal takes the stamp
-- back with the spell.
stampBestowed :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampBestowed sid gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.bestowed = True}) sid (GameState.objects gs)
    }

-- | Who controlled the permanent when it phased out (CR 702.26a), whichever
-- schedule the row is on.
storedPlayer :: PhasedOut.PhasedOut -> PlayerId.PlayerId
storedPlayer row = case row of
  PhasedOut.Directly pid -> pid
  PhasedOut.Indirectly pid -> pid
  PhasedOut.Orphaned pid -> pid
  PhasedOut.Until pid _ _ -> pid
