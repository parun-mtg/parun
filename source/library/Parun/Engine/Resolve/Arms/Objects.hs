{-# LANGUAGE Safe #-}

-- applyOneEffect's arms from create to exileHaunting, one function per Effect
-- constructor, split from Parun.Engine.Resolve.Effect so the arms compile in
-- parallel. Each takes the recursion it calls back into, then the resolution,
-- then the constructor's fields.
module Parun.Engine.Resolve.Arms.Objects where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Functor
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Attach as Attach
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Companion as Companion
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Daytime as Daytime
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Action as Event
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Choice as Event
import qualified Parun.Engine.Event.Copy as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Create as Event
import qualified Parun.Engine.Event.Delayed as Event
import qualified Parun.Engine.Event.Meld as Event (becomeBackFace)
import qualified Parun.Engine.Event.Merge as Event
import qualified Parun.Engine.Event.Mint as Event
import qualified Parun.Engine.Event.Move as Event
import qualified Parun.Engine.Event.Outside as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Specialize as Event
import qualified Parun.Engine.Event.Status as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Goad as Goad
import qualified Parun.Engine.Initiative as Initiative
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Monarch as Monarch
import qualified Parun.Engine.MoveDuration as MoveDuration
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Prepare as Prepare
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Referent as Referent
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Resolve.Common as Common
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Room as Room
import qualified Parun.Engine.Saga as Saga
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.TokenMaking as TokenMaking
import qualified Parun.Engine.TriggerPlacement as TriggerPlacement
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityPutOntoStack as AbilityPutOntoStack
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.ActiveAttackProhibition as ActiveAttackProhibition
import qualified Parun.Types.ActiveAttackRequirement as ActiveAttackRequirement
import qualified Parun.Types.ActiveBlockRequirement as ActiveBlockRequirement
import qualified Parun.Types.ActiveCopy as ActiveCopy
import qualified Parun.Types.ActiveEvasion as ActiveEvasion
import qualified Parun.Types.ActiveLaterPayment as ActiveLaterPayment
import qualified Parun.Types.ActiveObjectProhibition as ActiveObjectProhibition
import qualified Parun.Types.ActivePlayerEffect as ActivePlayerEffect
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.ActiveRuleWaiver as ActiveRuleWaiver
import qualified Parun.Types.AffectPlayers as AffectPlayers
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.AttachAll as AttachAll
import qualified Parun.Types.AttachBound as AttachBound
import qualified Parun.Types.AttachTarget as AttachTarget
import qualified Parun.Types.AttackChoice as AttackChoice
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BecameDesignated as BecameDesignated
import qualified Parun.Types.BecomeCopy as BecomeCopy
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Boon as Boon
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChangeTargets as ChangeTargets
import qualified Parun.Types.ChooseNewTargets as ChooseNewTargets
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.ClassLevelChange as ClassLevelChange
import qualified Parun.Types.Combine as Combine
import qualified Parun.Types.CombineAs as CombineAs
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.ConjureEntry as ConjureEntry
import qualified Parun.Types.ConjurePart as ConjurePart
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.CopyPart as CopyPart
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.CountedAct as CountedAct
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.CreateEmblem as CreateEmblem
import qualified Parun.Types.CreatePart as CreatePart
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Crowned as Crowned
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.DelayedKind as DelayedKind
import qualified Parun.Types.Designate as Designate
import qualified Parun.Types.DrawR as DrawR
import qualified Parun.Types.DrawRewrite as DrawRewrite
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryHost as EntryHost
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ExileHaunting as ExileHaunting
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.Exploited as Exploited
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.ForbidAttack as ForbidAttack
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameExit as GameExit
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GiveFromOutsideTheGame as GiveFromOutsideTheGame
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.InitiativeTarget as InitiativeTarget
import qualified Parun.Types.LaterPayment as LaterPayment
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.LentKeyword as LentKeyword
import qualified Parun.Types.LibraryDepth as LibraryDepth
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Links as Links
import qualified Parun.Types.LosableDesignation as LosableDesignation
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.Mentored as Mentored
import qualified Parun.Types.MonarchTarget as MonarchTarget
import qualified Parun.Types.MutateSide as MutateSide
import qualified Parun.Types.NamedHosts as NamedHosts
import qualified Parun.Types.NewX as NewX
import qualified Parun.Types.NextDamageInstance as NextDamageInstance
import qualified Parun.Types.NextDamageOutcome as NextDamageOutcome
import qualified Parun.Types.NumberFloor as NumberFloor
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PhasePattern as PhasePattern
import qualified Parun.Types.PhaseR as PhaseR
import qualified Parun.Types.PhaseRewrite as PhaseRewrite
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PreventAllDamage as PreventAllDamage
import qualified Parun.Types.PreventNextDamage as PreventNextDamage
import qualified Parun.Types.PreventionRider as PreventionRider
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RecipientRef as RecipientRef
import qualified Parun.Types.RedirectDamage as RedirectDamage
import qualified Parun.Types.RedirectDestination as RedirectDestination
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.RequireAttack as RequireAttack
import qualified Parun.Types.RequireBlock as RequireBlock
import qualified Parun.Types.Resolution as Resolution
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.RiderObligation as RiderObligation
import qualified Parun.Types.Scaling as Scaling
import qualified Parun.Types.SetClassLevel as SetClassLevel
import qualified Parun.Types.SetHalfLocked as SetHalfLocked
import qualified Parun.Types.SetX as SetX
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.ShownDie as ShownDie
import qualified Parun.Types.SkipPhase as SkipPhase
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SpecializeInto as SpecializeInto
import qualified Parun.Types.SpellWasCopied as SpellWasCopied
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TokenCopy as TokenCopy
import qualified Parun.Types.TriggerAbilityOf as TriggerAbilityOf
import qualified Parun.Types.TriggerChoice as TriggerChoice
import qualified Parun.Types.TriggerEntry as TriggerEntry
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Undesignate as Undesignate
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.WaiveRule as WaiveRule
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone

create :: Settle.Settle -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Create.Create Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
create settle resolution chosen payload@(Create.MkCreate _ _ entry mSlot creator linked investigate die lenders individually _ madeUp commanding) = do
  gs <- State.get
  -- CR 111.3: every triggered ability of each object `lenders` names is written
  -- into the token's text off the pre-effect board (CR 608.2h), so the
  -- abilities are copiable values, not a layer-6 grant (The Book of Vile
  -- Darkness's ruling, 2021-07-23;
  -- the-book-of-vile-darkness-creates-vecna-with-the-triggered-abilities-of-the-exiled-cards,
  -- the-book-of-vile-darkness-s-vecna-copied-by-spark-double-keeps-the-triggered-abilities).
  let lending = do
        ref <- Maybe.maybeToList lenders
        Recipient.ToObject oid <- Common.objectRefRecipients resolution gs ref
        pure oid
      -- CR 201.5a: the text names `source` where it names its creator.
      written token = Projection.bakeCreator (Resolution.source resolution) (withLentTriggers gs lending token)
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      -- CR 608.2h: settled ONCE off the pre-effect board, outside the
      -- per-creator loop, so every seat's tokens carry the same counts
      -- (CR 608.2f).
      frozen = Common.freezeRiders viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) entry
      -- CR 111.2: WHOSE tokens, in APNAP order (CR 608.2f). A departed seat
      -- mints nothing.
      creators = Common.apnapPlayersOf creator resolution gs
      -- The die the tokens are, its result settled once off the same board
      -- (CR 608.2h).
      shown = fmap (\d -> d {ShownDie.result = Integer.toNaturalSaturating (Quantity.determineWith (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution)) (ShownDie.result d))}) die
  -- CR 509.4: the attacking creature the effect specified. Read ONCE, ahead of
  -- the minting loop, so CR 608.2f's single event cannot see it move, and
  -- through fromAmongMembers, so a targeted slot and a bound one read the same
  -- way. Exactly one object or nothing.
  mBlocked <- Common.entryBlock (Resolution.legal resolution) (Resolution.resolving resolution) chosen entry
  -- CR 303.4i's "attached to", read ONCE for mBlocked's reason. A Create reads
  -- EntryHost.Chosen as naming no host; Parun.EffectLintSpec fences it.
  mAttached <- specifiedHosts (Resolution.resolving resolution) (Resolution.legal resolution) chosen entry
  -- CR 508.4's rider, read ONCE for mBlocked's reason.
  let mAttack = Common.entryAttack (Resolution.legal resolution) (Resolution.resolving resolution) entry gs
  -- PER CREATOR, every amount off the same pre-effect `gs` (CR 608.2h), so one
  -- seat's tokens cannot change how many the next seat gets.
  let kindsFor creating = do
        CreatePart.MkCreatePart quantity card <- NonEmpty.toList (Create.parts payload)
        n <- Maybe.maybeToList (Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) creating quantity)
        Monad.guard (n > 0)
        pure (Common.bakeTokenCharacteristics (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution)) (EntryRiders.characteristics frozen) (written card), Integer.toNaturalSaturating n)
      -- "And name it": each creator makes the name up before the token exists
      -- (docs/decisions/when-a-token-its-creator-names-is-named.md).
      christen creating (card, n)
        | madeUp = do
            name <- Event.makeUpName creating (Resolution.source resolution) Nothing (TypeLine.subtypes (Face.typeLine (NonEmpty.head (Card.Type.faces card))))
            pure (card {Card.Type.faces = fmap (\face -> face {Face.name = name}) (Card.Type.faces card)}, n)
        | otherwise = pure (card, n)
  asked <- Traversable.for creators (\creating -> (,) creating <$> traverse (christen creating) (kindsFor creating))
  let -- CR 701.16a / 608.2c: an instruction performed several times makes one
      -- token each time, so each round is its own creation and event, by ruling
      -- (Tamiyo Meets the Story Circle, 2024-06-07;
      -- marneus-calgar-draws-twice-as-*). Every other Create is one round.
      rounds
        | investigate || individually = takeWhile (not . Foldable.null) (fmap (\i -> Maybe.mapMaybe (\(creating, kinds) -> fmap ((,) creating) (NonEmpty.nonEmpty (fmap (\(card, _) -> (card, 1)) (filter ((>= i) . snd) kinds)))) asked) [1 ..])
        | otherwise = [Maybe.mapMaybe (\(creating, kinds) -> fmap ((,) creating) (NonEmpty.nonEmpty kinds)) asked]
  -- ONE event for every token, kind and seat of a round (CR 603.6a, 608.2f), so
  -- a batch-scoped trigger fires once for the lot
  -- (data/scenarios/card-trigger/cr-603-7b-two-goblins-entering-at-once-spend-the-boon-once.json).
  --
  -- CR 614.5 / 616.1: and one action (Event.together), so a row reaching
  -- several seats' tokens applies once and is ordered once per round
  -- (quina-adds-one-frog-to-the-treasures-rankle-and-torbran-has-each-player-create).
  minted <- fmap Foldable.concat . Traversable.for rounds $ \round_ -> do
    -- CR 508.4 / 509.4: the riders put the tokens into combat AFTER the
    -- action's entries, so identical ones are still interchangeable as
    -- CR 613.7m orders them.
    made <- Event.simultaneously . Common.creatingIntoCombat mAttack mBlocked . Event.together . fmap Foldable.concat . Traversable.for round_ $ \(creating, kinds) ->
      -- CR 111.2, every kind in the ONE call, so CR 614's token replacements
      -- get their one opportunity (CR 614.5;
      -- queen-allenal-adds-one-soldier-to-bestial-menace-s-three-kinds). The
      -- tap state (CR 110.5b) and counters (CR 122.6) go through the funnel, so
      -- a counter replacement reaches them.
      Event.createTokens settle creating (fmap (\(card, n) -> (card, Nothing, n)) kinds) shown (EntryRiders.tapped entry) (EntryRiders.counters frozen) (EntryRiders.stickers entry) mAttached (Common.resolvingMarks (Resolution.resolving resolution) gs) (commanding && Commander.isCommanderOf creating (Resolution.source resolution) gs)
    -- CR 701.16a: each Clue is one investigate by its creator, in APNAP order.
    -- No scenario sees the count past the first: MTGJSON's cards reading
    -- "whenever you investigate" or "investigated" (2026-12-04) are Erdwal
    -- Illuminator, which reads only the first, and Wernog, Rider's Chaplain,
    -- which counts players.
    Monad.when investigate . Foldable.for_ round_ $ \(creating, _) ->
      State.modify' (Event.recordAct PlayerAction.Investigate creating)
    -- What this round's entries made follow it before the next
    -- (Resolve.Effect.runEntryEffects); no scenario sees it. THEN the board an
    -- intervening "if" reads for this round (CR 603.4), without the next one's
    -- token
    -- (cr-701-53a-portcullis-exiles-only-the-second-token-glistening-dawn-incubates).
    Monad.when (investigate || individually) $ do
      Settle.entryEffects settle (const True)
      State.modify' Trigger.fileBoards
    pure made
  -- CR 607.2c / 607.5: `minted` were created with `source`.
  Monad.when linked (State.modify' (\g -> Foldable.foldr (Common.linkEntrant (Resolution.resolving resolution) (Resolution.source resolution)) g minted))
  Common.bindObjects (Resolution.resolving resolution) mSlot minted

-- CR 111.3 / 603.1: `card` with the triggered abilities of each of `lenders`
-- written onto every face, as it has them where it is (CR 613.1f), with the
-- delayed abilities they arm. A keyword's triggered abilities (CR 702.1) are
-- among them; its other abilities are not.
--
-- CR 702.1d: such a keyword is recorded (Face.lentKeywords), so the token has
-- it for a filter's "with [keyword]" and the projection mints its triggered
-- abilities from the record. No CR 702 keyword states both a triggered and an
-- activated ability (Keyword.expansionOf), so the record lends nothing else.
-- The record is the token's text, so a merge, a text box exchange and a text
-- change carry it
-- (the-book-of-vile-darkness-s-vecna-has-modular-from-an-arcbound-worker-exiled-as-an-eye).
--
-- A perpetual loss follows the card into exile and is read
-- (patriars-humiliation/cr-613-1f-vecna-gains-nothing-of-a-humiliated-eye-of-vecna).
--
-- CR 608.2h: a card that has left exile lends what it had there
-- (the-book-of-vile-darkness-s-vecna-has-the-triggers-of-an-eye-of-vecna-that-has-left-exile).
withLentTriggers :: GameState.GameState -> [ObjectId.ObjectId] -> Card.Type.Card -> Card.Type.Card
withLentTriggers gs lenders card =
  let lent lender =
        let pc = Projection.projectWithLastKnown Map.empty lender gs
         in ( Projection.lentTriggersOf lender pc,
              fmap (\(k, n) -> LentKeyword.MkLentKeyword k n (Binding.acquiredFrom lender Nothing) True []) (filter (\(k, n) -> not (Foldable.null (Keyword.abilitiesFor k n))) (Map.toAscList (PC.keywords pc)))
            )
      ((triggers, delayeds), keywords) = foldMap lent lenders
      onFace face = face {Face.triggeredAbilities = Face.triggeredAbilities face <> triggers, Face.delayedAbilities = Map.union (Face.delayedAbilities face) delayeds, Face.lentKeywords = Face.lentKeywords face <> keywords}
   in if Foldable.null lenders then card else card {Card.Type.faces = fmap onFace (Card.Type.faces card)}

-- Alchemy's conjure keyword action: digital-only, so no rule to cite. The
-- result is a CARD, not CR 111.1's token.
--
-- The count is evaluated once off the pre-effect board (CR 608.2h). WHO
-- conjures is read as Create's creator is
-- (data/scenarios/conjure/thendar-the-overminer-conjures-wastes-for-the-controller-of-the-destroyed-land.json);
-- a battlefield arrival is ONE event for every conjurer's batch.
conjure :: Settle.Settle -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Conjure.Conjure Card.Type.Card -> Game.Type.Game ()
conjure settle resolution chosen payload =
  let -- One conjurer's share of the arm: `conjuring` is who conjures and picks,
      -- `owning` whose cards they are and who controls them on the battlefield,
      -- `gs` the pre-effect board every count and pick reads, `attached` the
      -- hosts it names.
      conjureFor gs attached (Conjure.MkConjure _ _ selection drafted destination _ _ _ _) (ConjurePart.MkConjurePart quantity cards) conjuring owning = do
        let viewOf = Slots.effectViewOf resolution gs
            context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
            -- Every arrival but the battlefield's is no zone change (CR 400.6,
            -- 603.6), so nothing triggers and nothing is revealed
            -- (data/scenarios/conjure/cr-603-6-*). The BATTLEFIELD takes its
            -- own road below, since CR 616.1's entry loop and CR 603.6a's scan
            -- have to see a permanent enter.
            --
            -- A stated library DEPTH is settled per card, as each lands, so a
            -- later card is placed in a library already holding the earlier
            -- ones. A random depth is ASKED (Prompt.RandomNumber) over the k +
            -- 1 places a library of k other cards has, and never for one place
            -- (data/scenarios/conjure/cr-701-9a-*, cr-701-20-*). No test
            -- observes the clamp of an answer outside the places.
            --
            -- The CANDIDATES of a WRITTEN conjure are picked over once per card
            -- conjured. A one-candidate list raises no prompt; a name matching
            -- no candidate takes the head.
            --
            -- A random pick goes through Game.ask, since randomness is not
            -- CR 104.4b's optional action, and a chosen one through
            -- Game.choose; the two are not interchangeable (CR 701.9b;
            -- a-printed-spellbook-picked-by-choice-is-offered-whole-and-the-card-its).
            --
            -- "X random cards" of a spellbook, or X of your choice, are X
            -- DISTINCT cards, and past the spellbook's size every card once
            -- (docs/decisions/whether-one-conjure-of-x-random-spellbook-cards-can-repeat-a-card.md).
            -- A one-card list is a card NAMED, conjured the whole count.
            --
            -- A DUPLICATE names objects already in the game, so `selection`
            -- asks nothing. The whole count is made per object, and the set is
            -- swept ONCE off the pre-effect board (CR 608.2f).
            --
            -- Duplicated is the object's COPIABLE values (CR 707.2), not the
            -- card printed under it. The card read and the snapshot read have
            -- to move together, with no CR 731.2i cut (unlike CreateCopy's
            -- Event.copiedTokenCard); both take CR 608.2h's last-known branch.
            -- Every later incarnation keeps those values (Object.duplicate;
            -- a-duplicate-of-a-clone-cast-and-resolved-is-the-piker).
            duplicatesOf ref = Maybe.mapMaybe (\oid -> fmap (\card -> (card, Just (Event.copiedSnapshotWithLastKnown oid gs))) (Game.cardOfWithLastKnown oid gs)) (Slots.objectRefObjects resolution gs ref)
            answered written answer = Maybe.fromMaybe (NonEmpty.head written) (Foldable.find (\candidate -> Common.conjuredName candidate == answer) (NonEmpty.toList written))
            -- A one-name list is taken outright.
            --
            -- A DRAFT first narrows the names to three drawn at random,
            -- distinct; three names or fewer are offered whole
            -- (data/scenarios/conjure/big-spender-drafts-the-chosen-card-of-three-drawn-at-random-from-its-spellbook.json).
            offerOf names
              | drafted && Foldable.length names > 3 = Maybe.fromMaybe names . NonEmpty.nonEmpty <$> Game.drawDistinct Prompt.RandomCard 3 (NonEmpty.toList names)
              | otherwise = pure names
            pickName names = do
              offered <- offerOf names
              Maybe.fromMaybe (NonEmpty.head offered) <$> case selection of
                CardSelection.AtRandom -> Game.drawAmong Prompt.RandomCard (NonEmpty.toList offered)
                CardSelection.ByChoice -> Game.chooseAmong Prompt.ChooseConjuredCard conjuring (NonEmpty.toList offered)
            -- The names conjured, each with how many copies: a name alone the
            -- whole count, a draft a pick apiece as its turn comes, and
            -- otherwise as many different names, drawn or chosen ahead of the
            -- first arrival.
            pickNames names count
              | Foldable.length names < 2 = pure [(pickName names, count)]
              | drafted = pure (List.genericReplicate count (pickName names, 1))
              | otherwise = fmap (\name -> (pure name, 1)) <$> distinct count (NonEmpty.toList names)
            distinct count names = case selection of
              CardSelection.AtRandom -> Game.drawDistinct Prompt.RandomCard count names
              CardSelection.ByChoice
                -- All of them leaves nothing to choose.
                | count >= Natural.length names -> pure names
                | count == 0 -> pure []
                | otherwise -> Game.chooseAmong Prompt.ChooseConjuredCard conjuring names >>= maybe (pure []) (\name -> (name :) <$> distinct (count - 1) (filter (/= name) names))
            -- A REFERENCE pick (CR 108.1) asks the interpreter which of the
            -- reference's cards the filter admits, ONCE, off the pre-effect
            -- board like the count. Filtered, not trusted: an answer outside
            -- the names takes the head, and a card the filter does not admit is
            -- not conjured. The set and the pool are the interpreter's word alone
            -- (Prompt.ReferenceCards).
            referenceAmount from = FromReference.amount from >>= Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) conjuring
            admitted predicate amount name = do
              found <- Event.admittedReferenceCard predicate amount name
              g <- State.get
              pure (fmap (\card -> (card, Nothing)) (found >>= (\x -> Game.cardOfPrinting x g)))
            -- What is conjured, each beside how many copies. A battlefield
            -- arrival mints a name's copies from one CR 614.12 entry loop.
            batches count = case cards of
              ConjureCards.Written written -> fmap (Bifunctor.first (fmap (\name -> Just (answered written name, Nothing)))) <$> pickNames (fmap Common.conjuredName written) count
              ConjureCards.Duplicate ref -> pure (fmap (\duplicate -> (pure (Just duplicate), count)) (duplicatesOf ref))
              ConjureCards.Reference from -> do
                let amount = referenceAmount from
                    predicate = FromReference.filter from
                names <- Game.ask (Prompt.ReferenceCards predicate amount (FromReference.set from) (FromReference.pool from))
                maybe (pure []) (fmap (fmap (Bifunctor.first (>>= admitted predicate amount))) . flip pickNames count) (NonEmpty.nonEmpty (ListUtils.nubOrd names))
            conjureEach put n = Foldable.concat <$> (batches (Integer.toNaturalSaturating n) >>= traverse (\(pick, count) -> pick >>= maybe (pure []) (put count)))
            intoZone zone concealed place = conjureEach (\count (card, copied) -> Maybe.catMaybes <$> Monad.replicateM (Natural.toIntSaturating count) (Event.conjure owning card copied zone LibraryPosition.defaultValue concealed >>= \made -> made <$ Foldable.traverse_ place made))
            sink depth oid = do
              g <- State.get
              let places = Natural.length (Map.findWithDefault Seq.empty owning (GameState.library g))
              ordinal <- case depth of
                LibraryDepth.FromTop k -> pure k
                LibraryDepth.AtRandomInTop k -> case min k places of
                  reach
                    | reach < 2 -> pure 1
                    | otherwise -> fmap (max 1 . min reach) (Game.ask (Prompt.RandomNumber 1 reach))
              State.modify' (Game.sinkInLibrary (Natural.toIntSaturating ordinal - 1) owning oid)
            -- CR 122.6a, counted once as the effect is applied (CR 608.2h).
            entering = Map.mapKeys EntryCounter.unconditional . Common.freezeCounters viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) . ConjureEntry.counters
            -- CR 508.4: into combat once the cards have entered.
            onto entry count (card, copied) =
              Common.creatingIntoCombat
                (if ConjureEntry.attacking entry then Just AttackChoice.Any else Nothing)
                Nothing
                (Foldable.toList <$> Event.conjureOntoBattlefield settle owning card copied count (ConjureEntry.tapped entry) (entering entry) attached)
        case Common.evaluateForRecipient viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) conjuring quantity of
          Just n
            | n > 0 -> case destination of
                ConjureDestination.Hand -> intoZone Zone.Hand Nothing (const (pure ())) n
                ConjureDestination.Library depth -> intoZone Zone.Library Nothing (\oid -> Foldable.traverse_ (\x -> sink x oid) depth) n
                ConjureDestination.Graveyard -> intoZone Zone.Graveyard Nothing (const (pure ())) n
                -- CR 406.3: a drafter looked at the card, so may go on looking:
                -- docs/decisions/whether-a-drafter-may-look-at-the-card-they-exile-face-down.md.
                ConjureDestination.Exile faceDown -> intoZone Zone.Exile (if faceDown then Just (if drafted then Set.singleton conjuring else Set.empty) else Nothing) (const (pure ())) n
                -- CR 110.5b's status reaches the mint rather than a tap
                -- afterwards, or the permanent's CR 616.1 loop and every
                -- CR 603.6a watcher would read it as entering untapped.
                --
                -- Every batch enters at one moment, so Event.together orders
                -- them all as one CR 613.7m batch
                -- (data/scenarios/swine-rebellion-*.json).
                ConjureDestination.Battlefield entry -> conjureEach (onto entry) n
                ConjureDestination.Command -> conjureEach (\count (card, _) -> Maybe.catMaybes <$> Monad.replicateM (Natural.toIntSaturating count) (Event.makeFaceUp owning card)) n
          _ -> pure []
   in do
        gs <- State.get
        let conjurers = Common.apnapPlayersOf (Conjure.conjurer payload) resolution gs
            ownersFor conjurer = maybe [conjurer] (\who -> Common.apnapPlayersOf who resolution gs) (Conjure.owner payload)
            batch = case Conjure.destination payload of
              ConjureDestination.Battlefield {} -> Event.simultaneously . Event.together
              _ -> id
        -- CR 303.4i's "attached to", read once ahead of the minting.
        attached <- case Conjure.destination payload of
          ConjureDestination.Battlefield entry -> traverse (fmap (\named -> NamedHosts.MkNamedHosts named False) . hostsNamed (Resolution.resolving resolution) (Resolution.legal resolution) chosen) (ConjureEntry.attachedTo entry)
          _ -> pure Nothing
        conjured <- batch (traverse (\conjurer -> (,) conjurer . Foldable.concat <$> sequenceA (conjureFor gs attached payload <$> Conjure.parts payload <*> pure conjurer <*> ownersFor conjurer)) conjurers)
        Common.bindObjects (Resolution.resolving resolution) (Conjure.slot payload) (foldMap snd conjured)
        -- One act for all an instruction had a player conjure, or draft
        -- (docs/decisions/whether-drafting-a-card-is-conjuring-it.md). A plane or
        -- scheme made in the command zone is not conjured, no card saying so.
        Foldable.for_ conjured $ \(conjurer, made) ->
          Monad.unless (Foldable.null made || Conjure.destination payload == ConjureDestination.Command)
            . State.modify'
            . Event.recordEvent
            . GameEvent.CountedAct
            $ CountedAct.MkCountedAct {CountedAct.action = PlayerAction.Conjure, CountedAct.player = conjurer, CountedAct.value = Natural.length made, CountedAct.total = Nothing, CountedAct.cards = Seq.fromList made}

