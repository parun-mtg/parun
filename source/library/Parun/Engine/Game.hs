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
import qualified Data.Word as Word
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.LoopTally as LoopTally
import qualified Parun.Engine.Loyalty as Loyalty
import qualified Parun.Engine.Modal as Modal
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
import qualified Parun.Types.KnownPrintings as KnownPrintings
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeChange as LifeChange
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LoopTally as LoopTally.Type
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.MeldSource as MeldSource
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeInstance as ModeInstance
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.Noted as Noted
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PastTurn as PastTurn
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhasedOut as PhasedOut
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Program as Program
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerated as Regenerated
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
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnedFaceUp as TurnedFaceUp
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Undoing as Undoing
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Types.ZonePosition as ZonePosition

-- Ask a player a question and wait for the answer. The ONE way the engine
-- suspends: every prompt in the codebase goes through here, including the ones
-- that come by way of 'choose' below.
--
-- What it adds over lifting Program.prompt directly is the game the question
-- came from (#153). StateT sits outside the Program, so the interpreter cannot
-- see the state at a suspension; reading it here, on the inside, is what lets
-- Asked carry it. `enclosing` starts empty and Engine.playSubgame pushes onto it
-- from the frame above (CR 730.1a) -- this function cannot know it is inside a
-- subgame, and does not have to.
--
-- Here in the lowest engine layer because every prompting module imports it,
-- down to Parun.Engine.Replacement, which must never import Parun.Engine.Event.Core.
ask :: Prompt.Prompt r -> Game.Game r
ask p = do
  gs <- State.get
  Trans.lift (Program.prompt (Asked.MkAsked {Asked.enclosing = [], Asked.game = gs, Asked.prompt = p}))

-- CR 106.4: this player's mana pool. Absent from the map means an empty pool,
-- which is why every reader goes through here rather than through the Map. Here
-- rather than in Parun.Engine.Mana because Parun.Engine.ManaCount reads a pool
-- too and sits far below Mana; the convention needs one home both halves can
-- see.
poolOf :: PlayerId.PlayerId -> GameState.GameState -> Mana.Mana
poolOf pid gs = Map.findWithDefault (Mana.MkMana []) pid (GameState.manaPool gs)

-- CR 107.14: how many energy counters this player has, which is CR 118.3's
-- ceiling on what they can pay. Player.counters' absent-means-zero convention,
-- and a player who is not in the game has none.
--
-- SHARED rather than inlined at its readers: Parun.Engine.Cost's PayEnergy gate
-- and repeat ceiling, Parun.Engine.Mana's joint payability, and Parun.Engine.Resolve's
-- Effect.PayAny bound must agree about what "how much {E} do you have"
-- means. Here rather than in Cost for poolOf's reason: Mana sits below Cost.
energyOf :: PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural
energyOf pid gs =
  maybe 0 (Map.findWithDefault 0 PlayerCounterKind.Energy . Player.counters) (Map.lookup pid (GameState.players gs))

lookupObject :: ObjectId.ObjectId -> GameState.GameState -> Maybe Object.Object
lookupObject oid gs = Map.lookup oid (GameState.objects gs)

-- | CR 607.2a: the cards in exile in `src`'s `pile`, as a reader named `reader`
-- that came with `acquisition` means it (Binding.isLinkedExile), in ascending id
-- and thus arrival order.
-- THE one sweep of GameState.exiledWith's piles. The relation and not a zone
-- sweep, so a card a second copy of the same printing exiled is not in it; and
-- in exile NOW (CR 400.7), since a card that left is a new object the stale
-- link no longer names.
--
-- CR 607.2n's pile is the exception, read off GameState.exiledBeforeGame for
-- the player `you`, the reading ability's controller, whatever `src` is: the
-- cards that player exiled (and so owns, CR 108.3) with cards of the name.
-- data/scenarios/arcane-savant-copies-a-card-its-controller-exiled-before-the-game.json
-- proves it.
linkedPile :: Maybe PlayerId.PlayerId -> Maybe AbilityName.AbilityName -> Acquisition.Acquisition -> ExiledPile.ExiledPile -> ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
linkedPile you reader acquisition pile src gs =
  let linked o = case pile of
        ExiledPile.WithCardsNamed name -> Maybe.isJust you && Map.lookup o (GameState.exiledBeforeGame gs) == Just name && fmap Object.owner (lookupObject o gs) == you
        _ -> maybe False (Binding.isLinkedExile reader acquisition pile src) (Map.lookup o (GameState.exiledWith gs) >>= linkSeenBy src gs)
   in filter linked (Set.toAscList (GameState.exile gs))

-- | CR 607.2a: the cards `src`'s `pile`, read as linkedPile reads it, has ever
-- held, those that have left exile included, whose rows
-- Parun.Engine.LinkReaders.countsOwnExiles keeps. A card exiled twice is two
-- (CR 400.7).
everExiled :: Maybe AbilityName.AbilityName -> Acquisition.Acquisition -> ExiledPile.ExiledPile -> ObjectId.ObjectId -> GameState.GameState -> Set.Set ObjectId.ObjectId
everExiled reader acquisition pile src gs =
  Map.keysSet (Map.filter (maybe False (Binding.isLinkedExile reader acquisition pile src) . linkSeenBy src gs) (GameState.exiledWith gs))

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
   in gs {GameState.exiledWith = fmap share (GameState.exiledWith gs)}

-- | CR 607.2d: `card` becomes the one chosen card among `pile`, cards in
-- exile linked to one source, whose earlier choice ends; Nothing leaves none
-- chosen.
markChosenExile :: Set.Set ObjectId.ObjectId -> Maybe ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
markChosenExile pile card gs =
  let mark o link = if Set.member o pile then link {ExileLink.chosen = Just o == card} else link
   in gs {GameState.exiledWith = Map.mapWithKey mark (GameState.exiledWith gs)}

-- | CR 607.2a / 613.7d: the LAST of these cards to have been exiled, the one
-- with the latest timestamp -- Duplicant's "the last creature card exiled with
-- it", Ice Cauldron's "the last card exiled with this artifact". CR 713.8b and
-- 731.3b let the exiler order two cards exiled at once, and
-- Parun.Engine.Event.Core.changeZoneAttaching asks for that order and stamps the
-- cards by it, so the latest stamp is "last" there too. Nothing for none.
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

-- CR 601.2a: is this object the card whose cast is being PROPOSED right now? The
-- card is put onto the stack before CR 601.2f determines the total cost and CR
-- 601.2h pays it, so no pool a payability gate reads may count it -- neither the
-- hand a mana source's own cost would spend nor the graveyard the spell's own
-- cost would exile.
--
-- Read off the STAMP rather than taken as an argument, which is what lets one
-- reading serve both: Parun.Engine.Cast.asProposed writes castFrom one step ahead
-- of the move and every offer gate measures the board it returns, so an object
-- whose stamp names the zone it is STILL IN is exactly one CR 601.2a has yet to
-- move -- whether the cost being measured is the spell's own or some mana
-- source's. Nothing else in a game satisfies it: after the move the stack
-- incarnation's zone is Stack and its stamp is the zone it left, and CR 400.7
-- mints every other arrival a fresh incarnation with the field cleared.
--
-- An ACTIVATION stamps nothing, which is what keeps CR 602.2a's source in the
-- pool its own cost draws on: an ability activated from a graveyard leaves its
-- source there, a legal candidate for its own cost, and no reading of this can
-- reach it.
--
-- Parun.CostSpec's "CR 601.2a the cast is not offered: the Arbiter is not fuel for
-- the Bloom" and Parun.CastSpec's "CR 601.2a with two other cards the cast is not
-- offered" are the two that prove it. withoutBeingCast below is the same
-- reading lifted onto the whole board, for a condition rather than a pool.
beingCast :: GameState.GameState -> ObjectId.ObjectId -> Bool
beingCast gs candidate = case lookupObject candidate gs of
  Nothing -> False
  Just object -> Object.castFrom object == Just (CastOrigin.FromZone (Object.zone object))

-- CR 121.8: a card drawn while a spell is being cast or an ability activated,
-- still in the hand it was drawn into, and so kept face down there with no
-- characteristics. Asked of the zone too, so a card that leaves the hand
-- leaves the mark behind with its old id (CR 400.7).
--
-- Parun.Engine.Visibility.sees answers CR 708.5's who-may-look. A prompt names
-- the card by id alone, and its owner's view shows it only as sees allows
-- (Parun.Engine.Driver.seated).
keptFaceDown :: ObjectId.ObjectId -> GameState.GameState -> Bool
keptFaceDown oid gs =
  maybe False (Map.member oid) (Scratch.keptFaceDown (GameState.scratch gs))
    && fmap Object.zone (lookupObject oid gs) == Just Zone.Hand

-- CR 601.2a's move, as far as a board condition can see it: the state a cast
-- gate was handed, with every object `beingCast` taken out of the zone it is
-- leaving. The same state unchanged wherever nothing is stamped -- CR 605.3a's
-- priority window, every activation (CR 602.2a moves no card) and the payment
-- itself, which runs after the move.
--
-- NOT put on TurnRegisters.stack: no mana ability prints a rider reading the stack
-- beyond CR 307.5's, which ActivationRestriction.needsEmptyStack owns.
withoutBeingCast :: GameState.GameState -> GameState.GameState
withoutBeingCast gs =
  Map.foldrWithKey
    (\oid object acc -> if Object.castFrom object == Just (CastOrigin.FromZone (Object.zone object)) then removeFromZones oid acc else acc)
    gs
    (GameState.objects gs)

-- CR 601.2a / 601.2f: a card whose cast is being proposed (beingCast) is
-- still in its old zone on a gate's board, but its total is determined with it
-- on the stack under its caster (CR 112.2), so its abilities are projected
-- there: an effect confined to the old zone no longer reaches it.
-- Parun.CostSpec's "CR 601.2f undaunted the graveyard card lost applies to the
-- spell" (Yixlid Jailer) proves it. Parun.Engine.Mana.admitsUnder reads a cast's
-- restricted mana off it, Parun.Engine.Cost.spellAdjustments what changes the
-- total, and Parun.Engine.Cast.castSources the mana that would pay it. Every
-- other board, the payment's among them, is returned unchanged.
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
-- cast, which is still where it lies; the board unchanged where it already
-- answers to them. The scenarios a-stolen-crashing-tide-has-* prove it.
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
-- there are moves no id another seat sees. The state is unchanged.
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

-- CR 613.7k: each sticker on the object takes a new timestamp immediately
-- after the object's own, keeping their relative order. Called right after the
-- object is stamped, so nothing is minted in between.
restampStickers :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
restampStickers oid gs = case lookupObject oid gs of
  Nothing -> gs
  Just obj ->
    let (restamped, stamped) = restampPlacements (Object.stickers obj) gs
     in stamped {GameState.objects = Map.adjust (\o -> o {Object.stickers = restamped}) oid (GameState.objects stamped)}

-- | CR 613.7k: each placement takes a new timestamp, in their order.
restampPlacements :: Seq.Seq StickerPlacement.StickerPlacement -> GameState.GameState -> (Seq.Seq StickerPlacement.StickerPlacement, GameState.GameState)
restampPlacements placements gs =
  let step (acc, g) placement =
        let (ts, g') = freshTimestamp g
         in (acc |> placement {StickerPlacement.timestamp = ts}, g')
   in Foldable.foldl' step (Seq.empty, gs) placements

-- | CR 123.2: the sheet a sticker is printed on, among its owner's brought
-- sheets.
stickerSheetOf :: StickerRef.StickerRef -> GameState.GameState -> Maybe StickerSheet.StickerSheet
stickerSheetOf ref gs = do
  player <- Map.lookup (StickerRef.owner ref) (GameState.players gs)
  slot <- Natural.toInt (StickerRef.sheet ref)
  Seq.lookup slot (Player.stickerSheets player)

-- | CR 123.1: what each of these stickers says, oldest first, skipping any its
-- sheet does not print.
stickerContents :: Seq.Seq StickerPlacement.StickerPlacement -> GameState.GameState -> Seq.Seq StickerContent.StickerContent
stickerContents placements gs = Seq.fromList (Maybe.mapMaybe (\p -> stickerContent (StickerPlacement.sticker p) gs) (Foldable.toList placements))

-- | CR 123.1: what the stickers on this object say now, oldest first; none
-- for an id naming no object.
stickersOn :: ObjectId.ObjectId -> GameState.GameState -> Seq.Seq StickerContent.StickerContent
stickersOn oid gs = foldMap (\o -> stickerContents (Object.stickers o) gs) (lookupObject oid gs)

-- | CR 123.2 / 123.6-123.9: what a sticker says, read off its sheet.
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

-- CR 111.2 / 707.2: the token a lot mints, owned by the player creating it, on
-- the battlefield, with the copied permanent's copiable values where the lot is
-- a copy -- stamped into the layer-1 snapshot the projection starts from, the
-- same binding the CR 614.1c entry rewrite writes, and the same read
-- (Projection.copiableCharacteristics) on the way out. Stamped at the mint
-- rather than after the entry loop because CR 614.12 asks for the
-- characteristics the permanent would have on the battlefield, and for this
-- token those are the copy's from the instant it exists. The creation's own
-- status (CR 110.5b) is the caller's, Parun.Engine.Event.Create.createTokens. A
-- double-faced copy shows the face its original showed, and its other face is
-- stamped beside it (CR 707.8a), which `turnedObject` swaps in when it turns.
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
-- way to obtain a PrintingId, which is what makes a dangling one
-- unconstructible.
--
-- IDEMPOTENT: a printing already in the table answers with the id it already
-- has, so a caller may intern wherever it is convenient rather than exactly
-- once. It also bounds the table by DISTINCT printings rather than by minting
-- events, which is most of what #1594 is about.
--
-- Not load-bearing for any reader today -- Parun.Engine.Setup.createDeck interns
-- once and gives the same id to the object and to the designation, so
-- Parun.Engine.Commander.isCommander holds without it. It is here so that a
-- later minting site cannot quietly break that.
--
-- The cost is a deep Ord Card per intern, through Bookkeeping.printingIds. It is
-- paid once per distinct printing per game -- at setup, and per token-creation
-- or emblem event -- and never on a read.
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

-- The PRINTING behind an object, which is `cardOf` one unwrap earlier.
--
-- It exists because the difference is an allocation on the layer fold's hot
-- path: this hands back the Maybe the table lookup already built, where cardOf
-- fmaps Printing.card into a SECOND one. A caller that goes straight on to read
-- a field of the card wants this and pays for the unwrap in nothing.
-- Enumerated rather than delegated to printingIdOfSource below, and the duplication
-- is deliberate: routing this through it measured 130376 -> 167528 bytes per
-- permanent on Parun.PerformanceSpec's Sorcerer board, which is the whole
-- optimisation. No wildcard arm, so -Werror still reports both sites when a
-- card-shaped Source constructor is added -- the silent-absorption hazard is the
-- `_`, not the second enumeration.
printingOfObject :: ObjectId.ObjectId -> GameState.GameState -> Maybe Printing.Printing
printingOfObject oid gs = case fmap Object.source (lookupObject oid gs) of
  Nothing -> Nothing
  Just (Source.OfCard pid) -> printingOf pid gs
  -- CR 713.5c: the combined back face, which is the printing every
  -- characteristic read of a melded permanent resolves through.
  Just (Source.OfMeld meld) -> printingOf (MeldSource.result meld) gs
  -- CR 731.2a: "a merged permanent has only the characteristics of its topmost
  -- component", so the head of the component list is the printing every
  -- characteristic read of a merged permanent resolves through.
  Just (Source.OfMerge components) -> printingOf (printingOfComponent (ShownComponent.component (NonEmpty.head components))) gs
  Just (Source.OfToken pid) -> printingOf pid gs
  Just (Source.OfAbility _) -> Nothing
  Just (Source.OfTrigger _) -> Nothing
  Just (Source.OfEmblem pid) -> printingOf pid gs
  Just (Source.OfSpellCopy pid) -> printingOf pid gs
  -- The printing this copy's whole card comes off: CR 723.3c's interned prepare
  -- spell, or CR 707.12's copied card's own.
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

-- | This player's supplementary deck of this kind, top first.
sideDeckOf :: SideDeck.SideDeck -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
sideDeckOf kind pid gs = foldMap Foldable.toList (Map.lookup pid (sideDecksOf kind gs))

-- | Rewrite every player's supplementary deck of this kind, dropping the kind
-- once nobody holds one.
overSideDecks :: SideDeck.SideDeck -> (Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId) -> Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId)) -> GameState.GameState -> GameState.GameState
overSideDecks kind f gs =
  let rewritten = f (sideDecksOf kind gs)
   in gs {GameState.sideDecks = if Map.null rewritten then Map.delete kind (GameState.sideDecks gs) else Map.insert kind rewritten (GameState.sideDecks gs)}

-- The supplies and caches of a game nothing has happened in yet.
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
      Bookkeeping.fellShort = 0,
      Bookkeeping.loopGroups = Map.empty,
      Bookkeeping.turnOrderReversedByStatic = False
    }

-- The snapshots of a game nothing has happened in yet.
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

-- The resolution scratch of a game nothing is resolving in.
blankScratch :: Scratch.Scratch
blankScratch =
  Scratch.MkScratch
    { Scratch.enteringTogether = Nothing,
      Scratch.arrivals = Nothing,
      Scratch.owedDraws = Nothing,
      Scratch.payingOnResolution = False,
      Scratch.causing = Nothing,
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
      Scratch.enteringPending = Map.empty,
      Scratch.enteringSince = Nothing,
      Scratch.deferredLots = Nothing,
      Scratch.heldUses = Set.empty,
      Scratch.refusedEntries = Nothing,
      Scratch.enteringCounters = Map.empty,
      Scratch.copyExceptionCounters = Map.empty,
      Scratch.keptFaceDown = Nothing,
      Scratch.announcedTops = Nothing,
      Scratch.actionTops = Nothing,
      Scratch.loopPicks = Nothing,
      Scratch.choosingLoops = Set.empty,
      Scratch.loopPool = Nothing,
      Scratch.throwing = Nothing,
      Scratch.rethrowRequested = False,
      Scratch.thrownBeside = Seq.empty,
      Scratch.thrownFor = Nothing,
      Scratch.rerolling = Set.empty,
      Scratch.pendingShuffles = Seq.empty,
      Scratch.openSearches = Seq.empty,
      Scratch.activating = [],
      Scratch.casting = [],
      Scratch.mustCast = Set.empty,
      Scratch.replacementAcquisitions = Map.empty,
      Scratch.substituting = Map.empty,
      Scratch.spentReplacements = Set.empty,
      Scratch.bracketsAroundReplacement = 0
    }

-- The history of a game nothing has happened in yet.
blankHistory :: History.History
blankHistory =
  History.MkHistory
    { History.pastTurns = Seq.empty,
      History.expiredLastTurns = Set.empty,
      History.triggeredThisGame = Seq.empty,
      History.resolvedNames = Map.empty,
      History.endedGames = Map.empty
    }

-- | Rewrite the turn being worked (GameState.turn).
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

-- | Rewrite the bookkeeping (GameState.bookkeeping).
overBookkeeping :: (Bookkeeping.Bookkeeping -> Bookkeeping.Bookkeeping) -> GameState.GameState -> GameState.GameState
overBookkeeping f gs = gs {GameState.bookkeeping = f (GameState.bookkeeping gs)}

-- | Rewrite the snapshots (GameState.snapshots).
overSnapshots :: (Snapshots.Snapshots GameState.GameState -> Snapshots.Snapshots GameState.GameState) -> GameState.GameState -> GameState.GameState
overSnapshots f gs = gs {GameState.snapshots = f (GameState.snapshots gs)}

-- | CR 103.3a: shuffle this player's supplementary deck of this kind. A player
-- with none is not asked: there is nothing to shuffle.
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
-- Every Attraction card has an Astrotorium back and every Contraption card a
-- Contraption back, so the printed type line is the answer; the projection is
-- not, the back being the physical card's.
sideDeckBack :: ObjectId.ObjectId -> GameState.GameState -> Maybe SideDeck.SideDeck
sideDeckBack oid gs = case fmap Object.source (lookupObject oid gs) of
  Just (Source.OfCard pid) -> sideDeckBackOf . Printing.card =<< printingOf pid gs
  _ -> Nothing

-- | `sideDeckBack`, of a card rather than an object.
sideDeckBackOf :: Card.Type.Card -> Maybe SideDeck.SideDeck
sideDeckBackOf card =
  let printed subtype = Foldable.any (Foldable.elem subtype . TypeLine.subtypes . Face.typeLine) (Card.Type.faces card)
   in Maybe.listToMaybe
        (fmap snd (filter (\(subtype, _) -> printed subtype) [(Subtype.Attraction, SideDeck.Attraction), (Subtype.Contraption, SideDeck.Contraption)]))

-- | CR 108.2a: is this a nontraditional card? A card type CR 309.1, 311.1,
-- 312.1, 313.1 and 314.1 see only on one, or a supplementary deck's back
-- (`sideDeckBackOf`: CR 718.1, the Unstable FAQ). A classification of the printing, never a case
-- on which card it is.
isNontraditional :: Card.Type.Card -> Bool
isNontraditional card =
  let nontraditional = Set.fromList [CardType.Dungeon, CardType.Plane, CardType.Phenomenon, CardType.Vanguard, CardType.Scheme]
   in Maybe.isJust (sideDeckBackOf card) || not (Foldable.all (Set.disjoint nontraditional . TypeLine.types . Face.typeLine) (Card.Type.faces card))

-- Reject-not-repair, as payment already does: only a genuine permutation of the
-- offered indices is honoured. Anything else -- a short answer, a duplicate, an
-- out-of-range index -- leaves the canonical order standing rather than dropping
-- or duplicating an entry.
--
-- Beside 'choose' because the ordering prompts answered with INDICES want it from
-- modules that cannot see each other: CR 603.3b's trigger order
-- (Parun.Engine.Engine), CR 401.4's library arrangement and CR 701.44d's per-seat
-- "for each" groups (Parun.Engine.Resolve), CR 601.2h's cost components and the
-- combat tolls beside them (Parun.Engine.Cost), and the arrangement of a melded
-- permanent's component cards and CR 401.4 / 404.3's arrivals
-- (Parun.Engine.Event.Core). Not every ordering prompt: Prompt.Shuffle -- the
-- sibling branch of the CR 401.4 site named above -- answers with object ids and goes through
-- honourShuffle instead.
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
-- that they were asked (Bookkeeping.sinceQuestion). CR 104.4b's second sentence --
-- "loops that contain an optional action don't result in a draw" -- is why this
-- is a funnel rather than a note at each prompt site: being asked this is the
-- engine's whole definition of an optional action, and a new prompt site that
-- forgot to say so would make a loop containing it look mandatory.
--
-- Some prompts deliberately do not come through here, and are asked with a bare
-- 'ask' instead:
--
--   * Prompt.Concede, because CR 104.3a lets a player concede at any time, in a
--     loop or out of one. If conceding counted, no loop would ever be mandatory
--     and Parun.Engine.Departure.checkMandatoryLoop could never fire.
--   * Prompt.ChooseAction when Pass is the only legal action -- passing is not a
--     decision. Engine.priorityLoop makes that call, being the only caller that
--     knows the menu.
--   * Prompt.Shuffle, Prompt.RandomFirstPlayer, Prompt.RandomObject,
--     Prompt.RandomStickerSheet, Prompt.RandomPlayer, Prompt.RandomTarget,
--     Prompt.RandomClause, Prompt.RandomCard, Prompt.RandomNumber, Prompt.RollDie and
--     Prompt.FlipCoin, which ask for RANDOMNESS rather than for a choice (CR
--     701.24, CR 730.2, CR 103.2d, CR 706.1a, CR 705.1, and CR 701.9b's
--     acknowledgment that "at random" is not "the player chooses"). A loop that reshuffles a
--     library every cycle is still a loop of mandatory actions. Prompt.CallCoin is NOT among them: CR 705.2's call is a
--     choice, so it comes through here.
--
-- Every other prompt site already elides its prompt when the answer is forced,
-- so only the branch that genuinely asks reaches this.
--
-- Three prompts come through here and yet offer no optional action, since the
-- rules require the order they ask for (CR 603.3b, 613.7m, 401.4): they restart
-- only Bookkeeping.sinceQuestion, so a loop asking nothing else is still a draw,
-- at a higher limit.
-- docs/decisions/when-a-game-running-by-itself-is-a-mandatory-loop.md.
--
-- Written once the question is ANSWERED, so asking changes nothing: a replay
-- stopped at any prompt of one decision holds the same state (Parun.RecordSpec's
-- "a game cut short replays to where it stopped").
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
-- be applied in (CR 616.1), run and discarded; nothing where it asks a player
-- anything else.
everyOrder :: Game.Game a -> GameState.GameState -> [(a, GameState.GameState)]
everyOrder act =
  let ordered :: Program.Program (Asked.Asked GameState.GameState) b -> [b]
      ordered program = case program of
        Program.Return outcome -> [outcome]
        Program.Then asked continue -> case Asked.prompt asked of
          Prompt.ChooseReplacement _ _ entries -> Foldable.concatMap (ordered . continue . fst) (zip [0 ..] entries)
          _ -> []
   in ordered . State.runStateT act

-- | @chooser@ picks one of @candidates@ through the prompt @question@ builds,
-- THE ask-and-check of every choice of one player or object from a list the
-- caller fixed. Nothing at no candidate (CR 101.3); elided at one, the options
-- being indistinguishable. The answer is FILTERED rather than trusted, falling
-- back to the first candidate, since every caller's choice is mandatory. The
-- candidates are the caller's, CR 801.5a's range cut included.
chooseAmong :: (Eq a) => (Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty a -> Prompt.Prompt a) -> PlayerId.PlayerId -> [a] -> Game.Game (Maybe a)
chooseAmong question chooser candidates = do
  gs <- State.get
  among choose (question (Decide.deciderFor chooser gs) chooser) candidates

-- | chooseAmong's optional twin, for a choice the player may decline: Nothing at no
-- candidate, and ASKED at one, since declining makes even one a real choice. The
-- answer is FILTERED rather than trusted, an answer outside the offer declining.
mayChooseAmong :: (Eq a) => (Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty a -> Prompt.Prompt (Maybe a)) -> PlayerId.PlayerId -> [a] -> Game.Game (Maybe a)
mayChooseAmong question chooser candidates = case NonEmpty.nonEmpty candidates of
  Nothing -> pure Nothing
  Just offered -> do
    gs <- State.get
    answer <- choose (question (Decide.deciderFor chooser gs) chooser offered)
    pure (Foldable.find (\candidate -> Just candidate == answer) candidates)

-- | One of @candidates@ drawn at random through the prompt @question@ builds:
-- chooseAmong's shape for RANDOMNESS, so through `ask` and not `choose` (CR
-- 701.9b's "at random" is not "the player chooses"). Nothing at no candidate,
-- elided at one, the answer FILTERED rather than trusted.
drawAmong :: (Eq a) => (NonEmpty.NonEmpty a -> Prompt.Prompt a) -> [a] -> Game.Game (Maybe a)
drawAmong = among ask

-- | Up to @count@ of @candidates@, drawn one at a time through drawAmong and
-- each dropped before the next draw, so no candidate is drawn twice. Stops
-- early when the candidates run out (CR 609.3).
drawDistinct :: (Eq a) => (NonEmpty.NonEmpty a -> Prompt.Prompt a) -> Natural.Type.Natural -> [a] -> Game.Game [a]
drawDistinct question count candidates
  | count <= 0 = pure []
  | otherwise =
      drawAmong question candidates
        >>= maybe (pure []) (\drawn -> (drawn :) <$> drawDistinct question (count - 1) (filter (/= drawn) candidates))

-- chooseAmong and drawAmong's shared none / one / ask / check, @put@ being how
-- the question is put.
among :: (Eq a) => (Prompt.Prompt a -> Game.Game a) -> (NonEmpty.NonEmpty a -> Prompt.Prompt a) -> [a] -> Game.Game (Maybe a)
among put question candidates = case candidates of
  [] -> pure Nothing
  [sole] -> pure (Just sole)
  first : second : rest -> do
    let offered = first :| (second : rest)
    answer <- put (question offered)
    pure (Just (if Foldable.elem answer offered then answer else first))

-- CR 801.16: record that an object this player controls took part in what the
-- game is doing now (GameState.loopInvolvement). Called where a triggered
-- ability is put on the stack (Parun.Engine.Engine.placeOne) and where a
-- repeated process ends a run (Parun.Engine.Departure.checkAfterRun), one of
-- which every cycle of a mandatory loop does. The first names the ability's
-- controller and, under limited range, the controllers of the continuous
-- effects it would not have triggered without
-- (Parun.Engine.Event.Trigger.loopShapers). Under limited range every recorded
-- event names the controllers of the objects it acts on too
-- (Parun.Engine.Event.Record.involveActedOn), and every replacement effect
-- applied names its controller (Parun.Engine.Event.Core.stepChosen).
involve :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
involve pid gs = gs {GameState.loopInvolvement = Map.insert pid (Bookkeeping.nextTimestamp (GameState.bookkeeping gs)) (GameState.loopInvolvement gs)}

-- CR 108.1: a name a player just chose (CR 201.4), looked up in the Oracle card
-- reference and the card it names remembered in Bookkeeping.lookedUp, then handed
-- back. Every Prompt.ChooseCardName answer goes through here but one from
-- Parun.Engine.Resolve.Common.chooseNameAmong's list: a face of a card the game
-- already holds, or one CR 707.13 looks up itself.
--
-- Asked, not chosen: nobody decides what the reference says, so CR 104.4b's
-- tallies do not restart. Filtered, not trusted: a card with no face of that
-- name is not the card the name belongs to, and is dropped. A regression fence
-- rather than a proved behaviour: any card the reference answers with is a
-- legitimate member of referenceFaces' domain, so no board tells the guard's
-- absence apart.
lookUpChosenName :: CardName.CardName -> Game.Game CardName.CardName
lookUpChosenName name = name <$ lookUpCard name

-- CR 108.1: `lookUpChosenName`'s lookup, answering the printing the reference
-- gave, which CR 707.13's copy is made from. Nothing where it gave none.
lookUpCard :: CardName.CardName -> Game.Game (Maybe PrintingId.PrintingId)
lookUpCard name = do
  found <- ask (Prompt.LookUpCard name)
  case found of
    Just card
      | Maybe.isJust (Card.faceNamed name card) -> do
          gs <- State.get
          let (pid, gs1) = intern (Printing.ofCard card) gs
          State.put gs1 {GameState.bookkeeping = (GameState.bookkeeping gs1) {Bookkeeping.lookedUp = Set.insert pid (Bookkeeping.lookedUp (GameState.bookkeeping gs1))}}
          pure (Just pid)
    _ -> pure Nothing

