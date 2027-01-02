{-# LANGUAGE Safe #-}

-- applyOneEffect's arms from moveToZone to bid, one function per Effect
-- constructor. Each takes the recursion of Parun.Engine.Resolve.Effect it calls
-- back into, then the resolution, then the constructor's fields.
module Parun.Engine.Resolve.Arms.Zones where

import Control.Monad ((>=>))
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
import qualified Parun.Engine.Attach as Attach
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Claim as Claim
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Departure as Departure
import qualified Parun.Engine.Discover as Discover
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Choice as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Create as Event
import qualified Parun.Engine.Event.Entry as Event
import qualified Parun.Engine.Event.Library as Event
import qualified Parun.Engine.Event.Move as Event
import qualified Parun.Engine.Event.Outside as Event
import qualified Parun.Engine.Event.Propose as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Event.Switch as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Foretell as Foretell
import qualified Parun.Engine.Fragmented as Fragmented
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.MoveDuration as MoveDuration
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Plot as Plot
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Removal as Removal
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Resolve.Common as Common
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Restamp as Restamp
import qualified Parun.Engine.Sticker as Sticker
import qualified Parun.Engine.Warp as Warp
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActiveCopyCast as ActiveCopyCast
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Again as Again
import qualified Parun.Types.AnnouncedChoice as AnnouncedChoice
import qualified Parun.Types.Ante as Ante
import qualified Parun.Types.AnyNumberDiscard as AnyNumberDiscard
import qualified Parun.Types.AnyNumberMatching as AnyNumberMatching
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.Arrange as Arrange
import qualified Parun.Types.Ballot as Ballot
import qualified Parun.Types.BallotChoice as BallotChoice
import qualified Parun.Types.Bid as Bid
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardGuess as CardGuess
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.ChangeCommander as ChangeCommander
import qualified Parun.Types.CharacteristicGuess as CharacteristicGuess
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.Clash as Clash
import qualified Parun.Types.CommanderChange as CommanderChange
import qualified Parun.Types.Connive as Connive.Type
import qualified Parun.Types.Consequence as Consequence
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.CopyChoice as CopyChoice
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Discover as Discover.Type
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryHost as EntryHost
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.ExchangeCardZones as ExchangeCardZones
import qualified Parun.Types.ExchangeOwnership as ExchangeOwnership
import qualified Parun.Types.ExchangeValues as ExchangeValues
import qualified Parun.Types.ExchangeZones as ExchangeZones
import qualified Parun.Types.ExchangedValue as ExchangedValue
import qualified Parun.Types.ExchangedZones as ExchangedZones
import qualified Parun.Types.ExileLooker as ExileLooker
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.ExiledCopy as ExiledCopy
import qualified Parun.Types.ExtraVotes as ExtraVotes
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameOutcome as GameOutcome
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantCopyCast as GrantCopyCast
import qualified Parun.Types.GrantLookAtExiled as GrantLookAtExiled
import qualified Parun.Types.GrantPlayFromExile as GrantPlayFromExile
import qualified Parun.Types.GrantZone as GrantZone
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Guess as Guess
import qualified Parun.Types.GuessAnswer as GuessAnswer
import qualified Parun.Types.GuessOver as GuessOver
import qualified Parun.Types.GuessSubject as GuessSubject
import qualified Parun.Types.HandedChoice as HandedChoice
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeExchange as LifeExchange
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.Links as Links
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.LookAt as LookAt
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.LoopPick as LoopPick
import qualified Parun.Types.LoopPool as LoopPool
import qualified Parun.Types.MakeForetold as MakeForetold
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.MillTally as MillTally
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.NamedCopySource as NamedCopySource
import qualified Parun.Types.NumberFloor as NumberFloor
import qualified Parun.Types.NumberGuess as NumberGuess
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.OfferNamedCopy as OfferNamedCopy
import qualified Parun.Types.OnePer as OnePer
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.OutsideOffer as OutsideOffer
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayBudget as PlayBudget
import qualified Parun.Types.PlayPermissionOrigin as PlayPermissionOrigin
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.PutSticker as PutSticker
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Relocation as Relocation
import qualified Parun.Types.RemoveCommanderDamage as RemoveCommanderDamage
import qualified Parun.Types.RemoveFromGame as RemoveFromGame
import qualified Parun.Types.Repeat as Repeat
import qualified Parun.Types.RepeatIf as RepeatIf
import qualified Parun.Types.RepeatPicks as RepeatPicks
import qualified Parun.Types.Resolution as Resolution
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Reveal as Reveal
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.Runner as Runner
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SecretChoice as SecretChoice
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.SetOwner as SetOwner
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpeedDecrease as SpeedDecrease
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Surveil as Surveil
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Vote as Vote
import qualified Parun.Types.VoteChoices as VoteChoices
import qualified Parun.Types.VoteFinished as VoteFinished
import qualified Parun.Types.VoteObjects as VoteObjects
import qualified Parun.Types.VotePlayers as VotePlayers
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZonePair as ZonePair
import qualified Parun.Types.ZoneScope as ZoneScope

moveToZone :: Settle.Settle -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> MoveToZone.MoveToZone (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
moveToZone settle resolution chosen (MoveToZone.MkMoveToZone ref zone entry mSlot origin placement duration piling) =
  let -- CR 400.7: the funnel mints a new incarnation in `zone`, owner-relative
      -- (CR 400.3). The riders (CR 110.5b), the library position (CR 401.2) and
      -- the controller (CR 110.2a) are handed to it rather than written
      -- afterward, so that CR 614.1c's entry loop and the Moved snapshot read
      -- the settled values. Answers the fold's state: the ids that have arrived
      -- so far, and the incarnations in reverse, empty for a member that did
      -- not arrive.
      --
      -- CR 608.2f makes the whole sweep ONE event: each member is judged
      -- against `asOf`, the board the event began on, and `sofar`, the members
      -- that have already arrived out of it.
      --
      -- `asOf` is `before`, but for a batch that is one part of a larger event
      -- (Common.onOneBoard, Common.applyClause), whose earlier parts it does
      -- not show: what was in force there applies to each member's entry though
      -- it has since gone, and what has arrived since does not (CR 614.4,
      -- 614.17a).
      moveOne mover mAttack mBlocked frozen before asOf (sofar, acc) (target, (position, above)) = do
        let (under, putter) = mover target
        hosted <- chosenHost (Maybe.fromMaybe (Resolution.controller resolution) under) frozen asOf sofar target
        mNew <- case hosted of
          -- CR 303.4g: nothing it may enchant, so the Aura stays where it is.
          Nothing -> pure Seq.empty
          Just seed -> Event.changeZoneEnteringIn settle {Settle.entering = State.modify' . Common.linkCraftMaterials (Resolution.resolving resolution)} (Just asOf) sofar seed (specifiedSeat (Maybe.fromMaybe (Resolution.controller resolution) under) frozen) (Resolution.source resolution) target zone position frozen under putter
        -- Empty where the move was cancelled (CR 614.6) or the id was already
        -- gone (CR 603.7c).
        Foldable.for_ mNew $ \newId -> do
          -- CR 401.7: LibraryPlacement.Beneath's depth; Game.sinkInLibrary
          -- clamps it.
          Monad.when (above > 0) $ do
            landedIn <- State.gets (Game.lookupObject newId)
            Foldable.for_ landedIn $ \obj ->
              Monad.when (Object.zone obj == Zone.Library) $
                State.modify' (Game.sinkInLibrary (Natural.toIntSaturating above) (Object.owner obj) newId)
          -- CR 508.4: not a declaration, so attack triggers see nothing
          -- (CR 508.3a).
          Foldable.for_ mAttack (\specified -> Combat.putOntoBattlefieldAttacking specified newId)
          -- CR 509.4, whose no-op cases (CR 506.3e, 509.4a) Combat decides.
          Foldable.for_ mBlocked (\blocked -> Combat.putOntoBattlefieldBlocking blocked newId)
          -- CR 610.3: a move with a duration registers what arrived against the
          -- event that ends it and the zone it came from;
          -- Parun.Engine.MoveDuration performs the return. Per ARRIVAL, so both
          -- cards of a melded permanent come back (CR 713.8c).
          Foldable.for_ duration $ \lasting ->
            Foldable.for_ (Game.lookupObject target before) $ \obj ->
              State.modify' (MoveDuration.watchArrival resolution before lasting (Object.zone obj) newId)
          -- CR 400.7 / 607.5: which object's effect put this permanent onto the
          -- battlefield, with which of its abilities, and which keyword minted
          -- that ability. Read off where the incarnation landed, so a
          -- redirected move records nothing.
          landed <- State.gets (fmap Object.zone . Game.lookupObject newId)
          Monad.when (landed == Just Zone.Battlefield) $ do
            State.modify' (Common.linkEntrant (Resolution.resolving resolution) (Resolution.source resolution) newId)
            State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.enteredUsing = Common.resolvingKeyword (Resolution.resolving resolution) g}) newId (GameState.objects g)})
        -- CR 614.1c / 616.1g: the member's as-enters effects run before the
        -- next member's entry applies. What follows an entry waits for the
        -- batch (CR 614.12, 616.1), run below once the bracket has closed
        -- (docs/decisions/what-follows-a-replaced-entry-is-its-own-event.md).
        -- CR 614.13b's exclusion of later library members from a mill is not
        -- needed: every as-enters mill asks a kicker, and only a spell is
        -- kicked (CR 702.33d).
        Settle.entryEffects settle (== EntryRun.AsEnters)
        pure (Foldable.foldr Set.insert sofar mNew, mNew : acc)
      -- CR 303.4f's choice for an Aura, and CR 301.5b's for an Equipment, put
      -- onto the battlefield "attached to" a host the effect describes
      -- (EntryHost.Chosen): the permanent's own entryHostsFor narrowed by the
      -- effect's filter. Chosen by the player it enters under or the one the
      -- effect names instead (CR 800.4g), or drawn at random.
      --
      -- Asked here rather than inside the funnel because the filter is read in
      -- this resolution's context. Answers the funnel's seed: Nothing for
      -- CR 303.4g's "remains in its current zone", and Just Nothing for every
      -- move the rider does not narrow, which the funnel seats itself. Judged
      -- on `asOf`, before any member moved, minus the members
      -- (Attach.hostStands, CR 608.2f). Players are never admitted: the filter
      -- describes objects.
      --
      -- CR 303.4i: EntryHost.Specified narrows the same offer to the objects or
      -- players the slot names.
      --
      -- A transformed entry is judged on its back face (CR 712.11a,
      -- Attach.showingFace).
      chosenHost mover riders asOf sofar target = do
        live <- State.get
        let board = Event.batchBoard target (Just asOf) live
            now = if EntryRiders.transformed riders then Attach.showingFace (fmap Face.name (Game.cardOf target board >>= Card.backFace)) target board else board
            isAura = Set.member (Subtype.Listed ListedSubtype.Aura) (Projection.subtypesOf target now)
            isEquipment = Set.member (Subtype.Listed ListedSubtype.Equipment) (Projection.subtypesOf target now)
            narrowed
              | zone == Zone.Battlefield,
                Maybe.isNothing (EntryRiders.faceDown riders),
                isAura || isEquipment = do
                  let hosts = Common.hostsNamed resolution riders live now (filter (Attach.hostStands sofar live) (Attach.entryHostsFor mover target now))
                  chosenOne <- pickHost mover riders target hosts
                  pure $ case chosenOne >>= \h -> Attach.entryAttachmentFor mover target h now of
                    Just attachment -> Just (Just attachment)
                    -- CR 301.5e: an Equipment with no legal host enters
                    -- unattached; an Aura stays put (CR 303.4g, 303.4i).
                    Nothing
                      | isAura -> Nothing
                      | otherwise -> Just Nothing
              | otherwise = pure (Just Nothing)
        if Maybe.isJust (EntryRiders.attachedTo riders) then narrowed else pure (Just Nothing)
      -- chosenHost's choice among the hosts already narrowed, for `subject`.
      pickHost mover riders subject hosts =
        let byChoice chooser
              | Foldable.null hosts = pure Nothing
              | otherwise = do
                  asked <- maybe (pure (Just mover)) (Common.askedChooser resolution) chooser
                  maybe (pure Nothing) (\who -> Attach.chooseEntryHost who subject hosts) asked
         in case EntryRiders.attachedTo riders of
              Just (EntryHost.Chosen CardSelection.AtRandom _ _) -> fmap (fmap Recipient.ToObject) (Game.drawAmong Prompt.RandomObject (Maybe.mapMaybe Recipient.objectOf hosts))
              Just (EntryHost.Chosen CardSelection.ByChoice chooser _) -> byChoice chooser
              Just (EntryHost.Specified {}) -> byChoice Nothing
              Nothing -> byChoice Nothing
      -- CR 303.4f, 303.4i: the same choice for what becomes an Aura only as it
      -- enters, made once it is one (Entry.seatEnteringAura; Flickerform's
      -- ruling, 2013-07-01;
      -- cr-303-4f-flickerform-returns-a-copy-enchantment-attached-to-the-creature-it-returned,
      -- cr-303-4f-a-copy-enchantment-infectious-rage-returns-is-attached-to-a-creature-drawn-at-random).
      specifiedSeat mover riders = do
        Monad.guard (Maybe.isJust (EntryRiders.attachedTo riders))
        Just $ \entrant board hosts -> do
          live <- State.get
          pickHost mover riders entrant (Common.hostsNamed resolution riders live board hosts)
      -- The context a CHOICE's candidates are filtered in, with the
      -- resolution's own slots, so "from among them" finds what an earlier
      -- clause named.
      chooseContext g = Slots.effectContext g resolution (Slots.slotBindings (Resolution.resolving resolution) g)
   in do
        -- CR 610.3a / 610.3b: where the specified event has already happened,
        -- the object doesn't move; nor where a watched target is gone or
        -- illegal (CR 608.2b, MoveDuration.watchedObject). Ahead of the GATHER,
        -- so nobody is asked CR 608.2d's choice either.
        declined <- State.gets (\gs -> Foldable.any (\lasting -> MoveDuration.hasHappened lasting resolution gs) duration)
        Monad.unless declined $ do
          -- CR 608.2f / 614.17a: a pick is offered by what could enter as the
          -- event began (`asOf` below), the board the move is judged on.
          eventBoard <- Common.actionBoard (Resolution.resolving resolution) (Resolution.source resolution)
          -- Gathered first and moved second, so the CR 608.2d and CR 401.4
          -- questions are asked of the whole batch.
          let gather r = case r of
                -- Not through objectRefObjects, which never reads slotOne,
                -- where an earlier effect of this same resolution binds its
                -- object. A declared target is read out of `chosen` behind
                -- CR 608.2b's re-validation; a slot `chosen` does not mention
                -- was never targeted and is read live.
                ObjectRef.InSlot slot -> Common.fromAmongMembers (Resolution.legal resolution) (Resolution.resolving resolution) chosen slot
                -- Read off the pre-move state (CR 608.2c), so a later clause's
                -- "the rest" sees the same group and finds these cards gone
                -- (CR 400.7), one put back into the library it was looked at in
                -- included (CR 701.20d, Event.forgetShown).
                ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong slot filter_ first) -> do
                  members <- Common.fromAmongMembers (Resolution.legal resolution) (Resolution.resolving resolution) chosen slot
                  gs <- State.get
                  pure ((if first then take 1 else id) (Slots.matchingFromAmong resolution gs filter_ members))
                -- The resolving controller's own hand, not objectRefObjects'
                -- planar team's: the controller cannot move a teammate's cards
                -- (CR 810.5; docs/decisions/a-planes-you-is-the-planar-team.md;
                -- data/scenarios/planechase/cr-810-5-pools-of-becoming-bottoms-only-the-planar-controller-s-hand.json).
                ObjectRef.EachCardInYourHand -> State.gets (Game.cardsIn Zone.Hand (Resolution.controller resolution))
                -- Gathered in the order written, before anything moves, so the
                -- members move as ONE batch (CR 608.2f).
                ObjectRef.AllOf refs -> Common.allOf gather resolution refs
                -- Swept or asked ONCE off the pre-move state (CR 608.2c,
                -- 608.2f). Only a slot read needing fromAmongMembers' single
                -- binding belongs in an arm above.
                _ -> Common.askingObjects offered Nothing resolution chosen r
              -- CR 608.2d: a pick is offered only what this resolution can
              -- cause to be exiled, or what can enter the battlefield.
              offered
                | zone == Zone.Battlefield = Common.Possible State.get (\oid live -> Common.canEnter resolution entry oid (Event.batchBoard oid (Just eventBoard) live))
                | zone == Zone.Exile = Common.Possible State.get (Common.mayBeActedOn CausedAct.Exile resolution)
                | otherwise = Common.Present
          -- A move stating its origin finds only what is in that zone.
          gathered <- gather ref
          gathering <- State.get
          let present = filter (\target -> Foldable.all (\from -> Game.zoneOf target gathering == Just from) origin) gathered
          -- CR 701.24a: a shuffled pile moves in the order Prompt.Shuffle
          -- answers, so the CR 400.7 incarnations arrive in no order a player
          -- knows.
          targets <- case present of
            _ : _ : _ | piling == Piling.Shuffled -> Game.honourShuffle present <$> Game.ask (Prompt.Shuffle present)
            _ -> pure present
          -- CR 608.2h: a depth's amount is read once, off the pre-move board.
          depthBoard <- State.get
          let depthOf quantity =
                maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor (Slots.effectViewOf resolution depthBoard) (chooseContext depthBoard) depthBoard (Resolution.resolving resolution) (Resolution.source resolution) quantity)
          arrivals <- Common.settleArrivals (Common.askedChooser resolution) depthOf zone placement targets
          -- The batch's own board, read after CR 401.4's arrangement asks (which
          -- move nothing) and before any member does.
          before <- State.get
          -- The board the event this batch is part of began on: `before`, or a
          -- loop action's or simultaneous clause's (Common.onOneBoard).
          asOf <- Common.actionBoard (Resolution.resolving resolution) (Resolution.source resolution)
          -- CR 701.40e's own three conditions, read off that same board, or a
          -- walk down a library; applied at `arrived` below.
          let manifested = fmap FaceDownState.reason (EntryRiders.faceDown entry) == Just FaceDownReason.Manifested
              fromOwnLibrary target = case Game.lookupObject target before of
                Just obj -> Object.zone obj == Zone.Library && Object.owner obj == Resolution.controller resolution
                Nothing -> False
              walked = case ref of
                ObjectRef.TopOfLibraryUntil {} -> True
                _ -> False
              oneAtATime =
                Foldable.length arrivals > 1
                  && (walked || (zone == Zone.Battlefield && manifested && Foldable.all (fromOwnLibrary . fst) arrivals))
          -- CR 608.2h: the riders' counts, and the players a granted ability
          -- names, are settled ONCE off that same board and before the fold, so
          -- no member can see how many counters an earlier one arrived with
          -- (CR 608.2f).
          let granting = entry {EntryRiders.characteristics = fmap (Common.bakeAtGrant (Common.oneSeat resolution before) (Slots.objectRefObjects resolution before)) (EntryRiders.characteristics entry)}
              frozen = Common.freezeRiders (Slots.effectViewOf resolution before) (chooseContext before) before (Resolution.resolving resolution) (Resolution.source resolution) granting
          -- CR 509.4: the attacking creature the effect SPECIFIED. Read once,
          -- ahead of the fold and off the pre-move board (CR 608.2f). Exactly
          -- one object or nothing.
          mBlocked <- Common.entryBlock (Resolution.legal resolution) (Resolution.resolving resolution) chosen entry
          -- CR 508.4, read ONCE off the same pre-move board.
          let mAttack = Common.entryAttack (Resolution.legal resolution) (Resolution.resolving resolution) entry before
              -- CR 110.2a: whose control each object enters under and who puts
              -- it there. Read once, off the pre-move board.
              handover = Common.entryHandover resolution before (EntryRiders.under entry)
          -- ONE event (CR 608.2f), which CR 603.2c's batch conditions read.
          -- Around the FOLD alone; the gathers above only ask.
          --
          -- CR 701.40e is the one exception in the rules: cards manifested from
          -- a library go one at a time, each its own event with its own board
          -- and riders, so the second card's CR 614.12 determination counts the
          -- first. The board each leaves is filed before the next enters
          -- (CR 603.4; data/scenarios/trigger's Ethereal Ambush scenario).
          -- Several cards out of the manifester's own library only (CR 400.3).
          --
          -- Laelia, the Blade Reforged's ruling of 2024-06-07 adds a second:
          -- cards moved "until" one of them matches go one at a time, and one
          -- player's walk ends before the next player's begins
          -- (docs/decisions/whether-players-exiling-cards-until-go-in-step.md;
          -- data/scenarios/moves-together's Laelia scenarios). Which cards a
          -- walk takes is still settled up front.
          arrived <- case handover of
            Nothing -> pure []
            Just mover
              | oneAtATime -> fmap Foldable.concat . Traversable.for arrivals $ \arrival -> do
                  now <- State.get
                  let riders = Common.freezeRiders (Slots.effectViewOf resolution now) (chooseContext now) now (Resolution.resolving resolution) (Resolution.source resolution) entry
                  fmap (reverse . snd) (Event.simultaneously (moveOne mover mAttack mBlocked riders now now (Set.empty, []) arrival) <* Settle.entryEffects settle (const True) <* State.modify' Trigger.fileBoards)
              | otherwise -> do
                  -- CR 616.1 / 101.4c: the order the members' entries apply in,
                  -- or their other moves ask in.
                  ordered <-
                    if zone == Zone.Battlefield
                      then Event.orderEntries (fst . mover) (Set.fromList (fmap fst arrivals)) (fmap fst arrivals)
                      else pure (fmap fst (Event.inAskingOrder before (fmap (\(oid, _) -> (oid, zone)) arrivals)))
                  let inOrder = Maybe.mapMaybe (\oid -> fmap ((,) oid) (lookup oid arrivals)) ordered
                  batch <- fmap (reverse . snd) (Event.simultaneously (Event.amongPending (fst . mover) (fmap fst arrivals) (Foldable.foldlM (moveOne mover mAttack mBlocked frozen before asOf) (Set.empty, []) inOrder) <* Event.runAlongside settle))
                  -- CR 613.7m: the members that entered together take their
                  -- stamps in APNAP order, each seat choosing its own. Not on
                  -- the one-at-a-time road above.
                  Restamp.settle (Bookkeeping.nextTimestamp (GameState.bookkeeping before)) (Foldable.concatMap Foldable.toList batch)
                  Settle.entryEffects settle (const True)
                  pure batch
          -- CR 400.7j: what arrived, for a later effect of this resolution or a
          -- delayed ability it arms (CR 603.7c).
          Common.bindObjects (Resolution.resolving resolution) mSlot (Foldable.concatMap Foldable.toList arrived)
          -- Parun.Types.RandomCard: such a move is a seek, by each library's
          -- owner once however many cards it found.
          Monad.when (zone == Zone.Hand && seeks ref) $ do
            found <- State.gets (\gs -> Maybe.mapMaybe (\oid -> fmap (\obj -> (Object.owner obj, oid)) (Game.lookupObject oid gs)) (Foldable.concatMap Foldable.toList arrived))
            Foldable.for_ (ListUtils.nubOrd (fmap fst found)) $ \seeker ->
              let cards = fmap snd (filter ((== seeker) . fst) found)
               in State.modify' (Event.recordEvent (GameEvent.CountedAct CountedAct.MkCountedAct {CountedAct.action = PlayerAction.Seek, CountedAct.player = seeker, CountedAct.value = Natural.length cards, CountedAct.total = Nothing, CountedAct.cards = Seq.fromList cards}))
          -- CR 700.3 / 608.2c: the controller made them a pile.
          Monad.unless (piling == Piling.Unpiled || Foldable.all Foldable.null arrived) $
            State.modify' (Event.recordInstructed InstructedAct.GroupIntoPile (Just (Resolution.controller resolution)) (Resolution.resolving resolution))

-- Does the ref name nothing but cards randomness picks out of a library?
seeks :: ObjectRef.ObjectRef -> Bool
seeks ref = case ref of
  ObjectRef.RandomCard random -> RandomCard.zone random == HiddenZone.Library
  ObjectRef.AllOf refs -> Foldable.all seeks refs
  _ -> False

-- CR 701.12d / 701.12f: every named player's two zones swap their cards, or the
-- player's three per-player zones swap with the other's. One CR 608.2f event
-- over every card, each direction read off the same pre-move board, so a card
-- that just arrived is never sent back. No CR 701.12e hand-off to make: none of
-- these zones holds a permanent.
--
-- Within one player, cards entering a library go to its default end in the order
-- read, unasked: every printing shuffles that library at once (Scryfall
-- o:"exchange your" -o:"life total" -o:control, 2026-09-26).
--
-- Between two, each becomes the owner of what they are given for the rest of the
-- game (Ante.lend), so CR 400.3 sends each card to the other's zone, and neither
-- library changes its order (Everythingamajig's rulings; the scenarios named
-- mirror-mirror-*). Every card of a library leaves it, so those joining its
-- bottom in order keep theirs. An exchange with oneself does nothing.
exchangeZones :: Settle.Settle -> Resolution.Resolution -> ExchangeZones.ExchangeZones -> Game.Type.Game ()
exchangeZones settle resolution (ExchangeZones.MkExchangeZones player exchanged) = do
  before <- State.get
  let named = Common.apnapPlayersOf player resolution before
  case exchanged of
    ExchangedZones.Own pair ->
      let (one, other) = ZonePair.zones pair
          moves pid = fmap (\oid -> (oid, other)) (Game.zoneMembers one pid before) <> fmap (\oid -> (oid, one)) (Game.zoneMembers other pid before)
       in Monad.void (Event.changeZonesTogether settle (Foldable.concatMap moves named))
    ExchangedZones.EachWith with -> case (named, Slots.playerRefPlayers resolution before with) of
      ([this], [that])
        | this /= that -> do
            let given = do
                  (from, to) <- [(this, that), (that, this)]
                  zone <- [Zone.Hand, Zone.Library, Zone.Graveyard]
                  oid <- Game.zoneMembers zone from before
                  pure (oid, zone, to)
            State.modify' (\gs -> Foldable.foldl' (\g (oid, _, to) -> Ante.lend oid to g) gs given)
            Monad.void (Event.changeZonesTogether settle (fmap (\(oid, zone, _) -> (oid, zone)) given))
      _ -> pure ()

-- CR 701.12d: the one card each ref names exchange zones. `other` is asked only
-- once `one` has named a card `exchangeable` admits, so a source that has left
-- (CR 400.7) or phased out (CR 702.26b) asks nobody. The aura swap's hand card
-- is chosen from every card the filter admits: an unattachable pick is a legal
-- choice whose result is nothing (CR 702.65b).
--
-- Whether BOTH halves can happen is decided before either does (CR 701.12a):
-- two distinct cards in different zones, one owner for both, and a card
-- entering the battlefield can be attached as below. A side naming no card
-- exchanges nothing: CR 701.12d's "even if one zone is empty" is
-- Effect.ExchangeZones'
-- (data/scenarios/ante/ante-darkpact-empty-library-takes-the-card-but-exchanges-nothing.json).
-- Then one CR 608.2f event, a permanent entering under the resolving controller
-- (CR 110.2a), and a library card at the end the other left
-- (data/scenarios/ante/ante-darkpact-takes-an-opponents-ante-card.json).
--
-- A card entering in place of an attached permanent enters attached to that
-- permanent's host (CR 701.12e), and one that cannot legally be (CR 303.4i)
-- stops both halves (Arcanum Wings' ruling, 2007-05-01). An Aura card entering
-- in place of an UNATTACHED permanent has its host chosen here rather than by
-- the funnel, so that CR 303.4g's "remains in its current zone" stops the other
-- half too, and never the leaving permanent itself (Parun.AuraSpec's AuraSwap
-- group). The no-host and self-host halves are regression fences, as is judging
-- the entering card as the resolving controller's.
--
-- Where `one` is a card held outside the game (Event.holdFound), which is no
-- zone (CR 400.11), it is brought in where `other` was, and `other` is put
-- outside the game (the scenarios named wizened-arbiter-*).
--
-- `inPlace` is Mary O'Kill's switch (Event.switch), which asks for no one owner
-- and moves the permanent nowhere.
--
-- Implementation-defined: a library card from neither end of its library, which
-- LibraryPosition cannot name, sends the other card to the bottom. CR 701.12d
-- names no position, and no printed card exchanges with a card inside a
-- library.
exchangeCardZones :: Settle.Settle -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ExchangeCardZones.ExchangeCardZones -> Game.Type.Game ()
exchangeCardZones settle resolution chosen (ExchangeCardZones.MkExchangeCardZones one other inPlace) = do
  ones <- Common.askingObjects Common.Present Nothing resolution chosen one
  current <- State.get
  case ListUtils.nubOrd ones of
    [a] | Common.exchangeable a current -> do
      others <- Common.askingObjects Common.Present Nothing resolution chosen other
      before <- State.get
      let -- What `card` enters with in place of `left`: Nothing when it
          -- cannot enter, else its attachment seed.
          entering card left = case Game.lookupObject left before of
            Just obj
              | Object.zone obj == Zone.Battlefield -> case Object.attachedTo obj of
                  Just host -> pure (fmap Just (Attach.entryAttachmentFor (Resolution.controller resolution) card host before))
                  Nothing
                    | Set.member (Subtype.Listed ListedSubtype.Aura) (Projection.subtypesOf card before) -> do
                        let hosts = filter ((/= Just left) . Recipient.objectOf) (Attach.entryHostsFor (Resolution.controller resolution) card before)
                        entryHost <- Attach.chooseEntryHost (Resolution.controller resolution) card hosts
                        pure (fmap Just (entryHost >>= \h -> Attach.entryAttachmentFor (Resolution.controller resolution) card h before))
                    | otherwise -> pure (Just Nothing)
            _ -> pure (Just Nothing)
          zoneOf oid = fmap Object.zone (Game.lookupObject oid before)
          atTop oid = case Game.pileHolderOf oid before of
            Just pid -> take 1 (Game.zoneMembers Zone.Library pid before) == [oid]
            Nothing -> False
          move card left to seed =
            Event.changeZoneWithCause settle Nothing $
              (Relocation.plain card to)
                { Relocation.position = if atTop left then LibraryPosition.Top else LibraryPosition.Bottom,
                  Relocation.asOf = Just before,
                  Relocation.host = seed,
                  Relocation.under = if to == Zone.Battlefield then Just (Resolution.controller resolution) else Nothing
                }
          ownerOf oid = fmap Object.owner (Game.lookupObject oid before)
          -- `a` stands for a card outside the game, its zone a placeholder.
          outside = Map.member a (GameState.outsideFinds before)
      case ListUtils.nubOrd others of
        [b]
          | inPlace -> Monad.when (zoneOf a == Just Zone.Battlefield && zoneOf b == Just Zone.Hand) (Event.switch a b)
          | a /= b,
            Common.exchangeable b before,
            Just zoneA <- zoneOf a,
            Just zoneB <- zoneOf b,
            zoneA /= zoneB || outside,
            ownerOf a == ownerOf b -> do
              seeds <- (,) <$> entering a b <*> entering b a
              case seeds of
                (Just seedA, Just seedB) -> Event.simultaneously (move a b zoneB seedA >> if outside then Event.putOutside b else Monad.void (move b a zoneA seedB))
                _ -> pure ()
        _ -> pure ()
    _ -> pure ()

-- CR 701.24: shuffle the objects the refs name into their OWNERS' libraries
-- (CR 400.3), each library ONCE. The owners are read before the move, since the
-- shuffle runs whether or not it did (CR 701.24c), an object already gone by
-- its last known information (CR 608.2h). The effect's own PlayerRef is added
-- for a ref naming no object (CR 701.24d).
--
-- Every object the ref names moves as ONE event (CR 608.2f / 603.2c;
-- data/scenarios/mass-effect/cr-701-24-each-player-s-hand-and-graveyard-go-into-their-library-as-one-event-an.json).
--
-- A PlayerRef naming nobody moves and shuffles nothing (CR 608.2b;
-- memorys-journey-moves-nothing-once-its-player-is-hexproof).
--
-- The slot binds the library incarnations (CR 400.7), for a later count: one
-- per object moved, the move's leading arrival, since that count is of objects
-- (CR 713.8e; the-great-aurora-counts-a-melded-permanent-once).
shuffleIntoLibrary :: Settle.Settle -> Resolution.Resolution -> ShuffleIntoLibrary.ShuffleIntoLibrary -> Game.Type.Game ()
shuffleIntoLibrary settle resolution (ShuffleIntoLibrary.MkShuffleIntoLibrary named ref mSlot) = do
  gs <- State.get
  let shufflers = fmap (Slots.playerRefPlayers resolution gs) named
      targets = if fmap Foldable.null shufflers == Just True then [] else ListUtils.nubOrd (Slots.objectRefObjects resolution gs ref)
      owners =
        Set.fromList (Maybe.mapMaybe (\target -> Game.ownerWithLastKnown target gs) targets)
          <> Set.fromList (Foldable.fold shufflers)
  arrivals <- Event.changeZonesTogether settle (fmap (\target -> (target, Zone.Library)) targets)
  Common.bindObjects (Resolution.resolving resolution) mSlot (Foldable.concatMap (Foldable.toList . Seq.take 1) arrivals)
  -- A card combined with another player's host goes to its own owner's library.
  after <- State.get
  let arrivedAt = Set.fromList . Maybe.mapMaybe (\oid -> Game.lookupObject oid after >>= \obj -> if Object.zone obj == Zone.Library then Just (Object.owner obj) else Nothing)
      shuffled = owners <> arrivedAt (Foldable.concatMap Foldable.toList arrivals)
  -- APNAP (CR 608.2f), not PlayerId's Ord.
  Foldable.for_ (filter (\x -> Set.member x shuffled) (Game.apnapOrder gs)) Event.shuffleLibrary

-- CR 108.3 / 407.3: the one named player becomes the owner of each named
-- object. No zone change and no event.
setOwner :: Resolution.Resolution -> SetOwner.SetOwner -> Game.Type.Game ()
setOwner resolution (SetOwner.MkSetOwner player ref) = do
  gs <- State.get
  let named = ListUtils.nubOrd (Slots.objectRefObjects resolution gs ref)
  case Slots.playerRefPlayers resolution gs player of
    [owner] -> State.put (Foldable.foldl' (\g oid -> Game.setOwner oid owner g) gs named)
    _ -> pure ()

-- CR 701.12a / 108.3: the objects each ref names trade owners. A side names
-- several where "from anywhere" found a merged permanent's every component
-- (CR 731.3c), and each owner is read before any write (CR 608.2f). All or
-- nothing: an empty side, an object on both sides, or a side with more than one
-- owner exchanges nothing.
exchangeOwnership :: Resolution.Resolution -> ExchangeOwnership.ExchangeOwnership -> Game.Type.Game ()
exchangeOwnership resolution (ExchangeOwnership.MkExchangeOwnership one other) = do
  gs <- State.get
  let named ref = ListUtils.nubOrd (Slots.objectRefObjects resolution gs ref)
      ownersOf = ListUtils.nubOrd . Maybe.mapMaybe (fmap Object.owner . (\x -> Game.lookupObject x gs))
      side ref = let oids = named ref in (oids, ownersOf oids)
  case (side one, side other) of
    ((as@(_ : _), [ownerA]), (bs@(_ : _), [ownerB]))
      | Foldable.all (\x -> Foldable.notElem x bs) as ->
          State.put (Foldable.foldl' (\g oid -> Game.setOwner oid ownerA g) (Foldable.foldl' (\g oid -> Game.setOwner oid ownerB g) gs as) bs)
    _ -> pure ()

-- CR 407.4: only an object's owner can ante it. All move as one event
-- (CR 608.2f). A move that names nobody writes nothing, so CR 118.12's "If you
-- do" reads it as not having happened. effectIsImpossible's Ante arm must make
-- the same read, so the offer and the instruction name the same objects.
ante :: Settle.Settle -> Resolution.Resolution -> Ante.Ante -> Game.Type.Game ()
ante settle resolution (Ante.MkAnte player ref mSlot) = do
  gs <- State.get
  let named = Slots.objectRefObjects resolution gs ref
  let anteing = Slots.playerRefPlayers resolution gs player
      theirs oid = case Game.lookupObject oid gs of
        Just obj -> Foldable.elem (Object.owner obj) anteing
        Nothing -> False
      targets = filter theirs (ListUtils.nubOrd named)
  Monad.unless (Foldable.null targets) $ do
    arrivals <- Event.changeZonesTogether settle (fmap (\target -> (target, Zone.Ante)) targets)
    Common.bindObjects (Resolution.resolving resolution) mSlot (Foldable.concatMap Foldable.toList arrivals)

-- CR 123.3: each placer puts a sticker of an allowed kind on each named object,
-- moved off one of `from`'s where it names any (CR 123.3d).
-- Placing nothing writes nothing, so happenedBetween reads it as not having
-- happened.
putSticker :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PutSticker.PutSticker -> Game.Type.Game ()
putSticker resolution chosen (PutSticker.MkPutSticker player ref kinds cap free bound optional from) = do
  named <- Common.askingObjects Common.Present Nothing resolution chosen ref
  placers <- State.gets (\gs -> Slots.playerRefPlayers resolution gs player)
  Foldable.for_ placers $ \placer -> Foldable.for_ (ListUtils.nubOrd named) $ \oid -> do
    gs <- State.get
    picked <- Sticker.place False optional placer oid kinds (Common.ticketCapOf resolution gs cap) free (fmap (Slots.objectRefObjects resolution gs) from)
    Foldable.for_ picked (\placed -> Foldable.for_ bound (\slot -> State.modify' (Common.bindStickerSlot (Resolution.resolving resolution) slot placed)))

-- CR 701.24a: randomize the named libraries, APNAP (CR 608.2f) and once per
-- library. Not a changeZone: the cards keep their ids, but for a revealed or
-- looked-at one (CR 701.20d, Event.shuffleLibrary).
--
-- `leftOut` stays out of the shuffle: empty for Effect.Shuffle, the cards an
-- Arrange then moves for its shuffleFirst (Lim-Dûl's Vault's ruling,
-- 2007-09-16).
shuffle :: Set.Set ObjectId.ObjectId -> Resolution.Resolution -> PlayerRef.PlayerRef -> Game.Type.Game ()
shuffle leftOut resolution ref = do
  gs <- State.get
  Foldable.for_ (Common.apnapPlayersOf ref resolution gs) (Event.shuffleLibraryExcept leftOut)

offerCastArm :: (Runner.Runner -> Filter.Context -> (Maybe (ObjectId.ObjectId, Filter.View) -> Quantity.Type.Quantity -> Maybe Integer) -> (OnePer.OnePer -> [ObjectId.ObjectId] -> ObjectId.ObjectId -> Bool) -> [ObjectId.ObjectId] -> PlayerId.PlayerId -> CastObligation.CastObligation -> PermissionVerb.PermissionVerb -> Maybe PlayerId.PlayerId -> CastRepetition.CastRepetition -> Bool -> CastOffer.CastOffer -> Game.Type.Game [ObjectId.ObjectId]) -> Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> OfferCast.OfferCast -> Game.Type.Game ()
offerCastArm offerCast runSubgame resolution chosen (OfferCast.MkOfferCast ref outsideTheGame caster optionality verb offer repetition copied controlWhileResolving handingChoices targeting slot) = do
  -- Named here, so offerCast takes the objects and never the reference
  -- (CR 608.2g). Asked, since CR 608.2d's choice may name the card.
  named <- maybe (pure []) (Common.askingObjects Common.Present Nothing resolution chosen) ref
  targets <- traverse (Common.askingObjects Common.Present Nothing resolution chosen) targeting
  gs <- State.get
  let -- The SAME context the reference above was gathered through, so an offer
      -- whose restriction reads the source (CR 702.85a) answers what the walk
      -- did.
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      -- Against the source, or against a candidate's own view where the
      -- repetition weighs one (TotalCap.weight).
      evaluate aimed = case aimed of
        Nothing -> Quantity.evaluateFor (Slots.effectViewOf resolution gs) context gs (Resolution.resolving resolution) (Resolution.source resolution)
        Just (oid, view) -> Quantity.evaluateAgainst (Slots.effectViewOf resolution gs) context gs (Resolution.resolving resolution) (Just oid) (Just view)
      -- CastOffer.payableFromSpent: only a card whose mana cost the mana spent
      -- on this ability's {X} could pay stays on offer: Object.manaSpentOnX, so
      -- a cost increase's mana is not counted. The CARD's mana cost, which in a
      -- hand is Card.combined's (CR 709.4, 712.6a, 716.4).
      ability = Game.lookupObject (Resolution.resolving resolution) gs
      spent = maybe (Mana.Type.MkMana []) Object.manaSpent ability
      onX = Maybe.fromMaybe spent (ability >>= Object.manaSpentOnX)
      affordable board oid = not (CastOffer.payableFromSpent offer) || maybe False (Mana.couldPayFrom onX . Face.manaCost . Projection.statedCost (Projection.project oid board) . Card.combined) (Game.cardOf oid board)
      -- CR 108.2: the offer is of a CARD, so a named copy of a spell
      -- (CR 112.1a) or of a card (CR 707.10a) is not offered
      -- (data/scenarios/guile/cr-707-10a-*). An id no longer live passes, for
      -- offerCastOnce's first question and CastOffer's `copied`
      -- (Common.castableCopy) to answer. So does a copy created in exile to be
      -- cast from there (docs/decisions/what-tokens-created-in-exile-are.md).
      isCard board oid = maybe True (\obj -> Game.sourceIsCard (Object.source obj) || Object.exiledCopy obj == Just ExiledCopy.Suspended) (Game.lookupObject oid board)
      -- CR 607.3: a caster named as an owner is offered their own cards alone
      -- (data/scenarios/exiled-cards's Spell Queller scenario).
      theirs pid oid = case caster of
        PlayerRef.OwnersOfExiledBy _ _ -> fmap Object.owner (Game.lookupObject oid gs) == Just pid
        _ -> True
      casters = Common.apnapPlayersOf caster resolution gs
  -- CR 400.11: each card outside the game is stood in by an object
  -- (Event.holdOwned, Event.holdSideboard) the cast brings in. CR 101.4:
  -- several casters take their offers in APNAP order.
  let confining only = State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.offeredTargets = only}})
  confining (fmap Set.fromList targets)
  spells <-
    Foldable.concat
      <$> Traversable.for
        casters
        ( \pid -> do
            outside <- case outsideTheGame of
              Nothing -> pure []
              Just OutsideOffer.Owned -> Event.holdOwned (Resolution.source resolution) pid
              Just (OutsideOffer.Sideboard whose until_) -> Foldable.concat <$> traverse (Event.holdSideboard (Resolution.source resolution) pid until_) (Common.apnapPlayersOf whose resolution gs)
            live <- State.get
            offerCast runSubgame context evaluate (Common.onePerAdmits resolution gs) (filter (\oid -> isCard live oid && affordable live oid) (filter (theirs pid) named <> outside)) pid optionality verb (if controlWhileResolving then Just (Resolution.controller resolution) else Nothing) repetition copied offer
        )
  confining Nothing
  -- The source's Own choices alone: a card that was a copy of the one that
  -- chose has another face of its own.
  Monad.when handingChoices (State.modify' (\g -> Foldable.foldr (Game.handChoices Acquisition.Own (Resolution.source resolution)) g spells))
  -- CR 400.7h: the rest of the effect names the spells.
  Common.bindObjects (Resolution.resolving resolution) slot spells

-- CR 707.13: name the copies, look each card up (CR 108.1), create the copies
-- outside the game, and offer their controller the cast of one.
--
-- NamedCopySource.Unchosen: the names not yet chosen for this source. The
-- memory is Links.namedCopyChoices under the SOURCE's id and the acquisition
-- the ability came with (CR 607.5,
-- docs/decisions/a-permanent-copying-garth-one-eye-again-starts-his-list-over.md),
-- so it holds across a change of control and after the source has left
-- (CR 113.7a). A name is spent whether or not the copy is cast (Garth One-Eye's
-- rulings, 2021-06-18).
--
-- Choosing: any name the filter admits, chosen anew each time.
--
-- AtRandom: of every card the filter admits, castable or not
-- (docs/decisions/which-lessons-twenty-lessons-draws-among.md).
--
-- SameManaCostAs: per object, narrowed to its mana cost as it is or last
-- existed (CR 608.2h); one with no mana cost names none
-- (docs/decisions/maelstrom-archangel-avatar-and-no-mana-cost.md).
--
-- CR 118.12: the gate is offered once every pick is drawn, so the payer knows
-- the copies, and even with no copy made; an unpaid gate offers nothing.
offerNamedCopy :: (Filter.Context -> PlayerId.PlayerId -> [PrintingId.PrintingId] -> CastOffer.CastOffer -> CopyChoice.CopyChoice -> CastObligation.CastObligation -> Game.Type.Game ()) -> (PayGate.PayGate -> Game.Type.Game Bool) -> Resolution.Resolution -> OfferNamedCopy.OfferNamedCopy -> Game.Type.Game ()
offerNamedCopy offerOutsideCopy gatePaid resolution (OfferNamedCopy.MkOfferNamedCopy names count offer payGate choice optionality) =
  let unchosen listed n
        | n <= 0 = pure []
        | otherwise = do
            gs <- State.get
            let acquisition = Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) gs (Resolution.source resolution)
                spent = foldMap (Map.findWithDefault Set.empty acquisition) (Map.lookup (Resolution.source resolution) (Links.namedCopyChoices (GameState.links gs)))
            picked <- Common.chooseNameAmong (Resolution.controller resolution) (Resolution.source resolution) Seq.empty (NonEmpty.filter (\x -> Set.notMember x spent) listed)
            case picked of
              Nothing -> pure []
              Just name -> do
                State.modify' $ \g -> g {GameState.links = (GameState.links g) {Links.namedCopyChoices = Map.insertWith (Map.unionWith Set.union) (Resolution.source resolution) (Map.singleton acquisition (Set.singleton name)) (Links.namedCopyChoices (GameState.links g))}}
                found <- Game.lookUpCard name
                (Maybe.maybeToList found <>) <$> unchosen listed (n - 1)
   in do
        printingIds <- case names of
          NamedCopySource.Unchosen listed -> unchosen listed count
          NamedCopySource.Choosing from -> Common.chooseReferenceCard resolution from
          NamedCopySource.AtRandom from -> Common.drawReferenceCards resolution count from
          NamedCopySource.SameManaCostAs ref from -> do
            gs <- State.get
            let costs = Maybe.mapMaybe (Projection.viewWithLastKnownAnywhere gs >=> Filter.manaCost) (Slots.objectRefObjects resolution gs ref)
                narrowed cost = from {FromReference.filter = Filter.Type.And [FromReference.filter from, Filter.Type.HasManaCost cost]}
            Foldable.concat <$> traverse (Common.drawReferenceCards resolution count . narrowed) costs
        paid <- maybe (pure True) gatePaid payGate
        Monad.when paid $ do
          g <- State.get
          offerOutsideCopy (Slots.effectContext g resolution (Slots.slotBindings (Resolution.resolving resolution) g)) (Resolution.controller resolution) printingIds offer choice optionality

-- CR 707.14: the copy is made from the card noted for the SOURCE as it entered
-- (EntryRiders.noted), so a copy of that permanent, which has no note
-- (CR 707.2), creates nothing, and the note outlives the permanent's leaving
-- (CR 113.7a). The card's last values in the graveyard are its printed ones, so
-- the printing is the copy's whole source.
offerNotedCopy :: (Filter.Context -> PlayerId.PlayerId -> [PrintingId.PrintingId] -> CastOffer.CastOffer -> CopyChoice.CopyChoice -> CastObligation.CastObligation -> Game.Type.Game ()) -> Resolution.Resolution -> CastOffer.CastOffer -> Game.Type.Game ()
offerNotedCopy offerOutsideCopy resolution offer = do
  gs <- State.get
  Foldable.for_ (Map.lookup (Resolution.source resolution) (Links.notedCards (GameState.links gs))) $ \printingId ->
    offerOutsideCopy (Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)) (Resolution.controller resolution) [printingId] offer CopyChoice.CastOne CastObligation.Optional

-- CR 601.3: write the standing permission onto every named object in the
-- opcode's zone. A card a CR 614 replacement sent elsewhere was not "exiled
-- this way" and gets nothing
-- (cr-601-3-act-on-impulse-under-synthetic-exile-diversion-grants-nothing-in-the-graveyard).
-- GrantZone.AnyPublic is CR 701.17c's reader: a milled card Rest in Peace
-- exiled is still "that card"
-- (ark-of-hunger-plays-a-milled-card-rest-in-peace-exiled).
grantPlayFromExile :: Resolution.Resolution -> GrantPlayFromExile.GrantPlayFromExile -> Game.Type.Game ()
grantPlayFromExile resolution (GrantPlayFromExile.MkGrantPlayFromExile duration player ref spending alternativeCost condition verb increase increaseUnless landEnters spellEnters upTo keywords zone matching origin) =
  let inZone gs oid = maybe False (lies . Object.zone) (Map.lookup oid (GameState.objects gs))
      lies at = case zone of
        GrantZone.Exile -> at == Zone.Exile
        GrantZone.Graveyard -> at == Zone.Graveyard
        GrantZone.AnyPublic -> not (Game.isHiddenZone at)
   in State.modify' $ \gs ->
        case filter (inZone gs) (Slots.objectRefObjects resolution gs ref) of
          [] -> gs
          targets -> case Slots.playerRefPlayers resolution gs player of
            -- A permission names ONE seat, so a reference naming nobody or
            -- several grants nothing.
            [holder] -> case Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) duration gs of
              -- CR 611.2b: the duration never started, so no permission is stored.
              Nothing -> gs
              Just expiry ->
                let (stamp, stamped) = Game.freshTimestamp gs
                    permission =
                      (ExilePlayPermission.defaultValue holder (Resolution.source resolution))
                        { ExilePlayPermission.expiry = expiry,
                          -- CR 118.14
                          ExilePlayPermission.spending = spending,
                          -- CR 118.9
                          ExilePlayPermission.alternativeCost = alternativeCost,
                          -- BAKED: the permission outlives this resolution's
                          -- slots.
                          ExilePlayPermission.condition = fmap (Condition.bakeBound (Resolution.legal resolution)) condition,
                          -- Granted is CR 716.3d's "other effects that allow
                          -- a player to cast it", so the Adventure exclusion
                          -- does not reach it.
                          ExilePlayPermission.origin = origin,
                          ExilePlayPermission.verb = verb,
                          -- CR 601.2f, 614.1d.
                          ExilePlayPermission.increase = increase,
                          ExilePlayPermission.increaseUnless = increaseUnless,
                          ExilePlayPermission.landEnters = landEnters,
                          ExilePlayPermission.spellEnters = spellEnters,
                          -- CR 601.3: one budget over every object granted,
                          -- told from another grant's by its stamp.
                          ExilePlayPermission.budget = fmap (\allowance -> PlayBudget.MkPlayBudget allowance (Set.fromList targets) stamp) upTo,
                          -- CR 400.7h
                          ExilePlayPermission.keywords = keywords,
                          -- CR 400.7h's "that effect", whose delayed entries
                          -- the cast's spell finds.
                          ExilePlayPermission.resolution = Just (Resolution.resolving resolution),
                          -- CR 601.3e: the spell it judges is proposed later
                          -- (Parun.Engine.Cast.heldAdmits).
                          ExilePlayPermission.matching = matching
                        }
                    -- CR 601.3: each grant is a permission of its own, but a
                    -- card is on one adventure at a time (Adventurer
                    -- Beguiler's reminder text).
                    kept = case origin of
                      PlayPermissionOrigin.Adventure -> filter ((/= PlayPermissionOrigin.Adventure) . ExilePlayPermission.origin)
                      PlayPermissionOrigin.Granted -> id
                    grant o = o {Object.playPermissions = kept (Object.playPermissions o) <> [permission]}
                 in stamped {GameState.objects = Foldable.foldr (Map.adjust grant) (GameState.objects stamped) targets}
            _ -> gs

-- CR 601.3 / 707.12: store a standing permission to cast one copy of the card
-- with each name this resolution chose (CR 201.4), looked up in the Oracle card
-- reference (CR 108.1). The copy is created outside the game each time its
-- holder has priority (Event.offerOutside), and a cast spends the row.
grantCopyCast :: Resolution.Resolution -> GrantCopyCast.GrantCopyCast -> Game.Type.Game ()
grantCopyCast resolution (GrantCopyCast.MkGrantCopyCast duration player spending recopy) = do
  gs <- State.get
  let names = Common.chosenNames resolution gs
  case (Slots.playerRefPlayers resolution gs player, Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) duration gs) of
    ([holder], Just expiry) -> Foldable.for_ names $ \name -> do
      found <- Game.lookUpCard name
      Foldable.for_ found $ \printingId -> State.modify' $ \g ->
        let (stamp, stamped) = Game.freshTimestamp g
            row =
              ActiveCopyCast.MkActiveCopyCast
                { ActiveCopyCast.timestamp = stamp,
                  ActiveCopyCast.printing = printingId,
                  ActiveCopyCast.name = name,
                  ActiveCopyCast.permission =
                    (ExilePlayPermission.defaultValue holder (Resolution.source resolution))
                      { ExilePlayPermission.expiry = expiry,
                        ExilePlayPermission.spending = spending,
                        ExilePlayPermission.verb = PermissionVerb.Cast
                      },
                  ActiveCopyCast.ability = Resolution.resolving resolution,
                  -- BAKED: the row outlives this resolution's slots.
                  ActiveCopyCast.recopy = fmap (Condition.bakeBound (Resolution.legal resolution)) recopy
                }
         in stamped {GameState.stored = (GameState.stored stamped) {StoredEffects.copyCasts = StoredEffects.copyCasts (GameState.stored stamped) <> [row]}}
    _ -> pure ()

-- CR 406.3: write the look permission onto every named object, plus
-- CR 702.75a's ExileLooker.TheExiler where the payload asks for it. Hideaway
-- wants both: the player who looked before exiling keeps looking whatever
-- happens to the permanent.
--
-- Not gated on the object being in exile or face down: a stamp that landed
-- anywhere else is inert (Parun.Engine.Exile.mayLookAt).
grantLookAtExiled :: Resolution.Resolution -> GrantLookAtExiled.GrantLookAtExiled -> Game.Type.Game ()
grantLookAtExiled resolution grant =
  State.modify' $ \gs ->
    let granted =
          Set.union (Set.fromList (fmap ExileLooker.ThePlayer (Slots.playerRefPlayers resolution gs (GrantLookAtExiled.player grant)))) $
            if GrantLookAtExiled.followsExiler grant then Set.singleton ExileLooker.TheExiler else Set.empty
        allow o = o {Object.exileLookers = Set.union granted (Object.exileLookers o)}
     in gs {GameState.objects = Foldable.foldr (Map.adjust allow) (GameState.objects gs) (Slots.objectRefObjects resolution gs (GrantLookAtExiled.cards grant))}

-- CR 702.170c. Not gated on the object being in exile: a stamp that landed
-- elsewhere is inert (Cost.permitsCastPlotted is asked only of exile's members,
-- and CR 400.7).
makePlotted :: Resolution.Resolution -> ObjectRef.ObjectRef -> Game.Type.Game ()
makePlotted resolution ref =
  State.modify' $ \gs ->
    Foldable.foldr Plot.becomePlotted gs (Slots.objectRefObjects resolution gs ref)

-- CR 903.3: a designation given, or taken away, during the game. By the card,
-- so one that has left stops as it last existed (CR 608.2h).
changeCommander :: Resolution.Resolution -> ChangeCommander.ChangeCommander -> Game.Type.Game ()
changeCommander resolution (ChangeCommander.MkChangeCommander ref change) =
  State.modify' $ \gs ->
    let named = Slots.objectRefObjects resolution gs ref
        promoted board = Foldable.foldr Commander.promote board named
     in case change of
          CommanderChange.Joins -> promoted gs
          CommanderChange.Replaces -> promoted (Foldable.foldr Commander.demoteAll gs (Maybe.mapMaybe (\oid -> fmap Object.owner (Game.lookupObject oid gs)) named))
          CommanderChange.Ends -> Commander.demote (foldMap (\oid -> Commander.commandersWithLastKnown oid gs) named) gs

-- CR 903.8: the counter Commander.taxedCasts and PlayerRecord.CommanderCasts
-- both read starts over.
resetCommanderTax :: Resolution.Resolution -> PlayerRef.PlayerRef -> Game.Type.Game ()
resetCommanderTax resolution ref =
  State.modify' $ \gs ->
    Foldable.foldr Commander.forgetCasts gs (Slots.playerRefPlayers resolution gs ref)

-- CR 903.10a. By the card (CR 903.3), so a commander that has left is forgotten
-- as it last existed (CR 608.2h).
removeCommanderDamage :: Resolution.Resolution -> RemoveCommanderDamage.RemoveCommanderDamage -> Game.Type.Game ()
removeCommanderDamage resolution (RemoveCommanderDamage.MkRemoveCommanderDamage commanders from) =
  State.modify' $ \gs ->
    let identities = foldMap (\oid -> Commander.commandersWithLastKnown oid gs) (Slots.objectRefObjects resolution gs commanders)
     in Foldable.foldr (Commander.forgetDamage identities) gs (Slots.playerRefPlayers resolution gs from)

-- Un-cards (Parun.Engine.Removal).
removeFromGame :: Resolution.Resolution -> RemoveFromGame.RemoveFromGame -> Game.Type.Game ()
removeFromGame resolution removal = case removal of
  RemoveFromGame.Objects ref -> State.modify' (\gs -> Removal.removeObjects (Slots.objectRefObjects resolution gs ref) gs)
  RemoveFromGame.ChosenName -> State.modify' (\gs -> Removal.ban (Set.fromList (Common.chosenNames resolution gs)) gs)
  RemoveFromGame.FromSideboard whose count -> do
    gs <- State.get
    Foldable.for_ (Common.apnapPlayersOf whose resolution gs) (Removal.fromSideboard (Resolution.controller resolution) count)

-- CR 702.143d. The payload's reduction is cashed against the exiled card's own
-- mana cost once, as this effect resolves.
makeForetold :: Resolution.Resolution -> MakeForetold.MakeForetold -> Game.Type.Game ()
makeForetold resolution (MakeForetold.MkMakeForetold ref reduction) =
  State.modify' $ \gs ->
    Foldable.foldr (Foretell.becomeForetold reduction) gs (Slots.objectRefObjects resolution gs ref)

-- CR 702.185b
makeWarped :: Resolution.Resolution -> ObjectRef.ObjectRef -> Game.Type.Game ()
makeWarped resolution ref =
  State.modify' $ \gs ->
    Foldable.foldr Warp.becomeWarped gs (Slots.objectRefObjects resolution gs ref)

-- CR 701.69a. A direct write and not a funnel: healing is no event, so there is
-- nothing to replace or trigger on.
healArm :: Resolution.Resolution -> ObjectRef.ObjectRef -> Game.Type.Game ()
healArm resolution ref =
  State.modify' $ \gs ->
    let heal = Object.removeDamage
     in gs
          { GameState.objects =
              Foldable.foldr (Map.adjust heal) (GameState.objects gs) (Slots.objectRefObjects resolution gs ref)
          }

forEach :: Settle.Settle -> ([DamageEvent.DamageEvent] -> Game.Type.Game ()) -> (Maybe GameState.GameState -> Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) -> (Runner.Runner -> Resolution.Resolution -> SlotName.SlotName -> Maybe (Consequence.Consequence [(Recipient.Recipient, (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural), [Response.Response]))]) -> [Recipient.Recipient] -> PayGate.PayGate -> Game.Type.Game [(Recipient.Recipient, (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural), [Response.Response]))]) -> (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game ()) -> Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ForEach.ForEach (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
forEach settle deal applyEffectAsOf loopOffers announce runSubgame resolution chosen loop@(ForEach.MkForEach ref membership slot _ individually gate outcomes loopOrder) = do
  -- CR 608.2f: WHICH members, swept ONCE from the pre-loop board and then
  -- fixed, so the body can neither shorten the batch nor add to it.
  swept <- Common.loopMembers resolution chosen ref
  -- A group an earlier loop left under this name must not shadow the member
  -- handed down. A REGRESSION FENCE: no card runs two object loops under one
  -- name. Noted first, so neither this clear nor the fill below is an act
  -- (Common.happenedBetween).
  State.modify' (Common.overHolderBindings (Resolution.resolving resolution) (Map.delete slot) . Common.noteLoopGroup (Resolution.resolving resolution) slot)
  gs0 <- State.get
  -- CR 608.2d: a "you may" per member is ONE announcement of which members,
  -- made before the first iteration, since the loop is one action (CR 608.2f).
  -- Asked at one candidate too, where "any number" leaves two answers. The
  -- answer is filtered, not trusted, which also keeps the sweep's order.
  -- "Choose one" is asked at two or more, and an answer naming anything but one
  -- member reads as the first.
  picked <- case membership of
    LoopMembers.Every -> pure swept
    LoopMembers.AnyNumber
      | Foldable.null swept -> pure []
      | otherwise -> do
          answer <- Game.choose (Prompt.ChooseLoopMembers (Decide.deciderFor (Resolution.controller resolution) gs0) (Resolution.controller resolution) (Resolution.resolving resolution) membership swept)
          pure (filter (\x -> Set.member x answer) swept)
    LoopMembers.One -> case swept of
      _ : _ : _ -> do
        answer <- Game.choose (Prompt.ChooseLoopMembers (Decide.deciderFor (Resolution.controller resolution) gs0) (Resolution.controller resolution) (Resolution.resolving resolution) membership swept)
        pure $ case filter (\x -> Set.member x answer) swept of
          [one] -> [one]
          _ -> take 1 swept
      _ -> pure swept
  let startSeat = case loopOrder of
        LoopOrder.StartingWith player toward -> fmap (\seat -> (seat, toward)) (Common.oneSeat resolution gs0 player)
        LoopOrder.Apnap -> Nothing
        LoopOrder.ByController -> Nothing
      -- CR 608.2f's order is asked only where it is observable. A body that
      -- reads no slot naming its member (the loop's own, an earlier loop's
      -- per-member record, Binding.chosenForOthers) and binds nothing, under a
      -- gate that reads none either, runs identically in every order
      -- (mana-echoes-adds-colourless-for-each-creature-you-control-sharing-a-type).
      -- The gate's own read is a regression fence.
      --
      -- Nor is it asked where no gate stands and the body only does what
      -- happens for every member at once (Common.orderless).
      --
      -- Slots.slotsAreExhaustive is not consulted: the one pool loop reading
      -- its member only where slotsOf misses it is Chancellor of the Annex's
      -- ArmDelayedTrigger, one delayed ability per opponent, which no order
      -- changes.
      memberSlots = Set.insert slot (Set.insert Binding.chosenForOthers (Map.keysSet (Map.filter (Maybe.isJust . Binding.Type.perMember) (maybe Map.empty Object.bindings (Game.lookupObject (Resolution.resolving resolution) gs0)))))
      bodyList = Foldable.toList (Children.loopBodies loop)
      atOnce = not individually && Maybe.isNothing gate && Foldable.all Common.orderless bodyList
      orderObservable =
        not atOnce && bodyOrderObservable
      bodyOrderObservable =
        not (Foldable.all (Set.disjoint memberSlots . Map.keysSet . Slots.payGateSlots) gate)
          || not (Set.null (foldMap Slots.boundSlots bodyList))
          || not (Set.disjoint memberSlots (Map.keysSet (Slots.sequenceSlots Set.empty bodyList)))
  -- CR 405.3 where the loop says so: one question over every seat's members
  -- (docs/decisions/who-orders-zevlors-copies.md).
  ordered <-
    if loopOrder == LoopOrder.ByController && orderObservable
      then Common.askOrder (Resolution.resolving resolution) (Resolution.controller resolution) id picked
      else Common.forEachOrder (Resolution.resolving resolution) (Resolution.source resolution) startSeat (\_ -> if orderObservable then Just (Resolution.controller resolution) else Nothing) picked
  -- CR 118.12a per member: every offer is made before the first body runs. Each
  -- outcome's instructions then run as a loop of their own over the members
  -- that outcome selects, `body` first. A body that is part of the payments'
  -- event (Common.joinsPayments) runs inside it instead. A member's part of the
  -- body is performed from what its payer already chose for it (`chosenFor`),
  -- and an individually processed loop makes each member's offer as it reaches
  -- the member (`admits`).
  let runOver chosenFor admits gsRun body members = do
        let -- The slots the BODY defines, computed off the instruction rather than the
            -- board: a body effect binds into the resolving object's live bindings and
            -- the next body effect must see it. Restricted to those names so a target
            -- slot cannot return under the instance name CR 700.2d renamed it from.
            bodyDefined = foldMap Slots.boundSlots body
            bindingsOf gs = maybe Map.empty Object.bindings (Game.lookupObject (Resolution.resolving resolution) gs)
            -- What an EARLIER loop of this resolution bound for this member
            -- (Binding.perMember), back in scope while this loop considers it:
            -- "that player" a sentence later. Never a name this body defines.
            earlier = Map.filter (Maybe.isJust . Binding.Type.perMember) (Map.withoutKeys (bindingsOf gsRun) bodyDefined)
            inherited member = Map.mapMaybe (\binding -> fmap (\n -> binding {Binding.Type.amount = Just n}) (Map.lookup member =<< Binding.Type.perMember binding)) earlier
        -- CR 101.4b: the body's picks are recorded for its later prompts. A
        -- nested loop adds to the outer loop's record, and only the loop that
        -- opened a record closes it.
        opened <- State.gets (Maybe.isNothing . Scratch.loopPicks . GameState.scratch)
        Monad.when opened (State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.loopPicks = Just Seq.empty}}))
        let -- The member is bound HERE, in the map handed down, never onto the
            -- resolving object, which scopes it to this iteration. OUTERMOST,
            -- so the loop's own name wins; `m` beats `defined`, since `m` is
            -- the CR 608.2b re-validated map and shadowing it would skip a
            -- re-validation.
            withMember member defined m = Map.insert slot (Set.singleton member) (Map.union m defined)
            scoped = Set.insert Binding.chosenForOthers (Set.union bodyDefined (Map.keysSet earlier))
            -- CR 608.2e: one action's choices are all made before it is
            -- processed, so a member's choice can be told what the loop has
            -- bound so far for its other members (Binding.chosenForOthers).
            forOthers member made =
              let boundBy binding = Foldable.toList (Maybe.fromMaybe Seq.empty (Binding.Type.objects binding)) <> Maybe.mapMaybe Recipient.objectOf (foldMap Set.toList (Binding.Type.targets binding))
                  playersBy binding = Set.fromList (Maybe.mapMaybe Recipient.playerOf (foldMap Set.toList (Binding.Type.targets binding)))
                  otherBindings = Foldable.concatMap Map.elems (Map.elems (Map.delete member made))
                  others = ListUtils.nubOrd (Foldable.concatMap boundBy otherBindings)
                  otherPlayers = foldMap playersBy otherBindings
                  parts =
                    (Monad.guard (not (Foldable.null others)) *> [Binding.toObjects (Seq.fromList others)])
                      <> (Monad.guard (not (Set.null otherPlayers)) *> [Binding.toPlayers otherPlayers])
               in case parts of
                    [] -> Map.empty
                    first : rest -> Map.singleton Binding.chosenForOthers (Foldable.foldl' Common.joinAcross first rest)
            -- What the scoped names held BEFORE the loop.
            beforeLoop = Map.restrictKeys (bindingsOf gsRun) scoped
            -- Not tidiness: an iteration whose MoveToZone found an empty
            -- library binds nothing, and without this its DealDamage would read
            -- the card the PREVIOUS iteration exiled. Restoring rather than
            -- deleting leaves the rest of the resolution its environment.
            -- `mine` is what this member's own steps have bound so far.
            rescope mine gs =
              gs
                { GameState.objects =
                    Map.adjust
                      (\o -> o {Object.bindings = Map.unions [mine, beforeLoop, Map.withoutKeys (Object.bindings o) scoped]})
                      (Resolution.resolving resolution)
                      (GameState.objects gs)
                }
            -- What THIS member has bound, against what the loop started from: a name
            -- rescope restored and the body never touched is the pre-loop
            -- environment rather than this member's product.
            produced gs =
              Map.differenceWith
                (\now before -> if now == before then Nothing else Just now)
                (Map.restrictKeys (bindingsOf gs) bodyDefined)
                beforeLoop
            -- An `amount` is kept member by member in `perMember`, for a later
            -- loop's `inherited`.
            ofMember member binding = binding {Binding.Type.perMember = fmap (Map.singleton member) (Binding.Type.amount binding)}
            -- CR 608.2c: an instruction AFTER the loop names everything the
            -- body produced, across every member. Applied over rescope's
            -- restore, so the accumulation wins for the names it holds.
            bindAcross acc gs =
              gs
                { GameState.objects =
                    Map.adjust
                      (\o -> o {Object.bindings = Map.union acc (Object.bindings o)})
                      (Resolution.resolving resolution)
                      (GameState.objects gs)
                }
            -- CR 603.12's "happened" is a question about THIS member's
            -- instruction before, so the fold's `previous` is kept per member.
            step member (made, asked) effect = do
              let mine = Map.unions [Map.findWithDefault Map.empty member made, inherited member, forOthers member made]
              State.modify' (rescope mine)
              answer <-
                Common.applyClauseStep
                  (Resolution.resolving resolution)
                  (Resolution.source resolution)
                  ( \began eff -> Replay.replaying (Maybe.fromMaybe [] (List.lookup member chosenFor)) $ do
                      defined <- State.gets (\gs -> Map.restrictKeys (Binding.targetsOf (bindingsOf gs)) bodyDefined)
                      applyEffectAsOf began runSubgame (resolution {Resolution.legal = withMember member defined (Resolution.legal resolution)}) (withMember member defined chosen) eff
                  )
                  (Map.lookup member asked)
                  effect
              bound <- State.gets produced
              pure (Map.insert member bound made, Map.insert member answer asked)
            -- CR 805.6: a pass whose order is observable (one making choices,
            -- or an individually processed loop) takes the active team's seats
            -- in the order that team likes, each seat's members together. APNAP
            -- order only: LoopOrder's other two set their own, ByController's
            -- half a regression fence. The nonactive teams keep seat order:
            -- docs/decisions/whether-a-nonactive-team-names-its-players-order.md.
            overMembers observable run state
              | observable && loopOrder == LoopOrder.Apnap = do
                  let seatOf = Common.recipientSeat (Resolution.source resolution) gsRun
                      ofSeat pid = filter ((== Just pid) . seatOf) members
                  seated <- Event.inActiveTeamOrder (\_ _ -> True) (ListUtils.nubOrd (Maybe.mapMaybe seatOf members)) (\pid state' -> Foldable.foldlM (flip run) state' (ofSeat pid)) state
                  Foldable.foldlM (flip run) seated (filter (Maybe.isNothing . seatOf) members)
              | otherwise = Foldable.foldlM (flip run) state members
            -- CR 608.2f's THIRD sentence: each member considered individually,
            -- its whole body before the next member's, and no event shared
            -- between them. The order is observable, so the active team names
            -- it (CR 805.6; data/scenarios/team's "names which teammate copies
            -- first for Hive Mind").
            memberMajor = case startSeat of
              Just (seat, toward) -> inTurnOrder toward members seat wholeBody
              Nothing -> overMembers True wholeBody
            wholeBody member state = do
              admitted <- admits member
              if admitted then Foldable.foldlM (step member) state body else pure state
            -- Re-reads the turn order before each member, from the seat of the
            -- member just done, so a Topsy Turvy one member put onto the
            -- battlefield turns who is next:
            -- docs/decisions/whether-a-round-of-thieves-auction-re-reads-the-turn-order.md.
            -- Ties keep `members`' order. `toward` a side is a REGRESSION FENCE
            -- here: no card (data/cards/, 2026-12-25) walks to a side in an
            -- individually processed loop.
            inTurnOrder toward pending seat run state = case pending of
              [] -> pure state
              _ : _ -> do
                gs <- State.get
                let order = Game.walkFrom toward seat gs
                    rank member = maybe (Foldable.length order) (\pid -> Maybe.fromMaybe (Foldable.length order) (List.elemIndex pid order)) (Common.recipientSeat (Resolution.source resolution) gs member)
                    next = Foldable.minimumBy (\a b -> compare (rank a) (rank b)) pending
                state' <- run next state
                seat' <- State.gets (\gs' -> Maybe.fromMaybe seat (Common.recipientSeat (Resolution.source resolution) gs' next))
                inTurnOrder toward (List.delete next pending) seat' run state'
            -- CR 608.2e / 608.2f's second sentence: each action's choices are
            -- made for every member (CR 101.4) and then the action is processed
            -- for every member at once, before the next action's choices. So
            -- every event ONE action records shares one Parun.Types.EventGroup,
            -- which makes CR 603.6a reach a token a LATER member minted, and
            -- two actions are two events
            -- (luminate-primordial-exiles-every-target-before-anyone-gains).
            --
            -- CR 613.7m: Event.together orders every arrival of the pass at
            -- once, by the seats that control them, not the loop's own order.
            -- An individually processed loop's iterations are separate moments,
            -- and each call settles its own.
            --
            -- CR 616.1: the tokens the pass creates enter at once as it ends
            -- (Event.enteringAtOnce), so their seats order every lot's
            -- as-enters replacements together, then join combat, and a token
            -- that did not enter is dropped from what the members bound.
            --
            -- CR 608.2c / 614.6: what the pass's replaced entries made follow
            -- them runs once its bracket closes, before the next action
            -- (cr-614-6-chaos-mutation-puts-the-rest-beneath-the-land-it-sacrificed).
            --
            -- CR 608.2f: what the pass ends, returns or triggers is observed
            -- then too, and the board the pass left is filed (CR 603.4).
            -- Regression fences.
            afterPass = do
              Settle.entryEffects settle (const True)
              Common.observeAction settle (Just (Resolution.resolving resolution))
              State.modify' Trigger.fileBoards
            actionMajor state0 =
              Foldable.foldlM
                ( \state (choices, action) -> do
                    chosen' <- overMembers (not (Foldable.null choices)) (\member state' -> Foldable.foldlM (step member) state' choices) state
                    let pass effect = do
                          before <- State.get
                          ((made', asked'), unentered) <- Event.enteringAtOnce settle Common.intoCombatAfterEntry (Common.onOneBoard settle effect (overMembers False (\member state' -> step member state' effect) chosen'))
                          State.modify' (Common.asOneControlEffect before)
                          -- CR 608.2h: a change the next pass joins began for
                          -- every member as this pass did. A regression fence:
                          -- no card's loop reads an amount in a joined change.
                          pure (fmap (Common.withoutObjects unentered) made', fmap (Common.beganBy before) asked')
                    maybe (pure chosen') (\effect -> Common.dealingTogether deal effect (Event.simultaneously (Event.together (pass effect))) <* afterPass) action
                )
                state0
                (Common.loopActions (Foldable.toList body))
        -- A member a player picked is their choice for the body's whole run, so
        -- a copy the body aims at it has its target chosen
        -- (Common.copyStatedTargets; data/scenarios/psychic-battle's
        -- Beamsplitter Mage case).
        --
        -- Unprinted: an Every loop nested under a picked loop's own name, which
        -- would need to unmark it for its body.
        loopsBefore <- State.gets (Scratch.choosingLoops . GameState.scratch)
        let setChoosing loops = State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.choosingLoops = loops}})
        Monad.unless (membership == LoopMembers.Every) (setChoosing (Set.insert slot loopsBefore))
        (made, _) <- (if individually then memberMajor else actionMajor) (Map.empty, Map.empty)
        setChoosing loopsBefore
        let accumulated = Foldable.foldl' (\acc member -> Map.unionWith Common.joinAcross acc (fmap (ofMember member) (Map.findWithDefault Map.empty member made))) Map.empty members
        State.modify' (bindAcross accumulated . rescope Map.empty)
        -- CR 608.2c: an instruction after the loop names its object members as
        -- a group
        -- (data/scenarios/ezuris-predation-pairs-each-beast-with-a-different-opponents-creature.json).
        -- A player member stays the loop's own.
        let memberObjects = ListUtils.nubOrd (Maybe.mapMaybe Recipient.objectOf members)
        Monad.unless (Foldable.null memberObjects) (State.modify' (Common.overHolderBindings (Resolution.resolving resolution) (Map.insert slot (Binding.toObjects (Seq.fromList memberObjects)))))
        -- The secret picks are revealed together, once every member's are made.
        Monad.when opened $ do
          picks <- State.gets (Maybe.fromMaybe Seq.empty . Scratch.loopPicks . GameState.scratch)
          Foldable.for_ (Seq.filter LoopPick.secret picks) $ \pick ->
            Foldable.for_ (LoopPick.picked pick) $ \oid ->
              State.modify' (Event.recordEvent (GameEvent.ChoiceRevealed (SecretChoice.MkSecretChoice (LoopPick.chooser pick) (Resolution.source resolution) (AnnouncedChoice.MkCard oid))))
          State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.loopPicks = Nothing}})
      runAll chosenFor runs = Foldable.for_ (zip [0 :: Int ..] runs) $ \(i, (members, body)) -> do
        -- Each loop reads the board it starts from, the first the one before the
        -- offers; a later one's member name holds no group an earlier one left.
        snapshot <-
          if i == 0
            then pure gs0
            else State.modify' (Common.overHolderBindings (Resolution.resolving resolution) (Map.delete slot)) *> State.get
        runOver chosenFor (const (pure True)) snapshot body members
  case gate of
    Nothing -> runAll [] [(ordered, ForEach.body loop)]
    -- CR 608.2f's third sentence: each member's offer, then its body, before
    -- the next member's
    -- (sword-point-diplomacy-asks-every-opponent-about-one-card-before-the-next).
    --
    -- Unprinted: such a loop with bodies for other outcomes, which run for
    -- nobody; Parun.CardSpec's "CR 101.4 no per-member offer leaves its shape
    -- to the engine" keeps it out of card data.
    Just g | individually -> do
      let admitted member = Foldable.any (not . Set.null . Common.branchSelects (PayGate.branch g) . fst . snd) <$> loopOffers runSubgame resolution slot Nothing [member] g
      runOver [] admitted gs0 (ForEach.body loop) ordered
    Just g -> do
      let perform answered =
            let selectedBy branch = fmap fst (filter (not . Set.null . Common.branchSelects branch . fst . snd) answered)
             in runAll (fmap (fmap snd) answered) ((selectedBy (PayGate.branch g), ForEach.body loop) : fmap (Bifunctor.first selectedBy) (Map.toList outcomes))
      Monad.void (loopOffers runSubgame resolution slot (Just (Common.consequenceOf True (Map.null outcomes) announce g (Foldable.toList (ForEach.body loop)) perform)) ordered g)

-- CR 608.2f over numbers: the bound read once off the pre-loop board. One
-- action, so one event group and one CR 613.7m batch
-- (data/scenarios/restamp/cr-613-7m-608-2f-the-controller-orders-every-card-one-conjure-loop-made.json).
-- An `individually` processed loop's numbers are actions of their own
-- (CR 608.2c), so it opens no bracket.
--
-- What the body binds is rescoped per number and joined across them as the loop
-- ends (cr-701-38d-elrond-s-two-fellowship-votes-by-one-voter-are-two-picks).
forEachNumber :: Settle.Settle -> (Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()) -> (Runner.Runner -> Resolution.Resolution -> Consequence.Consequence [(Natural.Type.Natural, (Set.Set PlayerId.PlayerId, [Response.Response]))] -> [Natural.Type.Natural] -> PayGate.PayGate -> Game.Type.Game ()) -> (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game ()) -> Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ForEachNumber.ForEachNumber (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
forEachNumber settle applyLoopBody numberOffers announce runSubgame resolution chosen (ForEachNumber.MkForEachNumber upTo slot body gate individually) = do
  gs0 <- State.get
  let viewOf = Slots.effectViewOf resolution gs0
      context = Slots.effectContext gs0 resolution (Slots.slotBindings (Resolution.resolving resolution) gs0)
      count = maybe 0 Integer.toNaturalSaturating (Common.evaluateForRecipient viewOf context gs0 (Resolution.resolving resolution) (Resolution.source resolution) (Resolution.controller resolution) upTo)
  -- CR 118.12a per number: every offer is made before the first body runs,
  -- inside the payments' event where Common.joinsPayments says, and a number
  -- whose gate's branch selects nobody runs none. The players it selects are
  -- the body's "they" (Binding.gatePlayers), scoped to the number.
  let perform numbers = do
        gs1 <- State.get
        let bodyDefined = foldMap Slots.boundSlots body
            rescope = Common.rescopeRun (Resolution.resolving resolution) bodyDefined gs1
            -- What this number's run bound, against what the loop started from.
            produced = Common.producedAcross (Resolution.resolving resolution) bodyDefined gs1
            -- One board too, where the body is the one action (Common.onOneBoard).
            -- Unprinted: a loop over numbers dealing damage, which would need
            -- Common.dealingTogether; Parun.CardSpec's "CR 608.2f no loop tallies
            -- what its members do together" keeps it out of card data.
            onOneBoard = case Common.loopActions (Foldable.toList body) of
              [(_, Just action)] -> Common.onOneBoard settle action
              _ -> id
            bracket = if individually then id else Event.simultaneously . Event.together . onOneBoard
        runs <- bracket . Traversable.for numbers $ \(n, (they, given)) -> do
          State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) slot n . rescope)
          Replay.replaying given $ applyLoopBody runSubgame (resolution {Resolution.legal = Map.union they (Resolution.legal resolution)}) (Map.union they chosen) bodyDefined body
          State.gets produced
        State.modify' (Common.overHolderBindings (Resolution.resolving resolution) (Map.union (Map.unionsWith Common.joinAcross runs)) . rescope)
      theyOf :: [(Natural.Type.Natural, (Set.Set PlayerId.PlayerId, [Response.Response]))] -> [(Natural.Type.Natural, (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), [Response.Response]))]
      theyOf = fmap (fmap (Bifunctor.first (Map.singleton Binding.gatePlayers . Set.map Recipient.ToPlayer)))
  case gate of
    Nothing -> perform (fmap (flip (,) (Map.empty, [])) [1 .. count])
    Just g -> numberOffers runSubgame resolution (Common.consequenceOf True True announce g (Foldable.toList body) (perform . theyOf)) [1 .. count] g