-- | CR 303.4i / 301.5e: the hosts an entry rider's slot names, for
-- Event.createTokens to judge: Nothing where the effect specified none; an
-- empty list for the rules' undefined object; several for a CR 608.2d choice
-- among the legal ones, made there once the token exists.
specifiedHosts :: ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> EntryRiders.EntryRiders count ability -> Game.Type.Game (Maybe NamedHosts.NamedHosts)
specifiedHosts resolving legal chosen entry = case EntryRiders.attachedTo entry of
  Nothing -> pure Nothing
  Just (EntryHost.Chosen {}) -> pure Nothing
  Just (EntryHost.Specified regardless slot) -> (\named -> Just (NamedHosts.MkNamedHosts named regardless)) <$> hostsNamed resolving legal chosen slot

-- | CR 303.4i: every object or player a slot names, as hosts
-- (selenia-the-cursed-heart-*).
hostsNamed :: ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game [Recipient.Recipient]
hostsNamed resolving legal chosen slot = do
  objects <- Common.fromAmongMembers legal resolving chosen slot
  pure (fmap Recipient.ToObject objects <> Common.playersIn slot legal)

createCopy :: Settle.Settle -> Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> CreateCopy.CreateCopy Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
createCopy settle resolution chosen (CreateCopy.MkCreateCopy quantity original entry mSlot exceptions creator linked linkExiled zone) = do
  -- CR 108.1: a reference original is looked up, or picked, before the board is
  -- read.
  outside <-
    referenceOriginals
      (\gs -> maybe 0 Integer.toNaturalSaturating (Quantity.evaluateFor (Slots.effectViewOf resolution gs) (Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)) gs (Resolution.resolving resolution) (Resolution.source resolution) quantity))
      resolution
      original
  -- Asked before the board is read (CR 608.2d). Common.LastKnown, since the
  -- copy only reads its pick: CR 608.2h's branch below answers for one that has
  -- left.
  sources <- case original of
    CopyOriginal.OfObject ref -> Common.askingObjects Common.LastKnown Nothing resolution chosen ref
    CopyOriginal.Named _ -> pure []
    CopyOriginal.ChosenName -> pure []
    CopyOriginal.Defined _ -> pure []
    CopyOriginal.AtRandom {} -> pure []
    CopyOriginal.Choosing _ -> pure []
  gs <- State.get
  -- CR 707.2 / 111.3: this many tokens per named permanent, carrying its
  -- COPIABLE values rather than its projection, all read off ONE `gs`
  -- (CR 608.2f).
  --
  -- The token's own card is the copied permanent's, so a reader going past the
  -- projection to Game.faceOf sees the same text the layer-1 snapshot does
  -- (CR 613.1a). Both reads take CR 608.2h's last-known branch, and have to
  -- move together.
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      -- CR 608.2h: settled ONCE off the pre-effect board, outside the loop
      -- below.
      frozen = Common.freezeRiders viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) entry
      -- CR 508.4's rider, read ONCE off the pre-effect board.
      mAttack = Common.entryAttack (Resolution.legal resolution) (Resolution.resolving resolution) entry gs
      -- CR 111.2: whose copies.
      creators = Common.apnapPlayersOf creator resolution gs
  -- CR 509.4's parenthetical: the attacking creature the effect specified, read
  -- once and ahead of the minting loop, through fromAmongMembers, as `create`
  -- does.
  mBlocked <- Common.entryBlock (Resolution.legal resolution) (Resolution.resolving resolution) chosen entry
  -- CR 303.4i's specified host.
  mSpecified <- specifiedHosts (Resolution.resolving resolution) (Resolution.legal resolution) chosen entry
  minted <- case Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity of
    Just n
      | n > 0 ->
          -- CR 613.7m: copies of SEVERAL sources enter together, one batch
          -- across every createTokens call (Event.together).
          Event.simultaneously . Event.together . fmap Foldable.concat . Traversable.for creators $ \creating -> do
            -- CR 707.2 copies no counters, so the token arrives with what the
            -- EFFECT said alone, through Event.createTokens' own argument
            -- (CR 122.6), so CR 614.16's replacements see them.
            -- Parun.EffectLintSpec lints that no CreateCopy in the pool sets a
            -- rider this arm does not read.
            --
            -- ONE call per creator, a lot per named permanent with the whole
            -- count: CR 614.12's entry loop is handed the batch, so none may
            -- copy a sibling, and CR 616.1 orders the lots' as-enters
            -- replacements
            -- (cr-616-1-second-harvest-s-splendor-copy-applied-first-notes-the-life-before-paying).
            --
            -- CR 707.9's exceptions are folded into the snapshot, so the
            -- excepted value is among the token's own copiable values
            -- (CR 707.9b). Nothing for the subject's own: CR 707.9c's retained
            -- original belongs to an object that already existed. Both faces of
            -- a double-faced copy take them (CR 707.8a).
            let except = Replacement.applyCopyExceptions (Resolution.source resolution) (Common.thisAbilitySource (Resolution.resolving resolution) gs) Nothing (Common.settleCopyExceptions (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution)) exceptions)
                shapeOf (src, board) =
                  let copied = Event.copiedToken src board
                   in fmap (\card -> (card, Just copied {TokenCopy.values = except (TokenCopy.values copied), TokenCopy.turned = fmap except (TokenCopy.turned copied)}, perOriginal)) (Event.copiedTokenCard src board)
                -- The whole count of each original, but one of each card
                -- picked at random, as many of those having been picked.
                perOriginal = case original of
                  CopyOriginal.AtRandom {} -> 1
                  _ -> Integer.toNaturalSaturating n
                -- A reference original's values are read off a counterfactual
                -- board holding it (Event.mintOutside), thrown away with the
                -- read.
                --
                -- Implementation-defined: several creators copy the one pick.
                counterfactuals = fmap (\printingId -> shownAsAdmitted resolution original printingId gs (Event.mintOutside (Resolution.controller resolution) printingId gs)) outside
                originals = fmap (\src -> (src, gs)) sources <> counterfactuals
            -- CR 303.4f's "any other applicable effects": the host is drawn at
            -- random from the Aura's own entryHostsFor off the counterfactual
            -- board, narrowed by the filter. Handed to createTokens as the one
            -- host it names, so CR 303.4g / 303.4i's "isn't created" is the
            -- funnel's own where none is legal.
            --
            -- Unprinted: a chosen host for an object in the game or for a
            -- random card, or chosen by a player; Parun.EffectLintSpec keeps
            -- all three out of card data, and a CreateCopy reads the first and
            -- last as naming no host, Create's reading.
            attached <- case (EntryRiders.attachedTo entry, counterfactuals) of
              (Just (EntryHost.Chosen CardSelection.AtRandom Nothing filter_), [(subject, board)]) -> do
                let offered = Maybe.mapMaybe Recipient.objectOf (Attach.entryHostsFor creating subject board)
                drawn <- Game.drawAmong Prompt.RandomObject (Slots.matchingFromAmong resolution gs filter_ offered)
                pure (Just (NamedHosts.MkNamedHosts (fmap Recipient.ToObject (Maybe.maybeToList drawn)) False))
              _ -> pure mSpecified
            let shapesMade = case original of
                  -- CR 111.1: a token the picked card creates is no copy.
                  CopyOriginal.AtRandom CopyPart.CreatedToken _ -> fmap (\card -> (card, Nothing, 1)) (Maybe.mapMaybe (\printingId -> Game.cardOfPrinting printingId gs) outside)
                  _ -> Maybe.mapMaybe shapeOf originals
            case NonEmpty.nonEmpty shapesMade of
              Nothing -> pure []
              Just shapes | zone == Zone.Exile -> Foldable.concat <$> Traversable.for shapes (\(card, copied, count) -> maybe (pure []) (Monad.replicateM (Natural.toIntSaturating count) . Event.mintExiledCopy creating card) copied)
              -- CR 508.4 / 509.4.
              Just shapes -> Common.creatingIntoCombat mAttack mBlocked (Event.createTokens settle creating shapes Nothing (EntryRiders.tapped entry) (EntryRiders.counters frozen) [] attached (Common.resolvingMarks (Resolution.resolving resolution) gs) False)
    _ -> pure []
  -- CR 607.2c: the source's later abilities mean this token.
  Monad.when linked (State.modify' (\g -> Foldable.foldr (Common.linkEntrant (Resolution.resolving resolution) (Resolution.source resolution)) g minted))
  -- CR 607.1d / 607.2a: "the exiled card" is the card this resolution exiled,
  -- so each token minted joins its link; a copy of a token is another object
  -- and reads nothing (Binding.isLinkedExile). Only a link already filed is
  -- joined: a card a replacement sent elsewhere is not in exile (CR 400.7).
  Foldable.for_ linkExiled $ \exiledSlot -> do
    exiled <- Common.fromAmongMembers (Resolution.legal resolution) (Resolution.resolving resolution) chosen exiledSlot
    let join link = link {ExileLink.tokens = ExileLink.tokens link <> Set.fromList minted}
    State.modify' (\g -> g {GameState.links = (GameState.links g) {Links.exiledWith = Foldable.foldr (Map.adjust join) (Links.exiledWith (GameState.links g)) exiled}})
  Common.bindObjects (Resolution.resolving resolution) mSlot minted

-- | CR 108.1: the cards a copy's original names outside the game, interned:
-- none for an object in the game, one for each name chosen, the one a
-- reference pick's chooser takes, and as many as `counted` of a random pick's, or all there are (CR 609.3). A reference admitting nothing copies nothing (CR
-- 111.12).
referenceOriginals :: (GameState.GameState -> Natural.Type.Natural) -> Resolution.Resolution -> CopyOriginal.CopyOriginal Card.Type.Card -> Game.Type.Game [PrintingId.PrintingId]
referenceOriginals counted resolution original = case original of
  CopyOriginal.Named name -> Maybe.maybeToList <$> Game.lookUpCard name
  CopyOriginal.ChosenName -> do
    names <- State.gets (Common.chosenNames resolution)
    Maybe.catMaybes <$> traverse Game.lookUpCard names
  CopyOriginal.Defined card -> fmap pure (State.state (Game.intern (Printing.ofCard card)))
  CopyOriginal.OfObject _ -> pure []
  CopyOriginal.AtRandom part from -> do
    count <- State.gets counted
    drawn <- Common.drawReferenceCards resolution count from
    case part of
      CopyPart.Whole -> pure drawn
      CopyPart.OneHalf -> Maybe.catMaybes <$> traverse (chosenHalf resolution) drawn
      CopyPart.CreatedToken -> Maybe.catMaybes <$> traverse (chosenToken resolution) drawn
  CopyOriginal.Choosing from -> Common.chooseReferenceCard resolution from

-- | CR 608.2d / 709.5b: the half of this card the resolving controller chooses,
-- alone, interned.
--
-- Unprinted: half of a card with no shared type line, which is nothing here;
-- Parun.EffectLintSpec's "only a Room is copied by the half" keeps it out of
-- card data.
chosenHalf :: Resolution.Resolution -> PrintingId.PrintingId -> Game.Type.Game (Maybe PrintingId.PrintingId)
chosenHalf resolution printingId = do
  found <- State.gets (Game.cardOfPrinting printingId)
  let halves = filter (\name -> Maybe.isJust (Card.halfAlone name =<< found)) (foldMap (fmap Face.name . Foldable.toList . Card.Type.faces) found)
  picked <- Game.chooseAmong (\decider who -> Prompt.ChooseHalf decider who (Resolution.source resolution)) (Resolution.controller resolution) halves
  traverse (State.state . Game.intern . Printing.ofCard) (picked >>= \name -> Card.halfAlone name =<< found)

-- | CR 608.2d: the token the resolving controller chooses among the kinds this
-- card creates, interned.
--
-- CR 111.3: its size is settled first, so an X is 0 and two that X alone tells
-- apart are one kind (docs/decisions/which-tokens-a-card-creates.md).
chosenToken :: Resolution.Resolution -> PrintingId.PrintingId -> Game.Type.Game (Maybe PrintingId.PrintingId)
chosenToken resolution printingId = do
  found <- State.gets (Game.cardOfPrinting printingId)
  gs <- State.get
  let sized quantity = case quantity of
        Quantity.Type.Literal n -> Just n
        _ -> Nothing
      kinds = ListUtils.nubOrd (fmap (Common.bakeTokenCharacteristics sized Seq.empty) (Maybe.catMaybes (foldMap TokenMaking.cardTokens found)))
      pid = Resolution.controller resolution
  picked <- case kinds of
    [] -> pure Nothing
    [only] -> pure (Just only)
    first : more -> do
      index <- Game.choose (Prompt.ChooseTokenKind (Decide.deciderFor pid gs) pid (Resolution.source resolution) (first NonEmpty.:| more))
      pure (Just (Maybe.fromMaybe first (Maybe.listToMaybe (List.genericDrop index kinds))))
  -- CR 201.5a, as `create` writes it.
  traverse (State.state . Game.intern . Printing.ofCard . Projection.bakeCreator (Resolution.source resolution)) picked

-- CR 707.8a: a reference card outside the game, on its counterfactual board,
-- with its back face up where that face is what a reference pick admitted.
shownAsAdmitted :: Resolution.Resolution -> CopyOriginal.CopyOriginal Card.Type.Card -> PrintingId.PrintingId -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState) -> (ObjectId.ObjectId, GameState.GameState)
shownAsAdmitted resolution original printingId gs (subject, board) =
  let admitting from
        | Foldable.any (Projection.referenceAdmitsByBack (Game.teams gs) (Common.referenceAmount resolution from gs) (FromReference.filter from)) (Game.cardOfPrinting printingId gs) =
            (subject, Game.withFaceTurned subject board)
        | otherwise = (subject, board)
   in case original of
        CopyOriginal.AtRandom _ from -> admitting from
        CopyOriginal.Choosing from -> admitting from
        _ -> (subject, board)