-- CR 400.2: a property of the ZONE and never of the card -- a hand every one of
-- whose cards is currently revealed is still a hidden zone.
--
-- Exhaustive rather than a membership test against a two-element list, so a new
-- Zone constructor cannot join the public side by default. It lives in this
-- lowest layer because Parun.Engine.Activate (CR 602.2a's reveal) imports
-- Parun.Engine.Event.Core (CR 400.7e's proviso), so the only home both callers can
-- reach is one below them.
isHiddenZone :: Zone.Zone -> Bool
isHiddenZone zone = case zone of
  Zone.Library -> True
  Zone.Hand -> True
  Zone.Graveyard -> False
  Zone.Battlefield -> False
  Zone.Stack -> False
  Zone.Exile -> False
  -- CR 400.2 names the command zone among the public ones.
  Zone.Command -> False
  -- CR 400.2: "graveyard, battlefield, stack, exile, ante, and command are
  -- public zones".
  Zone.Ante -> False

-- CR 400.7: whether a logged move left the zone it names as its origin. A move
-- between two zones did. One whose two ends are the same zone did only between
-- two players' piles (CR 400.1: each has their own library, hand and graveyard;
-- Parun.Engine.Event.Entry.alreadyIn logs nothing within one pile). CR 400.8 and CR
-- 400.10's object "doesn't change zones" though it is a new one, and a token
-- created onto the battlefield (CR 701.7a, Parun.Engine.Event.Record.recordMintedArrival)
-- left nothing.
leftOrigin :: ZoneChange.ZoneChange -> Bool
leftOrigin zc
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

-- The objects in a zone that `owner` owns, or every owner's for Nothing: that
-- player's pile of a per-player zone (CR 400.1) or every pile, and every
-- stack's for the stack.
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

-- `ownedMembers` of one owner.
zoneMembers :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
zoneMembers zone pid = ownedMembers zone (Just pid)

-- The objects among every permanent and, beside them, a
-- Parun.Types.PermanentPartner: exile's cards for Rift Elemental's suspended
-- card. A player is no object, so Players adds none.
permanentsAnd :: Maybe PermanentPartner.PermanentPartner -> GameState.GameState -> [ObjectId.ObjectId]
permanentsAnd partner gs =
  ownedMembers Zone.Battlefield Nothing gs <> case partner of
    Nothing -> []
    Just PermanentPartner.ExiledCards -> ownedMembers Zone.Exile Nothing gs
    Just PermanentPartner.Players -> []

-- CR 602.2's off-battlefield candidates: this player's own cards in a hand, a
-- graveyard, the command zone or exile, whose owner activates them (CR 108.4a).
-- Parun.Engine.Activatable.activationSourcesGiven and
-- Parun.Engine.Mana.manaSourcesGiven both sweep it.
activationZoneMembers :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
activationZoneMembers pid gs = foldMap (\zone -> zoneMembers zone pid gs) [Zone.Hand, Zone.Graveyard, Zone.Command, Zone.Exile]

-- CR 404.1: the top card of a player's graveyard, its NEWEST arrival and so its
-- LAST member (insertIntoZone appends one). Parun.Types.ObjectRef.TopOfGraveyard
-- and Parun.Types.Scope.InPosition both read topDown, so the card a Condition tests
-- is the card the effect then moves.
topOfGraveyard :: PlayerId.PlayerId -> GameState.GameState -> Maybe ObjectId.ObjectId
topOfGraveyard = topOf Zone.Graveyard

-- CR 401.2 / 404.1: a player's library or graveyard from the top down: a library's
-- top is its FIRST member, a graveyard's its LAST (topOfGraveyard). Empty for every
-- other zone: no rule orders a hand or a shared zone's cards by player. A token
-- is no card in either (CR 108.2b), which
-- vampire-nocturnus-keeps-its-bonus-while-a-token-lies-over-a-black-top-card
-- proves of a library.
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

-- CR 401.2 / 404.1: the top card of a player's library or graveyard.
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
-- while a special action is taken (Scratch.actionTops), when it isn't
-- revealed and can't be looked at until that ends.
shownTop :: PlayerId.PlayerId -> GameState.GameState -> Maybe ObjectId.ObjectId
shownTop pid gs = case topOf Zone.Library pid gs of
  Just top | Foldable.any (Foldable.any (\tops -> Map.lookup pid tops /= Just top)) [Scratch.announcedTops (GameState.scratch gs), Scratch.actionTops (GameState.scratch gs)] -> Nothing
  top -> top

-- CR 404.3: set a player's standing graveyard-order setting
-- (Parun.Types.GraveyardOrder). The player's to change, not the rules': a client
-- writes it at setup or between engine calls on that player's word. No game
-- action changes it, and the engine never calls it.
setGraveyardOrder :: PlayerId.PlayerId -> GraveyardOrder.GraveyardOrder -> GameState.GameState -> GameState.GameState
setGraveyardOrder pid order gs =
  gs {GameState.players = Map.adjust (\p -> p {Player.graveyardOrder = order}) pid (GameState.players gs)}

-- CR 506.4: remove a permanent from combat. The one performer, shared by CR
-- 701.19a regeneration (Parun.Engine.Replacement), an effect that specifically
-- removes it (Parun.Engine.Resolve), and the two derived clauses -- a controller
-- change, and an attacking or blocking creature that stops being a creature
-- (both Parun.Engine.Combat.removeChanged). It lives in this lowest layer because
-- Replacement needs it and must never import Parun.Engine.Event.Core.
--
-- `joinedUnder` loses its entry too: that map is CR 506.4's comparand for the
-- creatures currently in combat, so an object that has left must not stay in it.
--
-- The blockers map is edited two different ways on purpose, and the difference
-- is CR 509.1h's last sentence -- a creature remains blocked even once
-- everything blocking it has left combat:
--
--   * As an ATTACKER (the key), Map.delete drops the whole entry.
--   * As a BLOCKER (a member of some attacker's set), Set.delete removes only
--     the membership. `fmap` KEEPS the key, which is load-bearing: a surviving
--     key with an empty set is how "blocked, but nothing is currently blocking
--     it" is spelled, which Combat.isBlocked reads and CR 510.1c applies to.
--     Filtering the emptied entries away would turn the attacker unblocked and
--     let its damage through to the defending player.
--
-- Dropping an attacker's key must not end its blockers' blocking, which is CR
-- 509.1g: one left blocking no attacker still in combat moves to
-- Combat.blockingNothing. The combat-effect scenario
-- cr-509-1g-a-blocker-stays-blocking-once-its-attacker-is-removed is the proof.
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
            -- CR 506.4c is about a creature that is STILL attacking, so a
            -- creature that has itself left combat has no place in that record
            -- either -- the same reason joinedUnder loses its entry above.
            --
            -- CLEANLINESS rather than a proven behavior: mutating this line away
            -- leaves the whole suite green, since every reader of that set looks
            -- the attacker up in Combat.attackers first and this call has just
            -- deleted that entry. An object id is never reused, so a stale
            -- member can never be read again either.
            Combat.attackingNothing = Set.delete oid (Combat.attackingNothing c),
            -- CR 802.2a's seat belongs to an attack, so a creature that has left
            -- combat has no place in that record either. Cleanliness rather than
            -- a proven behavior, for the reason above: its one reader looks the
            -- attacker up in Combat.attackers first.
            Combat.attackedUnder = Map.delete oid (Combat.attackedUnder c),
            -- CR 506.4's battle comparand belongs to an attack for the same
            -- reason, and is cleanliness on the same terms: its one reader
            -- (Parun.Engine.Combat.noteAttackingNothing) folds over
            -- Combat.attackers, which this call has just emptied of the entry.
            Combat.attackedControlledBy = Map.delete oid (Combat.attackedControlledBy c),
            -- Its protector twin, on the same terms.
            Combat.attackedProtectedBy = Map.delete oid (Combat.attackedProtectedBy c)
          }
   in gs
        { GameState.turn =
            (GameState.turn gs)
              { TurnRegisters.combat = c1
              }
        }

-- CR 506.4's first clause for an object that CEASES: a permanent that leaves
-- the battlefield, whose id Parun.Engine.Event.Core.changeZoneAttaching deletes from
-- GameState.objects in the same write. "A permanent is removed from combat if it
-- leaves the battlefield", so that CR 704.5x's "currently attacking"
-- (Parun.Engine.Battle.isBeingAttacked) stops seeing an attacker, and CR
-- 509.3e's count of the creatures an attacker is blocked by stops seeing a
-- blocker: Flash Foliage's Saproling joining an attacker whose one blocker was
-- exiled crosses it from none to one
-- (data/scenarios/card-trigger/cr-509-3e-godsend-exiles-a-saproling-put-onto-the-battlefield-blocking-its-host.json).
--
-- NOT removeFromCombat above, and the difference is CR 509.1g. That function
-- deletes the attacker's KEY from the blockers map, which is how a creature
-- STILL on the battlefield stops being blocked; but the key is also the record
-- of what each blocker is blocking, and a blocking creature "remains a blocking
-- creature until it's removed from combat", which its attacker's departure is
-- not. A ceasing attacker can be asked neither question -- nothing can look its
-- id up -- so the key is left alone. A ceasing blocker loses only its
-- membership, and the key stays: CR 509.1h keeps the attacker blocked. What it
-- was blocking survives as CR 608.2h's LastKnown.blocking, sampled before this
-- runs, which Filter.Context's sourceBlocked reads for a departed source.
--
-- Its Combat.blockingNothing entry goes for the record's sake alone: every
-- reader (isBlocking, blockingOf, Parun.Engine.Combat.combatants) asks of a
-- creature on the battlefield, or projects it, so no board observes the prune.
--
-- The companion records keyed by the attacker (joinedUnder, attackedUnder,
-- attackedControlledBy, attackedProtectedBy, attackingNothing) are left alone on removeFromCombat's
-- own terms: every reader of them looks the attacker up in Combat.attackers
-- first, and an object id is never reused. CR 508.8's history (Combat.attacked)
-- is a different question and survives -- the declaration happened, as does
-- CR 509.1h's (Combat.blockedBy).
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

-- CR 508.1k: is this creature attacking? A key lookup in Combat.attackers, which
-- the declaration keys by ATTACKER -- the line isBlocking below is careful not to
-- be.
--
-- The ONE lookup, for isBlocking's reason: Parun.Engine.Projection's live
-- Filter.attacking and the CR 608.2h record Parun.Types.LastKnown.attacking keeps
-- must not answer it differently.
isAttacking :: ObjectId.ObjectId -> GameState.GameState -> Bool
isAttacking oid gs = Map.member oid (Combat.attackers (TurnRegisters.combat (GameState.turn gs)))

-- CR 506.5 / 506.6: the AloneAmong groups among which this creature is attacking
-- alone; empty for a creature that is not attacking. The one reading behind the
-- live Filter.attackingAlone and CR 608.2h's LastKnown.attackingAlone.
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
-- has left attacking nothing, whose Combat.attackers entry stands but which "is
-- not attacking any player, planeswalker, or battle" -- Combat.attackingNothing
-- is the record of that.
attackTargetOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe AttackTarget.AttackTarget
attackTargetOf oid gs =
  let c = TurnRegisters.combat (GameState.turn gs)
   in if Set.member oid (Combat.attackingNothing c) then Nothing else Map.lookup oid (Combat.attackers c)

-- attackTargetOf through CR 608.2h: for an object that has left, what it was
-- attacking as it left (Parun.Types.LastKnown.attacking).
attackTargetWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe AttackTarget.AttackTarget
attackTargetWithLastKnown oid gs = Monad.join (liveOrLastKnown (const (attackTargetOf oid gs)) LastKnown.attackTarget oid gs)

-- | CR 607.5 / 608.2h: the choice `field` holds for the abilities acquired as
-- `acquisition` -- the live object's, else the ones its last known information
-- kept as it left. Nothing for a choice those abilities never made (CR 607.5a).
-- The fallback is proved by the Kindred Boon scenario in data/scenarios/activate
-- and Conundrum Sphinx's CR 608.2h scenario under data/scenarios.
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
-- and only those naming a player: the rest targetedBy reads as no one, so a
-- trigger that targeted no player, Kira, Great Glass-Spinner's grant, does
-- not tell its source apart (Interchangeable's loneTargeted).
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
-- now (acquisitionOf), for a static ability or a restriction read off its
-- source. Nothing for an id naming no object, and for a choice those abilities
-- never made (CR 607.5a).
currentChoice :: Chosen.Chosen a -> ObjectId.ObjectId -> GameState.GameState -> Maybe a
currentChoice field oid gs = Map.lookup (acquisitionOf oid gs) . choicesIn field . Object.chosen =<< lookupObject oid gs

-- | CR 607.2d: "the chosen player" of this object's current abilities
-- (PlayerChoice.ChosenPlayer), its first, Nothing where it chose nobody.
chosenPlayerOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
chosenPlayerOf oid gs = firstChosenPlayer =<< currentChoice Chosen.Players oid gs

-- | CR 607.2d: the first player a record of choices holds as "the chosen
-- player".
firstChosenPlayer :: Map.Map PlayerChoice.PlayerChoice PlayerId.PlayerId -> Maybe PlayerId.PlayerId
firstChosenPlayer = Map.lookup (PlayerChoice.ChosenPlayer ChoiceOrdinal.First)

-- | CR 607.2d: every player a record of choices holds as "the chosen player",
-- one per ordinal (Sower of Discord's two).
chosenPlayersAmong :: Map.Map PlayerChoice.PlayerChoice PlayerId.PlayerId -> Set.Set PlayerId.PlayerId
chosenPlayersAmong choices = Set.fromList (Maybe.mapMaybe (\ordinal -> Map.lookup (PlayerChoice.ChosenPlayer ordinal) choices) [minBound .. maxBound])

-- | CR 607.5: `change` the choice `field` holds for the abilities acquired as
-- `acquisition`, on the live object, else on its last known information (CR
-- 608.2h) -- choiceWithLastKnown's two halves, so a choice written is the one
-- read back.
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
-- them, under the acquisition `to` reads its choices by. A choice `from`
-- never made stays unmade on `to`.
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

-- | `f` applied for every Chosen field in turn.
everyChoice :: (forall a. Chosen.Chosen a -> b -> b) -> b -> b
everyChoice f = f Chosen.Colors . f Chosen.Colorless . f Chosen.Subtype . f Chosen.CardType . f Chosen.Names . f Chosen.Players . f Chosen.Number . f Chosen.NumberBy . f Chosen.Objects

-- | The ObjectChoices field `field` names.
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

-- | choicesIn's field, rewritten.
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

-- CR 509.1g: is this creature blocking? Combat.blockers is keyed by ATTACKER, so
-- the answer is membership in some attacker's set rather than a key lookup, or
-- in Combat.blockingNothing once every attacker it blocked has left combat.
--
-- Built on blockingOf, so Parun.Engine.Projection's live Filter.blocking and the
-- CR 608.2h record Parun.Types.LastKnown.blocking keeps cannot answer it
-- differently -- sourceIsToken's posture one field over.
isBlocking :: ObjectId.ObjectId -> GameState.GameState -> Bool
isBlocking oid = Maybe.isJust . blockingOf oid

-- CR 506.5: is this creature blocking, and no other creature? A creature left
-- blocking nothing (Combat.blockingNothing) still counts, as itself or as the
-- other. The one reading behind the live Filter.blockingAlone and CR 608.2h's
-- LastKnown.blockingAlone.
isBlockingAlone :: ObjectId.ObjectId -> GameState.GameState -> Bool
isBlockingAlone oid gs =
  let c = TurnRegisters.combat (GameState.turn gs)
   in Set.unions (Combat.blockingNothing c : Map.elems (Combat.blockers c)) == Set.singleton oid

-- CR 509.1g: WHICH attackers this creature is blocking, Nothing where it is not
-- blocking. The ONE fold: an empty set is a creature in Combat.blockingNothing,
-- still blocking once every attacker it blocked has left combat.
blockingOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Set.Set ObjectId.ObjectId)
blockingOf oid gs =
  let c = TurnRegisters.combat (GameState.turn gs)
      blocked = Map.keysSet (Map.filter (Set.member oid) (Combat.blockers c))
   in if Set.null blocked && not (Set.member oid (Combat.blockingNothing c)) then Nothing else Just blocked

-- CR 702.22f: each announced band's creatures still attacking.
standingBands :: Combat.Combat -> [Set.Set ObjectId.ObjectId]
standingBands c = fmap (Set.intersection (Map.keysSet (Combat.attackers c))) (Combat.bands c)

-- CR 702.22c / 702.22f: the other creatures in this attacker's band that are
-- still attacking; empty when it is in none. Parun.Engine.Combat's blocks,
-- Filter.View's `bandmates` and LastKnown.bandmates all read it.
bandmatesOf :: ObjectId.ObjectId -> Combat.Combat -> Set.Set ObjectId.ObjectId
bandmatesOf oid c =
  Set.delete oid (Set.unions (filter (Set.member oid) (standingBands c)))

-- CR 303.4b: WHICH object this one is attached to -- what an Aura "enchants".
-- Nothing where it is attached to nothing, and where it is attached to a PLAYER
-- (CR 303.4's other destination), which is why Affected.Attached and
-- Affected.AttachedPlayerControls are two arms. No projection at all, so a
-- caller inside the layer fold may ask it.
hostOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
hostOf oid gs = lookupObject oid gs >>= Object.attachedTo >>= Recipient.objectOf

-- CR 303.4b's other destination: WHICH PLAYER this object is attached to --
-- what an enchant-player Aura "enchants". hostOf's twin, Nothing where the
-- object is attached to nothing or to an object, and likewise no projection.
enchantedPlayerOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
enchantedPlayerOf oid gs = lookupObject oid gs >>= Object.attachedTo >>= Recipient.playerOf

-- CR 607.2f: the choosers whose last word (ObjectChoices.numberBy) is the one at position `n`.
lastChoseWord :: Natural.Type.Natural -> Maybe (Map.Map PlayerId.PlayerId Natural.Type.Natural) -> Set.Set PlayerId.PlayerId
lastChoseWord n = foldMap (Map.keysSet . Map.filter (== n))

-- hostOf through CR 608.2h: for an object that has left, what it was attached
-- to as it left (Parun.Types.LastKnown.host).
hostWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
hostWithLastKnown oid gs = Monad.join (liveOrLastKnown (const (hostOf oid gs)) (Recipient.objectOf <=< LastKnown.host) oid gs)

-- enchantedPlayerOf through CR 608.2h: for an Aura that has left, the player it
-- enchanted as it left (Parun.Types.LastKnown.host), which CR 603.10a's
-- look-back asks of a curse that died beside the creature.
enchantedPlayerWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
enchantedPlayerWithLastKnown oid gs = Monad.join (liveOrLastKnown (const (enchantedPlayerOf oid gs)) (Recipient.playerOf <=< LastKnown.host) oid gs)

-- CR 303.4b / 301.5a with the arrow turned round: the permanents attached to
-- this one. parun keeps the link on the ATTACHED permanent, so there is nothing
-- to look up from this side and the answer is a sweep of the battlefield --
-- which supplies CR 110.1's narrowing for free, an attached permanent being on
-- the battlefield by definition. Parun.Engine.Projection's `attachedViews` is
-- this sweep seen through `peers`.
--
-- Compared through Recipient.objectOf: Object.attachedTo carries the tag the
-- attaching pool produced as well as the id, and a host is the same host
-- whichever tag names it.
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

-- The player whose pile in one per-player zone holds the id: the hinted
-- player's pile first, then every pile.
pileHolderIn :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId) -> Maybe PlayerId.PlayerId
pileHolderIn hint oid piles = case hint of
  Just pid | maybe False (Foldable.elem oid) (Map.lookup pid piles) -> Just pid
  _ -> fmap fst (Foldable.find (Foldable.elem oid . snd) (Map.toList piles))

-- | CR 108.3: a card's identity as it is first minted under `oid`, owned by
-- `pid` -- the player who started the game with it or brought it in.
mintIdentity :: ObjectId.ObjectId -> PlayerId.PlayerId -> CardIdentity.CardIdentity
mintIdentity oid pid = CardIdentity.MkCardIdentity {CardIdentity.serial = Word64.toNatural (ObjectId.unwrap oid), CardIdentity.startingOwner = pid}

-- | A card's object as it first exists under `oid`, owned by `pid`, before
-- anything has happened to it: Object.new with the card's identity minted.
cardObject :: ObjectId.ObjectId -> PlayerId.PlayerId -> PrintingId.PrintingId -> Zone.Zone -> Timestamp.Timestamp -> Object.Object
cardObject oid pid printingId zone ts =
  (Object.new pid (Source.OfCard printingId) zone ts) {Object.identity = Just (mintIdentity oid pid)}

-- CR 108.3 / 407.3: this player now owns the object. A write on the object as
-- it stands and not a zone change, so CR 400.7 mints nothing; CR 400.3 reads
-- the new owner at its next move. Unknown ids are left alone.
--
-- CR 110.2: control does not follow. A permanent or spell whose default
-- controller is the owner fallback (Object.enteredUnder Nothing) has that
-- controller pinned first. Proved by
-- data/scenarios/ante/ante-timmerian-fiends-the-artifact-dies-under-its-old-owners-control.json.
setOwner :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
setOwner oid pid gs =
  let pinned obj
        | Maybe.isNothing (Object.enteredUnder obj) && Foldable.elem (Object.zone obj) [Zone.Battlefield, Zone.Stack] = obj {Object.enteredUnder = Just (Object.owner obj)}
        | otherwise = obj
   in gs {GameState.objects = Map.adjust (\obj -> (pinned obj) {Object.owner = pid}) oid (GameState.objects gs)}

-- Remove an object from the game: out of its zone AND the object table, so
-- nothing can look it up afterwards. No zone change happens, so nothing arrives
-- and CR 400.7 mints no new incarnation; what the object leaves behind (its CR
-- 608.2h record, its combat entries, its side tables) is the caller's. Unknown
-- ids are left alone.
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
-- (EnclosingEvent.departed) put back: their effects existed before the event, so
-- an entry or damage it contains is subject to them. Nothing where there are
-- none. What an entry of the event itself takes (devour) is
-- withEntryDeparted's. The scenarios
-- goblin-welder-sacrificing-orb-of-dreams-returns-an-artifact-tapped and
-- goblin-welder-sacrificing-an-animated-worms-of-the-earth-returns-no-artifact-land
-- prove it.
withDeparted :: GameState.GameState -> Maybe GameState.GameState
withDeparted gs = do
  enclosing <- Snapshots.enclosingEvent (GameState.snapshots gs)
  let departed = EnclosingEvent.departed enclosing
  Monad.guard (not (Set.null departed))
  pure (putBack departed (EnclosingEvent.board enclosing) gs)

-- `gs` with these permanents of an earlier board back on the battlefield.
putBack :: Set.Set ObjectId.ObjectId -> GameState.GameState -> GameState.GameState -> GameState.GameState
putBack departed board gs =
  gs
    { GameState.battlefield = Set.union departed (GameState.battlefield gs),
      GameState.objects = Map.union (GameState.objects gs) (Map.restrictKeys (GameState.objects board) departed)
    }

-- CR 614.4 / 614.17a: withDeparted's board with what the entries of the event
-- under way have themselves taken off the battlefield (a devour, Rescuer
-- Sphinx's return) back as well, for everything entering in that event. Nothing
-- where they took nothing. One turned face down before it was taken stays gone,
-- having had no text to outlast it (CR 708.2a); the scenario
-- cr-614-4-bears-beside-an-elder-devouring-a-face-down-imposing-sovereign-enter-untapped
-- proves it.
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
-- condition reads: Lakeside Shack's ruling (2024-09-20) uses the totals from
-- before a shock land beside it is paid for. An amount reads them live.
-- docs/decisions/whether-an-entry-s-effects-outlast-what-the-same-event-removes.md.
-- Proved by the cr-614-12-lakeside-shack-* and -mounted-dreadknight-* scenarios
-- in data/scenarios/entry-replacement.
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
-- loop runs: withEntryDeparted's or withDeparted's, the live one where nothing
-- departed or nothing is entering. The cr-614-17a-goblin-welder-* scenarios prove it.
entryBoard :: GameState.GameState -> GameState.GameState
entryBoard gs
  | Map.null (Scratch.enteringSubjects (GameState.scratch gs)) = gs
  | otherwise = Maybe.fromMaybe (eventBoard gs) (withEntryDeparted gs)

-- CR 614.4 / 615.12: the board what damage asks is judged on: withDeparted's,
-- the live one where nothing departed.
eventBoard :: GameState.GameState -> GameState.GameState
eventBoard gs = Maybe.fromMaybe gs (withDeparted gs)

-- CR 608.2f / 614.12: what enters beside `oid`: the `given` siblings, and
-- inside one action (Parun.Engine.Event.Record.together) what an EARLIER call
-- put onto the battlefield -- Ornate Imitations' later numbers and Mirror
-- Match's later tokens. Parun.RestampSpec's Tayam boards prove both.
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
      -- Only the zone the object says it is in is searched; an unknown id
      -- searches every pile.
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
          -- CR 702.26k: "phased-out permanents owned by a player who leaves the game
          -- also leave the game", one of the three rules on the far side of CR 702.26b's
          -- "except for rules and effects that specifically mention phased-out
          -- permanents" -- so the battlefield line above does not reach them and this
          -- one has to. Rule 702.26k's second sentence ("this doesn't cause zone-change
          -- abilities to trigger") is free: nothing here funnels through
          -- Parun.Engine.Event.Core.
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

-- CR 401.2: a library is an ORDERED pile, so a library arrival needs the END it
-- arrives at. The Seq's HEAD is the top -- Event.drawCard takes the head, which
-- is CR 121.1's "top card of their library" -- so Top prepends and Bottom
-- appends.
--
-- Every other zone ignores the position, because none of them lets an effect
-- pick an end: the battlefield, exile, the command zone and the ante are Sets (CR 400.1's
-- shared zones, with no order at all), CR 402.3 lets a player arrange their hand
-- "in any convenient fashion", and the graveyard and the stack each have ONE
-- arrival rule of their own -- CR 404.1's "on top of its owner's graveyard" and
-- CR 405.2's "on top of all objects already there".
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
-- group that counts as after it (TurnRegisters.stackedIn): CR 610.3a's "after that
-- spell or ability was put onto the stack", the group current as it arrives,
-- or CR 610.3b's "after that ability triggered", the one after its trigger
-- event's (Engine.placeOne). Every arrival goes through here, so CR 104.4b's
-- chains are counted here.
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
-- clamp, which is CR 401.7). The placement insertIntoZone's two ends cannot
-- say: Parun.Types.LibraryDepth's and Parun.Types.LibraryPlacement.Beneath's.
sinkInLibrary :: Int -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
sinkInLibrary depth pid oid gs = gs {GameState.library = Map.adjust (Seq.insertAt depth oid . Seq.filter (/= oid)) pid (GameState.library gs)}

-- CR 608.2n: an ability leaves the stack and CEASES TO EXIST. No graveyard --
-- an ability is not a card -- so the removal is NOT a zone change and never
-- goes through Parun.Engine.Event.Core.changeZone: nothing arrives, so CR 400.7 mints
-- no new incarnation and CR 614 has no destination to replace.
--
-- The one way a stack object not represented by a card ceases to exist, and
-- here rather than with the resolution machinery because CR 608.2n's ending is
-- not the only one that needs it: CR 603.3c (Engine.placeBorne), CR 608.2a's
-- failed intervening "if" (Parun.Engine.Stack), CR 701.6a's countering
-- (Parun.Engine.Event.Counterspell.counter), which cannot import Parun.Engine.Resolve, CR
-- 800.4a's third clause (Parun.Engine.Departure) and CR 901.10a
-- (Parun.Engine.Planechase).
--
-- An ability is filed in Snapshots.stackArchive as it ceases, CR 608.2h's last
-- known information for an effect that names it afterwards: Rings of
-- Brighthearth's ruling has its trigger copy an ability countered while the
-- trigger waited. data/scenarios/event-trigger's "CR 608.2h Rings of
-- Brighthearth copies an ability countered while its trigger waits" proves it.
cease :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
cease oid gs =
  let archived = case lookupObject oid gs of
        Just obj | isAbility oid gs -> gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.stackArchive = Map.insertWith (\_ old -> old) oid obj (Snapshots.stackArchive (GameState.snapshots gs))}}
        _ -> gs
   in deleteObject oid archived

-- The card an object is a copy of. Nothing when the id is unknown.
cardOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Card.Type.Card
cardOf oid gs = cardOfSource gs (fmap Object.source (lookupObject oid gs))

-- CR 608.2h: `cardOf` for an object that may already be gone. The live object
-- first, then the record filed under the id it had while it existed.
--
-- Projection.viewWithLastKnown is the same fallback for an object's
-- CHARACTERISTICS; this is the one for its printed card, which the projection
-- cannot answer for -- CR 603.7's delayed-ability declarations are card data
-- and are never projected. Resolve's ArmDelayedTrigger calls it, its source
-- being able to exile itself an opcode earlier (Meandering Towershell); so does
-- its CreateCopy, whose named permanent can die in response to the trigger that
-- names it (Watchful Radstag).
--
-- A separate name rather than widening `cardOf`, whose many callers ask a
-- different question: "what card is this object" is about an object that IS
-- there, and answering it for one that is not would quietly resurrect a
-- permanent for every projection and quantity read that goes through it.
cardOfWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe Card.Type.Card
cardOfWithLastKnown oid gs = cardOfSource gs (sourceOfWithLastKnown oid gs)