-- CR 608.2d: the body in written order, then the chooser's "may repeat", asked
-- after each run and never in advance. No event bracket: each run is its own
-- process. What the body binds is rescoped per run: a run whose discard found
-- an empty hand must not read the card the previous run discarded.
--
-- A chooser reference naming anything but one player asks nobody and ends the
-- loop (data/scenarios/zone-change's Trade Secrets scenario).
--
-- The gate (CR 706.3c) is read live after each run; one that fails asks the
-- other chooser, or with none ends the loop unasked (Parun.DiceSpec's Delina
-- group).
--
-- The counted form (Again.MoreTimes, CR 608.2c) reads its count once, before
-- the first run, and asks nobody.
--
-- A pay gate (CR 118.12) is offered where the chooser would be asked, and its
-- branch selecting anybody is going again.
--
-- The payload's `across` slots are joined over every run as the loop ends
-- (CR 608.2c). Every other slot keeps the last run's.
--
-- A run's `ifDone` (CR 118.12's "If you do") makes its body a cost, and follows
-- only if the payment was started
-- (cr-118-12-library-of-leng-does-not-reach-kindle-the-carnage-s-discard,
-- forbidden-ritual-drains-nothing-when-you-sacrifice-nothing).
--
-- Unprinted: a pay gate whose payer is not the chooser, whom the payer would
-- overrule; Parun.EffectLintSpec's "no pay-gated Repeat asks a chooser other
-- than its payer" keeps it out of card data.
repeatArm :: (Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()) -> (PayGate.PayGate -> Game.Type.Game Bool) -> Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Repeat.Repeat (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
repeatArm applyLoopBody gatePaid runSubgame resolution chosen (Repeat.MkRepeat again body ifDone gate otherChooser ifAgain payGate across) = do
  gs0 <- State.get
  let rescope = Common.rescopeRun (Resolution.resolving resolution) (foldMap Slots.boundSlots (body <> ifDone)) gs0
      apply = applyLoopBody runSubgame resolution chosen (foldMap Slots.boundSlots (body <> ifDone <> ifAgain))
      produced = Common.producedAcross (Resolution.resolving resolution) across gs0
      moreRuns = maybe 0 Integer.toNaturalSaturating (Slots.moreTimes again >>= Common.evaluateForRecipient (Slots.effectViewOf resolution gs0) (Slots.effectContext gs0 resolution (Slots.slotBindings (Resolution.resolving resolution) gs0)) gs0 (Resolution.resolving resolution) (Resolution.source resolution) (Resolution.controller resolution))
      goAgain runs bound = do
        apply ifAgain
        run (runs + 1) bound
      run runs bound = do
        State.modify' rescope
        if Seq.null ifDone
          then apply body
          else do
            before <- State.get
            Event.payingOnResolution True (apply body)
            after <- State.get
            Monad.when (Common.carriedOut body before after) (apply ifDone)
        bound' <- State.gets (\gs -> produced gs : bound)
        case again of
          Again.MoreTimes _ -> if runs <= moreRuns then goAgain runs bound' else pure bound'
          Again.AskPlayer chooser -> do
            gs <- State.get
            let seen = afterRun resolution (foldMap Slots.boundSlots (body <> ifDone <> ifAgain)) gs
                context = Slots.effectContext gs seen (Slots.slotBindings (Resolution.resolving resolution) gs)
                open = Foldable.all (Condition.holds (Slots.effectViewOf seen gs) context gs (Resolution.source resolution)) gate
            asked <- maybe (pure Nothing) (Common.askedChooser resolution) (if open then Just chooser else otherChooser)
            case asked of
              Nothing -> pure bound'
              Just who -> do
                gs' <- State.get
                again' <- case payGate of
                  Nothing -> fmap (== OptionalDecision.Exercises) (Game.choose (Prompt.ChooseRepeat (Decide.deciderFor who gs') who (Resolution.resolving resolution) runs))
                  Just offer -> gatePaid offer
                if again' then goAgain runs bound' else pure bound'
  runs <- run 1 []
  State.modify' (Common.joinRuns (Resolution.resolving resolution) runs)

-- CR 608.2c: a loop's resolution as the condition after a run reads it, `bound`
-- being the slots the loop binds. The ONE object a run's instruction bound sits
-- in its binding's `targets`, which effectContext reads only through the map it
-- is handed, so the run's own names take the place of the announcement's
-- (push-your-luck-makes-nothing-above-seven-and-stops-at-the-library-s-last-card).
afterRun :: Resolution.Resolution -> Set.Set SlotName.SlotName -> GameState.GameState -> Resolution.Resolution
afterRun resolution bound gs =
  resolution {Resolution.legal = Map.union (Map.withoutKeys (Resolution.legal resolution) bound) (Map.restrictKeys (Binding.targetsOf (Slots.slotBindings (Resolution.resolving resolution) gs)) bound)}

-- CR 701.57a: for each player the payload names, in APNAP order, N read once,
-- then Parun.Engine.Discover's walk and afterWalk run over that player's
-- library as a loop body over its reserved slot, rescoped so a second discover
-- in one resolution does not read the first one's exiles. CR 701.57b's event
-- follows unconditionally, the library run out or not
-- (curator-of-suns-creation-*, zoyowas-justice-*).
--
-- Between the two, while every exiled card is still in exile, CR 701.57c's
-- discovered card is bound at the payload's slot: the one exiled card passing
-- the walk's own stop, none when the walk ran the library out.
--
-- Unprinted: two discovers binding one slot in one resolution, where a second
-- walk that ran the library out would leave the first's card bound.
discover :: (Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()) -> Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Discover.Type.Discover -> Game.Type.Game ()
discover applyLoopBody runSubgame resolution chosen (Discover.Type.MkDiscover ref quantity mSlot) = do
  gs0 <- State.get
  Foldable.for_ (Common.apnapPlayersOf ref resolution gs0) $ \discoverer -> do
    gs1 <- State.get
    let viewOf = Slots.effectViewOf resolution gs1
        context = Slots.effectContext gs1 resolution (Slots.slotBindings (Resolution.resolving resolution) gs1)
        n = maybe 0 Integer.toNaturalSaturating (Common.evaluateForRecipient viewOf context gs1 (Resolution.resolving resolution) (Resolution.source resolution) discoverer quantity)
        bound = Set.singleton Binding.discoveredCards
        apply = applyLoopBody runSubgame resolution chosen bound
        who = PlayerRef.Specific discoverer
    State.modify' (Common.rescopeRun (Resolution.resolving resolution) bound gs1)
    apply (Seq.singleton (Discover.walk who (toInteger n)))
    exiled <- Common.fromAmongMembers (Resolution.legal resolution) (Resolution.resolving resolution) chosen Binding.discoveredCards
    gs <- State.get
    Common.bindObjects (Resolution.resolving resolution) mSlot (Slots.matchingFromAmong (resolution {Resolution.controller = discoverer}) gs (Discover.stopsOn (toInteger n)) exiled)
    apply (Discover.afterWalk who (toInteger n))
    State.modify' (Event.recordEvent (GameEvent.CountedAct CountedAct.MkCountedAct {CountedAct.action = PlayerAction.Discover, CountedAct.player = discoverer, CountedAct.value = n, CountedAct.total = Nothing, CountedAct.cards = Seq.empty}))

-- CR 608.2c: the process in written order, then its printed "if" asked live of
-- the state that run left. While it holds, the "if"'s instructions and another
-- run. No player chooses. Rescoped and unbracketed per run for repeatArm's
-- reasons. A slot only the "if" binds is not rescoped, so it carries one run's
-- outcome into the next
-- (timesifter-repeats-the-process-among-the-tied-players-only).
--
-- The payload's `across` slots are joined over every run as the loop ends
-- (data/scenarios/demonlord-belzenlok-deals-one-damage-for-every-card-it-put-into-your-hand.json).
-- Every other slot keeps the last run's.
--
-- CR 733.3: a run that begins in the state the previous run began in
-- (Fragmented.digest) closes a fragmented loop, and the first player in APNAP
-- order who picked in that run may not pick the same again while the state
-- recurs (Bookkeeping.repeatPicks). A run that changes the state lifts every
-- refusal. Each refusal removes an option, so the runs end.
-- docs/decisions/who-a-fragmented-loop-inside-a-resolution-refuses.md
--
-- CR 104.4b: runs that ask nobody anything are counted, and a process that
-- reaches the limit is a loop of mandatory actions (Departure.checkAfterRun).
repeatIf :: (Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()) -> Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> RepeatIf.RepeatIf (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
repeatIf applyLoopBody runSubgame resolution chosen (RepeatIf.MkRepeatIf process condition ifHolds across) = do
  let bound = foldMap Slots.boundSlots (process <> ifHolds)
  gs0 <- State.get
  let rescope = Common.rescopeRun (Resolution.resolving resolution) (foldMap Slots.boundSlots process) gs0
      produced = Common.producedAcross (Resolution.resolving resolution) across gs0
  outer <- State.gets (Bookkeeping.repeatPicks . GameState.bookkeeping)
  -- What the loop binds is read off its own bindings, not the announcement's
  -- copy of a slot bound before it, which would shadow every later run's.
  let unbound = resolution {Resolution.legal = Map.withoutKeys (Resolution.legal resolution) bound}
      apply = applyLoopBody runSubgame unbound chosen bound
      run previous runs = do
        State.modify' rescope
        here <- State.gets Fragmented.digest
        before <- State.get
        let refused = case previous of
              -- No pick, no refusal: the states are not compared.
              Just (began, RepeatPicks.MkRepeatPicks picked earlier)
                | not (Map.null picked && Map.null earlier),
                  began == here ->
                    case Foldable.find (\x -> Map.member x picked) (Game.apnapOrder before) of
                      Just first -> Map.insertWith Set.union first (Map.findWithDefault Set.empty first picked) earlier
                      Nothing -> earlier
              _ -> Map.empty
        State.put before {GameState.bookkeeping = (GameState.bookkeeping before) {Bookkeeping.repeatPicks = Just (RepeatPicks.MkRepeatPicks Map.empty refused)}}
        apply process
        gs <- State.get
        let runs' = produced gs : runs
        let seen = afterRun resolution bound gs
            context = Slots.effectContext gs seen (Slots.slotBindings (Resolution.resolving resolution) gs)
            viewOf oid = fmap (Common.asEntrant seen gs oid) (Slots.effectViewOf seen gs oid)
        if Condition.holds viewOf context gs (Resolution.source resolution) condition
          then do
            apply ifHolds
            lap <- State.gets (Bookkeeping.repeatPicks . GameState.bookkeeping)
            over <- Departure.checkAfterRun (Resolution.controller resolution)
            if over then pure runs' else run (fmap ((,) here) lap) runs'
          else pure runs'
  runs <- Departure.countingPasses (run Nothing [])
  State.modify' (Common.joinRuns (Resolution.resolving resolution) runs)
  State.modify' (\gs -> gs {GameState.bookkeeping = (GameState.bookkeeping gs) {Bookkeeping.repeatPicks = outer}})

draw :: Settle.Settle -> Resolution.Resolution -> Draw.Draw -> Game.Type.Game ()
draw settle resolution (Draw.MkDraw ref quantity mSlot mDrawers mCounted mAmong fromBottom) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      named = Slots.playerRefPlayers resolution gs ref
      -- CR 121.2c: the active player draws first, then each other player in
      -- turn order; observable, each draw recording a zone change the trigger
      -- scan reads (CR 603.2). `named` supplies the membership: a departed seat
      -- stays in apnapOrder (CR 800.4k) without its library, so drawing would
      -- write drewFromEmpty.
      --
      -- Every amount is read off the same pre-effect `gs`, so a seat drawing
      -- first cannot change what a later seat draws. Summed, as gainLife's are,
      -- for a seat named twice:
      -- data/scenarios/cleaver-blow-paid-three-times-destroys-your-own-black-four-drop.json
      instructed =
        Map.fromListWith
          (+)
          ( do
              pid <- named
              Just n <- [Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity]
              Monad.guard (n > 0)
              pure (pid, n)
          )
      drawers = filter (\x -> Map.member x instructed) (Game.apnapOrder gs)
  -- CR 121.2d: the active team's drawers in the order that team likes.
  let tallies = TurnRegisters.drawsThisTurn . GameState.turn
      drewOf pid = Map.findWithDefault Seq.empty pid . tallies
  before <- State.gets tallies
  drawn <- Event.inDrawOrder drawers $ \pid -> do
    -- CR 121.2a: the INSTRUCTION is its own replaceable event, settled before
    -- any of the individual draws (CR 616.1g).
    --
    -- CR 121.2: the settled count is drawn one at a time, so what a replacement
    -- queued in one draw's place lands before the next (CR 614.11a).
    held <- State.gets (Seq.length . drewOf pid)
    short <- State.gets (Bookkeeping.fellShort . GameState.bookkeeping)
    -- CR 121.1: a replacement's own draws in this one's place are from that end
    -- too.
    let bottom to g = g {GameState.bookkeeping = (GameState.bookkeeping g) {Bookkeeping.drawingFromBottom = to}}
    outer <- State.gets (Bookkeeping.drawingFromBottom . GameState.bookkeeping)
    State.modify' (bottom fromBottom)
    (unmodified, got) <- Event.drawInstructionReturning settle DrawKind.Other Set.empty pid (Integer.toNaturalSaturating (Map.findWithDefault 0 pid instructed))
    State.modify' (bottom outer)
    -- What this drawer really drew, a replacement's draws (CR 614.11a)
    -- included.
    own <- State.gets (Seq.drop held . drewOf pid)
    -- CR 603.12: fewer cards drawn than the instruction named, against the
    -- count BEFORE any replacement (The Royal Scions' 2019-10-04 rulings). An
    -- instruction a replacement made in a draw's place falls short of its own
    -- number, not of this one
    -- (royal-scions-judges-its-draws-apart-from-a-draw-a-replacement-made).
    State.modify' (\g -> g {GameState.bookkeeping = (GameState.bookkeeping g) {Bookkeeping.fellShort = short}})
    Monad.when (toInteger (Seq.length own) < Map.findWithDefault 0 pid instructed) Common.fallShort
    pure (unmodified, got, Foldable.toList own)
  -- CR 121.6c's "and reveal IT": the cards the draw put into a hand, for a
  -- later clause to name. The ids are the ones the CR 400.7 funnel ANSWERED; a
  -- draw a replacement diverted, or one off an empty library, binds nothing.
  --
  -- CR 121.2a / 121.6c / 614.11b: an instruction a replacement resized is
  -- modified, so none of its cards is "it" either (Jace, Mirror Mage's ruling,
  -- 2020-09-25;
  -- faadiyah-seer-reveals-and-discards-neither-card-quantum-riddler-makes-its-draw).
  Common.bindObjects (Resolution.resolving resolution) mSlot (Foldable.concatMap (\(unmodified, got, _) -> if unmodified then got else []) drawn)
  -- CR 121.2a: "one of them" still reaches a resized instruction's cards:
  -- docs/decisions/whether-one-of-them-reaches-the-cards-of-an-enlarged-draw.md.
  Common.bindObjects (Resolution.resolving resolution) mAmong (Foldable.concatMap (\(_, got, _) -> got) drawn)
  -- CR 121.1 / 608.2c: the cards a later clause counts as "drawn this way",
  -- which are not only the ones CR 121.6c lets it name:
  -- docs/decisions/whose-draws-count-as-cards-drawn-this-way.md.
  Common.bindObjects (Resolution.resolving resolution) mCounted (Foldable.concatMap (\(_, _, own) -> own) drawn)
  -- CR 121.1 / 608.2c: the players who drew a card this way, read off the
  -- turn's draw tally, which a replacement's draws (CR 614.11a) write and a
  -- replaced draw (CR 614.6) does not (Cut a Deal's rulings, 2022-06-10;
  -- cut-a-deal-*).
  after <- State.gets tallies
  let grew pid cards = Seq.length cards > Seq.length (Map.findWithDefault Seq.empty pid before)
  Foldable.for_ mDrawers $ \name -> State.modify' (Common.bindPlayerSlot (Resolution.resolving resolution) name (Map.keysSet (Map.filterWithKey grew after)))

mill :: Settle.Settle -> Resolution.Resolution -> Mill.Mill -> Game.Type.Game ()
mill settle resolution (Mill.MkMill ref quantity mTally mSlot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      -- APNAP (CR 616.1;
      -- cr-616-1-two-players-mills-are-replaced-in-turn-order).
      millers = Replacement.bySeat gs Just (Slots.playerRefPlayers resolution gs ref)
      -- The number each miller is INSTRUCTED to mill, before CR 614.1a and
      -- CR 701.17b, off the one pre-effect `gs`, so a seat milling first cannot
      -- change what a later seat is told to mill.
      wanted =
        Maybe.mapMaybe
          ( \pid -> case Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity of
              Just n | n > 0 -> Just (pid, Integer.toNaturalSaturating n)
              _ -> Nothing
          )
          millers
  -- Event.millFromReturningTaken answers each LIBRARY id taken, which the tally
  -- below asks its characteristics of, beside the ids its move ANSWERED, which
  -- CR 701.17c's binding holds.
  --
  -- One Milled per miller, holding that player's whole batch, even a card a
  -- replacement diverted elsewhere. One event group across the millers
  -- (CR 608.2f; data/scenarios/mill-trigger's The Wise Mothman scenario); what
  -- a replaced move queued waits for the bracket.
  milledBy <-
    Event.simultaneously
      ( Traversable.for wanted $ \(pid, n) -> do
          taken <- Event.millFromReturningTaken settle pid n
          -- CR 701.17b / 603.12: a library too short for the count named
          -- (Wick's Patrol's ruling, 2024-07-26).
          Monad.when (List.genericLength taken < n) Common.fallShort
          pure taken
      )
      <* Settle.entryEffects settle (const True)
  let milled = Foldable.concat milledBy
      arrivals = Foldable.concatMap (Foldable.toList . snd) milled
  -- CR 701.17c: the binding holds the ids the funnel ANSWERED (CR 400.7). A
  -- card a replacement diverted to another PUBLIC zone is bound too, so no
  -- reader of the slot is zone-scoped
  -- (oko-shadowmoor-scion-takes-a-milled-card-rest-in-peace-exiled). One
  -- diverted to a hidden zone is bound to answer what it was
  -- (docs/decisions/whether-a-milled-card-hidden-in-a-library-answers.md;
  -- old-rutstein-makes-an-insect-for-a-card-yawgmoths-testament-hid); no reader
  -- taking a card finds it there (Count.lostToHiddenZone).
  Common.bindObjects (Resolution.resolving resolution) mSlot arrivals
  -- The tally, read from the pre-move state because CR 400.7 has since minted
  -- new ids. Each milled card is judged by its own CR 613 projection.
  --
  -- Through effectContext and not Filter.contextFor, so the slots, names and
  -- amounts earlier clauses bound answer here (CR 608.2c). CR 201.4's chosen
  -- name is read off the LIVE state, since the clause that chose it has already
  -- been carried out (data/scenarios/resolve's Predict scenario); the slot half
  -- is a regression fence.
  --
  -- The VIEWS stay on the pre-effect `gs`, `milled` holding the library ids. So
  -- Filter.IsBound over the mill's OWN slot, bound just above off the arrival
  -- ids, is False here; no card can ask whether a milled card is one of the
  -- milled cards.
  --
  -- A card counts wherever it landed
  -- (aberrant-researcher-transforms-for-an-instant-yawgmoths-testament-hid).
  -- One whose move was cancelled was not milled.
  --
  -- Bound even at zero, since zero is an answer. ONE number across every
  -- miller, as no Quantity has a per-player reader.
  Foldable.for_ mTally $ \tally -> do
    gs2 <- State.get
    let tallyContext = Slots.effectContext gs2 resolution (Slots.slotBindings (Resolution.resolving resolution) gs2)
        viewOfMilled = Projection.viewsOf gs
        counted (oid, arrived) = not (Seq.null arrived) && Filter.matches tallyContext (viewOfMilled oid) (MillTally.filter tally)
    State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) (MillTally.slot tally) (Natural.length (filter counted milled)))

-- CR 701.20a: show the named cards to every player; the event IS the whole
-- effect. RevealCause.Ordinary, since rule 702.94a's "this way" is the miracle
-- window's alone.
reveal :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Reveal.Reveal -> Game.Type.Game ()
reveal resolution chosen (Reveal.MkReveal ref mSlot revealer) = do
  gs <- State.get
  let bindShown = Common.bindObjects (Resolution.resolving resolution) mSlot
  -- Asked through askingObjects, so the card revealed and the card a later
  -- clause moves through mSlot cannot come apart. Every card named across every
  -- seat is bound as one group (Parun.MassEffectSpec's UncoveredClues group).
  named <- Common.askingObjects Common.Present Nothing resolution chosen ref
  let -- A named revealer shows every card: Prophecy's "reveal the top card of
      -- target opponent's library" is its controller's reveal (CR 608.2c).
      -- Unnamed, a card in a hand or a library, or a player's commander, is
      -- shown by its owner; one
      -- picked "from among them" by the resolving controller
      -- (data/scenarios/aven-windreader-reveals-the-top-card-of-target-players-library.json,
      -- data/scenarios/prophecy-reveals-an-opponents-top-land-gains-one-and-draws-at-the-next-upkeep.json).
      stated = foldMap (Slots.playerRefPlayers resolution gs) revealer
      shower oid = case (stated, ref, Game.lookupObject oid gs) of
        (pid : _, _, _) -> pid
        (_, ObjectRef.ChosenCardFromAmong {}, _) -> Resolution.controller resolution
        (_, ObjectRef.EachCommander _, Just obj) -> Object.owner obj
        (_, _, Just obj) | Foldable.elem (Object.zone obj) [Zone.Hand, Zone.Library] -> Object.owner obj
        _ -> Resolution.controller resolution
  Foldable.traverse_ (\oid -> Event.revealResolving (Resolution.resolving resolution) (shower oid) oid) named
  bindShown named

lookAt :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> LookAt.LookAt -> Game.Type.Game ()
lookAt resolution chosen (LookAt.MkLookAt ref slot looker) = do
  -- CR 701.20e leaves every card where it is, so the arm is the binding plus a
  -- GameEvent.Looked per card and looker. A public GameEvent.Revealed would be
  -- a different rule (CR 701.20a).
  --
  -- Named through askingObjects, for a card at random, which objectRefObjects
  -- answers with nothing.
  named <- Common.askingObjects Common.Present Nothing resolution chosen ref
  gs <- State.get
  let lookers = Slots.playerRefPlayers resolution gs looker
  Foldable.for_ named $ \oid ->
    Foldable.for_ lookers $ \pid -> Event.look pid oid
  -- CR 406.3: a looker at a card exiled face down may go on looking at it until
  -- it leaves exile (Parun.BoardEffectSpec's HostileNegotiations group).
  let stillLooking o
        | Object.zone o == Zone.Exile && Object.exiledFaceDown o = o {Object.exileLookers = Set.union (Set.fromList (fmap ExileLooker.ThePlayer lookers)) (Object.exileLookers o)}
        | otherwise = o
  State.modify' (\g -> g {GameState.objects = Foldable.foldl' (flip (Map.adjust stillLooking)) (GameState.objects g) named})
  Common.bindObjects (Resolution.resolving resolution) (Just slot) named

-- `right` is cleared first, so where no guess is made neither "guessed right"
-- nor "guessed wrong" holds, a regression fence.
--
-- The guesser is asked with the proposition alone, CR 400.2 keeping the cards
-- from them. The truth is read off the cards once the answer is in:
-- GuessOver.AnyCard holds when any matches, so a guess over an empty hand is
-- still made. Under GuessOver.TheCard a guess about no card is wrong (Gollum,
-- Scheming Guide's ruling on an empty library) and nobody is asked; several
-- cards are no guess (CR 609.3).
--
-- A secret number is revealed once the guess is in, or with nobody to guess,
-- and none left unrevealed is no guess (CR 609.3). The numbers chosen before it
-- are not offered
-- (docs/decisions/a-guess-at-a-secret-number-offers-only-the-numbers-it-could-be.md).
guess :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Guess.Guess -> Game.Type.Game ()
guess resolution chosen (Guess.MkGuess subject guesser right) = do
  let clear obj = obj {Object.bindings = Map.delete right (Object.bindings obj)}
      outcome correct = State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) right (if correct then 1 else 0))
      guessed = Common.recordInstructedBy resolution InstructedAct.Guess guesser
  State.modify' (\gs -> gs {GameState.objects = Map.adjust clear (Resolution.resolving resolution) (GameState.objects gs)})
  case subject of
    GuessSubject.Cards (CardGuess.MkCardGuess cards over slot proposition) -> do
      named <- Common.askingObjects Common.Present Nothing resolution chosen cards
      Common.bindObjects (Resolution.resolving resolution) (Just slot) named
      case (over, named) of
        (GuessOver.TheCard, []) -> do
          State.modify' (guessed Nothing)
          outcome False
        (GuessOver.TheCard, _ : _ : _) -> pure ()
        _ -> do
          asked <- Common.askedChooser resolution guesser
          Foldable.for_ asked $ \pid -> do
            State.modify' (guessed (Just pid))
            before <- State.get
            answer <- Game.choose (Prompt.ChooseGuess (Decide.deciderFor pid before) pid (Resolution.source resolution) proposition)
            Event.announce pid (Resolution.source resolution) [AnnouncedChoice.MkGuess answer]
            gs <- State.get
            let context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
                matching = Foldable.any (\view -> Filter.matches context view proposition) . Slots.effectViewOf resolution gs
                holds = Foldable.any matching named
            outcome ((answer == GuessAnswer.Holds) == holds)
    GuessSubject.SecretNumber (NumberGuess.MkNumberGuess least most slot) -> do
      before <- State.get
      let acquisition = Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) before (Resolution.source resolution)
          earlier = foldMap (Set.fromList . NonEmpty.init) (Game.choiceWithLastKnown Chosen.Number acquisition (Resolution.source resolution) before)
      Foldable.for_ (Event.secretChoiceOf acquisition (Resolution.source resolution) before) $ \secret -> do
        asked <- Common.askedChooser resolution guesser
        Foldable.for_ asked $ \pid -> do
          number <- Event.askNumber least (Just most) earlier pid (Resolution.source resolution)
          Foldable.for_ number $ \n -> do
            State.modify' (guessed (Just pid))
            Event.announce pid (Resolution.source resolution) [AnnouncedChoice.MkNumberGuess n]
            State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) slot n)
            outcome (SecretChoice.choice secret == AnnouncedChoice.MkNumber n)
        Event.revealSecretChoice acquisition secret
    -- One candidate is guessed unasked, and none is no guess (CR 609.3).
    GuessSubject.Permanent among secret slot -> do
      (asked, picked) <- Common.chosenPermanents Common.Present AnyNumberOf.Permanents resolution (Common.guessedAmong among guesser)
      Foldable.for_ picked $ \oid -> do
        State.modify' (guessed asked)
        Common.bindObjects (Resolution.resolving resolution) (Just slot) [oid]
        secretly <- State.gets (\gs -> Slots.objectRefObjects resolution gs (ObjectRef.InSlot secret))
        outcome (secretly == [oid])
    -- CR 201.4: one name for each card, told only how many there are. Right
    -- where the names and the cards pair off, in any order, so two cards of one
    -- name want it twice (Memory Test's ruling of 2022-10-07); a card with
    -- several names answers to any. No card is no answer (CR 609.3). Not
    -- recorded as a guess: no card that names a pile says "guess".
    GuessSubject.Names cards -> do
      named <- State.gets (\gs -> Slots.objectRefObjects resolution gs cards)
      asked <- if Foldable.null named then pure Nothing else Common.askedChooser resolution guesser
      Foldable.for_ asked $ \pid -> do
        before <- State.get
        let ask made _ = do
              name <- Game.choose (Prompt.ChooseCardName (Decide.deciderFor pid before) pid (Resolution.source resolution) (Filter.Type.And []) made) >>= Game.lookUpChosenName
              pure (made Seq.|> (pid, name))
        answers <- fmap (fmap snd . Foldable.toList) (Foldable.foldlM ask Seq.empty named)
        Event.announce pid (Resolution.source resolution) (fmap AnnouncedChoice.MkName answers)
        gs <- State.get
        outcome (Claim.fillable (\name -> Natural.length (filter (== name) answers)) (fmap (\oid -> (Game.namesOf oid gs, 1)) named))
    -- CR 701.20a with the credit covered: the reveal is logged, which tells the
    -- card's characteristics, but opens no window on the card itself, whose set
    -- and number would tell the artist
    -- (docs/decisions/what-a-guess-at-an-artist-is-told.md). No card is no guess
    -- (CR 609.3).
    GuessSubject.Artist card -> do
      named <- Common.askingObjects Common.Present Nothing resolution chosen card
      before <- State.get
      case Maybe.mapMaybe (\oid -> fmap ((,) oid . Object.owner) (Game.lookupObject oid before)) named of
        [(oid, owner)] -> do
          Event.reveal RevealCause.Ordinary owner oid
          asked <- Common.askedChooser resolution guesser
          Foldable.for_ asked $ \pid -> do
            answer <- Event.askPrinted PrintedQuality.Artist Nothing [] pid (Resolution.source resolution)
            Foldable.for_ answer $ \(word, artist) -> do
              State.modify' (guessed (Just pid))
              Event.announce pid (Resolution.source resolution) [AnnouncedChoice.MkWord word]
              gs <- State.get
              outcome (Foldable.any (Set.member artist . Filter.artists) (Slots.effectViewOf resolution gs oid))
        _ -> pure ()
    -- CR 608.2d: the controller says the card's names and which of its numbers is
    -- asked for, and the guesser answers any whole number, whatever the card's is
    -- (CR 107.1). No card, or one with none of the numbers, is no guess (CR
    -- 609.3).
    GuessSubject.Characteristic (CharacteristicGuess.MkCharacteristicGuess card categories) -> do
      gs <- State.get
      let controller = Resolution.controller resolution
          source = Resolution.source resolution
          named = Slots.objectRefObjects resolution gs card
          numbers = case named of
            [oid] -> foldMap (\view -> Map.mapMaybe (\measure -> Filter.measureOf measure view) categories) (Slots.effectViewOf resolution gs oid)
            _ -> Map.empty
      asked <- if Map.null numbers then pure Nothing else Common.askedChooser resolution guesser
      Foldable.for_ asked $ \pid -> do
        Event.announce controller source (fmap AnnouncedChoice.MkName (Set.toList (foldMap (\oid -> Game.namesOf oid gs) named)))
        category <- Game.chooseAmong (\decider who offered -> Prompt.ChooseWord decider who source offered) controller (Map.keys numbers)
        Event.announce controller source (fmap AnnouncedChoice.MkWord (Maybe.maybeToList category))
        number <- Event.askNumber 0 Nothing Set.empty pid source
        Foldable.for_ number $ \n -> do
          State.modify' (guessed (Just pid))
          Event.announce pid source [AnnouncedChoice.MkNumberGuess n]
          outcome ((category >>= \word -> Map.lookup word numbers) == Just (toInteger n))

arrange :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Arrange.Arrange -> Game.Type.Game ()
arrange resolution chosen (Arrange.MkArrange ref chooser end slot selection shuffler) = do
  -- CR 608.2c / 608.2d: the instruction's player states the order, not the
  -- pile's owner. A chooser naming nobody leaves the cards where they are
  -- (CR 101.3).
  arrangers <- case selection of
    CardSelection.ByChoice -> fmap Just <$> Common.askedChooser resolution chooser
    CardSelection.AtRandom -> pure (Just Nothing)
  -- CR 608.2c: the cards are named as this instruction is reached.
  named <- Common.askingObjects Common.Present Nothing resolution chosen ref
  -- The rest of the library is shuffled around the named cards, which are not
  -- reordered and so stay the objects the slot names (CR 701.20d / 701.20e;
  -- lim-dul-s-vault-paying-once-bottoms-the-first-five-and-tops-the-next-five).
  Foldable.for_ shuffler (shuffle (Set.fromList named) resolution)
  gs <- State.get
  let piles = ListUtils.nubOrd (Maybe.mapMaybe (\x -> Common.pileOf x gs) named)
      -- CR 404.2: a graveyard's order changes only where an effect says so.
      --
      -- Unprinted: a stated end over graveyard cards, which the graveyard
      -- rewrite ignores; Parun.EffectLintSpec's "no Arrange of graveyard cards
      -- states an end" keeps it out of card data.
      graveyards = filter (\pid -> Foldable.any (\x -> fmap (\obj -> (Object.zone obj, Object.owner obj)) (Game.lookupObject x gs) == Just (Zone.Graveyard, pid)) named) (Game.apnapOrder gs)
      -- CR 608.2c: cards in a hand, or made in the command zone in no deck, lie
      -- in no order of their own, so theirs is the one the slot is bound in, and
      -- is asked for only where a slot keeps it
      -- (zyym-mesmeric-lord-*, whammy-burn-*).
      (loose, placed) = List.partition (\x -> Maybe.isJust slot && Maybe.isNothing (Common.pileOf x gs) && Foldable.any (\obj -> Foldable.elem (Object.zone obj) [Zone.Hand, Zone.Command]) (Game.lookupObject x gs)) named
  -- APNAP (CR 101.4); each pile is rewritten before the next is asked.
  ordered <- fmap (Maybe.fromMaybe loose) . Traversable.for arrangers $ \arranger -> do
    Foldable.traverse_ (Common.arrangeInLibrary arranger named end) (List.sortOn (\(_, holder) -> List.elemIndex holder (Game.apnapOrder gs)) piles)
    Foldable.traverse_ (\owner -> Event.arrangeGraveyard arranger owner (Set.fromList named)) graveyards
    case arranger of
      _ | Foldable.length loose < 2 -> pure loose
      Just pid -> Game.permute loose <$> Game.choose (Prompt.ArrangeHandCards (Decide.deciderFor pid gs) pid loose)
      Nothing -> Game.honourShuffle loose <$> Game.ask (Prompt.Shuffle loose)
  Common.bindObjects (Resolution.resolving resolution) slot (placed <> ordered)

scry :: Settle.Settle -> Resolution.Resolution -> PlayerQuantity.PlayerQuantity -> Game.Type.Game ()
scry settle resolution (PlayerQuantity.MkPlayerQuantity ref quantity) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      -- CR 701.22c: players scrying at once decide in APNAP order.
      scryers = Common.apnapPlayersOf ref resolution gs
  -- CR 701.22c: every scryer decides, and only then do the cards move, so no
  -- decider is asked over a board an earlier one already changed
  -- (Parun.LibraryOrderSpec's "CR 701.22c Eager Construct" case).
  decided <-
    fmap Maybe.catMaybes . Traversable.for scryers $ \pid ->
      case Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity of
        -- CR 701.22b: zero raises no prompt and proposes no event.
        Just n | n > 0 -> Event.proposeScry settle pid (Integer.toNaturalSaturating n)
        _ -> pure Nothing
  -- CR 701.22d's events are recorded once the process is complete, for a scry
  -- whose move was impossible too.
  Foldable.traverse_ (\(pid, order) -> State.modify' (Event.completeScry pid order)) decided

surveil :: Settle.Settle -> Resolution.Resolution -> Surveil.Surveil -> Game.Type.Game ()
surveil settle resolution (Surveil.MkSurveil ref quantity mSlot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      -- APNAP, in two phases (CR 101.4, rule 701.25 stating no order of its
      -- own).
      surveillers = Common.apnapPlayersOf ref resolution gs
  -- The split is a regression fence rather than a proven behaviour: no card
  -- in data/cards/ names two surveillers, and MTGJSON's 2026-08-23 dump has no
  -- printing whose text puts "each player", "each opponent" or "target
  -- players" before "surveil".
  decided <-
    fmap Maybe.catMaybes . Traversable.for surveillers $ \pid ->
      case Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity of
        -- CR 701.25c: surveil 0 is not a surveil at all, so nothing widens it.
        -- CR 701.25b's extra cards join the ones looked at, each grant's "may"
        -- asked on its own, off the board the surveil begins on, and not asked
        -- once the look already takes in the whole library.
        Just n | n > 0 -> do
          let widen total (grant, grantEffect, count)
                | Foldable.null (snd (Event.topCards total pid gs)) = pure total
                | otherwise = do
                    answer <- Game.choose (Prompt.OfferedExtra (Decide.deciderFor pid gs) pid grant grantEffect)
                    pure $ case answer of
                      OptionalDecision.Exercises -> total + toInteger count
                      OptionalDecision.Declines -> total
          total <- Foldable.foldlM widen n $ do
            (grant, grantEffect@(PlayerEffect.Type.AdditionalSurveilCards count)) <- PlayerEffect.offeredExtras pid gs
            pure (grant, grantEffect, count)
          fmap Just (Common.decideSurveil total pid)
        _ -> pure Nothing
  arrivals <- traverse (Common.applySurveil settle) decided
  -- CR 608.2c / 400.7j: a later clause finds the cards where they arrived.
  Common.bindObjects (Resolution.resolving resolution) mSlot (Foldable.concat arrivals)
  -- CR 701.25d
  Foldable.traverse_ (\(pid, _) -> State.modify' (Event.recordAct PlayerAction.Surveil pid)) decided

fateseal :: Resolution.Resolution -> PlayerQuantity.PlayerQuantity -> Game.Type.Game ()
fateseal resolution (PlayerQuantity.MkPlayerQuantity ref quantity) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      -- The players who FATESEAL, not the ones fatesealed (CR 701.29a); whose
      -- library is looked at is fatesealOne's separate choice.
      fatesealers = Common.apnapPlayersOf ref resolution gs
  -- One fatesealer at a time, unlike Scry's two phases: MTGJSON's 2026-08-23
  -- dump has no printing whose text puts "each player", "each opponent" or
  -- "target players" before "fateseal", so no card makes two players
  -- fateseal at once.
  Foldable.for_ fatesealers $ \pid ->
    case Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity of
      -- Zero reaches no library. Rule 701.29 states no zero case of its own.
      Just n | n > 0 -> Common.fatesealOne (Resolution.source resolution) n pid
      _ -> pure ()

-- CR 701.30b: the resolving controller clashes with an opponent they choose, or
-- the player the card names.
clash :: Resolution.Resolution -> Clash.Clash -> Game.Type.Game ()
clash resolution payload = do
  gs <- State.get
  (won, opponents, winning) <- Common.clash resolution (fmap (Slots.playerRefPlayers resolution gs) (Clash.with payload))
  State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) (Clash.slot payload) won)
  Foldable.for_ (Clash.opponent payload) $ \slot ->
    Monad.unless (Foldable.null opponents) (State.modify' (Common.bindPlayerSlot (Resolution.resolving resolution) slot (Set.fromList opponents)))
  Foldable.for_ winning $ \(winner, card) -> do
    Foldable.for_ (Clash.winner payload) $ \slot -> State.modify' (Common.bindPlayerSlot (Resolution.resolving resolution) slot (Set.singleton winner))
    Foldable.for_ (Clash.winningCard payload) $ \slot -> State.modify' (Common.bindObjectsSlot (Resolution.resolving resolution) slot (Seq.singleton card))

-- CR 702.85b: each "as you cascade" action the cascading player has, taken over
-- the exiled batch before the cast decision. The row's SOURCE is the move's, so
-- its Filter is read in the row's context and the prompt names the row's
-- permanent; `resolving` stays the cascade ability, where the batch is bound.
asYouCascade :: (Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) -> Runner.Runner -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game ()
asYouCascade applyOneEffect runSubgame resolution chosen slot = do
  gs <- State.get
  Foldable.for_ (PlayerEffect.cascadeActions (Resolution.controller resolution) gs) $ \(rowSource, criterion) ->
    applyOneEffect
      runSubgame
      (resolution {Resolution.source = Maybe.fromMaybe (Resolution.source resolution) rowSource})
      chosen
      ( Effect.MoveToZone
          ( MoveToZone.MkMoveToZone
              (ObjectRef.ChosenCardFromAmong (ChosenCardFromAmong.MkChosenCardFromAmong slot criterion (HowMany.UpTo (Just (Quantity.Type.Literal 1))) Nothing Nothing Set.empty (PlayerRef.Relative PlayerRelation.You) Nothing False CardSelection.ByChoice False))
              Zone.Battlefield
              EntryRiders.defaultValue {EntryRiders.tapped = TapState.Tapped}
              Nothing
              Nothing
              LibraryPlacement.defaultValue
              Nothing
              Piling.Unpiled
          )
      )

explore :: Settle.Settle -> Resolution.Resolution -> ObjectRef.ObjectRef -> Game.Type.Game ()
explore settle resolution ref = do
  gs <- State.get
  -- CR 701.44d's order: APNAP across seats, then that seat's OWN choice within
  -- it (`id`), not the resolving controller CR 608.2f names. recipientSeat
  -- reads a departed permanent's last known controller, so it agrees with
  -- exploreOne about one that has left (CR 701.44c).
  ordered <- Common.forEachOrder (Resolution.resolving resolution) (Resolution.source resolution) Nothing id (Common.objectRefRecipients resolution gs ref)
  Monad.void (Common.inTurn (fmap (Common.exploreOne settle (Resolution.resolving resolution)) (Maybe.mapMaybe Recipient.objectOf ordered)))

connive :: Settle.Settle -> Resolution.Resolution -> Connive.Type.Connive -> Game.Type.Game ()
connive settle resolution (Connive.Type.MkConnive quantity ref) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
  -- explore's order (CR 701.50c), seats read through last known information
  -- (CR 701.50b).
  ordered <- Common.forEachOrder (Resolution.resolving resolution) (Resolution.source resolution) Nothing id (Common.objectRefRecipients resolution gs ref)
  -- CR 701.50d's N, read ONCE as this instruction is reached (CR 608.2h), so an
  -- earlier conniver's draw and discard cannot move it.
  case Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity of
    Nothing -> pure ()
    Just n -> Monad.void (Common.inTurn (fmap (Common.conniveOne settle (Integer.toNaturalSaturating n)) (Maybe.mapMaybe Recipient.objectOf ordered)))

-- Named ONCE as this instruction is reached (CR 608.2c, 608.2h), and buried
-- through the discard funnel (CR 701.9a): a plain zone change would leave
-- TriggerCondition.Discards silent.
--
-- CR 701.9b's two exceptions, a random discard and a card another player
-- chooses, are refs that ASK, through askingObjects.
--
-- The discarding player is PER CARD, its owner (CR 701.9a): a ref can name
-- several owners' cards at once. A card whose owner cannot be read is skipped
-- rather than filed under the controller.
discard :: Settle.Settle -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Discard.Discard -> Game.Type.Game ()
discard settle resolution chosen discarding = case discarding of
  Discard.These (TheseDiscard.MkTheseDiscard ref mDiscarded) -> do
    named <- Common.askingObjects Common.Present Nothing resolution chosen ref
    gs <- State.get
    let owned oid = fmap (\obj -> (Object.owner obj, [oid])) (Game.lookupObject oid gs)
    Common.buryDiscards (drawnBy ref) settle (Resolution.resolving resolution) mDiscarded (Maybe.mapMaybe owned named)
  Discard.Counted (CountedDiscard.MkCountedDiscard _ _ mDiscarded revealed) -> do
    doomed <- pickDiscards resolution discarding
    -- CR 701.20a: shown together, once every seat has chosen (CR 101.4a) and
    -- before the move, so a redirect into a library is of a revealed card
    -- (CR 701.9c;
    -- cr-701-9c-creeping-dread-reveals-a-discard-library-of-leng-puts-on-top).
    Monad.when revealed . Foldable.for_ doomed $ \(victim, oids) ->
      Foldable.traverse_ (Event.revealResolving (Resolution.resolving resolution) victim) oids
    Common.buryDiscards CardSelection.ByChoice settle (Resolution.resolving resolution) mDiscarded doomed
  Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard _ _ mDiscarded) ->
    pickDiscards resolution discarding >>= Common.buryDiscards CardSelection.ByChoice settle (Resolution.resolving resolution) mDiscarded

-- CR 701.9b: whether the ref draws the cards at random. Cards an earlier
-- instruction drew are only named by the discard.
drawnBy :: ObjectRef.ObjectRef -> CardSelection.CardSelection
drawnBy ref = case ref of
  ObjectRef.RandomCard _ -> CardSelection.AtRandom
  _ -> CardSelection.ByChoice

-- The choices of a discard whose players choose for themselves, made and not
-- acted on (Common.announces): what is chosen is gone from the hand for that
-- player's next choice, in a state the caller undoes.
announceDiscard :: Resolution.Resolution -> Discard.Discard -> Game.Type.Game ()
announceDiscard resolution discarding =
  pickDiscards resolution discarding >>= Foldable.traverse_ (Foldable.traverse_ (State.modify' . Game.deleteObject) . snd)

-- `discard`'s picks, in APNAP order. A card the instruction names itself
-- (Discard.These) is nobody's choice here.
pickDiscards :: Resolution.Resolution -> Discard.Discard -> Game.Type.Game [(PlayerId.PlayerId, [ObjectId.ObjectId])]
pickDiscards resolution discarding = case discarding of
  Discard.These _ -> pure []
  Discard.Counted (CountedDiscard.MkCountedDiscard ref quantity _ _) -> do
    gs <- State.get
    let viewOf = Slots.effectViewOf resolution gs
        context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
    let -- Every player the reference names, in APNAP order (CR 101.4): a slot
        -- that is unfilled, illegal (CR 608.2b) or names an object contributes
        -- nobody.
        victims = Common.apnapPlayersOf ref resolution gs
        -- Read against the VICTIM, not the controller.
        pickFor victim =
          case Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) victim quantity of
            Just n
              | n > 0 -> do
                  -- CR 101.2: a victim this resolution can't cause to discard
                  -- is not asked.
                  let held = Common.causable CausedAct.Discard victim resolution gs (Game.cardsIn Zone.Hand victim gs)
                      -- `n > 0` above, so the clamp never decides anything here.
                      count = Integer.toNaturalSaturating n
                  if count >= Natural.length held
                    -- CR 609.3: discarding the whole hand is forced, so no
                    -- prompt.
                    then pure (victim, held)
                    else do
                      let decider = Decide.deciderFor victim gs
                      choices <- Game.choose (Prompt.ChooseDiscard decider victim held count Seq.empty)
                      -- FILTERED AND COMPLETED: the hand is LARGER than the
                      -- count here, so every omitted card is one the player
                      -- could have discarded. Deduplicated too, since a card
                      -- named twice would fill two of the n slots.
                      let valid = ListUtils.nubOrd (filter (\c -> Foldable.elem c held) choices)
                          filler = filter (\c -> Foldable.notElem c valid) held
                      pure (victim, List.genericTake count (valid <> filler))
            _ -> pure (victim, [])
    -- CR 101.4: every player chooses in APNAP order
    -- (data/scenarios/zone-change/cr-701-9-101-4-noxious-toad-has-each-opponent-discard-in-apnap-order.json),
    -- and only THEN do the actions happen, off the one `gs` above, so no seat's
    -- discard can change what a later seat is offered (CR 101.4a). The split is
    -- a regression fence.
    traverse pickFor victims

  -- CR 107.1c: each player the reference names picks any number of the matching
  -- cards in their own hand, and the picks are then discarded together.
  --
  -- Skipped where the empty set is the only answer, and asked at one candidate,
  -- where "any number" leaves two. The answer is filtered, not trusted, and
  -- asked again over the ceiling, through Game.chooseUpTo.
  Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard ref (AnyNumberMatching.MkAnyNumberMatching filter_ atMost) _) -> do
    gs <- State.get
    let viewOf = Slots.effectViewOf resolution gs
        context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
        victims = Common.apnapPlayersOf ref resolution gs
        pickFor victim = do
          let -- CR 101.2: none a victim this resolution can't cause to discard
              -- holds.
              candidates = Common.causable CausedAct.Discard victim resolution gs (Slots.handCardsOf context gs victim filter_)
              -- Read against the VICTIM.
              ceiling_ = fmap (maybe 0 Integer.toNaturalSaturating . Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) victim) atMost
          if Foldable.null candidates || ceiling_ == Just 0
            then pure (victim, [])
            else (,) victim <$> Game.chooseUpTo (flip Set.member) ceiling_ candidates (Prompt.ChooseAnyNumber (Decide.deciderFor victim gs) victim (Resolution.source resolution) AnyNumberOf.ToDiscard candidates ceiling_ Seq.empty)
    traverse pickFor victims

loseLife :: Settle.Settle -> Resolution.Resolution -> LifeLoss.LifeLoss -> Game.Type.Game ()
loseLife settle resolution (LifeLoss.MkLifeLoss ref quantity cause mTally) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      -- Unordered: there is no CR 121.2c for life, and CR 704.3 checks
      -- state-based actions only as a player would get priority, so no total is
      -- observable in between.
      losers = Slots.playerRefPlayers resolution gs ref
  -- Every number is read off the SAME `gs`.
  --
  -- CR 608.2f: one instruction naming several players is one event, so every
  -- seat's loss shares a Parun.Types.EventGroup. A regression fence, as are the
  -- SetLifeTotal, ExchangeLifeTotals and RedistributeLifeTotals brackets below.
  --
  -- CR 119.3: not through Parun.Engine.Damage, damage being a CAUSE of life
  -- loss (CR 119.2). The opcode's own cause rides along, so a row scoped to
  -- damage does not reach this road
  -- (data/scenarios/life-replacement/cr-119-3-life-loss-from-an-effect-bypasses-the-clause.json).
  --
  -- A loop of losses makes them all as it ends (Common.poolFor), but for one
  -- that counts its own, which must know them now.
  let owed = Map.fromListWith (flip (<>)) (Maybe.mapMaybe (\pid -> fmap ((,) pid . Seq.singleton . Integer.toNaturalSaturating) (Monad.mfilter (> 0) (Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity))) losers)
  pool <- State.gets (Scratch.loopPool . GameState.scratch)
  lost <- case pool of
    Just (LoopPool.Losses pooledCause earlier) -> 0 <$ State.modify' (Common.setPool (Just (LoopPool.Losses pooledCause (Map.unionWith (<>) earlier owed))))
    _ -> Event.simultaneously (Event.loseTogether settle cause owed)
  -- Rule 702.101a's "the total life lost this way": the SETTLED total, so a
  -- player whose loss was stopped contributes nothing
  -- (soulgorger-orgg-under-platinum-emperion-gains-back-only-the-life-actually-lost).
  Foldable.for_ mTally $ \slot -> State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) slot lost)

-- CR 119.3. The `n > 0` guard is CR 119.9.
--
-- CR 608.2f: "each player gains 4 life" is one action, so every seat's gain
-- shares one Parun.Types.EventGroup and a CR 603.2c batch condition sees one
-- trigger event rather than one per seat.
gainLife :: Settle.Settle -> Resolution.Resolution -> PlayerQuantity.PlayerQuantity -> Game.Type.Game ()
gainLife settle resolution (PlayerQuantity.MkPlayerQuantity ref quantity) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      named = Slots.playerRefPlayers resolution gs ref
      -- A player PlayerRef.Together names twice gains twice as much as ONE
      -- event (Angel of Destiny's ruling), not twice.
      times pid = toInteger (Foldable.length (filter (== pid) named))
      gain pid = fmap (* times pid) (Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity)
      gains = Map.fromList (Maybe.mapMaybe (\pid -> fmap ((,) pid . Seq.singleton . Integer.toNaturalSaturating) (Monad.mfilter (> 0) (gain pid))) (ListUtils.nubOrd named))
  -- A loop of gains makes them all as it ends (Common.poolFor).
  case Scratch.loopPool (GameState.scratch gs) of
    Just (LoopPool.Gains earlier) -> State.modify' (Common.setPool (Just (LoopPool.Gains (Map.unionWith (<>) earlier gains))))
    _ -> Event.holdingDraws settle (Event.simultaneously (Event.gainTogether settle gains))

-- CR 701.12c: both sides reach each other's PREVIOUS total, so both deltas are
-- read off the same game state before either is written. Each is proposed as a
-- life loss or a life gain, so replacement effects may modify it
-- (data/scenarios/life-replacement/cr-701-12c-an-exchange-s-lowered-side-is-a-life-loss-the-row-resizes,
-- mister-negative-draws-the-loss-tainted-remedy-made-of-its-gain).
--
-- CR 119.7-8: where a player can't gain or lose the life their side needs, the
-- WHOLE exchange doesn't happen (CR 701.12a;
-- data/scenarios/zone-change/cr-119-7-*.json).
--
-- CR 810.9e needs nothing: teammates sharing a total (Game.lifeSharers) hold
-- the same one, so both deltas are zero.
--
-- The tally is how far the exchange lowered the controller's total, CR 614.1's
-- replacements included, and 0 where the exchange did not happen or did not
-- lower it (mister-negative-*).
exchangeLifeTotals :: Settle.Settle -> Resolution.Resolution -> LifeExchange.LifeExchange -> Game.Type.Game ()
exchangeLifeTotals settle resolution (LifeExchange.MkLifeExchange sides mTally) =
  let tallied lost = Foldable.for_ mTally $ \slot -> State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) slot (Integer.toNaturalSaturating lost))
   in do
        gs <- State.get
        case Common.lifeExchange (Resolution.controller resolution) (Resolution.legal resolution) gs sides of
          Just ((this, thisDelta), (that, thatDelta)) -> do
            -- CR 608.2f: an exchange is ONE action taken on two players, so the
            -- gain and the loss share one Parun.Types.EventGroup.
            lost <- Event.holdingDraws settle . Event.simultaneously $ do
              thisChange <- Common.changeLifeByDelta settle this thisDelta
              thatChange <- Common.changeLifeByDelta settle that thatDelta
              pure
                ( Foldable.sum
                    (fmap (\(_, change) -> negate change) (filter (\(pid, change) -> (pid == Resolution.controller resolution) && (change < 0)) [(this, thisChange), (that, thatChange)]))
                )
            tallied lost
          -- CR 701.12a
          Nothing -> tallied 0

-- CR 701.12g: both values are read off the one pre-exchange `gs` before either
-- is written. A power or toughness is set by a layer-7b effect (CR 613.4b)
-- holding the other value as a literal, for the card's stated duration
-- (CR 611.2a).
--
-- CR 701.12a's all-or-nothing: a side naming no single player, or no creature
-- on the battlefield, or a life total CR 119.7-8 forbids reaching, cancels the
-- whole exchange (data/scenarios/zone-change's CR 701.12 scenarios).
exchangeValues :: Settle.Settle -> Resolution.Resolution -> ExchangeValues.ExchangeValues -> Game.Type.Game ()
exchangeValues settle resolution (ExchangeValues.MkExchangeValues one other duration) = do
  gs <- State.get
  let single xs = case xs of
        [x] -> Just x
        _ -> Nothing
      -- A side's previous value, and what writing a new one does -- Nothing
      -- when CR 119.7-8 forbid it.
      side value = case value of
        ExchangedValue.LifeTotal ref -> do
          pid <- single (Slots.playerRefPlayers resolution gs ref)
          life <- Player.life <$> Map.lookup pid (GameState.players gs)
          pure (life, \new -> if Common.barsLifeChange gs pid (new - life) then Nothing else Just (Monad.void (Common.changeLifeByDelta settle pid (new - life))))
        ExchangedValue.Power ref -> creature ref Projection.powerOf (\new -> SetBasePowerToughness.MkSetBasePowerToughness (Just new) Nothing)
        ExchangedValue.BasePower ref -> creature ref (\oid -> PC.basePower . Projection.project oid) (\new -> SetBasePowerToughness.MkSetBasePowerToughness (Just new) Nothing)
        ExchangedValue.Toughness ref -> creature ref Projection.toughnessOf (SetBasePowerToughness.MkSetBasePowerToughness Nothing . Just)
      creature ref characteristic setting = do
        oid <- single (Slots.objectRefObjects resolution gs ref)
        Monad.guard (Set.member oid (GameState.battlefield gs))
        Monad.guard (Projection.isCreatureOf oid gs)
        previous <- characteristic oid gs
        pure (previous, Just . setBase oid . setting . Quantity.Type.Literal)
      -- CR 611.2c: the one creature is frozen into the stored effect.
      setBase oid setting = State.modify' $ \g -> case Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) duration g of
        Nothing -> g
        Just expiry ->
          let (ts, g1) = Game.freshTimestamp g
              eff =
                ContinuousEffect.MkContinuousEffect
                  { ContinuousEffect.source = Resolution.source resolution,
                    ContinuousEffect.timestamp = ts,
                    ContinuousEffect.expiry = expiry,
                    ContinuousEffect.modification = Modification.SetBasePowerToughness setting,
                    ContinuousEffect.textBoxes = Nothing,
                    ContinuousEffect.affected = Affected.TheseObjects (Set.singleton oid)
                  }
           in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.continuousEffects = eff : StoredEffects.continuousEffects (GameState.stored g1)}}
  -- CR 608.2f: one exchange is one action.
  Foldable.for_ (side one) $ \(oneValue, oneWrite) ->
    Foldable.for_ (side other) $ \(otherValue, otherWrite) ->
      Foldable.for_ ((>>) <$> oneWrite otherValue <*> otherWrite oneValue) (Event.holdingDraws settle . Event.simultaneously)