becomeCopy :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> BecomeCopy.BecomeCopy Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
becomeCopy resolution chosen (BecomeCopy.MkBecomeCopy original subjectRef duration exceptions newTargets exchange) = do
  -- CR 108.1: looked up before the board below is read.
  named <- referenceOriginals (const 1) resolution original
  -- Asked before the board is read (CR 608.2d;
  -- volatile-chimera-becomes-a-random-card-its-controller-exiled-before-the-game).
  originals <- case original of
    CopyOriginal.OfObject ref -> Common.askingObjects Common.LastKnown Nothing resolution chosen ref
    CopyOriginal.Named _ -> pure []
    CopyOriginal.ChosenName -> pure []
    CopyOriginal.Defined _ -> pure []
    CopyOriginal.AtRandom {} -> pure []
    CopyOriginal.Choosing _ -> pure []
  let onStackIn g oid = Foldable.find ((== Zone.Stack) . Object.zone) (Game.lookupObject oid g)
      -- The copiable values, and the original's stack incarnation whose choices
      -- CR 707.2 hands on. An original outside the game is on no stack, so it
      -- hands on none.
      --
      -- Unprinted: a permanent becoming a copy of a card chosen by several
      -- names.
      outside gs = fmap (\printingId -> (Event.outsideSnapshot (Resolution.controller resolution) printingId gs, Nothing)) (Maybe.listToMaybe named)
      copiedOriginal gs = case original of
        CopyOriginal.OfObject _ -> case originals of
          [oid] -> Just (Event.copiedSnapshotWithLastKnown oid gs, onStackIn gs oid)
          _ -> Nothing
        CopyOriginal.Named _ -> outside gs
        CopyOriginal.ChosenName -> outside gs
        CopyOriginal.Defined _ -> outside gs
        -- Unprinted: an effect making a permanent a copy of a random or chosen
        -- reference card, where a played card becomes one (Dakkon Blackblade Avatar,
        -- Cast.playedAsCopy); Parun.EffectLintSpec keeps it out of card data.
        CopyOriginal.AtRandom {} -> outside gs
        CopyOriginal.Choosing _ -> outside gs
  before <- State.get
  State.modify' $ \gs ->
    -- CR 707.1: each named subject becomes a copy of the ONE named original
    -- (CR 707.2), in whatever zone it already sits, with no zone change
    -- (CR 707.4, 400.7). Both sides are enumerated ONCE off the same `gs`
    -- (CR 608.2f).
    --
    -- The snapshot is a VALUE, so CR 707.2b holds by construction. Written at
    -- layer 1 (CR 613.1a), so layers 2-7 re-apply over the new base (CR 707.4).
    --
    -- CR 707.9's exceptions are folded into the snapshot, so the excepted
    -- ability is among the copy's own copiable values (CR 707.9a).
    --
    -- "This ability" is the RESOLVING object's own (thisAbilitySource), since
    -- its source may have left (CR 113.7a).
    --
    -- An exchange turns each side into the other off that one board, whichever
    -- of them has left being read as it last existed (CR 608.2h) and written
    -- nowhere (kallist-rhoka-countered-in-response-is-still-copied).
    case copiedOriginal gs of
      Just (copied, mOriginal) ->
        let subjects = Slots.objectRefObjects resolution gs subjectRef
            returned = case subjects of
              [subject] | exchange -> fmap (\oid -> (oid, (snapshotFor (Event.copiedSnapshotWithLastKnown subject gs) oid, onStackIn gs subject))) originals
              _ -> []
            -- Each object that changes, with what it becomes and the stack
            -- incarnation whose choices it takes.
            copies = fmap (\subject -> (subject, (snapshotFor copied subject, mOriginal))) subjects <> returned
            -- PER SUBJECT, because CR 707.9c's retained original value is the
            -- subject's own. Read off the pre-effect `gs` (CR 608.2f), so a
            -- subject written earlier in the fold does not change what a later
            -- one retains.
            snapshotFor values subject = Replacement.applyCopyExceptions (Resolution.source resolution) (Common.thisAbilitySource (Resolution.resolving resolution) gs) (Just (Event.copiedSnapshot subject gs)) settled values
            settled = Common.settleCopyExceptions (Quantity.evaluateFor (Slots.effectViewOf resolution gs) (Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)) gs (Resolution.resolving resolution) (Resolution.source resolution)) exceptions
            write snapshot o = o {Object.bindings = Binding.setCopy snapshot (Object.bindings o)}
            -- CR 707.2: a subject on the STACK acquires the original's choices,
            -- none when the original is not on the stack. Off the pre-effect
            -- `gs` for the reason above.
            acquire g = Foldable.foldr acquireOne g (filter (Maybe.isJust . onStackIn gs . fst) copies)
            acquireOne (subject, (snapshot, chooser)) g =
              let g1 = g {GameState.objects = Map.adjust (Common.acquireChoices (PC.spell snapshot) (Game.acquisitionOf subject g) chooser) subject (GameState.objects g)}
               in maybe g1 (\o -> Common.rearmStackExile subject snapshot o g1) (Game.lookupObject subject g1)
         in case duration of
              -- CR 707.3: the card states no ending, so the copiable values go
              -- onto the subject itself, over any stored row already covering
              -- it (CR 613.7, Game.supersedeStoredCopies). CR 607.5: the
              -- abilities they bring are an acquisition of their own, named by
              -- a fresh timestamp, so nothing noted for the ones they replace
              -- is linked to them.
              Nothing ->
                let (ts, gs1) = Game.freshTimestamp gs
                    acquired o = o {Object.acquisition = Acquisition.Copied ts}
                 in acquire (Game.supersedeStoredCopies (Set.fromList (fmap fst copies)) gs1 {GameState.objects = Foldable.foldr (\(subject, (snapshot, _)) -> Map.adjust (acquired . write snapshot) subject) (GameState.objects gs1) copies})
              Just stated -> case Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) stated gs of
                -- CR 611.2b: the duration never started, so nothing is stored.
                Nothing -> gs
                Just expiry ->
                  -- CR 611.2c: the swept ids are frozen into the stored row.
                  -- ONE timestamp over the whole sweep, split into a row per
                  -- DISTINCT snapshot only because CR 707.9c's retained value
                  -- is each subject's own.
                  let (ts, gs1) = Game.freshTimestamp gs
                      row (pc, oids) =
                        ActiveCopy.MkActiveCopy
                          { ActiveCopy.source = Resolution.source resolution,
                            ActiveCopy.timestamp = ts,
                            ActiveCopy.expiry = expiry,
                            ActiveCopy.covers = CopyCoverage.These oids,
                            ActiveCopy.snapshot = pc,
                            ActiveCopy.turned = Nothing,
                            ActiveCopy.up = Nothing
                          }
                      rows = fmap row . Map.toList . Map.fromListWith Set.union $ fmap (\(subject, (snapshot, _)) -> (snapshot, Set.singleton subject)) copies
                   in acquire gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.copyEffects = rows <> StoredEffects.copyEffects (GameState.stored gs1)}}
      Nothing -> gs
  -- CR 707.10c's "its controller may choose new targets for it": each subject
  -- on the stack, asked of that spell's controller (CR 405.4), once it is the
  -- copy. By Transcantation's ruling this is the spell's only road back to a
  -- target; one left without any doesn't resolve (CR 608.2b). Through the
  -- re-aim's funnel, so a target chosen this way becomes one (CR 601.2c) for
  -- ward (data/scenarios/psychic-battle's Transcantation case).
  Foldable.for_ (if newTargets then fmap snd (copiedOriginal before) else Nothing) $ \mOriginalOf ->
    Foldable.for_ (filter (Maybe.isJust . onStackIn before) (Slots.objectRefObjects resolution before subjectRef)) $
      Common.retargetOne (\spellController -> Common.chooseNewTargetsFor (Maybe.isNothing mOriginalOf) (Resolution.source resolution) spellController spellController) True (Resolution.source resolution)

-- CR 113.6g: the object's own "can't be copied". A spell's is read off its
-- projection, so a copy effect's values (CR 707.2) and a layer-6 wipe
-- (CR 613.1f) both reach it, through last known information, since a ref can
-- name a spell that has left the stack (CR 608.2h;
-- data/scenarios/transcantation). An activated ability has no card (CR 113.1c),
-- so its own is read off its Source (data/scenarios/gogo-master-of-mimicry). No
-- triggered ability says it.
cantBeCopied :: ObjectId.ObjectId -> Object.Object -> StackObjectKind.StackObjectKind -> GameState.GameState -> Bool
cantBeCopied oid obj kind gs =
  Copyability.CantBeCopied == case kind of
    StackObjectKind.Spell -> PC.copyability (Projection.projectWithLastKnown Map.empty oid gs)
    StackObjectKind.ActivatedAbility -> case Object.source obj of
      Source.OfAbility a -> ActivatedAbility.copyability (ActivatedAbilitySource.ability a)
      _ -> Copyability.Copyable
    StackObjectKind.TriggeredAbility -> Copyability.Copyable

-- CR 707.10: a copy of an object on the stack, or of a card's chapter ability.
copyStackObjectArm :: Resolution.Resolution -> CopyStackObject.CopyStackObject (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
copyStackObjectArm resolution payload = maybe (copyStackObject resolution payload) (copyChapter resolution payload) (CopyStackObject.chapter payload)

copyStackObject :: Resolution.Resolution -> CopyStackObject.CopyStackObject (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
copyStackObject resolution (CopyStackObject.MkCopyStackObject ref targets quantity copierRef exceptions mSlot carrierRef _) =
  let each :: [a] -> (a -> Game.Type.Game [b]) -> Game.Type.Game [b]
      each xs f = Foldable.concat <$> traverse f xs
      -- CR 614.1a: copying a SPELL is an instruction a row can resize, proposed
      -- once its count is known. Each copy a row adds keeps the original's
      -- decisions (CR 707.10;
      -- docs/decisions/what-an-additional-copy-of-a-spell-targets.md), and its
      -- copier places it among the others (Twinning Staff's ruling), asked as
      -- how many go onto the stack ahead of it. An ability's copies propose
      -- nothing.
      additionalCopies copier original kind planned = case (kind, planned) of
        (StackObjectKind.Spell, _ : _) -> do
          let count = Natural.length planned
          outcome <- Event.applyReplacements (ProposedEvent.WouldPerform PlayerInstruction.CopySpell Nothing copier count)
          case outcome >>= Replacement.asPerformed PlayerInstruction.CopySpell of
            Nothing -> pure []
            Just (_, settled) -> Foldable.foldlM (\placed () -> place copier original placed) (fmap (\p -> (p, False)) (List.genericTake settled planned)) (List.genericReplicate (Natural.minusSaturating settled count) ())
        _ -> pure (fmap (\p -> (p, False)) planned)
      place copier original placed = do
        gs <- State.get
        let most = Natural.length placed
        at <- Game.choose (Prompt.ChooseNumber (Decide.deciderFor copier gs) copier original 0 NumberFloor.Least (Just most) Set.empty)
        let (ahead, behind) = List.genericSplitAt (min most at) placed
        pure (ahead <> [((Map.empty, True), True)] <> behind)
   in do
        gs <- State.get
        -- CR 707.10: the objects and the count are read ONCE off this `gs`
        -- (CR 608.2f, 608.2h); each copy is minted against the live state,
        -- since the previous mint moved the id and timestamp counters.
        --
        -- `copier` is who puts the copy onto the stack, so its owner,
        -- controller and CR 707.10c chooser.
        --
        -- CR 405.3 / 101.4: each copier in turn order from the active player,
        -- the active team's in the order it likes (CR 805.6), puts every copy
        -- it controls onto the stack before the next does (Curse of Echoes'
        -- ruling, 2011-01-22;
        -- data/scenarios/curse-of-echoes-*).
        let copiers = Common.apnapPlayersOf copierRef resolution gs
            originals = Common.copyStackSubjects resolution gs ref
            measure = Quantity.evaluateFor (Slots.effectViewOf resolution gs) (Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)) gs (Resolution.resolving resolution) (Resolution.source resolution)
            copies = maybe 0 Integer.toIntSaturating (measure quantity)
            stated = Common.settleCopyExceptions measure exceptions
            overCopiers act = Event.inActiveTeamOrder (\_ _ -> True) copiers act []
        minted <- overCopiers $ \copier made -> do
          planned <- each originals $ \original ->
            -- CR 707.10's nouns: a spell or an activated or triggered ability.
            -- Every other LIVE object copies nothing.
            --
            -- Over an object that has LEFT the stack, CR 608.2h's last known
            -- information, which Snapshots.stackArchive keeps. An effect that
            -- ARMED a copier files its own reading there (CR 702.50a), so
            -- nothing here cases on which keyword armed it. WHICH archived
            -- object a ref can name is copyStackSubjects' question.
            each (Foldable.toList (if Game.isSpell original gs || Game.isAbility original gs then Game.lookupObject original gs else Map.lookup original (Snapshots.stackArchive (GameState.snapshots gs)))) $ \obj ->
              -- CR 113.6g, read off `gs` with the objects
              -- (data/scenarios/choreographed-sparks,
              -- data/scenarios/gogo-master-of-mimicry).
              each (Foldable.toList (Common.copyOnStackOf (Object.source obj))) $ \(copySource, kind) -> do
                let -- CR 707.10's copy, built once for the real mint below and once for
                    -- CR 707.10e's legality check (Common.copyStatedTargets).
                    -- It IS the copied object with the few things CR 707.10
                    -- names overwritten, so a new decision field is copied by
                    -- construction.
                    --
                    -- CR 707.2's copiable values are stamped for a SPELL only,
                    -- an ABILITY having no card behind it (CR 405.1). Read
                    -- LIVE, not last-known, except that an ARCHIVED spell
                    -- re-stamps the snapshot it was filed with. No test
                    -- observes that an ability copy is unstamped.
                    --
                    -- CR 707.9's exceptions are folded into the snapshot, so
                    -- they are among the copy's own copiable values (CR 707.9b)
                    -- and survive CR 707.10f's token. A copy put onto the stack
                    -- has no previous copiable values for CR 707.9c to retain.
                    --
                    -- CR 707.10g: a copy of a double-faced spell has both
                    -- faces, so the other face's values are stamped too, for
                    -- Game.turnedObject to swap in
                    -- (data/scenarios/ertais-meddling's Delver of Secrets case,
                    -- double-major-copies-a-delver-of-secrets-spell-as-a-token-that-transforms).
                    --
                    -- A raised intensity is not among them:
                    -- docs/decisions/what-intensity-a-copy-of-a-spell-has.md.
                    except = Replacement.applyCopyExceptions (Resolution.source resolution) (Common.thisAbilitySource (Resolution.resolving resolution) gs) Nothing (fmap settled stated)
                    -- CR 707.9b: a starting loyalty of X is the copied spell's
                    -- X, which copies of the copy take too:
                    -- docs/decisions/what-loyalty-a-copy-of-ob-nixilis-the-adversarys-token-enters-with.md.
                    settled exception = case exception of
                      CopyException.SetLoyalty Loyalty.Variable -> CopyException.SetLoyalty (Loyalty.Literal (Maybe.fromMaybe 0 (Binding.amountOf Binding.variableX (Object.bindings obj))))
                      _ -> exception
                    stampCopiable = case kind of
                      StackObjectKind.Spell | Maybe.isJust (Game.lookupObject original gs) -> let copied = Event.liveCopiedToken original gs in Binding.setTurnedCopy (fmap except (TokenCopy.turned copied)) . Binding.setOwnCopy (except (TokenCopy.values copied))
                      -- An ARCHIVED spell's exceptions are re-folded over its
                      -- snapshot. Nothing observes it: no effect on a road to
                      -- the archive carries an exception.
                      StackObjectKind.Spell -> maybe id (\pc -> Binding.setTurnedCopy (fmap except (Binding.turnedCopyOf (Object.bindings obj))) . Binding.setOwnCopy (except pc)) (Game.copyStampOf obj)
                      StackObjectKind.ActivatedAbility -> id
                      StackObjectKind.TriggeredAbility -> id
                    -- CR 201.5's slot. A copy of an ABILITY keeps the
                    -- original's `self` (CR 707.10b); a copy of a SPELL is
                    -- itself the object its text is on. CR 602.2a's thisAbility
                    -- slot is re-stamped with the copy's id
                    -- (data/scenarios/copy/cr-707-10-a-copied-activated-ability-was-not-activated-so-no-mana-was-spent.json).
                    stampSelf copyId = case kind of
                      StackObjectKind.Spell -> Binding.setTriggerSource copyId
                      StackObjectKind.ActivatedAbility -> Binding.setThisAbility copyId
                      StackObjectKind.TriggeredAbility -> Binding.setThisAbility copyId
                    -- CR 607.5: the acquisition `obj` reads its choices by; an
                    -- archived original's own, as it left the stack.
                    acquired = maybe (Object.acquisition obj) (const (Game.acquisitionOf original gs)) (Game.lookupObject original gs)
                    -- The copy minted as `copyId` at `ts`, its target slots `aimed` over
                    -- the copied decisions.
                    copyObject copyId ts aimed =
                      -- CR 707.10: a copy of a spell is no card. Its choices
                      -- are the ones `obj` made under the acquisition it reads
                      -- them by, re-keyed for the copy's Own below
                      -- (data/scenarios/copy's Twincast case).
                      (Game.setSource copySource (Game.rekeyChoices acquired Acquisition.Own obj))
                        { -- CR 707.10 puts the copy ONTO THE STACK, so the zone is the
                          -- opcode's own rather than the copied object's.
                          Object.zone = Zone.Stack,
                          Object.owner = copier,
                          Object.enteredUnder = Just copier,
                          Object.timestamp = ts,
                          Object.damage = 0,
                          Object.damageBySource = Map.empty,
                          Object.counters = Map.empty,
                          Object.counterTimestamps = Map.empty,
                          Object.designations = Set.empty,
                          -- CR 701.37c's X rides the designation, so it is
                          -- zeroed with it.
                          Object.designationValues = Map.empty,
                          Object.storedResults = Map.empty,
                          Object.tracker = Map.empty,
                          Object.acquisition = Acquisition.Own,
                          -- CR 707.10 copies the alternative cost, but a copy
                          -- isn't CAST, so it keeps evoke's record and not
                          -- escape's. Object.castInstance comes over with it: a
                          -- copy lacking that instance (CR 707.2) arms nothing.
                          Object.castUsing = Keyword.copiedCastUsing (Object.castUsing obj),
                          -- CR 707.10: a copy isn't cast, so it was cast from
                          -- no zone
                          -- (data/scenarios/planechase/cr-707-10-a-double-major-copy-of-a-caldaia-blitzed-giant-gets-neither-haste-nor-sacrifice.json).
                          Object.castFrom = Nothing,
                          Object.castFromPileOf = Nothing,
                          -- CR 702.143c: a copy was neither a card nor cast
                          -- (CR 707.10), so it was not foretold.
                          Object.foretold = Nothing,
                          -- CR 707.2: a keyword another object granted the
                          -- spell (CR 400.7g) is no copiable value
                          -- (tannuk-steadfast-seconds-warp-is-not-copied-so-a-double-major-token-stays).
                          -- Object.spliced comes over: splicing is a choice
                          -- made while casting (CR 601.2b, 707.10; Everdream's
                          -- ruling, 2019-06-14;
                          -- cr-707-10-a-copy-of-a-spliced-spell-has-the-spliced-text).
                          Object.castGrants = [],
                          -- CR 707.2: nor is what the offer that cast the
                          -- spell says of its extra turns
                          -- (niv-mizzets-diary-s-copy-of-time-walk-copied-by-twincast-gives-the-extra-turn).
                          Object.extraTurnsWithheldFrom = Nothing,
                          -- CR 123.1: stickers are not copiable.
                          Object.stickers = Seq.empty,
                          -- CR 707.2: face-down status is not copied, though
                          -- the values it gives are, so a copy of a face-down
                          -- spell is a face-up nameless 2/2
                          -- (data/scenarios/double-major-copies-a-face-down-spell-as-a-face-up-nameless-two-two-token,
                          -- data/scenarios/ertais-meddling's face-down case).
                          Object.facing = Facing.FaceUp,
                          -- CR 400.7d's record of what PAID, which CR 707.10
                          -- does not carry across: it copies the objects used
                          -- to pay, and mana isn't one
                          -- (data/scenarios/copy/cr-707-10-a-copied-activated-ability-was-not-activated-so-no-mana-was-spent.json).
                          Object.manaSpent = Mana.Type.MkMana [],
                          -- CR 707.10: likewise the share of it spent on {X}
                          -- (data/scenarios/soul-burn's "sacrificing K'rrik"
                          -- case).
                          Object.manaSpentOnX = Nothing,
                          -- CR 601.2b's record of the Phyrexian symbols
                          -- announced for life: CR 702.150a asks about "the
                          -- player who cast it", and a copy isn't cast
                          -- (CR 707.10). `announcedX` IS carried: CR 707.10
                          -- names the value of X, and CR 107.3m reads it
                          -- without asking who cast it
                          -- (data/scenarios/copy/cr-707-10-702-150a-a-copy-of-a-compleated-planeswalker-spell-enters-with-printed-loyalty.json).
                          Object.phyrexianLifePaid = 0,
                          -- CR 707.10: a copy wasn't cast, so its casting
                          -- changed nobody's cards
                          -- (data/scenarios/toofers-controller-gains-card-advantage-from-a-copy-of-think-twice-alone.json).
                          Object.cardsOverCast = Map.empty,
                          -- CR 109.5's "you" is RE-STAMPED for the copy's
                          -- controller. Only the RESERVED slots need a write,
                          -- this one and `stampSelf`'s; every other binding is
                          -- a DECISION, which CR 707.10 copies verbatim.
                          --
                          -- CR 707.10d's and CR 707.10e's targets go over the
                          -- copied decisions where the effect chose them.
                          Object.bindings = Binding.setYou copier (stampSelf copyId (stampCopiable (Map.union aimed (Object.bindings obj))))
                        }
                    -- CR 707.10e: the copy as it would be put onto the stack,
                    -- in no zone's list, so legality is judged off the copy's
                    -- own characteristics (CR 707.2).
                    unminted board =
                      let (copyId, board1) = Game.freshObjectId board
                          (ts, _) = Game.freshTimestamp board1
                       in (copyId, board {GameState.objects = Map.insert copyId (copyObject copyId ts Map.empty) (GameState.objects board)})
                -- CR 707.10's answers, as the target maps to write: one EMPTY
                -- map where the copy keeps the copied decisions (CR 707.10c
                -- included, its offer below being a separate act), CR 707.10d's
                -- one map per candidate, in the order its controller chose, and
                -- CR 707.10e's single map. An empty LIST is how the latter two
                -- say "a copy isn't created". Each map is paired with whether a
                -- player chose its targets (BecameTarget.chosen): CR 707.10c's
                -- controller does, and CR 707.10e's between targets a
                -- replacement multiplied or where the effect's own choice named
                -- the target.
                planned <- each
                  (Monad.void (filter (\_ -> not (cantBeCopied original obj kind gs)) [1 .. copies]))
                  $ \() -> case targets of
                    CopyTargets.Copied -> pure [(Map.empty, False)]
                    CopyTargets.ChosenByController -> pure [(Map.empty, True)]
                    CopyTargets.ForEach candidates -> fmap (fmap (\retarget -> (retarget, False))) (Common.copyForEachTargets resolution copier original candidates)
                    CopyTargets.Stated newRef -> Common.copyStatedTargets resolution copier unminted newRef
                arranged <- additionalCopies copier original kind planned
                -- Ertai's Meddling's carrier, the card put onto the stack as
                -- the copy, read off the pre-effect `gs` and taken by the first
                -- copy the effect itself makes. This is copying
                -- (docs/decisions/ertais-meddling-returns-a-spell-by-copying-it.md),
                -- so the events below are a copy's and Twinning Staff adds a
                -- cardless one
                -- (data/scenarios/ertais-meddling/twinning-staff-adds-a-cardless-copy-to-ertais-meddlings-returned-spell).
                -- A carrier naming no card makes no copy.
                let carried = foldMap (take 1 . Slots.objectRefObjects resolution gs) carrierRef
                    carriers = if Maybe.isJust carrierRef && Foldable.null carried then [] else arranged
                    assign spare ((retarget, chose), additional) =
                      let (mine, rest) = if additional then (Nothing, spare) else (Maybe.listToMaybe spare, drop 1 spare)
                       in (rest, (original, put mine retarget chose additional))
                    put mine retarget chose additional = do
                      -- CR 707.10d / 707.10e with CR 115.7f: a target the
                      -- effect re-aims takes the replaced target's part of the
                      -- division (data/scenarios/divide's Precursor Golem
                      -- case). An answer handing out other parts keeps the
                      -- targets alone; no pool copier reaches that.
                      rebound <- Common.reaimDivisions copier original Map.empty (Object.bindings obj) retarget
                      let aimed = Maybe.fromMaybe (fmap Binding.toRecipients retarget) rebound
                      placed <- case mine of
                        Nothing -> do
                          gsNow <- State.get
                          let (copyId, gs1) = Game.freshObjectId gsNow
                              (ts, gs2) = Game.freshTimestamp gs1
                              copy = copyObject copyId ts aimed
                          State.put (Game.insertIntoZone Zone.Stack LibraryPosition.defaultValue copier copyId gs2 {GameState.objects = Map.insert copyId copy (GameState.objects gs2)})
                          pure (Just copyId)
                        -- The card itself moves onto the stack under the copier
                        -- (CR 400.7), then takes the copy's characteristics and
                        -- decisions. It stays a card: its Source, CR 108.3's
                        -- owner and its identity are the arrival's.
                        Just card -> do
                          moved <- Event.changeZoneEntering Settle.none card Zone.Stack LibraryPosition.defaultValue EntryRiders.defaultValue (Just copier)
                          gsMoved <- State.get
                          case filter ((== Zone.Stack) . Object.zone . snd) (Maybe.mapMaybe (\sid -> fmap ((,) sid) (Game.lookupObject sid gsMoved)) (Foldable.toList moved)) of
                            (sid, arrival) : _ -> do
                              let carriedCopy = (copyObject sid (Object.timestamp arrival) aimed) {Object.source = Object.source arrival, Object.identity = Object.identity arrival, Object.owner = Object.owner arrival}
                              let placedCopy = gsMoved {GameState.objects = Map.insert sid carriedCopy (GameState.objects gsMoved)}
                              -- CR 702.34a's exile-as-it-leaves rides the
                              -- copied cast record: a card returned after a
                              -- flashback cast is exiled again (Ertai's
                              -- Meddling's ruling). A cardless copy has no card
                              -- to exile.
                              State.put (Common.rearmStackExile sid (Event.copiedSnapshot sid placedCopy) carriedCopy placedCopy)
                              pure (Just sid)
                            [] -> pure Nothing
                      Traversable.for (Foldable.toList placed) $ \copyId -> do
                        Monad.when (kind == StackObjectKind.Spell) (State.modify' (Game.sharePaidExiles acquired original copyId))
                        -- CR 707.10c's chooser is the COPY's controller and not
                        -- the copying effect's (data/scenarios/copy's
                        -- cr-707-10-the-charlatan-s-copy-is-bob-s-and-bob-chooses-its).
                        -- An additional copy is offered it whatever the effect
                        -- says (Twinning Staff's ruling).
                        Monad.when (additional || targets == CopyTargets.ChosenByController) (Common.chooseNewTargetsFor False (Resolution.source resolution) copier copier copyId)
                        -- CR 115.1 / 707.10c: each target becomes a target of
                        -- the copy, and CR 702.21a's ward fires on it. EVERY
                        -- target, not only the re-chosen ones, since the copy
                        -- is itself a spell or ability (CR 707.10), so read
                        -- back off the board AFTER the re-target above.
                        --
                        -- CHOSEN only where a player decided them (`chose`), an
                        -- additional copy's offer included: Psychic Battle does
                        -- not see CR 707.10d's or 707.10e's fixed targets, nor
                        -- a copy whose effect offers no new targets, which ward
                        -- still does
                        -- (docs/decisions/which-targets-trigger-psychic-battle.md;
                        -- data/scenarios/psychic-battle's Precursor Golem
                        -- case).
                        gsCopied <- State.get
                        Event.becameTarget gsCopied copyId kind copier Nothing (chose || additional) (Slots.targetsOnStack copyId gsCopied)
                        -- CR 707.10: a SPELL's copy put onto the stack is not a
                        -- cast, but is what magecraft's "or copy" watches. An
                        -- ABILITY's is TriggerCondition.PutOntoStack's arrival
                        -- (data/scenarios/grip-of-chaos).
                        State.modify' . Event.recordEvent $
                          if kind == StackObjectKind.Spell
                            then GameEvent.SpellCopied (SpellWasCopied.MkSpellWasCopied copier copyId)
                            else GameEvent.AbilityPutOntoStack (AbilityPutOntoStack.MkAbilityPutOntoStack copier copyId False)
                        pure copyId
                pure (snd (Traversable.mapAccumL assign carried carriers))
          -- CR 405.3: the copies of several originals go on the stack in the
          -- order their controller chooses, first lowest (Display of Power's
          -- ruling), one question over every copy, so a second copy of one
          -- original may go between two of another. Copies of one original
          -- alone are already ordered above
          -- (data/scenarios/display-of-power-puts-its-copies-on-the-stack-in-the-order-their-controller-chooses).
          ordered <- if Set.size (Set.fromList (fmap fst planned)) > 1 then Common.askOrder (Resolution.resolving resolution) copier (Recipient.ToObject . fst) planned else pure planned
          fmap (made <>) (each ordered snd)
        -- The copies made, for a later instruction to name
        -- (data/scenarios/spinerock-tyrant).
        Common.bindObjects (Resolution.resolving resolution) mSlot minted

-- CR 707.10 of a chapter ability no stack holds (CR 715.2): each named card's
-- ability of that number, put onto the stack by each copier, its source the
-- card where it sits and its modes and targets chosen there (CR 603.3c-d).
-- Nothing triggered, so nothing records that it did. A card without the chapter
-- copies nothing (The Many Deeds of Belzenlok's ruling).
--
-- "This Saga" is a permanent (CR 109.2), so from a card that isn't one it names
-- nothing
-- (docs/decisions/what-this-saga-is-in-a-copy-of-an-exiled-cards-chapter.md).
copyChapter :: Resolution.Resolution -> CopyStackObject.CopyStackObject (GrantedAbility.GrantedAbility Card.Type.Card) -> Natural.Type.Natural -> Game.Type.Game ()
copyChapter resolution payload number = do
  gs <- State.get
  let measure = Quantity.evaluateFor (Slots.effectViewOf resolution gs) (Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)) gs (Resolution.resolving resolution) (Resolution.source resolution)
      copies = maybe 0 Integer.toIntSaturating (measure (CopyStackObject.quantity payload))
      chapters = do
        copier <- Common.apnapPlayersOf (CopyStackObject.copier payload) resolution gs
        card <- Slots.objectRefObjects resolution gs (CopyStackObject.ref payload)
        ability <- filter ((== Just number) . Saga.chapterOf) (PC.triggeredAbilities (Projection.project card gs))
        List.replicate copies (copier, card, ability)
  minted <- Traversable.for chapters $ \(copier, card, ability) -> do
    abilId <- State.state Game.freshObjectId
    now <- State.get
    TriggerPlacement.placeBorne card (Event.eventless copier card Map.empty ability now) {PendingTrigger.stackId = Just abilId}
    Monad.unless (Set.member card (GameState.battlefield now)) $
      State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.bindings = Map.insert Binding.triggerSource Binding.unfilled (Object.bindings o)}) abilId (GameState.objects g)})
    State.gets (\after -> filter (\oid -> Maybe.isJust (Game.lookupObject oid after)) [abilId])
  Common.bindObjects (Resolution.resolving resolution) (CopyStackObject.slot payload) (Foldable.concat minted)

-- CR 115.7d over each named spell or ability still on the stack, asked of each
-- player `chooser` names as the instruction begins (CR 608.2h), nobody where it
-- names none.
chooseNewTargets :: Resolution.Resolution -> ChooseNewTargets.ChooseNewTargets -> Game.Type.Game ()
chooseNewTargets resolution (ChooseNewTargets.MkChooseNewTargets ref chooser) = do
  gs <- State.get
  Foldable.for_ (Slots.playerRefPlayers resolution gs chooser) $ \who ->
    Monad.void $ Common.retargetEach (Common.chooseNewTargetsFor False (Resolution.source resolution) who) True resolution ref

-- CR 115.7a / 115.7b, with the stricter re-aim. `onto` and `barred` are read
-- once, against the resolving effect's own bindings.
--
-- A player picks the new target unless it is drawn at random or `onto` names it
-- rather than describing a kind to pick from, a Filter sweep, however many it
-- admits: one legal option is still picked
-- (docs/decisions/which-targets-trigger-psychic-battle.md).
changeTargets :: Resolution.Resolution -> ChangeTargets.ChangeTargets -> Game.Type.Game ()
changeTargets resolution (ChangeTargets.MkChangeTargets ref count onto barred selection) = do
  gs <- State.get
  let names r recipients = case recipients of
        RecipientRef.Players who -> Foldable.any (\x -> Foldable.elem x (Slots.playerRefPlayers resolution gs who)) (Recipient.playerOf r)
        RecipientRef.Permanents objects -> Foldable.any (\x -> Foldable.elem x (Slots.objectRefObjects resolution gs objects)) (Recipient.objectOf r)
      named r = Foldable.all (names r) onto && not (Foldable.any (names r) barred)
      describes recipients = case recipients of
        RecipientRef.Permanents (ObjectRef.EachMatching _) -> True
        _ -> False
      picked = selection == CardSelection.ByChoice && Foldable.all describes onto
  drew <- Common.retargetEach (Common.changeTargetsFor count named selection (Resolution.source resolution) (Resolution.controller resolution)) picked resolution ref
  -- One instruction's draws, however many objects they re-aimed.
  Monad.when (Foldable.or drew) (State.modify' (Event.recordAct PlayerAction.SelectTargetAtRandom (Resolution.controller resolution)))

-- CR 107.3a: each named object still on the stack takes its new X. A stated
-- quantity is read once, as the instruction begins (CR 608.2h), and a negative
-- one is CR 107.1b's 0; a multiple is of each object's own X as it is applied,
-- so two doublings make four times (Unbound Flourishing's ruling, 2019-06-14).
setX :: Resolution.Resolution -> SetX.SetX -> Game.Type.Game ()
setX resolution (SetX.MkSetX value ref) = do
  gs <- State.get
  let evaluated quantity = fmap Integer.toNaturalSaturating (Quantity.evaluateFor (Slots.effectViewOf resolution gs) (Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)) gs (Resolution.resolving resolution) (Resolution.source resolution) quantity)
      newX = case value of
        NewX.Becomes quantity -> const (evaluated quantity)
        NewX.Multiplied factor -> \obj -> Just (factor * Maybe.fromMaybe 0 (Binding.amountOf Binding.variableX (Object.bindings obj)))
      put obj = maybe obj (\n -> obj {Object.bindings = Map.insert Binding.variableX (Binding.toAmount n) (Object.bindings obj)}) (newX obj)
      onStack oid = Foldable.elem oid (TurnRegisters.stack (GameState.turn gs))
      named = filter onStack (Slots.objectRefObjects resolution gs ref)
  State.modify (\g -> g {GameState.objects = Foldable.foldl' (flip (Map.adjust put)) (GameState.objects g) named})

armDelayedTrigger :: Resolution.Resolution -> ArmDelayedTrigger.ArmDelayedTrigger (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
armDelayedTrigger resolution arm@(ArmDelayedTrigger.MkArmDelayedTrigger name onset duration _ boon) = do
  gs <- State.get
  -- CR 608.2h's last-known fallback is needed: the source can have left an
  -- opcode earlier in this same list. CR 603.7: a keyword has no card text to
  -- declare the far end in, so a name a minted ability arms resolves against
  -- CR 702's own roster instead; Parun.CardSpec keeps the two namespaces
  -- disjoint.
  case Foldable.asum [Projection.armedDelayedAbility (Resolution.resolving resolution) (Resolution.source resolution) arm gs, Keyword.mintedDelayedAbility name] of
    -- The dataflow lint catches a CARD's dangling name. A MINTED name has no
    -- such lint, so a forgotten roster row lands here and does nothing.
    Nothing -> pure ()
    Just ability ->
      -- CR 603.7d-f: the controller is the player who controlled the spell or
      -- ability AS IT RESOLVED, baked in now. A boon's holder replaces it
      -- (CR 114.2's reading); one naming no single seat arms nothing. Its
      -- source stays CR 603.7d's
      -- (docs/decisions/which-object-a-one-time-boons-damage-comes-from.md).
      -- The onset and the duration stay the arming text's, whose "you" is still
      -- the resolution's controller (the scenario "Loch Larent's boon makes the
      -- opponent's next creature spell enter tapped and stunned").
      --
      -- Binding.announcedTargets is left behind: it serves CR 601.2h's payment,
      -- and a copy given new targets (CR 707.10c) still carries the old group.
      --
      -- CR 603.7c's environment takes its RECIPIENTS from the map the
      -- instruction was handed rather than off the object: Effect.ForEach binds
      -- its member only there, a repeated mode's occurrence finds its own slots
      -- there under their printed names (CR 700.2d), and CR 608.2b has already
      -- dropped an illegal target from it. Every other field of a slot the
      -- object holds is kept. No test observes a name the object ALSO holds
      -- being overridden.
      --
      -- CR 609.7a: less every object the delayed ability never mentions
      -- (Referent.slotReferredTo), which would be a source it refers to
      -- (Common.referredToSources) while it waits and once it has triggered.
      -- What names no object stays, read or not.
      let declared = Projection.delayedReadBy (Resolution.resolving resolution) (Resolution.source resolution) gs
          mentioned slot binding = Foldable.null (Binding.referents (Map.singleton slot binding)) || Referent.slotReferredTo declared arm ability slot
          bound = maybe Map.empty Object.bindings (Game.lookupObject (Resolution.resolving resolution) gs)
          handedDown recipients binding = binding {Binding.Type.targets = if Set.null recipients then Nothing else Just recipients}
          captured =
            Map.filterWithKey mentioned . Map.delete Binding.announcedTargets . Map.filter (/= Binding.Type.empty) $
              Map.union (Map.intersectionWith handedDown (Resolution.legal resolution) bound) (Map.union bound (Map.map (\x -> handedDown x Binding.Type.empty) (Resolution.legal resolution)))
       in -- CR 603.7a's other end: the BOUNDARY, not a turn number, for one
          -- printed "on your next turn"; which turn that names is settled as
          -- that turn begins (Event.settleOnsets). CR 603.7b's stated duration:
          -- the OUTER Maybe is the card printing none; the inner one is
          -- Expiry.arm reporting that a printed one never STARTED (CR 611.2b).
          let (kind, holders) = case boon of
                Nothing -> (DelayedKind.Ordinary, Just (Resolution.controller resolution))
                Just (Boon.MkBoon ref uses) -> (DelayedKind.Boon uses, Common.oneSeat resolution gs ref)
              -- CR 113.2c / 707.9a: "this ability" is the one resolving, in
              -- what the entry can arm by name too.
              settling = Common.settlingThisAbility (Resolution.resolving resolution) gs
           in Foldable.for_ holders $ \holder ->
                State.put (Event.armDelayed kind (settling ability) (fmap settling declared) (Resolution.source resolution) (Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) gs (Resolution.source resolution)) (Just (Resolution.resolving resolution)) holder captured (Event.armOnset (Common.oneSeat resolution gs) (Resolution.source resolution) (Resolution.controller resolution) gs onset) (duration >>= \d -> Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) d gs) gs)

-- CR 603.2: the ability is chosen as the effect resolves, off the projection:
-- the printed, granted and keyword abilities, a mana ability included, which
-- with no event uses the stack (CR 605.5a). Two identical ones are one option.
triggerAbilityOf :: Resolution.Resolution -> TriggerAbilityOf.TriggerAbilityOf -> Game.Type.Game ()
triggerAbilityOf resolution (TriggerAbilityOf.MkTriggerAbilityOf ref which) = do
  bearers <- State.gets (\gs -> Slots.objectRefObjects resolution gs ref)
  let you = Resolution.controller resolution
      choose bearer = do
        gs <- State.get
        let entryFor ability = TriggerEntry.MkTriggerEntry (TriggerSource.OfObject bearer) ability {TriggeredAbility.name = Binding.asWritten (TriggeredAbility.name ability)}
            abilities = ListUtils.nubOrdOn entryFor (Trigger.abilitiesOf (Projection.project bearer gs))
        Foldable.for_ (NonEmpty.nonEmpty abilities) $ \offered -> do
          answer <- case offered of
            _ NonEmpty.:| [] -> pure 0
            _ -> Game.choose (Prompt.ChooseTriggeredAbility (Decide.deciderFor you gs) you (Resolution.source resolution) (fmap entryFor offered))
          let chosen = Maybe.fromMaybe (NonEmpty.head offered) (Maybe.listToMaybe (List.genericDrop answer abilities))
          State.modify' (Event.force you bearer Map.empty chosen)
  Foldable.for_ bearers $ \bearer -> case which of
    TriggerChoice.Chosen -> choose bearer
    TriggerChoice.SelfAttacks -> State.modify' (Event.forceSelfAttacks you bearer)

replace :: Resolution.Resolution -> Replace.Replace Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
replace resolution (Replace.MkReplace duration uses origin condition printed) =
  -- CR 614.3 / 615.3: install the floating replacement. CR 113.7: the SOURCE
  -- with the timestamp is the row's CR 614.5 identity. CR 614.15: the ORIGIN
  -- travels with the row rather than being re-derived.
  --
  -- One row for each recipient a damage row's slot names, and none where it
  -- names nobody (CR 608.2b).
  State.modify' $ \before -> (\install -> Foldable.foldl' install before (Common.bakeRowRecipient resolution before printed)) $ \gs re ->
    let context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
     in case Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) duration gs of
          -- CR 611.2b: the duration never started.
          Nothing -> gs
          Just expiry ->
            let (ts, gs1) = Game.freshTimestamp gs
                active =
                  ActiveReplacement.MkActiveReplacement
                    { -- CR 601.2c / 608.2b: "target player" is the player this
                      -- resolution's slot names now, BAKED for `controller`'s
                      -- reason below.
                      ActiveReplacement.effect = bakeAmount (Quantity.evaluateFor (Slots.effectViewOf resolution gs) context gs (Resolution.resolving resolution) (Resolution.source resolution)) (Common.bakeRowPlayers (Filter.slotPlayers context) (Functor.runIdentity (Slots.overRelations (pure . Common.bakeRelation (Filter.slotPlayers context)) re))),
                      ActiveReplacement.source = Resolution.source resolution,
                      -- CR 109.5: BAKED now, since the source is a spell
                      -- CR 608.2n is about to put in a graveyard, leaving no
                      -- controller to project.
                      ActiveReplacement.controller = Resolution.controller resolution,
                      ActiveReplacement.timestamp = ts,
                      ActiveReplacement.expiry = expiry,
                      ActiveReplacement.uses = uses,
                      ActiveReplacement.origin = origin,
                      ActiveReplacement.spellExile = Nothing,
                      -- CR 614.1: the clause's printed "if" is asked as the
                      -- event would happen, never latched here.
                      ActiveReplacement.condition = condition,
                      ActiveReplacement.rider = Nothing,
                      -- The resolution's slot bindings, captured because the
                      -- resolution and its object are about to end. The row's
                      -- `condition` is asked against these too
                      -- (Replacement.collect).
                      --
                      -- NARROWED to the slots THIS ROW and its clause name:
                      -- referredToSources reads this map as CR 609.7a's objects
                      -- referred to by an effect waiting to apply, and a slot
                      -- an unrelated earlier effect bound is not one.
                      --
                      -- Players too, which a rewrite's "any target" names
                      -- (CR 115.4).
                      ActiveReplacement.slots =
                        Map.restrictKeys
                          (Map.unionWith (<>) (fmap (Set.map Recipient.ToObject) (Filter.slotObjects context)) (fmap (Set.map Recipient.ToPlayer) (Filter.slotPlayers context)))
                          (Map.keysSet (Slots.replacementRowSlots re) <> foldMap (Map.keysSet . Slots.conditionSlots) condition),
                      -- CR 608.2h, naming this resolution as the shield's
                      -- creator, which a delayed ability it arms compares
                      -- (CR 603.7).
                      ActiveReplacement.choices = (SourceContext.choicesOf (Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) gs (Resolution.source resolution)) (Resolution.source resolution) gs) {SourceChoices.resolution = Just (Resolution.resolving resolution)}
                    }
             in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.replacements = active : StoredEffects.replacements (GameState.stored gs1)}}

-- CR 608.2h / 611.2d: a row's number is determined once, as this resolution
-- installs the row; one that cannot be determined is left standing. A slot it
-- names dies with the resolution
-- (power-leak-still-prevents-when-the-aura-has-left,
-- aladdins-lamp-keeps-its-x-after-it-has-left). An entry row's counter count is
-- settled likewise, reading the spell rather than the permanent
-- (docs/decisions/whose-mana-value-runadis-x-reads.md), and the board before
-- the entry
-- (torgal-a-fine-hound-counts-dogs-and-wolves-as-its-trigger-resolves).
bakeAmount :: (Quantity.Type.Quantity -> Maybe Integer) -> ReplacementEffect.ReplacementEffect card ability effect -> ReplacementEffect.ReplacementEffect card ability effect
bakeAmount evaluate re =
  let settled = fmap Quantity.Type.Literal . evaluate
   in case re of
        ReplacementEffect.DamageR damage@DamageR.MkDamageR {DamageR.rewrite = DamageRewrite.PreventUpTo span_ least quantity}
          | Just literal <- settled quantity ->
              ReplacementEffect.DamageR damage {DamageR.rewrite = DamageRewrite.PreventUpTo span_ least literal}
        ReplacementEffect.DamageR damage@DamageR.MkDamageR {DamageR.rewrite = DamageRewrite.Scale (Scaling.AddMore quantity)}
          | Just literal <- settled quantity ->
              ReplacementEffect.DamageR damage {DamageR.rewrite = DamageRewrite.Scale (Scaling.AddMore literal)}
        ReplacementEffect.DrawR draw@DrawR.MkDrawR {DrawR.rewrite = DrawRewrite.KeepOneOfTopThenDraw keep}
          | Just literal <- traverse settled keep ->
              ReplacementEffect.DrawR draw {DrawR.rewrite = DrawRewrite.KeepOneOfTopThenDraw literal}
        ReplacementEffect.EntryR entry@EntryR.MkEntryR {EntryR.rewrite = EntryRewrite.WithCounters (WithCounters.MkWithCounters counters)} ->
          ReplacementEffect.EntryR entry {EntryR.rewrite = EntryRewrite.WithCounters (WithCounters.MkWithCounters (fmap (\quantity -> Maybe.fromMaybe quantity (settled quantity)) counters))}
        _ -> re

-- CR 116.2c: store the offer, its environment baked, for Action.MakeLaterPayment.
-- From `legal`: a target CR 608.2b dropped gets nothing from a payment either.
-- A payer the reference names nobody for, or several, leaves no offer.
laterPayment :: Resolution.Resolution -> LaterPayment.LaterPayment (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
laterPayment resolution (LaterPayment.MkLaterPayment duration cost payer effects uses) =
  State.modify' $ \gs -> Maybe.fromMaybe gs $ do
    who <- case Slots.playerRefPlayers resolution gs payer of
      [one] -> Just one
      _ -> Nothing
    -- Nothing where CR 611.2b's duration never started.
    expiry <- Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) duration gs
    let (createdAt, g1) = Game.freshTimestamp gs
        row =
          ActiveLaterPayment.MkActiveLaterPayment
            { ActiveLaterPayment.cost = cost,
              ActiveLaterPayment.payoff =
                PreventionRider.MkPreventionRider
                  { PreventionRider.effects = effects,
                    PreventionRider.targets = Resolution.legal resolution,
                    PreventionRider.controller = who,
                    PreventionRider.source = Resolution.source resolution,
                    PreventionRider.kind = Common.onStackKind (Resolution.resolving resolution) gs,
                    PreventionRider.obligation = RiderObligation.Mandatory,
                    PreventionRider.eachSource = False
                  },
              ActiveLaterPayment.createdAt = createdAt,
              ActiveLaterPayment.expiry = expiry,
              ActiveLaterPayment.uses = uses
            }
    pure g1 {GameState.stored = (GameState.stored g1) {StoredEffects.laterPayments = StoredEffects.laterPayments (GameState.stored g1) <> [row]}}

preventNextDamage :: Resolution.Resolution -> PreventNextDamage.PreventNextDamage (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
preventNextDamage resolution (PreventNextDamage.MkPreventNextDamage duration kind ref whatRecipient whoRecipient sourceFilter printedSource quantity riderEffects) = do
  -- CR 615.3 / 615.7: install a floating prevention shield. Through
  -- Damage.watchedRecipient, so a permanent that can be dealt no damage now is
  -- shielded if it can be later.
  --
  -- ONE ROW PER NAMED RECIPIENT (CR 615.11), but ONE ROW ALTOGETHER for a card
  -- that DESCRIBES its recipients: CR 615.7's plain shield, one countdown
  -- whatever it is around. A card writing both is read as the description
  -- alone, since a second row would be a second shield the card never printed.
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      describedRecipient = (whatRecipient, whoRecipient)
      described = Maybe.isJust whatRecipient || Maybe.isJust whoRecipient
      recipients = Maybe.mapMaybe (Damage.watchedRecipient gs) (foldMap (Common.objectRefRecipients resolution gs) ref)
      rows = if described then [Nothing] else fmap Just recipients
      -- CR 615.5: the additional effect, BAKED with this resolution's legal
      -- targets and CR 109.5's "you".
      rider = Common.preventionRider resolution (Common.onStackKind (Resolution.resolving resolution) gs) RiderObligation.Mandatory riderEffects
      -- Read once per row, so a named row is handed its recipient's part of
      -- CR 601.2d's division (Quantity.Share). A target CR 608.2b found illegal
      -- has no row, so its part shields nobody (data/scenarios/divide's Remedy
      -- case). An unevaluable amount installs no row.
      amountOf row = Quantity.evaluateFor viewOf (maybe context (\recipient -> context {Filter.shares = Binding.sharesOf recipient (Slots.slotBindings (Resolution.resolving resolution) gs)}) row) gs (Resolution.resolving resolution) (Resolution.source resolution) quantity
      -- CR 615.7: a shield of 0 can prevent nothing, so none is installed --
      -- and CR 609.7a's choice isn't raised when no row is. A DESCRIBED shield
      -- always has its one row, its recipients being read at the damage event.
      shields = do
        row <- rows
        Just n <- [amountOf row]
        Monad.guard (n > 0)
        pure (row, Integer.toNaturalSaturating n)
  Monad.unless (Foldable.null shields) $ do
    -- CR 609.7a: the choice is made ONCE, and every shield this resolution
    -- installs watches the object it landed on.
    sourceChoice <- Common.chooseDamageSource (Resolution.controller resolution) (Resolution.resolving resolution) context gs sourceFilter
    case (sourceFilter, sourceChoice) of
      -- CR 609.7a's pool was empty, so no row is installed: stricter than
      -- printed, where a row watching every source would be weaker.
      (Just _, Nothing) -> pure ()
      _ ->
        State.modify' $ \g0 ->
          Foldable.foldl' (\g (row, amount) -> Common.installDamageRow resolution (Filter.slotObjects context) duration kind (DamageRewrite.PreventNext amount) False Uses.Unlimited rider printedSource describedRecipient g (row, sourceChoice)) g0 shields

preventAllDamage :: Resolution.Resolution -> PreventAllDamage.PreventAllDamage (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
preventAllDamage resolution (PreventAllDamage.MkPreventAllDamage duration kind ref whatRecipient whoRecipient direction sourceFilter printedSource riderEffects riderObligation) = do
  -- CR 615.1 / 615.3: one floating shield per object the ref names, ended by
  -- the duration alone.
  --
  -- ONE ROW ALTOGETHER for a card that DESCRIBES its recipients: CR 611.2c
  -- leaves that set live, so the row carries the predicate and Replacement
  -- re-asks it at each damage event. A card writing both conjoins them: a
  -- DealtTo ref bakes one row per named recipient, each also re-asking the
  -- description; beside DealtBy the ref names the SOURCE and the description
  -- the recipients.
  gs <- State.get
  let named = foldMap (Common.objectRefRecipients resolution gs) ref
      -- Through effectContext and NOT Filter.contextFor, so CR 609.7a's
      -- candidates are narrowed against this resolution's own slot bindings and
      -- "you".
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      recipients = Maybe.mapMaybe (Damage.watchedRecipient gs) named
      -- One per named recipient, and one row naming nobody for a shield whose
      -- card names none: a described one, or one whose Nothing recipient is
      -- "every recipient". The `ref` tells that apart from CR 608.2b's gone
      -- target, which installs nothing.
      rows = maybe [Nothing] (const (fmap Just recipients)) ref
      -- CR 615.5's additional effect. "This way" is what THIS application
      -- prevented, which Prevention.amounts carries.
      rider = Common.preventionRider resolution (Common.onStackKind (Resolution.resolving resolution) gs) riderObligation riderEffects
  case direction of
    -- A DealtBy row watches CR 120.1's source, always an OBJECT, so a player
    -- the ref named drops out. A card describing no recipient names none on the
    -- row, so damage to a PLAYER is prevented too.
    --
    -- The source here is CR 601.2c's TARGET, so CR 609.7a's chosenSource field
    -- is not read: a card writing both would be naming two sources. It gets the
    -- trivial predicate beside the id, CR 615.9's recheck being of a CHOSEN
    -- source's printed properties.
    --
    -- The DESCRIBED recipient conjoins on the row.
    DamageDirection.DealtBy ->
      State.modify' $ \g0 -> Foldable.foldl' (Common.installDamageRow resolution (Filter.slotObjects context) duration kind DamageRewrite.PreventAll False Uses.Unlimited rider printedSource (whatRecipient, Nothing)) g0 (fmap (\oid -> (Nothing, Just (Filter.Type.And [], oid))) (Maybe.mapMaybe Recipient.objectOf named))
    DamageDirection.DealtTo ->
      -- No row is CR 608.2b's gone target, so CR 609.7a's choice, which exists
      -- only to be baked into a row, is not raised either.
      Monad.unless (Foldable.null rows) $ do
        -- CR 609.7a: the choice is made ONCE, and every shield this resolution
        -- installs watches the object it landed on.
        sourceChoice <- Common.chooseDamageSource (Resolution.controller resolution) (Resolution.resolving resolution) context gs sourceFilter
        case (sourceFilter, sourceChoice) of
          -- CR 609.7a's pool was empty, so no row is installed: stricter than
          -- printed, where a row watching every source would be weaker.
          (Just _, Nothing) -> pure ()
          _ -> State.modify' $ \g0 -> Foldable.foldl' (Common.installDamageRow resolution (Filter.slotObjects context) duration kind DamageRewrite.PreventAll False Uses.Unlimited rider printedSource (whatRecipient, whoRecipient)) g0 (fmap (\recipient -> (recipient, sourceChoice)) rows)

nextDamageInstance :: Resolution.Resolution -> NextDamageInstance.NextDamageInstance (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
nextDamageInstance resolution (NextDamageInstance.MkNextDamageInstance duration kind ref whatRecipient whoRecipient direction sourceFilter printedSource riderEffects outcome) = do
  -- CR 615.8: install a shield over ONE instance of damage from one source,
  -- chosen, targeted or described (CR 609.7b). The rewrite covers the whole
  -- event, never CR 615.7's countdown, and Uses.Once (CR 614.3) makes it the
  -- NEXT instance.
  --
  -- CR 609.7b: a use is spent by Replacement.spendPrevented, once the batch is
  -- settled, and only where the shield actually prevented some damage
  -- (forcefield-is-not-used-up-by-a-hit-it-prevents-none-of).
  --
  -- ONE ROW PER NAMED OBJECT, and ONE ROW ALTOGETHER for a card describing its
  -- recipients, read live at the damage event (CR 611.2c), so its one use is
  -- spent by the first instance to any. A card writing both is read as the
  -- description alone.
  gs <- State.get
  let context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      named = foldMap (Common.objectRefRecipients resolution gs) ref
      describedRecipient = (whatRecipient, whoRecipient)
      described = Maybe.isJust whatRecipient || Maybe.isJust whoRecipient
      -- The recipient each DealtTo row bakes: nobody for a described shield.
      rows = if described then [Nothing] else fmap Just (Maybe.mapMaybe (Damage.watchedRecipient gs) named)
      -- CR 615.5's additional effect, run as part of the prevention rather than
      -- put on the stack.
      rider = Common.preventionRider resolution (Common.onStackKind (Resolution.resolving resolution) gs) RiderObligation.Mandatory riderEffects
      rewrite = case outcome of
        NextDamageOutcome.Prevented -> DamageRewrite.PreventAll
        -- CR 615.1's partial prevention of the one instance.
        NextDamageOutcome.PreventedAllBut surviving -> DamageRewrite.PreventAllBut surviving
        NextDamageOutcome.PreventedHalf rounding -> DamageRewrite.PreventHalf rounding
        NextDamageOutcome.AlsoToSourceController -> DamageRewrite.AlsoToSourceController
        NextDamageOutcome.Multiplied times -> DamageRewrite.Scale (Scaling.Multiply times)
      install shields = State.modify' (\g0 -> Foldable.foldl' (Common.installDamageRow resolution (Filter.slotObjects context) duration kind rewrite False Uses.Once rider printedSource describedRecipient) g0 shields)
  case direction of
    -- The ref names CR 120.1's source, always an object, so CR 609.7a's choice
    -- is not asked and the id gets the trivial predicate. The recipient
    -- description is conjoined onto each row. A gone target names nothing, so
    -- nothing is installed (CR 608.2b).
    DamageDirection.DealtBy ->
      install (fmap (\oid -> (Nothing, Just (Filter.Type.And [], oid))) (Maybe.mapMaybe Recipient.objectOf named))
    -- No row is CR 608.2b's gone target, so CR 609.7a's choice, which exists
    -- only to be baked into a row, is not raised either.
    DamageDirection.DealtTo ->
      Monad.unless (Foldable.null rows) $ do
        -- CR 609.7a: the choice is made ONCE. A shield naming its source by
        -- CR 609.7b's properties instead asks no one.
        sourceChoice <- Common.chooseDamageSource (Resolution.controller resolution) (Resolution.resolving resolution) context gs sourceFilter
        case (sourceFilter, sourceChoice) of
          -- CR 609.7a's pool was empty, so no row is installed: stricter than
          -- printed, where a row watching every source would be weaker.
          (Just _, Nothing) -> pure ()
          _ -> install (fmap (\recipient -> (recipient, sourceChoice)) rows)

redirectDamage :: Resolution.Resolution -> RedirectDamage.RedirectDamage -> Game.Type.Game ()
redirectDamage resolution (RedirectDamage.MkRedirectDamage duration kind amount srcRef whatRecipient whoRecipient destRef sourceFilter uses whatSource direction optional) = do
  -- CR 614.9: install a floating redirection effect. BOTH sides are baked here,
  -- each recipient through Damage.watchedRecipient. The rule's own guard is
  -- re-asked at redirect time, in Event.apply, since the destination can leave.
  --
  -- ONE ROW PER NAMED RECIPIENT, and ONE ROW ALTOGETHER for a card that
  -- DESCRIBES its recipients: one countdown read live at each damage event
  -- (CR 611.2c). A card writing both is read as the description alone.
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      namedOf = Common.objectRefRecipients resolution gs
      recipientsOf = Maybe.mapMaybe (Damage.watchedRecipient gs) . namedOf
      -- Through effectContext and NOT Filter.contextFor, so CR 609.7a's
      -- candidates are narrowed against this resolution's own slot bindings and
      -- "you".
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      describedRecipient = (whatRecipient, whoRecipient)
      described = Maybe.isJust whatRecipient || Maybe.isJust whoRecipient
      redirected = foldMap recipientsOf srcRef
      rows = if described then [Nothing] else fmap Just redirected
      -- CR 615.7's counted shape, its amount evaluated ONCE as the effect is
      -- created; Nothing is an uncounted "all". A redirection of 0 can move
      -- nothing, so none is installed, nor for an unevaluable amount.
      rewriteTo dest = case amount of
        Nothing -> Just (DamageRewrite.Redirect dest)
        Just quantity -> case Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity of
          Just n | n > 0 -> Just (DamageRewrite.RedirectNext (Integer.toNaturalSaturating n) dest)
          _ -> Nothing
  -- EXACTLY ONE destination (CR 614.9). None means CR 608.2b's target is
  -- already gone, so no row is installed. A controller is read at the event
  -- instead.
  let destinations = case destRef of
        RedirectDestination.Fixed ref -> fmap RedirectDestination.Fixed (recipientsOf ref)
        RedirectDestination.ControllerOf direction' -> [RedirectDestination.ControllerOf direction']
      install rewrite = State.modify' . flip (Foldable.foldl' (Common.installDamageRow resolution (Filter.slotObjects context) duration kind rewrite optional uses Nothing whatSource describedRecipient))
  case (direction, fmap rewriteTo destinations) of
    -- `from` names CR 120.1's SOURCE, so each row bakes that id beside the
    -- recipient description, with the trivial predicate and CR 609.7a's choice
    -- not asked. A gone target names nothing, so nothing is installed
    -- (CR 608.2b).
    (DamageDirection.DealtBy, [Just rewrite]) ->
      install rewrite (fmap (\oid -> (Nothing, Just (Filter.Type.And [], oid))) (foldMap (Maybe.mapMaybe Recipient.objectOf . namedOf) srcRef))
    (DamageDirection.DealtTo, [Just rewrite]) ->
      -- No recipient to redirect FROM is CR 608.2b's gone target, so
      -- CR 609.7a's choice, which exists only to be baked into a row, is not
      -- raised either.
      Monad.unless (Foldable.null rows) $ do
        -- CR 609.7a: the choice is made ONCE, and every row this resolution
        -- installs watches the object it landed on.
        sourceChoice <- Common.chooseDamageSource (Resolution.controller resolution) (Resolution.resolving resolution) context gs sourceFilter
        case (sourceFilter, sourceChoice) of
          -- CR 609.7a's pool was empty, so no row is installed: stricter than
          -- printed, where a row watching every source would be weaker.
          (Just _, Nothing) -> pure ()
          _ -> install rewrite (fmap (\recipient -> (recipient, sourceChoice)) rows)
    _ -> pure ()

skipPhase :: Resolution.Resolution -> SkipPhase.SkipPhase -> Game.Type.Game ()
skipPhase resolution (SkipPhase.MkSkipPhase ref selector uses duration count) = do
  -- CR 614.1b: "skip" is a replacement effect, installed floating because a
  -- sorcery's skip outlives the sorcery (CR 614.3). CR 614.10a: `count` rows
  -- for each named player, never merged; Replacement.consume spends the one it
  -- applied. The count is read ONCE, and one that cannot be evaluated makes no
  -- rows (CR 107.2).
  --
  -- "Next" is Uses.Once under Duration.Indefinite (CR 614.10a); "all combat
  -- phases of their next turn" is Uses.Unlimited under a window that
  -- Replacement.collect holds back until that turn (Expiry.begun).
  --
  -- CR 805.8: under the shared team turns option one effect naming several
  -- players on a team skips that team's step once, so the team's first named
  -- player takes the one row. Replacement.applies matches it for the team.
  gs <- State.get
  let viewOf = Slots.effectViewOf resolution gs
      context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
      rows = Integer.toNaturalSaturating (Maybe.fromMaybe 0 (Quantity.evaluateFor viewOf context gs (Resolution.resolving resolution) (Resolution.source resolution) count))
      named = Foldable.foldl' (\kept pid -> if Foldable.any (Turn.sharesTurn gs pid) kept then kept else kept <> [pid]) [] (Slots.playerRefPlayers resolution gs ref)
      install pid g = case Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) duration g of
        Nothing -> g
        Just expiry ->
          let (ts, g1) = Game.freshTimestamp g
              active =
                ActiveReplacement.MkActiveReplacement
                  { ActiveReplacement.effect =
                      ReplacementEffect.PhaseR
                        PhaseR.MkPhaseR
                          { PhaseR.phases =
                              PhasePattern.MkPhasePattern
                                { PhasePattern.whichPhase = selector,
                                  -- The player the resolution named, baked now.
                                  -- Card data cannot name one.
                                  PhasePattern.whosePhase = ControllerRelation.Among (Set.singleton pid)
                                },
                            PhaseR.rewrite = PhaseRewrite.Skip
                          },
                    ActiveReplacement.source = Resolution.source resolution,
                    -- CR 109.5: the resolution's controller, not `pid`. Nothing
                    -- reads this.
                    ActiveReplacement.controller = Resolution.controller resolution,
                    ActiveReplacement.timestamp = ts,
                    ActiveReplacement.expiry = expiry,
                    ActiveReplacement.uses = uses,
                    ActiveReplacement.origin = ReplacementOrigin.Other,
                    ActiveReplacement.spellExile = Nothing,
                    -- CR 614.10a's skip states no clause.
                    ActiveReplacement.condition = Nothing,
                    ActiveReplacement.rider = Nothing,
                    ActiveReplacement.slots = Map.empty,
                    -- CR 608.2h; a PhaseR reads none.
                    ActiveReplacement.choices = SourceContext.choicesOf (Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) g (Resolution.source resolution)) (Resolution.source resolution) g
                  }
           in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.replacements = active : StoredEffects.replacements (GameState.stored g1)}}
  State.modify' (\g -> Foldable.foldl' (flip install) g (Foldable.concatMap (List.genericReplicate rows) named))