-- The card behind a Source, if it has one. An ability on the stack does not: it
-- is an object in its own right (CR 113.1c), and the card is its SOURCE's.
--
-- Takes the GameState because the three card-shaped constructors name their
-- printing rather than carrying it (#1592). Both callers above already held it.
cardOfSource :: GameState.GameState -> Maybe Source.Source -> Maybe Card.Type.Card
cardOfSource gs mSource = case mSource of
  Nothing -> Nothing
  Just source -> case source of
    Source.OfCard pid -> cardOfPrinting pid gs
    -- CR 713.5c: "the object represented by those cards has only the
    -- characteristics of the combined back face", so the result printing answers
    -- and every reader past this point needs to know nothing about melding. The
    -- components are read by `componentsOf` below and by nothing else.
    Source.OfMeld meld -> cardOfPrinting (MeldSource.result meld) gs
    -- CR 731.2a: the topmost component, which is the head of the list, and every
    -- reader past this point needs to know nothing about merging. The rest are
    -- read by `componentsOf` below and -- for CR 702.140e's added abilities --
    -- by Parun.Engine.Projection.View.withMergedAbilities.
    Source.OfMerge components -> cardOfPrinting (printingOfComponent (ShownComponent.component (NonEmpty.head components))) gs
    Source.OfToken pid -> cardOfPrinting pid gs
    Source.OfAbility _ -> Nothing
    Source.OfTrigger _ -> Nothing
    Source.OfEmblem pid -> cardOfPrinting pid gs
    -- CR 707.10 / 707.2: the copied spell's printing, so every characteristic
    -- read resolves as the original's does. What the copy is a copy OF is the
    -- snapshot at Binding.copyOf, layer 1 (CR 613.1a); this is only where the
    -- text a reader past the projection sees comes from -- CreateCopy's token
    -- takes the same posture, and its comment says why the pair must move
    -- together.
    Source.OfSpellCopy pid -> cardOfPrinting pid gs
    -- CR 723.3c's "those characteristics become the copy's normal
    -- characteristics": the interned one-faced printing IS that copy's card. CR
    -- 707.12's copy names the copied card's printing instead, and carries a
    -- snapshot only where the card it copied had one.
    Source.OfCardCopy pid -> cardOfPrinting pid gs
    Source.OfInherentTrigger _ -> Nothing

cardOfPrinting :: PrintingId.PrintingId -> GameState.GameState -> Maybe Card.Type.Card
cardOfPrinting pid gs = fmap Printing.card (printingOf pid gs)

-- `cardOfSource` above as an ID rather than as the card it interns, for the one
-- caller that has to hand the same printing to a NEW object rather than read a
-- field off it: CR 707.12's copy of a card, which
-- Parun.Engine.Resolve.Common.castableCopy mints. Naming the copied object's own
-- printing is what makes the copy's card the copied card.
--
-- The same arms and the same answers as `cardOfSource`, so a source with no card
-- and no interned characteristics behind it -- an activated ability, a triggered
-- ability, CR 726.2's inherent trigger (CR 405.1) -- answers Nothing and there
-- is nothing to copy.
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
-- characteristics `cardOfSource` answers with to the cards themselves. Empty for
-- every source but a melded permanent and a merged one, whose components it
-- lists in the order the meld or the merge recorded them.
--
-- A CLASSIFIER over Source rather than a case on OfMeld at each reader, because
-- the readers are shared: CR 731.3 through 731.3d restate CR 713.8 through
-- 713.8d almost word for word -- one permanent leaves and each component is put
-- into the appropriate zone, the owner arranges them, the exiler fixes their
-- relative timestamp order, an effect that finds the new object finds all of
-- them, and one replacement effect applies to all of them -- so mutate extends
-- this one function rather than the rules that read it. Each series then
-- ends on a sentence the other has no counterpart for: CR 713.8e counts a
-- melded permanent as one object but two cards, and CR 731.3e is about a merged
-- permanent's token components. CR 202.3c and CR 701.27h read this too.
--
-- EMPTY rather than a singleton for OfCard: the question is which components
-- represent an object that several may, and a one-card object has nothing for CR
-- 713.8's split to do. A reader wanting the ordinary card asks `cardOfSource`.
--
-- COMPONENTS rather than bare printings, since CR 731.2d asks which of them is a
-- token and CR 731.3 puts a token one somewhere else than a card one
-- (`sourceOfComponent`). A reader that wants only the printings maps
-- `printingOfComponent` over these.
--
-- FLATTENED past a melded component (CR 731.2's mutate onto a melded permanent):
-- CR 731.3 puts "each of the individual components" into the appropriate zone
-- and CR 713.8 says a melded permanent is two cards there, so the answer stays
-- a list of cards and tokens and no reader of it has to compose the two
-- rules itself. The unflattened list, which CR 731.2a's topmost read wants, is
-- `mergeComponentsOf` below.
componentsOf :: Source.Source -> Seq.Seq MergeComponent.MergeComponent
componentsOf source = case source of
  -- CR 701.42b keeps a token out of a meld pair, so both components are cards.
  Source.OfMeld meld -> meldCardComponents meld
  -- CR 731.2, in top-to-bottom order, which is the order CR 731.3a's arrangement
  -- prompt offers and CR 702.140e's ability fold reads.
  Source.OfMerge components -> foldMap (cardComponentsOf . ShownComponent.component) (Seq.fromList (NonEmpty.toList components))
  Source.OfCard _ -> Seq.empty
  Source.OfToken _ -> Seq.empty
  Source.OfAbility _ -> Seq.empty
  Source.OfTrigger _ -> Seq.empty
  Source.OfEmblem _ -> Seq.empty
  Source.OfSpellCopy _ -> Seq.empty
  Source.OfCardCopy _ -> Seq.empty
  Source.OfInherentTrigger _ -> Seq.empty

-- One component's cards, which is `componentsOf`'s flattening one component at a
-- time: a melded component is CR 713.8's two cards, and every other component
-- is itself.
cardComponentsOf :: MergeComponent.MergeComponent -> Seq.Seq MergeComponent.MergeComponent
cardComponentsOf component = case component of
  MergeComponent.OfMeld meld -> meldCardComponents meld
  MergeComponent.OfCard _ -> Seq.singleton component
  MergeComponent.OfToken _ -> Seq.singleton component

-- CR 701.42a's two cards as components of their own. Shared by the two arms that
-- need them so that a melded permanent and a melded COMPONENT cannot come to
-- answer differently.
meldCardComponents :: MeldSource.MeldSource -> Seq.Seq MergeComponent.MergeComponent
meldCardComponents meld = fmap MergeComponent.OfCard (Seq.fromList (NonEmpty.toList (MeldSource.components meld)))

-- The printing one component's characteristics are read off: the card or token
-- itself, and for a melded component CR 713.5c's combined back face, which is no
-- card of it. The total read Parun.Types.MergeComponent's record field used to
-- be, in this module for `componentIsToken`'s and `sourceOfComponent`'s reason.
--
-- The MELD arm is a regression fence rather than a proved answer: every
-- characteristic of a merged permanent is read off the copiable record CR 731.2a
-- stamps at the merge (Parun.Engine.Binding.setMergeCopy), and `componentsOf`
-- has already expanded a melded component before CR 731.3's departure sees it,
-- so no case in the suite reddens when this arm answers a component card
-- instead. It is CR 713.5c's own sentence, which is why it stands.
printingOfComponent :: MergeComponent.MergeComponent -> PrintingId.PrintingId
printingOfComponent component = case component of
  -- The printed card; a conjured duplicate's copiable values are read off
  -- Object.duplicate, which `representComponent` writes back.
  MergeComponent.OfCard card -> ComponentCard.printing card
  MergeComponent.OfToken pid -> pid
  MergeComponent.OfMeld meld -> MeldSource.result meld

-- `cardOf` for a member of a HAND. An emblem answers Nothing where `cardOf`
-- answers a card: CR 114.5 keeps an emblem off the battlefield, and CR 114.1
-- puts it in the command zone, so the arm states what a hand can hold rather
-- than covering a case a hand can reach.
--
-- One reader for the four that asked it separately -- Parun.Engine.Foretell's
-- and Parun.Engine.Plot's cost lookups, and Parun.Engine.Action's land-play and
-- special-action scans. All four read a card in the hand, which parun's
-- projection does not reach (#160), so all four go to the printed card. Plot's
-- also reads the top of a library (CR 702.170f), which holds no emblem either.
cardOfHandMember :: ObjectId.ObjectId -> GameState.GameState -> Maybe Card.Type.Card
cardOfHandMember oid gs = do
  obj <- lookupObject oid gs
  case Object.source obj of
    Source.OfEmblem _ -> Nothing
    source -> cardOfSource gs (Just source)

-- Narrow a card down to the face a (possibly absent) chosen name picks out --
-- CR 709.3b's half of resolveFaceFor below, which faceOf and faceOfWithLastKnown
-- both reach through, so the two cannot drift on what the fallback is.
--
-- Nothing (no face singled out) answers with the layout's own view (CR 709.4 /
-- 712.6a): a split card's characteristics are its two halves combined in every
-- zone but the stack. Just n (CR 709.3b) answers with only that named half's
-- characteristics -- looked up against the object's own STORED card, never a
-- projected one.
resolveFace :: Maybe CardName.CardName -> Card.Type.Card -> Face.Face Card.Type.Card
resolveFace mName card = case mName of
  Nothing -> Card.combined card
  -- A name that does not resolve falls back to the combined view rather than
  -- failing. Parun.CardSpec's "a card's face names are pairwise distinct" corpus
  -- lint holds that of every loadable card, which is what makes faceNamed's
  -- answer unique whenever the name IS one of the card's own faces, and all
  -- three writers of this field (Event.changeZoneAttaching's mkObj, which CR
  -- 709.3a's chosen half and CR 712.10's carried face both ride in on;
  -- Cast.asProposed, the gate's speculative
  -- stamp; and Resolve's CR 701.27a Transform arm) store a name they read from
  -- that same card's faces -- or, since fuse landed, the name of the card's
  -- FUSED view, which the arm below is for, or a copy stamp's half, which
  -- resolveFaceFor below answers before asking this. Anything else is a bug in
  -- one of them.
  Just n -> case Card.faceNamed n card of
    Just face -> face
    -- CR 702.102b: the one name that resolves to no half and is not a bug is a
    -- FUSED split spell's -- Parun.Engine.Cast.castableSpells proposes rule
    -- 702.102a's fused cast under the combined view's rendered name (CR 709.4a),
    -- which is by construction none of the card's own faces. What it resolves to
    -- is the combined characteristics rule 702.102b gives it, plus the payload of
    -- both halves that Parun.Engine.Card.fusedFace builds (CR 702.102d). Asked
    -- of the name alone and never of fuse, which an effect may have granted
    -- only while the card lay in a hand.
    Nothing -> case Card.fusedFace card of
      Just fused | Face.name fused == n -> fused
      _ -> Card.combined card

-- resolveFace for a reader that has the OBJECT and not just its chosen half --
-- the door CR 709.5's subtraction is behind.
--
-- A Room permanent's characteristics are neither of the two answers above. CR
-- 709.4's combined view is what the card has off the battlefield, and CR 709.3b's
-- single half is what a spell on the stack has; a Room on the battlefield has its
-- halves combined MINUS every locked one's name, mana cost and rules text
-- (Card.roomFace). Since it is not showing a half at all,
-- Event.changeZoneAttaching stores no `face` for it and its unlocked
-- designations (CR 709.5c) are the whole of what says which halves it has.
--
-- Gated on the BATTLEFIELD, which is CR 709.5c's own scope: the unlocked
-- designations are ones "a permanent on the battlefield can have", so a Room in a
-- hand, a graveyard or a library has none -- and reading no designations as no
-- unlocked halves there would give it no name and no text, when CR 709.4 gives it
-- both halves combined. On the STACK the ordinary reading stands: CR 709.3b
-- leaves only the cast half's characteristics, and CR 709.5b's exception to it is
-- about the halves' EXISTENCE being copiable rather than about which
-- characteristics the spell has.
resolveFaceFor :: Maybe Object.Object -> Card.Type.Card -> Face.Face Card.Type.Card
resolveFaceFor mObj card = case mObj of
  -- CR 707.3 / 110.5c: ahead of the flip arm below, because a flipped permanent
  -- that became a copy of a Room has the copied halves, and its status has no
  -- effect on them. Parun.FlipSpec's "CR 110.5c a flipped Tok-Tok Mirrorweave
  -- makes a copy of an animated Room is that Room" proves the order.
  Just obj
    | Just halves <- halvesCardOf obj card,
      Object.zone obj == Zone.Battlefield ->
        Card.roomFace (Object.unlockedHalves obj) halves
  -- CR 710.2: a FLIPPED permanent's normal name, text box, type line, power and
  -- toughness "don't apply and the alternative versions of those characteristics
  -- apply instead". Ahead of CR 709.3b's chosen half, which cannot arise beside
  -- it: a Flip card offers only its normal half to a cast.
  --
  -- No battlefield gate of its own, where the Room arm above needs one: CR 110.5d
  -- gives only permanents status, and Object.flipped is written only by
  -- `flipPermanent` below (which gates on the battlefield) and by a battlefield
  -- arrival entering flipped (CR 110.5b, Event.changeZoneEntering), and cleared by CR
  -- 400.7's new incarnation, so no object outside the battlefield carries it --
  -- except on `withFlipped`'s counterfactual board, where Parun.Engine.Event's
  -- copiedSnapshot asks what a copy of a flip card in a graveyard would flip to.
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

-- CR 709.4a: the NAMES the object shows, the plural companion of resolveFaceFor
-- above -- one arm for each of that function's, in the same order, because the
-- two answer the same question about the same object and must not disagree
-- about which halves are showing.
--
-- Separate from resolveFaceFor rather than folded into it because a Face has one
-- name by construction: the combined view Face.name carries is the halves'
-- names joined for rendering (Parun.Engine.Card.merge2), which is not a name the
-- object has. The set is what CR 709.4a's "one of its names" asks about.
namesFor :: Maybe Object.Object -> Card.Type.Card -> Set.Set CardName.CardName
namesFor mObj card = case mObj of
  Just obj
    | Just halves <- halvesCardOf obj card,
      Object.zone obj == Zone.Battlefield ->
        Card.roomNames (Object.unlockedHalves obj) halves
  -- CR 710.2's list names the NAME first, so a flipped permanent has the
  -- alternative half's name and not the normal one -- which is what makes CR
  -- 710.2's own Example true from this side, a "search your library for a
  -- legendary card" finding no Tok-Tok because the card in the library is not a
  -- flipped permanent. CR 710.5 is the separate clause that lets a player CHOOSE
  -- the alternative name off an unflipped card; Prompt.ChooseCardName offers no
  -- candidate list, so that choice is already open, and it does not give an
  -- unflipped permanent the name chosen.
  Just obj
    | Object.flipped obj,
      Just flipped <- Card.flippedFace card ->
        Set.singleton (Face.name flipped)
  Just obj
    | Just half <- copiedHalfOf obj ->
        Set.singleton (Face.name half)
  _ -> case mObj >>= shownFace of
    -- CR 709.4 / 712.6a / 716.4: the layout's own view, whose names are its
    -- contributing halves'.
    Nothing -> Card.combinedNames card
    -- CR 709.3b: a spell on the stack has only the named half's
    -- characteristics, so only that half's name -- with resolveFace's fallback
    -- to the combined view for a name that resolves to no face.
    Just n -> maybe (Card.combinedNames card) (Set.singleton . Face.name) (Card.faceNamed n card)

-- CR 709.5 / 709.5b: the card whose HALVES this object has -- the copy snapshot's
-- when the object is copying something, and its own printed card's otherwise.
--
-- Rule 709.5's last sentence makes the shared type line's two static abilities
-- "as well as which half of that permanent a characteristic is in" part of the
-- object's copiable values, and CR 709.5b says the same of the halves'
-- existence. So which halves an object has is a question about its COPIABLE
-- values and not about the card printed underneath it: a Copy Enchantment that
-- copied a Room has that Room's two doors, and a Room that copied something else
-- has none. Parun.RoomSpec's "CR 709.5 a permanent that copied a Room enters with
-- neither door unlocked" is what proves it.
--
-- The object's OWN unlocked designations are what the caller then reads against
-- them. CR 709.5 lists no designation among the copiable values, so a copy
-- enters with both doors shut (CR 709.5d) whatever the copied Room had open.
--
-- A snapshot that carries no halves ends the question rather than falling back
-- to the printed card: CR 707.2 leaves a copy with the copied object's values,
-- so a Room that became a copy of a Blood Moon has stopped having doors.
halvesCardOf :: Object.Object -> Card.Type.Card -> Maybe Card.Type.Card
halvesCardOf = copiableOf PC.halves (\card -> if Card.hasSharedTypeLine card then Just card else Nothing)

-- CR 707.2: an alternative characteristic this object has -- its copy stamp's
-- (`fromStamp`) when it has one, its printed card's (`fromCard`) otherwise. A
-- stamp lacking it ends the question rather than falling back to the printed
-- card, since a copy has only the copied object's values. The one shape
-- halvesCardOf above, prepareSpellOf and alternativeSpellOf below share.
copiableOf :: (PC.ProjectedCharacteristics -> Maybe a) -> (Card.Type.Card -> Maybe a) -> Object.Object -> Card.Type.Card -> Maybe a
copiableOf fromStamp fromCard obj card = maybe (fromCard card) fromStamp (copyStampOf obj)

-- `value` for a caller that holds only the id, asked of the object as layer 1a
-- leaves it (`lookupLayerOne`). FACE UP only, which is CR 708.2: a face-down
-- object has only the characteristics its allower listed, so none of these
-- however its card is printed; data/scenarios/room's "CR 708.2 a manifested Room
-- has no doors to unlock" proves it.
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
copyStampOf obj = Foldable.asum [Binding.copyOf (Object.bindings obj), Object.duplicate obj]

-- CR 707.2 / 601.2a-f / 601.3: `face` with the cast-time values its copy stamp
-- carries laid over it -- mana cost, additional and alternative costs, its own
-- cost changes, its casting restrictions, its keywords, its spell abilities
-- and its type line -- so a card carrying copiable values other than its
-- printing's is cast at the copied card's price, under its rules and as it. data/scenarios/conjure's "a duplicate of a Clone costs /
-- owes / offers / takes / has" cases prove every field but the cost choices. A
-- stored copy row's stamp is laid in by `lookupLayerOne`, so a card that is a
-- Missile drops its printed ones: the bombardment scenarios on Serra Avenger
-- and Dragon's Prey prove it.
--
-- The stamp describes the card's NORMAL characteristics alone, so it is laid
-- over the front face and nothing else: CR 716.3a casts an Adventure with only
-- its alternative characteristics, and CR 708.4 a face-down spell with only
-- those. data/scenarios/conjure's "CR 716.3a a duplicate of Flaxen Intruder"
-- proves the first.
--
-- A stamp's halves and Adventure or Omen half are the copied card's own faces,
-- so castableFacesOf below offers them as they are and this leaves them alone.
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
-- its copy stamp when it has one, since the halves (CR 709.5b) and the Adventure
-- or Omen half (CR 716.2b, 721.2b) are copiable values: the stamp's halves, or
-- the front face under the stamp beside the stamp's alternative spell. The
-- printed card's otherwise. data/scenarios/conjure's "CR 707.2/709.5b a
-- duplicate of a copied Room is cast as a door" and "CR 707.2/716.2b a
-- duplicate of a Clone of Flaxen Intruder is cast as Welcome Home" prove the
-- two stamped arms.
castableFacesOf :: Object.Object -> Card.Type.Card -> [Face.Face Card.Type.Card]
castableFacesOf obj card = case copyStampOf obj of
  Nothing -> Card.castableFaces card
  Just stamp -> case PC.halves stamp of
    Just halves -> Card.castableFaces halves
    Nothing -> castingFaceOf obj card (Card.frontFace card) : Maybe.maybeToList (PC.alternativeSpell stamp)

-- CR 305.1 / 707.2: the faces this object may be PLAYED as a land, castableFacesOf's
-- sibling for Card.landFaces. A copy stamp's card types decide: a card carrying a
-- land's copiable values plays as that land, and one carrying anything else
-- offers no land face -- the printed card's back face included (CR 707.8).
-- data/scenarios/conjure's "CR 707.2/305.1 a duplicate of a Clone of Dryad
-- Arbor" proves the first, and the scenario
-- bombardment-leaves-a-forest-no-land-to-play the second for a stored copy row,
-- which its callers lay in through `lookupLayerOne`.
landFacesOf :: Object.Object -> Card.Type.Card -> [(Maybe CardName.CardName, Face.Face Card.Type.Card)]
landFacesOf obj card = case copyStampOf obj of
  Nothing -> Card.landFaces card
  Just stamp
    | Set.member CardType.Land (PC.cardTypes stamp) -> [(Nothing, castingFaceOf obj card (Card.frontFace card))]
    | otherwise -> []

-- castableFacesOf above for a caller that holds only the id, asked of the
-- object as layer 1a leaves it (`lookupLayerOne`): the scenario
-- bombardment-leaves-a-split-card-no-half-to-cast-for-its-own-cost proves it.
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

-- The one of a copy stamp's halves, or its Adventure or Omen half, that `name`
-- names.
stampHalfNamed :: CardName.CardName -> PC.ProjectedCharacteristics -> Maybe (Face.Face Card.Type.Card)
stampHalfNamed name stamp =
  Foldable.asum
    [ PC.halves stamp >>= Card.faceNamed name,
      Foldable.find ((== name) . Face.name) (Maybe.maybeToList (PC.alternativeSpell stamp))
    ]

-- CR 709.3b / 716.3b / 721.3b: the stamp's half this object's chosen name
-- (Object.face) singles out, the one a spell cast off castableFacesOf above has.
copiedHalfOf :: Object.Object -> Maybe (Face.Face Card.Type.Card)
copiedHalfOf obj = do
  name <- shownFace obj
  stamp <- copyStampOf obj
  stampHalfNamed name stamp

-- CR 716.2b / 721.2b: the Adventure or Omen half this object has, a copiable
-- value -- and the value Parun.Engine.Projection.View.baseCharacteristics seeds
-- ProjectedCharacteristics.alternativeSpell from.
alternativeSpellOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
alternativeSpellOf = faceUpCopiable (copiableOf PC.alternativeSpell Card.alternativeSpellFace)

-- CR 723.2a / 723.2b: the PREPARE SPELL this object has -- the copy snapshot's
-- when the object is copying something, and its own printed card's otherwise
-- (copiableOf). The rule states the same thing rule 709.5b
-- does: "the existence and values of these alternative characteristics are part
-- of the object's copiable values". So having a prepare spell is a question about
-- an object's COPIABLE values and not about the card printed underneath it, and a
-- Clone that entered as a copy of a preparation card has one.
--
-- CR 723.3c's "ignoring other exceptions to the copying process that apply to
-- that permanent" does NOT license reading the printed card instead. That clause
-- is about CR 707.9's riders -- a copy effect that says "except it's a 1/1" --
-- being disregarded when the prepare copy is minted; rule 723.2b's own sentence
-- is untouched by it, and Parun.PreparationSpec's "CR 723.2b a Clone of the
-- Aviator becomes prepared and mints a Jump copy" is what proves the difference.
--
-- The value Parun.Engine.Projection.View.baseCharacteristics seeds
-- ProjectedCharacteristics.prepare from -- so a copy of a copy of a preparation
-- card goes on carrying the inset frame. Every zone, halvesOf's scope: CR 723.2a
-- says "a card, spell, or permanent that has a prepare spell", and CR 723.2b
-- copies the alternative characteristics' existence without naming a zone.
prepareSpellOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
prepareSpellOf = faceUpCopiable (copiableOf PC.prepare Card.prepareFace)

-- halvesCardOf above for a caller that holds only the id, and the value
-- Parun.Engine.Projection.View.baseCharacteristics seeds
-- ProjectedCharacteristics.halves from -- so a copy of a copy of a Room goes on
-- carrying the doors. faceOfObject below forks on CR 708.2 the same way.
--
-- Every zone, unlike resolveFaceFor's own gate: CR 709.5b makes the halves'
-- existence copiable "even if that object is a spell on the stack", where CR
-- 709.5c's designations belong to a permanent on the battlefield alone.
halvesOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Card.Type.Card
halvesOf = faceUpCopiable halvesCardOf

-- CR 709.5 / 709.5c: is this object's copiable rules text a set of HALVES it
-- copied, to be read against its own unlocked designations? The fork
-- Parun.Engine.Projection.View.copiableSnapshotOf and `manaCostFacesOf` below
-- both make, so the values and the mana value agree.
--
-- The BATTLEFIELD conjunct is resolveFaceFor's own, which is what makes the
-- two agree: only there do CR 709.5c's designations exist for the subtraction to
-- read, so a card in a graveyard that became a copy of a Room keeps reading the
-- frozen snapshot, which is CR 709.4's combined view of the copied card.
--
-- The second disjunct is a spell cast as one of its stamp's halves, or as its
-- Adventure or Omen half (CR 709.3b, 716.3b, 721.3b): it has only that half's
-- characteristics, which resolveFaceFor hands the seed.
--
-- `obj` is the object as stored, and `snapshot` its stamp as layer 1a leaves it.
derivesFromCopiedHalves :: Object.Object -> PC.ProjectedCharacteristics -> Bool
derivesFromCopiedHalves obj snapshot =
  (Maybe.isJust (PC.halves snapshot) && Object.zone obj == Zone.Battlefield)
    || Maybe.isJust (copiedHalfOf obj)

-- The face of the card an object is showing. Nothing when the id is unknown or
-- the object has no card behind it (an ability on the stack, CR 405.1).
--
-- The seam every characteristic read goes through -- which is why CR 708.2's
-- substitution is HERE and nowhere else. "Face-down spells and face-down
-- permanents have no characteristics other than those listed by the ability or
-- rules that allowed the spell or permanent to be face down", and CR 708.2a
-- fixes the list for an ability that names none. Those listed values are the
-- object's COPIABLE values, CR 613.2b's layer 1b, so they replace the printed
-- face at the point every read starts from rather than being gathered as a
-- continuous effect -- see Card.faceDownFace.
--
-- The object still HAS its card (Object.source), and faceUpFaceOf below is how
-- CR 702.37e reads the morph cost off it. Parun.Engine.Visibility.sees answers
-- CR 708.5's who-may-look, and a seat's answerer gets the printing only
-- through that (Parun.Engine.Driver.seated).
faceOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
faceOf oid gs = faceOfObject gs =<< lookupLayerOne oid gs

-- `faceOf` for a caller that already holds the object, and the function `faceOf`
-- itself is written in terms of -- ONE lookup where the chain through
-- faceUpFaceOf below took three (the facing, the card, and the object again for
-- resolveFaceFor).
--
-- Worth its own name because the projection's CR 113.6 walks read a face per
-- card in every hand and every library on every projection, and those lookups
-- were most of what the walk cost; see #1935.
--
-- EXHAUSTIVE over Facing, where `faceOf` above could only be exhaustive over a
-- Maybe: a third way for an object to be turned has to be classified here.
faceOfObject :: GameState.GameState -> Object.Object -> Maybe (Face.Face Card.Type.Card)
faceOfObject gs obj = case Object.facing obj of
  Facing.FaceDown state -> Just (Card.faceDownFace (FaceDownState.listed state))
  Facing.FaceUp -> fmap (resolveFaceFor (Just obj)) (cardOfSource gs (Just (Object.source obj)))

-- CR 201.1 / 709.4a: the names of the object an id names -- `faceOf`'s plural
-- companion, and the value Parun.Engine.Projection.View.baseCharacteristics seeds
-- ProjectedCharacteristics.names from.
--
-- EMPTY for a face-down object, which is CR 708.2a's "no name" said in the one
-- way a set can say it, and empty again for an id that names nothing or an
-- object with no card behind it (CR 405.1: an ability on the stack).
namesOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set CardName.CardName
namesOf oid gs = case fmap Object.facing (lookupObject oid gs) of
  Just (Facing.FaceDown _) -> Set.empty
  _ -> maybe Set.empty (namesFor (lookupLayerOne oid gs) . Printing.card) (printingOfObject oid gs)

-- CR 207.5: the colours circled on the printing behind an object, printed
-- rules text (CR 613.1) that baseCharacteristics seeds. None for a face-down
-- object, as `namesOf` above has no name for one (CR 708.2a).
circledOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set Color.Color
circledOf oid gs = case fmap Object.facing (lookupObject oid gs) of
  Just (Facing.FaceDown _) -> Set.empty
  _ -> foldMap Printing.circled (printingOfObject oid gs)

-- `faceOf` IGNORING CR 708.2's substitution: what the object's own card shows,
-- whichever way up the object is -- CR 709.3b's chosen half, CR 709.4's combined
-- view or CR 709.5's subtracted one, whichever resolveFaceFor answers with, but
-- never Card.faceDownFace.
--
-- Two rules want it, and both are about a face-down object without being about
-- its characteristics. CR 702.37e reads "what the permanent's morph cost WOULD
-- BE if it were face up" -- a projected read finds only what the allower listed
-- (CR 708.2), never the card's own keywords, so the cost has to come from the
-- card. CR 702.168d asks the same of a disguise cost. CR 708.8's turning face up
-- then reverts the copiable values to these.
--
-- Deliberately NOT the door any characteristic read may take: a reader that
-- wants to know what an object IS wants faceOf.
faceUpFaceOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
faceUpFaceOf oid gs = do
  printing <- printingOfObject oid gs
  Just (resolveFaceFor (lookupObject oid gs) (Printing.card printing))

-- `faceOf`, narrowed to the one characteristic that is not always read off the
-- live face: CR 712.6d calculates a nonmodal double-faced permanent's mana value
-- from its FRONT face's mana cost even while its back face is up. Every mana
-- value read goes through here rather than through faceOf, and
-- Parun.Engine.Card.manaCostFace is where the layout decides.
--
-- Its own function rather than a flag on faceOf, because the two answers differ
-- for exactly one object -- a transformed permanent -- and every OTHER
-- characteristic of that permanent is its back face's (CR 712.6d's first
-- sentence). Collapsing them either way is a silent wrong answer.
--
-- SEVERAL faces rather than one, because CR 202.3c reads more than one card:
-- "the mana value of a melded permanent is calculated as though it had the
-- combined mana cost of the front faces of each card that represents it" (CR
-- 713.5c says the same as a sum of the front faces' mana values). So the answer
-- is the faces a mana cost is read off and the caller adds them up; every other
-- object answers with exactly one, and an object with no card behind it answers
-- with none. That emptiness is not CR 202.3a's 0: the rule's answer for an
-- ability on the stack is settled by Parun.Engine.Projection.View's own no-face
-- arm, which this function is never asked for.
--
-- CR 708.2a's "no mana cost" wins over CR 712.6d, and the rules leave no room
-- for it not to: a face-down permanent's characteristics are the listed ones and
-- nothing else, so there is no front face for that rule to reach back to. The
-- mana value that falls out is CR 202.3a's 0. It is asked FIRST, ahead of the
-- meld read, for the same reason: a face-down permanent has the listed
-- characteristics and nothing else, however many cards represent it.
--
-- CR 707.2 / 709.5: an object rebuilt from copied halves has the mana costs
-- those halves leave showing and none of its own card's, so it too is asked
-- ahead of both the meld read (CR 202.3c) and the front face (CR 202.3b).
-- data/scenarios/room's "CR 709.5, 202.3a" and "CR 709.5, 202.3c" and
-- data/scenarios/conjure's "CR 709.3b, 202.3d" prove it.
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
          -- CR 202.3c: each COMPONENT's front face, and never the combined face the
          -- rest of the object's characteristics come off (CR 713.5c) -- that face
          -- prints no mana cost of its own, and CR 202.3a's exception for a melded
          -- permanent is what keeps the 0 it would otherwise have off the answer.
          Just components | not (Seq.null components) -> foldMap (frontFaceOfPrinting gs) components
          _ -> Seq.fromList . Maybe.maybeToList $ do
            printing <- printingOfObject oid gs
            let card = Printing.card printing
            Just (Card.manaCostFace card (resolveFaceFor (lookupLayerOne oid gs) card))

-- `componentsOf` NARROWED to CR 731.2's own subject, which is a merged permanent
-- and nothing else, TOP TO BOTTOM. meldComponentsOf below is the same narrowing
-- on the other side of that classifier, and for the same reason: CR 713.5c gives
-- a melded permanent only its combined back face, so a reader that must see past
-- the topmost component of a MERGE must not see past a meld's result face.
--
-- Its two readers are `facesOfWithLastKnown` and `cardsOfWithLastKnown` below,
-- for CR 702.140e's abilities. Every other rule that looks past the topmost
-- component takes `componentsOf`, which CR 713.8 and CR 731.3 share.
--
-- UNFLATTENED where `componentsOf` expands a melded component into its two
-- cards: rule 702.140e reads the abilities each component contributes, and CR
-- 713.5c gives a melded one only its combined back face's -- which is what
-- `printingOfComponent` answers with.
mergeComponentsOf :: Source.Source -> Seq.Seq PrintingId.PrintingId
mergeComponentsOf source = case source of
  Source.OfMerge components -> fmap (printingOfComponent . ShownComponent.component) (Seq.fromList (NonEmpty.toList components))
  Source.OfMeld _ -> Seq.empty
  -- No copy of a card parun mints is on the battlefield to be merged INTO, as
  -- Parun.Engine.Event.Merge.mergeComponents' own arm for it says.
  Source.OfCardCopy _ -> Seq.empty
  Source.OfCard _ -> Seq.empty
  Source.OfToken _ -> Seq.empty
  Source.OfAbility _ -> Seq.empty
  Source.OfTrigger _ -> Seq.empty
  Source.OfEmblem _ -> Seq.empty
  Source.OfSpellCopy _ -> Seq.empty
  Source.OfInherentTrigger _ -> Seq.empty

-- `componentsOf` NARROWED to CR 202.3c's own subject, which is a melded
-- permanent and nothing else: rule 202.3c is an exception to CR 202.3, and CR
-- 731.2a states no such exception -- a merged permanent's mana value is its
-- topmost component's like its every other characteristic. So rule 202.3c's
-- reader, `manaCostFacesOf` above, takes this one, where CR 713.8's and CR
-- 731.3's shared departure takes `componentsOf`.
--
-- A SECOND classifier over Source rather than a Bool beside the first, so that
-- neither reader has to case on OfMeld itself; both quantify over printings.
meldComponentsOf :: Source.Source -> Seq.Seq PrintingId.PrintingId
meldComponentsOf source = case source of
  Source.OfMeld meld -> Seq.fromList (fmap ComponentCard.printing (NonEmpty.toList (MeldSource.components meld)))
  -- A merged permanent answers nothing here even when its topmost component is
  -- a MELDED one: CR 731.2a's copiable effect carries that component's mana
  -- value onto the permanent at the merge (Parun.Engine.Binding.setMergeCopy), so
  -- rule 202.3c is read where the meld itself was and not again here.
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
-- A token, an emblem and a copy are no card (CR 108.2), so their printings are
-- left out. A melded permanent brings its combined back face too: it is an
-- object represented by Magic cards (CR 108.2, 713.1a).
referenceFaces :: GameState.GameState -> Map.Map CardName.CardName (Face.Face Card.Type.Card)
referenceFaces gs =
  let ofSource source = case source of
        Source.OfCard pid -> Seq.singleton pid
        Source.OfMeld meld -> MeldSource.result meld <| cardPrintings source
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
        MergeComponent.OfMeld meld -> Seq.fromList (fmap ComponentCard.printing (NonEmpty.toList (MeldSource.components meld)))
        MergeComponent.OfToken _ -> Seq.empty
      pids =
        Set.unions
          [ Set.fromList (foldMap (Foldable.toList . ofSource . Object.source) (Map.elems (GameState.objects gs))),
            foldMap (Map.keysSet . Player.outsideTheGame) (GameState.players gs),
            Bookkeeping.lookedUp (GameState.bookkeeping gs)
          ]
   in Map.fromList (foldMap (\pid -> foldMap Card.referenceViews (cardOfPrinting pid gs)) (Set.toList pids))

-- CR 202.3c's "the front faces of each card that represents it", one card at a
-- time. Empty rather than an error for a printing the game does not know, the
-- answer every other lookup here gives; a component the meld recorded is interned
-- by construction (Parun.Engine.Event.Meld.meld), so the empty case is unreachable and
-- is not the rule speaking.
frontFaceOfPrinting :: GameState.GameState -> PrintingId.PrintingId -> Seq.Seq (Face.Face Card.Type.Card)
frontFaceOfPrinting gs pid = maybe Seq.empty (Seq.singleton . Card.frontFace . Printing.card) (printingOf pid gs)

-- CR 702.47c: the rules text each card spliced onto a spell gave it, as mode
-- instances after the spell's own (CR 702.47b's "the effects of the main spell
-- must happen first"), numbered in the order its controller chose. The ONE reader
-- of Object.spliced's TEXT, so the announcement's targets, CR 608.2b's re-check
-- and the resolution see the same text; splicedNamesOf below reads its names.
--
-- Every mode of the card, each once. No printing with splice is modal: Scryfall
-- keyword:splice o:"choose one" and o:"choose two", 2026-09-22, no hit -- such a
-- card would need CR 700.2's choice made for its added text.
splicedModes :: Object.Object -> GameState.GameState -> [(ModeInstance.ModeInstance, Mode.Mode Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))]
splicedModes obj gs =
  let spliceOf k face =
        let modal = Face.spell face
            every = Seq.fromList (fmap ModeIndex.MkModeIndex (List.genericTake (Modal.modeCount modal) [0 ..]))
         in fmap (\(mi, mode) -> (mi {ModeInstance.splice = k}, mode)) (Card.chosenModes every face)
   in Foldable.concat (zipWith spliceOf [1 ..] (Foldable.concatMap (Foldable.toList . frontFaceOfPrinting gs) (Object.spliced obj)))

-- CR 702.47a / 608.2h: the names of the cards spliced onto the spell this id
-- names, live or as it last existed (LastKnown.spliced), so a countered spell
-- still answers: Minamo's Meddling's "a card spliced onto that spell", read after
-- its Counter. Each card's names as it is in the hand it stayed in (CR 709.4a).
splicedNamesOf :: ObjectId.ObjectId -> GameState.GameState -> Set.Set CardName.CardName
splicedNamesOf oid gs =
  let printings = Maybe.fromMaybe Seq.empty (liveOrLastKnown Object.spliced LastKnown.spliced oid gs)
   in foldMap (\pid -> foldMap (Card.combinedNames . Printing.card) (printingOf pid gs)) printings

-- CR 702.47d: the target slots the spliced text adds, under the names
-- Modal.instanceSlot gives them apart from the spell's own.
splicedTargetSlots :: Object.Object -> GameState.GameState -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
splicedTargetSlots obj gs = Map.unions (fmap (uncurry Modal.modeInstanceTargetSlots) (splicedModes obj gs))

-- `faceOf` for an object that may already be gone -- cardOfWithLastKnown's
-- fallback, for its reasons (CR 608.2h). Shares resolveFace with faceOf: if the
-- object is still live, its own `face` narrows the answer the same way faceOf's
-- does; if it is gone, `lookupObject` answers Nothing and this falls back to
-- the combined view, because LastKnown carries no face of its own for a later
-- read to recover (#654).
--
-- CR 708.2's substitution applies while the object is still live, for faceOf's
-- reason. Once it is gone there is nothing to apply it from -- LastKnown carries
-- no facing any more than it carries a face (#654) -- and CR 708.9 is what makes
-- that the right answer anyway: a face-down permanent leaving the battlefield is
-- revealed to all players as it goes.
faceOfWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
faceOfWithLastKnown oid gs = case fmap Object.facing (lookupObject oid gs) of
  Just (Facing.FaceDown state) -> Just (Card.faceDownFace (FaceDownState.listed state))
  _ -> do
    card <- cardOfWithLastKnown oid gs
    Just (resolveFaceFor (lookupLayerOne oid gs) card)

-- CR 603.7: the delayed triggered abilities declared on the PRINTED face `oid`
-- is showing, empty for an id with no face to read -- declaredDelayedAbility's
-- first arm. A copy's are its copiable values' instead (CR 707.2), which
-- PC.delayedAbilities carries.
--
-- Through faceOfWithLastKnown, so a departed permanent's ability is read against
-- the same declarations it carried while it existed (CR 608.2h). The face-up
-- face only, where declaredDelayedAbility falls back to the
-- card's other faces: that fallback is about which face happens to be up as an
-- opcode RUNS, and a zone-functioning question is asked of the face the ability
-- was read off.
--
-- Over EVERY card representing the object (CR 702.140e), which is what lets a
-- delayed ability an under-component declared be found at all. Left-biased, so a
-- name two components both declare resolves to the topmost one's text -- CR
-- 731.2a's tie-break, and unreachable while Parun.CardSpec's D4 dataflow lint
-- keeps a name local to the face that arms it.
delayedAbilitiesOf :: ObjectId.ObjectId -> GameState.GameState -> Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))
delayedAbilitiesOf oid gs = Map.unions (fmap Face.delayedAbilities (facesOfWithLastKnown oid gs))

-- CR 603.7: the text an Effect.ArmDelayedTrigger's or a Parun.Types.WhenSpent's
-- name resolves to, off the SOURCE's own card.
--
-- The face that is up first, which is what every ordinary arm finds, and then the
-- card's other faces. That fallback is Ratchet, Field Medic's: "you may convert
-- Ratchet. When you do, return target artifact card ..." converts the permanent
-- and arms the reflexive in ONE clause (CR 608.2c's written order), so by the
-- time the arm runs the face that declared the ability is no longer the one up.
-- CR 603.7a makes the delayed ability something the RESOLVING ability creates,
-- and CR 603.7c is the same posture from the other end -- a delayed ability
-- survives its object changing characteristics -- so which face the permanent
-- happens to show as the opcode runs is not what says whether the text exists.
-- Letting a turn earlier in the same resolution blank it would be the wrong
-- reading of the rule as well as a trigger that could never fire.
--
-- Parun.CardSpec's D4 dataflow lint is per FACE, so a name is declared on the face
-- that arms it and the fallback cannot pick up somebody else's ability: two faces
-- reusing one name would have to be two arms as well, and the lint's equality is
-- what would catch a card writing one.
--
-- Both arms quantify over EVERY card representing the source (CR 702.140e), so
-- an under-component's declaration is found: delayedAbilitiesOf walks the
-- faces that are up and cardsOfWithLastKnown the cards behind them.
--
-- The PRINTED card's, and so the fallback behind
-- Parun.Engine.Projection.declaredDelayedAbility, which reads the projected
-- text first (CR 707.2).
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

-- CR 603.7a: the delayed ability an arm CARRIES (ArmDelayedTrigger.ability),
-- which a quoted ability's arm does so the text travels with every grant and
-- copy of the quotation (CR 613.1f, CR 707.9a). Nothing for an arm that only
-- names one, and for a carried ability of any other kind, which
-- Parun.AbilitySlotLintSpec rejects.
carriedDelayedAbility :: ArmDelayedTrigger.ArmDelayedTrigger (GrantedAbility.GrantedAbility card) -> Maybe (TriggeredAbility.TriggeredAbility card (GrantedAbility.GrantedAbility card))
carriedDelayedAbility arm = case ArmDelayedTrigger.ability arm of
  Just (GrantedAbility.Triggered ability) -> Just ability
  _ -> Nothing

-- CR 702.140e: the faces of every card representing `oid`, topmost first -- one
-- face for an ordinary object, and a merged permanent's whole stack. The one
-- read that looks past CR 731.2a's topmost component WITHOUT going through the
-- copy snapshot, and CR 603.7 is why: a delayed ability's declaration is card
-- data rather than a characteristic, so no projection carries it and there is
-- nothing but the printings to walk; see #3373.
facesOfWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> [Face.Face Card.Type.Card]
facesOfWithLastKnown oid gs =
  Maybe.maybeToList (faceOfWithLastKnown oid gs)
    <> Maybe.mapMaybe
      (fmap (resolveFaceFor (lookupObject oid gs)) . flip cardOfPrinting gs)
      -- The head is the topmost component, which faceOfWithLastKnown already
      -- answered with -- and answered with CR 708.2's substitution applied,
      -- which this arm does not repeat.
      (drop 1 (Foldable.toList (foldMap mergeComponentsOf (sourceOfWithLastKnown oid gs))))

-- CR 702.140e: every card representing `oid`, topmost first -- what
-- `cardOfWithLastKnown` answers with, widened past CR 731.2a's topmost
-- component for facesOfWithLastKnown's reason. Its reader is
-- declaredDelayedAbility's fallback, which asks the
-- card rather than the face that is up.
cardsOfWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> [Card.Type.Card]
cardsOfWithLastKnown oid gs =
  Maybe.maybeToList (cardOfWithLastKnown oid gs)
    <> Maybe.mapMaybe
      (\x -> cardOfPrinting x gs)
      (drop 1 (Foldable.toList (foldMap mergeComponentsOf (sourceOfWithLastKnown oid gs))))

-- `cardOfWithLastKnown`'s own lookup, stopping at the Source: the live object's
-- first, then the record filed under the id it had while it existed (CR 608.2h).
sourceOfWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe Source.Source
sourceOfWithLastKnown = liveOrLastKnown Object.source LastKnown.source

-- CR 108.3's owner through CR 608.2h: the live object's, else the one its record
-- kept. Read off the object rather than a projected view, since nothing moves
-- ownership. Parun.CountSpec's Daredevil pair drives both arms; PlayerRef.HolderOfBound
-- (The Deck of Many Things' 20 band) is another reader.
ownerWithLastKnown :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
ownerWithLastKnown = liveOrLastKnown Object.owner LastKnown.owner

-- CR 113.7a / 608.2h: `live` of the object while the id names one, else
-- `remembered` of the record filed under it as it left, else Nothing. THE
-- liveness test every last-known reader shares, so the rule cannot mean one
-- thing for keywords and another for control. Parun.DamageSpec's "CR 608.2h a
-- live source reads LIVE, even with a last-known entry filed under its id"
-- proves the guard, and the Ownership Ledger scenario in data/scenarios/count
-- the fallback.
liveOrLastKnown :: (Object.Object -> a) -> (LastKnown.LastKnown -> a) -> ObjectId.ObjectId -> GameState.GameState -> Maybe a
liveOrLastKnown live remembered oid gs = case lookupObject oid gs of
  Just obj -> Just (live obj)
  Nothing -> fmap remembered (Map.lookup oid (Snapshots.lastKnown (GameState.snapshots gs)))

-- CR 113.7a / 608.2h: liveOrLastKnown's writer -- `live` over the object while
-- the id names one, else `remembered` over the record filed as it left, so what
-- is written is what is read back.
overLiveOrLastKnown :: (Object.Object -> Object.Object) -> (LastKnown.LastKnown -> LastKnown.LastKnown) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
overLiveOrLastKnown live remembered oid gs = case lookupObject oid gs of
  Just _ -> gs {GameState.objects = Map.adjust live oid (GameState.objects gs)}
  Nothing -> gs {GameState.snapshots = (GameState.snapshots gs) {Snapshots.lastKnown = Map.adjust remembered oid (Snapshots.lastKnown (GameState.snapshots gs))}}

-- CR 608.2h: this object's last known information, and only when the id names
-- nothing, so a caller falls through to its live reader (liveOrLastKnown).
lastKnownOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe LastKnown.LastKnown
lastKnownOf oid gs = Monad.join (liveOrLastKnown (const Nothing) Just oid gs)

-- CR 107.3m: the value of X announced for the spell that became this object,
-- and 0 for every object no such spell stands behind. Read off the OBJECT, not
-- the projection: an announcement is not a characteristic, so no CR 613 layer
-- can write it, and CR 707.2 copies the value of X only for an object on the
-- stack, so a Clone has none; an entry copy clears it (CR 107.3j,
-- Parun.Engine.Event's AsCopy arm). A source already gone answers
-- from its last known information (CR 113.7a), which is what a legend-rule
-- casualty's own enters trigger reads; the
-- cr-107-3m-a-gadwick-lost-to-the-legend-rule-still-draws-its-x scenario is the
-- proof.
announcedXOf :: ObjectId.ObjectId -> GameState.GameState -> Natural.Type.Natural
announcedXOf oid gs = Maybe.fromMaybe 0 (Monad.join (liveOrLastKnown Object.announcedX LastKnown.announcedX oid gs))

-- CR 708.2 / CR 708.8 over ONE object: write which face it is showing, and give
-- it CR 613.7f's new timestamp -- "a permanent receives a new timestamp each time
-- it turns face up or face down". The primitive BOTH turning-over roads share,
-- Parun.Engine.Resolve's Effect.TurnFaceDown arm and
-- Parun.Engine.Event.Core.performTurnFaceUp, so neither can end up with the write
-- and without the stamp.
--
-- ONE object per call and one stamp per call, unlike turnFaceOver above: rule
-- 613.7f gives the timestamp to the permanent that turned over rather than to the
-- turning-over, and nothing compares two of these stamps the way CR 701.27g
-- compares turnFaceOver's.
--
-- The STAMP is written on the battlefield (CR 110.1) and, for CR 613.7j, on a
-- command-zone card turning face up -- the conspiracy CR 702.106c turns up
-- (Parun.Engine.Conspiracy). The facing is written wherever the object is. The
-- gate keeps any other road from silently restamping a face-down card in exile,
-- whose stamp names its Parun.Types.Pile. The cr-613-7j scenario in
-- data/scenarios/conspiracy/ proves the command-zone stamp.
--
-- CR 613.7k: the stickers on it take new timestamps right after its own.
-- Parun.StickerSpec's "a turned-up permanent's name sticker restamps after an
-- earlier Witness Protection" proves it.
turnFacing :: Facing.Facing -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
turnFacing facing oid gs =
  let (ts, stamped) = freshTimestamp gs
      restamps = Set.member oid (GameState.battlefield gs) || (Set.member oid (GameState.command gs) && facing == Facing.FaceUp)
      next = if restamps then stamped else gs
      adjust o = (withFacing facing o) {Object.timestamp = if restamps then ts else Object.timestamp o}
      turned = (unstashStoredCopies oid next) {GameState.objects = Map.adjust adjust oid (GameState.objects next)}
   in if restamps then restampStickers oid turned else turned

-- CR 731.2f: `object` showing `facing`, and for a merged permanent
-- every component with it -- "if a merged permanent is turned face down, each
-- face-up component that represents it is turned face down", and face up the
-- same way. Parun.MutateSpec's "CR 731.2i a merged permanent that was face down
-- transforms once turned face up" proves the face-up half.
--
-- A component turned face up gives the pile its abilities from then on
-- (Binding.unstashMergeCopy). data/scenarios/mutate's "CR 708.2 a face-down
-- component gives its face-up pile none of its card's abilities" proves it,
-- turning its pile down and back up.
withFacing :: Facing.Facing -> Object.Object -> Object.Object
withFacing facing object = case Object.source object of
  Source.OfMerge components ->
    object
      { Object.facing = facing,
        Object.source = Source.OfMerge (fmap (\shown -> shown {ShownComponent.facing = facing}) components),
        Object.bindings = Binding.unstashMergeCopy (Object.bindings object)
      }
  _ -> object {Object.facing = facing}

-- CR 712.13 / 713.7 / 731.2j: the permanent is represented by a double-faced
-- card or token or by meld cards, or is merged with such a component, so it
-- can't be turned face down. Read off the cards (cardOf, componentsOf), never the
-- projection -- turnsTo's footing, and CR 701.27d's Example is why: a Clone
-- copying a double-faced permanent is one-faced.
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

-- CR 701.27a over ONE object: "turn it over so that its other face is up", or
-- leave the map exactly as it was. The primitive BOTH transform paths share --
-- Parun.Engine.Resolve's CR 701.27a opcode, which adds CR 701.27g's already-turned
-- gate on top, and Parun.Engine.Daytime's CR 702.145c/f sweep, which has no such
-- gate because that rule turns a permanent over from a STATIC ability rather than
-- from an ability on the stack.
--
-- ONE FIELD, in place (for a merged permanent its components' faces and its
-- merge stamps, for a double-faced token copy its stamps, `turnedObject`
-- below), because CR 712.15 says the permanent is not a new object:
-- "when a double-faced permanent transforms or converts, it doesn't become a new
-- object. Any effects that applied to that permanent will continue to apply to
-- it." So no id is minted and damage, counters and attachments ride through
-- untouched. CR 400.7 is the negative half of the same claim: this is not a zone
-- change, so nothing mints an incarnation.
--
-- The TIMESTAMP is the one thing that does not ride through: CR 613.7g gives a
-- double-faced permanent a new one each time it transforms or converts. Rule
-- 712.15 does not deny it -- turnFacing above restamps without minting an object
-- either, which is CR 613.7f.
--
-- TWO stamps, and they answer different questions. Object.turnedOverAt takes
-- `now`, supplied by the caller so that a caller turning SEVERAL permanents over
-- at once -- CR 608.2f for one Moonmist, CR 702.145c for one nightfall -- gives
-- them all the same one, CR 701.27g's comparison against a resolving ability
-- being unable to tell simultaneous victims apart. Object.timestamp takes a fresh
-- one PER PERMANENT, because CR 613.7g stamps the permanent rather than the
-- turning-over and Parun.Engine.Projection's abilityRemovalAfter rests on two
-- objects never sharing a timestamp.
--
-- CR 613.7m's APNAP order over the permanents one instruction restamps at once is
-- the CALLER's: every road hands the ids to Parun.Engine.Restamp.order first, and
-- this fold takes them in that order.
--
-- Reads the object's OWN card (cardOf), never a projected one, which is the
-- footing Object.face is stored on: CR 701.27d's first Example turns on a Clone
-- being a one-faced card whatever it copied, and that is the same read.
--
-- CR 613.7k: the stickers on it take new timestamps right after its own. A
-- regression fence: no test transforms a stickered permanent.
--
-- A MERGED permanent takes neither: CR 613.7g stamps a double-faced permanent,
-- and CR 731.2i says a merged permanent is not one (`takesTurnStamp`).
turnFaceOver :: Timestamp.Timestamp -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
turnFaceOver now oid gs = case turnsTo oid gs of
  Just turned
    | takesTurnStamp oid gs ->
        let (ts, stamped) = freshTimestamp gs
         in restampStickers oid stamped {GameState.objects = Map.insert oid turned {Object.turnedOverAt = Just now, Object.timestamp = ts} (GameState.objects stamped)}
    | otherwise -> (turnStoredCopies oid gs) {GameState.objects = Map.insert oid turned {Object.turnedOverAt = Just now} (GameState.objects gs)}
  Nothing -> gs

-- CR 613.7g: does turning this permanent over give it a new timestamp? Every
-- double-faced permanent's does, and a merged permanent's does not, CR 731.2i
-- saying it is not one. Parun.MutateSpec's "CR 731.2i each double-faced
-- component of a merged permanent turns over on its own" proves it.
takesTurnStamp :: ObjectId.ObjectId -> GameState.GameState -> Bool
takesTurnStamp oid gs = case fmap Object.source (lookupObject oid gs) of
  Just (Source.OfMerge _) -> False
  _ -> True

-- `turnFaceOver`'s write as a counterfactual board, with no battlefield gate and
-- no stamp: this object with its double-faced card turned over, or the board
-- unchanged. Parun.Engine.Event.Merge.merge's CR 731.2i reading asks it of both sides.
--
-- Asked of the object FACE UP, the posture of the layer-1a read it feeds
-- (Parun.Engine.Projection.View.copiableCharacteristicsFaceUp): a face-down
-- merge target turns face up, every component with it, before it can transform
-- (CR 731.2f), so CR 712.12a's refusal in `turnedObject` is not this reading's.
-- Parun.MutateSpec's "CR 731.2i a merged permanent that was face down transforms
-- once turned face up" proves it. A face-up pile's face-down component stays
-- face down here and does not turn (`componentTurnsTo`); a target merged UNDER
-- a face-up card stays face down too, which Parun.Engine.Event.Merge.merge asks
-- without this reading.
withFaceTurned :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
withFaceTurned oid gs =
  let up = gs {GameState.objects = Map.adjust (\o -> if Facing.isFaceDown (Object.facing o) then withFacing Facing.FaceUp o else o) oid (GameState.objects gs)}
   in case lookupObject oid up >>= \object -> turnedObject object up of
        Just turned -> (turnStoredCopies oid up) {GameState.objects = Map.insert oid turned (GameState.objects up)}
        Nothing -> up

-- CR 731.2i under a stored copy row: a merge applied over the row turns with
-- the permanent, so each row covering `oid` that carries a turned reading
-- swaps it in, `Binding.turnCopy`'s swap one carrier over. Only a merge
-- writes that reading (Parun.Engine.Event.Merge.merge), on a row carved out for its
-- permanent alone, so no other object's row is touched.
turnStoredCopies :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
turnStoredCopies oid gs =
  let turn row = case ActiveCopy.turned row of
        Just turned | copyCovers gs oid row -> row {ActiveCopy.snapshot = turned, ActiveCopy.turned = Just (ActiveCopy.snapshot row)}
        _ -> row
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.copyEffects = fmap turn (StoredEffects.copyEffects (GameState.stored gs))}}

-- CR 731.2f under a stored copy row: a merge applied over the row turns its
-- face-down components up with the permanent, so each row covering `oid` that
-- carries a face-up reading swaps it in, `Binding.unstashMergeCopy`'s swap one
-- carrier over, the turned reading with it for that function's reason. Only a
-- merge writes that reading (Parun.Engine.Event.Merge.merge), on a row carved out for
-- its permanent alone. data/scenarios/mutate's "CR 731.2f a pile under
-- Mirrorweave's copy gains its face-down component's abilities on its turn"
-- proves it.
unstashStoredCopies :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
unstashStoredCopies oid gs =
  let unstash row = case ActiveCopy.up row of
        Just up | copyCovers gs oid row -> row {ActiveCopy.snapshot = up, ActiveCopy.turned = Nothing, ActiveCopy.up = Nothing}
        _ -> row
   in gs {GameState.stored = (GameState.stored gs) {StoredEffects.copyEffects = fmap unstash (StoredEffects.copyEffects (GameState.stored gs))}}

-- CR 710.2 over ONE object: set its flipped status, or leave the map exactly as
-- it was. `flipsOver` below is the whole membership question, asked rather than
-- repeated here so that a caller sweeping a batch can tell which of its victims
-- will actually flip.
--
-- ONE FIELD, in place, and no new object: CR 110.5 makes flipping a change of
-- status, and CR 110.5c has a permanent retain its status until something changes
-- it. Nothing else moves -- no timestamp, unlike `turnFaceOver` above, because CR
-- 613.7 grants a new one for turning face up or down (613.7f) and for
-- transforming or converting (613.7g) and names no rule for flipping.
--
-- IDEMPOTENT, which is CR 710.4's one-way process said as an assignment: flipping
-- an already-flipped permanent writes the value it already had.
flipPermanent :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
flipPermanent oid gs
  | flipsOver oid gs = withFlipped True oid gs
  | otherwise = gs

-- | CR 710.2 asked rather than performed: may this permanent flip? `flipPermanent`
-- above is the only performer and asks this, so the ways nothing happens are
-- stated once, and none of them is an error:
--
--   * the id names nothing on the BATTLEFIELD. CR 710.1b uses the alternative
--     characteristics "only if the permanent is on the battlefield", and CR
--     110.5d gives only permanents status at all.
--   * its copiable values include no flip card's alternative half
--     (`hasFlipHalf` below) -- Card.flippedFace's refusal, read off a LAYOUT.
--
-- A layout classification and never which card it is, `turnsTo` above's posture:
-- the closed half asks whether the object has a second set of characteristics CR
-- 710.1b reaches, and the card data carries the ability that asks for the flip.
--
-- Off the COPIABLE values and not the printed card, which is CR 707.3: a copy's
-- values are the copied information "as modified by the copy's status", and CR
-- 110.5c's Example flips a Dimir Doppelganger that became a copy of Jushi
-- Apprentice. The flip scenario "CR 707.3 a Clone of Akki Lavarunner flips into
-- Tok-Tok, and a Clone of that is Akki" proves it. A merged permanent answers off
-- the flipped reading its merge stamped, which folds every component's (CR
-- 731.2h), so a flip card merged UNDER another component counts too -- proved by
-- the mutate scenario "CR 731.2h a merged permanent flips for a flip component that
-- is not its topmost one".
flipsOver :: ObjectId.ObjectId -> GameState.GameState -> Bool
flipsOver oid gs = Set.member oid (GameState.battlefield gs) && hasFlipHalf oid gs

-- | CR 613.1a / 611.2: the copiable values a STORED copy effect (Mirrorweave's
-- "until end of turn") is giving this object -- Nothing where no row covers it.
-- The half of layer 1a a stamp cannot hold, since only a row carries the expiry
-- Parun.Engine.Expiry ends it by; the stamp underneath is what the object reverts
-- to once the row is swept.
--
-- The LATEST row wins (CR 613.7), because a copy effect REPLACES copiable values
-- rather than adding to them -- so nothing below the newest one is observable
-- while it stands, and a row that ends first reveals an older one still running.
-- A row still covering an object always outranks that object's stamp, since
-- `supersedeStoredCopies` below takes the object out of every row as a later
-- stamp is written, and a merge re-reads each row it keeps with the merge
-- applied over it (Parun.Engine.Event.Merge.merge).
--
-- HERE rather than beside its main caller
-- (Parun.Engine.Projection.View.stampedSnapshotOf) so that `hasFlipHalf` below
-- answers the same question the projection does, both through
-- `storedLayerOneOf`. The readers of Binding.copyOf
-- that hold an Object and no GameState -- copiableOf and resolveFaceFor's
-- arms -- reach it through `lookupLayerOne` below.
storedCopyOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PC.ProjectedCharacteristics
storedCopyOf oid = fmap ActiveCopy.snapshot . latestStoredCopy oid

-- CR 707.2: `face` with the spell abilities and type line of the stored copy
-- row covering the spell `oid` laid over it, and `face` itself where no row
-- covers it. The face a card that is a Missile is cast as
-- (Parun.Engine.Cast.proposedFace) and, once Parun.Engine.Cast.followCopyIntoSpell
-- has carried the row onto the spell, resolved as.
storedCopyFace :: ObjectId.ObjectId -> GameState.GameState -> Face.Face Card.Type.Card -> Face.Face Card.Type.Card
storedCopyFace oid gs face = case storedCopyOf oid gs of
  Nothing -> face
  Just copied -> face {Face.spell = PC.spell copied, Face.typeLine = TypeLine.MkTypeLine (PC.supertypes copied) (PC.cardTypes copied) (Subtype.Engine.inPrintedOrder copied)}

-- The row `storedCopyOf` reads: the latest stored copy effect covering the
-- object (CR 613.7).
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

-- | CR 607.5: the acquisition of the abilities layer 1a leaves this object --
-- the latest stored copy effect covering it, `storedCopyOf`'s row, named by its
-- timestamp, and otherwise the one its copy binding records (Object.acquisition),
-- through CR 608.2h's last known information. Own for an id naming no object
-- and no last known information.
--
-- Another object's text box on it (CR 612.5) came with the exchange, by its
-- timestamp. The scenario
-- data/scenarios/projection/cr-607-5-a-kicked-ardent-soldier-with-skizzik-s-text-is-sacrificed.json
-- proves it. One an exchange gave back keeps the acquisition it was taken with,
-- whatever copy effect lies under it (CR 613.1); the scenario
-- data/scenarios/projection/cr-607-5-a-kicked-skizzik-given-its-own-text-back-under-cytoshape-is-still-kicked.json
-- proves it. An object that has left keeps the one it left with (CR 608.2h);
-- cr-607-5-a-dead-hoarding-dragon-given-its-own-text-back-under-cytoshape-returns-its-artifact
-- beside it proves that.
acquisitionOf :: ObjectId.ObjectId -> GameState.GameState -> Acquisition.Acquisition
acquisitionOf oid gs = case lookupObject oid gs of
  Nothing -> maybe Acquisition.Own LastKnown.acquisition (lastKnownOf oid gs)
  Just obj -> case textBoxOn oid gs of
    Just (moved, box)
      | TextBox.holder box == oid -> TextBox.acquisition box
      | otherwise -> Acquisition.Copied moved
    Nothing -> maybe (Object.acquisition obj) (Acquisition.Copied . copyRowTimestamp gs) (latestStoredCopy oid gs)

-- CR 612.5: the text box the latest exchange put on `oid` (CR 613.7), as that
-- exchange took it, with the exchange's timestamp; Nothing where none did.
-- Stored effects alone, which keeps this PROJECTION-FREE for
-- Parun.Engine.Projection.View's ability-list readers, whose lists are gathered
-- from the copiable characteristics rather than read off the layer-3 fold.
textBoxOn :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Timestamp.Timestamp, TextBox.TextBox)
textBoxOn oid gs =
  let putOn eff = case ContinuousEffect.affected eff of
        Affected.TheseObjects pair | Set.member oid pair -> fmap ((,) (ContinuousEffect.timestamp eff)) (Map.lookup oid =<< ContinuousEffect.textBoxes eff)
        _ -> Nothing
      later a b = if fst b > fst a then b else a
   in case Maybe.mapMaybe putOn (StoredEffects.continuousEffects (GameState.stored gs)) of
        [] -> Nothing
        first : rest -> Just (Foldable.foldl' later first rest)

-- CR 612.5: the timestamp of the latest exchange that put another object's text
-- box on `oid`, and Nothing where it carries its own.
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
-- `oid`. For an ability reading its own source, the one it froze as it went
-- on the stack (Parun.Types.TriggeredAbilitySource,
-- Parun.Types.ActivatedAbilitySource), since it stays linked to the abilities it
-- came with whatever that source has since become; for a replacement's effects
-- run as their source (Scratch.replacementAcquisitions), the one it had as they
-- began, for the same reason; otherwise the one `oid` has now (acquisitionOf).
readingAcquisition :: ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> Acquisition.Acquisition
readingAcquisition resolving source gs oid
  | oid == source, Just frozen <- frozenAcquisition . Object.source =<< lookupObject resolving gs = frozen
  | oid == source, resolving == source, Just applying <- Map.lookup source (Scratch.replacementAcquisitions (GameState.scratch gs)) = applying
  | otherwise = acquisitionOf oid gs

-- | CR 607.5: the acquisition an ability on the stack froze as it went there,
-- off its Parun.Types.Source; Nothing for a spell or an inherent trigger, which
-- no acquisition of an object's abilities carries.
frozenAcquisition :: Source.Source -> Maybe Acquisition.Acquisition
frozenAcquisition source = case source of
  Source.OfTrigger triggered -> Just (TriggeredAbilitySource.acquisition triggered)
  Source.OfAbility activated -> Just (ActivatedAbilitySource.acquisition activated)
  _ -> Nothing

-- | CR 607.5: the results stored on this object for the abilities acquired as
-- `acquisition` (Object.storedResults).
storedResultsUnder :: Acquisition.Acquisition -> Object.Object -> Map.Map StoredResult.StoredResult Natural.Type.Natural
storedResultsUnder acquisition = Map.findWithDefault Map.empty acquisition . Object.storedResults

-- | CR 607.2e / 607.5: what this object's abilities acquired as `acquisition`
-- noted (GameState.notes), Nothing where they noted nothing (CR 607.5a).
noteUnder :: Acquisition.Acquisition -> ObjectId.ObjectId -> GameState.GameState -> Maybe Noted.Noted
noteUnder acquisition oid gs = Map.lookup acquisition =<< Map.lookup oid (GameState.notes gs)

-- CR 613.1a: the object as layer 1a leaves it -- `storedCopyOf`'s row laid into
-- its copy binding, and the object itself where no row covers it. For the
-- readers that hold an Object and no GameState, so a creature Mirrorweave made a
-- copy of a Room has that Room's halves (CR 709.5b) rather than its own card's.
-- A read only, never written back: Parun.Engine.Expiry ends the copy by sweeping
-- the row. Parun.RoomSpec's "CR 709.5b a creature Mirrorweave makes a copy of an
-- animated Room has its halves" proves it.
lookupLayerOne :: ObjectId.ObjectId -> GameState.GameState -> Maybe Object.Object
lookupLayerOne oid gs = (\obj -> Maybe.fromMaybe obj (storedLayerOneOf oid gs obj)) <$> lookupObject oid gs

-- `lookupLayerOne` for a caller already holding the object `oid` names, and
-- Nothing where no row covers it. A Maybe rather than the object itself, so
-- that GHC's CPR never rebuilds the whole record at a caller.
storedLayerOneOf :: ObjectId.ObjectId -> GameState.GameState -> Object.Object -> Maybe Object.Object
storedLayerOneOf oid gs obj = fmap (\stored -> obj {Object.bindings = Binding.setCopy stored (Object.bindings obj)}) (storedCopyOf oid gs)

-- CR 613.7: a copy effect stamped now is later than every stored row covering
-- these objects, and a copy effect replaces copiable values rather than adding
-- to them, so no such row is observable on them again. Taken out of each row's
-- coverage rather than ordered at the read, because a stamp carries no
-- timestamp; the rows stand for whatever else they cover. A row following its
-- source's host notes the source's timestamp beside the object, so the row
-- covers it again once a re-attachment restamps the source (CR 613.7e). A
-- row covering one attachment is dropped, its timestamp being fixed:
-- data/scenarios/mutate's "a copy effect made after a merge onto Metamorphic
-- Alteration's copy outranks both" proves it.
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
-- alternative half? Its copy snapshot's answer when it has one -- the flipped
-- reading it nests as PC.flipped, a merge's (CR 731.2h) or a copy's -- and its
-- printed card's otherwise (faceUpCopiable). A copy of anything else has none
-- whatever card is printed underneath it, and a stored copy effect's row
-- replaces the merge's stamp, flipped reading and all (Binding.setCopy):
--
-- data/scenarios/mutate/cr-707-3-mirrorweave-makes-a-flipped-merged-permanent-a-copy-of-a-creature-with-.json
-- proves it.
--
-- Every zone, since Parun.Engine.Event's copiedSnapshot asks it of a card a copy
-- effect reads in a graveyard.
hasFlipHalf :: ObjectId.ObjectId -> GameState.GameState -> Bool
hasFlipHalf oid gs =
  let flipHalf = copiableOf (Monad.void . PC.flipped) (Monad.void . Card.flippedFace)
   in Maybe.isJust (faceUpCopiable flipHalf oid gs)

-- CR 110.5: this board with `oid`'s flipped status set to `status`, and no other
-- change. `flipPermanent`'s write, and the counterfactual board
-- Parun.Engine.Event.Copy.copiedSnapshot and
-- Parun.Engine.Projection.View.copiableCharacteristicsFlipped read off.
withFlipped :: Bool -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
withFlipped status oid gs = gs {GameState.objects = Map.adjust (\o -> o {Object.flipped = status}) oid (GameState.objects gs)}

-- | CR 701.27a asked rather than performed: this permanent as it WOULD be once
-- turned over, or Nothing where the turn is declined. `turnFaceOver` above is
-- the only performer and asks this, so the five ways nothing happens are stated
-- once, and none of them is an error:
--
--   * the id names nothing on the BATTLEFIELD. CR 701.27a transforms a
--     PERMANENT, which CR 110.1 makes an object on the battlefield.
--   * the id names nothing at all, or nothing with a card behind it (CR 405.1).
--   * Card.turnedOver declines -- CR 701.27d's card that is not double-faced,
--     CR 701.27e's instant or sorcery face -- for the card, or for every
--     component of a merged permanent (CR 731.2i).
--   * CR 713.1c / 712.7: the permanent is melded, and so neither transformable
--     nor convertible.
--   * CR 712.12a: the permanent is face down.
--
-- Read ahead of the act by every road that restamps a batch, which must know
-- which of the ids it swept will actually take a CR 613.7m stamp before it asks
-- their controller to order them (Parun.Engine.Restamp.order): a permanent that
-- declines the turn takes no stamp and so is no part of that choice.
turnsTo :: ObjectId.ObjectId -> GameState.GameState -> Maybe Object.Object
turnsTo oid gs
  | not (Set.member oid (GameState.battlefield gs)) = Nothing
  | otherwise = lookupObject oid gs >>= \object -> turnedObject object gs

-- `turnsTo` without its battlefield gate: this object with its double-faced card
-- turned over, its Object.face naming the face it would show.
--
-- CR 731.2i for a merged permanent: "transforming or converting that permanent
-- causes each of those double-faced components to turn so that its other face
-- is up", so each component turns from the face IT shows, the pile turns if any
-- component does, and the merge's turned reading becomes the current one
-- (Binding.turnCopy), since its characteristics come off that stamp.
-- Parun.MutateSpec's "CR 731.2i each double-faced component of a merged
-- permanent turns over on its own" proves it.
--
-- CR 707.8a / 707.10g for a double-faced token copy or a copy of a double-faced
-- spell: its other face's values, stamped as it was created
-- (Parun.Engine.Event.Copy.copiedToken), become the current ones the same way.
-- data/scenarios'
-- reflection-of-kiki-jiki-copy-of-enduring-angel-transforms-into-angelic-enforcer
-- proves it.
turnedObject :: Object.Object -> GameState.GameState -> Maybe Object.Object
turnedObject object gs
  -- CR 713.1c: "Meld cards cannot be transformed or converted. Any
  -- instructions to do so are ignored", and CR 712.7 says it from the
  -- permanent's side. Asked of the OBJECT here, where
  -- Parun.Engine.Card.turnedOver asks it of a meld CARD: a melded permanent's
  -- own card is the interned combined face (CR 713.5c), whose layout says
  -- nothing about the pair it came from, so the cards representing it are the
  -- only thing left that does.
  --
  -- Here rather than in Parun.Engine.Resolve's gathering because this is what
  -- the one writer every road reaches asks: Parun.Engine.Daytime's CR
  -- 702.145c/f sweep comes straight here, and a melded permanent whose
  -- combined face printed nightbound would otherwise turn over that way. CR
  -- 701.28a's convert is a third road and needs nothing of its own -- it
  -- shares Parun.Engine.Resolve's turnPermanentsOver with Transform, so CR
  -- 701.28g's "can't transform" also can't convert is this same guard.
  --
  -- OVER-DETERMINED on every board Magic can reach: no printed meld pair
  -- combines into a double-faced card, so Card.turnedOver would decline the
  -- one-faced combined face anyway. What separates the two readings is
  -- Parun.MeldSpec's "CR 713.1c a melded permanent refuses the turn its own
  -- card would allow", which melds into a double-faced card -- card data the
  -- opcode carries -- so that this guard is the only thing refusing.
  | not (Seq.null (meldComponentsOf (Object.source object))) = Nothing
  -- CR 712.12a: "while face down, a double-faced permanent can't transform or
  -- convert", and a face-down merged permanent's components are face down with
  -- it (CR 731.2f). data/scenarios/transform/cr-712-12a-moonmist-does-not-transform-a-face-down-thallid-that-maskwood-nexus-made-a-human.json
  -- proves it.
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
-- its printed card, `turnsTo`'s footing. Nothing for a melded component, which
-- CR 713.1c keeps from turning -- a regression fence, since no printed combined
-- face is double-faced.
--
-- Nothing for a face-down component, which CR 712.12a keeps from turning under
-- a face-up topmost one (CR 731.2e).
-- data/scenarios/mutate/cr-712-12a-moonmist-does-not-turn-a-face-down-component-of-a-face-up-pile-cr-701.json
-- proves it.
componentTurnsTo :: ShownComponent.ShownComponent -> GameState.GameState -> Maybe CardName.CardName
componentTurnsTo shown gs = case ShownComponent.component shown of
  _ | Facing.isFaceDown (ShownComponent.facing shown) -> Nothing
  MergeComponent.OfMeld _ -> Nothing
  component -> cardOfSource gs (Just (sourceOfComponent component)) >>= Card.turnedOver (ShownComponent.face shown)

-- The face this object shows, by name: Object.face, and for a merged permanent
-- its topmost component's (CR 731.2a), each component keeping its own (CR
-- 731.2i).
shownFace :: Object.Object -> Maybe CardName.CardName
shownFace object = case Object.source object of
  Source.OfMerge components -> ShownComponent.face (NonEmpty.head components)
  _ -> Object.face object