-- CR 119.5: a DELTA per player against that player's own current total,
-- proposed as a life loss or a life gain. The CR 810.9d choice below is proven
-- in data/scenarios/team's "Biorhythm sets each team's life".
--
-- Evaluated ONCE PER RECIPIENT, a card being able to name a number that is each
-- recipient's own. Every evaluation and delta is read off `gs`, the state
-- before any life moves (CR 608.2h). Under a shared team total
-- (Game.lifeSharers) the member's gain or loss moves the team's (CR 810.9c).
--
-- CR 810.9d: where it names several members of one team, the team chooses one
-- of them, the only one on that team affected; CR 805.2 hands the team's choice
-- to its primary player. Asked in APNAP order, before any life moves.
setLifeTotal :: Settle.Settle -> Resolution.Resolution -> PlayerQuantity.PlayerQuantity -> Game.Type.Game ()
setLifeTotal settle resolution (PlayerQuantity.MkPlayerQuantity ref quantity) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      named = Slots.playerRefPlayers resolution gs ref
      sharers pid = filter (\x -> Foldable.elem x named) (Game.lifeSharers pid gs)
      pickFor (done, kept) pid
        | Foldable.any (\x -> Foldable.elem x done) (sharers pid) = pure (done, kept)
        | otherwise = do
            picked <- Game.chooseAmong (\decider asked -> Prompt.ChoosePlayer decider asked (Resolution.source resolution)) (Game.primaryOf gs pid) (filter (\x -> Foldable.elem x (sharers pid)) (Game.apnapOrder gs))
            pure (sharers pid <> done, kept <> Maybe.maybeToList picked)
  recipients <- fmap snd (Foldable.foldlM pickFor ([], []) (filter (\x -> Foldable.elem x named) (Game.apnapOrder gs)))
  -- CR 608.2f: one instruction setting several players' totals is one event.
  Event.holdingDraws settle . Event.simultaneously . Foldable.for_ recipients $ \pid ->
    Foldable.for_ (Map.lookup pid (GameState.players gs)) $ \player ->
      -- An undeterminable total is no instruction, asked per recipient: one
      -- seat's unanswerable count says nothing about the others.
      Foldable.for_ (Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity) $ \total ->
        Common.changeLifeByDelta settle pid (total - Player.life player)