affectPlayers :: Resolution.Resolution -> AffectPlayers.AffectPlayers -> Game.Type.Game ()
affectPlayers resolution (AffectPlayers.MkAffectPlayers duration affected playerEffect) =
  -- CR 611.1 / 613.11: install the stored player effect. CR 109.5: the
  -- CONTROLLER is baked in now. A SCOPED set is not baked but re-resolved on
  -- every read (CR 611.2c). A NAMED or AllBut set is, the bindings that answer
  -- a target slot (CR 601.2c) being gone once this resolution is over; an
  -- unfilled or illegal slot stores nothing (CR 608.2b).
  --
  -- Unprinted: an AllBut reference naming several seats, which would need them
  -- baked as one set rather than one row each, since
  -- Parun.Engine.PlayerEffect.applies reads every row alone.
  -- Parun.EffectLintSpec's "no card excepts several seats from a stored player
  -- effect" keeps it out of card data.
  State.modify' $ \gs ->
    let baked = case affected of
          AffectedPlayers.Scoped scope -> [AffectedPlayers.Scoped (Plane.teamScope (Resolution.source resolution) gs scope)]
          -- Through playerRefPlayers, so CR 608.2b's empty answer is included,
          -- and an object's owner is read off CR 608.2h's last-known record.
          AffectedPlayers.Named ref ->
            fmap AffectedPlayers.Named (Slots.playerRefPlayers resolution gs ref)
          AffectedPlayers.AllBut ref ->
            fmap AffectedPlayers.AllBut (Slots.playerRefPlayers resolution gs ref)
        -- CR 601.2c / 608.2b: a zone reference inside the payload reads this
        -- resolution's bindings, so it is baked here too. A slot naming nobody
        -- is left standing and reads as naming nobody, rather than falling back
        -- to some other seat.
        --
        -- An object's controller or owner is fixed NOW, as the seat it names at
        -- resolution (CR 608.2h), not baked to the object: only a CR 611.2b
        -- condition is re-checked later. No card in data/cards/ puts any of
        -- these references in a player effect.
        atResolution ref = case ref of
          PlayerRef.HolderOfBound {} -> seatNow ref
          _ -> Quantity.bakePlayerRef (Binding.playersIn (Resolution.legal resolution)) Map.empty ref
        seatNow ref = case Slots.playerRefPlayers resolution gs ref of
          [pid] -> PlayerRef.Specific pid
          _ -> ref
        -- CR 702.16k / 608.2h: a player a Filter names by its slot is fixed
        -- likewise. So is the source's chosen player
        -- (guardian-archon-gives-you-and-a-permanent-protection-from-the-chosen-opponent),
        -- and a number a slot holds (Filter.boundOperand), a bound object's
        -- measure read through effectContext's CR 608.2h last-known reader.
        chosenPlayer = Game.firstChosenPlayer =<< Game.choiceWithLastKnown Chosen.Players (Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) gs (Resolution.source resolution)) (Resolution.source resolution) gs
        withPlayers = Functor.runIdentity (Children.playerEffectChildren Children.playerEffectLeaves {Children.playerFilter = Functor.Identity . Keyword.withChosenPlayer chosenPlayer . Filter.bakeBound (Binding.playersIn (Resolution.legal resolution)) Map.empty Map.empty (Filter.boundOperand context)} (PlayerEffect.mapPlayerRefs atResolution playerEffect))
        -- CR 608.2h / 611.2d: a number the stored effect counts with is
        -- determined once, now, since it may read tallies that die with this
        -- resolution. One that cannot be determined is left standing.
        context = Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)
        settle quantity = maybe quantity Quantity.Type.Literal (Quantity.evaluateFor (Slots.effectViewOf resolution gs) context gs (Resolution.resolving resolution) (Resolution.source resolution) quantity)
        -- So is where a cast limit counted from now starts.
        withAmounts = PlayerEffect.startCastCount gs (Functor.runIdentity (PlayerEffect.overResolutionQuantities (pure . settle) withPlayers))
        -- CR 601.2c / 608.2b: a DamagePattern's `boundRecipient` names a slot
        -- that dies with this resolution, so the recipient is written into
        -- `whichRecipient` here.
        --
        -- Through the LIST applicative: a slot naming several recipients stores
        -- one effect apiece, one naming none stores nothing (CR 608.2b), and a
        -- pattern naming no slot yields exactly one effect, unchanged.
        bakedEffects = PlayerEffect.overDamagePatterns (Common.bakeDamagePatternRecipient resolution gs) withAmounts
        -- A player each affected one waits on is read from that one's own seat
        -- and fixed now
        -- (docs/decisions/which-neighbors-team-up-waits-on.md).
        awaiting scope = case scope of
          AffectedPlayers.Named pid -> PlayerEffect.fixAwaited (Slots.playerRefPlayers resolution {Resolution.controller = pid} gs)
          _ -> id
        -- CR 611.2b: a duration that never started stores nothing. A window
        -- naming "that player" (Expiry.perSeat) is one window per affected
        -- player, each its own row over that one seat, since each has a
        -- different next turn; so the set is fixed as the effect begins.
        armed = case Expiry.perSeat duration of
          Nothing -> do
            expiry <- Maybe.maybeToList (Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) duration gs)
            scope <- baked
            pure (scope, expiry)
          Just seated ->
            do
              pid <- Game.stillPlaying gs
              Monad.guard (Foldable.any (PlayerEffect.applies (Resolution.source resolution) pid (Resolution.controller resolution) gs) baked)
              expiry <- Maybe.maybeToList (Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) (seated pid) gs)
              pure (AffectedPlayers.Named pid, expiry)
        install g ((scope, expiry), bakedEffect) =
          let (ts, g1) = Game.freshTimestamp g
              active =
                ActivePlayerEffect.MkActivePlayerEffect
                  { ActivePlayerEffect.source = Resolution.source resolution,
                    ActivePlayerEffect.controller = Resolution.controller resolution,
                    -- CR 608.2h: the choices made so far, determined once as
                    -- the effect begins.
                    ActivePlayerEffect.choices = SourceContext.choicesOf (Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) gs (Resolution.source resolution)) (Resolution.source resolution) gs,
                    ActivePlayerEffect.timestamp = ts,
                    ActivePlayerEffect.began = Bookkeeping.nextEventGroup (GameState.bookkeeping gs),
                    ActivePlayerEffect.expiry = expiry,
                    ActivePlayerEffect.scope = scope,
                    ActivePlayerEffect.effect = awaiting scope bakedEffect,
                    ActivePlayerEffect.ability = Slots.resolvingAbilityName (Resolution.resolving resolution) gs,
                    -- The slots the effect's Filters name, captured now since
                    -- the bindings end with the resolution (CR 601.2c, 608.2b).
                    -- A slot this resolution left unbound is filled later, by
                    -- the cast that uses a grant beside it
                    -- (Parun.Engine.Cast.bindUser).
                    ActivePlayerEffect.slots = Map.restrictKeys (Filter.slotObjects context) (Map.keysSet (Slots.playerEffectFilterSlots bakedEffect))
                  }
           in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.playerEffects = active : StoredEffects.playerEffects (GameState.stored g1)}}
     in Foldable.foldl' install gs ((,) <$> armed <*> bakedEffects)