-- Every face this object shows, top to bottom: `shownFace`'s one, or a merged
-- permanent's one per component.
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
          MergeComponent.OfMeld _ -> Nothing
          component -> fmap ((,) (ShownComponent.face shown)) (Monad.mfilter Card.isDoubleFaced (cardOfSource gs (Just (sourceOfComponent component))))
     in Maybe.listToMaybe (Maybe.mapMaybe doubleFaced (NonEmpty.toList components))
  source -> fmap ((,) (Object.face object)) (cardOfSource gs (Just source))

-- CR 701.27a over a swept set, from the other side: which of these ids ACTUALLY
-- turned over. `turnFaceOver` above declines six ways -- an id naming nothing on
-- the battlefield, no card behind it, CR 701.27d's card that is not double-faced,
-- CR 701.27e's instant or sorcery face, CR 713.1c's melded permanent, CR
-- 712.12a's face-down one -- and
-- Parun.Engine.Resolve's `turnOver` adds CR 701.27g and CR 702.145b on top. A
-- turn that did not happen is not an event, so both roads read the answer here
-- rather than each keeping its own list, and neither can come to disagree with
-- the write about what turned.
--
-- The faces shown are the whole comparison because they are the whole write
-- (`shownFaces`); an id absent from both maps compares equal and so is not
-- reported.
facesTurned :: Map.Map ObjectId.ObjectId Object.Object -> Map.Map ObjectId.ObjectId Object.Object -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
facesTurned before after =
  let faceIn objects oid = fmap shownFaces (Map.lookup oid objects)
   in filter (\oid -> faceIn before oid /= faceIn after oid)