-- CR 104.3e: the players the reference names lose the game IMMEDIATELY, as the
-- effect applies, where CR 104.3b-d wait for the next priority.
--
-- ONE call over the whole set for CR 104.4a's sake: a seat-at-a-time loop would
-- settle the second-to-last departure as the last player's win instead of a
-- draw. A loop's losers join one such call as its pass ends (Common.poolFor).
loseGame :: Resolution.Resolution -> PlayerRef.PlayerRef -> Game.Type.Game ()
loseGame resolution ref = do
  gs <- State.get
  let named = Set.fromList (filter (\pid -> not (PlayerEffect.precludes GameOutcome.Lose pid gs)) (Slots.playerRefPlayers resolution gs ref))
  case Scratch.loopPool (GameState.scratch gs) of
    Just (LoopPool.Losers earlier) -> State.modify' (Common.setPool (Just (LoopPool.Losers (Set.union earlier named))))
    _ -> Common.loseGameTogether named

-- CR 104.2b: the players the reference names win the game together.
winGame :: Resolution.Resolution -> PlayerRef.PlayerRef -> Game.Type.Game ()
winGame resolution ref = do
  gs <- State.get
  Departure.winTogether (fmap ((,) (Resolution.source resolution)) (Slots.playerRefPlayers resolution gs ref))