requireBlock :: Resolution.Resolution -> RequireBlock.RequireBlock -> Game.Type.Game ()
requireBlock resolution (RequireBlock.MkRequireBlock duration blockerRef attackerRef arity) =
  -- CR 509.1c / 613.11: store one row per (blocker, attacker) pair the two
  -- sides name. A Named side is enumerated ONCE (CR 608.2f); an illegal slot on
  -- either side (CR 608.2b) stores nothing
  -- (docs/decisions/whether-a-creature-must-block-an-illegal-target.md). A
  -- Matching class is one row, its bound players baked now, since CR 611.2c
  -- keeps a requirement on a declaration dynamic. An absent attacker is one row
  -- naming none.
  State.modify' $ \gs -> case Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) duration gs of
    -- CR 611.2b: the duration never started.
    Nothing -> gs
    Just expiry ->
      let restricted side = case side of
            RestrictedCreatures.Named ref -> fmap RestrictedCreatures.Named (Slots.objectRefObjects resolution gs ref)
            RestrictedCreatures.Matching f -> [RestrictedCreatures.Matching (Common.storedClass resolution gs f)]
          blockers = restricted blockerRef
          attackers = maybe [Nothing] (fmap Just . restricted) attackerRef
          (ts, gs1) = Game.freshTimestamp gs
          stored = do
            blocker <- blockers
            attacker <- attackers
            pure
              ActiveBlockRequirement.MkActiveBlockRequirement
                { ActiveBlockRequirement.source = Resolution.source resolution,
                  ActiveBlockRequirement.controller = Resolution.controller resolution,
                  ActiveBlockRequirement.timestamp = ts,
                  ActiveBlockRequirement.expiry = expiry,
                  ActiveBlockRequirement.blocker = blocker,
                  ActiveBlockRequirement.attacker = attacker,
                  ActiveBlockRequirement.arity = arity
                }
       in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.blockRequirements = stored <> StoredEffects.blockRequirements (GameState.stored gs1)}}