-- CR 712.8: is this object showing the FRONT face of its card? The question CR
-- 702.145c asks of a daybound permanent, CR 702.145f asks (inverted) of a
-- nightbound one, and CR 701.27h asks (inverted, beside a battlefield conjunct)
-- of a "transformed permanent".
--
-- Nothing in Object.face IS the front face, not an unknown one: CR 712.8 casts a
-- double-faced spell with its front face up by default, so a permanent nothing
-- has singled a face out for is showing its front, and resolveFace above answers
-- with the layout's own view for the same reason. Card.faces is a NonEmpty, so
-- the head is total and a card with no front face cannot arise.
--
-- An object with no card behind it (CR 405.1: an ability on the stack) answers
-- True as well, which is the same answer as "nothing has turned it over" and is
-- what both callers want. Parun.Engine.Daytime asks this of battlefield
-- permanents, where CR 110.1 leaves no such object, and reads it beside a
-- keyword test that such an object fails anyway;
-- Parun.Engine.Projection.View.viewOfCharacteristics reads it beside a battlefield
-- conjunct of its own, so CR 701.27h answers False for such an object either
-- way.
--
-- The face is `frontFaceQuestion`'s, so a merged permanent answers for its
-- topmost double-faced component and not its topmost one
-- (docs/decisions/which-component-of-a-merged-permanent-answers-for-day-and-night.md).
-- Proved by the mutate scenario
-- "CR 731.2i/702.145c a Cubwarden over a nightbound Werewolf turns with the day
-- and back with the night".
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
-- represented by one card. Parun.Engine.Projection.View's Filter.transformed
-- says what proves each conjunct.
isTransformedPermanent :: ObjectId.ObjectId -> GameState.GameState -> Bool
isTransformedPermanent oid gs =
  Set.member oid (GameState.battlefield gs)
    && not (isFrontFaceUp oid gs)
    && maybe True (Seq.null . componentsOf . Object.source) (lookupObject oid gs)

-- CR 712.11a: did this permanent, just arrived, "enter transformed"? `chosen` is
-- the face it brought without being told to enter transformed: a modal
-- double-faced card showing that one did not (CR 712.9, 712.10).
-- docs/decisions/which-permanents-enter-transformed.md. The scenarios
-- corruption-of-towashi-ignores-a-modal-double-faced-permanent-played-or-cast-back-face-up
-- and corruption-of-towashi-draws-for-a-modal-double-faced-card-returned-transformed
-- prove both ways.
entersTransformed :: Maybe CardName.CardName -> ObjectId.ObjectId -> GameState.GameState -> Bool
entersTransformed chosen oid gs =
  let modal = fmap Card.Type.layout (cardOf oid gs) == Just Layout.ModalDoubleFaced
      showing = Object.face =<< lookupObject oid gs
   in isTransformedPermanent oid gs && not (modal && showing == chosen)

-- CR 112.1: a spell is a card on the stack. Asks the object's zone AND its KIND
-- (its Source) -- a classification, never the card's identity.
isSpell :: ObjectId.ObjectId -> GameState.GameState -> Bool
isSpell oid gs = case lookupObject oid gs of
  Nothing -> False
  Just obj ->
    Object.zone obj == Zone.Stack && case Object.source obj of
      Source.OfCard _ -> True
      -- CR 701.42a puts a melded permanent onto the BATTLEFIELD, so it is never a
      -- card on the stack; the zone conjunct above already answers False for it.
      Source.OfMeld _ -> False
      -- CR 731.2 merges an object INTO a permanent, so a merged permanent is
      -- never on the stack either; the zone conjunct answers False for it too.
      Source.OfMerge _ -> False
      Source.OfToken _ -> False
      Source.OfAbility _ -> False
      Source.OfTrigger _ -> False
      Source.OfEmblem _ -> False
      -- CR 112.1a: "a copy of a spell is also a spell, even if it has no card
      -- associated with it" -- the sentence rule 112.1's card-on-the-stack
      -- definition would otherwise exclude. What makes a Counterspell able to
      -- counter one, and a Twincast able to copy it again.
      Source.OfSpellCopy _ -> True
      -- CR 723.3c calls it one: "that permanent loses the prepared designation at
      -- the time the SPELL becomes cast". So a cast prepare copy is a spell for
      -- the same reason CR 112.1a's copy of a spell is -- rule 112.1's
      -- card-on-the-stack definition would exclude both -- and a Counterspell
      -- reaches it.
      Source.OfCardCopy _ -> True
      Source.OfInherentTrigger _ -> False

-- CR 113.9: is this object an activated or triggered ability on the stack? The
-- SIBLING of isSpell above and never its complement, asking the same two
-- things: the object's zone and its KIND, never the card's identity.
--
-- The two together are what countering needs: an effect that counters only
-- spells must not reach an ability, and one that counters abilities must not
-- reach a spell. Parun.Engine.Event.Counterspell.counter branches on this to choose between
-- CR 701.6a's graveyard for a spell and its bare removal from the stack for an
-- ability.
--
-- CR 726.2's sourceless inherent monarch triggers are triggered abilities all
-- the same, so a Stifle may counter one. An emblem stays in the command zone
-- (CR 114.1 / 114.4) and a token is never on the stack, so both answer False
-- whatever zone they are found in; CR 112.1a's copy of a spell is a SPELL, and
-- answers with them above.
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
      -- CR 112.1a puts it with the spells above, which is where isSpell answers
      -- for it: the two are not complements, and a copy of a spell is no more an
      -- ability than the spell it copies.
      Source.OfSpellCopy _ -> False
      Source.OfCardCopy _ -> False
      Source.OfInherentTrigger _ -> True

-- CR 113.3b: is this object an ACTIVATED ability on the stack? isAbility above
-- narrowed to one of CR 113.3's two kinds, asking the same two things and in the
-- same way -- the object's zone and its KIND, never the card's identity -- so a
-- card that says "target activated ability" (Squelch) reaches what a card that
-- says "activated or triggered ability" (Stifle) reaches half of.
--
-- CR 605.3b keeps a mana ability off the stack entirely, so no mana ability is
-- ever a candidate here; see Parun.Types.Pool.Abilities.
--
-- Answered as the ability's facts (Nothing for anything that is not an
-- activated ability on the stack), off the ability the stack object was put
-- there under: Chandra's Regulator's "a loyalty ability", Frenzied Raider's "a
-- boast ability". CR 605.3b makes it a non-mana ability.
activatedAbilityFacts :: ObjectId.ObjectId -> GameState.GameState -> Maybe AbilityFacts.AbilityFacts
activatedAbilityFacts oid gs = case lookupObject oid gs of
  Nothing -> Nothing
  Just obj
    | Object.zone obj /= Zone.Stack -> Nothing
    | otherwise -> case Object.source obj of
        Source.OfAbility activated -> Just (abilityFacts AbilityKind.NonManaAbility (Just (ActivatedAbilitySource.ability activated)))
        -- CR 113.3c's kind, which isAbility above keeps and this one does not. The
        -- inherent one is a triggered ability all the same (CR 726.2), sourceless or
        -- not.
        Source.OfTrigger _ -> Nothing
        Source.OfInherentTrigger _ -> Nothing
        Source.OfCard _ -> Nothing
        Source.OfMeld _ -> Nothing
        Source.OfMerge _ -> Nothing
        Source.OfToken _ -> Nothing
        Source.OfEmblem _ -> Nothing
        Source.OfSpellCopy _ -> Nothing
        Source.OfCardCopy _ -> Nothing

-- What Parun.Types.ActivationCriteria asks of an activated ability, given CR
-- 605.1a's side of it: its stamp, its name, and CR 606.2's side read off its
-- PRINTED cost for Parun.Engine.Loyalty.loyaltyKindOf's reason. Nothing is CR
-- 305.6's intrinsic mana route, no printed ability: unstamped, unnamed, no
-- loyalty ability, and {T} in its cost.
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

-- CR 601.2h via 602.2b: the activation with what its payment bound: the life
-- (CR 119.4) and every permanent sacrificed.
activationPaidFor :: Map.Map SlotName.SlotName Binding.Type.Binding -> AbilityWasActivated.AbilityWasActivated -> AbilityWasActivated.AbilityWasActivated
activationPaidFor paid activation =
  let taken slot = foldMap (Set.fromList . Maybe.mapMaybe Recipient.objectOf . Set.toList) (Map.lookup slot (Binding.targetsOf paid))
   in activation
        { AbilityWasActivated.lifePaid = Maybe.fromMaybe 0 (Binding.amountOf Binding.lifePaid paid),
          AbilityWasActivated.sacrificed = Set.union (taken Binding.sacrificedPermanent) (taken Binding.sacrificedBeside)
        }

-- | Every ProhibitedCost reaching a printed activation cost with or without
-- {T} (Filter.reachesTapping), AbilityFacts.costs.
costsReaching :: Bool -> Set.Set ProhibitedCost.ProhibitedCost
costsReaching tapping = Set.fromList (filter (\reach -> Filter.reachesTapping reach tapping) [minBound .. maxBound])

-- CR 602.2b: the mana in the activation cost of the activated ability on the
-- stack `oid` names, read off its Source as activatedAbilityFacts reads its facts.
-- Nothing for every other object, and for a cost with no mana.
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
-- of the event they substitute for (Scratch.substituting), so The Darkness
-- Crystal's gain in place of a death Wrath of God causes is Wrath of God's, and
-- Phial of Galadriel's draws in place of a cycling draw the cycling ability's.
-- See
-- docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md.
gainOrDrawCause :: GameState.GameState -> Maybe Cause.Cause
gainOrDrawCause gs =
  let substituted = do
        causing <- Scratch.causing (GameState.scratch gs)
        Map.lookup (Cause.source causing) (Scratch.substituting (GameState.scratch gs))
   in Foldable.asum [substituted, instructionCause gs]

-- CR 112.1 / 113.3b / 113.3c: which of CR 115.1's three kinds a spell or ability
-- is, off its KIND (its Source) alone, isSpell's and isAbility's reading
-- without their zone conjunct: CR 608.2h's last-known original
-- (Parun.Engine.Resolve.Slots.lastKnownOriginal) is asked too. Nothing for an
-- object that is neither, and for an unknown id.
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

-- CR 114.5: is this object an emblem -- "neither a card nor a permanent"? Asks
-- the object's KIND off Object.source, isToken's posture, and never its zone:
-- CR 114.2 puts an emblem in the command zone and nothing moves it, so a zone
-- conjunct would be a second reading of the same fact. False for an unknown id.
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

-- CR 113.7: the object an ability on the stack came from -- the one whose
-- ability was activated or triggered. Nothing for anything that is not an
-- ability on the stack, and for CR 726.2's inherent trigger, which has no
-- source. The id alone: once the source has left, CR 113.7a's last known
-- information is filed under it (Parun.Engine.Count.lastKnownView).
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

-- CR 110.5: a permanent's tapped/untapped status. CR 110.5d gives status only
-- to a permanent, so an unknown id -- and a card outside the battlefield -- is
-- reported untapped, which is the answer every other status arm gives for a
-- nonexistent object too.
isTapped :: ObjectId.ObjectId -> GameState.GameState -> Bool
isTapped oid gs = case lookupObject oid gs of
  Nothing -> False
  Just obj -> Object.tapped obj == TapState.Tapped

-- CR 110.5d / 708.2: is this a face-down permanent? Status only a permanent
-- has, so False off the battlefield -- a face-down spell on the stack (CR
-- 708.4) included -- and for an unknown id. Read off Object.facing, never the
-- projection (CR 110.5a), and never Object.exiledFaceDown (CR 110.5d).
isFaceDownPermanent :: ObjectId.ObjectId -> GameState.GameState -> Bool
isFaceDownPermanent oid gs = Set.member oid (GameState.battlefield gs) && maybe False (Facing.isFaceDown . Object.facing) (lookupObject oid gs)

-- CR 111.1 / 111.6: is this object a token rather than a card? Asks the
-- object's KIND, a classification in the same standing as isSpell, never the
-- card's identity. False for an unknown id and for every non-token kind.
isToken :: ObjectId.ObjectId -> GameState.GameState -> Bool
isToken oid gs = maybe False (sourceIsToken . Object.source) (lookupObject oid gs)

-- CR 108.2: is this object a card? A token (CR 108.2b), a copy of a spell or of
-- a card and an ability on the stack are not; both cards a melded permanent is
-- represented by are, and a merged permanent is one whose topmost component is
-- not a token (CR 731.2d). A classification of the object's KIND, isToken's
-- standing.
isCardObject :: ObjectId.ObjectId -> GameState.GameState -> Bool
isCardObject oid gs = maybe False (sourceIsCard . Object.source) (lookupObject oid gs)

-- CR 712.1: is this object represented by a double-faced card or token (CR
-- 111.10i, 707.8a)? Read off the card behind Object.source (cardOf), never the
-- projection: CR 701.27d's first Example leaves a Clone copying a double-faced
-- permanent one-faced. False for an unknown id.
--
-- Implementation-defined: a merged permanent answers by its topmost component,
-- cardOf's reading (CR 731.2a), and a copy of a spell or card by the printing
-- it names, cardOfSource's.
isDoubleFacedCard :: ObjectId.ObjectId -> GameState.GameState -> Bool
isDoubleFacedCard oid gs = maybe False Card.isDoubleFaced (cardOf oid gs)

-- CR 108.2: the cards among a player's zone's members, where "card" is what the
-- text says: a token awaiting CR 704.5d sits in the zone without being one.
-- data/scenarios' deadly-brew-offers-no-token-a-thief-sacrificed,
-- sutured-ghoul-exiles-no-token-polymorph-destroyed,
-- superior-spider-man-copies-no-token-polymorph-destroyed,
-- recoil-discards-no-token-it-returned and
-- worldpurge-offers-no-token-it-returned-as-a-card-to-keep prove it.
cardsIn :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
cardsIn zone pid gs = filter (\x -> isCardObject x gs) (zoneMembers zone pid gs)

-- cardsIn over the whole of exile, a zone every player shares (CR 400.1),
-- ascending. data/scenarios' cr-108-2b-processor-assault and
-- cr-108-2b-pull-from-eternity prove it.
cardsInExile :: GameState.GameState -> [ObjectId.ObjectId]
cardsInExile gs = filter (\x -> isCardObject x gs) (Set.toAscList (GameState.exile gs))

-- isCardObject's question of a bare Source.
sourceIsCard :: Source.Source -> Bool
sourceIsCard source = case source of
  Source.OfMerge _ -> not (sourceIsToken source)
  Source.OfCard _ -> True
  Source.OfMeld _ -> True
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

-- The same question of a bare Source, which is what CR 608.2h's record keeps of
-- an object that has ceased (LastKnown.source). One classification, so a live
-- object and a departed one cannot answer it differently.
sourceIsToken :: Source.Source -> Bool
sourceIsToken source = case source of
  Source.OfToken _ -> True
  Source.OfCard _ -> False
  -- CR 108.2 / 108.2b: both cards representing a melded permanent are Magic
  -- cards, and CR 701.42b keeps a token out of a meld pair in the first place.
  Source.OfMeld _ -> False
  -- CR 731.2d: "if a merged permanent contains a token, the resulting permanent
  -- is a token only if the topmost component is a token". The head of the list,
  -- which is CR 731.2a's topmost component, and never any other component.
  --
  -- Object.source and not the copiable record Parun.Engine.Binding.setMergeCopy
  -- stamps, which is where every CHARACTERISTIC of a merged permanent is read:
  -- CR 707.2 lists the copiable values and token-ness is no characteristic of
  -- them (CR 111.1), so this is a fact about what REPRESENTS the permanent.
  Source.OfMerge components -> componentIsToken (ShownComponent.component (NonEmpty.head components))
  Source.OfAbility _ -> False
  Source.OfTrigger _ -> False
  Source.OfEmblem _ -> False
  -- CR 707.10f: a copy of a permanent spell becomes a token as it RESOLVES --
  -- Parun.Engine.Event's zone-change funnel rewrites its Source as it arrives on
  -- the battlefield -- and until then it is a spell.
  Source.OfSpellCopy _ -> False
  -- CR 111.3 is about an effect that CREATES a token; CR 723.3c creates a copy
  -- of a card instead, and says so. Nothing rewrites it into a token either --
  -- CR 707.10f is written about a copy of a permanent SPELL.
  Source.OfCardCopy _ -> False
  Source.OfInherentTrigger _ -> False