-- CR 104.4c with CR 801.15: the game is a draw for the controller and each
-- player within their range, who leave it; everyone else plays on. Under an
-- unlimited range, or for CR 801.18's planar source, that is the whole table.
drawGame :: ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
drawGame source controller = do
  gs <- State.get
  let drawn = Players.table (Plane.rangePerspective source controller gs) gs
  Departure.leaveGameTogether True Departure.Type.Drew (filter (\x -> Foldable.elem x drawn) (Game.apnapOrder gs))

-- Snap Judgment: this game decides its match, for whoever files its result
-- (Parun.Play.Series.noting). Nothing reads it in a game that is not one of a
-- match.
winnerWinsMatch :: Game.Type.Game ()
winnerWinsMatch = State.modify' (\gs -> gs {GameState.match = (GameState.match gs) {MatchScope.decides = True}})

-- CR 119.7 / 119.8: redistribute life totals, each new total being CR 119.5's
-- gain or loss of the necessary amount. The roster is the players IN the game
-- (CR 102.1), not the keys of GameState.players, which keep a departed seat's
-- row, within the controller's range but for CR 801.18's planar source
-- (Parun.PlanechaseSpec's Doctor's Tomb case). Every total is read ONCE, before
-- the prompt and before any life moves (CR 608.2h).
--
-- Filtered, not trusted, all-or-nothing: only a whole permutation is a legal
-- answer, so a bad one falls back to redistributing among nobody. CR 119.7-8's
-- restrictions ride beside `isPermutation` below (data/scenarios/zone-change's
-- Reverse the Sands scenarios), as does CR 810.9f's "not more than one member
-- of each team" under a shared team total (Game.lifeSharers).
redistributeLifeTotals :: Settle.Settle -> ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
redistributeLifeTotals settle source controller = do
  gs <- State.get
  let candidates = Players.table (Plane.rangePerspective source controller gs) gs
      lifeOf pid = maybe 0 Player.life (Map.lookup pid (GameState.players gs))
      offered = fmap (\pid -> (pid, lifeOf pid)) candidates
  -- With one candidate or none every assignment is the same.
  Monad.when (Foldable.length candidates > 1) $ do
    assignment <- Game.choose (Prompt.ChooseRedistribution (Decide.deciderFor controller gs) controller offered)
    let takers = Map.keysSet assignment
        givers = Set.fromList (Map.elems assignment)
        -- Set equality also settles injectivity: a repeated giver makes
        -- `givers` smaller than `takers`.
        isPermutation = Set.isSubsetOf takers (Set.fromList candidates) && takers == givers
        -- CR 119.7 / 119.8, read off the same pre-redistribution `gs` every
        -- total is.
        reachable (taker, giver) = not (Common.barsLifeChange gs taker (lifeOf giver - lifeOf taker))
        oneEach =
          Foldable.and
            ( do
                taker <- Set.toList takers
                other <- Set.toList takers
                pure (taker == other || Foldable.notElem other (Game.lifeSharers taker gs))
            )
    -- CR 608.2f: one redistribution is one action taken on every seat it names.
    Monad.when (isPermutation && oneEach && Foldable.all reachable (Map.toList assignment)) . Event.holdingDraws settle . Event.simultaneously . Foldable.for_ (Map.toList assignment) $ \(taker, giver) ->
      Common.changeLifeByDelta settle taker (lifeOf giver - lifeOf taker)