prohibit :: Resolution.Resolution -> Prohibit.Prohibit -> Game.Type.Game ()
prohibit resolution (Prohibit.MkProhibit what duration affected) =
  -- CR 611.2a / 613.11: store one prohibition per permanent a Named ref names,
  -- or ONE row for a Matching class: the ref is enumerated ONCE (CR 608.2f),
  -- and an illegal slot (CR 608.2b) stores nothing; the class reaches
  -- permanents that arrive after this resolution (CR 611.2c), its bound players
  -- baked now.
  --
  -- CR 613.11 keeps each out of the layers, so the row is read through
  -- Parun.Engine.RestrictedCreatures.prohibited and never by a projection.
  -- CR 701.19c makes the Regenerate row a property the DESTRUCTION acquires, at
  -- Event.resolveDestruction.
  State.modify' $ \gs -> case Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) duration gs of
    -- CR 611.2b: the duration never started, or has already ended.
    Nothing -> gs
    Just expiry ->
      let subjects = case affected of
            RestrictedCreatures.Named ref -> fmap RestrictedCreatures.Named (Slots.objectRefObjects resolution gs ref)
            RestrictedCreatures.Matching f -> [RestrictedCreatures.Matching (Common.storedClass resolution gs f)]
          (ts, gs1) = Game.freshTimestamp gs
          stored =
            fmap
              ( \subject ->
                  ActiveObjectProhibition.MkActiveObjectProhibition
                    { ActiveObjectProhibition.source = Resolution.source resolution,
                      ActiveObjectProhibition.controller = Resolution.controller resolution,
                      ActiveObjectProhibition.timestamp = ts,
                      ActiveObjectProhibition.expiry = expiry,
                      ActiveObjectProhibition.what = what,
                      ActiveObjectProhibition.affected = subject
                    }
              )
              subjects
       in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.objectProhibitions = stored <> StoredEffects.objectProhibitions (GameState.stored gs1)}}