-- CR 731.2d / 111.1: is this component of a merged permanent a token rather than
-- a card? The same classification as `sourceIsToken` one type over, and the read
-- CR 731.3's departure takes to put each component into the zone its own kind
-- calls for. Every component is one or the other, so its negation is CR 108.2's
-- card, which CR 903.9c's split reads.
componentIsToken :: MergeComponent.MergeComponent -> Bool
componentIsToken component = case component of
  MergeComponent.OfToken _ -> True
  MergeComponent.OfCard _ -> False
  -- CR 108.2b / 701.42b: both cards of a meld pair are Magic cards, and a token
  -- cannot be one of them. `sourceIsToken`'s OfMeld arm answers the same.
  MergeComponent.OfMeld _ -> False

-- CR 108.2: the card one component of `componentsOf` is, which carries what that
-- card keeps (Parun.Types.ComponentCard). Nothing for a token, and for
-- a melded component, which `componentsOf` has already expanded into its cards.
cardOfComponent :: MergeComponent.MergeComponent -> Maybe ComponentCard.ComponentCard
cardOfComponent component = case component of
  MergeComponent.OfCard card -> Just card
  MergeComponent.OfMeld _ -> Nothing
  MergeComponent.OfToken _ -> Nothing

-- CR 731.2/731.3: what a component of a merged permanent represents once it is
-- an object of its own again -- the card representing itself (CR 108.2), or the
-- token it always was (CR 111.3). `representComponent` below writes it for
-- Parun.Engine.Event's CR 713.8/731.3 split and Parun.Engine.Setup's rebuild.
sourceOfComponent :: MergeComponent.MergeComponent -> Source.Source
sourceOfComponent component = case component of
  MergeComponent.OfCard card -> Source.OfCard (ComponentCard.printing card)
  MergeComponent.OfToken pid -> Source.OfToken pid
  -- The melded permanent it still is (CR 731.2c). Neither reader can be handed
  -- one: both take `componentsOf`, which has already expanded a melded component
  -- into CR 713.8's two cards, so this arm is the type's answer rather than a
  -- road the engine drives.
  MergeComponent.OfMeld meld -> Source.OfMeld meld

-- CR 731.3 / 400.7: `object` made to represent this component alone -- its
-- Source (`sourceOfComponent`), and for a card the card-level facts the
-- component kept (Parun.Types.ComponentCard): its own identity (CR 108.3) and a
-- conjured duplicate's copiable values, which no other component shares. The
-- one write Parun.Engine.Event's CR 713.8 / 731.3 split, its CR 730.4a bring-in
-- and Parun.Engine.Setup's CR 728.2 rebuild all take. The identity is proved by
-- data/scenarios/ante/ante-a-merged-permanents-cards-come-apart-each-with-its-own-identity.json
-- and Parun.MeldSpec's "CR 108.3/713.8 each card a melded permanent becomes keeps
-- its own identity".
representComponent :: MergeComponent.MergeComponent -> Object.Object -> Object.Object
representComponent component object =
  let represented = setSource (sourceOfComponent component) object
   in case component of
        MergeComponent.OfCard card -> represented {Object.identity = ComponentCard.identity card, Object.duplicate = ComponentCard.duplicate card}
        MergeComponent.OfToken _ -> represented {Object.duplicate = Nothing}
        MergeComponent.OfMeld _ -> represented {Object.duplicate = Nothing}

-- CR 731.2 / 701.42a: the card a CARD object is as it becomes one of a merged
-- or melded permanent's components -- its printing with the card-level facts
-- Object.newIncarnation keeps (CR 108.3's identity, a conjured duplicate's
-- values). Read by Parun.Engine.Event's `mergeComponents`, `mergingComponent`
-- and `meld`, and by Parun.Engine.Setup's CR 730.4 outside entries.
componentCardOf :: Object.Object -> PrintingId.PrintingId -> ComponentCard.ComponentCard
componentCardOf object pid =
  ComponentCard.MkComponentCard
    { ComponentCard.printing = pid,
      ComponentCard.identity = Object.identity object,
      ComponentCard.duplicate = Object.duplicate object
    }

-- CR 111.8: a token that has LEFT the battlefield -- one waiting for the state-
-- based action CR 111.7 and CR 704.5d state. Two rules read it and must agree:
-- Parun.Engine.Sba removes such a token, and Parun.Engine.Event's zone-change
-- funnel refuses to move it, since "if such a token would change zones, it
-- remains in its current zone instead". One predicate, because a token the
-- funnel would still move is exactly one the sweep has not yet removed.
--
-- Object.zone and NOT GameState.battlefield, which is the one place in the
-- engine where the two must disagree: CR 702.26d says "tokens continue to exist
-- on the battlefield while phased out", and a phased-out permanent is absent
-- from that set (CR 702.26b). Reading the set here would make a phasing token
-- cease to exist the moment it phased out.
tokenHasLeftTheBattlefield :: Object.Object -> Bool
tokenHasLeftTheBattlefield obj = sourceIsToken (Object.source obj) && Object.zone obj /= Zone.Battlefield

-- CR 104.2a: who is still in the game. Here rather than in
-- Parun.Engine.Departure because Departure imports the event pipeline
-- (Parun.Engine.Event.*), so that pipeline (Event.createTokens, for CR
-- 800.4b) could not ask the question through Departure without an import cycle.
stillPlaying :: GameState.GameState -> [PlayerId.PlayerId]
stillPlaying gs =
  let isPlaying entry = Player.status (snd entry) == Status.Playing
   in fmap fst (filter isPlaying (Map.toList (GameState.players gs)))

-- CR 104.3: has this player lost the game? One who conceded has (CR 104.3a),
-- and one for whom the game was a draw left without losing it (CR 104.5).
hasLost :: PlayerId.PlayerId -> GameState.GameState -> Bool
hasLost pid gs = case fmap Player.status (Map.lookup pid (GameState.players gs)) of
  Just (Status.Departed why) -> case why of
    Departure.Lost -> True
    Departure.Conceded -> True
    Departure.Drew -> False
  Just Status.Playing -> False
  Nothing -> False

-- Who is still in the game, in SEATING order. stillPlaying reads the players
-- map, so it comes back in PlayerId order; GameState.seating is the permanent
-- seating roster (CR 800.5, CR 806.3). The order is load-bearing: CR 103.5 has
-- the starting player declare their mulligan first, then each other player in
-- turn order, and CR 728.1a / CR 730.2 rotate the rebuilt order to begin with
-- them.
stillPlayingInOrder :: GameState.GameState -> [PlayerId.PlayerId]
stillPlayingInOrder gs =
  let playing = stillPlaying gs
   in filter (\pid -> Foldable.elem pid playing) (GameState.seating gs)

-- CR 808.1: which team each player in this game is on, or CR 102.4's empty map
-- for a game not played between teams. MatchScope.settings is where the option
-- lives (CR 800.2), and this is the spelling every caller uses so that a reader
-- asking about teams cannot reach past the settings for them.
teams :: GameState.GameState -> Teams.Teams
teams = GameSettings.teams . MatchScope.settings . GameState.match

-- CR 102.3: are these two players opponents -- on different teams, or in a game
-- with no teams simply not the same player?
--
-- The engine's spelling of Parun.Types.Teams.areOpponents, which is the ONE
-- definition. Every site that used to read `pid /= you` reads this instead: that
-- comparison is CR 806.1's free-for-all, exact only while nobody has a teammate.
areOpponents :: GameState.GameState -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
areOpponents gs = Teams.areOpponents (teams gs)

-- CR 810.4 / 904.13b: the players whose life total is this player's -- the
-- player, and every teammate (CR 102.3) when GameSettings.sharedTeamLife is
-- on. A departed teammate is still one: CR 810.9 shares the TEAM's total, and
-- keeping their row equal keeps every member's Player.life the team's.
lifeSharers :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
lifeSharers pid gs =
  pid : filter (\other -> GameSettings.sharedTeamLife (MatchScope.settings (GameState.match gs)) && Teams.sameTeam (teams gs) pid other) (Map.keys (GameState.players gs))

-- CR 810.10: the players whose counters of this kind are this player's -- the
-- player, and in Two-Headed Giant every teammate (CR 102.3) for poison, which the
-- team shares. Every sharer's Player.counters holds the team's count, lifeSharers'
-- posture, so a read of any member's poison is CR 810.10a's read of the team's
-- and CR 810.10d's "poisoned" with no reader rerouted. Never CR 904.13c's
-- Archenemy Commander, whose teams share life but not poison.
counterSharers :: PlayerCounterKind.PlayerCounterKind -> PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
counterSharers kind pid gs =
  pid : filter (\other -> (kind == PlayerCounterKind.Poison) && GameSettings.twoHeadedGiant (MatchScope.settings (GameState.match gs)) && Teams.sameTeam (teams gs) pid other) (Map.keys (GameState.players gs))

-- CR 119.3 / 810.9: move this player's life total by this much. The life
-- event happens to the player and its result to their team's shared total,
-- which is every sharer's Player.life (lifeSharers), so a read of any member's
-- total is CR 810.9a's read of the team's with no reader rerouted. Every write
-- of a life total in play goes through here.
adjustLife :: PlayerId.PlayerId -> Integer -> GameState.GameState -> GameState.GameState
adjustLife pid delta gs =
  let sharers = lifeSharers pid gs
   in gs {GameState.players = Map.mapWithKey (\other p -> if Foldable.elem other sharers then p {Player.life = Player.life p + delta} else p) (GameState.players gs)}

-- CR 801.2 / CR 801.2b: is @candidate@ within @you@'s range of influence --
-- within that many seats of them, counted either way round the table? Always
-- for yourself, and always under an unlimited range (CR 801.1).
--
-- CR 801.2c: seats are counted over the players in the game as this turn
-- began, so a seat emptied mid-turn closes up only when the next turn begins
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

-- CR 801.2d: is this object within @you@'s range of influence -- controlled by
-- a player within range, or a battle protected by one -- with the seat check
-- (inRangeOf, wasInRangeOf) and the controllers supplied. Projection.View's
-- objectInRangeGiven and objectWasInRangeGiven read it, as does
-- SourceContext.seenPermanents. Nothing is asked under an unlimited range, so
-- `ctrl` is never forced there. `protector` answers a battle's protector:
-- Battle.protectorOf for a live object, the record's for a departed one (CR
-- 113.7a, Projection.departedDamageColors).
objectInRangeBy :: (PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> Bool) -> (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
objectInRangeBy seated ctrl protector you oid = anyInRangeBy seated [ctrl oid, protector oid] you

-- | CR 801.2d: is one of these players, an object's controller and protector,
-- within @you@'s range by the seat check supplied? Always under an unlimited
-- range, which looks at none of them.
anyInRangeBy :: (PlayerId.PlayerId -> PlayerId.PlayerId -> GameState.GameState -> Bool) -> [Maybe PlayerId.PlayerId] -> PlayerId.PlayerId -> GameState.GameState -> Bool
anyInRangeBy seated holders you gs = case RangeOfInfluence.rangeOf (GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs))) you of
  Nothing -> True
  Just _ -> Foldable.any (\pid -> seated you pid gs) (Maybe.catMaybes holders)

-- inRangeOf's seat count, with whether the candidate still counts as seated
-- answered by the caller.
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

-- CR 801.2c: the seats as this turn began -- the players still in the game and
-- those who left during it, in seating order.
seatsThisTurn :: GameState.GameState -> [PlayerId.PlayerId]
seatsThisTurn gs =
  let playing = stillPlaying gs
   in filter (\pid -> Foldable.elem pid playing || Set.member pid (GameState.departedThisTurn gs)) (GameState.seating gs)

-- CR 809.3c: the players seated immediately next to @you@, either side, over
-- seatsThisTurn -- the Emperor variant always uses CR 801's option, whose CR
-- 801.2c closes an emptied seat as the next turn begins. A departed neighbour
-- is still named; a caller filters with stillPlaying. Nobody for a player not
-- seated.
neighbours :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
neighbours you gs = case List.break (== you) (seatsThisTurn gs) of
  (before, _ : after) ->
    let others = after <> before
     in Set.toList (Set.fromList (Maybe.maybeToList (Maybe.listToMaybe others) <> Maybe.maybeToList (Maybe.listToMaybe (reverse others))))
  (_, []) -> []

-- CR 102.3 with CR 104.2a: this player's opponents who are still in the game, in
-- stillPlaying's PlayerId order -- which is the order the offers built from it
-- were already in. A caller wanting the seating order filters turnOrderFrom
-- through areOpponents instead, as Parun.Engine.Combat.attackableOpponents does.
opponentsOf :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
opponentsOf you gs = filter (areOpponents gs you) (stillPlaying gs)