-- CR 702.179c: a player who HAS speed goes up, a player with NONE has their
-- speed BECOME the value. decreaseSpeed must not create a speed out of nothing.
-- No cap: nothing in rule 702.179 bounds speed from above
-- (docs/synthetic-readings/whether-an-effect-can-raise-speed-past-4.md).
increaseSpeed :: Resolution.Resolution -> PlayerQuantity.PlayerQuantity -> Game.Type.Game ()
increaseSpeed resolution (PlayerQuantity.MkPlayerQuantity ref quantity) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      revving = Slots.playerRefPlayers resolution gs ref
  Foldable.for_ revving $ \pid ->
    case Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity of
      Just n
        | n > 0 ->
            let by :: Natural.Type.Natural
                by = Integer.toNaturalSaturating n
                faster p = p {Player.speed = Just (maybe by (+ by) (Player.speed p))}
             in State.modify' (\g -> g {GameState.players = Map.adjust faster pid (GameState.players g)})
      _ -> pure ()

-- CR 702.179: speed drops by this much, never below the floor the CARD prints.
-- A player with NO SPEED (CR 702.179b) stays that way.
decreaseSpeed :: Resolution.Resolution -> SpeedDecrease.SpeedDecrease -> Game.Type.Game ()
decreaseSpeed resolution d = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      slowing = Slots.playerRefPlayers resolution gs (SpeedDecrease.player d)
      atLeast = toInteger (SpeedDecrease.floor d)
  Foldable.for_ slowing $ \pid ->
    case Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid (SpeedDecrease.quantity d) of
      Just n
        | n > 0 ->
            let slower p = p {Player.speed = fmap (\was -> Integer.toNaturalSaturating (max atLeast (toInteger was - n))) (Player.speed p)}
             in State.modify' (\g -> g {GameState.players = Map.adjust slower pid (GameState.players g)})
      _ -> pure ()