forbidAttack :: Resolution.Resolution -> ForbidAttack.ForbidAttack -> Game.Type.Game ()
forbidAttack resolution (ForbidAttack.MkForbidAttack duration affected aimedAt) =
  -- CR 508.1c / 611.1: store one restriction per permanent a Named ref names,
  -- or ONE row for a Matching class. The ref is enumerated ONCE (CR 608.2f),
  -- and an illegal slot (CR 608.2b) stores nothing.
  --
  -- The class is NOT enumerated (CR 611.2c): it reaches creatures that enter
  -- after this resolution, the Filter being re-read at each declaration. Its
  -- bound player and object slots are baked now, since they are gone once this
  -- resolution is over, and so is CR 109.5's controller.
  --
  -- CR 613.11 keeps a restriction on a declaration out of the layers, so the
  -- row is read at Parun.Engine.CombatRestriction.attackProhibited (or, aimed,
  -- at cantAttackPlayer there) and never by a projection.
  State.modify' $ \gs -> case Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) duration gs of
    -- CR 611.2b: the duration never started.
    Nothing -> gs
    Just expiry ->
      let subjects = case affected of
            RestrictedCreatures.Named ref -> fmap RestrictedCreatures.Named (Slots.objectRefObjects resolution gs ref)
            RestrictedCreatures.Matching f -> [RestrictedCreatures.Matching (Common.storedClass resolution gs f)]
          -- A slot's players baked now, one row each, since the binding is gone
          -- once this resolution is over. A slot naming nobody stores nothing.
          -- The permanents filter is a class, baked as the affected one is.
          baked = fmap (\aim -> aim {AimedAt.permanents = fmap (Common.storedClass resolution gs) (AimedAt.permanents aim)}) aimedAt
          aims = case baked of
            Just aim@(AimedAt.MkAimedAt (AimedPlayers.EachInSlot slot) _ _) ->
              fmap (\pid -> Just aim {AimedAt.defenders = AimedPlayers.BoundPlayer pid}) (Slots.playerRefPlayers resolution gs (PlayerRef.EachInSlot slot))
            Just aim@(AimedAt.MkAimedAt (AimedPlayers.Scoped scope) _ _) -> [Just aim {AimedAt.defenders = AimedPlayers.Scoped (Plane.teamScope (Resolution.source resolution) gs scope)}]
            _ -> [baked]
          (ts, gs1) = Game.freshTimestamp gs
          stored = do
            subject <- subjects
            aim <- aims
            pure
              ActiveAttackProhibition.MkActiveAttackProhibition
                { ActiveAttackProhibition.source = Resolution.source resolution,
                  ActiveAttackProhibition.controller = Resolution.controller resolution,
                  ActiveAttackProhibition.timestamp = ts,
                  ActiveAttackProhibition.expiry = expiry,
                  ActiveAttackProhibition.affected = subject,
                  ActiveAttackProhibition.aimedAt = aim
                }
       in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.attackProhibitions = stored <> StoredEffects.attackProhibitions (GameState.stored gs1)}}

forbidBeingBlocked :: Resolution.Resolution -> ForbidBeingBlocked.ForbidBeingBlocked -> Game.Type.Game ()
forbidBeingBlocked resolution (ForbidBeingBlocked.MkForbidBeingBlocked duration f barred allowed) =
  -- CR 509.1b / 611.2c: store ONE row for the class, not enumerated, so a
  -- creature that enters after this resolution is inside it; bound players and
  -- CR 109.5's controller baked now. Read at
  -- Parun.Engine.CombatRestriction.storedEvasions, or at its blockedLimits
  -- where the row allows some blockers; never by a projection.
  State.modify' $ \gs -> case Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) duration gs of
    -- CR 611.2b: the duration never started.
    Nothing -> gs
    Just expiry ->
      let (ts, gs1) = Game.freshTimestamp gs
          stored =
            ActiveEvasion.MkActiveEvasion
              { ActiveEvasion.source = Resolution.source resolution,
                ActiveEvasion.controller = Resolution.controller resolution,
                ActiveEvasion.timestamp = ts,
                ActiveEvasion.expiry = expiry,
                ActiveEvasion.affected = Common.storedClass resolution gs f,
                ActiveEvasion.blockers = Common.storedClass resolution gs barred,
                ActiveEvasion.allowed = allowed
              }
       in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.evasions = stored : StoredEffects.evasions (GameState.stored gs1)}}

waiveRule :: Resolution.Resolution -> WaiveRule.WaiveRule -> Game.Type.Game ()
waiveRule resolution (WaiveRule.MkWaiveRule duration f waives while) =
  -- CR 611.2c: ONE row for the class, not enumerated; the gate's slots baked
  -- now. Read at Parun.Engine.RulePermission.granted, never by a projection.
  State.modify' $ \gs -> case Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) duration gs of
    -- CR 611.2b: the duration never started.
    Nothing -> gs
    Just expiry ->
      let (ts, gs1) = Game.freshTimestamp gs
          stored =
            ActiveRuleWaiver.MkActiveRuleWaiver
              { ActiveRuleWaiver.source = Resolution.source resolution,
                ActiveRuleWaiver.controller = Resolution.controller resolution,
                ActiveRuleWaiver.timestamp = ts,
                ActiveRuleWaiver.expiry = expiry,
                ActiveRuleWaiver.affected = Common.liveClass resolution gs f,
                ActiveRuleWaiver.waives = waives,
                ActiveRuleWaiver.while = Condition.bakeBound (Resolution.legal resolution) <$> while
              }
       in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.ruleWaivers = stored : StoredEffects.ruleWaivers (GameState.stored gs1)}}

requireAttack :: Resolution.Resolution -> RequireAttack.RequireAttack -> Game.Type.Game ()
requireAttack resolution (RequireAttack.MkRequireAttack duration attackerRef defenderRef) =
  -- CR 508.1d / 613.11: store one requirement per (attacker, defender) pair,
  -- requirements being counted PER CREATURE. A Named ref is enumerated ONCE
  -- (CR 608.2f), and an illegal slot (CR 608.2b) stores nothing. A Matching
  -- class is one row per defender, its bound players baked now, since CR 611.2c
  -- keeps a requirement on a declaration dynamic.
  State.modify' $ \gs -> case Expiry.arm (Just (Resolution.resolving resolution)) (Resolution.legal resolution) (Resolution.controller resolution) (Resolution.source resolution) duration gs of
    -- CR 611.2b: the duration never started.
    Nothing -> gs
    Just expiry ->
      let attackers = case attackerRef of
            RestrictedCreatures.Named ref -> fmap RestrictedCreatures.Named (Slots.objectRefObjects resolution gs ref)
            RestrictedCreatures.Matching f -> [RestrictedCreatures.Matching (Common.storedClass resolution gs f)]
          -- A permanent becomes the announcement CR 508.1b names it by as of
          -- now -- a planeswalker (CR 306.6) or a battle (CR 310.5) -- and
          -- anything else stores nothing. One no longer attackable at the
          -- declaration is pruned there (Parun.Engine.AttackRequirement's
          -- fromStored). A requirement naming no defender is obeyed by any
          -- announcement.
          defenders = case defenderRef of
            Nothing -> [Nothing]
            Just (RecipientRef.Players ref) -> fmap (Just . AttackTarget.OfPlayer) (Slots.playerRefPlayers resolution gs ref)
            Just (RecipientRef.Permanents ref) -> fmap Just (Maybe.mapMaybe announcement (Slots.objectRefObjects resolution gs ref))
          announcement oid
            | Projection.isPlaneswalkerOf oid gs = Just (AttackTarget.OfPlaneswalker oid)
            | Projection.isBattleOf oid gs = Just (AttackTarget.OfBattle oid)
            | otherwise = Nothing
          (ts, gs1) = Game.freshTimestamp gs
          stored = do
            attacker <- attackers
            defender <- defenders
            pure
              ActiveAttackRequirement.MkActiveAttackRequirement
                { ActiveAttackRequirement.source = Resolution.source resolution,
                  ActiveAttackRequirement.controller = Resolution.controller resolution,
                  ActiveAttackRequirement.timestamp = ts,
                  ActiveAttackRequirement.expiry = expiry,
                  ActiveAttackRequirement.attacker = attacker,
                  ActiveAttackRequirement.defender = defender
                }
       in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.attackRequirements = stored <> StoredEffects.attackRequirements (GameState.stored gs1)}}

createEmblem :: Resolution.Resolution -> CreateEmblem.CreateEmblem Card.Type.Card -> Game.Type.Game ()
createEmblem resolution (CreateEmblem.MkCreateEmblem card player) = do
  gs <- State.get
  -- CR 114.2: each player the reference names gets an emblem, in APNAP order
  -- (CR 608.2f).
  --
  -- CR 607.2d: the emblem's "the chosen type" is the choice this resolution
  -- made, which was written to the source, so each emblem takes the source's
  -- choices as its own and keeps them whatever the source later becomes or
  -- chooses (CR 608.2d; data/scenarios' oko-shadowmoor-scion-s-emblem pair).
  --
  -- CR 607.1d: the source is the emblem's creator, whose exiled cards its
  -- OfCreator pile reads.
  Foldable.for_ (Common.apnapPlayersOf player resolution gs) $ \getter -> do
    minted <- Event.createEmblem getter card
    Foldable.for_ minted $ \emblem ->
      State.modify' (\g -> Game.handChoices (Game.readingAcquisition (Resolution.resolving resolution) (Resolution.source resolution) g (Resolution.source resolution)) (Resolution.source resolution) emblem g {GameState.objects = Map.adjust (\o -> o {Object.creator = Just (Resolution.source resolution)}) emblem (GameState.objects g)})

becomeMonarch :: Resolution.Resolution -> Crowned.Crowned Crown.Crown MonarchTarget.MonarchTarget -> Game.Type.Game ()
becomeMonarch resolution (Crowned.MkCrowned crown target) =
  let -- CR 726.3's handoff, the CR 603.2 event and CR 726's exile watches are
      -- all Monarch.crown's, so no caller can move the crown without them.
      --
      -- CR 101.2: a "can't become the monarch" effect outranks this
      -- instruction. Read here rather than at the MonarchTarget arms, so every
      -- route is stopped.
      crowning ref = State.modify' $ \gs -> case Common.oneSeat resolution gs ref of
        Just p | not (crown == Crown.Monarch && PlayerEffect.prohibitsBecomingMonarch p gs) -> Monarch.crown crown p gs
        _ -> gs
   in case target of
        MonarchTarget.TheController -> crowning (PlayerRef.Relative PlayerRelation.You)
        -- CR 726.2: the bound source's controller, read from the reserved
        -- trigger-source slot through CR 608.2h's last known information, since
        -- the creature that connected is routinely dead by now. Must read as
        -- Event.Binding.combatDamagerOn does, which admitted the damager.
        MonarchTarget.ControllerOfSource -> crowning (PlayerRef.HolderOfBound Holder.Controller Hop.Itself Binding.triggerSource)
        -- CR 601.2c's chosen player: an illegal one (CR 608.2b) crowns nobody.
        MonarchTarget.InSlot slot -> crowning (PlayerRef.InSlot slot)
        MonarchTarget.Nobody -> State.modify' (Monarch.uncrown crown)

-- CR 727.1: the initiative moves.
takeTheInitiative :: Resolution.Resolution -> InitiativeTarget.InitiativeTarget -> Game.Type.Game ()
takeTheInitiative resolution target = do
  gs <- State.get
  let taker = Common.oneSeat resolution gs $ case target of
        InitiativeTarget.TheController -> PlayerRef.Relative PlayerRelation.You
        -- CR 727.2: the controller of the ability's bound source, last known.
        InitiativeTarget.ControllerOfSource -> PlayerRef.HolderOfBound Holder.Controller Hop.Itself Binding.triggerSource
  case taker of
    Nothing -> pure ()
    -- CR 727.3's hand-off, CR 727.5's re-take and the CR 603.2 event are all
    -- Initiative.takeInitiative's. No eligibility gate: CR 727 states no "can't
    -- take the initiative" effect.
    Just p -> State.modify' (Initiative.takeInitiative p)

-- Each permanent the slot names gains the designation (CR 702.112a, 701.37a,
-- 701.60a) -- a state write, not a CR 613 modification. Read as
-- ObjectRef.InSlot, so a group an earlier instruction of the resolution bound
-- counts
-- (frantic-scapegoat-triggers-once-per-manifest-of-valgavoths-onslaught).
--
-- GameEvent.BecameDesignated is emitted only on a TRANSITION (CR 701.60d); a
-- permanent that can't gain the mark (Common.mayGainDesignation) writes
-- nothing.
--
-- Parun.Engine.Prepare.mintOnDesignated is CR 723.3c's copy, run AS the
-- designation is gained.
designate :: Resolution.Resolution -> Designate.Designate -> Game.Type.Game ()
designate resolution (Designate.MkDesignate designation slot mValue) = do
  targets <- State.gets (\gs -> Slots.objectRefObjects resolution gs (ObjectRef.InSlot slot))
  Foldable.for_ targets $ \target -> do
    gs <- State.get
    -- CR 701.37c's X, settled against the RESOLUTION, so a "Monstrosity X"
    -- reads the X its activation announced (CR 601.2b) and not a live board.
    -- Written on the TRANSITION alone, so CR 701.37a's second monstrosity
    -- leaves the first value standing.
    let value =
          Quantity.evaluateFor (Slots.effectViewOf resolution gs) (Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)) gs (Resolution.resolving resolution) (Resolution.source resolution)
            =<< mValue
        mark o = o {Object.designations = Set.insert designation (Object.designations o)}
        recordValue o = maybe o (\n -> o {Object.designationValues = Map.insert designation (Integer.toNaturalSaturating n) (Object.designationValues o)}) value
    Monad.when (Common.mayGainDesignation designation target gs) $ do
      State.modify'
        (\g -> g {GameState.objects = Map.adjust (recordValue . mark) target (GameState.objects g)})
      State.modify' (Event.recordEvent (GameEvent.BecameDesignated (BecameDesignated.MkBecameDesignated designation target)))
      Prepare.mintOnDesignated designation target

-- CR 717.2a: "This Class's level becomes N." A state write on the slot's
-- permanent, a level being a designation (CR 717.2b). The only place in the
-- engine that CHANGES a permanent's level.
--
-- BECOMES rather than increments: the level bar's own
-- ActivationRestriction.OnlyIf keeps the ladder in order, and nothing is
-- re-checked here (CR 113.7a).
--
-- GameEvent.ClassLevelSet is emitted only on a TRANSITION (CR 603.2), the level
-- before read through CR 717.2d's default, so a Class never levelled crosses
-- from 1. The WRITE is unguarded: having a level is observable where it was
-- absent (CR 717.2b). No test observes the guard.
setClassLevel :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SetClassLevel.SetClassLevel -> Game.Type.Game ()
setClassLevel legal (SetClassLevel.MkSetClassLevel level slot) =
  case Slots.legalOne slot legal of
    Just recipient -> case Recipient.objectOf recipient of
      Nothing -> pure ()
      Just target -> do
        gs <- State.get
        State.modify'
          (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.classLevel = Just level}) target (GameState.objects g)})
        case fmap (ClassLevel.MkClassLevel . ClassLevel.defaulted . Object.classLevel) (Game.lookupObject target gs) of
          Just before | before /= level -> State.modify' (Event.recordEvent (GameEvent.ClassLevelSet (ClassLevelChange.MkClassLevelChange target before level)))
          _ -> pure ()
    _ -> pure ()

-- CR 701.60a's and CR 723.3b's endings: undoes Designate's write for the one
-- mark named, or ends every goad on the permanent. Everything that reads a mark
-- reads the set live (CR 701.60c, and Parun.Engine.Prepare.copyStands for
-- CR 723.3c's sweep), so nothing else has to be undone.
undesignate :: Resolution.Resolution -> Undesignate.Undesignate -> Game.Type.Game ()
undesignate resolution (Undesignate.MkUndesignate designation ref) =
  State.modify' $ \gs ->
    let strip = case designation of
          LosableDesignation.Mark mark -> \oid g -> g {GameState.objects = Map.adjust (\o -> o {Object.designations = Set.delete mark (Object.designations o)}) oid (GameState.objects g)}
          LosableDesignation.Goaded -> Goad.ungoad
     in Foldable.foldr strip gs (Slots.objectRefObjects resolution gs ref)

-- CR 114.1: the emblems the ref names cease to exist. No zone change (CR 400.7),
-- and nothing but an emblem is taken.
loseEmblem :: Resolution.Resolution -> ObjectRef.ObjectRef -> Game.Type.Game ()
loseEmblem resolution ref =
  State.modify' $ \gs ->
    Foldable.foldl' (flip Game.deleteObject) gs (filter (\oid -> Game.isEmblem oid gs) (Slots.objectRefObjects resolution gs ref))

-- CR 709.5f / 709.5g: choose a half of each permanent the ref names that the
-- setting admits, and give or take the unlocked designation. No candidate
-- leaves the instruction doing nothing (CR 101.3); a SINGLE one is not asked
-- about.
setHalfLocked :: Resolution.Resolution -> SetHalfLocked.SetHalfLocked -> Game.Type.Game ()
setHalfLocked resolution (SetHalfLocked.MkSetHalfLocked every locked ref) = do
  named <- State.gets (\gs -> Slots.objectRefObjects resolution gs ref)
  Foldable.for_ named $ \target -> do
    gs <- State.get
    let halves = fmap Face.name (if locked then Room.unlockedHalves target gs else Room.lockedHalves target gs)
    case halves of
      [] -> pure ()
      _ : _
        -- "each locked door" names them all, so CR 709.5f's "chooses" has
        -- nothing to ask. The unlock is ONE write for CR 709.5i's sake; the
        -- lock is a fold, CR 709.5g having no completion to record.
        | every ->
            if locked
              then Foldable.traverse_ (Event.lockHalf target) halves
              else Event.unlockHalves (Resolution.controller resolution) target (Set.fromList halves)
        | otherwise -> do
            picked <- Game.chooseAmong (\decider who -> Prompt.ChooseHalf decider who target) (Resolution.controller resolution) halves
            Foldable.for_ picked $ \half ->
              if locked then Event.lockHalf target half else Event.unlockHalves (Resolution.controller resolution) target (Set.singleton half)

-- CR 310.9f: the resolving controller becomes the slot's battle's protector.
-- CR 704.5y repairs a protector who can't be one, and CR 506.4 takes the battle
-- out of combat (Parun.Engine.Combat.noteAttackingNothing).
becomeProtector :: PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game ()
becomeProtector controller legal slot = case Slots.legalOne slot legal >>= Recipient.objectOf of
  Nothing -> pure ()
  Just battle -> State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.protector = Just controller}) battle (GameState.objects g)})