-- CR 101.4: the turn order rotated to APNAP order. The shared anchor for CR
-- 603.3b (Engine.apnapPlayers, stacking triggers) and CR 121.2c
-- (Parun.Engine.Resolve's Draw arm).
--
-- SEATS, not survival: the turn order runs over the permanent roster (CR
-- 800.5), so a departed seat is still named here, and a caller that must not
-- name one filters with stillPlaying. An active player somehow absent from the roster
-- degrades to the roster itself rather than to nobody.
--
-- CR 805.6: under the shared team turns option the whole active team comes
-- first, then each nonactive team in turn order, each team's players together.
--
-- A loop's choices (Parun.Engine.Resolve.Arms.Zones.forEach), draws
-- (Event.inDrawOrder), simultaneous as-enters effects (Event.orderEntries), a
-- damage batch's CR 616.1 choices (Event.settleThreads) and a state-based action
-- check's questions (Parun.Engine.Sba.askInTurn) ask the team its order instead. Event.settleLosses' life losses settle in seat
-- order, a choice of no one's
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

-- CR 805.2: the primary player of this player's team -- the still-playing
-- teammate in the team's rightmost seat: the one whose right-hand neighbour,
-- the previous seat in GameState.seating, is off the team. A seat, so a
-- reversed turn order (Turn.turnOrder) does not move it. Without the shared
-- team turns option every player is their own.
--
-- Seating does not change when a player leaves, so a departed opponent's seat
-- still bounds the team: the rightmost seat is found once every opponent has
-- left too, as when Parun.Engine.Ante.payOut asks a winning team.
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

-- CR 726.4 / 727.4: who a departing holder's monarch or initiative passes to --
-- the active player, else the next player in turn order, `eligible` answering
-- who may take it. Called with the holder ALREADY marked departed.
--
-- CR 805.9 names one active player for an ABILITY; for these rules nothing
-- does, so the active team decides, and CR 805.2 gives its unsettled choice to
-- its primary player, asked through chooseAmong among the eligible active
-- players. Without the shared team turns option Turn.activePlayers is the
-- active seat alone, so nothing is asked. The team scenario "CR 726.4 the
-- active team's primary player names the new monarch" proves it.
-- docs/decisions/which-active-player-takes-the-monarch-or-initiative-under-shared-team-turns.md.
--
-- No range cut: the choosing team holds every candidate, each in their own
-- range (CR 801.2b).
-- docs/decisions/whose-range-of-influence-cuts-a-teams-choice.md; the range
-- scenario "CR 801.5a / 805.2 the primary player crowns a teammate outside
-- their own range" proves it.
--
-- The walk anchors on the ACTIVE seat and excludes it, unlike
-- Engine.nextStillPlaying's CR 800.4a walk, which anchors on the departing
-- seat. CR 800.4j keeps TurnRegisters.activePlayer naming a departed seat, so "there
-- is no active player" is that seat failing `eligible`.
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

-- apnapOrder's generalisation: the turn order (Turn.turnOrder) rotated to
-- start with the player NAMED rather than with the active player. CR
-- 701.38a's vote is the reader -- "starting with a specified player and
-- proceeding in turn order" -- and rule 101.4 is this with the active player,
-- so the two share one rotation.
--
-- SEATS, not survival, apnapOrder's own posture: a caller that must not name a
-- departed seat filters with stillPlaying. A player absent from the roster
-- degrades to the roster itself rather than to nobody.
turnOrderFrom :: PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
turnOrderFrom start = rotateTo start . Turn.turnOrder

-- CR 801.5c / 803.1a: the seating roster rotated to start with this player,
-- then each seat to the side named in turn. Leftward is turnOrderFrom's walk
-- while the turn order is not reversed; a left or a right is a seat, so this
-- ignores a reversal. A player absent from the roster degrades to the roster
-- itself.
seatsFrom :: SeatSide.SeatSide -> PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
seatsFrom side start gs = rotateTo start $ case side of
  SeatSide.Leftward -> GameState.seating gs
  SeatSide.Rightward -> reverse (GameState.seating gs)

-- The walk LoopOrder.StartingWith names: turnOrderFrom, or seatsFrom toward the
-- side it states.
walkFrom :: Maybe SeatSide.SeatSide -> PlayerId.PlayerId -> GameState.GameState -> [PlayerId.PlayerId]
walkFrom = maybe turnOrderFrom seatsFrom

-- CR 103 / 728.1a: put `starter` at the head of the order, preserving the
-- cyclic order. Total: a `starter` not in the order leaves it as-is.
rotateTo :: PlayerId.PlayerId -> [PlayerId.PlayerId] -> [PlayerId.PlayerId]
rotateTo starter order = case break (== starter) order of
  (before, after) -> after <> before

-- CR 800.4h: if a rule requires a player who has left the game to make a choice,
-- the next player in turn order makes that choice. A player still in the game is
-- their own chooser, so a site where a RULE asks somebody funnels through this
-- rather than testing survival itself.
--
-- turnOrderFrom's walk, which starts WITH `pid` and wraps, so the first survivor
-- it finds is either `pid` or the rule's own "next player in turn order" -- a
-- specific seat, not any survivor. The seating roster is what gives a departed
-- seat a position to count from (CR 800.5), and it is never shortened.
--
-- Nothing when no seat is left to take the choice, which the rule does not cover
-- because CR 104.2a has ended the game by then. A caller meeting it asks nobody
-- rather than making the choice itself.
--
-- NOT CR 800.4g, which reassigns the choice an OBJECT requires: that one goes to
-- the object's controller, who names a substitute
-- (Parun.Engine.Resolve.Common.askedChooser). Not CR 800.4a's priority walk
-- either (Parun.Engine.Engine.nextStillPlaying), which always leaves the seat it
-- counts from and is total.
ruleChooser :: GameState.GameState -> PlayerId.PlayerId -> Maybe PlayerId.PlayerId
ruleChooser gs pid =
  let playing = stillPlaying gs
   in Foldable.find (\p -> Foldable.elem p playing) (turnOrderFrom pid gs)

-- CR 701.24a: shuffling randomises an ORDER, so it is a permutation -- the
-- cards that were there are the cards that are there.
--
-- FILTERED, NOT TRUSTED, the posture Combat.declareAttackers and
-- Engine.priorityLoop take toward their own answers (#219). This one matters
-- more than most: a shuffle answer BECOMES the zone, so an unchecked answer can
-- duplicate a card, drop one, or name an id that was never in the library --
-- inventing or destroying objects rather than merely breaking a rule (#222).
--
-- Sorted comparison, so a genuine reordering is honoured and only a change of
-- CONTENTS is refused. Rejecting keeps the existing order: reject, not repair.
honourShuffle :: [ObjectId.ObjectId] -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
honourShuffle offered answer =
  if List.sort answer == List.sort offered
    then answer
    else offered

-- The cast an event describes, if it is one (CR 601.2i).
--
-- HERE rather than beside Parun.Engine.Event's other GameEvent classifiers, and
-- only because of the import graph: Parun.Engine.PlayerEffect.castsThisTurn is a
-- caller, and Parun.Engine.Event.Core now asks that module CR 701.6a's
-- counterability question -- so an Event.castOf would put the two modules in a
-- cycle. Nothing about GameEvent is owned by Event --
-- Parun.Engine.Projection and Parun.Engine.Count already case on it too.
--
-- The whole record rather than the caster alone, which is all castsThisTurn
-- wants: Parun.Engine.Event.Match.castOrdinal needs the spell's id off the same arm,
-- to find where in the log the cast it is matching sits.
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
  GameEvent.Saddled _ -> Nothing
  GameEvent.Enlisted {} -> Nothing
  GameEvent.Crewed _ -> Nothing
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
  GameEvent.DieResultSettled _ -> Nothing
  GameEvent.RolledToVisit _ -> Nothing
  GameEvent.PlanarDieRolled _ -> Nothing
  GameEvent.TurnedUpOffDeck _ -> Nothing
  GameEvent.ChaosEnsued _ -> Nothing
  GameEvent.DaytimeChanged _ -> Nothing
  GameEvent.GameBegan -> Nothing
  GameEvent.ClassLevelSet _ -> Nothing
  GameEvent.Plotted _ -> Nothing
  GameEvent.BecameAttacked _ -> Nothing
  GameEvent.AttackersDeclared _ -> Nothing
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
  GameEvent.CardArrived _ -> Nothing

-- CR 601.2i: the casts this turn's log holds before `spell`'s own, earliest
-- first. POSITIONAL, so a spell cast after it -- in response to its storm
-- trigger, or later in one CR 117.5 window -- is not counted. Nothing where the
-- log holds no cast of `spell`: a spell that was never cast (CR 707.10's copy)
-- has no place among the turn's casts. Storm's count (CR 702.40a,
-- CastWindow.BeforeEvaluated) and Clarion Spirit's ordinal
-- (Event.Match.castOrdinal) read it.
castsBefore :: ObjectId.ObjectId -> GameState.GameState -> Maybe [SpellWasCast.SpellWasCast]
castsBefore spell gs =
  case break ((== spell) . SpellWasCast.spell) (Maybe.mapMaybe (castOf . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs))) of
    (_, []) -> Nothing
    (before, _) -> Just before

-- CR 601.2i: `spell`'s place among every spell cast this turn, itself
-- included; Nothing where castsBefore is. Measure.CastOrdinal's reading.
castOrdinalOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe Natural.Type.Natural
castOrdinalOf spell = fmap ((1 +) . Natural.length) . castsBefore spell

-- CR 601.2i / 400.7d: who cast `spell`, or the spell a permanent was --
-- Object.castBy's stamp on the permanent, else the turn's log, which outlives
-- the spell's leaving the stack -- what CR 603.10e's look-back needs once the
-- countered spell's id is dead (Parun.Engine.Event.Counterspell.counter's caller, Multani's
-- Presence). Holder.Caster's one reading.
--
-- Nothing for a spell that was never cast (CR 707.10's copy), and for one cast
-- before this turn, which no countering can see: CR 500.2 ends a step only with
-- the stack empty, so a spell still on the stack was cast during the turn whose
-- log this is. castsBefore above shares the scope for that reason.
casterOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
casterOf spell gs =
  let logged =
        fmap SpellWasCast.player
          . Foldable.find ((== spell) . SpellWasCast.spell)
          . Maybe.mapMaybe (castOf . LoggedEvent.event)
          . Foldable.toList
          $ Turn.eventsThisTurn gs
   in Foldable.asum [Object.castBy =<< lookupObject spell gs, logged]

-- CR 601.2i: how many spells each player cast during the turn this log holds
-- (turnLog's). Parun.Engine.Quantity's SpellsCast arm and spellsCastLastTurn
-- read seats out of it, so the readers cannot disagree.
--
-- SPARSE: a player who cast nothing has no entry, and every reader takes 0 for an
-- absent one.
castsPerPlayer :: Seq.Seq LoggedEvent.LoggedEvent -> Map.Map PlayerId.PlayerId Natural.Type.Natural
castsPerPlayer events =
  Map.fromListWith
    (+)
    (fmap (\cast -> (SpellWasCast.player cast, 1)) (Maybe.mapMaybe (castOf . LoggedEvent.event) (Foldable.toList events)))

-- CR 608.2i: the log of the turn a tally names. This turn is every running
-- turn's log (Turn.eventsThisTurn), Engine.closeTurn clearing each at its end;
-- the newest of History.pastTurns is the one before, whoever's it was. None on
-- the game's first turn. What came before that turn (CR 103.8) is part of no
-- turn, so only a window reaching back over the whole game holds it.
-- SinceOwnLastTurn's "your" is the perspective's: every turn after their own
-- last one (ownLastTurn), then the live log; the whole game before their first
-- turn has ended
-- (docs/decisions/what-since-your-last-turn-ended-spans-before-your-first-turn.md),
-- and none for a reading no perspective frames. TheirLastTurn is the named
-- player's own last turn (lastTurnOf), none for a reading naming nobody.
-- ThisGame is every past turn's log, then the live one. `perspective` is the
-- player a relative window names (Filter.windowPlayer).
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
-- with what came before it; empty on the game's first turn.
newestFinishedLog :: GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent
newestFinishedLog gs = case Seq.viewr (History.pastTurns (GameState.history gs)) of
  _ :> newest -> PastTurn.events newest
  Seq.EmptyR -> Seq.empty

-- CR 500.1: this player's own most recent finished turn (ownLastTurn), none
-- before it has ended or once a departed player's next turn would have begun
-- (CR 800.4i, History.expiredLastTurns).
lastTurnOf :: PlayerId.PlayerId -> GameState.GameState -> Maybe PastTurn.PastTurn
lastTurnOf pid gs =
  let history = GameState.history gs
   in if Set.member pid (History.expiredLastTurns history)
        then Nothing
        else fmap (Seq.index (History.pastTurns history)) (ownLastTurn pid gs)

-- | CR 121.1: how many cards the player drew during the turn named, turnLog's
-- turns: the live one off Turn.drawsThisTurn, a finished one off its
-- PastTurn.draws.
--
-- Unprinted: a draw tally reading WhichTurn.SinceOwnLastTurn, TheirLastTurn or
-- ThisGame; Parun.EffectLintSpec's "no card writes a tally window nothing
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
-- in History.pastTurns: the newest whose active players hold them. Nothing
-- before their first turn has ended. The one answer to "your last turn".
ownLastTurn :: PlayerId.PlayerId -> GameState.GameState -> Maybe Int
ownLastTurn pid gs = Seq.findIndexR (Foldable.elem pid . PastTurn.activePlayers) (History.pastTurns (GameState.history gs))

-- CR 502.2 / 732.2: how many spells the previous turn's active player cast
-- during it, off the newest of History.pastTurns; 0 on the game's first turn.
-- CR 502.2a / 732.2a-b: under the shared team turns option the rule asks whether
-- NO player on the previous active team cast a spell and whether ANY cast two
-- or more, and the most any one of them cast answers both.
spellsCastLastTurn :: GameState.GameState -> Natural.Type.Natural
spellsCastLastTurn gs = case Seq.viewr (History.pastTurns (GameState.history gs)) of
  _ :> newest ->
    let casts = castsPerPlayer (PastTurn.events newest)
     in Foldable.foldl' max 0 (fmap (\p -> Map.findWithDefault 0 p casts) (PastTurn.activePlayers newest))
  Seq.EmptyR -> 0

-- CR 601.2i: the casts a log holds, in the order they became cast.
castsInLog :: Seq.Seq LoggedEvent.LoggedEvent -> Seq.Seq SpellWasCast.SpellWasCast
castsInLog = Seq.fromList . Maybe.mapMaybe (castOf . LoggedEvent.event) . Foldable.toList

-- CR 601.2i / 608.2i: every spell cast this game, oldest first: each finished
-- turn's casts (History.pastTurns), then the live log's.
-- cr-104-2b-the-second-cast-from-hand-on-a-later-turn-wins proves the past
-- turns are read, and cr-104-2b-the-second-cast-from-hand-the-same-turn-wins
-- that the live log's earlier casts are.
castsThisGame :: GameState.GameState -> Seq.Seq SpellWasCast.SpellWasCast
castsThisGame gs =
  foldMap (castsInLog . PastTurn.events) (History.pastTurns (GameState.history gs))
    <> castsInLog (Turn.eventsThisTurn gs)

-- CR 120.1: the damage events a log holds, oldest first, behind
-- damageRecipient's CR 120.8 fence.
damageInLog :: Seq.Seq LoggedEvent.LoggedEvent -> Seq.Seq DamageEvent.DamageEvent
damageInLog =
  let dealt event = case event of
        GameEvent.DamageDealt ev | Maybe.isJust (damageRecipient event) -> Just ev
        _ -> Nothing
   in Seq.fromList . Maybe.mapMaybe (dealt . LoggedEvent.event) . Foldable.toList

-- CR 120.1 / 608.2i: every damage event dealt this game BEFORE the turn in
-- progress, oldest first: each finished turn's (History.pastTurns). The live
-- log's is the caller's to join, since the Lookback.ThisTurn of
-- Filter.DealtDamageTo and Filter.DealtDamageThisTurn reads that half alone.
-- palladia-mors-loses-hexproof-for-good-once-it-deals-damage proves the past
-- turns are read.
damageBeforeThisTurn :: GameState.GameState -> Seq.Seq DamageEvent.DamageEvent
damageBeforeThisTurn gs = foldMap (damageInLog . PastTurn.events) (History.pastTurns (GameState.history gs))

-- CR 608.2i / 707.10b: do two Sources name the same ability on the stack, for an
-- effect counting what it did earlier? The source object, the ability as printed
-- (CR 612.1, TriggeredAbilitySource.printed) and a delayed ability's creation
-- (CR 603.7a), and the acquisition it came with, an ability copied again being a
-- new one
-- (docs/decisions/an-ability-copied-again-is-a-new-ability-for-what-is-remembered-of-it.md).
-- Not the frozen `delayed` declarations, which another object's text can change
-- on an object lent abilities.
-- The ability's name keeps two granters' grants apart (Binding.acquiredFrom, CR
-- 113.2c). False where either is no ability. data/scenarios'
-- necrotic-ooze-counts-ashling-s-third-resolution-after-an-unrelated-creature-dies
-- and harvestrite-host-* text-change scenarios prove it.
--
-- Unprinted: an activated ability reading its own history whose text a text
-- change could rewrite, which would need its printed form frozen here and in
-- PastActivation; Parun.EffectLintSpec's "no activated ability counting its own
-- history holds a changeable word" keeps it out of card data.
sameAbility :: Source.Source -> Source.Source -> Bool
sameAbility x y =
  let key source = case source of
        Source.OfAbility activated ->
          Just (ActivatedAbilitySource.source activated, rememberedUnder (ActivatedAbility.name (ActivatedAbilitySource.ability activated)) (ActivatedAbilitySource.acquisition activated), StackedAbility.Activated (ActivatedAbilitySource.ability activated), Nothing)
        Source.OfTrigger triggered ->
          Just (TriggeredAbilitySource.source triggered, rememberedUnder (TriggeredAbility.name (TriggeredAbilitySource.ability triggered)) (TriggeredAbilitySource.acquisition triggered), StackedAbility.Triggered (Maybe.fromMaybe (TriggeredAbilitySource.ability triggered) (TriggeredAbilitySource.printed triggered)), TriggeredAbilitySource.createdAt triggered)
        _ -> Nothing
   in Maybe.isJust (key x) && key x == key y

-- CR 608.2n: the ABILITY an event describes RESOLVING, if it describes one, as
-- the Source its object on the stack carried, which `sameAbility` above compares
-- as CR 707.10b counts. castOf above's shape and
-- placement, and its fold's twin: Parun.Engine.Quantity's TimesHappened
-- arm counts the entries this returns against the Source of the ability being
-- asked about.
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
  GameEvent.Saddled _ -> Nothing
  GameEvent.Enlisted {} -> Nothing
  GameEvent.Crewed _ -> Nothing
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
  GameEvent.DieResultSettled _ -> Nothing
  GameEvent.RolledToVisit _ -> Nothing
  GameEvent.PlanarDieRolled _ -> Nothing
  GameEvent.TurnedUpOffDeck _ -> Nothing
  GameEvent.ChaosEnsued _ -> Nothing
  GameEvent.DaytimeChanged _ -> Nothing
  GameEvent.GameBegan -> Nothing
  GameEvent.ClassLevelSet _ -> Nothing
  GameEvent.Plotted _ -> Nothing
  GameEvent.BecameAttacked _ -> Nothing
  GameEvent.AttackersDeclared _ -> Nothing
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
  GameEvent.CardArrived _ -> Nothing

-- The discard an event describes, if it is one (CR 701.9a).
--
-- castOf's sibling, and here for its import-graph reason: the caller is
-- Parun.Engine.Quantity's CardsDiscarded arm, and Parun.Engine.Event.Core
-- imports that module's callers rather than the other way about.
--
-- The Moved event the same discard files is deliberately not an arm, and the zone
-- change is the wrong record in both directions: CR 701.1 and CR 701.9a make
-- discarding the keyword ACTION of moving a card from a hand to a graveyard, so a
-- move no effect performed as a discard is not one, and CR 701.9c leaves a
-- redirected discard still discarded though it never reached a graveyard.
--
-- The CAUSE is not consulted, CR 702.29a making a cycled card a discarded one.
discardOf :: GameEvent.GameEvent -> Maybe Discarded.Discarded
discardOf event = case event of
  GameEvent.Discarded discarded -> Just discarded
  -- CR 701.9a's discard moves a card OUT of a hand; CR 121.1's draw moves one
  -- in. Opposite directions, and neither event stands in for the other.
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
  GameEvent.Saddled _ -> Nothing
  GameEvent.Enlisted {} -> Nothing
  GameEvent.Crewed _ -> Nothing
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
  GameEvent.DieResultSettled _ -> Nothing
  GameEvent.RolledToVisit _ -> Nothing
  GameEvent.PlanarDieRolled _ -> Nothing
  GameEvent.TurnedUpOffDeck _ -> Nothing
  GameEvent.ChaosEnsued _ -> Nothing
  GameEvent.DaytimeChanged _ -> Nothing
  GameEvent.GameBegan -> Nothing
  GameEvent.ClassLevelSet _ -> Nothing
  GameEvent.Plotted _ -> Nothing
  GameEvent.BecameAttacked _ -> Nothing
  GameEvent.AttackersDeclared _ -> Nothing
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
  GameEvent.CardArrived _ -> Nothing

-- | CR 701.9a: does the discard happen the way named? CR 702.29a makes cycling
-- a discard, so AnyDiscard admits a cycle; Cycled is rule 702.29c's "to pay an
-- activation cost of a cycling ability"; ExiledForMadness is rule 702.35a's
-- "this way", read off Discarded.madness rather than the destination, since
-- Rest in Peace's row chosen over madness's under CR 616.1 exiles the card just
-- the same. A discard trigger's and a discard tally's one reading.
discardAdmits :: DiscardWay.DiscardWay -> Discarded.Discarded -> Bool
discardAdmits way discarded = case way of
  DiscardWay.AnyDiscard -> True
  DiscardWay.Cycled -> Discarded.cause discarded == DiscardCause.ToPayCyclingCost
  DiscardWay.ExiledForMadness -> Maybe.isJust (Discarded.madness discarded)

-- The permanent an event describes ENTERING THE BATTLEFIELD, if it is one. CR
-- 400.7's zone change with a destination of Zone.Battlefield, which is what the
-- glossary's "enters the battlefield" is and what a bare "enters" on a card
-- abbreviates.
--
-- The id is ZoneChange.object and not ZoneChange.departed: CR 400.7 makes the
-- entrant a NEW object, and the caller asks about the permanent that is on the
-- battlefield now. The same choice Parun.Engine.Event.Match.enters makes for CR
-- 603.6a, so a trigger and this reader agree on what entered.
--
-- castOf's and discardOf's sibling, and here for their import-graph reason:
-- enteredThisTurn below is the per-object reader.
enteredBattlefield :: GameEvent.GameEvent -> Maybe ObjectId.ObjectId
enteredBattlefield = fmap ZoneChange.object . enteredBattlefieldChange

-- CR 400.7 / 608.2i: did this object enter the battlefield this turn?
-- arrivalThisTurn below, asked of the battlefield. Parun.Engine.Quantity's
-- EnteredThisTurn and Parun.Engine.Saga's read ahead ask here.
enteredThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Bool
enteredThisTurn oid gs = fmap MovedBetween.to (arrivalThisTurn oid gs) == Just Zone.Battlefield

-- CR 614.1a: would this player have created one or more tokens in an earlier
-- action this turn, whether or not a token came of it
-- (TurnRegisters.wouldCreateTokens)? Never asked of the tokens: one may since
-- have stopped being a token (CR 731.2d), ceased to exist (CR 111.7), gone
-- elsewhere (CR 701.7b) or never been created (CR 111.5). Proved by the
-- scenarios
-- mirrormind-crown-stays-spent-once-the-turn-s-first-token-is-mutated-over,
-- mirrormind-crown-stays-spent-once-the-turn-s-first-token-is-sacrificed,
-- mirrormind-crown-is-spent-by-tokens-hallowed-moonlight-exiles and
-- mirrormind-crown-stays-spent-once-its-land-copies-cannot-be-created.
wouldCreateTokensThisTurn :: PlayerId.PlayerId -> GameState.GameState -> Bool
wouldCreateTokensThisTurn pid gs = Set.member pid (Turn.tallyThisTurn TurnRegisters.wouldCreateTokens gs)

-- CR 121.2 / 614.1a: which draws this player would have made this turn, whether
-- or not a card came of them (TurnRegisters.wouldDraw).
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
-- it entered this turn. Filter.EnteredThisTurn's `under` reads it.
enteredUnderThisTurn :: ObjectId.ObjectId -> Maybe PlayerId.PlayerId -> GameState.GameState -> Maybe PlayerId.PlayerId
enteredUnderThisTurn oid current gs
  | enteredThisTurn oid gs = firstControllerThisTurn oid current gs
  | otherwise = Nothing

-- CR 701.9a / 608.2i: whether a discard this turn made this object the object it
-- is now (the event names the id the move minted, so a card that left and came
-- back answers False, CR 400.7), or, CR 400.7k, exiled the madness card whose
-- declined trigger moved it here. That move is the trigger's own, its cause's
-- source the exiled card (see docs/decisions/what-moved-a-madness-card.md).
--
-- `discarder` narrows it to one player's discards, CR 702.187b's "you discarded
-- this card this turn"; Nothing is any player's. Read by
-- Filter.EnteredThisTurn's `discarded`, Parun.Engine.Cost.candidateCostsGiven's
-- mayhem offer and Parun.Engine.PlayerEffect.mayPlayByMayhem's CR 702.187c play.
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
-- 713.8), which GameEvent.CardArrived names. Filter.EnteredThisTurn's view
-- field reads it.
arrivalThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Maybe MovedBetween.MovedBetween
arrivalThisTurn oid gs = fmap movedBetween (arrivalIn (Turn.eventsThisTurn gs) oid)

-- CR 400.7: the id the object had before that same zone change.
departedThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
departedThisTurn oid gs = fmap ZoneChange.departed (arrivalIn (Turn.eventsThisTurn gs) oid)

-- The same entry, over the combat phase in progress alone (Turn.eventsThisCombat).
-- Filter.EnteredThisTurn's ThisCombat window reads it.
arrivalThisCombat :: ObjectId.ObjectId -> GameState.GameState -> Maybe MovedBetween.MovedBetween
arrivalThisCombat oid gs = fmap movedBetween (arrivalIn (Turn.eventsThisCombat gs) oid)

-- The same entry, over every turn since each player's own most recent turn
-- ended (ownLastTurn), the live one included, keyed by each player still in the
-- game it falls within. A player whose first turn has not ended reads the whole
-- game: see
-- docs/decisions/what-since-your-last-turn-ended-spans-before-your-first-turn.md.
-- Filter.EnteredThisTurn's SinceOwnLastTurn window reads it.
--
-- One search, newest turn first, down to the oldest of those last turns: the
-- newest arrival is the one that made the object (CR 400.7), and a player's
-- window holds it when their last turn is older than the turn it happened in.
arrivalSinceOwnLastTurn :: ObjectId.ObjectId -> GameState.GameState -> Map.Map PlayerId.PlayerId MovedBetween.MovedBetween
arrivalSinceOwnLastTurn oid gs =
  let past = History.pastTurns (GameState.history gs)
      lastTurns = Map.fromList (fmap (\p -> (p, ownLastTurn p gs)) (stillPlaying gs))
      opens = Foldable.foldl' min (Seq.length past) (fmap (maybe 0 (+ 1)) (Map.elems lastTurns))
      -- Each turn the search may reach, by its index; the live turn's is
      -- one past the newest finished turn's.
      turns = (Seq.length past, Turn.runningLog gs) : reverse (zip [opens ..] (fmap PastTurn.events (Foldable.toList (Seq.drop opens past))))
      found = Maybe.listToMaybe (Maybe.mapMaybe (\(i, events) -> fmap ((,) i . movedBetween) (arrivalIn events oid)) turns)
      within i = maybe True (< i)
   in case found of
        Just (i, moved) -> Map.mapMaybe (\lastTurn -> if within i lastTurn then Just moved else Nothing) lastTurns
        Nothing -> Map.empty

-- The newest arrival in a log keyed on this id, arrivalThisTurn's fold.
arrivalIn :: Seq.Seq LoggedEvent.LoggedEvent -> ObjectId.ObjectId -> Maybe ZoneChange.ZoneChange
arrivalIn events oid =
  let arrival event = case event of
        GameEvent.CardArrived change -> Just change
        _ -> movedChange event
      mine = filter ((== oid) . ZoneChange.object) (Maybe.mapMaybe (arrival . LoggedEvent.event) (Foldable.toList events))
   in Maybe.listToMaybe (reverse mine)

-- An arrival's two zones, what Filter.EnteredThisTurn's view fields keep.
movedBetween :: ZoneChange.ZoneChange -> MovedBetween.MovedBetween
movedBetween change = MovedBetween.MkMovedBetween {MovedBetween.from = ZoneChange.from change, MovedBetween.to = ZoneChange.to change}

-- CR 601.2a / 400.7: the card a spell was before casting it moved it to the
-- stack this turn, read off that arrival's ZoneChange.departed; the object
-- itself when no cast made it (a permanent, a copy, CR 707.10). The departed id
-- names nothing live, so its reader takes the CR 608.2h record the move filed.
castCardOf :: ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId
castCardOf oid gs = case arrivalIn (Turn.eventsThisTurn gs) oid of
  Just change | ZoneChange.to change == Zone.Stack -> ZoneChange.departed change
  _ -> oid

-- The same entry, kept WHOLE: CR 400.7's `from` is what a reader asking where the
-- entrant came from needs, and ZoneChange.departed is the id the spell had if it
-- came off the stack. Parun.Engine.Quantity's EnteredFrom and WasCastFrom arms are
-- the callers; enteredBattlefield above is this with the extra fields dropped, so
-- the two cannot disagree about what entered.
enteredBattlefieldChange :: GameEvent.GameEvent -> Maybe ZoneChange.ZoneChange
enteredBattlefieldChange event = do
  change <- movedChange event
  if ZoneChange.to change == Zone.Battlefield then Just change else Nothing

-- The event group of the log entry that put `oid` onto the battlefield.
entryGroup :: ObjectId.ObjectId -> GameState.GameState -> Maybe EventGroup.EventGroup
entryGroup oid gs =
  let entered logged = maybe False ((== oid) . ZoneChange.object) (enteredBattlefieldChange (LoggedEvent.event logged))
   in fmap (LoggedEvent.group . Seq.index (Turn.runningLog gs)) (Seq.findIndexR entered (Turn.runningLog gs))

-- CR 700.4's "is put into a graveyard from the battlefield", the reader
-- `enteredBattlefieldChange` above is the other direction of: rule 702.69a's
-- gravestorm counts these, through Parun.Engine.Quantity's PermanentsDiedThisTurn
-- arm.
--
-- ONE per departure even where CR 713.8 put two cards into the graveyard: the
-- rule counts PERMANENTS put there, and a melded permanent leaving is one
-- departure -- which is exactly what GameEvent.Moved carries and
-- GameEvent.CardArrived does not, so reading this event and not that one is the
-- rule rather than an omission.
diedChange :: GameEvent.GameEvent -> Maybe ZoneChange.ZoneChange
diedChange = Monad.mfilter dies . movedChange

-- CR 700.4: is this zone change one into a graveyard from the battlefield? A
-- GameEvent.CardArrived's can be (CR 713.8, 731.3), though diedChange reads
-- only the Moved event's.
dies :: ZoneChange.ZoneChange -> Bool
dies change = ZoneChange.from change == Zone.Battlefield && ZoneChange.to change == Zone.Graveyard

-- CR 400.7j's finding, read back for a card that says "from anywhere" (Tempest
-- Efreet, Timmerian Fiends): the objects this id is now, following each logged
-- zone change from the id that left to every id that arrived -- several where a
-- merged or melded permanent came apart, all of which the effect finds (CR
-- 731.3c, 713.8c). None once every trail reaches an id that is gone with no
-- successor: the card left the game. A library card re-minted where it lay (CR
-- 701.24a) is followed too, through LastKnown.remintedAs: the scenario
-- ante-tempest-efreet-shuffled-into-a-library-in-response-is-still-traded
-- proves it. The log is the whole game's: a delayed ability can read a slot
-- bound on an earlier turn (CR 603.7c).
currentIncarnations :: ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
currentIncarnations oid gs
  | Map.member oid (GameState.objects gs) = [oid]
  | otherwise =
      let reminted = Map.lookup oid (Snapshots.lastKnown (GameState.snapshots gs)) >>= LastKnown.remintedAs
       in Foldable.concatMap (\x -> currentIncarnations x gs) (arrivalsOf WhichTurn.ThisGame oid gs <> Foldable.toList reminted)

-- CR 400.7j with no "from anywhere": the object this id is, or what its one
-- logged zone change made of it where that change put it into a public zone
-- (CR 400.2). One change and no further, since a second makes another new
-- object (CR 400.7) that neither sentence of the rule reaches.
publicIncarnations :: ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
publicIncarnations oid gs
  | Map.member oid (GameState.objects gs) = [oid]
  | otherwise = publicArrivalsOf oid gs

-- CR 400.7 / 400.2: the ids this one's logged zone change made of it in a
-- public zone; none while it has not moved. Over the whole game's log, as
-- currentIncarnations: Rescue from the Underworld's upkeep return of the card
-- its cast sacrificed, proved by its scenario.
publicArrivalsOf :: ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
publicArrivalsOf oid gs =
  let public arrival = case zoneOf arrival gs of
        Just zone -> not (isHiddenZone zone)
        Nothing -> False
   in filter public (arrivalsOf WhichTurn.ThisGame oid gs)

-- CR 400.7: the ids a logged Moved entry naming this one as its DEPARTURE
-- arrived as -- none for CR 111.7's token, several for a melded or merged
-- permanent's split. Searched over turnLog's span.
arrivalsOf :: WhichTurn.WhichTurn -> ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
arrivalsOf which oid gs =
  let arrivedFrom event = case event of
        GameEvent.Moved m | ZoneChange.departed (Moved.change m) == oid -> Foldable.toList (Moved.arrivals m)
        _ -> []
   in Foldable.concatMap (arrivedFrom . LoggedEvent.event) (turnLog which Nothing gs)

-- CR 110.2a / 713.8e: who put this arrival onto the battlefield, off the move
-- announcing it (Moved.arrivals), a melded permanent's later cards included.
putterOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
putterOf oid gs =
  let putter event = case event of
        GameEvent.Moved m | Foldable.elem oid (Moved.arrivals m) -> Moved.putBy m
        _ -> Nothing
   in Foldable.asum (fmap (putter . LoggedEvent.event) (Foldable.toList (turnLog WhichTurn.ThisGame Nothing gs)))

-- CR 400.7: arrivalsOf read from the other end, each logged arrival keyed to
-- the id it departed as, over turnLog's span.
departures :: WhichTurn.WhichTurn -> GameState.GameState -> Map.Map ObjectId.ObjectId ObjectId.ObjectId
departures which gs =
  let departed event = case event of
        GameEvent.Moved m -> fmap (\arrival -> (arrival, ZoneChange.departed (Moved.change m))) (Foldable.toList (Moved.arrivals m))
        _ -> []
   in Map.fromList (Foldable.concatMap (departed . LoggedEvent.event) (turnLog which Nothing gs))

-- CR 701.24a: each library card re-minted where it lay, keyed to the id it had
-- before (LastKnown.remintedAs), beside the moves `departures` reads.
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
-- that left another zone with its owner did not, Erebos's Titan's ruling
-- (2015-06-22), proved by its scenario
-- ereboss-titan-does-not-return-when-an-opponent-leaves-with-a-creature-card-in-their-graveyard.
-- A card an effect brought into a subgame always did (CR 730.4a).
leftItsZone :: LeftTheGame.LeftTheGame -> Bool
leftItsZone l = case LeftTheGame.cause l of
  GameExit.OwnerLeft -> LeftTheGame.from l == Zone.Battlefield
  GameExit.IntoSubgame -> True

-- CR 400.7: the event group this turn in which this id stopped existing -- the
-- first logged GameEvent.Moved naming it among Moved.departures, or CR
-- 800.4a's GameEvent.LeftTheGame; Nothing while it has not left. A move naming
-- it among its own arrivals is Event.Record.recordMintedArrival's pseudo-move
-- minting it -- a token created (CR 111.2), a conjured card, a card exiled from
-- outside the game (CR 400.11b), or one a redirect diverted (CR 614.6,
-- Event.Mint.placeDiverted) -- not a departure.
-- The scenario
-- banisher-priest-token-copy-and-its-card-return-their-prisoners-together
-- proves Parun.Engine.MoveDuration.dueIn's reading of a token's.
departedIn :: ObjectId.ObjectId -> GameState.GameState -> Maybe EventGroup.EventGroup
departedIn oid gs =
  let left event = case event of
        GameEvent.Moved m -> Foldable.elem oid (Moved.departures m) && Foldable.notElem oid (Moved.arrivals m)
        GameEvent.LeftTheGame l -> LeftTheGame.object l == oid
        _ -> False
   in fmap LoggedEvent.group (Foldable.find (left . LoggedEvent.event) (Turn.eventsThisTurn gs))

-- CR 608.2h / 303.4b: hostWithLastKnown, kept only while the host was still
-- that object as the bearer last existed. A host that left before its bearer
-- did left it attached to nothing (CR 400.7, 704.5m), Spellweaver Volute's
-- ruling (2007-05-01); one that left with it or after it did not. Both leave
-- after the ability triggers, so departedIn's turn holds both departures. The
-- scenario spellweaver-volute-copies-nothing-when-its-card-is-exiled-in-response
-- proves the first, and
-- spellweaver-volute-token-copies-nothing-when-its-card-is-exiled-in-response
-- a token's, whose creation is no departure. A host leaving the game with its
-- owner (CR 800.4a) is placed the same way, the three Spellweaver Volute
-- scenarios whose card's owner concedes proving before, with and after.
hostAsLastExisted :: ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
hostAsLastExisted bearer gs = do
  host <- hostWithLastKnown bearer gs
  let present = Maybe.isJust (lookupObject host gs)
      leftNoEarlier = case (departedIn host gs, departedIn bearer gs) of
        (Just hostLeft, Just bearerLeft) -> hostLeft >= bearerLeft
        _ -> False
  Monad.guard (present || leftNoEarlier)
  pure host

-- CR 400.7's zone change itself, whatever its ends -- the exhaustive case its
-- readers share (arrivalIn, enteredBattlefieldChange, diedChange), so a
-- new GameEvent constructor is classified once rather than in each of them.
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
  GameEvent.Saddled _ -> Nothing
  GameEvent.Enlisted {} -> Nothing
  GameEvent.Crewed _ -> Nothing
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
  GameEvent.DieResultSettled _ -> Nothing
  GameEvent.RolledToVisit _ -> Nothing
  GameEvent.PlanarDieRolled _ -> Nothing
  GameEvent.TurnedUpOffDeck _ -> Nothing
  GameEvent.ChaosEnsued _ -> Nothing
  GameEvent.DaytimeChanged _ -> Nothing
  GameEvent.GameBegan -> Nothing
  GameEvent.ClassLevelSet _ -> Nothing
  GameEvent.Plotted _ -> Nothing
  GameEvent.BecameAttacked _ -> Nothing
  GameEvent.AttackersDeclared _ -> Nothing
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
  GameEvent.CardArrived _ -> Nothing

-- The RECIPIENT an event describes damage being dealt to, if it describes one --
-- CR 120.1's four recipients, undivided. damagedPlayer and damagedObject below
-- split this answer along CR 120.1's own line with Recipient.playerOf and
-- Recipient.objectOf, so the exhaustive GameEvent case and CR 120.8's fence are
-- written once and neither reader can drift from the other.
--
-- castOf's, discardOf's and enteredBattlefield's sibling, and here for their
-- import-graph reason: the callers are Parun.Engine.Quantity's
-- PlayersDealtDamage arm, Parun.Engine.Projection's fold for
-- Filter.DealtDamageThisTurn, Parun.Engine.Count.dealtDamageTo's for
-- Filter.DealtDamageTo, and damageInLog's for the finished turns.
--
-- The `amount > 0` test below is CR 120.8 -- "if a source would deal 0 damage, it does
-- not deal damage at all" -- and a FENCE rather than a reachable filter on the
-- pool as it stands: Resolve's DealDamage gates on `n > 0`, combat events are
-- built with amount > 0 (CR 510.1a), a fully prevented event is dropped rather
-- than shrunk to nothing (CR 615.6), and an amount rewrite that leaves 0 drops
-- the event too (Event.dealing).
--
-- The LifeLost event the same damage also files is deliberately not an arm. CR
-- 120.3a makes the life loss a RESULT of the damage rather than the damage, so
-- reading it would count an effect's bare "loses 2 life" as damage; and CR 120.3b's
-- infect damage causes no life loss at all, yet it is damage dealt to that player.
damageRecipient :: GameEvent.GameEvent -> Maybe Recipient.Recipient
damageRecipient = fmap fst . damageDealt

-- The same answer with the AMOUNT alongside it, which is what a total rather
-- than a tally wants -- lifeChangeOf's shape below, and the one exhaustive
-- GameEvent case both readings share.
damageDealt :: GameEvent.GameEvent -> Maybe (Recipient.Recipient, Natural.Type.Natural)
damageDealt event = case event of
  GameEvent.DamageDealt ev ->
    if DamageEvent.amount ev > 0
      then Just (DamageEvent.target ev, DamageEvent.amount ev)
      else Nothing
  -- CR 615.13's record of damage that did NOT happen, which is the opposite fact.
  GameEvent.DamagePrevented {} -> Nothing
  GameEvent.Regenerated {} -> Nothing
  -- CR 120.3a's result, not the damage; see the haddock above.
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
  GameEvent.Saddled _ -> Nothing
  GameEvent.Enlisted {} -> Nothing
  GameEvent.Crewed _ -> Nothing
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
  GameEvent.DieResultSettled _ -> Nothing
  GameEvent.RolledToVisit _ -> Nothing
  GameEvent.PlanarDieRolled _ -> Nothing
  GameEvent.TurnedUpOffDeck _ -> Nothing
  GameEvent.ChaosEnsued _ -> Nothing
  GameEvent.DaytimeChanged _ -> Nothing
  GameEvent.GameBegan -> Nothing
  GameEvent.ClassLevelSet _ -> Nothing
  GameEvent.Plotted _ -> Nothing
  GameEvent.BecameAttacked _ -> Nothing
  GameEvent.AttackersDeclared _ -> Nothing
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
  GameEvent.CardArrived _ -> Nothing

-- The PLAYER an event describes being dealt damage, if it describes one. CR
-- 120.1's damage with a Recipient.ToPlayer, which is the only recipient CR 120.3a
-- calls a player: damage to a permanent a player controls -- their creature, their
-- planeswalker, a battle they protect -- is not damage to them, and CR 120.3c and
-- CR 120.3h are what it is instead.
damagedPlayer :: GameEvent.GameEvent -> Maybe PlayerId.PlayerId
damagedPlayer event = damageRecipient event >>= Recipient.playerOf

-- The OBJECT an event describes being dealt damage, if it describes one --
-- damagedPlayer's twin over CR 120.1's other three recipients, read by
-- Parun.Engine.Projection to fill Filter.dealtDamageThisTurn.
--
-- Recipient.objectOf rather than a ToCreature-only case: CR 120.1 has an object
-- deal damage to a battle, a creature or a planeswalker alike, and the question
-- this answers is whether the object was dealt damage rather than which card
-- type it had when it was. CR 120.1a bounds the set to those three, so
-- Recipient.ToObject reaching here would be one of them under a tag that has not
-- been narrowed rather than a fourth kind of recipient.
damagedObject :: GameEvent.GameEvent -> Maybe ObjectId.ObjectId
damagedObject event = damageRecipient event >>= Recipient.objectOf

-- CR 702.117a / 608.2i: has this player or one of their teammates cast a spell
-- this turn? A read of the turn's cast log, and the reader is
-- Parun.Engine.Cost.candidateCostsGiven's surge offer. The turn scope is
-- TurnRegisters.events itself, which Parun.Engine.Engine.beginTurnOf clears at
-- the handoff.
--
-- Rule 702.117a's "another" needs no exclusion here: CR 601.2i files the cast
-- event at the END of casting, and this is asked at CR 601.2b, so the spell
-- being priced has filed nothing for its own offer to read.
--
-- CR 102.3's teammates through areOpponents rather than `== pid`, which rule
-- 702.117a's "you or one of your teammates" is what asks for.
yourTeamCastASpellThisTurn :: PlayerId.PlayerId -> GameState.GameState -> Bool
yourTeamCastASpellThisTurn pid gs =
  let castByYours event = case castOf event of
        Just cast -> not (areOpponents gs pid (SpellWasCast.player cast))
        Nothing -> False
   in Foldable.any (castByYours . LoggedEvent.event) (Turn.eventsThisTurn gs)

-- CR 702.137a / 608.2i: did an opponent of this player lose life this turn?
-- yourTeamCastASpellThisTurn's shape over the life-loss log, and the reader is
-- Parun.Engine.Cost.candidateCostsGiven's spectacle offer.
--
-- CR 119.3's loss and not a negative gain, lifeChangeOf's note below: a life
-- TOTAL back where it started leaves the loss on the log, which is what rule
-- 702.137a asks about.
--
-- Damage to a player is a life loss (CR 120.3a), and it reaches this log as its
-- own GameEvent.LifeLost from Parun.Engine.Damage, so no damage arm is needed
-- here.
opponentLostLifeThisTurn :: PlayerId.PlayerId -> GameState.GameState -> Bool
opponentLostLifeThisTurn pid gs =
  lifeChangedAmong LifeDirection.Lost (Turn.eventsThisTurn gs) (areOpponents gs pid) > 0

-- CR 702.76a / 608.2i: was a player dealt combat damage this turn by a source
-- that was then under this player's control and had any of these creature types?
-- opponentLostLifeThisTurn's shape over the damage log, and the reader is
-- Parun.Engine.Cost.candidateCostsGiven's prowl offer, which passes the SPELL's
-- creature types (rule 702.76a's "any of this spell's creature types").
--
-- Every clause is read off the DamageEvent's deal-time riders rather than off
-- the board now, which is rule 702.76a's own "at the time it dealt that damage".
-- Parun.Types.DamageEvent says why they are captured there.
--
-- `pid` exactly and not the team, which is rule 702.76a's "your control"; rule
-- 702.117a's "or one of your teammates" is the wording that would have widened
-- it, and prowl does not print it.
--
-- CR 120.8's zero fence rides in for free: the recipient is read through
-- damagedPlayer, whose damageDealt fold drops an event of 0, so damage that was
-- not dealt at all cannot turn a prowl cost on.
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

-- CR 702.173a / 608.2i: prowlDamageThisTurn's twin, whose clause asks for an
-- Assassin or a commander rather than for the spell's own creature types. The
-- reader is Parun.Engine.Cost.candidateCostsGiven's freerunning offer.
--
-- Rule 702.173a's "under your control" governs BOTH halves -- an Assassin you
-- control or a commander you control -- which is what the printed reminder text
-- says in its own words ("with an Assassin or commander"), so the controller
-- test sits ahead of the disjunction rather than inside one arm.
--
-- Rule 702.173a says "by a CREATURE" where rule 702.76a says "by a source", and
-- nothing here re-asks it: CR 510.1a has only attacking and blocking creatures
-- assign combat damage, so a combat DamageEvent's source was a creature when it
-- dealt it. There is no rider for a question no legal board can answer no.
freerunningDamageThisTurn :: PlayerId.PlayerId -> GameState.GameState -> Bool
freerunningDamageThisTurn pid gs =
  let freeran logged = case LoggedEvent.event logged of
        GameEvent.DamageDealt ev ->
          DamageEvent.kind ev == DamageKind.Combat
            && Maybe.isJust (damagedPlayer (LoggedEvent.event logged))
            && DamageEvent.dealtByController ev == Just pid
            && (Set.member Subtype.Assassin (DamageEvent.dealtByCreatureTypes ev) || DamageEvent.dealtByCommander ev)
        _ -> False
   in Foldable.any freeran (Turn.eventsThisTurn gs)

-- CR 120.1 / 608.2i: was this PLAYER dealt damage during the turn named? The
-- log fold damagedPlayer exists for, read by Parun.Engine.Quantity's
-- PlayersDealtDamage arm, which counts the seats it answers True for. The turn's extent is
-- turnLog's: Parun.Engine.Engine.beginTurnOf moves the log aside at the handoff.
-- A kind narrows the question to that damage alone (CR 510.2's combat damage),
-- and a card type to a permanent's of it. The perspective is turnLog's.
wasDealtDamage :: WhichTurn.WhichTurn -> Maybe PlayerId.PlayerId -> Maybe DamageKind.DamageKind -> Maybe CardType.CardType -> GameState.GameState -> PlayerId.PlayerId -> Bool
wasDealtDamage which perspective kind by gs pid =
  let counts event = damagedPlayer event == Just pid && eventCounts kind by event
   in Foldable.any (counts . LoggedEvent.event) (turnLog which perspective gs)

-- Parun.Types.DealtDamage's "which damage counts", the one reading of its `kind`
-- and `by`, a permanent's card type (CR 109.2) and so never a cycled card's.
-- Nothing admits every event.
damageCounts :: Maybe DamageKind.DamageKind -> Maybe CardType.CardType -> DamageEvent.DamageEvent -> Bool
damageCounts kind by ev =
  Foldable.all (== DamageEvent.kind ev) kind
    && Foldable.all (\x -> Set.member x (DamageEvent.dealtByCardTypes ev) && DamageEvent.dealtFromZone ev == Just Zone.Battlefield) by

-- damageCounts over the log, where only a damage event has a kind or a source.
eventCounts :: Maybe DamageKind.DamageKind -> Maybe CardType.CardType -> GameEvent.GameEvent -> Bool
eventCounts kind by event = case event of
  GameEvent.DamageDealt ev -> damageCounts kind by ev
  _ -> Maybe.isNothing kind && Maybe.isNothing by

-- CR 120.1 / 608.2i: how much damage was dealt to this PLAYER this turn --
-- wasDealtDamage's twin summing amounts where that one answers yes or
-- no, over the same damagedPlayer fold and the same CR 120.3a recipient. Rule
-- 702.54b's "the total damage your opponents have been dealt this turn" is the
-- reader, through Parun.Engine.Quantity's DamageDealtToPlayersThisTurn arm.
--
-- damageDealt and not damagedPlayer, because the AMOUNT is what a total wants;
-- damageRecipient is the same answer with it dropped. CR 120.8's `amount > 0`
-- fence lives in damageDealt, so a 0 contributes nothing here either. A kind and
-- a card type narrow the total as they narrow the yes or no.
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
-- wasDealtDamage's twin over CR 120.1's other three recipients, summing amounts
-- where that one asks a yes or no. Burning-Eye Zubera's "if 4 or more damage was
-- dealt to it this turn" reads DealtTo and Chandra, Fire of Kaladesh's "if
-- Chandra has dealt 3 or more damage this turn" DealtBy, through
-- Parun.Engine.Quantity's DamageDealtThisTurn arm.
--
-- The LOG and not Object.damage, which is the marks CR 120.3e leaves rather than
-- the damage that was dealt: CR 120.6 removes every mark on a regeneration and
-- CR 120.3d marks none at all for wither and infect, and in all three cases the
-- creature was still dealt the damage this counts. The log also outlives the id
-- CR 400.7 deletes as the creature dies, which is the whole case the Zubera asks
-- from. Its extent already IS the turn: Parun.Engine.Engine.beginTurnOf clears it
-- at the handoff and nothing else does. `admits` keeps only the events whose
-- source passes the caller's ObjectDamage.by, and `measure` is what each adds:
-- its amount, or its CR 120.10 excess.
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
-- and how much (CR 119.3).
--
-- castOf's, discardOf's, enteredBattlefield's and damageRecipient's sibling, and
-- here for their import-graph reason: the caller is Parun.Engine.Quantity's
-- LifeChanged arm.
--
-- The AMOUNT rides along because the question the caller asks is "how much", not
-- "how many times" -- CR 702.15e keeps two simultaneous lifelink gains separate
-- EVENTS, which is the right unit for a trigger and the wrong one for a total.
--
-- CR 119.9's zero is not fenced here, because nothing files one: the write every
-- gain goes through (Parun.Engine.Event.Life.gainLifeTotal) skips a zero, and
-- Parun.Engine.Damage's lifelink record guards its own amount.
lifeChangeOf :: LifeDirection.LifeDirection -> GameEvent.GameEvent -> Maybe (PlayerId.PlayerId, Natural.Type.Natural)
lifeChangeOf direction event =
  let toward side (LifeChange.MkLifeChange pid amount _ _ _) = if side == direction then Just (pid, amount) else Nothing
   in case event of
        GameEvent.LifeGained change -> toward LifeDirection.Gained change
        -- CR 119.3's other sign. A loss is not a negative gain: "the amount of life you
        -- gained this turn" is not reduced by life lost since, and a loss stays a loss
        -- whatever is gained after it (First Response's ruling, 2020-11-10).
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
        GameEvent.Saddled _ -> Nothing
        GameEvent.Enlisted {} -> Nothing
        GameEvent.Crewed _ -> Nothing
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
        GameEvent.DieResultSettled _ -> Nothing
        GameEvent.RolledToVisit _ -> Nothing
        GameEvent.PlanarDieRolled _ -> Nothing
        GameEvent.TurnedUpOffDeck _ -> Nothing
        GameEvent.ChaosEnsued _ -> Nothing
        GameEvent.DaytimeChanged _ -> Nothing
        GameEvent.GameBegan -> Nothing
        GameEvent.ClassLevelSet _ -> Nothing
        GameEvent.Plotted _ -> Nothing
        GameEvent.BecameAttacked _ -> Nothing
        GameEvent.AttackersDeclared _ -> Nothing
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
        GameEvent.CardArrived _ -> Nothing

-- CR 119.3 / 608.2i: how much life this player gained or lost during the turn
-- this log holds (turnLog). The log fold lifeChangeOf exists for.
--
-- SUMMED over the amounts rather than counted over the events, which is the whole
-- difference between this and the discard tally beside it.
lifeChangedIn :: LifeDirection.LifeDirection -> Seq.Seq LoggedEvent.LoggedEvent -> PlayerId.PlayerId -> Natural.Type.Natural
lifeChangedIn direction events pid = lifeChangedAmong direction events (== pid)

-- lifeChangedIn summed over every player the predicate admits -- the one fold
-- Parun.Engine.Quantity's LifeChanged arm and spectacle's
-- opponentLostLifeThisTurn share, so the two cannot answer "an opponent lost
-- life" differently.
lifeChangedAmong :: LifeDirection.LifeDirection -> Seq.Seq LoggedEvent.LoggedEvent -> (PlayerId.PlayerId -> Bool) -> Natural.Type.Natural
lifeChangedAmong direction events admits =
  Foldable.sum (fmap snd (filter (admits . fst) (Maybe.mapMaybe (lifeChangeOf direction . LoggedEvent.event) (Foldable.toList events))))

-- | The acts recorded as GameEvent.CountedAct rather than GameEvent.PlayerActed:
-- each carries a count, which a trigger watching it binds as its event amount.
-- PlayerAction.RollDice is a CountedAct only for a numbered die (CR 901.9d), so
-- it is not here (Parun.Engine.Event.Binding.eventBindingSlotsSometimes).
countedActions :: Set.Set PlayerAction.PlayerAction
countedActions = Set.fromList [PlayerAction.Clash, PlayerAction.Discover, PlayerAction.Scry, PlayerAction.ScryToBottom]

-- | CR 603.2: the Parun.Types.PlayerAction an event records, and who did it --
-- GameEvent.PlayerActed's own, and a GameEvent.CountedAct's, which carries a
-- count beside the act.
actOf :: GameEvent.GameEvent -> Maybe (PlayerActed.PlayerActed () PlayerId.PlayerId)
actOf event = case event of
  GameEvent.PlayerActed acted -> Just acted {PlayerActed.causedBy = ()}
  GameEvent.CountedAct counted -> Just PlayerActed.MkPlayerActed {PlayerActed.action = CountedAct.action counted, PlayerActed.player = CountedAct.player counted, PlayerActed.causedBy = ()}
  _ -> Nothing

-- | CR 603.2: the Parun.Types.PermanentAction an event records, and which
-- permanent did it -- GameEvent.PermanentActed's own, and a
-- GameEvent.TurnedFaceUp's (CR 708.7), which carries its turner and X.
permanentActOf :: GameEvent.GameEvent -> Maybe (PermanentAction.PermanentAction, ObjectId.ObjectId)
permanentActOf event = case event of
  GameEvent.PermanentActed acted -> Just (PermanentActed.action acted, PermanentActed.permanent acted)
  GameEvent.TurnedFaceUp turned -> Just (PermanentAction.TurnFaceUp, TurnedFaceUp.object turned)
  _ -> Nothing

-- CR 603.1b / 608.2i: how many DISTINCT acts of these this player has done this
-- turn -- Avatar Aang's four bendings, Surveillance Phantasm's scry or surveil.
-- lifeChangedIn's footing.
actionsDoneThisTurn :: Set.Set PlayerAction.PlayerAction -> GameState.GameState -> PlayerId.PlayerId -> Int
actionsDoneThisTurn acts gs pid =
  let actionOf event = case actOf event of
        Just acted | PlayerActed.player acted == pid -> Just (PlayerActed.action acted)
        _ -> Nothing
   in Set.size (Set.intersection acts (Set.fromList (Maybe.mapMaybe (actionOf . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs)))))

-- | How many of this turn's events the player is the one doing, off
-- actionsDoneThisTurn's log: CR 700.17's dilemmas faced (one
-- GameEvent.Instructed per spell or ability modes were chosen for) and CR
-- 700.13's crimes (one GameEvent.CommittedCrime per spell or ability).
doneThisTurn :: (GameEvent.GameEvent -> Maybe PlayerId.PlayerId) -> GameState.GameState -> PlayerId.PlayerId -> Int
doneThisTurn doer gs pid =
  Foldable.length (filter ((== Just pid) . doer . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs)))

-- | CR 700.17: who faced this dilemma, for doneThisTurn.
dilemmaFacer :: GameEvent.GameEvent -> Maybe PlayerId.PlayerId
dilemmaFacer event = case event of
  GameEvent.Instructed faced | Instructed.act faced == InstructedAct.FaceDilemma -> Instructed.player faced
  _ -> Nothing

-- | CR 608.2i: how many spells and abilities had a player do any of these this
-- turn, one that had several players or several of them done counting once.
instructedThisTurn :: Set.Set InstructedAct.InstructedAct -> GameState.GameState -> Int
instructedThisTurn acts gs =
  Set.size (Set.fromList (fmap Instructed.object (Maybe.mapMaybe (instructedAmong acts . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs)))))

-- | This event's record of a spell or ability having a player do any of these.
instructedAmong :: Set.Set InstructedAct.InstructedAct -> GameEvent.GameEvent -> Maybe Instructed.Instructed
instructedAmong acts event = case event of
  GameEvent.Instructed instructed | Set.member (Instructed.act instructed) acts -> Just instructed
  _ -> Nothing

-- | CR 700.13: who committed this crime, for doneThisTurn.
criminal :: GameEvent.GameEvent -> Maybe PlayerId.PlayerId
criminal event = case event of
  GameEvent.CommittedCrime crime -> Just (CommittedCrime.player crime)
  _ -> Nothing

-- | CR 700.14: the mana this player has spent this turn to cast spells, the
-- `after` of their latest GameEvent.Expended on the turn's log, or 0.
manaExpendedThisTurn :: GameState.GameState -> PlayerId.PlayerId -> Natural.Type.Natural
manaExpendedThisTurn gs pid =
  let reached event = case event of
        GameEvent.Expended expended | Expended.player expended == pid -> Just (Expended.after expended)
        _ -> Nothing
   in Maybe.fromMaybe 0 (Foldable.foldl' (\latest logged -> Foldable.asum [reached (LoggedEvent.event logged), latest]) Nothing (Turn.eventsThisTurn gs))

-- | CR 702.132a: the player other than `caster` who spent mana this turn to cast
-- `spell`, if any, off its GameEvent.Expended: a player chosen to assist who
-- paid nothing has none.
assistantOf :: ObjectId.ObjectId -> PlayerId.PlayerId -> GameState.GameState -> Maybe PlayerId.PlayerId
assistantOf spell caster gs =
  let helped event = case event of
        GameEvent.Expended expended | Expended.spell expended == spell && Expended.player expended /= caster -> Just (Expended.player expended)
        _ -> Nothing
   in Foldable.asum (fmap (helped . LoggedEvent.event) (Turn.eventsThisTurn gs))

-- CR 508.1a / 608.2i: how many distinct creatures this player declared as
-- attackers this turn, one declared in two combat phases once (Windbrisk
-- Heights' ruling, 2007-10-01). lifeChangedIn's footing -- a fold over
-- TurnRegisters.events, whose extent Parun.Engine.Engine.beginTurnOf's clearing makes "this turn".
--
-- The ATTACKING PLAYER is read off the event rather than resolved through CR
-- 506.2, because under the shared team turns option each player on the active
-- team is one (CR 805.10a), and "you attacked" names one of them (CR 805.10c).
--
-- CR 508.4's creature put onto the battlefield attacking stays out, only
-- Parun.Engine.Combat.declareAttackers appending the event -- the same scope
-- Parun.Engine.Count.declaredThisTurn reads.
attackersDeclaredThisTurn :: GameState.GameState -> PlayerId.PlayerId -> Natural.Type.Natural
attackersDeclaredThisTurn gs pid =
  Natural.length
    ( Set.toList
        ( Set.fromList
            (fmap AttackerDeclared.attacker (filter (\declared -> AttackerDeclared.attackingPlayer declared == pid) (Foldable.toList (attacksInLog (Turn.eventsThisTurn gs)))))
        )
    )

-- CR 508.1b / 508.3b: what that player declared creatures attacking this turn,
-- attackersDeclaredThisTurn's log and scope -- a target attacked in an earlier
-- combat phase (CR 500.8) stays, where Combat.declaredAttackedBy is cleared by CR
-- 511.3.
attackedThisTurnBy :: GameState.GameState -> PlayerId.PlayerId -> Set.Set AttackTarget.AttackTarget
attackedThisTurnBy gs pid =
  Set.fromList
    (fmap AttackerDeclared.target (filter (\declared -> AttackerDeclared.attackingPlayer declared == pid) (Foldable.toList (attacksInLog (Turn.eventsThisTurn gs)))))

-- CR 508.1a: a log's attacker declarations, in order.
attacksInLog :: Seq.Seq LoggedEvent.LoggedEvent -> Seq.Seq AttackerDeclared.AttackerDeclared
attacksInLog events =
  let attackOf event = case event of
        GameEvent.AttackerDeclared x -> Just x
        _ -> Nothing
   in Seq.fromList (Maybe.mapMaybe (attackOf . LoggedEvent.event) (Foldable.toList events))

-- CR 508.1a / 800.4i: the attacker declarations of this player's own most
-- recent turn (ownLastTurn), every attacking player's on it (CR 805.4). None
-- before their first turn has ended, nor once a departed player's next turn
-- would have begun (History.expiredLastTurns).
attacksInOwnLastTurn :: GameState.GameState -> PlayerId.PlayerId -> Seq.Seq AttackerDeclared.AttackerDeclared
attacksInOwnLastTurn gs = attacksInLog . declarationWindow gs AttackedDuring.TheirLastTurn

-- CR 508.1a / 509.1a: the log a window relative to this player spans.
-- TheirLastTurn is their own most recent turn's (lastTurnOf).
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
  AttackedDuring.TheirLastCombat -> lastCombat gs pid

-- CR 503.1 / 608.2i: the game's log after the beginning of this player's most
-- recent upkeep that has ended: the finished turns' logs (History.pastTurns),
-- then this turn's (Turn.runningLog, holding the suffix Interchangeable's
-- declaredBeforeThisTurn drops). An upkeep is theirs when its turn is (CR 805.4,
-- StepBegan.player), and has ended once a later step of that turn's player has
-- begun: one in progress is not their "last", ControlClock.SinceLastUpkeep's
-- reading at the beginning of an upkeep. Grand Melee's finished turns sit in
-- the order they closed rather than event order (CR 807.4b), which no board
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

-- CR 608.2i: every finished turn's log, then this turn's, oldest first.
gameLog :: GameState.GameState -> Seq.Seq LoggedEvent.LoggedEvent
gameLog gs = foldMap PastTurn.events (History.pastTurns (GameState.history gs)) <> Turn.runningLog gs

-- CR 506.1 / 500.8 / 608.2i: the log of this player's most recent combat phase
-- that has ended, none before their first. One in progress is not their "last",
-- sinceLastUpkeep's reading; one with no attack declared is, Territorial
-- Hellkite's ruling. A combat phase is theirs when its turn is (CR 805.4), and
-- another player's between is no part of it. Proved by the
-- territorial-hellkite scenarios.
lastCombat :: GameState.GameState -> PlayerId.PlayerId -> Seq.Seq LoggedEvent.LoggedEvent
lastCombat gs pid =
  -- Newest first: `ended` once a step after the combat being read is seen,
  -- `kept` the events since the last step read as outside it.
  let scan ended kept rest = case rest of
        [] -> []
        entry : older -> case LoggedEvent.event entry of
          GameEvent.StepBegan step -> case StepBegan.phase step of
            Phase.Combat CombatStep.BeginningOfCombat
              | ended && Turn.sharesTurn gs pid (StepBegan.player step) -> kept
              | otherwise -> scan True [] older
            Phase.Combat _ -> scan ended (entry : kept) older
            _ -> scan True [] older
          _ -> scan ended (entry : kept) older
   in Seq.fromList (scan False [] (Foldable.toList (Seq.reverse (gameLog gs))))

-- CR 508.1a / 509.1a / 509.1h: did this object play one of these parts in
-- combat in this player's window? Giant Turtle's "if it attacked during your
-- last turn", Shape of the Wiitigo's "if it attacked or blocked since your last
-- upkeep", Wiitigo's "if it has blocked or been blocked". Attacking and blocking
-- are declarations only, Filter.DeclaredThisTurn's footing: CR 508.4's creature
-- put onto the battlefield attacking, or CR 509.4's blocking, never did.
-- Becoming blocked is any road onto the status, wasBlockedThisTurn's reader.
declaredDuring :: GameState.GameState -> AttackedDuring.AttackedDuring -> Set.Set CombatPart.CombatPart -> PlayerId.PlayerId -> ObjectId.ObjectId -> Bool
declaredDuring gs during parts pid oid =
  let playedAs event = case event of
        GameEvent.AttackerDeclared declared | AttackerDeclared.attacker declared == oid -> Just CombatPart.Attacker
        GameEvent.BlocksDeclared declared | BlocksDeclared.blocker declared == oid -> Just CombatPart.Blocker
        _ | blockedAttacker event == Just oid -> Just CombatPart.BlockedCreature
        _ -> Nothing
   in Foldable.any (maybe False (\part -> Set.member part parts) . playedAs . LoggedEvent.event) (declarationWindow gs during pid)

-- CR 508.1a: the players during whose own most recent turn this object was
-- declared as an attacker, the Filter.View field
-- Filter.AttackedInControllersLastTurn reads.
attackedInOwnLastTurns :: ObjectId.ObjectId -> GameState.GameState -> Set.Set PlayerId.PlayerId
attackedInOwnLastTurns oid gs = Set.fromList (filter (\pid -> declaredDuring gs AttackedDuring.TheirLastTurn (Set.singleton CombatPart.Attacker) pid oid) (GameState.seating gs))

-- CR 508.1b / 800.4i: how many of these players attacked this player during
-- their OWN most recent turn -- Avenge's "a player attacked you during their
-- last turn", O-Kagachi, Vengeful Kami's "if that player attacked you during
-- their last turn". A departed player among them counts (CR 800.4i) until
-- attacksInOwnLastTurn expires it.
attackersInTheirLastTurn :: GameState.GameState -> [PlayerId.PlayerId] -> PlayerId.PlayerId -> Natural.Type.Natural
attackersInTheirLastTurn gs attackers victim = Natural.length (filter (\attacking -> attacked gs AttackedDuring.TheirLastTurn (Set.singleton AttackTargetKind.OfPlayer) attacking victim) attackers)

-- CR 508.1b / 508.5: did @attacking@ declare an attacker, in the window, at
-- @victim@ or at a permanent of one of these kinds @victim@ defended? Weathered
-- Sentinels' "players who attacked you during their last turn", Sandswirl
-- Wanderglyph's "attacked you or a planeswalker you control this turn". The
-- defender is the one the declaration recorded, so "you control" is read as the
-- attack was declared
-- (docs/decisions/whose-planeswalker-an-opponent-attacked-this-turn.md), proved by
-- data/scenarios/sandswirl-wanderglyph/cr-508-5-sandswirl-wanderglyph-stops-an-opponent-who-took-the-planeswalker-they-attacked.json.
-- Declarations only: CR 508.4's creature put onto the battlefield attacking
-- never "attacked".
attacked :: GameState.GameState -> AttackedDuring.AttackedDuring -> Set.Set AttackTargetKind.AttackTargetKind -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
attacked gs during kinds attacking victim =
  let rows = attacksInLog (declarationWindow gs during attacking)
   in Foldable.any
        (\row -> AttackerDeclared.attackingPlayer row == attacking && AttackerDeclared.defender row == victim && Set.member (attackTargetKind (AttackerDeclared.target row)) kinds)
        rows

-- CR 506.3: which of the three attackable things an announcement names, the
-- thing itself dropped. The mapping Parun.Types.AttackTargetKind's arms are named
-- for, and the reason a restriction can say "or planeswalkers you control"
-- without naming a planeswalker.
attackTargetKind :: AttackTarget.AttackTarget -> AttackTargetKind.AttackTargetKind
attackTargetKind target = case target of
  AttackTarget.OfPlayer {} -> AttackTargetKind.OfPlayer
  AttackTarget.OfPlaneswalker {} -> AttackTargetKind.OfPlaneswalker
  AttackTarget.OfBattle {} -> AttackTargetKind.OfBattle

-- CR 509.1h / 608.2i: did this OBJECT become a blocked creature this turn?
-- attackersDeclaredThisTurn's footing over the other combat log, and its extent
-- is the turn for the same reason: Parun.Engine.Engine.beginTurnOf clears
-- TurnRegisters.events at the handoff and nothing else does.
--
-- The LOG and not Combat.blockers, which rule 509.1h's last sentence is why: a
-- creature remains blocked after every blocker leaves combat, and the combat
-- record is emptied at the end of combat besides. The log also outlives the id CR
-- 400.7 deletes as the creature dies, which is the case Fyndhorn Druid's
-- intervening "if" asks from, through Parun.Engine.Quantity's WasBlockedThisTurn
-- arm.
--
-- Every road onto the blocked status records the event, so an `any` is the whole
-- question: CR 509.1a's declaration, CR
-- 509.1h's effect, CR 509.4's blocker put onto the battlefield, and an effect's
-- reassignment under CR 509.3b -- Parun.Engine.Combat's declareBlockers,
-- becomeBlocked, putOntoBattlefieldBlocking, switchBlockers and blockAttacker.
wasBlockedThisTurn :: GameState.GameState -> ObjectId.ObjectId -> Bool
wasBlockedThisTurn gs oid = Foldable.any ((== Just oid) . blockedAttacker . LoggedEvent.event) (Turn.eventsThisTurn gs)

-- CR 608.2i: how many events of a log (turnLog) the reader says happened to
-- this object.
timesIn :: Seq.Seq LoggedEvent.LoggedEvent -> (GameEvent.GameEvent -> Maybe ObjectId.ObjectId) -> ObjectId.ObjectId -> Integer
timesIn events happenedTo oid = toInteger (Foldable.length (Seq.filter ((== Just oid) . happenedTo . LoggedEvent.event) events))

-- The permanent an event records becoming tapped (CR 701.26a).
tappedOf :: GameEvent.GameEvent -> Maybe ObjectId.ObjectId
tappedOf event = case event of
  GameEvent.BecameTapped t -> Just (BecameTapped.permanent t)
  _ -> Nothing

-- The permanent an event records a mutating creature spell merging with (CR
-- 702.140d).
mutatedOf :: GameEvent.GameEvent -> Maybe ObjectId.ObjectId
mutatedOf event = case event of
  GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Mutate oid _ _ _ _) -> Just oid
  _ -> Nothing

-- The permanent an event records regenerating (CR 701.19a).
regeneratedOf :: GameEvent.GameEvent -> Maybe ObjectId.ObjectId
regeneratedOf event = case event of
  GameEvent.Regenerated r -> Just (Regenerated.permanent r)
  _ -> Nothing

-- The creature an event records being declared as an attacker (CR 508.1a).
declaredAttackerOf :: GameEvent.GameEvent -> Maybe ObjectId.ObjectId
declaredAttackerOf event = case event of
  GameEvent.AttackerDeclared x -> Just (AttackerDeclared.attacker x)
  _ -> Nothing

-- The tap for mana an event records (CR 106.12a).
tappedForManaOf :: GameEvent.GameEvent -> Maybe TappedForMana.TappedForMana
tappedForManaOf event = case event of
  GameEvent.TappedForMana tapped -> Just tapped
  _ -> Nothing

-- The attacker an event records BECOMING blocked (CR 509.1h).
--
-- GameEvent.BecameBlocking is not a second arm: it names the creature that became
-- BLOCKING (CR 509.1g), which is the other side of the same declaration and a
-- different object.
blockedAttacker :: GameEvent.GameEvent -> Maybe ObjectId.ObjectId
blockedAttacker event = case event of
  GameEvent.AttackerBlocked x -> Just (AttackerBlocked.attacker x)
  _ -> Nothing

-- | One ask for up to `ceiling_` of `candidates`, through a prompt whose
-- answer `member` reads. FILTERED, not trusted: an answer naming an object
-- never offered is dropped. One naming more than the ceiling is CR 608.2d's
-- illegal option, so it is asked again rather than trimmed; a repeat of a
-- refused answer, which a pure decider gives, is taken as the empty answer an
-- up-to count always admits, so the engine never picks which of the named
-- objects stay. Keyed on the answer narrowed to the offer, so the recursion
-- terminates. The list carries the offer's order, CR 608.2f's APNAP order
-- where a Set does not.
chooseUpTo :: (r -> ObjectId.ObjectId -> Bool) -> Maybe Natural.Type.Natural -> [ObjectId.ObjectId] -> Prompt.Prompt r -> Game.Game [ObjectId.ObjectId]
chooseUpTo member ceiling_ candidates prompt =
  let again rejected = do
        answer <- choose prompt
        let given = filter (member answer) candidates
        if maybe True (Natural.length given <=) ceiling_
          then pure given
          else
            if Set.member given rejected
              then pure []
              else again (Set.insert given rejected)
   in again Set.empty

-- | Picks one at a time, each ask through `pickOne` over the candidates
-- `admitted` lets join the picks so far, until it declines, nothing fits, or
-- `left` runs out: Parun.Types.TotalCap's posture, where no answer can break
-- the bound and every set within it is reachable. The picks in the order
-- made.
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
-- `amount`: the one place a HowMany is asked, shared by
-- Parun.Engine.Resolve.Common's chosenPermanents and chooseCardFromAmong and by
-- Parun.Engine.Event's as-enters exile (CR 614.1c). A chooser ref naming no
-- seat, or several, picks nothing (CR 101.3) whatever the count; one naming a
-- seat is asked through `chooser` only where a real choice remains, so CR
-- 800.4g's reassignment is never asked for a choice with one answer.
--
-- Exactly: every candidate where there are as many as the count or fewer --
-- CR 608.2d leaves one legal answer at as many, and CR 609.3 takes what there
-- is at fewer -- and otherwise ONE ask per pick, each over the candidates the
-- earlier picks left, since "two cards" names two different cards (CR 608.2c's
-- rules of English). Each ask is `one_`'s: chooseAmong over a prompt, or
-- Parun.Engine.Resolve.Common's offer by pile (CR 406.4).
-- One seat answering several asks in sequence is the same decision as one
-- simultaneous choice of that many, CR 101.4c leaving the order to that
-- player.
--
-- UpTo: ONE ask over every candidate, skipped at none and at a ceiling of zero,
-- where the empty set is the only answer (CR 101.3, CR 609.3), and asked at
-- one, where declining is a second answer, through chooseUpTo.
--
-- Exactly under `admits`: each ask offers only the candidates the earlier picks
-- admit, the rest are taken unasked once they all fit together (CR 608.2d; no
-- card has as many candidates as its count and two that clash), and the picks
-- stop short of the count where none is left (CR 609.3). A bound under which
-- an early pick could strand the count is kept out of card data by
-- Parun.EffectLintSpec's "no chosen card states a total its pick cannot read".
-- Proved by the scenarios "Celestial Judgment offers no second creature of a
-- power already spared" and "Celestial Judgment spares one creature of each
-- power".
--
-- UpTo under `admits` (the picks so far, and whether a candidate may join
-- them: Parun.Types.ChosenCardFromAmong's total, onePer and differentIn,
-- Parun.Types.ChosenPermanents' total): one ask PER PICK through pickWithin,
-- each offering only the candidates the earlier picks admit and each
-- declinable, so no answer can break the bound and every set within it is
-- reachable -- in any order, but that a pick weighing less than nothing (CR
-- 107.1b) comes before the one it makes room for.
-- Proved by the scenarios "Michelangelo's Technique offers a second card only
-- within the mana value left", "Sanar, Innovative First-Year offers no
-- second card of a color already answered for" and "Rip, Spawn Hunter offers
-- no second card of a power already taken".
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

-- CR 702.103b: "as a spell cast bestowed is put onto the stack, it becomes an
-- Aura enchantment and gains enchant creature". The designation the projection
-- mints those three modifications from (Projection.bestowGathered), stamped by
-- Parun.Engine.Cast.castProposed the moment the announcement CR 601.2b settles
-- on the bestow candidate, which is the earliest point anything knows, and read
-- from CR 601.2c's target choice onward. Parun.Engine.Cast.proposedUnder and
-- Parun.Engine.Cost.withOptionalAdditions stamp a board they only read, to judge
-- the candidate before it is chosen.
--
-- The rule says "as [it] is put onto the stack", one step earlier than this
-- (CR 601.2a). Nothing can observe the difference: every rule that asks whether
-- the spell is an Aura -- CR 601.2c's targets, CR 608.2b's re-check, CR 608.3c's
-- move -- is asked after CR 601.2b, and a proposal that rewinds takes the stamp
-- back with the spell (`reject` restores the pre-move state).
--
-- An idempotent write of a field no layer computes, Parun.Engine.Cost.stampPaidCosts' shape, and one
-- direction only: rule 702.103a's choice is available while casting and never
-- after, so nothing here can set it back.
stampBestowed :: ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampBestowed sid gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.bestowed = True}) sid (GameState.objects gs)
    }

-- | The player a row stores: who controlled the permanent when it phased out
-- (CR 702.26a), whichever schedule the row is on.
storedPlayer :: PhasedOut.PhasedOut -> PlayerId.PlayerId
storedPlayer row = case row of
  PhasedOut.Directly pid -> pid
  PhasedOut.Indirectly pid -> pid
  PhasedOut.Orphaned pid -> pid
  PhasedOut.Until pid _ _ -> pid
