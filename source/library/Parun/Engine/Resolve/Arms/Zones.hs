{-# LANGUAGE Safe #-}

-- applyOneEffect's arms from moveToZone to bid, one function per
-- Effect constructor, cut from Parun.Engine.Resolve.Effect along its order so the
-- arms compile in parallel. Each takes the recursion of Parun.Engine.Resolve.Effect
-- it calls back into, then the resolution parameters its body reads, then the
-- constructor's fields.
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
import qualified Parun.Engine.Attach as Attach
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Claim as Claim
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Departure as Departure
import qualified Parun.Engine.Discover as Discover
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Choice as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Create as Event
import qualified Parun.Engine.Event.Library as Event
import qualified Parun.Engine.Event.Move as Event
import qualified Parun.Engine.Event.Outside as Event
import qualified Parun.Engine.Event.Propose as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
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
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Resolve.Common as Common
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Restamp as Restamp
import qualified Parun.Engine.Sticker as Sticker
import qualified Parun.Engine.Warp as Warp
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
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
import qualified Parun.Types.BlockChoice as BlockChoice
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardGuess as CardGuess
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CarryOver as CarryOver
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.Clash as Clash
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
import qualified Parun.Types.EntryBlock as EntryBlock
import qualified Parun.Types.EntryHost as EntryHost
import qualified Parun.Types.EntryLink as EntryLink
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.ExchangeCardZones as ExchangeCardZones
import qualified Parun.Types.ExchangeOwnership as ExchangeOwnership
import qualified Parun.Types.ExchangeValues as ExchangeValues
import qualified Parun.Types.ExchangeZones as ExchangeZones
import qualified Parun.Types.ExchangedValue as ExchangedValue
import qualified Parun.Types.ExileLooker as ExileLooker
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.ExtraVotes as ExtraVotes
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForEachNumber as ForEachNumber
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameOutcome as GameOutcome
import qualified Parun.Types.GameSettings as GameSettings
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
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeExchange as LifeExchange
import qualified Parun.Types.LifeLoss as LifeLoss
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
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayBudget as PlayBudget
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.PutSticker as PutSticker
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.RangeOfInfluence as RangeOfInfluence
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Repeat as Repeat
import qualified Parun.Types.RepeatIf as RepeatIf
import qualified Parun.Types.RepeatPicks as RepeatPicks
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Result as Result
import qualified Parun.Types.ReturnWatch as ReturnWatch
import qualified Parun.Types.Reveal as Reveal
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

moveToZone :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> MoveToZone.MoveToZone (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
moveToZone settle resolving source controller legal chosen (MoveToZone.MkMoveToZone ref zone entry mSlot origin placement duration piling) =
  -- ONE object through CR 400.7's funnel, shared by the two arms below.
  let -- CR 400.7: the funnel mints a new incarnation in `zone`, owner-relative
      -- (CR 400.3). The riders (CR 110.5b), the library position (CR 401.2) and
      -- the controller (CR 110.2a) are handed to it rather than written
      -- afterward, so CR 614.1c's entry loop and the Moved snapshot read the
      -- settled values. No CR 800.4b guard: a departed player controls no
      -- resolving spell or ability (CR 800.4a, CR 800.4d). Answers the fold's
      -- state: the ids that have arrived so far, and the incarnations in
      -- reverse -- Nothing for a member that did not arrive.
      --
      -- CR 608.2f makes the whole sweep ONE event, so each member is judged
      -- against `asOf` -- the board the event began on -- and against
      -- `sofar`, the members that have already arrived out of it. Threading a
      -- fold rather than a traverse is what carries those two: the funnel processes
      -- one member at a time, which is an implementation order CR 608.2f gives
      -- nobody the right to observe, and the two values are what keep it
      -- unobservable. `sofar` ACCUMULATES rather than naming every target up
      -- front because a member still in its old zone is not on the battlefield
      -- for a sweep to find anyway; only an arrived one needs excluding.
      --
      -- `asOf` is the board the event began on: `before`, but for a batch that
      -- is one part of a larger event (Common.onOneBoard, Common.applyClause),
      -- whose earlier parts it does not show. What was in force there applies to
      -- each member's entry though it has since gone, and what has arrived since
      -- does not (CR 614.4, 614.17a).
      moveOne mover mAttack mBlocked frozen before asOf (sofar, acc) (target, (position, above)) = do
        let (under, putter) = mover target
        hosted <- chosenHost (Maybe.fromMaybe controller under) frozen asOf sofar target
        mNew <- case hosted of
          -- CR 303.4g: nothing it may enchant, so the Aura stays where it is.
          Nothing -> pure Seq.empty
          Just seed -> Event.changeZoneEnteringIn settle {Settle.entering = State.modify' . Common.linkCraftMaterials resolving} (Just asOf) sofar seed (specifiedSeat (Maybe.fromMaybe controller under) frozen) source target zone position frozen under putter
        -- CR 614.6: the move was cancelled, or the id was already gone (CR
        -- 603.7c). Nothing entered, so there is nothing to bind.
        Foldable.for_ mNew $ \newId -> do
          -- CR 401.7: LibraryPlacement.Beneath's depth, where the arrival
          -- landed in a library (CR 400.3's owner's); Game.sinkInLibrary's
          -- clamp is the rule's "fewer than N cards".
          Monad.when (above > 0) $ do
            landedIn <- State.gets (Game.lookupObject newId)
            Foldable.for_ landedIn $ \obj ->
              Monad.when (Object.zone obj == Zone.Library) $
                State.modify' (Game.sinkInLibrary (Natural.toIntSaturating above) (Object.owner obj) newId)
          -- CR 508.4, via Parun.Engine.Combat -- which is also what keeps this
          -- from looking like a declaration, so CR 508.3a's attack triggers see
          -- nothing. CR 506.3b refuses a controller who is not the active
          -- player, which the funnel above has already settled. What it
          -- attacks was read ONCE ahead of this fold (see mAttack below).
          Foldable.for_ mAttack (\specified -> Combat.putOntoBattlefieldAttacking specified newId)
          -- CR 509.4, the blocking twin one rule over, through the same
          -- Parun.Engine.Combat function the Create arm hands its tokens to, so
          -- CR 506.3e and CR 509.4a's two no-op conditions are decided in one
          -- place whichever opcode put the creature there. The attacker was
          -- read ONCE ahead of this fold (see mBlocked below), so CR 608.2f's
          -- single event cannot see it move between members.
          Foldable.for_ mBlocked (\blocked -> Combat.putOntoBattlefieldBlocking blocked newId)
          -- CR 610.3: a move with a duration is only half of a pair, so the
          -- incarnation that arrived is registered against the event that ends
          -- it (Parun.Engine.MoveDuration.endingOf), and against the zone it came
          -- from (rule 610.3's "its previous zone"). Parun.Engine.MoveDuration is
          -- where the second one-shot effect that reads this happens; nothing a
          -- card prints performs it. Per ARRIVAL, which is CR 713.8c: a melded
          -- permanent leaves as two cards and both come back.
          let watched = do
                lasting <- duration
                ending <- MoveDuration.endingOf lasting source legal controller
                from <- fmap Object.zone (Game.lookupObject target before)
                pure
                  ReturnWatch.MkReturnWatch
                    { ReturnWatch.ending = ending,
                      ReturnWatch.zone = from,
                      ReturnWatch.link = EntryLink.MkEntryLink source (Game.readingAcquisition resolving source before source) resolving,
                      ReturnWatch.putter = controller
                    }
          Foldable.for_ watched $ \watch ->
            State.modify' (\g -> g {GameState.movedUntil = Map.insert newId watch (GameState.movedUntil g)})
          -- CR 400.7 / 607.5: which object's effect put this permanent onto
          -- the battlefield, and with which of its abilities, for
          -- Filter.EnteredWithSource, and which keyword minted that ability, for
          -- Filter.EnteredUsing. Read off where the incarnation landed, so a
          -- redirected move records nothing.
          landed <- State.gets (fmap Object.zone . Game.lookupObject newId)
          Monad.when (landed == Just Zone.Battlefield) $ do
            State.modify' (Common.linkEntrant resolving source newId)
            State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.enteredUsing = Common.resolvingKeyword resolving g}) newId (GameState.objects g)})
        -- CR 614.1c with CR 616.1g's Voice of All example: the member's
        -- as-enters effects run before the next member's entry applies, in the
        -- order Event.orderEntries settled. What follows an entry waits for
        -- the batch (CR 614.12, 616.1), run below once the bracket has closed,
        -- each its own event
        -- (docs/decisions/what-follows-a-replaced-entry-is-its-own-event.md).
        -- CR 614.13b's exclusion of later members still in a library from a
        -- mill is not needed: every as-enters mill asks a kicker (Monstrous
        -- War-Leech, Urborg Lhurgoyf), and only a spell is kicked (CR
        -- 702.33d), never a member of a batch.
        Settle.entryEffects settle (== EntryRun.AsEnters)
        pure (Foldable.foldr Set.insert sofar mNew, mNew : acc)
      -- CR 303.4f's choice for an Aura the effect puts onto the battlefield
      -- "attached to" a host it describes (EntryHost.Chosen, Nomad
      -- Mythmaker's "a creature you control"), and CR 301.5b's for an
      -- Equipment (One Last Job's "attached to a creature you control"): the
      -- rule's "any other applicable effects", so the offer is the
      -- permanent's own entryHostsFor
      -- narrowed by the effect's filter, made by the player it enters under
      -- or the one the effect names instead (Takklemaggot's "that creature's
      -- controller chooses", through askedChooser and so CR 800.4g, and asked
      -- only where there is a host to choose), or drawn at random and asked of
      -- nobody (CardSelection.AtRandom, Infectious Rage's "choose a creature
      -- at random this Aura can enchant").
      -- Asked here rather than inside the funnel because the filter is card
      -- text read in this resolution's context; a replacement that sends the
      -- card elsewhere discards the answer unused. Answers the
      -- funnel's seed, Nothing for CR 303.4g's "remains in its current zone",
      -- and Just Nothing for every move the rider does not narrow, which the
      -- funnel seats itself. Judged on `asOf`, before any member moved, MINUS
      -- the members (Attach.hostStands), the funnel's own CR 608.2f reading:
      -- Retether's ruling of 2007-02-01.
      -- Players are never admitted: the filter describes objects.
      --
      -- CR 303.4i's EntryHost.Specified narrows the same offer to the objects
      -- or players the slot names instead (Necrotic Plague's "attached to that
      -- creature", Radiant Grace's "attached to target opponent", CR 303.4f's
      -- player host), so a named host the Aura could not enchant leaves it
      -- where it is rather than letting its controller pick another.
      --
      -- A transformed entry is judged on its back face (CR 712.11a,
      -- Attach.showingFace): Radiant Restraints enchants a player.
      chosenHost mover riders asOf sofar target = do
        live <- State.get
        let board = Event.batchBoard target (Just asOf) live
            now = if EntryRiders.transformed riders then Attach.showingFace (fmap Face.name (Game.cardOf target board >>= Card.backFace)) target board else board
            isAura = Set.member Subtype.Aura (Projection.subtypesOf target now)
            isEquipment = Set.member Subtype.Equipment (Projection.subtypesOf target now)
            narrowed
              | zone == Zone.Battlefield,
                Maybe.isNothing (EntryRiders.faceDown riders),
                isAura || isEquipment = do
                  let hosts = Common.hostsNamed resolving source controller legal riders live now (filter (Attach.hostStands sofar live) (Attach.entryHostsFor mover target now))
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
                  asked <- maybe (pure (Just mover)) (Common.askedChooser resolving source controller legal) chooser
                  maybe (pure Nothing) (\who -> Attach.chooseEntryHost who subject hosts) asked
         in case EntryRiders.attachedTo riders of
              Just (EntryHost.Chosen CardSelection.AtRandom _ _) -> fmap (fmap Recipient.ToObject) (Game.drawAmong Prompt.RandomObject (Maybe.mapMaybe Recipient.objectOf hosts))
              Just (EntryHost.Chosen CardSelection.ByChoice chooser _) -> byChoice chooser
              Just (EntryHost.Specified _) -> byChoice Nothing
              Nothing -> byChoice Nothing
      -- CR 303.4f, 303.4i: the same choice for what becomes an Aura only as it
      -- enters, a Copy Enchantment Flickerform returns (ruling of 2013-07-01),
      -- made once it is one (Entry.seatEnteringAura). The scenarios
      -- cr-303-4f-flickerform-returns-a-copy-enchantment-attached-to-the-creature-it-returned
      -- and cr-303-4f-a-copy-enchantment-infectious-rage-returns-is-attached-to-a-creature-drawn-at-random
      -- prove it.
      specifiedSeat mover riders = do
        Monad.guard (Maybe.isJust (EntryRiders.attachedTo riders))
        Just $ \entrant board hosts -> do
          live <- State.get
          pickHost mover riders entrant (Common.hostsNamed resolving source controller legal riders live board hosts)
      -- The context a CHOICE's candidates are filtered in, off the board the
      -- choice is being made on: the resolution's own slots ride along, so a
      -- card offering "a permanent card from among them" (Midnight Tilling)
      -- offers only what an earlier clause of this resolution named.
      chooseContext g = Slots.effectContext g resolving controller source legal (Slots.slotBindings resolving g)
   in do
        -- CR 610.3b: the specified event has already happened since this
        -- ability triggered, so the object doesn't move. CR 610.3a says the
        -- same of a spell or activated ability put onto the stack, and one
        -- test answers both -- for a source leaving the battlefield, CR 400.7
        -- makes the source one incarnation, so "has it left" is the same
        -- question whichever rule asks it. Glorious Protector's ruling is the
        -- printed statement of it: if it leaves the battlefield before its
        -- triggered ability resolves, no creatures are exiled. A watched
        -- target is the same question of the slot's object, and Calix,
        -- Destiny's Hand's ruling the statement: its target enchantment gone
        -- or otherwise illegal (CR 608.2b), nothing is exiled
        -- (Parun.Engine.MoveDuration.watchedObject).
        --
        -- Ahead of the GATHER, so the CR 608.2d choice is not put to anybody
        -- either: with nothing able to move, that question has no board behind
        -- it.
        declined <- State.gets (\gs -> Foldable.any (\lasting -> MoveDuration.hasHappened lasting resolving source legal controller gs) duration)
        Monad.unless declined $ do
          -- CR 608.2f / 614.17a: a pick is offered by what could enter as the
          -- event began (`asOf` below), the board the move is judged on.
          eventBoard <- Common.actionBoard resolving source
          -- WHICH objects move, gathered first and moved second, so the CR 608.2d
          -- and CR 401.4 questions between the two steps are asked of the whole
          -- batch.
          let gather r = case r of
                -- NOT routed through objectRefObjects: that function reads `slotGroup`
                -- then `chosen`, never `slotOne`, and slotOne is what lets a slot an
                -- EARLIER EFFECT OF THIS SAME RESOLUTION bound name its object here.
                -- A declared target is read out of `chosen` behind CR 608.2b's
                -- re-validation; a slot `chosen` does not mention was never targeted
                -- and is read live. Membership rather than preference keeps a target
                -- from losing its re-validation to a binding sharing its name.
                -- A slot bound to a GROUP names every member, a slot bound to one
                -- names that one, and a TARGETED slot names EVERY still-legal
                -- recipient -- not one, which is the SlotArity.Many objectRefSlots
                -- declares; legalOne declines a slot naming several. An empty list is
                -- an unbound slot, every target gone illegal, or CR 115.6's zero
                -- targets chosen. fromAmongMembers is where those three and their
                -- rules live, shared with the two "from among them" refs so they
                -- cannot read the slot differently.
                ObjectRef.InSlot slot -> Common.fromAmongMembers legal resolving chosen slot
                -- Mulch's "all land cards revealed this way", the arm above's plural.
                -- NOT routed through objectRefObjects, for the InSlot arm's reason:
                -- the members come off slotBoundObjects, which reads the single
                -- binding an earlier effect of this resolution left as well as the
                -- group. The same read chooseCardFromAmong makes, off the pre-move
                -- state (CR 608.2c), so the matched half and "the rest" -- a LATER
                -- clause naming the same slot with InSlot, which finds these cards
                -- gone (CR 400.7) -- cannot see different groups. A looked-at card
                -- put back into the library it is in is gone too, a new object by
                -- CR 701.20d (Event.forgetShown).
                ObjectRef.EachCardFromAmong (EachCardFromAmong.MkEachCardFromAmong slot filter_) -> do
                  members <- Common.fromAmongMembers legal resolving chosen slot
                  gs <- State.get
                  pure (Slots.matchingFromAmong legal resolving controller source gs filter_ members)
                -- The resolving controller's own hand, not objectRefObjects'
                -- planar team's: the controller performs the move (CR 608.2c)
                -- and cannot move a teammate's cards (CR 810.5;
                -- docs/decisions/a-planes-you-is-the-planar-team.md).
                -- Pools of Becoming in Two-Headed Giant --
                -- data/scenarios/planechase/cr-810-5-pools-of-becoming-bottoms-only-the-planar-controller-s-hand.json.
                ObjectRef.EachCardInYourHand -> State.gets (Game.cardsIn Zone.Hand controller)
                -- Each ref gathered in the order written, before anything
                -- moves, so the members move as ONE batch (CR 608.2f); an
                -- object two refs name moves once.
                ObjectRef.AllOf refs -> fmap (ListUtils.nubOrd . Foldable.concat) (traverse gather (NonEmpty.toList refs))
                -- Every other ref is swept or asked ONCE off the PRE-MOVE state (CR
                -- 608.2c, CR 608.2f) through askingObjects, then moved one at a time,
                -- each judged against the board the batch began on and against the
                -- siblings that have already arrived (see moveOne). CR 400.3 files a
                -- hand arrival under Object.owner, and CR 110.2a hands a battlefield
                -- arrival to the player the effect instructed. A ref naming players
                -- names no object. askingObjects' match is exhaustive, so a new arm
                -- is classified there; only a slot read needing fromAmongMembers'
                -- single binding, as the two arms above do, belongs here.
                _ -> Common.askingObjects offered Nothing resolving source controller legal chosen r
              -- CR 608.2d: a pick of what to exile is offered only what this
              -- resolution can cause to be exiled (The Master, Multiplied), and
              -- a pick of what moves onto the battlefield only what can enter.
              offered
                | zone == Zone.Battlefield = Common.Possible State.get (\oid live -> Common.canEnter resolving source controller legal entry oid (Event.batchBoard oid (Just eventBoard) live))
                | zone == Zone.Exile = Common.Possible State.get (Common.mayBeActedOn CausedAct.Exile resolving source controller)
                | otherwise = Common.Present
          -- A move stating its origin finds only what is in that zone: Tinybones,
          -- Bauble Burglar's "from their graveyard" with a discarded card madness
          -- exiled.
          gathered <- gather ref
          gathering <- State.get
          let present = filter (\target -> Foldable.all (\from -> Game.zoneOf target gathering == Just from) origin) gathered
          -- CR 701.24a: a shuffled pile moves in the order Prompt.Shuffle
          -- answers, the Cloak arm's channel, so the CR 400.7 incarnations
          -- arrive in no order a player knows. One card is one order.
          targets <- case present of
            _ : _ : _ | piling == Piling.Shuffled -> Game.honourShuffle present <$> Game.ask (Prompt.Shuffle present)
            _ -> pure present
          -- CR 608.2h: a depth's amount is read once, off the pre-move board.
          depthBoard <- State.get
          let depthOf quantity =
                maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor (Slots.effectViewOf resolving source legal depthBoard) (chooseContext depthBoard) depthBoard resolving source quantity)
          arrivals <- Common.settleArrivals (Common.askedChooser resolving source controller legal) depthOf zone placement targets
          -- The batch's own board, read after CR 401.4's arrangement asks (which
          -- move nothing) and before any member does.
          before <- State.get
          -- The board the event this batch is part of began on: `before`, or a
          -- loop action's or simultaneous clause's (Common.onOneBoard).
          asOf <- Common.actionBoard resolving source
          -- CR 701.40e's own three conditions, read off that same board, or a
          -- walk down a library; the `arrived` bind below is where both are
          -- applied and where the case for reading a rider here is written out.
          let manifested = fmap FaceDownState.reason (EntryRiders.faceDown entry) == Just FaceDownReason.Manifested
              fromOwnLibrary target = case Game.lookupObject target before of
                Just obj -> Object.zone obj == Zone.Library && Object.owner obj == controller
                Nothing -> False
              walked = case ref of
                ObjectRef.TopOfLibraryUntil {} -> True
                _ -> False
              oneAtATime =
                Foldable.length arrivals > 1
                  && (walked || (zone == Zone.Battlefield && manifested && Foldable.all (fromOwnLibrary . fst) arrivals))
          -- CR 608.2h: the counts the riders carry, settled ONCE off that same
          -- board and before the fold, so no member of the batch can see how many
          -- counters an earlier member arrived with (CR 608.2f).
          --
          -- CR 608.2h likewise for the players a granted ability names as the
          -- grant applies (Takklemaggot's "that player"), off the same board.
          let granting = entry {EntryRiders.characteristics = fmap (Common.bakeAtGrant (Common.oneSeat legal resolving source controller before) (Slots.objectRefObjects legal resolving controller source before)) (EntryRiders.characteristics entry)}
              frozen = Common.freezeRiders (Slots.effectViewOf resolving source legal before) (chooseContext before) before resolving source granting
          -- CR 509.4's parenthetical: the attacking creature the effect
          -- SPECIFIED, named by slot. Read ONCE, ahead of the fold and off the
          -- same pre-move board the riders' counts were settled on, so CR 608.2f's
          -- single event cannot see it move; through fromAmongMembers, the reader
          -- every "the object this slot names" site shares, so a targeted slot
          -- and one a trigger bound (Aetherplasm's "that creature") read the same
          -- way.
          --
          -- Exactly one object or nothing: CR 509.4 names ONE attacking creature,
          -- and no printing names several. Nothing here is Combat's own no-op
          -- case anyway.
          mBlocked <- case EntryRiders.blocking entry of
            Nothing -> pure Nothing
            -- CR 509.4's main clause: Combat asks the controller.
            Just EntryBlock.Chosen -> pure (Just BlockChoice.AnyAttacker)
            Just (EntryBlock.Specified slot) -> do
              named <- Common.fromAmongMembers legal resolving chosen slot
              pure $ case named of
                [attacker] -> Just (BlockChoice.SpecifiedAttacker attacker)
                _ -> Nothing
          -- CR 508.4's rider, read ONCE off the same pre-move board for
          -- mBlocked's reason.
          let mAttack = Common.entryAttack legal resolving entry before
              -- CR 110.2a: whose control each object enters under and who puts
              -- it there. Read once, off the pre-move board.
              handover = Common.entryHandover legal resolving source controller before (EntryRiders.under entry)
          -- ONE event, which is what Event.simultaneously stamps on everything the
          -- fold records: CR 608.2f processes an action taken on multiple objects
          -- simultaneously, and one opcode is one such action however many objects
          -- the ref swept. The fold's own comments already rest on that sentence --
          -- `before` and the frozen riders are there because no member may observe
          -- another -- so the bracket adds no claim they do not, and CR 603.2c's
          -- batch conditions are what a board can finally read it with.
          --
          -- The per-member CR 616.1 loop inside Event.changeZoneEnteringIn is no
          -- argument for N groups: Event.destroyIn runs exactly such a loop inside
          -- one bracket, and Parun.Engine.Sba's CR 704.3 pass nests deeper still.
          -- CR 616.1g is where the rules say events nest at all -- a replacement
          -- may apply to "an event contained within the first event" -- so a
          -- replacement opportunity per member is not a second event.
          --
          -- Around the FOLD alone. The gathers above ask CR 608.2d choices and CR
          -- 401.4 arrangements, which move nothing and record nothing; a bracket
          -- reaching over them would only widen what the group means.
          --
          -- CR 701.40e is the one exception the rules write to that reading: "if
          -- an effect instructs a player to manifest multiple cards from their
          -- library, those cards are manifested one at a time." Then the opcode
          -- is not one action taken on several objects but several actions, so
          -- each card gets its own event -- its own board, its own frozen riders,
          -- and no sibling to exclude, which is what lets the second card's CR
          -- 614.12 determination count the first one (Parun.FaceDownSpec's
          -- Ethereal Ambush under Synthetic Encircling Net). The board each leaves
          -- is filed before the next enters (CR 603.4): data/scenarios/trigger's
          -- Ethereal Ambush scenario proves it.
          --
          -- The gate reads the RIDER (CR 708.2's manifest reason), the
          -- destination and where the cards are, never the effect's identity:
          -- CR 701.40's keyword action is what a face-down battlefield arrival
          -- out of a library IS. Both of the rule's own restrictions are in it --
          -- MULTIPLE, so a single card takes the ordinary path, and THEIR
          -- LIBRARY, which CR 400.3 makes the owner's, so a manifest out of
          -- another player's library or out of exile (Ghastly Conscription) stays
          -- one event.
          --
          -- Laelia, the Blade Reforged's ruling of 2024-06-07 adds a second
          -- exception, which reads the REF: cards moved "until" one of them
          -- matches (cascade and discover included) go one at a time, and one
          -- player's walk ends before the next player's begins
          -- (docs/decisions/whether-players-exiling-cards-until-go-in-step.md).
          -- Which cards a walk takes is still settled up front. The Laelia
          -- scenarios under data/scenarios/moves-together prove it.
          arrived <- case handover of
            Nothing -> pure []
            Just mover
              | oneAtATime -> fmap Foldable.concat . Traversable.for arrivals $ \arrival -> do
                  now <- State.get
                  let riders = Common.freezeRiders (Slots.effectViewOf resolving source legal now) (chooseContext now) now resolving source entry
                  fmap (reverse . snd) (Event.simultaneously (moveOne mover mAttack mBlocked riders now now (Set.empty, []) arrival) <* Settle.entryEffects settle (const True) <* State.modify' Trigger.fileBoards)
              | otherwise -> do
                  -- CR 616.1 / 101.4c: the order the members' entries apply in,
                  -- or their other moves ask in.
                  ordered <-
                    if zone == Zone.Battlefield
                      then Event.orderEntries (fst . mover) (Set.fromList (fmap fst arrivals)) (fmap fst arrivals)
                      else pure (fmap fst (Event.inAskingOrder before (fmap (\(oid, _) -> (oid, zone)) arrivals)))
                  let inOrder = Maybe.mapMaybe (\oid -> fmap ((,) oid) (lookup oid arrivals)) ordered
                  batch <- fmap (reverse . snd) (Event.simultaneously (Event.amongPending (fst . mover) (fmap fst arrivals) (Foldable.foldlM (moveOne mover mAttack mBlocked frozen before asOf) (Set.empty, []) inOrder)))
                  -- CR 613.7m: the members that entered the battlefield together
                  -- take their stamps in APNAP order, each seat choosing its own.
                  -- Not on the one-at-a-time road above, whose cards enter at
                  -- separate moments.
                  Restamp.settle (Bookkeeping.nextTimestamp (GameState.bookkeeping before)) (Foldable.concatMap Foldable.toList batch)
                  Settle.entryEffects settle (const True)
                  pure batch
          -- CR 400.7j: what arrived, for a later effect of this resolution or a
          -- delayed ability it arms (CR 603.7c).
          Common.bindObjects resolving mSlot (Foldable.concatMap Foldable.toList arrived)
          -- CR 700.3 / 608.2c: the controller made them a pile.
          Monad.unless (piling == Piling.Unpiled || Foldable.all Foldable.null arrived) $
            State.modify' (Event.recordInstructed InstructedAct.GroupIntoPile (Just controller) resolving)

-- CR 701.12d / 701.12f: every named player's two zones swap their cards, an
-- empty zone included. Both zones are the player's own (CR 400.3), so every
-- card is owned by that player, which is CR 701.12d's condition. One CR
-- 608.2f event over every card, each direction read off the same pre-move
-- board, so a card that just arrived is never sent back; each card is a CR
-- 400.7 move with its own CR 616.1 opportunity. There is no CR 701.12e
-- hand-off to make: what is attached is an Aura, Equipment or Fortification
-- permanent (CR 701.3a), and none of these zones holds a permanent.
--
-- Cards entering a library go to its default end in the order read, which is
-- no player's choice to take: every printing shuffles that library at once
-- (Scryfall o:"exchange your" -o:"life total" -o:control, 2026-09-26: Harness
-- Infinity, Morality Shift, Mordenkainen). An exchange into a library with no
-- shuffle would refute this.
exchangeZones :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ExchangeZones.ExchangeZones -> Game.Type.Game ()
exchangeZones settle resolving source controller legal (ExchangeZones.MkExchangeZones player pair) = do
  before <- State.get
  let (one, other) = ZonePair.zones pair
      exchanging = Common.apnapPlayersOf player legal resolving source controller before
      moves =
        Foldable.concatMap
          (\pid -> fmap (\oid -> (oid, other)) (Game.zoneMembers one pid before) <> fmap (\oid -> (oid, one)) (Game.zoneMembers other pid before))
          exchanging
  Monad.void (Event.changeZonesTogether settle moves)

-- CR 701.12d: the one card each ref names exchange zones, each going where
-- the other was. `other` is asked only once `one` has named a card
-- `exchangeable` admits, so a source that has left (CR 400.7) or phased out
-- (CR 702.26b) asks nobody. The aura swap's
-- hand card is chosen from every card the filter admits, not only those that
-- could enchant the host: an unattachable pick is a legal choice whose result
-- is nothing (Arcanum Wings ruling, 2007-05-01, and CR 702.65b).
--
-- Whether BOTH halves can happen is decided before either does (CR 701.12a):
-- two distinct cards in different zones, one owner for both (CR 701.12d), and
-- a card entering the battlefield can be attached as below. A side naming no
-- card, as an empty library's top card, exchanges nothing: CR 701.12d's "even
-- if one zone is empty" is Effect.ExchangeZones', which trades a zone's whole
-- contents (data/scenarios/ante/ante-darkpact-empty-library-takes-the-card-but-exchanges-nothing.json).
-- Then one CR 608.2f
-- event: each card to the other's zone, filed under its owner (CR 400.3), a
-- permanent under the resolving controller (CR 110.2a), and a library card at
-- the end the other left.
--
-- A card entering in place of an attached permanent enters attached to that
-- permanent's host (CR 701.12e), so CR 303.4f asks nobody, and one that cannot
-- legally be (CR 303.4i, through attachmentFor) stops both halves. An Aura card
-- entering in place of an UNATTACHED permanent -- one a text change made a
-- non-Aura (CR 612.1 reaches the type line, and CR 704.5p then detaches it) --
-- is CR 303.4f's, its host chosen here rather than by the funnel so that CR
-- 303.4g's "remains in its current zone" stops the other half too, and never
-- the leaving permanent itself. Parun.AuraSpec's AuraSwap group and
-- data/scenarios/ante/ante-darkpact-takes-an-opponents-ante-card.json are the
-- proof; the no-host and self-host halves are fences, every Aura card those
-- boards offer having a host other than the source. Either way the entering
-- card is judged as the resolving controller's (Attach.entryAttachmentFor),
-- a fence too: AuraSwap's Aura card comes from its controller's own hand.
--
-- Implementation-defined: a library card from neither end of its library,
-- which LibraryPosition cannot name, sends the other card to the bottom. CR
-- 701.12d names no position, and no printed card exchanges with a card inside
-- a library.
exchangeCardZones :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ExchangeCardZones.ExchangeCardZones -> Game.Type.Game ()
exchangeCardZones settle resolving source controller legal chosen (ExchangeCardZones.MkExchangeCardZones one other) = do
  ones <- Common.askingObjects Common.Present Nothing resolving source controller legal chosen one
  current <- State.get
  case ListUtils.nubOrd ones of
    [a] | Common.exchangeable a current -> do
      others <- Common.askingObjects Common.Present Nothing resolving source controller legal chosen other
      before <- State.get
      let -- What `card` enters with in place of `left`: Nothing when it
          -- cannot enter, else its attachment seed.
          entering card left = case Game.lookupObject left before of
            Just obj
              | Object.zone obj == Zone.Battlefield -> case Object.attachedTo obj of
                  Just host -> pure (fmap Just (Attach.entryAttachmentFor controller card host before))
                  Nothing
                    | Set.member Subtype.Aura (Projection.subtypesOf card before) -> do
                        let hosts = filter ((/= Just left) . Recipient.objectOf) (Attach.entryHostsFor controller card before)
                        entryHost <- Attach.chooseEntryHost controller card hosts
                        pure (fmap Just (entryHost >>= \h -> Attach.entryAttachmentFor controller card h before))
                    | otherwise -> pure (Just Nothing)
            _ -> pure (Just Nothing)
          zoneOf oid = fmap Object.zone (Game.lookupObject oid before)
          atTop oid = case Game.pileHolderOf oid before of
            Just pid -> take 1 (Game.zoneMembers Zone.Library pid before) == [oid]
            Nothing -> False
          move card left to seed =
            Event.changeZoneAttaching settle (Just before) Set.empty card to (if atTop left then LibraryPosition.Top else LibraryPosition.Bottom) seed TapState.Untapped Map.empty (if to == Zone.Battlefield then Just controller else Nothing) Nothing Facing.FaceUp False False CarryOver.NotCarried False Seq.empty
          ownerOf oid = fmap Object.owner (Game.lookupObject oid before)
      case ListUtils.nubOrd others of
        [b]
          | a /= b,
            Common.exchangeable b before,
            Just zoneA <- zoneOf a,
            Just zoneB <- zoneOf b,
            zoneA /= zoneB,
            ownerOf a == ownerOf b -> do
              seeds <- (,) <$> entering a b <*> entering b a
              case seeds of
                (Just seedA, Just seedB) -> Event.simultaneously (move a b zoneB seedA >> Monad.void (move b a zoneA seedB))
                _ -> pure ()
        _ -> pure ()
    _ -> pure ()

-- CR 701.24: shuffle the objects the refs name into their OWNERS' libraries. Two
-- steps: CR 400.7's move through the same changeZone funnel every destination
-- uses, so a library-entry replacement gets its CR 616.1 opportunity (CR 400.3
-- files the arrival under Object.owner), then CR 701.24a's randomisation.
--
-- The owners are read before either, because the shuffle runs whether or not the
-- move did (CR 701.24c), an object already gone by its last known information
-- (CR 608.2h). The effect's own PlayerRef covers a ref naming no object: CR
-- 701.24d's empty set. The UNION of the two, since CR 400.3 sends rule 701.24's
-- objects to their owners' libraries and the named player need not be one of
-- them. Each library is shuffled ONCE (CR
-- 608.2f), and CR 701.24a makes WHO shuffles unobservable.
--
-- Every object the ref names moves as ONE event (CR 608.2f / 603.2c), so
-- Timetwister's hand and graveyard are one arrival and one shuffle -- proved by
-- Parun.MassEffectSpec's Timetwister group.
--
-- A PlayerRef naming nobody moves and shuffles nothing: an illegal target
-- can't be made to shuffle (CR 608.2b), per Memory's Journey's ruling
-- (2011-09-22). Proved by the scenario
-- memorys-journey-moves-nothing-once-its-player-is-hexproof.
--
-- The slot binds the library incarnations (CR 400.7), for a later count:
-- Winds of Change's "draws that many", each player's own -- proved by
-- Parun.MassEffectSpec's Winds of Change group. One per object moved, the
-- move's leading arrival, since that count is of objects: CR 713.8e and The
-- Great Aurora's and Warp World's rulings count a melded or merged permanent
-- once -- proved by the scenario
-- the-great-aurora-counts-a-melded-permanent-once.
shuffleIntoLibrary :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ShuffleIntoLibrary.ShuffleIntoLibrary -> Game.Type.Game ()
shuffleIntoLibrary settle resolving source controller legal (ShuffleIntoLibrary.MkShuffleIntoLibrary named ref mSlot) = do
  gs <- State.get
  let shufflers = fmap (Slots.playerRefPlayers legal resolving source controller gs) named
      targets = if fmap Foldable.null shufflers == Just True then [] else ListUtils.nubOrd (Slots.objectRefObjects legal resolving controller source gs ref)
      -- The owners are read before the move, a departed object's off its last
      -- known information (CR 701.24c / 608.2h).
      owners =
        Set.fromList (Maybe.mapMaybe (\target -> Game.ownerWithLastKnown target gs) targets)
          <> Set.fromList (Foldable.fold shufflers)
  arrivals <- Event.changeZonesTogether settle (fmap (\target -> (target, Zone.Library)) targets)
  Common.bindObjects resolving mSlot (Foldable.concatMap (Foldable.toList . Seq.take 1) arrivals)
  -- APNAP (CR 608.2f), which is what makes the ORDER of the Prompt.Shuffle calls
  -- a fact about the rules rather than about PlayerId's Ord.
  Foldable.for_ (filter (\x -> Set.member x owners) (Game.apnapOrder gs)) Event.shuffleLibrary

-- CR 108.3 / 407.3: the one named player becomes the owner of each named
-- object -- Darkpact's "You own target card in the ante". No zone change and
-- no event; a ref naming no one player writes nothing.
setOwner :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SetOwner.SetOwner -> Game.Type.Game ()
setOwner resolving source controller legal (SetOwner.MkSetOwner player ref) = do
  gs <- State.get
  let named = ListUtils.nubOrd (Slots.objectRefObjects legal resolving controller source gs ref)
  case Slots.playerRefPlayers legal resolving source controller gs player of
    [owner] -> State.put (Foldable.foldl' (\g oid -> Game.setOwner oid owner g) gs named)
    _ -> pure ()

-- CR 701.12a / 108.3: the objects each ref names trade owners, each taking the
-- other side's former owner. A side names several where "from anywhere" found
-- a merged permanent's every component (CR 731.3c), and the writes are one
-- simultaneous action (CR 608.2f), so each owner is read from the objects as
-- they stand before any write. All or nothing: an empty side, an object on
-- both sides, or a side with more than one owner exchanges nothing. No zone
-- change; one owner on both sides changes nothing.
exchangeOwnership :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ExchangeOwnership.ExchangeOwnership -> Game.Type.Game ()
exchangeOwnership resolving source controller legal (ExchangeOwnership.MkExchangeOwnership one other) = do
  gs <- State.get
  let named ref = ListUtils.nubOrd (Slots.objectRefObjects legal resolving controller source gs ref)
      ownersOf = ListUtils.nubOrd . Maybe.mapMaybe (fmap Object.owner . (\x -> Game.lookupObject x gs))
      side ref = let oids = named ref in (oids, ownersOf oids)
  case (side one, side other) of
    ((as@(_ : _), [ownerA]), (bs@(_ : _), [ownerB]))
      | Foldable.all (\x -> Foldable.notElem x bs) as ->
          State.put (Foldable.foldl' (\g oid -> Game.setOwner oid ownerA g) (Foldable.foldl' (\g oid -> Game.setOwner oid ownerB g) gs as) bs)
    _ -> pure ()

-- CR 407.4: "the owner of an object is the only player who can ante that
-- object". Each named object one of the named players owns moves to the
-- ante, all of them as one event (CR 608.2f); any other is left where it is,
-- and a move that names nobody writes nothing, so CR 118.12's "If you do"
-- reads it as not having happened. The pure sweep, the read effectIsImpossible's
-- Ante arm makes, so the offer and the instruction name the same objects.
ante :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Ante.Ante -> Game.Type.Game ()
ante settle resolving source controller legal (Ante.MkAnte player ref mSlot) = do
  gs <- State.get
  let named = Slots.objectRefObjects legal resolving controller source gs ref
  let anteing = Slots.playerRefPlayers legal resolving source controller gs player
      theirs oid = case Game.lookupObject oid gs of
        Just obj -> Foldable.elem (Object.owner obj) anteing
        Nothing -> False
      targets = filter theirs (ListUtils.nubOrd named)
  Monad.unless (Foldable.null targets) $ do
    arrivals <- Event.changeZonesTogether settle (fmap (\target -> (target, Zone.Ante)) targets)
    Common.bindObjects resolving mSlot (Foldable.concatMap Foldable.toList arrivals)

-- CR 123.3: each placer puts a sticker of an allowed kind on each named
-- object, through Sticker.place, which holds CR 123.3b's owner gate, CR
-- 123.6b's position and CR 123.3c's payment. Placing nothing writes nothing,
-- so happenedBetween reads it as not having happened.
putSticker :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PutSticker.PutSticker -> Game.Type.Game ()
putSticker resolving source controller legal chosen (PutSticker.MkPutSticker player ref kinds cap free bound optional) = do
  named <- Common.askingObjects Common.Present Nothing resolving source controller legal chosen ref
  placers <- State.gets (\gs -> Slots.playerRefPlayers legal resolving source controller gs player)
  Foldable.for_ placers $ \placer -> Foldable.for_ (ListUtils.nubOrd named) $ \oid -> do
    gs <- State.get
    picked <- Sticker.place optional placer oid kinds (Common.ticketCapOf resolving source controller legal gs cap) free
    Foldable.for_ picked (\placed -> Foldable.for_ bound (\slot -> State.modify' (Common.bindStickerSlot resolving slot placed)))

-- CR 701.24a alone: randomize the named libraries so no player knows their
-- order. Nothing moves, so there is no changeZone call and no CR 616.1
-- opportunity -- the cards a "then shuffle" follows are still the objects they
-- were, with the ids they had, but for a revealed or looked-at one (CR
-- 701.20d, Event.shuffleLibrary).
--
-- APNAP (CR 608.2f) and once per library, the arm above's two reasons: a
-- PlayerRef naming a player twice still shuffles their library once, and the
-- ORDER of the Prompt.Shuffle calls is a fact about the rules rather than about
-- PlayerId's Ord.
--
-- `leftOut` stays out of the shuffle (Event.shuffleLibraryExcept): empty for
-- Effect.Shuffle, the cards an Arrange then moves for its shuffleFirst.
shuffle :: Set.Set ObjectId.ObjectId -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerRef.PlayerRef -> Game.Type.Game ()
shuffle leftOut resolving source controller legal ref = do
  gs <- State.get
  Foldable.for_ (Common.apnapPlayersOf ref legal resolving source controller gs) (Event.shuffleLibraryExcept leftOut)

-- Not implemented: a card filter's mana value judged at a defined X the cast
-- would give the spell (#13719).
offerCastArm :: (Game.Type.Game Result.Result -> Filter.Context -> (Maybe (ObjectId.ObjectId, Filter.View) -> Quantity.Type.Quantity -> Maybe Integer) -> (OnePer.OnePer -> [ObjectId.ObjectId] -> ObjectId.ObjectId -> Bool) -> [ObjectId.ObjectId] -> PlayerId.PlayerId -> CastObligation.CastObligation -> PermissionVerb.PermissionVerb -> Maybe PlayerId.PlayerId -> CastRepetition.CastRepetition -> Bool -> CastOffer.CastOffer -> Game.Type.Game [ObjectId.ObjectId]) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> OfferCast.OfferCast -> Game.Type.Game ()
offerCastArm offerCast runSubgame resolving source controller legal chosen (OfferCast.MkOfferCast ref outsideTheGame caster optionality verb offer repetition copied controlWhileResolving slot) = do
  -- Named HERE rather than inside offerCast so that one function takes the
  -- objects and never the reference: CR 608.2g's offer over a set (Shell of the
  -- Last Kappa) and over one target (Tinybones, the Pickpocket) are then the
  -- same call. Asked, since CR 608.2d's choice may name the card: Word of
  -- Command's "choose a card from it" out of the hand its look bound.
  named <- maybe (pure []) (Common.askingObjects Common.Present Nothing resolving source controller legal chosen) ref
  gs <- State.get
  let -- The SAME context the reference above was gathered through, so an offer
      -- whose restriction reads the source (CR 702.85a) answers what the walk
      -- that named these cards answered.
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      -- Against the source, or against a candidate's own view where the
      -- repetition weighs one (TotalCap.weight).
      evaluate aimed = case aimed of
        Nothing -> Quantity.evaluateFor (Slots.effectViewOf resolving source legal gs) context gs resolving source
        Just (oid, view) -> Quantity.evaluateAgainst (Slots.effectViewOf resolving source legal gs) context gs resolving (Just oid) (Just view)
      -- CastOffer.payableFromSpent: only a card whose mana cost the mana spent
      -- on this ability's {X} could pay stays on offer. That mana is
      -- Object.manaSpent less what paid the rest of the total
      -- (Object.manaSpentOnX), so a cost increase's mana is not counted, and
      -- the payer said which mana that was as the payment settled. The CARD's
      -- mana cost, which in a hand is Card.combined's (CR 709.4, 712.6a, 716.4).
      ability = Game.lookupObject resolving gs
      spent = maybe (Mana.Type.MkMana []) Object.manaSpent ability
      onX = Maybe.fromMaybe spent (ability >>= Object.manaSpentOnX)
      affordable board oid = not (CastOffer.payableFromSpent offer) || maybe False (Mana.couldPayFrom onX . Face.manaCost . Card.combined) (Game.cardOf oid board)
      -- CR 108.2: the offer is of a CARD, so a named copy of a spell (CR
      -- 112.1a) or of a card (CR 707.10a) is not offered: Guile's "play that
      -- card" over the copy it exiled, which CR 707.10a ends at the next check.
      -- An id no longer live passes, for offerCastOnce's first question and
      -- CastOffer's `copied` (Common.castableCopy) to answer.
      -- data/scenarios/guile/cr-707-10a-* prove both copies.
      isCard board oid = maybe True (Game.sourceIsCard . Object.source) (Game.lookupObject oid board)
      -- CR 607.3: "the exiled card's owner may cast that card" is done for each
      -- card of the pile, so a caster named as an owner is offered their own
      -- cards alone. Spell Queller's three-player scenario proves it.
      theirs pid oid = case caster of
        PlayerRef.OwnersOfExiledBy _ _ -> fmap Object.owner (Game.lookupObject oid gs) == Just pid
        _ -> True
      casters = Common.apnapPlayersOf caster legal resolving source controller gs
  -- CR 608.2g names "a player", and a reference resolving to nobody offers the
  -- cast to nobody. CR 400.11: the cards outside the game are the caster's own,
  -- each stood in by an object (Event.holdOwned) the cast brings in.
  -- CR 101.4: several casters take their offers in APNAP order.
  spells <-
    Foldable.concat
      <$> Traversable.for
        casters
        ( \pid -> do
            outside <- if outsideTheGame then Event.holdOwned source pid else pure []
            live <- State.get
            offerCast runSubgame context evaluate (Common.onePerAdmits legal resolving source controller gs) (filter (\oid -> isCard live oid && affordable live oid) (filter (theirs pid) named <> outside)) pid optionality verb (if controlWhileResolving then Just controller else Nothing) repetition copied offer
        )
  -- CR 400.7h: the rest of the effect names the spells, bindObjects's shape.
  Common.bindObjects resolving slot spells

-- CR 707.13: name the copies, look each card up (CR 108.1), create the copies
-- outside the game, and offer their controller the cast of one. The names are
-- card data; nothing here asks which one it holds.
--
-- Garth One-Eye's names are chosen among those not yet chosen for this source.
-- The memory is GameState.namedCopyChoices under the SOURCE's id and the
-- acquisition the ability came with (CR 607.5,
-- docs/decisions/a-permanent-copying-garth-one-eye-again-starts-his-list-over.md),
-- so it holds across a change of control and after the source has left (CR
-- 113.7a), and CR 400.7's new object starts empty. A name is spent whether or
-- not the copy is cast, and with none left nothing is copied (rulings,
-- 2021-06-18). The unchosen names are Common.chooseNameAmong's list.
--
-- Jhoira of the Ghitu Avatar's are distinct reference cards drawn at random
-- (Common.drawReferenceCards). Maelstrom Archangel Avatar's are drawn so per
-- object, each pick narrowed to the object's mana cost as it is or last existed
-- (CR 608.2h), so a creature that died after dealing the damage still names
-- one; one with no mana cost names none
-- (docs/decisions/maelstrom-archangel-avatar-and-no-mana-cost.md).
--
-- CR 118.12: the gate is offered once every pick is drawn, so the payer knows
-- the copies, and an unpaid gate offers nothing. It is offered with no copy
-- made too, the rules leaving the payment to choose.
offerNamedCopy :: (Filter.Context -> PlayerId.PlayerId -> [PrintingId.PrintingId] -> CastOffer.CastOffer -> CopyChoice.CopyChoice -> Game.Type.Game ()) -> (PayGate.PayGate -> Game.Type.Game Bool) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> OfferNamedCopy.OfferNamedCopy -> Game.Type.Game ()
offerNamedCopy offerOutsideCopy gatePaid resolving source controller legal (OfferNamedCopy.MkOfferNamedCopy names count offer payGate choice) =
  let unchosen listed n
        | n <= 0 = pure []
        | otherwise = do
            gs <- State.get
            let acquisition = Game.readingAcquisition resolving source gs source
                spent = foldMap (Map.findWithDefault Set.empty acquisition) (Map.lookup source (GameState.namedCopyChoices gs))
            picked <- Common.chooseNameAmong controller source Seq.empty (NonEmpty.filter (\x -> Set.notMember x spent) listed)
            case picked of
              Nothing -> pure []
              Just name -> do
                State.modify' $ \g -> g {GameState.namedCopyChoices = Map.insertWith (Map.unionWith Set.union) source (Map.singleton acquisition (Set.singleton name)) (GameState.namedCopyChoices g)}
                found <- Game.lookUpCard name
                (Maybe.maybeToList found <>) <$> unchosen listed (n - 1)
   in do
        printingIds <- case names of
          NamedCopySource.Unchosen listed -> unchosen listed count
          NamedCopySource.AtRandom from -> Common.drawReferenceCards resolving source controller legal count from
          NamedCopySource.SameManaCostAs ref from -> do
            gs <- State.get
            let costs = Maybe.mapMaybe (Projection.viewWithLastKnownAnywhere gs >=> Filter.manaCost) (Slots.objectRefObjects legal resolving controller source gs ref)
                narrowed cost = from {FromReference.filter = Filter.Type.And [FromReference.filter from, Filter.Type.HasManaCost cost]}
            Foldable.concat <$> traverse (Common.drawReferenceCards resolving source controller legal count . narrowed) costs
        paid <- maybe (pure True) gatePaid payGate
        Monad.when paid $ do
          g <- State.get
          offerOutsideCopy (Slots.effectContext g resolving controller source legal (Slots.slotBindings resolving g)) controller printingIds offer choice

-- CR 707.14 (Magar of the Magic Strings): the copy is made from the card noted
-- for the SOURCE as it entered (EntryRiders.noted), so a copy of that permanent,
-- which has this ability but no note (CR 707.2), creates nothing, and the
-- note outlives the permanent's leaving (CR 113.7a). The card's last values in
-- the graveyard are its printed ones -- a copy effect ends with the zone change
-- that put it there (CR 400.7) -- so the printing is the copy's whole source.
--
-- Created outside the game, as CR 707.13's is: CR 707.14 names no zone.
offerNotedCopy :: (Filter.Context -> PlayerId.PlayerId -> [PrintingId.PrintingId] -> CastOffer.CastOffer -> CopyChoice.CopyChoice -> Game.Type.Game ()) -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> CastOffer.CastOffer -> Game.Type.Game ()
offerNotedCopy offerOutsideCopy resolving source controller legal offer = do
  gs <- State.get
  Foldable.for_ (Map.lookup source (GameState.notedCards gs)) $ \printingId ->
    offerOutsideCopy (Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)) controller [printingId] offer CopyChoice.CastOne

-- CR 601.3: write the standing permission onto every object the ObjectRef names
-- that lies in the opcode's zone, for the player the PlayerRef names and the
-- stated duration. The zone is the payload's, so a card a CR 614 replacement
-- sent elsewhere (Synthetic Exile Diversion) was not "exiled this way" and gets
-- nothing; proven by
-- cr-601-3-act-on-impulse-under-synthetic-exile-diversion-grants-nothing-in-the-graveyard.
-- GrantZone.AnyPublic is CR 701.17c's reader instead: a milled card Rest in
-- Peace exiled is still "that card"; proven by
-- ark-of-hunger-plays-a-milled-card-rest-in-peace-exiled.
grantPlayFromExile :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GrantPlayFromExile.GrantPlayFromExile -> Game.Type.Game ()
grantPlayFromExile resolving source controller legal (GrantPlayFromExile.MkGrantPlayFromExile duration player ref spending alternativeCost condition verb increase increaseUnless landEnters spellEnters upTo keywords zone matching) =
  let inZone gs oid = maybe False (lies . Object.zone) (Map.lookup oid (GameState.objects gs))
      lies at = case zone of
        GrantZone.Exile -> at == Zone.Exile
        GrantZone.Graveyard -> at == Zone.Graveyard
        GrantZone.AnyPublic -> not (Game.isHiddenZone at)
   in State.modify' $ \gs ->
        -- The sweep every ObjectRef-taking opcode shares: a player recipient, an
        -- illegal slot (CR 608.2b) and a set that matched nothing all arrive empty.
        case filter (inZone gs) (Slots.objectRefObjects legal resolving controller source gs ref) of
          [] -> gs
          targets -> case Slots.playerRefPlayers legal resolving source controller gs player of
            -- CR 716.3d's "that player" is ONE seat and a permission names
            -- one, so a reference naming nobody -- or naming several -- grants
            -- nothing, PlayerRef.InSlot's own collapse.
            [holder] -> case Expiry.arm (Just resolving) legal controller source duration gs of
              -- CR 611.2b: the duration never started, so no permission is stored.
              Nothing -> gs
              Just expiry ->
                let (stamp, stamped) = Game.freshTimestamp gs
                    permission =
                      (ExilePlayPermission.defaultValue holder source)
                        { ExilePlayPermission.expiry = expiry,
                          -- CR 118.14, carried from the opcode unread;
                          -- Parun.Engine.Mana is the only thing that acts on it.
                          ExilePlayPermission.spending = spending,
                          -- CR 118.9, carried from the opcode unread;
                          -- Parun.Engine.Cost is the only thing that acts on it.
                          ExilePlayPermission.alternativeCost = alternativeCost,
                          -- BAKED, Expiry.arm's ForAsLongAs reason: the permission
                          -- outlives this resolution's slots.
                          ExilePlayPermission.condition = fmap (Condition.bakeBound legal) condition,
                          -- The default's Granted origin is CR 716.3d's "other
                          -- effects that allow a player to cast it": a card said
                          -- this, not rule 716.3d, so the Adventure exclusion does
                          -- not reach it.
                          ExilePlayPermission.verb = verb,
                          -- CR 601.2f and CR 614.1d, carried from the opcode
                          -- unread; Parun.Engine.Cost, Parun.Engine.Cast.playLand
                          -- and Parun.Engine.Cast.installSpellEntry act on them.
                          ExilePlayPermission.increase = increase,
                          ExilePlayPermission.increaseUnless = increaseUnless,
                          ExilePlayPermission.landEnters = landEnters,
                          ExilePlayPermission.spellEnters = spellEnters,
                          -- CR 601.3: one budget over every object granted,
                          -- so a play of any of them spends it for all, told
                          -- from another grant's by its stamp.
                          ExilePlayPermission.budget = fmap (\allowance -> PlayBudget.MkPlayBudget allowance (Set.fromList targets) stamp) upTo,
                          -- CR 400.7h, carried from the opcode unread;
                          -- Parun.Engine.Cast.castGrantsOf acts on it.
                          ExilePlayPermission.keywords = keywords,
                          -- CR 400.7h's "that effect": this resolution, the
                          -- one whose delayed entries the cast's spell finds.
                          ExilePlayPermission.resolution = Just resolving,
                          -- CR 601.3e, carried unread: the spell it judges is
                          -- proposed later (Parun.Engine.Cast.heldAdmits).
                          ExilePlayPermission.matching = matching
                        }
                    -- CR 601.3: beside any permission the card already holds,
                    -- each grant being a permission of its own.
                    grant o = o {Object.playPermissions = Object.playPermissions o <> [permission]}
                 in stamped {GameState.objects = Foldable.foldr (Map.adjust grant) (GameState.objects stamped) targets}
            _ -> gs

-- CR 601.3 / 707.12: store a standing permission to cast one copy of the card
-- with each name this resolution chose (CR 201.4, ObjectChoices.names on the
-- source), its printing looked up in the Oracle card reference (CR 108.1). The
-- copy is created outside the game, as CR 707.13's is, each time its holder
-- has priority (Event.offerOutside), and a cast spends the row. A name the
-- reference does not answer stores nothing; so do grantPlayFromExile's empty
-- and plural holders and its duration that never started (CR 611.2b).
-- Discord, Lord of Disharmony's scenarios prove it.
grantCopyCast :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GrantCopyCast.GrantCopyCast -> Game.Type.Game ()
grantCopyCast resolving source controller legal (GrantCopyCast.MkGrantCopyCast duration player spending recopy) = do
  gs <- State.get
  let chosen = Maybe.fromMaybe Map.empty (Game.choiceWithLastKnown Chosen.Names (Game.readingAcquisition resolving source gs source) source gs)
      names = ListUtils.nubOrd (foldMap Set.toList (Map.elems chosen))
  case (Slots.playerRefPlayers legal resolving source controller gs player, Expiry.arm (Just resolving) legal controller source duration gs) of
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
                    (ExilePlayPermission.defaultValue holder source)
                      { ExilePlayPermission.expiry = expiry,
                        ExilePlayPermission.spending = spending,
                        ExilePlayPermission.verb = PermissionVerb.Cast
                      },
                  ActiveCopyCast.ability = resolving,
                  -- BAKED, grantPlayFromExile's condition's reason.
                  ActiveCopyCast.recopy = fmap (Condition.bakeBound legal) recopy
                }
         in stamped {GameState.stored = (GameState.stored stamped) {StoredEffects.copyCasts = StoredEffects.copyCasts (GameState.stored stamped) <> [row]}}
    _ -> pure ()

-- CR 406.3: write the look permission onto every object the ObjectRef names,
-- for each player the PlayerRef names (CR 109.5's "you" unless the card says
-- otherwise), plus CR 702.75a's ExileLooker.TheExiler where the
-- payload asks for it. BOTH, and rule 702.75a's hideaway wants both: the
-- player it instructed to look at the cards before exiling one face down is
-- rule 406.3's continuing looker whatever happens to the permanent afterwards.
--
-- NOT gated on the object being in exile, nor on its being face down: a stamp
-- that landed anywhere else is inert, since Parun.Engine.Exile.mayLookAt reads
-- it only where CR 406.3's default does not already answer yes.
grantLookAtExiled :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GrantLookAtExiled.GrantLookAtExiled -> Game.Type.Game ()
grantLookAtExiled resolving source controller legal grant =
  State.modify' $ \gs ->
    let granted =
          Set.union (Set.fromList (fmap ExileLooker.ThePlayer (Slots.playerRefPlayers legal resolving source controller gs (GrantLookAtExiled.player grant)))) $
            if GrantLookAtExiled.followsExiler grant then Set.singleton ExileLooker.TheExiler else Set.empty
        allow o = o {Object.exileLookers = Set.union granted (Object.exileLookers o)}
     in gs {GameState.objects = Foldable.foldr (Map.adjust allow) (GameState.objects gs) (Slots.objectRefObjects legal resolving controller source gs (GrantLookAtExiled.cards grant))}

-- CR 702.170c: each named card becomes plotted -- the stamp CR 702.170d reads
-- and the GameEvent.Plotted entry a "when this card becomes plotted" trigger
-- reads, both through Parun.Engine.Plot.becomePlotted, so this route and CR
-- 116.2k's special action say the same thing by construction. The victims are
-- enumerated ONCE (CR 608.2f).
--
-- NOT gated on the object being in exile: a stamp that landed elsewhere is
-- inert -- Cost.permitsCastPlotted is asked only of exile's members, and
-- CR 400.7's new incarnation carries no stamp across a zone change.
makePlotted :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
makePlotted resolving source controller legal ref =
  State.modify' $ \gs ->
    Foldable.foldr Plot.becomePlotted gs (Slots.objectRefObjects legal resolving controller source gs ref)

-- CR 702.143d's designation, MakePlotted's arm one rule over and every
-- argument of it unchanged -- the stamp and the cost together, through
-- Parun.Engine.Foretell.becomeForetold, so this route and CR 116.2h's special
-- action say the same thing by construction.
--
-- The payload's reduction rides along because rule 702.143d's second sentence
-- states one where CR 702.170c has none; it is cashed against the exiled
-- card's own mana cost there, once, as this effect resolves.
makeForetold :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> MakeForetold.MakeForetold -> Game.Type.Game ()
makeForetold resolving source controller legal (MakeForetold.MkMakeForetold ref reduction) =
  State.modify' $ \gs ->
    Foldable.foldr (Foretell.becomeForetold reduction) gs (Slots.objectRefObjects legal resolving controller source gs ref)

-- CR 702.185b's designation, MakePlotted's arm one rule over and every
-- argument of it unchanged, through Parun.Engine.Warp.becomeWarped.
makeWarped :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
makeWarped resolving source controller legal ref =
  State.modify' $ \gs ->
    Foldable.foldr Warp.becomeWarped gs (Slots.objectRefObjects legal resolving controller source gs ref)

-- CR 701.69a: remove all the marked damage from each named permanent. The
-- victims are enumerated ONCE (CR 608.2f) off the board as it stands, so an
-- illegal slot (CR 608.2b), a player recipient and a set that matched nothing
-- all heal nothing.
--
-- A direct write and not a funnel, which is rule 702.89a's own road
-- (Parun.Engine.Event's UmbraArmor arm) and CR 701.19a's: healing is no event,
-- so there is nothing for a replacement to be offered or a trigger to see.
healArm :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
healArm resolving source controller legal ref =
  State.modify' $ \gs ->
    let heal = Object.removeDamage
     in gs
          { GameState.objects =
              Foldable.foldr (Map.adjust heal) (GameState.objects gs) (Slots.objectRefObjects legal resolving controller source gs ref)
          }

forEach :: Settle.Settle -> ([DamageEvent.DamageEvent] -> Game.Type.Game ()) -> (Maybe GameState.GameState -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) -> (Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> SlotName.SlotName -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe (Consequence.Consequence [(Recipient.Recipient, (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural), [Response.Response]))]) -> [Recipient.Recipient] -> PayGate.PayGate -> Game.Type.Game [(Recipient.Recipient, (Map.Map PlayerId.PlayerId (Maybe Natural.Type.Natural), [Response.Response]))]) -> (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game ()) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ForEach.ForEach (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
forEach settle deal applyEffectAsOf loopOffers announce runSubgame resolving source controller legal chosen loop@(ForEach.MkForEach ref membership slot _ individually gate outcomes loopOrder) = do
  -- CR 608.2f: WHICH members, swept ONCE from the pre-loop board and then fixed,
  -- so the body can neither shorten the batch nor add to it. Recipients rather
  -- than objects, since rule 608.2f is about "players and/or objects" and
  -- Soulfire Eruption's targets are both.
  swept <- Common.loopMembers resolving source controller legal chosen ref
  -- The loop's own name holds each member in turn through the map handed
  -- down, so a group an earlier loop left under it (below) must not shadow
  -- that member. A REGRESSION FENCE: no card runs two object loops under one
  -- name, so no board observes it. Noted first, so neither this clear nor the
  -- fill below is an act (Common.happenedBetween).
  State.modify' (Common.overHolderBindings resolving (Map.delete slot) . Common.noteLoopGroup resolving slot)
  gs0 <- State.get
  -- CR 608.2d: a "you may" per member is ONE announcement of which members,
  -- made before the first iteration, since the loop is one action (CR 608.2f)
  -- and every choice it offers is announced while it is applied. Asked of the
  -- resolving controller; skipped at no candidate and asked at one, where "any
  -- number" leaves two answers. FILTERED, not trusted (#222), which also keeps
  -- the sweep's order. "Choose one" is asked at two or more, and an answer
  -- naming anything but one member reads as the first, Game.chooseAmong's
  -- posture.
  picked <- case membership of
    LoopMembers.Every -> pure swept
    LoopMembers.AnyNumber
      | Foldable.null swept -> pure []
      | otherwise -> do
          answer <- Game.choose (Prompt.ChooseLoopMembers (Decide.deciderFor controller gs0) controller resolving membership swept)
          pure (filter (\x -> Set.member x answer) swept)
    LoopMembers.One -> case swept of
      _ : _ : _ -> do
        answer <- Game.choose (Prompt.ChooseLoopMembers (Decide.deciderFor controller gs0) controller resolving membership swept)
        pure $ case filter (\x -> Set.member x answer) swept of
          [one] -> [one]
          _ -> take 1 swept
      _ -> pure swept
  let startSeat = case loopOrder of
        LoopOrder.StartingWith player toward -> fmap (\seat -> (seat, toward)) (Common.oneSeat legal resolving source controller gs0 player)
        LoopOrder.Apnap -> Nothing
        LoopOrder.ByController -> Nothing
      -- CR 608.2f's order is asked only where it is observable. A body that
      -- reads no slot naming its member (the loop's own, an earlier loop's
      -- per-member record, Binding.chosenForOthers) and binds nothing, under a
      -- gate that reads none either, runs identically in every order, so no
      -- seat is asked: Mana Echoes' one {C} per sharer, Read the Runes' discard
      -- unless you sacrifice. The scenarios
      -- mana-echoes-adds-colourless-for-each-creature-you-control-sharing-a-type
      -- and read-the-runes-for-each-card-drawn-discards-unless-you-sacrifice-a-permanent
      -- prove it. The gate's own read is a FENCE: no pool loop pairs a gate
      -- reading its member with a body that does not.
      --
      -- Nor is it asked where no gate stands and the body only does what happens
      -- for every member at once (Common.orderless): the rule's order is for an
      -- action that can't be processed simultaneously. Solar Blaze's scenarios
      -- prove it.
      --
      -- Slots.slotsAreExhaustive is not consulted, as Engine.orderInert does:
      -- the one pool loop reading its member only where slotsOf misses it is
      -- Chancellor of the Annex's ArmDelayedTrigger, one delayed ability per
      -- opponent, each watching only its own, which no order changes.
      memberSlots = Set.insert slot (Set.insert Binding.chosenForOthers (Map.keysSet (Map.filter (Maybe.isJust . Binding.Type.perMember) (maybe Map.empty Object.bindings (Game.lookupObject resolving gs0)))))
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
      then Common.askOrder resolving controller id picked
      else Common.forEachOrder resolving source startSeat (\_ -> if orderObservable then Just controller else Nothing) picked
  -- CR 118.12a per member: every offer is made before the first body runs.
  -- Each outcome's instructions then run as a loop of their own over the
  -- members that outcome selects, `body` first (ForEach.outcomes).
  -- A body that is part of the payments' event (Common.joinsPayments) runs
  -- inside it instead. A member's part of the body is performed from what its
  -- payer already chose for it (`chosenFor`, ChosenAhead.ChosenAhead), and an
  -- individually processed loop makes each member's offer as it reaches the
  -- member (`admits`).
  let runOver chosenFor admits gsRun body members = do
        let -- The slots the BODY defines, computed off the instruction rather than the
            -- board: a body effect binds into the resolving object's live bindings and
            -- the next body effect must see it. Restricted to those names so a target
            -- slot cannot return under the instance name CR 700.2d renamed it from.
            bodyDefined = foldMap Slots.boundSlots body
            bindingsOf gs = maybe Map.empty Object.bindings (Game.lookupObject resolving gs)
            -- What an EARLIER loop of this resolution bound for this member
            -- (Binding.perMember), back in scope while this loop considers it: "that
            -- player" a sentence later. Liege of the Hollows' tokens read what each
            -- player's own iteration paid. Never a name this body defines.
            earlier = Map.filter (Maybe.isJust . Binding.Type.perMember) (Map.withoutKeys (bindingsOf gsRun) bodyDefined)
            inherited member = Map.mapMaybe (\binding -> fmap (\n -> binding {Binding.Type.amount = Just n}) (Map.lookup member =<< Binding.Type.perMember binding)) earlier
        -- CR 101.4b: the body's picks are recorded for its later prompts
        -- (Damage.choosePermanents). An outer loop's record is the one a nested
        -- loop adds to, and only the loop that opened a record closes it.
        opened <- State.gets (Maybe.isNothing . Scratch.loopPicks . GameState.scratch)
        Monad.when opened (State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.loopPicks = Just Seq.empty}}))
        let -- The member is bound HERE, in the map handed down, never onto the
            -- resolving object, which scopes it to this iteration. OUTERMOST, so the
            -- loop's own name wins; `m` beats `defined`, since `m` is the CR 608.2b
            -- re-validated map and shadowing it would skip a re-validation. A
            -- delayed ability armed in the body captures it from that map
            -- (Effect.ArmDelayedTrigger's arm).
            withMember member defined m = Map.insert slot (Set.singleton member) (Map.union m defined)
            scoped = Set.insert Binding.chosenForOthers (Set.union bodyDefined (Map.keysSet earlier))
            -- CR 608.2e: one action's choices are all made before it is processed,
            -- so a member's choice can be told what the loop has bound so far for
            -- its other members (Binding.chosenForOthers): the objects, and the
            -- players a ChoosePlayer bound (Dack Fayden, Helping Hand).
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
            -- Whatever the scoped names held BEFORE the loop, to be put back at each
            -- step's start and once at the end.
            beforeLoop = Map.restrictKeys (bindingsOf gsRun) scoped
            -- The other half of the scoping, not tidiness: an iteration whose
            -- MoveToZone found an empty library binds nothing, and without this its
            -- DealDamage would read the card the PREVIOUS iteration exiled. Restoring
            -- rather than deleting leaves the rest of the resolution its environment
            -- for every name the loop's own accumulation (bindAcross below) does not
            -- take back over. `mine` is what this member's own steps have bound so
            -- far, which is all that survives from one member's step to its next.
            rescope mine gs =
              gs
                { GameState.objects =
                    Map.adjust
                      (\o -> o {Object.bindings = Map.unions [mine, beforeLoop, Map.withoutKeys (Object.bindings o) scoped]})
                      resolving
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
            -- CR 608.2c: an instruction AFTER the loop names everything the body
            -- produced, across every member -- Mirror Match's "exile those tokens",
            -- ONE delayed ability over the whole batch rather than one per member.
            -- Applied over rescope's restore, so the accumulation wins for the names
            -- it holds and the pre-loop environment is what the rest keep.
            bindAcross acc gs =
              gs
                { GameState.objects =
                    Map.adjust
                      (\o -> o {Object.bindings = Map.union acc (Object.bindings o)})
                      resolving
                      (GameState.objects gs)
                }
            -- CR 608.2c: one instruction for one member, through the SAME step a
            -- clause's own instructions run through. CR 603.12's "happened" is a
            -- question about THIS member's instruction before, so the fold's
            -- `previous` is kept per member. Nihiloor's "for each opponent, tap up to
            -- one untapped creature you control. When you do, ..." is the shape: the
            -- reflexive is that opponent's own tap, not the previous opponent's.
            step member (made, asked) effect = do
              let mine = Map.unions [Map.findWithDefault Map.empty member made, inherited member, forOthers member made]
              State.modify' (rescope mine)
              answer <-
                Common.applyClauseStep
                  resolving
                  source
                  ( \began eff -> Replay.replaying (Maybe.fromMaybe [] (List.lookup member chosenFor)) $ do
                      defined <- State.gets (\gs -> Map.restrictKeys (Binding.targetsOf (bindingsOf gs)) bodyDefined)
                      applyEffectAsOf began runSubgame resolving source controller (withMember member defined legal) (withMember member defined chosen) eff
                  )
                  (Map.lookup member asked)
                  effect
              bound <- State.gets produced
              pure (Map.insert member bound made, Map.insert member answer asked)
            -- CR 805.6: a pass whose order is observable (`observable`) takes the
            -- active team's seats in the order that team likes, each seat's members
            -- together (Event.inActiveTeamOrder): a pass making choices, and an
            -- individually processed loop, whose APNAP order (CR 608.2f) rule 805.6
            -- modifies alike. APNAP order only: LoopOrder's other two set their own,
            -- ByController's half a fence: Zevlor's loop makes no choice pass.
            -- The nonactive teams keep seat order:
            -- docs/decisions/whether-a-nonactive-team-names-its-players-order.md.
            overMembers observable run state
              | observable && loopOrder == LoopOrder.Apnap = do
                  let seatOf = Common.recipientSeat source gsRun
                      ofSeat pid = filter ((== Just pid) . seatOf) members
                  seated <- Event.inActiveTeamOrder (\_ _ -> True) (ListUtils.nubOrd (Maybe.mapMaybe seatOf members)) (\pid state' -> Foldable.foldlM (flip run) state' (ofSeat pid)) state
                  Foldable.foldlM (flip run) seated (filter (Maybe.isNothing . seatOf) members)
              | otherwise = Foldable.foldlM (flip run) state members
            -- CR 608.2f's THIRD sentence: each member considered individually, its
            -- whole body before the next member's, and no event shared between them.
            -- The order is observable, so the active team names it: Hive Mind's
            -- copies, the scenario "CR 805.6 the active team names which teammate
            -- copies first for Hive Mind".
            memberMajor = case startSeat of
              Just (seat, toward) -> inTurnOrder toward members seat wholeBody
              Nothing -> overMembers True wholeBody
            wholeBody member state = do
              admitted <- admits member
              if admitted then Foldable.foldlM (step member) state body else pure state
            -- A walk starting with a named seat re-reads the turn order before each
            -- member, from the seat of the member just done, so a Topsy Turvy one
            -- member put onto the battlefield turns who is next:
            -- docs/decisions/whether-a-round-of-thieves-auction-re-reads-the-turn-order.md.
            -- Ties keep `members`' order, which is forEachOrder's.
            -- `toward` a side is a REGRESSION FENCE here: no card (data/cards/,
            -- 2026-12-25) walks to a side in an individually processed loop.
            inTurnOrder toward pending seat run state = case pending of
              [] -> pure state
              _ : _ -> do
                gs <- State.get
                let order = Game.walkFrom toward seat gs
                    rank member = maybe (Foldable.length order) (\pid -> Maybe.fromMaybe (Foldable.length order) (List.elemIndex pid order)) (Common.recipientSeat source gs member)
                    next = Foldable.minimumBy (\a b -> compare (rank a) (rank b)) pending
                state' <- run next state
                seat' <- State.gets (\gs' -> Maybe.fromMaybe seat (Common.recipientSeat source gs' next))
                inTurnOrder toward (List.delete next pending) seat' run state'
            -- CR 608.2e / 608.2f's second sentence: the body's actions in written
            -- order, each one's choices made for every member and then the action
            -- processed for every member at once, before the next action's choices.
            -- So every event ONE action records shares one Parun.Types.EventGroup,
            -- which is what makes CR 603.6a's "all permanents on the battlefield
            -- (including the newcomers) are checked" reach a token a LATER member
            -- minted, and two actions are two events. Nihiloor's ruling (2021-07-23)
            -- is the order: a creature is chosen for each opponent, then all are
            -- tapped at the same time. Proved by the scenario
            -- luminate-primordial-exiles-every-target-before-anyone-gains: every
            -- exile precedes every life gain.
            --
            -- A member makes all of one action's choices before the next member
            -- makes any (CR 101.4), Liliana, Dreadhorde General's six.
            --
            -- Rule 608.2f's APNAP ordering holds within each pass, but for the order
            -- an active team likes in a choice pass (overMembers).
            --
            -- The same unit is CR 613.7m's: what one action put onto the battlefield
            -- entered simultaneously, so Event.together orders every arrival of the
            -- pass at once, by the seats that control them -- not the loop's own
            -- order, whose chooser is the resolving controller. An individually
            -- processed loop's iterations are separate moments, and each call
            -- settles its own.
            --
            -- CR 616.1 over that unit: the tokens the pass creates, across its
            -- members' separate creations, enter at once as it ends
            -- (Event.enteringAtOnce), so their seats order every lot's as-enters
            -- replacements together, then join combat as their riders say
            -- (Common.intoCombatAfterEntry), and a token that did not enter is
            -- dropped from what the members bound.
            --
            -- CR 608.2c / 614.6: what the pass's replaced entries made follow
            -- them (Land Equilibrium's sacrifice) runs once its bracket closes,
            -- before the next action. The scenario
            -- cr-614-6-chaos-mutation-puts-the-rest-beneath-the-land-it-sacrificed
            -- proves it.
            --
            -- CR 608.2f: and what the pass ends, returns or triggers is
            -- observed then too, no member's before the last one's, and the
            -- board the pass left is filed (CR 603.4). Regression fences: no
            -- test reads either between two actions of one loop, and after the
            -- last the instruction holding the loop does both.
            afterPass = do
              Settle.entryEffects settle (const True)
              Common.observeAction settle (Just resolving)
              State.modify' Trigger.fileBoards
            actionMajor state0 =
              Foldable.foldlM
                ( \state (choices, action) -> do
                    chosen' <- overMembers (not (Foldable.null choices)) (\member state' -> Foldable.foldlM (step member) state' choices) state
                    let pass effect = do
                          before <- State.get
                          ((made', asked'), unentered) <- Event.enteringAtOnce settle Common.intoCombatAfterEntry (Common.onOneBoard settle effect (overMembers False (\member state' -> step member state' effect) chosen'))
                          State.modify' (Common.asOneControlEffect before)
                          -- CR 608.2h: a change the next pass joins (Common.applyClauseStep)
                          -- began for every member as this pass did. A regression
                          -- fence: no card's loop reads an amount in a joined change.
                          pure (fmap (Common.withoutObjects unentered) made', fmap (Common.beganBy before) asked')
                    maybe (pure chosen') (\effect -> Common.dealingTogether deal effect (Event.simultaneously (Event.together (pass effect))) <* afterPass) action
                )
                state0
                (Common.loopActions (Foldable.toList body))
        -- A member a player picked (One, AnyNumber) is their choice for the body's
        -- whole run, so a copy the body aims at it has its target chosen
        -- (Common.copyStatedTargets). data/scenarios/psychic-battle's Beamsplitter
        -- Mage case proves it.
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
        -- CR 608.2c: an instruction after the loop names its object members as a
        -- group, Ezuri's Predation's "those creatures" (Slots.boundSlots already
        -- counts the name as defined). A player member stays the loop's own.
        -- data/scenarios/ezuris-predation-pairs-each-beast-with-a-different-opponents-creature.json
        -- proves it.
        let memberObjects = ListUtils.nubOrd (Maybe.mapMaybe Recipient.objectOf members)
        Monad.unless (Foldable.null memberObjects) (State.modify' (Common.overHolderBindings resolving (Map.insert slot (Binding.toObjects (Seq.fromList memberObjects)))))
        -- Card text's "then those choices are revealed" (Call to the Void):
        -- the secret picks, together, once every member's are made.
        Monad.when opened $ do
          picks <- State.gets (Maybe.fromMaybe Seq.empty . Scratch.loopPicks . GameState.scratch)
          Foldable.for_ (Seq.filter LoopPick.secret picks) $ \pick ->
            Foldable.for_ (LoopPick.picked pick) $ \oid ->
              State.modify' (Event.recordEvent (GameEvent.ChoiceRevealed (SecretChoice.MkSecretChoice (LoopPick.chooser pick) source (AnnouncedChoice.MkCard oid))))
          State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.loopPicks = Nothing}})
      runAll chosenFor runs = Foldable.for_ (zip [0 :: Int ..] runs) $ \(i, (members, body)) -> do
        -- Each loop reads the board it starts from, the first the one before the
        -- offers; a later one's member name holds no group an earlier one left.
        snapshot <-
          if i == 0
            then pure gs0
            else State.modify' (Common.overHolderBindings resolving (Map.delete slot)) *> State.get
        runOver chosenFor (const (pure True)) snapshot body members
  case gate of
    Nothing -> runAll [] [(ordered, ForEach.body loop)]
    -- CR 608.2f's third sentence: each member's offer, then its body, before the
    -- next member's -- Sword-Point Diplomacy's ruling of 2017-09-29, "each
    -- opponent in turn order chooses whether to pay life for one card before
    -- proceeding to the next card". The scenario
    -- sword-point-diplomacy-asks-every-opponent-about-one-card-before-the-next
    -- proves it.
    --
    -- Unprinted: such a loop with bodies for other outcomes, which run for
    -- nobody; Parun.CardSpec's "CR 101.4 no per-member offer leaves its shape to
    -- the engine" keeps it out of card data.
    Just g | individually -> do
      let admitted member = Foldable.any (not . Set.null . Common.branchSelects (PayGate.branch g) . fst . snd) <$> loopOffers runSubgame resolving source controller slot legal Nothing [member] g
      runOver [] admitted gs0 (ForEach.body loop) ordered
    Just g -> do
      let perform answered =
            let selectedBy branch = fmap fst (filter (not . Set.null . Common.branchSelects branch . fst . snd) answered)
             in runAll (fmap (fmap snd) answered) ((selectedBy (PayGate.branch g), ForEach.body loop) : fmap (Bifunctor.first selectedBy) (Map.toList outcomes))
      Monad.void (loopOffers runSubgame resolving source controller slot legal (Just (Common.consequenceOf True (Map.null outcomes) announce g (Foldable.toList (ForEach.body loop)) perform)) ordered g)

-- CR 608.2f over numbers: the bound read once off the pre-loop board, and each
-- number bound (bindAmountSlot) for its iteration's body to
-- read. One action, so ForEach's bracket: one event group, and one CR 613.7m
-- batch for everything the loop puts onto the battlefield. Parun.RestampSpec's
-- Ornate Imitations board proves the batch. An `individually` processed loop's
-- numbers are actions of their own (CR 608.2c), so it opens no bracket, and each
-- number's body keeps its own events.
--
-- What the body binds is rescoped per number and joined across them as the
-- loop ends, ForEach's CR 608.2c reading: Elrond of the White Council's "each
-- creature chosen this way" names every vote's pick, and the scenario
-- cr-701-38d-elrond-s-two-fellowship-votes-by-one-voter-are-two-picks proves
-- it.
forEachNumber :: Settle.Settle -> (Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()) -> (Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Consequence.Consequence [(Natural.Type.Natural, (Set.Set PlayerId.PlayerId, [Response.Response]))] -> [Natural.Type.Natural] -> PayGate.PayGate -> Game.Type.Game ()) -> (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game ()) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ForEachNumber.ForEachNumber (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
forEachNumber settle applyLoopBody numberOffers announce runSubgame resolving source controller legal chosen (ForEachNumber.MkForEachNumber upTo slot body gate individually) = do
  gs0 <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs0
      context = Slots.effectContext gs0 resolving controller source legal (Slots.slotBindings resolving gs0)
      count = maybe 0 Integer.toNaturalSaturating (Common.evaluateForRecipient viewOf context gs0 resolving source controller upTo)
  -- CR 118.12a per number, ForEach's: every offer is made before the first
  -- body runs, inside the payments' event where Common.joinsPayments says, and a
  -- number whose gate's branch selects nobody runs none. The players it selects
  -- are the body's "they" (Binding.gatePlayers), scoped to the number as
  -- ForEach's member is: Rottenmouth Viper's "each opponent loses 4 life unless
  -- that player ...", once per blight counter.
  let perform numbers = do
        gs1 <- State.get
        let bodyDefined = foldMap Slots.boundSlots body
            rescope = Common.rescopeRun resolving bodyDefined gs1
            -- What this number's run bound, against what the loop started from.
            produced = Common.producedAcross resolving bodyDefined gs1
            -- One board too, where the body is the one action (Common.onOneBoard).
            -- Unprinted: a loop over numbers dealing damage, which would need
            -- Common.dealingTogether; Parun.CardSpec's "CR 608.2f no loop tallies
            -- what its members do together" keeps it out of card data.
            onOneBoard = case Common.loopActions (Foldable.toList body) of
              [(_, Just action)] -> Common.onOneBoard settle action
              _ -> id
            bracket = if individually then id else Event.simultaneously . Event.together . onOneBoard
        runs <- bracket . Traversable.for numbers $ \(n, (they, given)) -> do
          State.modify' (Common.bindAmountSlot resolving slot n . rescope)
          Replay.replaying given $ applyLoopBody runSubgame resolving source controller (Map.union they legal) (Map.union they chosen) bodyDefined body
          State.gets produced
        State.modify' (Common.overHolderBindings resolving (Map.union (Map.unionsWith Common.joinAcross runs)) . rescope)
      theyOf :: [(Natural.Type.Natural, (Set.Set PlayerId.PlayerId, [Response.Response]))] -> [(Natural.Type.Natural, (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient), [Response.Response]))]
      theyOf = fmap (fmap (Bifunctor.first (Map.singleton Binding.gatePlayers . Set.map Recipient.ToPlayer)))
  case gate of
    Nothing -> perform (fmap (flip (,) (Map.empty, [])) [1 .. count])
    Just g -> numberOffers runSubgame resolving source controller legal (Common.consequenceOf True True announce g (Foldable.toList body) (perform . theyOf)) [1 .. count] g

-- CR 608.2d: the body in written order, then the chooser's "may repeat",
-- asked after each run and never in advance. No event bracket: each run is its
-- own process, so each run's damage is its own event. What the body binds is
-- rescoped per run, ForEach's reason: a run whose discard found an empty hand
-- must not read the card the previous run discarded.
--
-- The chooser is the ONE player the payload names, which is Trade Secrets'
-- target opponent rather than the resolving controller, read through
-- askedChooser so CR 800.4g hands a departed chooser's ask to another player.
-- A reference naming anything but one player asks nobody and ends the loop.
--
-- Parun.ZoneChangeSpec's Kindle the Carnage group proves both the second run and
-- the rescope, and its Trade Secrets group the chooser. The CR 800.4g
-- reassignment is a fence here: no printing's body makes its chooser leave, and
-- CR 104.3a's concession is asked only at priority (see #144).
--
-- The gate (CR 706.3c's "Roll again" on one row of a results table) is read
-- live after each run, as RepeatIf's condition is; one that fails asks the
-- other chooser, or with none ends the loop unasked. Parun.DiceSpec's Delina,
-- Wild Mage group proves the ending, Game of Chaos's scenarios
-- the other chooser and the instructions run before each further run.
--
-- The counted form (Again.MoreTimes, CR 608.2c's "repeat this process X more
-- times") reads its count once, before the first run, and asks nobody; the
-- scenarios named another-round prove it.
--
-- A pay gate (CR 118.12) is offered where the chooser would be asked, and its
-- branch selecting anybody is going again; the Shrouded Lore scenarios prove
-- it.
--
-- The payload's `across` slots are joined over every run as the loop ends,
-- RepeatIf's CR 608.2c reading: Dance with Calamity's "the cards exiled this
-- way" totals and offers every run's card, which the dance-with-calamity
-- scenarios prove. Every other slot keeps the last run's: Ad Nauseam's.
--
-- A run's `ifDone` (CR 118.12's "If you do") makes its body a cost, run as
-- Resolve.asCostWhenNamed runs a named clause, and follows only if the payment
-- was started, Resolve.recordTaken's test for a mandatory clause. The scenarios
-- cr-118-12-library-of-leng-does-not-reach-kindle-the-carnage-s-discard and
-- forbidden-ritual-drains-nothing-when-you-sacrifice-nothing prove the two.
--
-- Unprinted: a pay gate whose payer is not the chooser, whom the payer would
-- overrule; Parun.EffectLintSpec's "no pay-gated Repeat asks a chooser other
-- than its payer" keeps it out of card data.
repeatArm :: (Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()) -> (PayGate.PayGate -> Game.Type.Game Bool) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Repeat.Repeat (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
repeatArm applyLoopBody gatePaid runSubgame resolving source controller legal chosen (Repeat.MkRepeat again body ifDone gate otherChooser ifAgain payGate across) = do
  gs0 <- State.get
  let rescope = Common.rescopeRun resolving (foldMap Slots.boundSlots (body <> ifDone)) gs0
      apply = applyLoopBody runSubgame resolving source controller legal chosen (foldMap Slots.boundSlots (body <> ifDone <> ifAgain))
      produced = Common.producedAcross resolving across gs0
      -- Read once, before the first run.
      moreRuns = maybe 0 Integer.toNaturalSaturating (Slots.moreTimes again >>= Common.evaluateForRecipient (Slots.effectViewOf resolving source legal gs0) (Slots.effectContext gs0 resolving controller source legal (Slots.slotBindings resolving gs0)) gs0 resolving source controller)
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
            let context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
                open = Foldable.all (Condition.holds (Slots.effectViewOf resolving source legal gs) context gs source) gate
            asked <- maybe (pure Nothing) (Common.askedChooser resolving source controller legal) (if open then Just chooser else otherChooser)
            case asked of
              Nothing -> pure bound'
              Just who -> do
                gs' <- State.get
                again' <- case payGate of
                  Nothing -> fmap (== OptionalDecision.Exercises) (Game.choose (Prompt.ChooseRepeat (Decide.deciderFor who gs') who resolving runs))
                  Just offer -> gatePaid offer
                if again' then goAgain runs bound' else pure bound'
  runs <- run 1 []
  State.modify' (Common.joinRuns resolving runs)

-- CR 701.57a: for each player the payload names, in APNAP order, N read once,
-- then Parun.Engine.Discover's walk and afterWalk run over that player's
-- library as a loop body over its reserved slot, rescoped so a second discover
-- in one resolution does not read the first one's exiles. CR 701.57b's event
-- follows unconditionally, the library run out or not. The scenario
-- curator-of-suns-creation-discovers-again-for-the-same-value-once-each-turn
-- proves it carries N; the zoyowas-justice scenarios prove the discoverer.
--
-- Between the two, while every exiled card is still in exile, CR 701.57c's
-- discovered card is bound at the payload's slot: the one exiled card passing
-- the walk's own stop, none when the walk ran the library out. The Hit the
-- Mother Lode scenarios prove it.
--
-- Unprinted: two discovers binding one slot in one resolution, where a
-- second walk that ran the library out would leave the first's card bound.
discover :: (Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Discover.Type.Discover -> Game.Type.Game ()
discover applyLoopBody runSubgame resolving source controller legal chosen (Discover.Type.MkDiscover ref quantity mSlot) = do
  gs0 <- State.get
  -- An illegal slot (CR 608.2b) or a reference naming nobody discovers nothing.
  Foldable.for_ (Common.apnapPlayersOf ref legal resolving source controller gs0) $ \discoverer -> do
    gs1 <- State.get
    let viewOf = Slots.effectViewOf resolving source legal gs1
        context = Slots.effectContext gs1 resolving controller source legal (Slots.slotBindings resolving gs1)
        n = maybe 0 Integer.toNaturalSaturating (Common.evaluateForRecipient viewOf context gs1 resolving source discoverer quantity)
        bound = Set.singleton Binding.discoveredCards
        apply = applyLoopBody runSubgame resolving source controller legal chosen bound
        who = PlayerRef.Specific discoverer
    State.modify' (Common.rescopeRun resolving bound gs1)
    apply (Seq.singleton (Discover.walk who (toInteger n)))
    exiled <- Common.fromAmongMembers legal resolving chosen Binding.discoveredCards
    gs <- State.get
    Common.bindObjects resolving mSlot (Slots.matchingFromAmong legal resolving discoverer source gs (Discover.stopsOn (toInteger n)) exiled)
    apply (Discover.afterWalk who (toInteger n))
    State.modify' (Event.recordEvent (GameEvent.CountedAct CountedAct.MkCountedAct {CountedAct.action = PlayerAction.Discover, CountedAct.player = discoverer, CountedAct.value = n, CountedAct.total = Nothing}))

-- CR 608.2c: the process in written order, then its printed "if" asked of the
-- state that run left -- live, so the tally the run's own mill just bound is
-- what it reads. While it holds, the "if"'s instructions and another run. No
-- prompt: no player chooses, which is Effect.Repeat's CR 608.2d difference.
-- Rescoped and unbracketed per run for Effect.Repeat's reasons. A slot only
-- the "if" binds is not rescoped, Repeat.ifAgain's posture, so it carries one
-- run's outcome into the next: Timesifter's tied players, whom the scenarios
-- named timesifter prove.
--
-- The payload's `across` slots are joined over every run as the loop ends,
-- ForEach's CR 608.2c reading, for an instruction after it: Demonlord
-- Belzenlok's "each card put into your hand this way" counts every run's card,
-- which data/scenarios/demonlord-belzenlok-deals-one-damage-for-every-card-it-put-into-your-hand.json
-- proves. Every other slot keeps the last run's: Timesifter's leaders.
--
-- The condition's views carry Filter.View.canEnterBattlefield (Common.asEntrant).
--
-- CR 733.3: a run that begins in the state the previous run began in
-- (Fragmented.digest) closes a fragmented loop, and the first player in APNAP
-- order who picked in that run (Common.pickByChooser) may not pick the same
-- again while the state recurs (Bookkeeping.repeatPicks). A run that changes the
-- state lifts every refusal. Each refusal removes an option, so the runs end.
-- docs/decisions/who-a-fragmented-loop-inside-a-resolution-refuses.md.
--
-- CR 104.4b: runs that ask nobody anything are counted, and a process that
-- reaches the limit is a loop of mandatory actions (Departure.checkAfterRun).
--
-- Parun.PlaneswalkerSpec's GristLoyalty group proves the run count, and the
-- Thieves' Auction scenarios with a stranded card the condition and, for an
-- Aura, the refusal.
repeatIf :: (Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Set.Set SlotName.SlotName -> Seq.Seq (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> RepeatIf.RepeatIf (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
repeatIf applyLoopBody runSubgame resolving source controller legal chosen (RepeatIf.MkRepeatIf process condition ifHolds across) = do
  let bound = foldMap Slots.boundSlots (process <> ifHolds)
  gs0 <- State.get
  let rescope = Common.rescopeRun resolving (foldMap Slots.boundSlots process) gs0
      produced = Common.producedAcross resolving across gs0
  outer <- State.gets (Bookkeeping.repeatPicks . GameState.bookkeeping)
  -- What the loop binds is read off its own bindings, not the announcement's
  -- copy of a slot bound before it, which would shadow every later run's.
  let legal' = Map.withoutKeys legal bound
      apply = applyLoopBody runSubgame resolving source controller legal' chosen bound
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
        -- The ONE object a run's instruction bound sits in its binding's
        -- `targets`, which effectContext reads only through the map it is
        -- handed, so the run's own names join it here, as Effect.ForEach's
        -- `defined` does for its body.
        let seen = Map.union legal' (Map.restrictKeys (Binding.targetsOf (Slots.slotBindings resolving gs)) bound)
            context = Slots.effectContext gs resolving controller source seen (Slots.slotBindings resolving gs)
            viewOf oid = fmap (Common.asEntrant resolving source seen gs oid) (Slots.effectViewOf resolving source seen gs oid)
        if Condition.holds viewOf context gs source condition
          then do
            apply ifHolds
            lap <- State.gets (Bookkeeping.repeatPicks . GameState.bookkeeping)
            over <- Departure.checkAfterRun controller
            if over then pure runs' else run (fmap ((,) here) lap) runs'
          else pure runs'
  runs <- Departure.countingPasses (run Nothing [])
  State.modify' (Common.joinRuns resolving runs)
  State.modify' (\gs -> gs {GameState.bookkeeping = (GameState.bookkeeping gs) {Bookkeeping.repeatPicks = outer}})

draw :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Draw.Draw -> Game.Type.Game ()
draw settle resolving source controller legal (Draw.MkDraw ref quantity mSlot mDrawers mCounted mAmong) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      named = Slots.playerRefPlayers legal resolving source controller gs ref
      -- CR 121.2c: the active player draws first, then each other player in turn
      -- order. Observable rather than cosmetic: each draw records a zone change
      -- the trigger scan reads (CR 603.2). An intersection: apnapOrder supplies the ORDER and `named`
      -- the MEMBERSHIP, which matters for a seat apnapOrder names and `named`
      -- does not -- a departure leaves the roster (CR 800.4k) but takes the
      -- library (CR 800.4a), so drawing would write drewFromEmpty.
      --
      -- PER DRAWER (evaluateForRecipient), every amount off the same pre-effect `gs`,
      -- so a seat drawing first cannot change what a later seat draws.
      instructed =
        Map.fromList
          ( do
              pid <- named
              Just n <- [Common.evaluateForRecipient viewOf context gs resolving source pid quantity]
              Monad.guard (n > 0)
              pure (pid, n)
          )
      drawers = filter (\x -> Map.member x instructed) (Game.apnapOrder gs)
  -- CR 121.2d: the active team's drawers in the order that team likes.
  let tallies = TurnRegisters.drawsThisTurn . GameState.turn
      drewOf pid = Map.findWithDefault Seq.empty pid . tallies
  before <- State.gets tallies
  drawn <- Event.inDrawOrder drawers $ \pid -> do
    -- CR 121.2a: the INSTRUCTION is its own replaceable event, and rule
    -- 616.1g settles it before any of the individual draws below -- so
    -- the count those draws run on is the one this loop leaves standing,
    -- and a row that replaced the instruction outright leaves none.
    --
    -- CR 121.2: the settled count is drawn one at a time, so each draw
    -- re-reads the library top and the CR 104.3c empty-library loss is
    -- preserved; CR 614.11a: what a replacement queued in one draw's
    -- place lands before the next.
    held <- State.gets (Seq.length . drewOf pid)
    short <- State.gets (Bookkeeping.fellShort . GameState.bookkeeping)
    (unmodified, got) <- Event.drawInstructionReturning settle DrawKind.Other Set.empty pid (Integer.toNaturalSaturating (Map.findWithDefault 0 pid instructed))
    -- What this drawer really drew, a replacement's draws (CR 614.11a)
    -- included: the growth of their own tally.
    own <- State.gets (Seq.drop held . drewOf pid)
    -- CR 603.12: fewer cards drawn than the instruction named, against
    -- the count BEFORE any replacement -- The Royal Scions' 2019-10-04
    -- rulings, fewer than four does not trigger and five or more does.
    -- An instruction a replacement made in a draw's place falls short of
    -- its own number, not of this one: the scenario
    -- royal-scions-judges-its-draws-apart-from-a-draw-a-replacement-made.
    State.modify' (\g -> g {GameState.bookkeeping = (GameState.bookkeeping g) {Bookkeeping.fellShort = short}})
    Monad.when (toInteger (Seq.length own) < Map.findWithDefault 0 pid instructed) Common.fallShort
    pure (unmodified, got, Foldable.toList own)
  -- CR 121.6c's "and reveal IT": the cards the draw put into a hand, for a later
  -- clause of this resolution to name (#1899). The ids are the ones the CR 400.7
  -- funnel ANSWERED -- the incarnation in the hand -- so a reader finds the card
  -- where the rule says it is; a draw a replacement diverted (CR 121.6c, even to
  -- another drawer), or one off an empty library, contributes nothing and binds
  -- nothing. Parun.Types.Draw says why CR 701.20a rather than CR 400.7j is what
  -- makes the card findable in a hidden zone.
  --
  -- ACROSS drawers and across CR 121.2's individual draws, the tally's posture
  -- in the Mill arm below: the slot is one name and no reader is per-player.
  -- The one/many split is every other group binder's -- one card takes the
  -- SINGLE binding, which slotOne and every singular reader can see, and
  -- several take the group.
  --
  -- CR 121.2a / 121.6c / 614.11b: an instruction a replacement resized is
  -- modified, so none of its cards is "it" either (Jace, Mirror Mage's
  -- 2020-09-25 ruling: "modified by a replacement effect"). Proved by the
  -- scenario
  -- faadiyah-seer-reveals-and-discards-neither-card-quantum-riddler-makes-its-draw.
  Common.bindObjects resolving mSlot (Foldable.concatMap (\(unmodified, got, _) -> if unmodified then got else []) drawn)
  -- CR 121.2a: "one of them" still reaches a resized instruction's cards:
  -- docs/decisions/whether-one-of-them-reaches-the-cards-of-an-enlarged-draw.md.
  Common.bindObjects resolving mAmong (Foldable.concatMap (\(_, got, _) -> got) drawn)
  -- CR 121.1 / 608.2c: the cards a later clause counts as "drawn this way",
  -- which are not only the ones CR 121.6c lets it name:
  -- docs/decisions/whose-draws-count-as-cards-drawn-this-way.md.
  Common.bindObjects resolving mCounted (Foldable.concatMap (\(_, _, own) -> own) drawn)
  -- CR 121.1 / 608.2c: the players who drew a card this way, read off the
  -- turn's draw tally, which a replacement's draws (CR 614.11a) write and a
  -- replaced draw (CR 614.6) does not: Cut a Deal's rulings, proved by
  -- data/scenarios' cut-a-deal cases.
  after <- State.gets tallies
  let grew pid cards = Seq.length cards > Seq.length (Map.findWithDefault Seq.empty pid before)
  Foldable.for_ mDrawers $ \name -> State.modify' (Common.bindPlayerSlot resolving name (Map.keysSet (Map.filterWithKey grew after)))

mill :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Mill.Mill -> Game.Type.Game ()
mill settle resolving source controller legal (Mill.MkMill ref quantity mTally mSlot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      -- An illegal slot (CR 608.2b) or a reference naming nobody mills nothing.
      -- In APNAP order (CR 616.1): the scenario
      -- cr-616-1-two-players-mills-are-replaced-in-turn-order proves it.
      millers = Replacement.bySeat gs Just (Slots.playerRefPlayers legal resolving source controller gs ref)
      -- The number each miller is INSTRUCTED to mill, before CR 614.1a has had a
      -- say and before CR 701.17b's library is looked at. PER MILLER
      -- (evaluateForRecipient), off the one pre-effect `gs`, so a seat milling
      -- first cannot change what a later seat is told to mill.
      wanted =
        Maybe.mapMaybe
          ( \pid -> case Common.evaluateForRecipient viewOf context gs resolving source pid quantity of
              Just n | n > 0 -> Just (pid, Integer.toNaturalSaturating n)
              _ -> Nothing
          )
          millers
  -- Through Event.millFromReturningTaken, the one mill funnel: it settles the
  -- instruction under CR 616.1g (Bruvac the Grandiloquent doubles it), clamps to
  -- CR 701.17b's library, and moves each card through the CR 400.7 funnel so
  -- every arrival is a fresh incarnation. It answers each LIBRARY id taken,
  -- which the tally below asks its characteristics of, beside the ids its move
  -- ANSWERED, which CR 701.17c's binding holds.
  --
  -- The funnel records ONE Milled per miller, holding that player's whole
  -- batch, since they are milled at once (Contaminated Drink's ruling) -- even
  -- a card a replacement diverted elsewhere, since it was milled wherever it
  -- ended up. One event group across the millers (CR 608.2f), so The Wise
  -- Mothman triggers once (its ruling, proved by data/scenarios/mill-trigger);
  -- what a replaced move queued waits for the bracket (runEntryEffects).
  milledBy <-
    Event.simultaneously
      ( Traversable.for wanted $ \(pid, n) -> do
          taken <- Event.millFromReturningTaken settle pid n
          -- CR 701.17b / 603.12: a library too short for the count named, the Draw
          -- arm's shortfall (Wick's Patrol's 2024-07-26 ruling).
          Monad.when (List.genericLength taken < n) Common.fallShort
          pure taken
      )
      <* Settle.entryEffects settle (const True)
  let milled = Foldable.concat milledBy
      arrivals = Foldable.concatMap (Foldable.toList . snd) milled
  -- CR 701.17c: a later clause naming the milled cards -- Midnight Tilling's
  -- "from among them" -- finds them in the graveyard they moved to, so the
  -- binding holds the ids the funnel ANSWERED rather than the library ids the
  -- tally counts (CR 400.7). A card a replacement diverted to another PUBLIC
  -- zone is bound too, so no reader of the slot is zone-scoped: proven by
  -- oko-shadowmoor-scion-takes-a-milled-card-rest-in-peace-exiled. One diverted
  -- to a hidden zone is bound to answer what it was
  -- (docs/decisions/whether-a-milled-card-hidden-in-a-library-answers.md:
  -- old-rutstein-makes-an-insect-for-a-card-yawgmoths-testament-hid); no reader
  -- taking a card finds it there (Count.lostToHiddenZone).
  --
  -- ACROSS millers, since the slot is one name and no reader is per-player --
  -- the tally's own posture. The one/many split is every other group binder's:
  -- one milled card takes the SINGLE binding, which slotOne and every singular
  -- reader can see, and several take the group.
  Common.bindObjects resolving mSlot arrivals
  -- The tally, read from the pre-move state because CR 400.7 has since minted
  -- new ids. Each milled card is judged by its own CR 613 projection: rule
  -- 613.1 starts from the actual object and names no zone, so a library card is
  -- folded exactly as a permanent is, and a layer-4 type change (CR 613.1d)
  -- decides rule 729.1's "nonland card" there. Every milled id names a card in
  -- a library, so there is no faceless object for the projection to answer
  -- blankly about.
  --
  -- Through effectContext and NOT Filter.contextFor, so the resolution's own
  -- reads answer here as they do at every other position of it (CR 608.2c): the
  -- slots earlier clauses bound, their names and their amounts, and CR 201.4's
  -- chosen name overlaid the way the Effect.Search arm overlays it -- Predict's
  -- "a card with the chosen name was milled this way", which Parun.ResolveSpec
  -- proves. Read off the LIVE state rather than the pre-effect `gs` the views
  -- come from, since the clause that chose the name is one this resolution has
  -- already carried out.
  --
  -- The VIEWS stay on the pre-effect `gs` for the reason above: CR 400.7 has
  -- minted new ids for the cards themselves, and `milled` holds the library
  -- ones. So the mill's OWN slot, bound just above off the arrival ids, names
  -- nothing this fold can match -- Filter.IsBound over it is False here
  -- whatever the map holds. Unwritable rather than unimplemented: the tally
  -- folds over exactly the cards that slot was bound to, so the atom asks
  -- whether a milled card is one of the milled cards, and no card can say
  -- anything with it. CR 400.7j is about a LATER part of the effect finding
  -- them, which the binding answers off the arrival ids. The tally's other
  -- slot reads are unaffected: an EARLIER clause's slot over a library card
  -- matches the pre-move ids these views carry, and Filter.Shares Name Bound
  -- reads names off the arrival ids through CR 608.2h's last-known reader.
  --
  -- The chosen-name half is PROVED (Parun.ResolveSpec's "Predict's mill tally
  -- reads the name its own first clause chose"); the SLOT half is a regression
  -- fence, since no card in the pool names an earlier clause's slot from a
  -- tally, and swapping effectContext back for a bare Filter.contextFor leaves
  -- the whole suite green. It is written because CR 608.2c states it.
  --
  -- A card counts wherever it landed:
  -- aberrant-researcher-transforms-for-an-instant-yawgmoths-testament-hid. One
  -- whose move was cancelled was not milled.
  --
  -- Bound onto the resolving object, so a later effect reads it as
  -- Quantity.InSlot; bound even at zero, since zero is an answer. ONE number
  -- across every miller, as no Quantity has a per-player reader.
  Foldable.for_ mTally $ \tally -> do
    gs2 <- State.get
    let tallyContext = Slots.effectContext gs2 resolving controller source legal (Slots.slotBindings resolving gs2)
        viewOfMilled = Projection.viewsOf gs
        counted (oid, arrived) = not (Seq.null arrived) && Filter.matches tallyContext (viewOfMilled oid) (MillTally.filter tally)
    State.modify' (Common.bindAmountSlot resolving (MillTally.slot tally) (Natural.length (filter counted milled)))

-- CR 701.20a: show the named cards to every player. CR 701.20b keeps them where
-- they are, so the GameEvent.Revealed the funnel appends IS the whole effect.
--
-- The SHOWER is the player CARRYING OUT the instruction (CR 701.20a): for
-- RandomCard that is the seat whose zone it is, not the controller.
-- RevealCause.Ordinary, since rule 702.94a's "this way" is the miracle window's
-- alone. One reveal per named card, which is all GameEvent.Revealed's single
-- ObjectId allows and all rule 701.20a asks for.
reveal :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Reveal.Reveal -> Game.Type.Game ()
reveal resolving source controller legal chosen (Reveal.MkReveal ref mSlot revealer) = do
  gs <- State.get
  -- Name what was shown, if the card asked for a name, in ONE write per
  -- reveal: LookAt's one-versus-many line. A lone card takes the SINGLE
  -- binding, which every reader sees; several take the group binding, which
  -- the ObjectRef readers and Filter.IsBound see and slotOne does not.
  let bindShown = Common.bindObjects resolving mSlot
  -- Asked through askingObjects, so the card revealed and the card a later
  -- clause moves through mSlot cannot come apart: Carth the Lion's "reveal a
  -- planeswalker card from among them and put it into your hand" is ONE choice.
  -- Every card named across every seat is bound as one group, which Fall reads
  -- back with an EachCardFromAmong. Parun.MassEffectSpec's UncoveredClues group
  -- proves the binding.
  named <- Common.askingObjects Common.Present Nothing resolving source controller legal chosen ref
  let -- A named revealer shows every card: Prophecy's "reveal the top card of
      -- target opponent's library" is its controller's reveal (CR 608.2c).
      -- Unnamed, a card in a hand or a library is shown by its owner, the seat
      -- whose zone it is -- Duress's "target opponent reveals their hand",
      -- Fall's random cards, Aven Windreader's "target player reveals the top
      -- card of their library". A card picked "from among them" is shown by
      -- the resolving controller, who carries the instruction out.
      --
      -- The scenarios data/scenarios/aven-windreader-reveals-the-top-card-of-target-players-library.json
      -- and data/scenarios/prophecy-reveals-an-opponents-top-land-gains-one-and-draws-at-the-next-upkeep.json
      -- prove both readings.
      stated = foldMap (Slots.playerRefPlayers legal resolving source controller gs) revealer
      shower oid = case (stated, ref, Game.lookupObject oid gs) of
        (pid : _, _, _) -> pid
        (_, ObjectRef.ChosenCardFromAmong {}, _) -> controller
        (_, _, Just obj) | Foldable.elem (Object.zone obj) [Zone.Hand, Zone.Library] -> Object.owner obj
        _ -> controller
  Foldable.traverse_ (\oid -> Event.revealResolving resolving (shower oid) oid) named
  bindShown named

lookAt :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> LookAt.LookAt -> Game.Type.Game ()
lookAt resolving source controller legal chosen (LookAt.MkLookAt ref slot looker) = do
  -- CR 608.2c: the cards are named as this instruction is reached, and CR 701.20b
  -- (via rule 701.20e) leaves every one where it is -- so the arm is the
  -- binding plus a GameEvent.Looked per card and looker, and an empty library
  -- binds and records nothing. A public GameEvent.Revealed would be a different
  -- rule (CR 701.20a).
  --
  -- The look shows every card it names, so a choice among them is a later
  -- instruction's, Word of Command's "choose a card from it" reading this slot
  -- from its OfferCast. Named through askingObjects as Reveal's are, for Urza's
  -- Bauble's "a card at random" and Deadbridge Chant's "a card at random in
  -- your graveyard", which objectRefObjects answers with nothing.
  named <- Common.askingObjects Common.Present Nothing resolving source controller legal chosen ref
  gs <- State.get
  let lookers = Slots.playerRefPlayers legal resolving source controller gs looker
  Foldable.for_ named $ \oid ->
    Foldable.for_ lookers $ \pid -> Event.look pid oid
  -- CR 406.3: a looker at a card exiled face down may go on looking at it
  -- until it leaves exile (Hostile Negotiations' "look at the cards in each
  -- pile"). Proved by Parun.BoardEffectSpec's HostileNegotiations case.
  let stillLooking o
        | Object.zone o == Zone.Exile && Object.exiledFaceDown o = o {Object.exileLookers = Set.union (Set.fromList (fmap ExileLooker.ThePlayer lookers)) (Object.exileLookers o)}
        | otherwise = o
  State.modify' (\g -> g {GameState.objects = Foldable.foldl' (flip (Map.adjust stillLooking)) (GameState.objects g) named})
  -- Several cards take the group, which Filter.IsBound reads as a card's
  -- printed "among them".
  Common.bindObjects resolving (Just slot) named

-- CR 608.2c: Parun.Types.Guess. `right` is cleared first, so where no guess is
-- made neither "guessed right" nor "guessed wrong" holds. A fence: every later
-- clause of The Toymaker's Trap hangs off its "If you do", so no board in the
-- pool observes the clear.
--
-- Cards are named first and bound -- Master of Predicaments' "choose a card in
-- your hand" is the ref's CR 608.2d question, asked through askingObjects like
-- Reveal's -- then the guesser is asked with the proposition alone, CR 400.2
-- keeping the cards from them. The answer is announced (CR 608.2d), so Liar's
-- Pendulum's controller decides whether to reveal knowing it, and the truth is
-- read off the cards once the answer is in: GuessOver.AnyCard holds when any
-- matches, so Liar's Pendulum's guess over an empty hand is still made. Under
-- GuessOver.TheCard no guess about no card is right, whatever the answer
-- (Gollum, Scheming Guide's ruling on an empty library), so the outcome is wrong
-- and nobody is asked; several cards are no guess (CR 609.3).
--
-- A secret number is revealed once the guess is in, or with nobody to guess,
-- and none left unrevealed is no guess (CR 609.3). The numbers chosen before it
-- are not offered
-- (docs/decisions/a-guess-at-a-secret-number-offers-only-the-numbers-it-could-be.md).
guess :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Guess.Guess -> Game.Type.Game ()
guess resolving source controller legal chosen (Guess.MkGuess subject guesser right) = do
  let clear obj = obj {Object.bindings = Map.delete right (Object.bindings obj)}
      outcome correct = State.modify' (Common.bindAmountSlot resolving right (if correct then 1 else 0))
      guessed = Common.recordInstructedBy legal resolving source controller InstructedAct.Guess guesser
  State.modify' (\gs -> gs {GameState.objects = Map.adjust clear resolving (GameState.objects gs)})
  case subject of
    GuessSubject.Cards (CardGuess.MkCardGuess cards over slot proposition) -> do
      named <- Common.askingObjects Common.Present Nothing resolving source controller legal chosen cards
      Common.bindObjects resolving (Just slot) named
      case (over, named) of
        (GuessOver.TheCard, []) -> do
          State.modify' (guessed Nothing)
          outcome False
        (GuessOver.TheCard, _ : _ : _) -> pure ()
        _ -> do
          asked <- Common.askedChooser resolving source controller legal guesser
          Foldable.for_ asked $ \pid -> do
            State.modify' (guessed (Just pid))
            before <- State.get
            answer <- Game.choose (Prompt.ChooseGuess (Decide.deciderFor pid before) pid source proposition)
            Event.announce pid source [AnnouncedChoice.MkGuess answer]
            gs <- State.get
            let context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
                matching = Foldable.any (\view -> Filter.matches context view proposition) . Slots.effectViewOf resolving source legal gs
                holds = Foldable.any matching named
            outcome ((answer == GuessAnswer.Holds) == holds)
    GuessSubject.SecretNumber (NumberGuess.MkNumberGuess least most slot) -> do
      before <- State.get
      let acquisition = Game.readingAcquisition resolving source before source
          earlier = foldMap (Set.fromList . NonEmpty.init) (Game.choiceWithLastKnown Chosen.Number acquisition source before)
      Foldable.for_ (Event.secretChoiceOf acquisition source before) $ \secret -> do
        asked <- Common.askedChooser resolving source controller legal guesser
        Foldable.for_ asked $ \pid -> do
          number <- Event.askNumber least (Just most) earlier pid source
          Foldable.for_ number $ \n -> do
            State.modify' (guessed (Just pid))
            Event.announce pid source [AnnouncedChoice.MkNumberGuess n]
            State.modify' (Common.bindAmountSlot resolving slot n)
            outcome (SecretChoice.choice secret == AnnouncedChoice.MkNumber n)
        Event.revealSecretChoice acquisition secret

arrange :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Arrange.Arrange -> Game.Type.Game ()
arrange resolving source controller legal chosen (Arrange.MkArrange ref chooser end slot selection shuffler) = do
  -- CR 608.2c / 608.2d: the instruction's player states the order, not the
  -- pile's owner -- Cruel Fate's caster orders an opponent's cards. A
  -- chooser naming nobody leaves the cards where they are (CR 101.3). A random
  -- order asks nobody.
  arrangers <- case selection of
    CardSelection.ByChoice -> fmap Just <$> Common.askedChooser resolving source controller legal chooser
    CardSelection.AtRandom -> pure (Just Nothing)
  -- CR 608.2c: the cards are named as this instruction is reached, which for
  -- Ponder is the slot the look bound one clause earlier; Interplanar Tunnel's
  -- "a plane card from among them" is the CR 608.2d question askingObjects asks.
  named <- Common.askingObjects Common.Present Nothing resolving source controller legal chosen ref
  -- Lim-Dûl's Vault's "then shuffle and put ... on top": the rest of the
  -- library is shuffled around the named cards, which are not reordered and
  -- so stay the objects the slot names (CR 701.20d / 701.20e). Proved by the
  -- Lim-Dûl's Vault scenarios.
  Foldable.for_ shuffler (shuffle (Set.fromList named) resolving source controller legal)
  gs <- State.get
  -- CR 400.3 makes every library its owner's, so the owner is the seat whose
  -- library is rewritten; a side deck's is the seat holding it.
  let piles = ListUtils.nubOrd (Maybe.mapMaybe (\x -> Common.pileOf x gs) named)
      -- CR 404.2: a graveyard's order changes only where an effect says so,
      -- Fossil Find's "reorder your graveyard as you choose".
      --
      -- Unprinted: a stated end over graveyard cards, which the graveyard
      -- rewrite ignores; Parun.EffectLintSpec's "no Arrange of graveyard cards
      -- states an end" keeps it out of card data.
      graveyards = filter (\pid -> Foldable.any (\x -> fmap (\obj -> (Object.zone obj, Object.owner obj)) (Game.lookupObject x gs) == Just (Zone.Graveyard, pid)) named) (Game.apnapOrder gs)
  -- APNAP (CR 101.4) for a reference that could name two seats' cards at once;
  -- each pile is rewritten before the next is asked.
  Foldable.for_ arrangers $ \arranger -> do
    Foldable.traverse_ (Common.arrangeInLibrary arranger named end) (List.sortOn (\(_, holder) -> List.elemIndex holder (Game.apnapOrder gs)) piles)
    Foldable.traverse_ (\owner -> Event.arrangeGraveyard arranger owner (Set.fromList named)) graveyards
  Common.bindObjects resolving slot named

scry :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerQuantity.PlayerQuantity -> Game.Type.Game ()
scry settle resolving source controller legal (PlayerQuantity.MkPlayerQuantity ref quantity) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      -- An illegal slot (CR 608.2b) or a reference naming nobody scries nothing.
      -- CR 701.22c: players scrying at once decide in APNAP order.
      scryers = Common.apnapPlayersOf ref legal resolving source controller gs
  -- CR 701.22c's two phases: every scryer decides, and only then do the cards
  -- move, so no decider is asked over a board an earlier one already changed.
  -- Parun.LibraryOrderSpec's "CR 701.22c Eager Construct" case proves it.
  decided <-
    fmap Maybe.catMaybes . Traversable.for scryers $ \pid ->
      case Common.evaluateForRecipient viewOf context gs resolving source pid quantity of
        -- CR 701.22b: scry 0 is not a scry, so zero raises no prompt and
        -- proposes no event for a CR 614.1a row to replace.
        Just n | n > 0 -> Event.proposeScry settle pid (Integer.toNaturalSaturating n)
        _ -> pure Nothing
  -- CR 701.22c: the cards move at the same time, and CR 701.22d's events are
  -- recorded once the process is complete, for a scry whose move was
  -- impossible too.
  Foldable.traverse_ (\(pid, order) -> State.modify' (Event.completeScry pid order)) decided

surveil :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Surveil.Surveil -> Game.Type.Game ()
surveil settle resolving source controller legal (Surveil.MkSurveil ref quantity mSlot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      -- Scry's arm in every respect, APNAP and both phases included (CR
      -- 101.4, rule 701.25 stating no order of its own).
      surveillers = Common.apnapPlayersOf ref legal resolving source controller gs
  -- The split is a regression fence rather than a proven behaviour: no card
  -- in data/cards/ names two surveillers, and MTGJSON's 2026-08-23 dump has no
  -- printing whose text puts "each player", "each opponent" or "target
  -- players" before "surveil".
  decided <-
    fmap Maybe.catMaybes . Traversable.for surveillers $ \pid ->
      case Common.evaluateForRecipient viewOf context gs resolving source pid quantity of
        -- CR 701.25c: surveil 0 is not a surveil at all, so nothing widens
        -- it. CR 701.25b's extra cards join the ones looked at, each grant's
        -- "may" asked on its own, read off the board the surveil begins on,
        -- and not asked once the look already takes in the whole library.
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
  -- CR 608.2c / 400.7j: Chandra, Chill of Compliance's "if you put a
  -- noncreature, nonland card into your graveyard this way" finds the cards
  -- where they arrived, the Mill arm's binding and for its reasons.
  Common.bindObjects resolving mSlot (Foldable.concat arrivals)
  -- CR 701.25d, scry's placement and for its rule.
  Foldable.traverse_ (\(pid, _) -> State.modify' (Event.recordAct PlayerAction.Surveil pid)) decided

fateseal :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerQuantity.PlayerQuantity -> Game.Type.Game ()
fateseal resolving source controller legal (PlayerQuantity.MkPlayerQuantity ref quantity) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      -- The players who FATESEAL, not the ones fatesealed (CR 701.29a); whose
      -- library is looked at is fatesealOne's separate choice.
      fatesealers = Common.apnapPlayersOf ref legal resolving source controller gs
  -- One fatesealer at a time, unlike Scry's two phases: MTGJSON's 2026-08-23
  -- dump has no printing whose text puts "each player", "each opponent" or
  -- "target players" before "fateseal", so no card makes two players
  -- fateseal at once.
  Foldable.for_ fatesealers $ \pid ->
    case Common.evaluateForRecipient viewOf context gs resolving source pid quantity of
      -- Zero reaches no library, so there is nothing to look at and nobody to
      -- ask. Rule 701.29 states no zero case of its own, unlike CR 701.22b.
      Just n | n > 0 -> Common.fatesealOne source n pid
      _ -> pure ()

-- CR 701.30b: the resolving controller clashes with an opponent they choose, or
-- the player the card names (Marvo, Deep Operative's "defending player"), and
-- the outcome is bound at the slot for a later clause to read (Pulling Teeth's
-- "if you win" against its "otherwise"), the opponent at its own slot for "that
-- player" (Pollen Lullaby).
clash :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Clash.Clash -> Game.Type.Game ()
clash resolving source controller legal payload = do
  gs <- State.get
  (won, opponents) <- Common.clash resolving source controller (fmap (Slots.playerRefPlayers legal resolving source controller gs) (Clash.with payload))
  State.modify' (Common.bindAmountSlot resolving (Clash.slot payload) won)
  Foldable.for_ (Clash.opponent payload) $ \slot ->
    Monad.unless (Foldable.null opponents) (State.modify' (Common.bindPlayerSlot resolving slot (Set.fromList opponents)))

-- CR 702.85b: each "as you cascade" action the cascading player has, taken
-- over the exiled batch before the cast decision. Each is "you may put a
-- matching card from among them onto the battlefield tapped", so its choice
-- is ChosenCardFromAmong's up-to-one: the empty answer declines, and two
-- matching cards are a real choice. The row's SOURCE is the move's, so its
-- Filter is read in the row's context and the prompt names the row's
-- permanent; `resolving` stays the cascade ability, where the batch is bound.
asYouCascade :: (Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game ()
asYouCascade applyOneEffect runSubgame resolving source controller legal chosen slot = do
  gs <- State.get
  Foldable.for_ (PlayerEffect.cascadeActions controller gs) $ \(rowSource, criterion) ->
    applyOneEffect
      runSubgame
      resolving
      (Maybe.fromMaybe source rowSource)
      controller
      legal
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

explore :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
explore settle resolving source controller legal ref = do
  gs <- State.get
  -- CR 608.2c: the set is swept as this instruction is reached; an illegal slot
  -- (CR 608.2b) or a player recipient answers with nobody -- Recipient.objectOf
  -- drops the latter, which is why the sweep can be the RECIPIENT one and still
  -- reach only permanents.
  --
  -- CR 701.44d's order, through forEachOrder: APNAP across seats, then that
  -- seat's OWN choice within it -- `id`, not the resolving controller CR 608.2f
  -- names one rule up. The seat comes from recipientSeat, which reads
  -- a departed permanent's last known controller, so it agrees with exploreOne
  -- about one that has left (CR 701.44c).
  ordered <- Common.forEachOrder resolving source Nothing id (Common.objectRefRecipients legal resolving controller source gs ref)
  Monad.void (Common.inTurn (fmap (Common.exploreOne settle resolving) (Maybe.mapMaybe Recipient.objectOf ordered)))

connive :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Connive.Type.Connive -> Game.Type.Game ()
connive settle resolving source controller legal (Connive.Type.MkConnive quantity ref) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
  -- Explore's sweep and order, CR 701.50c stating CR 701.44d's rule over again,
  -- its seats read through last known information by CR 701.50b.
  ordered <- Common.forEachOrder resolving source Nothing id (Common.objectRefRecipients legal resolving controller source gs ref)
  -- CR 701.50d's N, read ONCE as this instruction is reached (CR 608.2h):
  -- Raffine, Scheming Seer's "the number of attacking creatures" cannot move
  -- because an earlier conniver in the same instruction drew and discarded.
  -- Amass's arm for the unevaluable case.
  case Quantity.evaluateFor viewOf context gs resolving source quantity of
    Nothing -> pure ()
    Just n -> Monad.void (Common.inTurn (fmap (Common.conniveOne settle (Integer.toNaturalSaturating n)) (Maybe.mapMaybe Recipient.objectOf ordered)))

-- The card names the set, so CR 701.9b's default choice -- the discarding
-- player's -- does not arise and the discarding player is not prompted. Named
-- ONCE as this instruction is reached (CR 608.2c) and then fixed (CR 608.2h),
-- and buried through the same funnel the counted branch below uses, so CR
-- 701.9a's move is RECORDED as a discard -- writing it as a zone change instead
-- would land every card in the right graveyard and leave
-- TriggerCondition.Discards silent.
--
-- CR 701.9b's two exceptions are refs that ASK rather than read, through
-- askingObjects: a random discard (Hymn to Tourach), and a card another player
-- chooses (Duress) from among the hand an earlier Reveal bound.
--
-- The discarding player is PER CARD: rule 701.9a moves a card from its OWNER's
-- hand, and a ref over CR 400.1's per-player zone can name several owners'
-- cards at once. A card whose owner cannot be read is skipped rather than
-- filed under the controller.
discard :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Discard.Discard -> Game.Type.Game ()
discard settle resolving source controller legal chosen discarding = case discarding of
  Discard.These (TheseDiscard.MkTheseDiscard ref mDiscarded) -> do
    named <- Common.askingObjects Common.Present Nothing resolving source controller legal chosen ref
    gs <- State.get
    let owned oid = fmap (\obj -> (Object.owner obj, [oid])) (Game.lookupObject oid gs)
    -- One event group, CR 608.2f, through the other arms' burial, so what
    -- moved is bound the same way.
    Common.buryDiscards (drawnBy ref) settle resolving mDiscarded (Maybe.mapMaybe owned named)
  Discard.Counted (CountedDiscard.MkCountedDiscard _ _ mDiscarded revealed) -> do
    doomed <- pickDiscards resolving source controller legal discarding
    -- CR 701.20a: shown together, once every seat has chosen (CR 101.4a) and
    -- before the move, so a redirect into a library is of a revealed card (CR
    -- 701.9c). Library of Leng's ruling of 2004-10-04 reads the same. Proved by
    -- cr-701-9c-creeping-dread-reveals-a-discard-library-of-leng-puts-on-top.
    Monad.when revealed . Foldable.for_ doomed $ \(victim, oids) ->
      Foldable.traverse_ (Event.revealResolving resolving victim) oids
    Common.buryDiscards CardSelection.ByChoice settle resolving mDiscarded doomed
  Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard _ _ mDiscarded) ->
    pickDiscards resolving source controller legal discarding >>= Common.buryDiscards CardSelection.ByChoice settle resolving mDiscarded

-- CR 701.9b: whether the ref a discard names its cards by draws them at random
-- (Hymn to Tourach). Cards an earlier instruction drew, Rise's revealed ones,
-- are only named by the discard.
drawnBy :: ObjectRef.ObjectRef -> CardSelection.CardSelection
drawnBy ref = case ref of
  ObjectRef.RandomCard _ -> CardSelection.AtRandom
  _ -> CardSelection.ByChoice

-- The choices of a discard whose players choose for themselves, made and not
-- acted on (Common.announces): what is chosen is gone from the hand for that
-- player's next choice, in a state the caller undoes.
announceDiscard :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Discard.Discard -> Game.Type.Game ()
announceDiscard resolving source controller legal discarding =
  pickDiscards resolving source controller legal discarding >>= Foldable.traverse_ (Foldable.traverse_ (State.modify' . Game.deleteObject) . snd)

-- `discard`'s picks, in APNAP order. A card the instruction names itself
-- (Discard.These) is nobody's choice here.
pickDiscards :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Discard.Discard -> Game.Type.Game [(PlayerId.PlayerId, [ObjectId.ObjectId])]
pickDiscards resolving source controller legal discarding = case discarding of
  Discard.These _ -> pure []
  Discard.Counted (CountedDiscard.MkCountedDiscard ref quantity _ _) -> do
    gs <- State.get
    let viewOf = Slots.effectViewOf resolving source legal gs
        context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
    let -- Every player the reference names, in APNAP order (CR 101.4): a slot
        -- that is unfilled, illegal (CR 608.2b) or names an object contributes
        -- nobody.
        victims = Common.apnapPlayersOf ref legal resolving source controller gs
        -- Read against the VICTIM, not the controller, so "cards equal to the
        -- number of creatures they control" is answered per discarding player.
        pickFor victim =
          case Common.evaluateForRecipient viewOf context gs resolving source victim quantity of
            Just n
              | n > 0 -> do
                  -- CR 101.2: a victim this resolution can't cause to discard
                  -- (Tamiyo, Collector of Tales) is not asked to choose.
                  let held = Common.causable CausedAct.Discard victim resolving source controller gs (Game.cardsIn Zone.Hand victim gs)
                      -- `n > 0` above, so the clamp never decides anything here.
                      count = Integer.toNaturalSaturating n
                  if count >= Natural.length held
                    -- CR 609.3: discarding the whole hand is "as much as possible," so
                    -- it is forced -- no choice, so no prompt.
                    then pure (victim, held)
                    else do
                      -- CR 701.9b: the discarding player chooses which cards.
                      let decider = Decide.deciderFor victim gs
                      choices <- Game.choose (Prompt.ChooseDiscard decider victim held count Seq.empty)
                      -- FILTERED AND COMPLETED, PlayerSacrifices' posture. This
                      -- branch is reached only when the hand is LARGER than the
                      -- count, so CR 609.3 does no work and every omitted card is one
                      -- the player could have discarded. Deduplicated too, since the
                      -- answer is a LIST and a card named twice would fill two of the
                      -- n slots; `valid <> filler` permutes `held`, so the take is n.
                      let valid = ListUtils.nubOrd (filter (\c -> Foldable.elem c held) choices)
                          filler = filter (\c -> Foldable.notElem c valid) held
                      pure (victim, List.genericTake count (valid <> filler))
            _ -> pure (victim, [])
    -- CR 101.4: every player chooses in APNAP order, and only THEN do the
    -- actions happen -- PlayerSacrifices' two phases, whose edict is 101.4's own
    -- worked example, so no seat's discard can change what a later seat is
    -- offered. CR 101.4a is why a hand is no exception. The candidate hands are read off the
    -- one `gs` above for the same reason (CR 608.2f).
    --
    -- The SPLIT is a regression fence rather than a proven behaviour: interleaving
    -- the burials with the picks left the suite green, because `held` is read off
    -- the frozen `gs` either way and no printing lets one player's discard reach
    -- another player's hand. The ORDER is proven --
    -- data/scenarios/zone-change/cr-701-9-101-4-noxious-toad-has-each-opponent-discard-in-apnap-order.json
    -- reads the sequence of prompts.
    traverse pickFor victims

  -- CR 107.1c: each player the reference names picks any number of the matching
  -- cards in their own hand, none included (CR 701.9b's chooser), and the picks
  -- are then discarded together -- the Counted arm's two phases and burial, for
  -- its reasons. The candidates are read off one `gs` (CR 608.2f), the filter in
  -- this effect's context, so its "you" is CR 109.5's.
  --
  -- Skipped at no candidate and at a ceiling of zero, where the empty set is the
  -- only answer, and asked at ONE, chosenPermanents' posture: "any number"
  -- leaves two distinguishable answers there. FILTERED, not trusted (#222), and
  -- asked again over the ceiling, through Game.chooseUpTo.
  Discard.AnyNumber (AnyNumberDiscard.MkAnyNumberDiscard ref (AnyNumberMatching.MkAnyNumberMatching filter_ atMost) _) -> do
    gs <- State.get
    let viewOf = Slots.effectViewOf resolving source legal gs
        context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
        victims = Common.apnapPlayersOf ref legal resolving source controller gs
        pickFor victim = do
          let -- CR 101.2: none a victim this resolution can't cause to discard
              -- holds (Tamiyo, Collector of Tales).
              candidates = Common.causable CausedAct.Discard victim resolving source controller gs (Slots.handCardsOf context gs victim filter_)
              -- Read against the VICTIM, the Counted arm's count's reason.
              ceiling_ = fmap (maybe 0 Integer.toNaturalSaturating . Common.evaluateForRecipient viewOf context gs resolving source victim) atMost
          if Foldable.null candidates || ceiling_ == Just 0
            then pure (victim, [])
            else (,) victim <$> Game.chooseUpTo (flip Set.member) ceiling_ candidates (Prompt.ChooseAnyNumber (Decide.deciderFor victim gs) victim source AnyNumberOf.ToDiscard candidates ceiling_ Seq.empty)
    traverse pickFor victims

loseLife :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> LifeLoss.LifeLoss -> Game.Type.Game ()
loseLife settle resolving source controller legal (LifeLoss.MkLifeLoss ref quantity cause mTally) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      -- Whoever the PlayerRef names loses the life. Unordered: there is no CR
      -- 121.2c for life, and CR 704.3 checks state-based actions only as a player
      -- would get priority, so no total is observable in between.
      losers = Slots.playerRefPlayers legal resolving source controller gs ref
  -- PER PAYER (evaluateForRecipient): Shahrazad's "half THEIR life" reads each
  -- payer's own total, and every number is read off the SAME `gs`.
  --
  -- CR 608.2f's bracket, the GainLife arm's and for its reason: one instruction
  -- naming several players is one event, so every seat's loss shares a
  -- Parun.Types.EventGroup.
  --
  -- A FENCE rather than a proved behaviour, and the same goes for the
  -- SetLifeTotal, ExchangeLifeTotals and RedistributeLifeTotals brackets below:
  -- only a life GAIN has a card's CR 603.2c batch condition watching it
  -- (Parun.Types.Batching.OneOrMore), and CR 702.179d's loss batch triggers
  -- once each turn regardless, so dropping this bracket leaves the suite green. It is here because the rule says so.
  --
  -- CR 119.3: the life total is simply adjusted. Not through
  -- Parun.Engine.Damage: CR 119.2 makes damage a CAUSE of life loss, not a
  -- synonym. CR 704.5a's state-based action is the existing one in
  -- Parun.Engine.Sba.
  --
  -- Through Event.loseTogether and so Event.resolveLifeLoss, CR 614.1's funnel
  -- for the class, carrying the opcode's own cause -- CR 119.3's ByEffect for
  -- every printing, CR 729.1a's ByRadiation for the one ability Parun.Engine.Rad
  -- mints: a row scoped to damage does not reach this road, which is Worship's
  -- own ruling ("Worship does not prevent loss of life, so loss of life bypasses
  -- Worship") and what Parun.ReplacementSpec's Worship group proves on a board
  -- where the same player at the same life survives 3 damage and dies to
  -- Stronghold Discipline's 3.
  --
  -- A loop of losses makes them all as it ends (Common.poolFor), but for one
  -- that counts its own, which must know them now.
  let owed = Map.fromListWith (flip (<>)) (Maybe.mapMaybe (\pid -> fmap ((,) pid . Seq.singleton . Integer.toNaturalSaturating) (Monad.mfilter (> 0) (Common.evaluateForRecipient viewOf context gs resolving source pid quantity))) losers)
  pool <- State.gets (Scratch.loopPool . GameState.scratch)
  lost <- case pool of
    Just (LoopPool.Losses pooledCause earlier) -> 0 <$ State.modify' (Common.setPool (Just (LoopPool.Losses pooledCause (Map.unionWith (<>) earlier owed))))
    _ -> Event.simultaneously (Event.loseTogether settle cause owed)
  -- Rule 702.101a's "the total life lost this way", written where a later
  -- effect of this resolution reads it as Quantity.InSlot. The SETTLED total,
  -- summed after CR 614.1's replacements and CR 101.2's "can't" had their say,
  -- so a player whose loss was stopped contributes nothing: the scenario
  -- soulgorger-orgg-under-platinum-emperion-gains-back-only-the-life-actually-lost
  -- proves it.
  Foldable.for_ mTally $ \slot -> State.modify' (Common.bindAmountSlot resolving slot lost)

-- CR 119.3's other half, LoseLife's mirror but for the sign. The `n > 0` guard
-- is CR 119.9: a gain of 0 is no life gain event to trigger on.
--
-- CR 608.2f's bracket: "each player gains 4 life" is ONE action taken on
-- several players and is processed simultaneously, so every seat's gain shares
-- one Parun.Types.EventGroup and a CR 603.2c batch condition watching life gain
-- across players sees one trigger event rather than one per seat. Nothing about
-- the WRITES moves: the amounts already come off the one pre-effect `gs`, and
-- what the bracket changes is the group the log stamps.
gainLife :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerQuantity.PlayerQuantity -> Game.Type.Game ()
gainLife settle resolving source controller legal (PlayerQuantity.MkPlayerQuantity ref quantity) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      named = Slots.playerRefPlayers legal resolving source controller gs ref
      -- A player PlayerRef.Together names twice gains twice as much as ONE
      -- event (Angel of Destiny's ruling), not twice.
      times pid = toInteger (Foldable.length (filter (== pid) named))
      gain pid = fmap (* times pid) (Common.evaluateForRecipient viewOf context gs resolving source pid quantity)
      gains = Map.fromList (Maybe.mapMaybe (\pid -> fmap ((,) pid . Seq.singleton . Integer.toNaturalSaturating) (Monad.mfilter (> 0) (gain pid))) (ListUtils.nubOrd named))
  -- A loop of gains makes them all as it ends (Common.poolFor), LoseLife's road.
  case Scratch.loopPool (GameState.scratch gs) of
    Just (LoopPool.Gains earlier) -> State.modify' (Common.setPool (Just (LoopPool.Gains (Map.unionWith (<>) earlier gains))))
    _ -> Event.holdingDraws settle (Event.simultaneously (Event.gainTogether settle gains))

-- CR 701.12c: both sides reach each other's PREVIOUS total, so both deltas are
-- read off the same game state before either is written. Written as a gain and
-- a loss rather than two assignments, which is what puts a LifeGained and a
-- LifeLost in the log.
--
-- BOTH sides go through changeLifeByDelta, so each is proposed -- the lowered
-- one as a life loss, the raised one as a life gain -- and CR 701.12c's
-- "replacement effects may modify these gains and losses" is reachable;
-- ReplacementSpec's Bloodletter group proves the loss half, the
-- mister-negative-draws-the-loss-tainted-remedy-made-of-its-gain scenario the
-- gain half.
--
-- CR 701.12c's deferral to CR 119.7-8: a player who can't gain life can't be
-- given a higher total this way and a player who can't lose life can't be
-- given a lower one, and CR 119.7-8 both say what happens then -- "the
-- exchange won't happen", the WHOLE exchange, which is CR 701.12a's
-- all-or-nothing again. Asked through Common.lifeExchange, so nothing here cases on
-- an effect. data/scenarios/zone-change/cr-119-7-*.json are the proof.
--
-- CR 810.9e needs nothing: teammates sharing a total (Game.lifeSharers) hold
-- the same one, so both deltas are zero and the exchange moves nothing.
--
-- The tally (Mister Negative) is how far the exchange lowered the controller's
-- total, CR 614.1's replacements included (a gain Tainted Remedy turns into a
-- loss counts), and 0 where the exchange did not happen or did not lower it.
-- Bound even at 0, LoseLife's tally's posture. The four mister-negative-*
-- scenarios are the proof.
exchangeLifeTotals :: Settle.Settle -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> LifeExchange.LifeExchange -> Game.Type.Game ()
exchangeLifeTotals settle resolving controller legal (LifeExchange.MkLifeExchange sides mTally) =
  let tallied lost = Foldable.for_ mTally $ \slot -> State.modify' (Common.bindAmountSlot resolving slot (Integer.toNaturalSaturating lost))
   in do
        gs <- State.get
        case Common.lifeExchange controller legal gs sides of
          Just ((this, thisDelta), (that, thatDelta)) -> do
            -- CR 608.2f's bracket: an exchange is ONE action taken on two players --
            -- CR 701.12a's "the entire exchange", which either happens or does not --
            -- so the gain and the loss it decomposes into share one
            -- Parun.Types.EventGroup rather than reading as two events in sequence.
            lost <- Event.holdingDraws settle . Event.simultaneously $ do
              thisChange <- Common.changeLifeByDelta settle this thisDelta
              thatChange <- Common.changeLifeByDelta settle that thatDelta
              pure
                ( Foldable.sum
                    (fmap (\(_, change) -> negate change) (filter (\(pid, change) -> (pid == controller) && (change < 0)) [(this, thisChange), (that, thatChange)]))
                )
            tallied lost
          -- CR 701.12a: if the entire exchange can't be completed, no part of it
          -- occurs.
          Nothing -> tallied 0

-- CR 701.12g: both values are read off the one pre-exchange `gs` before
-- either is written, so each reaches the other's PREVIOUS value. A life total
-- moves through changeLifeByDelta, the ExchangeLifeTotals arm's road; a power
-- or toughness is set by a layer-7b effect (CR 613.4b) holding the other value
-- as a literal, for the card's stated duration (CR 611.2a).
--
-- CR 701.12a's all-or-nothing: a side naming no single player, or no creature
-- on the battlefield, or a life total CR 119.7-8 forbids reaching, cancels the
-- whole exchange. Parun.ZoneChangeSpec's ExchangeValues group is the proof.
exchangeValues :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ExchangeValues.ExchangeValues -> Game.Type.Game ()
exchangeValues settle resolving source controller legal (ExchangeValues.MkExchangeValues one other duration) = do
  gs <- State.get
  let single xs = case xs of
        [x] -> Just x
        _ -> Nothing
      -- A side's previous value, and what writing a new one does -- Nothing
      -- when CR 119.7-8 forbid it.
      side value = case value of
        ExchangedValue.LifeTotal ref -> do
          pid <- single (Slots.playerRefPlayers legal resolving source controller gs ref)
          life <- Player.life <$> Map.lookup pid (GameState.players gs)
          pure (life, \new -> if Common.barsLifeChange gs pid (new - life) then Nothing else Just (Monad.void (Common.changeLifeByDelta settle pid (new - life))))
        ExchangedValue.Power ref -> creature ref Projection.powerOf (\new -> SetBasePowerToughness.MkSetBasePowerToughness (Just new) Nothing)
        ExchangedValue.Toughness ref -> creature ref Projection.toughnessOf (SetBasePowerToughness.MkSetBasePowerToughness Nothing . Just)
      creature ref characteristic setting = do
        oid <- single (Slots.objectRefObjects legal resolving controller source gs ref)
        Monad.guard (Set.member oid (GameState.battlefield gs))
        Monad.guard (Projection.isCreatureOf oid gs)
        previous <- characteristic oid gs
        pure (previous, Just . setBase oid . setting . Quantity.Type.Literal)
      -- CR 611.2c: the one creature is frozen into the stored effect.
      setBase oid setting = State.modify' $ \g -> case Expiry.arm (Just resolving) legal controller source duration g of
        Nothing -> g
        Just expiry ->
          let (ts, g1) = Game.freshTimestamp g
              eff =
                ContinuousEffect.MkContinuousEffect
                  { ContinuousEffect.source = source,
                    ContinuousEffect.timestamp = ts,
                    ContinuousEffect.expiry = expiry,
                    ContinuousEffect.modification = Modification.SetBasePowerToughness setting,
                    ContinuousEffect.textBoxes = Nothing,
                    ContinuousEffect.affected = Affected.TheseObjects (Set.singleton oid)
                  }
           in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.continuousEffects = eff : StoredEffects.continuousEffects (GameState.stored g1)}}
  -- CR 608.2f's bracket, the ExchangeLifeTotals arm's: one exchange is one
  -- action.
  Foldable.for_ (side one) $ \(oneValue, oneWrite) ->
    Foldable.for_ (side other) $ \(otherValue, otherWrite) ->
      Foldable.for_ ((>>) <$> oneWrite otherValue <*> otherWrite oneValue) (Event.holdingDraws settle . Event.simultaneously)

-- CR 119.5: a DELTA per player against that player's own current total, so one
-- seat may gain while another loses. Through Event.loseLifeTotal and
-- gainLifeTotal rather than a raw write to Player.life, for the sake of the log
-- the rule describes.
--
-- Evaluated ONCE PER RECIPIENT, a card being able to name a number that is each
-- recipient's own (Biorhythm). Every evaluation and delta is read off `gs`, the
-- state before any life moves (CR 608.2h).
--
-- Each delta goes through changeLifeByDelta, which proposes a DOWNWARD one as a
-- life loss and an UPWARD one as a life gain, since rule 119.5 spells a lower
-- total as the player losing "the necessary amount of life" and a higher one as
-- their gaining it. Under a shared team total (Game.lifeSharers) that is CR
-- 810.9c's single player: their gain or loss moves the team's total.
--
-- CR 810.9d: where it names several members of one team, the team chooses one
-- of them, the only one on that team affected; CR 805.2 hands the team's
-- choice to its primary player (Game.heirOnDeparture's road). Asked in APNAP
-- order, before any life moves. The scenario "CR 810.9d Biorhythm sets each
-- team's life by the member the team chooses" proves it.
setLifeTotal :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerQuantity.PlayerQuantity -> Game.Type.Game ()
setLifeTotal settle resolving source controller legal (PlayerQuantity.MkPlayerQuantity ref quantity) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      named = Slots.playerRefPlayers legal resolving source controller gs ref
      sharers pid = filter (\x -> Foldable.elem x named) (Game.lifeSharers pid gs)
      pickFor (done, kept) pid
        | Foldable.any (\x -> Foldable.elem x done) (sharers pid) = pure (done, kept)
        | otherwise = do
            picked <- Game.chooseAmong (\decider asked -> Prompt.ChoosePlayer decider asked source) (Game.primaryOf gs pid) (filter (\x -> Foldable.elem x (sharers pid)) (Game.apnapOrder gs))
            pure (sharers pid <> done, kept <> Maybe.maybeToList picked)
  recipients <- fmap snd (Foldable.foldlM pickFor ([], []) (filter (\x -> Foldable.elem x named) (Game.apnapOrder gs)))
  -- CR 608.2f's bracket, the GainLife arm's: one instruction setting several
  -- players' totals is one event, however the per-seat deltas fall out.
  Event.holdingDraws settle . Event.simultaneously . Foldable.for_ recipients $ \pid ->
    -- A player with no row is nobody to move.
    Foldable.for_ (Map.lookup pid (GameState.players gs)) $ \player ->
      -- An undeterminable total is no instruction, asked per recipient: one
      -- seat's unanswerable count says nothing about the others.
      Foldable.for_ (Common.evaluateForRecipient viewOf context gs resolving source pid quantity) $ \total ->
        Common.changeLifeByDelta settle pid (total - Player.life player)

-- CR 104.3e: the players the reference names lose the game. IMMEDIATELY, as the
-- effect applies, which is the whole distinction from CR 104.3b-d -- those are
-- state-based actions and wait for the next priority, this is not. CR 104.3
-- lists all of them together and CR 104.5 attaches ONE consequence to every
-- one, so the departure afterwards is the road Parun.Engine.Sba's CR 704.5 pass
-- and CR 104.3a's concede already take rather than a second one.
--
-- ONE call over the whole set for CR 104.4a's sake: a seat-at-a-time loop would
-- settle the second-to-last departure as the last player's win instead of the
-- draw the rule states. APNAP (CR 608.2f) orders the departures, the Shuffle
-- arm's reason -- the order is a fact about the rules rather than about
-- PlayerId's Ord -- and apnapOrder is SEATING, so the survivors are filtered in
-- separately (Common.loseGameTogether). A loop's losers join one such call as
-- its pass ends (Common.poolFor). A player an effect says can't lose the game is
-- not named.
loseGame :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerRef.PlayerRef -> Game.Type.Game ()
loseGame resolving source controller legal ref = do
  gs <- State.get
  let named = Set.fromList (filter (\pid -> not (PlayerEffect.precludes GameOutcome.Lose pid gs)) (Slots.playerRefPlayers legal resolving source controller gs ref))
  case Scratch.loopPool (GameState.scratch gs) of
    Just (LoopPool.Losers earlier) -> State.modify' (Common.setPool (Just (LoopPool.Losers (Set.union earlier named))))
    _ -> Common.loseGameTogether named

-- CR 104.2b with CR 801.14: a player the reference names wins the game, which
-- is each of their opponents within their range losing it. Under an unlimited
-- range that is every opponent, and CR 104.2a then settles the win itself
-- (Departure.outcomeAfterLeaving). One departure set over every winner, the
-- LoseGame arm's reason.
--
-- Under an unlimited range a winner an effect says can't win the game wins
-- nothing, and an opponent who can't lose leaves all the same: the win ends
-- the game (CR 104.1), and the departure is only how parun spells it. Under a
-- limited one CR 104.3h makes the effect those opponents LOSING instead, so
-- nobody wins: a can't-lose effect stops it and a can't-win one does not.
-- Only those losses meet a loss replacement; Lich's Mirror's ruling gives it
-- no effect against a win.
winGame :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerRef.PlayerRef -> Game.Type.Game ()
winGame resolving source controller legal ref = do
  gs <- State.get
  let limited winner = Maybe.isJust (RangeOfInfluence.rangeOf (GameSettings.rangeOfInfluence (MatchScope.settings (GameState.match gs))) winner)
      winners = filter (\pid -> Foldable.elem pid (Game.stillPlaying gs) && (limited pid || not (PlayerEffect.precludes GameOutcome.Win pid gs))) (Slots.playerRefPlayers legal resolving source controller gs ref)
      losers =
        Set.fromList
          ( do
              winner <- winners
              pid <- Players.offer winner gs PlayerRelation.Opponent
              Monad.guard (not (limited winner && PlayerEffect.precludes GameOutcome.Lose pid gs))
              pure pid
          )
  Departure.leaveGameTogether (Foldable.all limited winners) Departure.Type.Lost (filter (\x -> Set.member x losers) (Game.apnapOrder gs))

-- CR 104.4c with CR 801.15: the game is a draw for the controller and each
-- player within their range, who leave it; everyone else plays on. Under an
-- unlimited range, or for CR 801.18's planar source, that is the whole
-- table, which the settle then records as CR 104.4c's draw.
drawGame :: ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
drawGame source controller = do
  gs <- State.get
  let drawn = Players.table (Plane.rangePerspective source controller gs) gs
  Departure.leaveGameTogether True Departure.Type.Drew (filter (\x -> Foldable.elem x drawn) (Game.apnapOrder gs))

-- CR 119.7 / 119.8: redistribute life totals, each new total being CR 119.5's
-- gain or loss of the necessary amount. The roster is CR 102.1's players IN the
-- game, not the keys of GameState.players, which keep a departed seat's row,
-- within the controller's range but for CR 801.18's planar source
-- (Plane.rangePerspective). Parun.PlanechaseSpec's "CR 801.18 The Doctor's
-- Tomb's chaos redistributes ..." proves that exemption.
-- Every total is read ONCE, before the prompt and before any life moves (CR
-- 608.2h); a rotation would otherwise leave two seats on one number.
--
-- FILTERED, NOT TRUSTED, all-or-nothing: only a whole permutation is a
-- legal answer, so a bad one falls back to redistributing among nobody.
--
-- Every total goes through changeLifeByDelta, the ExchangeLifeTotals arm's
-- road: rule 119.5's loss or gain, proposed so a replacement reaches it (CR
-- 614.1).
--
-- CR 119.7-8's own restrictions ride beside `isPermutation` below, both rules
-- saying a player "can't receive a new life total" that a "can't" forbids: an
-- assignment naming one is not a legal answer, so the existing all-or-nothing
-- filter is where it belongs. Parun.ZoneChangeSpec's RedistributeLifeTotals
-- group is the proof. So does CR 810.9f's "not more than one member of each
-- team" under a shared team total (Game.lifeSharers): an assignment naming two
-- is refused, which the scenario "CR 810.9f Reverse the Sands may not touch
-- two members of a team" proves.
redistributeLifeTotals :: Settle.Settle -> ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
redistributeLifeTotals settle source controller = do
  gs <- State.get
  let candidates = Players.table (Plane.rangePerspective source controller gs) gs
      lifeOf pid = maybe 0 Player.life (Map.lookup pid (GameState.players gs))
      offered = fmap (\pid -> (pid, lifeOf pid)) candidates
  -- With one candidate or none every assignment is the same, so there is
  -- nothing to ask.
  Monad.when (Foldable.length candidates > 1) $ do
    assignment <- Game.choose (Prompt.ChooseRedistribution (Decide.deciderFor controller gs) controller offered)
    let takers = Map.keysSet assignment
        givers = Set.fromList (Map.elems assignment)
        -- Set equality also settles injectivity: a repeated giver makes
        -- `givers` smaller than `takers`.
        isPermutation = Set.isSubsetOf takers (Set.fromList candidates) && takers == givers
        -- CR 119.7 / 119.8, read off the same pre-redistribution `gs` every
        -- total is: a taker whose new total would rise while they can't gain
        -- life, or fall while they can't lose it, is not a taker this
        -- permutation may name.
        reachable (taker, giver) = not (Common.barsLifeChange gs taker (lifeOf giver - lifeOf taker))
        oneEach =
          Foldable.and
            ( do
                taker <- Set.toList takers
                other <- Set.toList takers
                pure (taker == other || Foldable.notElem other (Game.lifeSharers taker gs))
            )
    -- CR 608.2f's bracket, the ExchangeLifeTotals arm's: one redistribution is
    -- one action taken on every seat it names, so the whole permutation's gains
    -- and losses share one Parun.Types.EventGroup.
    Monad.when (isPermutation && oneEach && Foldable.all reachable (Map.toList assignment)) . Event.holdingDraws settle . Event.simultaneously . Foldable.for_ (Map.toList assignment) $ \(taker, giver) ->
      Common.changeLifeByDelta settle taker (lifeOf giver - lifeOf taker)

-- CR 702.179c: each named player's speed increases by this much. Its two
-- readings -- a player who HAS speed goes up, a player with NONE has their
-- speed BECOME the value -- are spelled separately, since DecreaseSpeed below
-- must not create a speed out of nothing. No cap: nothing in rule 702.179
-- bounds speed from above, a reading only Synthetic Speed Boost observes
-- (docs/synthetic-readings/whether-an-effect-can-raise-speed-past-4.md).
increaseSpeed :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerQuantity.PlayerQuantity -> Game.Type.Game ()
increaseSpeed resolving source controller legal (PlayerQuantity.MkPlayerQuantity ref quantity) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      revving = Slots.playerRefPlayers legal resolving source controller gs ref
  Foldable.for_ revving $ \pid ->
    case Common.evaluateForRecipient viewOf context gs resolving source pid quantity of
      Just n
        | n > 0 ->
            let by :: Natural.Type.Natural
                by = Integer.toNaturalSaturating n
                faster p = p {Player.speed = Just (maybe by (+ by) (Player.speed p))}
             in State.modify' (\g -> g {GameState.players = Map.adjust faster pid (GameState.players g)})
      _ -> pure ()

-- CR 702.179: speed drops by this much, never below the floor the CARD prints
-- (rule 702.179 states none). Not the mirror arm's negation: a player with NO
-- SPEED (CR 702.179b) stays that way, so the Maybe is traversed rather than
-- defaulted.
--
-- The REFERENCE reads the LEGAL slots, as every sibling arm does. CR 608.2b's
-- filter is judged once against the state resolution BEGAN in (Resolve's
-- legalSlot closes over that snapshot), so a permanent an earlier clause of
-- this same resolution moved is still in `legal` and CR 608.2h's last known
-- information answers for it -- Parun.ResolveSpec's "bob, who controlled the
-- bounced creature, went 20 -> 19" (Vapor Snag) is what proves it. This arm's
-- own board, Parun.SpeedSpec's "bob's 4 became 3", cannot tell the two maps
-- apart: Spikeshell Harrier targets once, so a target already illegal when the
-- trigger began resolving fizzles it (CR 608.2b) instead.
decreaseSpeed :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SpeedDecrease.SpeedDecrease -> Game.Type.Game ()
decreaseSpeed resolving source controller legal d = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      slowing = Slots.playerRefPlayers legal resolving source controller gs (SpeedDecrease.player d)
      atLeast = toInteger (SpeedDecrease.floor d)
  Foldable.for_ slowing $ \pid ->
    case Common.evaluateForRecipient viewOf context gs resolving source pid (SpeedDecrease.quantity d) of
      Just n
        | n > 0 ->
            let slower p = p {Player.speed = fmap (\was -> Integer.toNaturalSaturating (max atLeast (toInteger was - n))) (Player.speed p)}
             in State.modify' (\g -> g {GameState.players = Map.adjust slower pid (GameState.players g)})
      _ -> pure ()

-- CR 701.21a: the players the slot names each sacrifice `quantity` permanents
-- matching the filter, and EACH OF THEM chooses which -- the whole difference
-- between this and Sacrifice above. CR 609.3: only a genuine surplus prompts.
--
-- CR 101.4's example is this instruction verbatim -- "Each player sacrifices a
-- creature. First, the active player chooses a creature they control. Then each
-- of the nonactive players, in turn order, chooses ... Then all creatures
-- chosen this way are sacrificed simultaneously" -- so every pick is taken
-- first, in APNAP order, and only then does anything leave the battlefield.
-- The candidate lists are read off ONE `gs` for the same reason, the action's
-- where this is one member's part of a loop's (Common.actionBoard), less what
-- the loop has already sacrificed.
playerSacrifices :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerSacrifices.PlayerSacrifices -> Game.Type.Game ()
playerSacrifices settle resolving source controller legal edict = do
  doomed <- pickSacrifices resolving source controller legal edict
  picked <- State.get
  -- CR 101.4's "then the actions happen simultaneously", which its own Example
  -- writes out for this very instruction, so the picks from every seat go to the
  -- funnel as ONE batch against one board. Parun.EventSpec's Rishadan Cutpurse
  -- case is the proof, on three seats: a Rest in Peace sacrificed by one
  -- opponent still exiles what the other's pick would otherwise bury.
  moved <- Event.sacrificeAllReturning settle (Foldable.concatMap (\(victim, oids) -> fmap (\oid -> (victim, oid)) oids) doomed)
  -- The PERMANENTS the funnel sacrificed, under their battlefield ids, for a
  -- later clause to read through CR 608.2h's last known information --
  -- Consume's "its power". Destroy's `permanents` shape and for its reason;
  -- nothing is bound when nothing was sacrificed.
  Foldable.for_ (PlayerSacrifices.permanents edict) $ \slot -> do
    after <- State.get
    let sacrificed = Common.sacrificedBetween picked after
    Monad.unless (Foldable.null sacrificed) (State.modify' (Common.bindObjectsSlot resolving slot (Seq.fromList sacrificed)))
  -- The CARDS those permanents became in a graveyard, Destroy's `buried`: a land
  -- only on the battlefield is no land card there (Eumidian Wastewaker's
  -- ruling).
  Foldable.for_ (PlayerSacrifices.buried edict) $ \slot -> Common.bindBuried resolving slot moved

-- The choices of an edict, made and not acted on: announceDiscard's posture.
announceSacrifices :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerSacrifices.PlayerSacrifices -> Game.Type.Game ()
announceSacrifices resolving source controller legal edict =
  pickSacrifices resolving source controller legal edict >>= Foldable.traverse_ (Foldable.traverse_ (State.modify' . Game.deleteObject) . snd)

-- `playerSacrifices`' picks, in APNAP order. Each joins the enclosing loop's
-- record (Common.recordLoopPick), whose earlier ones the chooser is told of (CR
-- 101.4b).
pickSacrifices :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerSacrifices.PlayerSacrifices -> Game.Type.Game [(PlayerId.PlayerId, [ObjectId.ObjectId])]
pickSacrifices resolving source controller legal (PlayerSacrifices.MkPlayerSacrifices players who filter_ also quantity _ _ selection) = do
  gs <- Common.actionBoard resolving source
  live <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      -- Every player the reference names and the `who` filter admits, read
      -- once as the effect begins (CR 608.2h), in APNAP order.
      victims = Common.playersWho viewOf context gs who (Common.apnapPlayersOf players legal resolving source controller gs)
      -- `made` is every earlier victim's pick, which CR 101.4b lets a later
      -- victim know.
      pickFor made victim = fmap (made |>) $
        -- Read against the VICTIM: "half the permanents they control" is a
        -- number of the sacrificing player's own.
        case Common.evaluateForRecipient viewOf context gs resolving source victim quantity of
          Just n
            | n > 0 -> do
                -- Candidates are what the VICTIM controls, ascending, so both the
                -- elision and a short transcript are deterministic. Through
                -- Replacement.sacrificeCandidates, which is what puts CR 101.2's
                -- "can't be sacrificed" on this path: a prohibited permanent is
                -- never the pick that satisfies the edict. Framed by `source`,
                -- so Lord of the Pit's "a creature other than this creature"
                -- never offers the Lord itself. Over the resolution's slots, a
                -- cast cost's sacrificed permanent among them: the scenario
                -- "CR 701.21a / 205.2a Fatal Grudge offers each opponent only
                -- permanents sharing a card type ..." in data/scenarios/resolve
                -- proves it.
                --
                -- None this resolution can't cause the victim to sacrifice
                -- (Tamiyo, Collector of Tales; The Master, Multiplied), so
                -- where none is left nothing is asked and the instruction
                -- falls short below.
                let slots = Binding.recipientsBySlot legal (Slots.slotBindings resolving gs)
                    candidatesOf kind = Common.stillPresent live . Common.causable CausedAct.Sacrifice victim resolving source controller gs $ Replacement.sacrificeCandidates (Filter.perspective context) slots victim (Just source) kind gs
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
                    -- CR 609.3: a permanent of two kinds goes for one, and never
                    -- where that would shorten the whole (Claim.sparing): To the
                    -- Slaughter's and Catch // Release's rulings. The scenario
                    -- to-the-slaughter-takes-an-animated-planeswalker-and-a-creature-together
                    -- proves it.
                    spared taken later pool = Claim.sparing (fmap (Set.fromList . untaken taken . candidatesOf) later) (untaken taken pool)
                    untaken taken = filter (\oid -> Foldable.notElem oid taken)
                    pickKind taken kind count later = do
                      let candidates = spared taken later (candidatesOf kind)
                      case selection of
                        -- CR 701.21a with nobody choosing, drawn off the game's
                        -- random source and never asked. From every permanent the
                        -- victim controls that matches, CR 101.2's "can't" included:
                        -- Tyrant of Discord's ruling has a player who can't sacrifice
                        -- still choose at random, so a drawn permanent that can't be
                        -- sacrificed is chosen and stays (CR 101.3). The scenario
                        -- tyrant-of-discord-draws-a-permanent-that-cant-be-sacrificed-and-stops
                        -- proves it. Narrowed to the candidates for CR 603.12's
                        -- shortfall below; the funnel refuses such a pick anyway.
                        -- What a loop already took is not drawn again, a fence: no
                        -- card in data/cards/ draws inside one.
                        CardSelection.AtRandom -> do
                          drawn <- Game.drawDistinct Prompt.RandomObject count (untaken taken (Common.stillPresent live (Replacement.sacrificePool (Filter.perspective context) slots victim (Just source) kind gs)))
                          pure (filter (\oid -> Foldable.elem oid candidates) drawn)
                        CardSelection.ByChoice -> do
                          picked <-
                            if Natural.length candidates <= count
                              then pure (Set.fromList candidates)
                              else Game.choose (Prompt.ChooseSacrifices decider victim source candidates count (Common.earlierPicks victim live <> fmap (Bifunctor.second Set.fromList) made))
                          -- FILTERED AND COMPLETED, not merely filtered: an edict is
                          -- not "may", so an answer naming too few would cheat it, and
                          -- CR 609.3 caps it at "as much as possible". Valid picks are
                          -- honoured first, the rest made up from the remaining
                          -- candidates in the order offered.
                          let wanted = min count (Natural.length candidates)
                              valid = filter (\oid -> Set.member oid picked) candidates
                              filler = filter (\oid -> Foldable.notElem oid valid) candidates
                          pure (List.genericTake wanted (valid <> filler))
                chosen <- pickKinds [] owed
                -- CR 603.12: too few to sacrifice is an instruction not done,
                -- the Draw arm's shortfall (Common.instructionDone).
                Monad.when (Natural.length chosen < Foldable.sum (fmap snd owed)) Common.fallShort
                pure (victim, chosen)
          _ -> pure (victim, [])
  doomed <- fmap Foldable.toList (Foldable.foldlM pickFor Seq.empty victims)
  Foldable.for_ doomed $ \(victim, oids) ->
    Monad.unless (Foldable.null oids) (State.modify' (Common.recordLoopPick (LoopPick.MkLoopPick victim (Set.fromList oids) False)))
  pure doomed

-- CR 701.38a: each player, starting with the seat the payload specifies and
-- proceeding in turn order, votes for one of the listed choices. What the
-- tally then binds is rule 701.38b's business and splits below -- the objects
-- tied for most votes at one slot (Council's Judgment's exile), or one tally
-- per word for the clause each word is connected to (Plea for Power).
--
-- An object vote's listed choices are swept ONCE, as the vote begins, so every
-- voter chooses from the same list -- rule 701.38a votes "for one choice from a
-- list", singular -- less what lies outside their own range (CR 801.5a). Both
-- sweeps read the projection, so a permanent that is a copy of something is
-- judged by the characteristics it copied.
--
-- Nothing on the board changes while the seats vote, so the decider, the
-- candidate list and rule 701.38d's ballot counts are all read off this one
-- `gs`.
vote :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Vote.Vote -> Game.Type.Game ()
vote resolving source controller legal (Vote.MkVote starter choices secret upToOne) = do
  gs <- State.get
  let -- Rule 701.38a's "specified player". A reference naming several names the
      -- first in PlayerId order, and one naming nobody falls back to CR 109.5's
      -- "you" -- which is the starter every printing in the pool states anyway.
      begin = case Slots.playerRefPlayers legal resolving source controller gs starter of
        pid : _ -> pid
        [] -> controller
      -- turnOrderFrom answers the SEATING roster (CR 800.5), so stillPlaying
      -- is what keeps a departed seat from being asked to vote. Within the
      -- controller's range (CR 801.10), every seat for a planar source (CR
      -- 801.18): Parun.PlanechaseSpec's "Prime Minister's Cabinet Room's vote
      -- is cast by a player outside" proves it.
      voters = filter (\pid -> Foldable.elem pid (Players.table (Plane.rangePerspective source controller gs) gs)) (Game.turnOrderFrom begin gs)
      -- CR 701.38d: a seat given extra votes casts them ALL here, before the
      -- next seat votes -- "at the same time the player would otherwise have
      -- voted" (Brago's Representative). Each is its own prompt: that card's
      -- reminder text has the votes go to different choices or the same one, so
      -- nothing lets the engine answer the second from the first.
      --
      -- The votes a grant only OFFERS (Ballot Broker's "you may vote an
      -- additional time") come after the seat's own, each grant's "may" asked on
      -- its own and its ballots cast at once, still before the next seat votes.
      -- A seat with nothing to vote for is asked no "may": either answer casts
      -- no ballot (CR 101.3).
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
      -- Game.chooseAmong's none / one / ask / check, rule 701.38a stating no
      -- way to abstain. Card text that does ("up to one", Vote.upToOne) makes
      -- no ballot an answer, so one candidate is asked too, and an answer
      -- outside the offer casts none, Game.mayChooseAmong's posture.
      ballotAmong chooser voter offered = case NonEmpty.nonEmpty offered of
        Nothing -> pure Nothing
        Just (sole :| []) | not upToOne -> pure (Just sole)
        Just listed -> do
          answer <- Game.choose (Prompt.ChooseVote (Decide.deciderFor chooser gs) voter resolving listed upToOne)
          pure $ case answer of
            Just picked | Foldable.elem picked listed -> Just picked
            _ | upToOne -> Nothing
            _ -> Just (NonEmpty.head listed)
      -- CR 801.5a / 801.5b: whether a player of this range may choose this, a
      -- word being no object or player.
      choosable reach choice = case choice of
        BallotChoice.ForObject oid -> Foldable.all (\you -> Projection.objectInRangeGiven grants you oid gs) reach
        BallotChoice.ForPlayer pid -> Foldable.elem pid (Players.table reach gs)
        BallotChoice.ForWord _ -> True
      grants = Projection.controlGrants gs
      -- Each ballot is logged as it is cast, an object snapshotted as it is
      -- voted for, and the vote is logged as finished once the last is in,
      -- which reveals a secret one's. Answered beside its voter.
      --
      -- A seat with nothing to vote for did not vote (CR 101.3), and a vote
      -- nobody cast never finished; one answering "up to one" with nothing did
      -- (docs/decisions/whether-players-finish-voting-when-every-voter-abstains.md),
      -- beside ballots too: the scenario
      -- cr-801-7-model-of-unity-misses-a-vote-with-an-abstainer-out-of-range
      -- proves it.
      --
      -- `listedFor` is each voter's share of the listed choices.
      --
      -- An effect may have another player choose how a seat votes (Illusion of
      -- Choice; Combat.handedChooser), each handing row's chooser settled once
      -- for the whole vote. The seat still votes, so its extra votes, its "may"
      -- and its ballots stay its own (Illusion of Choice's ruling of
      -- 2016-08-23). The chooser is asked too, so what they choose lies in their
      -- range as well as the voter's:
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
            offers voter = filter (choosable (Plane.rangePerspective source (chooserOf voter) gs)) (listedFor voter)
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
            Nothing -> Slots.battlefieldMatching legal resolving controller source gs (VoteObjects.filter objects)
            Just scope -> Common.graveyardCards (Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)) legal source controller gs (ZoneScope.Scoped scope) (VoteObjects.filter objects)
          -- CR 801.5a: each voter's share of the list is what lies in their
          -- own range as well, a voter left with none casting no ballot (CR
          -- 101.3).
          candidatesFor voter = filter (\oid -> Foldable.all (\you -> Projection.objectInRangeGiven grants you oid gs) (Plane.rangePerspective source voter gs)) candidates
      case candidates of
        -- CR 101.3: an empty list of choices, so nobody votes and nothing is
        -- bound, unless the text lets a seat vote for nothing.
        [] | not upToOne -> pure ()
        _ -> do
          ballots <- fmap (fmap snd) . cast $ fmap BallotChoice.ForObject . candidatesFor
          let tallyOf oid = Foldable.length (filter (== Just (BallotChoice.ForObject oid)) ballots)
              best = Foldable.maximum (0 : fmap tallyOf candidates)
              -- Every candidate on the winning tally, and none at all where nobody
              -- voted. Rule 701.38a's vote determines "some aspect of the effect",
              -- and the aspect this arm determines is which objects the slot names.
              winners = if best <= 0 then [] else filter (\oid -> tallyOf oid == best) candidates
              voted = filter (\oid -> tallyOf oid > 0) candidates
              bound = if VoteObjects.anyVotes objects then voted else winners
              -- Each voted-for object's tally, for a later Effect.ForEach over
              -- the slot to read as that member's amount: Trap the
              -- Trespassers' "put that many stun counters on it".
              tallies = Map.fromList (fmap (\oid -> (Recipient.ToObject oid, Natural.length (filter (== Just (BallotChoice.ForObject oid)) ballots))) voted)
          State.modify' (Common.bindObjectsSlot resolving (VoteObjects.slot objects) (Seq.fromList bound))
          State.modify' (Common.overHolderBindings resolving (Map.adjust (\binding -> binding {Binding.Type.perMember = Just (fmap toInteger tallies)}) (VoteObjects.slot objects)))
    -- CR 701.38b's words. No sweep and no empty case: the listed choices are
    -- printed on the card, so the list cannot come up empty the way a
    -- sweep can.
    VoteChoices.Words voteWords -> do
      let offered = fmap BallotChoice.ForWord (NonEmpty.toList voteWords)
      ballots <- cast (const offered)
      -- The aspect rule 701.38a's vote determines here is a NUMBER per word,
      -- bound on `resolving` as Effect.FlipCoin's tallies are, for the clause
      -- rule 701.38b connects to that word to read as Quantity.InSlot.
      --
      -- Every word, including the ones nobody voted for: Plea for Power's "if
      -- knowledge gets more votes or the vote is tied" compares the two tallies,
      -- and an absent slot would read as no answer rather than as zero.
      --
      -- A printed tie-break is arithmetic and not an outcome of its own,
      -- which is why no tie is recorded anywhere.
      --
      -- Each voter's own count rides beside the tally as Binding.perMember,
      -- every voter keyed, zeros included, so a later Effect.ForEach over the
      -- players reads "the voter"'s ballots as the same InSlot: Elrond of the
      -- White Council's "for each fellowship vote, the voter chooses". On the
      -- resolving object, where that loop reads it. The scenario
      -- cr-701-38d-elrond-s-two-fellowship-votes-by-one-voter-are-two-picks
      -- proves it.
      Foldable.for_ voteWords $ \word -> do
        let votedFor = do
              (voter, Just (BallotChoice.ForWord chosen)) <- ballots
              Monad.guard (chosen == word)
              pure voter
            perVoter = Map.fromList (fmap (\voter -> (Recipient.ToPlayer voter, Natural.length (filter (== voter) votedFor))) voters)
        State.modify' (Common.bindAmountSlot resolving word (Natural.length votedFor))
        State.modify' (Common.overHolderBindings resolving (Map.adjust (\binding -> binding {Binding.Type.perMember = Just (fmap toInteger perVoter)}) word))
    -- CR 701.38b's players: every player still in the game, less the voter
    -- for Mob Verdict's "another player". A voter left with no candidate casts
    -- no ballot, Objects' CR 101.3 answer.
    --
    -- CR 801.5a: within the voter's range as well as the controller's,
    -- neither applying to a planar source (CR 801.18).
    --
    -- The tally keys every candidate, zeros included, and is bound on the
    -- resolving object, where effectContext's slotVotes reads it. Only once a
    -- ballot is cast, each logging GameEvent.Voted, so the bind is never a
    -- write without an act (Resolve.Common.happenedBetween); an unbound slot
    -- reads as the all-zero tally would (Quantity.VotesReceived).
    VoteChoices.Players (VotePlayers.MkVotePlayers another slot) -> do
      let table = Players.table (Plane.rangePerspective source controller gs) gs
          candidatesFor voter = filter (\pid -> not (another && pid == voter) && Foldable.elem pid (Players.table (Plane.rangePerspective source voter gs) gs)) table
      picks <- fmap (fmap snd) . cast $ fmap BallotChoice.ForPlayer . candidatesFor
      let tally = Map.fromList (fmap (\pid -> (pid, Natural.length (filter (== Just (BallotChoice.ForPlayer pid)) picks))) (Foldable.concatMap candidatesFor voters))
      Monad.when (Foldable.any Maybe.isJust picks) (State.modify' (Common.overHolderBindings resolving (Map.insert slot (Binding.toVotes tally))))

-- CR 608.2d: CR 109.5's "you" holds the opening bid, then each other bidder in
-- turn order may top the high bid, round after round, until every seat but
-- the high bidder has declined to top it (Pain's Reward's ruling), so a seat
-- that passed may top a later bid. The bidders are the seats still playing
-- within the controller's range (CR 801.10), Vote's roster, cut to "you" and
-- the seats Bid.bidders names: Mages' Contest's "you and target spell's
-- controller" is one seat, or none beyond you when you control that spell.
--
-- A bid is a number with no ceiling: Illicit Auction's ruling has the high
-- bidder LOSE that much life rather than pay it, so a bid past the bidder's
-- life total is legal. Through Prompt.ChooseNumber with the high bid as its
-- floor (NumberFloor.HighBid); an answer at or below it declines to top it.
--
-- Nothing on the board changes while the seats bid, so the roster and the
-- deciders are read off this one `gs`.
bid :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Bid.Bid -> Game.Type.Game ()
bid resolving source controller legal (Bid.MkBid opening others highBidSlot highBidderSlot) = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      start = maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor viewOf context gs resolving source opening)
      named = Slots.playerRefPlayers legal resolving source controller gs others
      bidders = filter (\pid -> (pid == controller || Foldable.elem pid named) && Foldable.elem pid (Players.table (Plane.rangePerspective source controller gs) gs)) (Game.turnOrderFrom controller gs)
      -- The seats after `holder` in turn order, wrapping, `holder` left out.
      after holder = case List.break (== holder) bidders of
        (before, _ : rest) -> rest <> before
        (before, []) -> before
      -- `waiting` are the seats still to be asked since the last bid; the
      -- bidding ends when none is left.
      auction high holder waiting = case waiting of
        [] -> pure (high, holder)
        bidder : rest -> do
          answer <- Game.choose (Prompt.ChooseNumber (Decide.deciderFor bidder gs) bidder resolving high NumberFloor.HighBid Nothing Set.empty)
          if answer > high
            then auction answer bidder (after bidder)
            else auction high holder rest
  (high, winner) <- auction start controller (after controller)
  State.modify' (Common.bindAmountSlot resolving highBidSlot high)
  State.modify' (Common.bindPlayerSlot resolving highBidderSlot (Set.singleton winner))