-- CR 702.100b / 702.149c: the slot's permanent evolves or trains only if the
-- placement put one or more counters on it, so one replaced away (CR 614.16) or
-- forbidden marks nothing (the scenario "CR 702.100b a placement Solemnity
-- forbids is no evolution"). The event names that permanent.
counterAndMark :: PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PermanentActed.PermanentActed () () () () SlotName.SlotName -> Game.Type.Game ()
counterAndMark controller legal (PermanentActed.MkPermanentActed action slot () () () ()) = case Slots.legalOne slot legal >>= Recipient.objectOf of
  Nothing -> pure ()
  Just target -> do
    placed <- Event.putCounters (CounterCause.ByEffect controller) target CounterKind.PlusOnePlusOne 1
    Monad.when (placed > 0) (State.modify' (Event.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed action target Nothing Nothing [] Nothing))))

-- Alchemy's "this creature perpetually specializes" and "it unspecializes". The
-- card is looked up by name (CR 108.1), and an interpreter that has none leaves
-- the creature as it is.
specialize :: Resolution.Resolution -> SpecializeInto.SpecializeInto -> Game.Type.Game ()
specialize resolution into = do
  named <- State.gets (\gs -> Slots.objectRefObjects resolution gs (SpecializeInto.ref into))
  case SpecializeInto.form into of
    Nothing -> Foldable.traverse_ Event.unspecialize named
    Just name -> Game.lookUpCard name >>= Foldable.traverse_ (\form -> Foldable.traverse_ (\oid -> Event.specialize oid form) named)

-- Augment's "combine it with target host". Nothing enters the battlefield, but
-- the card leaves its zone, as CR 731.2b has a merge. A card that left the zone
-- it was activated from is a new object (CR 400.7), so there is nothing to
-- combine.
-- (data/scenarios/augment/cr-731-2b-zombified-leaves-the-graveyard-without-anything-entering.json)
combine :: Resolution.Resolution -> Combine.Combine -> Game.Type.Game ()
combine resolution (Combine.MkCombine card host _ as) = do
  gs <- State.get
  let named ref = Maybe.listToMaybe (Slots.objectRefObjects resolution gs ref)
  Foldable.for_ ((,) <$> named card <*> named host) $ \(joining, onto) ->
    Monad.unless (Set.member joining (GameState.battlefield gs)) $ do
      merged <- case as of
        CombineAs.Augmenting -> augmentOnto resolution joining onto
        CombineAs.NightboundBack -> Event.becomeBackFace (Resolution.controller resolution) joining onto
      -- Seen by all: it is now a face-up part of a permanent (CR 400.2).
      Monad.when merged . Foldable.for_ (Game.lookupObject joining gs) $ \left ->
        State.modify' (Event.recordEvent (GameEvent.LeftTheGame (LeftTheGame.MkLeftTheGame joining (Object.zone left) GameExit.IntoPermanent True)))

-- Augment's half of `combine`: the card goes over the host. A permanent that has
-- left, phased out (CR 702.26b) or is no host any more takes no card.
-- (data/scenarios/augment/dr-julius-jumblemorph-combines-nothing-with-a-creature-no-longer-a-host.json)
augmentOnto :: Resolution.Resolution -> ObjectId.ObjectId -> ObjectId.ObjectId -> Game.Type.Game Bool
augmentOnto resolution joining onto = do
  gs <- State.get
  if Set.member onto (GameState.battlefield gs) && Projection.isHost (Projection.project onto gs)
    then do
      -- Two hosts combined into one creature have an ability each, and the
      -- player augmenting it says which the card covers (Grusilda, Monster
      -- Masher's rulings, 2018-01-19).
      let hosted = Projection.hostAbilities (Projection.copiableCharacteristics onto gs)
      place <- Game.chooseAmong (\decider who -> Prompt.ChooseHostAbility decider who onto) (Resolution.controller resolution) (if Foldable.null hosted then [] else [1 .. Natural.length hosted])
      let covered = maybe 0 (subtract 1 . Natural.toIntSaturating) place
      Event.merge (Projection.withAugment covered) (Just (PermanentAction.Augment, Resolution.controller resolution)) joining onto MutateSide.Over
    else pure False

-- CR 702.134a's counter and CR 702.134c's marker: CR 702.134c fires on the
-- mentor ability RESOLVING, so the event is recorded however many counters
-- CR 614.16 left to place.
mentor :: Resolution.Resolution -> SlotName.SlotName -> Game.Type.Game ()
mentor resolution slot = case Slots.legalOne slot (Resolution.legal resolution) >>= Recipient.objectOf of
  Nothing -> pure ()
  Just target -> do
    _ <- Event.putCounters (CounterCause.ByEffect (Resolution.controller resolution)) target CounterKind.PlusOnePlusOne 1
    State.modify' (Event.recordEvent (GameEvent.Mentored (Mentored.MkMentored (Resolution.source resolution) target)))

-- CR 702.110a's sacrifice and CR 702.110b's marker. The creature is CHOSEN as
-- the effect is applied (CR 608.2d) rather than targeted. CR 702.110a's "you
-- may" is the clause's, already answered.
--
-- The marker is unconditional given a victim: Common.exploitable offers only
-- what CR 701.21a and CR 101.2 let this controller sacrifice.
--
-- The sacrifice and the marker are ONE event (Event.simultaneously):
-- CR 702.110b makes the sacrifice the exploit, so CR 603.10a's look-back offers
-- an exploiter that sacrificed itself its own trigger.
exploit :: Settle.Settle -> Resolution.Resolution -> Game.Type.Game ()
exploit settle resolution = do
  gs <- State.get
  let candidates = Common.exploitable resolution gs
  victims <- Maybe.maybeToList <$> Game.chooseAmong (\decider who pool -> Prompt.ChoosePermanent decider who (Resolution.source resolution) pool Seq.empty Nothing) (Resolution.controller resolution) candidates
  Foldable.for_ victims $ \victim -> Event.simultaneously $ do
    Event.sacrifice settle (Resolution.controller resolution) victim
    State.modify' (Event.recordEvent (GameEvent.Exploited (Exploited.MkExploited (Resolution.source resolution) victim)))

-- CR 702.174c's marker: `controller` controls the resolving gift spell or gift
-- triggered ability.
giveGift :: PlayerId.PlayerId -> Game.Type.Game ()
giveGift controller = State.modify' (Event.recordAct PlayerAction.GiveGift controller)

-- CR 108.3b: `Event.giveFromOutside`, binding the opponent and an object that
-- stands for the card, which is theirs and still outside the game, for a later
-- clause to offer them (CR 608.2c).
-- docs/decisions/where-the-charitable-kids-gift-is-cast-from.md
giveFromOutsideTheGame :: Resolution.Resolution -> GiveFromOutsideTheGame.GiveFromOutsideTheGame -> Game.Type.Game ()
giveFromOutsideTheGame resolution payload = do
  given <- Event.giveFromOutside (GiveFromOutsideTheGame.filter payload) (Resolution.source resolution) (Resolution.controller resolution)
  Foldable.for_ given $ \(recipient, printings) -> do
    State.modify' (Common.bindPlayerSlot (Resolution.resolving resolution) (GiveFromOutsideTheGame.player payload) (Set.singleton recipient))
    held <- traverse (State.state . Event.standInLone recipient . OutsideCard.InPool) printings
    Common.bindObjects (Resolution.resolving resolution) (Just (GiveFromOutsideTheGame.slot payload)) (Maybe.catMaybes held)

-- CR 702.139a: the controller gains a companion of each name, each looked up in
-- the card reference (CR 108.1). One the reference lacks adds none.
addCompanions :: Resolution.Resolution -> NonEmpty.NonEmpty CardName.CardName -> Game.Type.Game ()
addCompanions resolution names = do
  found <- traverse Game.lookUpCard names
  State.modify' (Companion.add (Resolution.controller resolution) (Maybe.catMaybes (NonEmpty.toList found)))

-- CR 732.1: the GAME gains the designation; Parun.Engine.Daytime has what that
-- entails.
itBecomes :: Maybe Daytime.Daytime -> Game.Type.Game ()
itBecomes designation = do
  _ <- Daytime.becomes designation
  pure ()

-- CR 701.3a / 702.6a: the SOURCE moves, relocating it if it is already attached
-- elsewhere; AttachTarget below moves the slot's TARGET instead.
--
-- CR 301.5c / 303.4d: where a slot names SEVERAL objects (CR 614.16 having
-- multiplied the create that defined it), the mover's own controller chooses.
--
-- A player an earlier ChoosePlayer bound arrives through `legal`, which
-- runCarrying fills from it; an `attaching` choice offers only players the Aura
-- can enchant (CR 608.2d).
attach :: Resolution.Resolution -> SlotName.SlotName -> Game.Type.Game ()
attach resolution = attachToSlot (Resolution.resolving resolution) (Resolution.legal resolution) [Resolution.source resolution]

-- CR 701.3a: each mover to what the slot names, or to the one of SEVERAL its
-- own controller picks (Common.attachTogether).
attachToSlot :: ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> [ObjectId.ObjectId] -> SlotName.SlotName -> Game.Type.Game ()
attachToSlot resolving legal movers slot = do
  gs <- State.get
  Common.attachTogether ((,) <$> movers <*> Slots.attachDestinations slot resolving legal gs)

-- CR 702.6e: the same move with the slot's planeswalker treated as a creature
-- by CR 301.5's legality test. The slot is a target, so there is no group to
-- arbitrate.
attachAsThoughCreature :: ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game ()
attachAsThoughCreature source legal slot = Foldable.for_ (Slots.legalOne slot legal) (Event.attachAsThoughCreature source)

-- CR 701.3a, the other direction: the SLOT's target moves, to a destination
-- chosen now rather than targeted.
attachTarget :: Resolution.Resolution -> AttachTarget.AttachTarget -> Game.Type.Game ()
attachTarget resolution (AttachTarget.MkAttachTarget slot filter_) =
  case Slots.legalOne slot (Resolution.legal resolution) of
    -- An unfilled slot, or one CR 608.2b has since made illegal: no-op.
    Just recipient -> case Recipient.objectOf recipient of
      Nothing -> pure () -- a player recipient: nothing on the battlefield moves
      Just subject -> do
        gs <- State.get
        -- The destinations the card's own text admits that the subject would
        -- move to (CR 608.2d, 701.3a; Simic Guildmage's ruling of 2006-05-01;
        -- cr-608-2d-stonehewer-giant-offers-no-creature-the-equipment-can-t-equip);
        -- CR 609.3 where there is none.
        --
        -- Through effectContext and NOT Filter.contextFor, so this resolution's
        -- own reads answer here (CR 608.2c): a destination may ask about the
        -- TARGET slot (Filter.ControllerRelatesToBound under Hop.Host).
        destination <- Attach.chooseHost (Resolution.controller resolution) subject (Attach.movable subject (Attach.hostsFor (Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)) subject filter_ gs) gs)
        -- A bare ToObject; Event.attach re-tags it the way the subject's own
        -- enchant slot references it. Always a different object than the
        -- current host, so CR 701.3c's restamp is always earned. In a loop it
        -- waits for the pass to end (Common.poolFor;
        -- inventory-management-chooses-every-creature-before-any-attachment-moves).
        Foldable.for_ destination (\host -> Common.attachTogether [(subject, Recipient.ToObject host)])
    _ -> pure ()

-- CR 303.4d / 301.5c: the same move, with the destination filter read as "each"
-- rather than "one of". CR 109.5's "you" stays the ASKING ability's;
-- Attach.arbitrate asks the SUBJECT's controller instead of the resolving
-- controller.
attachTargetToEach :: Resolution.Resolution -> AttachTarget.AttachTarget -> Game.Type.Game ()
attachTargetToEach resolution (AttachTarget.MkAttachTarget slot filter_) =
  case Slots.legalOne slot (Resolution.legal resolution) of
    Just recipient -> case Recipient.objectOf recipient of
      Nothing -> pure ()
      Just subject -> do
        gs <- State.get
        destination <- Attach.arbitrate subject (Attach.hostsFor (Slots.effectContext gs resolution (Slots.slotBindings (Resolution.resolving resolution) gs)) subject filter_ gs)
        Foldable.traverse_ (Event.attach subject . Recipient.ToObject) destination
    _ -> pure ()

-- CR 701.3a: the MOVER is whatever a binding names and the DESTINATION is
-- targeted, or bound by an earlier instruction, attachToSlot asking where that
-- is several tokens.
--
-- The mover is read through objectRefObjects rather than legalOne so that a
-- GROUP binding names every member (CR 713.8c's two cards); each is attached to
-- the one destination, CR 301.5c's limit being on the Equipment and not on the
-- creature.
attachBound :: Resolution.Resolution -> AttachBound.AttachBound -> Game.Type.Game ()
attachBound resolution (AttachBound.MkAttachBound subject destination) = do
  gs <- State.get
  attachToSlot (Resolution.resolving resolution) (Resolution.legal resolution) (Slots.objectRefObjects resolution gs (ObjectRef.InSlot subject)) destination

-- CR 701.3a with the mover a GROUP and one destination chosen now.
--
-- The movers are gathered FIRST, since the destination's Filter.CanHostSubject
-- is asked of all of them (Attach.groupHostsFor). The destination is asked even
-- when nothing moves, since the instruction still makes the choice (CR 608.2d),
-- but never offering what no mover could go to where there is one it could
-- (cr-301-5c-nahiri-the-lithomancer-equips-one-of-two-kor-and-is-offered-no-food).
-- None admitted: nothing moves (CR 609.3). A mover that cannot go there stays
-- put (CR 701.3b, 303.4j), which Event.attach applies.
attachAll :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> AttachAll.AttachAll -> Game.Type.Game ()
attachAll resolution chosen (AttachAll.MkAttachAll ref filter_) = do
  -- CR 608.2d: a mover picked here is one some destination would take.
  let attachable oid = Common.groupAttaches resolution filter_ [oid]
  movers <- Common.askingObjects (Common.Possible State.get attachable) Nothing resolution chosen ref
  gs <- State.get
  let hosts = Common.groupDestinations resolution filter_ movers gs
      takes host = Foldable.any (\mover -> Maybe.isJust (Attach.attachmentFor mover (Recipient.ToObject host) gs)) movers
      able = filter takes hosts
  destination <- Game.chooseAmong (\decider who pool -> Prompt.ChoosePermanent decider who (Resolution.source resolution) pool Seq.empty Nothing) (Resolution.controller resolution) (if Foldable.null able then hosts else able)
  -- A bare ToObject; Event.attach re-tags it per mover.
  Foldable.for_ destination (\host -> Common.attachTogether (fmap (\mover -> (mover, Recipient.ToObject host)) movers))

-- CR 701.3d: move each named permanent off its host, through Event.detach so
-- each is a becomes-unattached event. The movers are gathered ONCE (CR 608.2f),
-- off the board before any moves, and in one event group. CR 702.151b's
-- creature-type removal ends with the attachment, Keyword.reconfigured
-- re-asking Object.attachedTo.
unattach :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
unattach resolution chosen ref = do
  movers <- Common.askingObjects Common.Present Nothing resolution chosen ref
  Event.simultaneously (Foldable.for_ movers Event.detach)

-- | Host each object named at the source (Immersturm Battlefield); a later
-- hosting overwrites an earlier one. Nothing ends it but a departure, after which
-- the row names an object that is gone (CR 400.7): the card's 2024-11-08 ruling.
hostAtSource :: Resolution.Resolution -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
hostAtSource resolution chosen ref = do
  guests <- Common.askingObjects Common.Present Nothing resolution chosen ref
  State.modify' $ \gs ->
    let links = GameState.links gs
        hosted = Foldable.foldl' (\rows oid -> Map.insert oid (Resolution.source resolution) rows) (Links.hostedAt links) guests
     in gs {GameState.links = links {Links.hostedAt = hosted}}

exileHaunting :: Settle.Settle -> Resolution.Resolution -> ExileHaunting.ExileHaunting -> Game.Type.Game ()
exileHaunting settle resolution (ExileHaunting.MkExileHaunting card slot duration) = do
  let resolving = Resolution.resolving resolution
  before <- State.get
  -- CR 610.3a: a duration already over moves nothing.
  case Slots.legalOne slot (Resolution.legal resolution) of
    _ | Foldable.any (\lasting -> MoveDuration.hasHappened lasting resolution before) duration -> pure ()
    Just recipient -> case Recipient.objectOf recipient of
      Nothing -> pure ()
      Just haunted -> do
        -- The card is read LIVE off the resolving object, never out of
        -- `chosen`: CR 702.55a's "it" is the graveyard incarnation the death
        -- minted (CR 400.7e), and CR 115.10a makes it no target. An activated
        -- ability binds its own source only among the slots re-read.
        --
        -- EVERY card the slot holds: a merged or melded creature dies as
        -- several cards (CR 731.3c, 713.8c), each exiled haunting the one
        -- target (CR 702.55b;
        -- data/scenarios/mutate/cr-731-3c-702-55b-a-mutated-creature-with-haunt-exiles-both-cards-haunting-its-t.json).
        cards <- Common.slotBoundObjects resolving Map.empty card
        -- CR 400.7 mints the exiled incarnations, all in one event (CR 608.2f);
        -- CR 702.55b's link is filed against THOSE ids, which puts the ability
        -- in exile for CR 113.6k. A cancelled move (CR 614.6) leaves no link.
        --
        -- The link names the object the ability TARGETED, so it goes on
        -- matching after that object has stopped being a creature.
        let moving = Maybe.fromMaybe (Slots.objectRefObjects resolution before (ObjectRef.InSlot card)) cards
        arrived <- Event.changeZonesTogether settle (fmap (\oid -> (oid, Zone.Exile)) moving)
        Foldable.for_ (zip moving arrived) $ \(oid, news) ->
          Foldable.for_ news $ \newId -> do
            State.modify' (\g -> g {GameState.links = (GameState.links g) {Links.haunting = Map.insert newId haunted (Links.haunting (GameState.links g))}})
            -- CR 610.3: what returns as the haunted creature leaves (Kaya,
            -- Ghost Haunter).
            Foldable.for_ duration $ \lasting ->
              Foldable.for_ (Game.lookupObject oid before) $ \obj ->
                State.modify' (MoveDuration.watchArrival resolution before lasting (Object.zone obj) newId)
    _ -> pure ()