-- Rainbow Dash's "20% cooler" and "reset your coolness" alike.
setCoolness :: Resolution.Resolution -> PlayerQuantity.PlayerQuantity -> Game.Type.Game ()
setCoolness resolution (PlayerQuantity.MkPlayerQuantity ref quantity) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
  Foldable.for_ (Slots.playerRefPlayers resolution gs ref) $ \pid ->
    Foldable.for_ (Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) pid quantity) $ \n ->
      State.modify' (\g -> g {GameState.players = Map.adjust (\p -> p {Player.coolness = Integer.toNaturalSaturating n}) pid (GameState.players g)})

-- CR 701.21a: the players the slot names each sacrifice `quantity` permanents
-- matching the filter, and EACH OF THEM chooses which.
--
-- CR 101.4: every pick is taken first, in APNAP order, and only then does
-- anything leave the battlefield.
playerSacrifices :: Settle.Settle -> Resolution.Resolution -> PlayerSacrifices.PlayerSacrifices -> Game.Type.Game ()
playerSacrifices settle resolution edict = do
  doomed <- pickSacrifices resolution edict
  picked <- State.get
  -- CR 101.4's "then the actions happen simultaneously": the picks from every
  -- seat go to the funnel as ONE batch against one board, so a Rest in Peace
  -- sacrificed by one opponent still exiles what the other's pick would
  -- otherwise bury
  -- (data/scenarios/event/cr-101-4-an-edict-s-picks-are-sacrificed-as-one-event-so-rest-in-peace-exiles-th.json).
  moved <- Event.sacrificeAllReturning settle (Foldable.concatMap (\(victim, oids) -> fmap (\oid -> (victim, oid)) oids) doomed)
  -- The PERMANENTS the funnel sacrificed, under their battlefield ids, for a
  -- later clause to read through CR 608.2h's last known information.
  Foldable.for_ (PlayerSacrifices.permanents edict) $ \slot -> do
    after <- State.get
    let sacrificed = Common.sacrificedBetween picked after
    Monad.unless (Foldable.null sacrificed) (State.modify' (Common.bindObjectsSlot (Resolution.resolving resolution) slot (Seq.fromList sacrificed)))
  -- The CARDS those permanents became in a graveyard: a land only on the
  -- battlefield is no land card there (Eumidian Wastewaker's ruling).
  Foldable.for_ (PlayerSacrifices.buried edict) $ \slot -> Common.bindBuried (Resolution.resolving resolution) slot moved

-- The choices of an edict, made and not acted on: announceDiscard's posture.
announceSacrifices :: Resolution.Resolution -> PlayerSacrifices.PlayerSacrifices -> Game.Type.Game ()
announceSacrifices resolution edict =
  pickSacrifices resolution edict >>= Foldable.traverse_ (Foldable.traverse_ (State.modify' . Game.deleteObject) . snd)

-- `playerSacrifices`' picks, in APNAP order, off ONE `gs`: the action's where
-- this is one member's part of a loop's (Common.actionBoard), less what the
-- loop has already sacrificed. Each joins the enclosing loop's record
-- (CR 101.4b).
pickSacrifices :: Resolution.Resolution -> PlayerSacrifices.PlayerSacrifices -> Game.Type.Game [(PlayerId.PlayerId, [ObjectId.ObjectId])]
pickSacrifices resolution (PlayerSacrifices.MkPlayerSacrifices players who filter_ also quantity _ _ selection) = do
  gs <- Common.actionBoard (Resolution.resolving resolution) (Resolution.source resolution)
  live <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      -- Read once as the effect begins (CR 608.2h), in APNAP order.
      victims = Common.playersWho viewOf context gs who (Common.apnapPlayersOf players resolution gs)
      -- `made` is every earlier victim's pick, which CR 101.4b lets a later
      -- victim know.
      pickFor made victim = fmap (made |>) $
        -- Read against the VICTIM.
        case Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) victim quantity of
          Just n
            | n > 0 -> do
                -- Candidates are what the VICTIM controls, ascending, so both
                -- the elision and a short transcript are deterministic.
                -- Replacement.sacrificeCandidates puts CR 101.2's "can't be
                -- sacrificed" on this path. Framed by `source`, so "a creature
                -- other than this creature" never offers the source itself.
                -- Over the resolution's slots, a cast cost's sacrificed
                -- permanent among them (data/scenarios/resolve's "Fatal Grudge
                -- offers each opponent").
                --
                -- None this resolution can't cause the victim to sacrifice, so
                -- where none is left nothing is asked and the instruction falls
                -- short below.
                let slots = Binding.recipientsBySlot (Resolution.legal resolution) (Slots.slotBindings (Resolution.resolving resolution) gs)
                    candidatesOf kind = Common.stillPresent live . Common.causable CausedAct.Sacrifice victim resolution gs $ Replacement.sacrificeCandidates (Filter.perspective context) slots victim (Just (Resolution.source resolution)) kind gs
                    decider = Decide.deciderFor victim gs
                    -- `n > 0` above, so the clamp never decides anything here.
                    total = Integer.toNaturalSaturating n
                    -- Several kinds are asked a permanent at a time, so each
                    -- pick can leave the rest what they need.
                    owed = case also of
                      [] -> [(filter_, total)]
                      _ : _ -> Foldable.concatMap (\kind -> List.genericReplicate total (kind, 1)) (filter_ : also)
                    pickKinds taken pending = case pending of
                      [] -> pure taken
                      (kind, count) : rest -> do
                        picks <- pickKind taken kind count (fmap fst rest)
                        pickKinds (taken <> picks) rest
                    -- CR 609.3: a permanent of two kinds goes for one, and
                    -- never where that would shorten the whole (Claim.sparing;
                    -- To the Slaughter's ruling, 2016-04-08;
                    -- to-the-slaughter-takes-an-animated-planeswalker-and-a-creature-together).
                    spared taken later pool = Claim.sparing (fmap (Set.fromList . untaken taken . candidatesOf) later) (untaken taken pool)
                    untaken taken = filter (\oid -> Foldable.notElem oid taken)
                    pickKind taken kind count later = do
                      let candidates = spared taken later (candidatesOf kind)
                      case selection of
                        -- CR 701.21a with nobody choosing. From every permanent
                        -- the victim controls that matches, CR 101.2's "can't"
                        -- included: a drawn permanent that can't be sacrificed
                        -- is chosen and stays (CR 101.3;
                        -- tyrant-of-discord-draws-a-permanent-that-cant-be-sacrificed-and-stops).
                        -- Narrowed to the candidates for CR 603.12's shortfall
                        -- below. What a loop already took is not drawn again, a
                        -- regression fence.
                        CardSelection.AtRandom -> do
                          drawn <- Game.drawDistinct Prompt.RandomObject count (untaken taken (Common.stillPresent live (Replacement.sacrificePool (Filter.perspective context) slots victim (Just (Resolution.source resolution)) kind gs)))
                          pure (filter (\oid -> Foldable.elem oid candidates) drawn)
                        CardSelection.ByChoice -> do
                          picked <-
                            if Natural.length candidates <= count
                              then pure (Set.fromList candidates)
                              else Game.choose (Prompt.ChooseSacrifices decider victim (Resolution.source resolution) candidates count (Common.earlierPicks victim live <> fmap (Bifunctor.second Set.fromList) made))
                          -- FILTERED AND COMPLETED, not merely filtered: an
                          -- edict is not "may", so an answer naming too few
                          -- would cheat it, and CR 609.3 caps it at "as much as
                          -- possible".
                          let wanted = min count (Natural.length candidates)
                              valid = filter (\oid -> Set.member oid picked) candidates
                              filler = filter (\oid -> Foldable.notElem oid valid) candidates
                          pure (List.genericTake wanted (valid <> filler))
                chosen <- pickKinds [] owed
                -- CR 603.12: too few to sacrifice is an instruction not done.
                Monad.when (Natural.length chosen < Foldable.sum (fmap snd owed)) Common.fallShort
                pure (victim, chosen)
          _ -> pure (victim, [])
  doomed <- fmap Foldable.toList (Foldable.foldlM pickFor Seq.empty victims)
  Foldable.for_ doomed $ \(victim, oids) ->
    Monad.unless (Foldable.null oids) (State.modify' (Common.recordLoopPick (LoopPick.MkLoopPick victim (Set.fromList oids) False)))
  pure doomed

-- CR 701.38a: each player, starting with the seat the payload specifies and
-- proceeding in turn order, votes for one of the listed choices. The tally then
-- binds the objects tied for most votes at one slot, or one tally per word
-- (CR 701.38b).
--
-- An object vote's listed choices are swept ONCE, as the vote begins, so every
-- voter chooses from the same list, less what lies outside their own range
-- (CR 801.5a).
vote :: Resolution.Resolution -> Vote.Vote -> Game.Type.Game ()
vote resolution (Vote.MkVote starter choices secret upToOne) = do
  gs <- State.get
  let -- Rule 701.38a's "specified player". A reference naming several names the
      -- first in PlayerId order, and one naming nobody falls back to CR 109.5's
      -- "you".
      begin = case Slots.playerRefPlayers resolution gs starter of
        pid : _ -> pid
        [] -> Resolution.controller resolution
      -- turnOrderFrom answers the SEATING roster (CR 800.5), so Players.table
      -- is what keeps a departed seat from being asked to vote. Within the
      -- controller's range (CR 801.10), every seat for a planar source
      -- (CR 801.18; Parun.PlanechaseSpec's "Prime Minister's Cabinet Room's
      -- vote").
      voters = filter (\pid -> Foldable.elem pid (Players.table (Plane.rangePerspective (Resolution.source resolution) (Resolution.controller resolution) gs) gs)) (Game.turnOrderFrom begin gs)
      -- CR 701.38d: a seat given extra votes casts them ALL here, before the
      -- next seat votes. Each is its own prompt.
      --
      -- The votes a grant only OFFERS come after the seat's own, each grant's
      -- "may" asked on its own and its ballots cast at once. A seat with
      -- nothing to vote for is asked no "may": either answer casts no ballot
      -- (CR 101.3).
      ballotsOf offers ask voter = do
        own <- Monad.replicateM (Natural.toIntSaturating (PlayerEffect.votesAllowed voter gs)) (ask voter)
        offered <- Traversable.for
          ( do
              Monad.guard (not (Foldable.null (offers voter)))
              (grant, grantEffect@(PlayerEffect.Type.AdditionalVotes (ExtraVotes.Optional count))) <- PlayerEffect.offeredExtras voter gs
              pure (grant, grantEffect, count)
          )
          $ \(grant, grantEffect, count) -> do
            answer <- Game.choose (Prompt.OfferedExtra (Decide.deciderFor voter gs) voter grant grantEffect)
            case answer of
              OptionalDecision.Exercises -> Monad.replicateM (Natural.toIntSaturating count) (ask voter)
              OptionalDecision.Declines -> pure []
        pure (own <> Foldable.concat offered)
      -- Rule 701.38a states no way to abstain. Card text that does ("up to
      -- one", Vote.upToOne) makes no ballot an answer, so one candidate is
      -- asked too, and an answer outside the offer casts none.
      ballotAmong chooser voter offered = case NonEmpty.nonEmpty offered of
        Nothing -> pure Nothing
        Just (sole :| []) | not upToOne -> pure (Just sole)
        Just listed -> do
          answer <- Game.choose (Prompt.ChooseVote (Decide.deciderFor chooser gs) voter (Resolution.resolving resolution) listed upToOne)
          pure $ case answer of
            Just picked | Foldable.elem picked listed -> Just picked
            _ | upToOne -> Nothing
            _ -> Just (NonEmpty.head listed)
      -- CR 801.5a / 801.5b: a word is no object or player.
      choosable reach choice = case choice of
        BallotChoice.ForObject oid -> Foldable.all (\you -> Projection.objectInRangeGiven grants you oid gs) reach
        BallotChoice.ForPlayer pid -> Foldable.elem pid (Players.table reach gs)
        BallotChoice.ForWord _ -> True
      grants = Projection.controlGrants gs
      -- Each ballot is logged as it is cast, an object snapshotted as it is
      -- voted for, and the vote is logged as finished once the last is in,
      -- which reveals a secret one's.
      --
      -- A seat with nothing to vote for did not vote (CR 101.3), and a vote
      -- nobody cast never finished; one answering "up to one" with nothing did
      -- (docs/decisions/whether-players-finish-voting-when-every-voter-abstains.md;
      -- cr-801-7-model-of-unity-misses-a-vote-with-an-abstainer-out-of-range).
      --
      -- `listedFor` is each voter's share of the listed choices.
      --
      -- An effect may have another player choose how a seat votes
      -- (Combat.handedChooser), each handing row's chooser settled once for the
      -- whole vote. The seat still votes, so its extra votes, its "may" and its
      -- ballots stay its own. What the chooser picks lies in their range as
      -- well as the voter's:
      -- docs/decisions/whose-range-cuts-a-vote-another-player-chooses.md.
      cast listedFor = do
        (choosers, _) <-
          Foldable.foldlM
            ( \(acc, settled) voter -> do
                (handed, settled') <- Combat.handedChooser HandedChoice.Votes settled voter
                pure (maybe acc (\chooser -> Map.insert voter chooser acc) handed, settled')
            )
            (Map.empty, Map.empty)
            (filter (not . Foldable.null . listedFor) voters)
        let chooserOf voter = Map.findWithDefault voter voter choosers
            offers voter = filter (choosable (Plane.rangePerspective (Resolution.source resolution) (chooserOf voter) gs)) (listedFor voter)
            logged voter = do
              picked <- ballotAmong (chooserOf voter) voter (offers voter)
              let ballot = fmap (Ballot.MkBallot voter) (picked >>= traverse (\x -> Projection.objectSnapshot x gs))
              Foldable.for_ ballot (Common.logBallot secret (chooserOf voter))
              pure ((voter, picked), ballot)
        ballots <- fmap Foldable.concat (Traversable.for voters (ballotsOf offers logged))
        let voted = Set.fromList (if upToOne then voters else Maybe.mapMaybe (fmap Ballot.voter . snd) ballots)
        Monad.unless (Set.null voted) (State.modify' (Event.recordEvent (GameEvent.VoteFinished (VoteFinished.MkVoteFinished voted (Seq.fromList (Maybe.mapMaybe snd ballots)) secret))))
        pure (fmap fst ballots)
  case choices of
    VoteChoices.Objects objects -> do
      let -- CR 109.2 / 109.2a: the battlefield, or the graveyards the text names.
          candidates = case VoteObjects.graveyards objects of
            Nothing -> Slots.battlefieldMatching resolution gs (VoteObjects.filter objects)
            Just scope -> Common.graveyardCards (Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)) (Resolution.legal resolution) (Resolution.source resolution) (Resolution.controller resolution) gs (ZoneScope.Scoped scope) (VoteObjects.filter objects)
          -- CR 801.5a: a voter left with none casts no ballot (CR 101.3).
          candidatesFor voter = filter (\oid -> Foldable.all (\you -> Projection.objectInRangeGiven grants you oid gs) (Plane.rangePerspective (Resolution.source resolution) voter gs)) candidates
      case candidates of
        -- CR 101.3: nobody votes and nothing is bound, unless the text lets a
        -- seat vote for nothing.
        [] | not upToOne -> pure ()
        _ -> do
          ballots <- fmap (fmap snd) . cast $ fmap BallotChoice.ForObject . candidatesFor
          let tallyOf oid = Foldable.length (filter (== Just (BallotChoice.ForObject oid)) ballots)
              best = Foldable.maximum (0 : fmap tallyOf candidates)
              -- None at all where nobody voted.
              winners = if best <= 0 then [] else filter (\oid -> tallyOf oid == best) candidates
              voted = filter (\oid -> tallyOf oid > 0) candidates
              bound = if VoteObjects.anyVotes objects then voted else winners
              -- Each voted-for object's tally, for a later Effect.ForEach over
              -- the slot to read as that member's amount.
              tallies = Map.fromList (fmap (\oid -> (Recipient.ToObject oid, Natural.length (filter (== Just (BallotChoice.ForObject oid)) ballots))) voted)
          State.modify' (Common.bindObjectsSlot (Resolution.resolving resolution) (VoteObjects.slot objects) (Seq.fromList bound))
          Foldable.for_ (VoteObjects.others objects) $ \slot ->
            State.modify' (Common.bindObjectsSlot (Resolution.resolving resolution) slot (Seq.fromList (filter (not . flip Foldable.elem winners) voted)))
          State.modify' (Common.overHolderBindings (Resolution.resolving resolution) (Map.adjust (\binding -> binding {Binding.Type.perMember = Just (fmap toInteger tallies)}) (VoteObjects.slot objects)))
    -- CR 701.38b's words. No empty case: the list is printed on the card.
    VoteChoices.Words voteWords -> do
      let offered = fmap BallotChoice.ForWord (NonEmpty.toList voteWords)
      ballots <- cast (const offered)
      -- Every word is bound, including the ones nobody voted for: an absent
      -- slot would read as no answer rather than as zero.
      --
      -- Each voter's own count rides beside the tally as Binding.perMember,
      -- every voter keyed, zeros included, so a later Effect.ForEach over the
      -- players reads the voter's ballots as the same InSlot
      -- (cr-701-38d-elrond-s-two-fellowship-votes-by-one-voter-are-two-picks).
      Foldable.for_ voteWords $ \word -> do
        let votedFor = do
              (voter, Just (BallotChoice.ForWord chosen)) <- ballots
              Monad.guard (chosen == word)
              pure voter
            perVoter = Map.fromList (fmap (\voter -> (Recipient.ToPlayer voter, Natural.length (filter (== voter) votedFor))) voters)
        State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) word (Natural.length votedFor))
        State.modify' (Common.overHolderBindings (Resolution.resolving resolution) (Map.adjust (\binding -> binding {Binding.Type.perMember = Just (fmap toInteger perVoter)}) word))
    -- CR 701.38b's players: every player still in the game, less the voter for
    -- "another player", within the voter's range as well as the controller's,
    -- neither applying to a planar source (CR 801.5a, 801.18). A voter left
    -- with no candidate casts no ballot (CR 101.3).
    --
    -- The tally keys every candidate, zeros included. Bound only once a ballot
    -- is cast, so the bind is never a write without an act
    -- (Common.happenedBetween); an unbound slot reads as the all-zero tally
    -- would (Quantity.VotesReceived).
    VoteChoices.Players (VotePlayers.MkVotePlayers another slot) -> do
      let table = Players.table (Plane.rangePerspective (Resolution.source resolution) (Resolution.controller resolution) gs) gs
          candidatesFor voter = filter (\pid -> not (another && pid == voter) && Foldable.elem pid (Players.table (Plane.rangePerspective (Resolution.source resolution) voter gs) gs)) table
      picks <- fmap (fmap snd) . cast $ fmap BallotChoice.ForPlayer . candidatesFor
      let tally = Map.fromList (fmap (\pid -> (pid, Natural.length (filter (== Just (BallotChoice.ForPlayer pid)) picks))) (Foldable.concatMap candidatesFor voters))
      Monad.when (Foldable.any Maybe.isJust picks) (State.modify' (Common.overHolderBindings (Resolution.resolving resolution) (Map.insert slot (Binding.toVotes tally))))

-- CR 608.2d: "you" (CR 109.5) holds the opening bid, then each other bidder in
-- turn order may top the high bid, round after round, until every seat but the
-- high bidder has declined to top it (Pain's Reward's ruling), so a seat that
-- passed may top a later bid. The bidders are the seats still playing within
-- the controller's range (CR 801.10), cut to "you" and the seats Bid.bidders
-- names.
--
-- No ceiling: Illicit Auction's ruling has the high bidder LOSE that much life
-- rather than pay it, so a bid past the bidder's life total is legal. An answer
-- at or below the high bid (NumberFloor.HighBid) declines to top it.
bid :: Resolution.Resolution -> Bid.Bid -> Game.Type.Game ()
bid resolution (Bid.MkBid opening others highBidSlot highBidderSlot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      start = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) opening)
      named = Slots.playerRefPlayers resolution gs others
      bidders = filter (\pid -> (pid == Resolution.controller resolution || Foldable.elem pid named) && Foldable.elem pid (Players.table (Plane.rangePerspective (Resolution.source resolution) (Resolution.controller resolution) gs) gs)) (Game.turnOrderFrom (Resolution.controller resolution) gs)
      -- The seats after `holder` in turn order, wrapping, `holder` left out.
      after holder = case List.break (== holder) bidders of
        (before, _ : rest) -> rest <> before
        (before, []) -> before
      -- `waiting` are the seats still to be asked since the last bid; the
      -- bidding ends when none is left.
      auction high holder waiting = case waiting of
        [] -> pure (high, holder)
        bidder : rest -> do
          answer <- Game.choose (Prompt.ChooseNumber (Decide.deciderFor bidder gs) bidder (Resolution.resolving resolution) high NumberFloor.HighBid Nothing Set.empty)
          if answer > high
            then auction answer bidder (after bidder)
            else auction high holder rest
  (high, winner) <- auction start (Resolution.controller resolution) (after (Resolution.controller resolution))
  State.modify' (Common.bindAmountSlot (Resolution.resolving resolution) highBidSlot high)
  State.modify' (Common.bindPlayerSlot (Resolution.resolving resolution) highBidderSlot (Set.singleton winner))
