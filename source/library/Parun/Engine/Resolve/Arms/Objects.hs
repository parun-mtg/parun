{-# LANGUAGE Safe #-}

-- applyOneEffect's arms from create to exileHaunting, one function per
-- Effect constructor, cut from Parun.Engine.Resolve.Effect along its order so the
-- arms compile in parallel. Each takes the recursion of Parun.Engine.Resolve.Effect
-- it calls back into, then the resolution parameters its body reads, then the
-- constructor's fields.
module Parun.Engine.Resolve.Arms.Objects where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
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
import qualified Parun.Engine.Attach as Attach
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Daytime as Daytime
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Action as Event
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Copy as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Create as Event
import qualified Parun.Engine.Event.Delayed as Event
import qualified Parun.Engine.Event.Mint as Event
import qualified Parun.Engine.Event.Move as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Status as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Goad as Goad
import qualified Parun.Engine.Initiative as Initiative
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Monarch as Monarch
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Prepare as Prepare
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Referent as Referent
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Resolve.Common as Common
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Room as Room
import qualified Parun.Engine.SourceContext as SourceContext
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
import qualified Parun.Types.BlockChoice as BlockChoice
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChangeTargets as ChangeTargets
import qualified Parun.Types.ChooseNewTargets as ChooseNewTargets
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.ClassLevelChange as ClassLevelChange
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ConjureDestination as ConjureDestination
import qualified Parun.Types.ConjureEntry as ConjureEntry
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyCoverage as CopyCoverage
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.Copyability as Copyability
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
import qualified Parun.Types.EntryBlock as EntryBlock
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
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.InitiativeTarget as InitiativeTarget
import qualified Parun.Types.LaterPayment as LaterPayment
import qualified Parun.Types.LentKeyword as LentKeyword
import qualified Parun.Types.LibraryDepth as LibraryDepth
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.Links as Links
import qualified Parun.Types.LosableDesignation as LosableDesignation
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.Mentored as Mentored
import qualified Parun.Types.MonarchTarget as MonarchTarget
import qualified Parun.Types.NewX as NewX
import qualified Parun.Types.NextDamageInstance as NextDamageInstance
import qualified Parun.Types.NextDamageOutcome as NextDamageOutcome
import qualified Parun.Types.NumberFloor as NumberFloor
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PermanentActed as PermanentActed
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
import qualified Parun.Types.SpellWasCopied as SpellWasCopied
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TokenCopy as TokenCopy
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Undesignate as Undesignate
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.WaiveRule as WaiveRule
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone

create :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Create.Create Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
create settle resolving source controller legal chosen payload@(Create.MkCreate _ _ entry mSlot creator linked investigate die lenders individually _) = do
  gs <- State.get
  -- CR 111.3: the token's text, with every triggered ability of each object
  -- `lenders` names written into it off the pre-effect board (CR 608.2h), so
  -- the abilities are copiable values (The Book of Vile Darkness's ruling)
  -- rather than a layer-6 grant. The scenarios
  -- the-book-of-vile-darkness-creates-vecna-with-the-triggered-abilities-of-the-exiled-cards
  -- and the-book-of-vile-darkness-s-vecna-copied-by-spark-double-keeps-the-triggered-abilities
  -- prove it.
  let lending = do
        ref <- Maybe.maybeToList lenders
        Recipient.ToObject oid <- Common.objectRefRecipients legal resolving controller source gs ref
        pure oid
      -- CR 201.5a: the text names `source` where it names its creator.
      written token = Projection.bakeCreator source (withLentTriggers gs lending token)
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      -- CR 608.2h: the counts the tokens enter with, settled ONCE off the
      -- pre-effect board and outside the per-creator loop below, so every seat's
      -- tokens carry the same answer (CR 608.2f).
      frozen = Common.freezeRiders viewOf context gs resolving source entry
      -- CR 111.2: WHOSE tokens. CR 109.5's "you" is the default reference, and
      -- every other one is somebody the sentence identified -- Rampage of the
      -- Clans' "its controller", read off the loop's member through CR 608.2h.
      -- APNAP (CR 608.2f) for a reference naming several, apnapPlayersOf's own
      -- intersection so a reference naming a departed seat mints nothing.
      creators = Common.apnapPlayersOf creator legal resolving source controller gs
      -- The die the tokens are, its result settled once off the same board as
      -- the counts above (CR 608.2h).
      shown = fmap (\d -> d {ShownDie.result = Integer.toNaturalSaturating (Quantity.determineWith (Quantity.evaluateFor viewOf context gs resolving source) (ShownDie.result d))}) die
  -- CR 509.4: the attacking creature the effect SPECIFIED, named by slot. Read
  -- ONCE, ahead of the minting loop, so CR 608.2f's single event cannot see it
  -- move, and through fromAmongMembers, so a targeted slot (Flash Foliage) and
  -- a bound one read the same way. Exactly one object or nothing: CR 509.4
  -- names ONE attacker.
  mBlocked <- case EntryRiders.blocking entry of
    Nothing -> pure Nothing
    -- CR 509.4's main clause: Combat asks the controller.
    Just EntryBlock.Chosen -> pure (Just BlockChoice.AnyAttacker)
    Just (EntryBlock.Specified slot) -> do
      named <- Common.fromAmongMembers legal resolving chosen slot
      pure $ case named of
        [attacker] -> Just (BlockChoice.SpecifiedAttacker attacker)
        _ -> Nothing
  -- CR 303.4i's "attached to", read ONCE ahead of the minting loop for
  -- mBlocked's reason.
  --
  -- EntryHost.Chosen is MoveToZone's (moveOne) and CreateCopy's, which
  -- Parun.EffectLintSpec fences, so a Create reads it as naming no host.
  mAttached <- specifiedHosts resolving legal chosen entry
  -- CR 508.4's rider, read ONCE ahead of the minting loop for mBlocked's
  -- reason.
  let mAttack = Common.entryAttack legal resolving entry gs
  -- PER CREATOR, every amount off the same pre-effect `gs` (CR 608.2h), so one
  -- seat's tokens cannot change how many the next seat gets; a kind it counts
  -- none of is not among them.
  let kindsFor creating = do
        CreatePart.MkCreatePart quantity card <- NonEmpty.toList (Create.parts payload)
        n <- Maybe.maybeToList (Common.evaluateForRecipient viewOf context gs resolving source creating quantity)
        Monad.guard (n > 0)
        pure (Common.bakeTokenCharacteristics (Quantity.evaluateFor viewOf context gs resolving source) (EntryRiders.characteristics frozen) (written card), Integer.toNaturalSaturating n)
      asked = fmap (\creating -> (creating, kindsFor creating)) creators
      -- CR 701.16a / 608.2c: an instruction performed several times makes one
      -- token each time, so each round is its own creation and event, by ruling
      -- (Tamiyo Meets the Story Circle, 2024-06-07). The
      -- marneus-calgar-draws-twice-as-* scenarios prove it. Every other Create
      -- is one round.
      rounds
        | investigate || individually = takeWhile (not . Foldable.null) (fmap (\i -> Maybe.mapMaybe (\(creating, kinds) -> fmap ((,) creating) (NonEmpty.nonEmpty (fmap (\(card, _) -> (card, 1)) (filter ((>= i) . snd) kinds)))) asked) [1 ..])
        | otherwise = [Maybe.mapMaybe (\(creating, kinds) -> fmap ((,) creating) (NonEmpty.nonEmpty kinds)) asked]
  -- ONE event for every token, kind and seat of a round (CR 603.6a, CR 608.2f),
  -- so a batch-scoped "one or more creatures enter" fires once for the lot:
  -- data/scenarios/card-trigger/cr-603-7b-two-goblins-entering-at-once-spend-the-boon-once.json.
  --
  -- CR 614.5 / 616.1: and one action (Event.together), so a row reaching
  -- several seats' tokens (Crafty Cutpurse) adds its one token once and is
  -- ordered once, each investigate or "individually" round apart. The scenario
  -- quina-adds-one-frog-to-the-treasures-rankle-and-torbran-has-each-player-create
  -- proves it.
  minted <- fmap Foldable.concat . Traversable.for rounds $ \round_ -> do
    -- CR 508.4 / 509.4: the riders put the tokens into combat once the action's
    -- have entered, so identical ones are still interchangeable as CR 613.7m
    -- orders them.
    made <- Event.simultaneously . Common.creatingIntoCombat mAttack mBlocked . Event.together . fmap Foldable.concat . Traversable.for round_ $ \(creating, kinds) ->
      -- CR 111: create the tokens under that player's control (CR 111.2)
      -- through the single funnel, every kind in the ONE call, so CR 614's
      -- token replacements get their one opportunity (CR 614.5):
      -- queen-allenal-adds-one-soldier-to-bestial-menace-s-three-kinds proves
      -- it. CR 110.5b: the funnel is handed the entry's tap state. CR 122.6's
      -- counters ride along through that rule's own door, so a counter
      -- replacement reaches them, in the counts freezeRiders settled above.
      Event.createTokens settle creating (fmap (\(card, n) -> (card, Nothing, n)) kinds) shown (EntryRiders.tapped entry) (EntryRiders.counters frozen) mAttached (Common.resolvingMarks resolving gs)
    -- CR 701.16a: each Clue asked for is one investigate by its creator, in
    -- APNAP order, so "investigate twice" is two. No scenario sees the count
    -- past the first: MTGJSON's cards reading "whenever you investigate" or
    -- "investigated" (2026-12-04) are Erdwal Illuminator, which reads only the
    -- first, and Wernog, Rider's Chaplain, which counts players.
    Monad.when investigate . Foldable.for_ round_ $ \(creating, _) ->
      State.modify' (Event.recordAct PlayerAction.Investigate creating)
    -- What this round's entries made follow it before the next, as they follow
    -- a finished instruction (Resolve.Effect.runEntryEffects). A fence: no
    -- scenario sees it. Then the board an intervening "if" reads for this round
    -- (CR 603.4), without the next one's token:
    -- cr-701-53a-portcullis-exiles-only-the-second-token-glistening-dawn-incubates
    -- proves it.
    Monad.when (investigate || individually) $ do
      Settle.entryEffects settle (const True)
      State.modify' Trigger.fileBoards
    pure made
  -- CR 607.2c / 607.5: `minted` were created with `source`.
  Monad.when linked (State.modify' (\g -> Foldable.foldr (Common.linkEntrant resolving source) g minted))
  Common.bindObjects resolving mSlot minted

-- CR 111.3 / 603.1: `card` with the triggered abilities of each of `lenders`
-- written onto every face, as it has them where it is (CR 613.1f), with the
-- delayed abilities they arm (Projection.lentTriggersOf). A keyword's triggered
-- abilities (CR 702.1) are among them, and its other abilities are not.
--
-- CR 702.1d: such a keyword is recorded (Face.lentKeywords), so the token has
-- it for a filter's "with [keyword]" (Keyword.heldBy) and the projection mints
-- its triggered abilities from the record. No CR 702 keyword states both a
-- triggered and an activated ability (Keyword.expansionOf), so the record lends
-- nothing else. The record is the token's text, so a merge, a text box exchange
-- and a text change carry it. The scenario
-- the-book-of-vile-darkness-s-vecna-has-modular-from-an-arcbound-worker-exiled-as-an-eye
-- proves it.
--
-- A perpetual loss follows the card into exile and is read:
-- patriars-humiliation/cr-613-1f-vecna-gains-nothing-of-a-humiliated-eye-of-vecna
-- proves it.
--
-- CR 608.2h: a card that has left exile lends what it had as it last existed
-- there. The scenario
-- the-book-of-vile-darkness-s-vecna-has-the-triggers-of-an-eye-of-vecna-that-has-left-exile
-- proves it.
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

-- Alchemy's conjure keyword action: digital-only, so no rule to cite. The result
-- is a CARD, not CR 111.1's token.
--
-- The COUNT is evaluated once off the pre-effect board (CR 608.2h). WHO conjures
-- is Create's creator read the same way, in APNAP order (CR 608.2f); a
-- battlefield arrival is ONE event for every conjurer's batch, and the cards
-- conjured are bound for a later clause (CR 603.7c).
-- data/scenarios/conjure/thendar-the-overminer-conjures-wastes-for-the-controller-of-the-destroyed-land.json
-- proves the conjurer is the land's controller rather than Thendar's.
conjure :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Conjure.Conjure Card.Type.Card -> Game.Type.Game ()
conjure settle resolving source controller legal chosen payload =
  let -- One conjurer's share of the arm: `conjuring` is who the cards are
      -- conjured for, owned by and, on the battlefield, controlled by, and `gs` the
      -- pre-effect board every count and pick reads, `attached` the hosts it names.
      conjureFor gs attached (Conjure.MkConjure quantity cards selection drafted destination _ _) conjuring = do
        let viewOf = Slots.effectViewOf resolving source legal gs
            context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
            -- Every arrival but the battlefield's is no zone change (CR 400.6,
            -- 603.6), so nothing triggers and nothing is revealed: the scenario
            -- data/scenarios/conjure/cr-603-6-*, a Planar Void, proves it. The
            -- BATTLEFIELD takes its own road below, since CR 616.1's entry loop
            -- and CR 603.6a's scan both have to see a permanent enter.
            --
            -- A stated library DEPTH is settled per card, as each lands, so a
            -- later card of the same conjure is placed in a library already
            -- holding the earlier ones; unproven, since no card in data/cards/
            -- conjures more than one card to a depth. A random depth is ASKED
            -- (Prompt.RandomNumber) over the k + 1 places a library of k other
            -- cards has, and never raised for one place. The scenarios
            -- data/scenarios/conjure/cr-701-9a-* and cr-701-20-* prove the two.
            -- The clamp of an answer outside the places is a regression fence.
            --
            -- The CANDIDATES of a WRITTEN conjure are picked over once per card
            -- conjured, and a random pick is ASKED rather than rolled
            -- (docs/design.md section 2.2). A one-candidate list raises no
            -- prompt; a name matching no candidate takes the head.
            --
            -- WHICH question is asked is the opcode's own field, and the two
            -- are not interchangeable (CR 701.9b): a random pick goes through
            -- Game.ask, since randomness is not CR 104.4b's optional action,
            -- and a chosen pick through Game.choose. The scenario
            -- a-printed-spellbook-picked-by-choice-is-offered-whole-and-the-card-its
            -- proves the chosen half reaches the answer rather than the head of
            -- the offer.
            --
            -- "X random cards" of a spellbook are X DISTINCT cards, and past the
            -- spellbook's size every card once
            -- (docs/decisions/whether-one-conjure-of-x-random-spellbook-cards-can-repeat-a-card.md).
            -- A one-card list is a card NAMED, conjured the whole count (Toralf's
            -- Disciple).
            --
            -- A DUPLICATE names objects already in the game, so `selection`
            -- asks nothing. Each named object is duplicated in turn, the whole
            -- count per object (Gyox, Brutal Carnivora), and the set is swept
            -- ONCE off the pre-effect board (CR 608.2f).
            --
            -- Duplicated is the object's COPIABLE values (CR 707.2), not the
            -- card printed under it. The PAIR of reads is CreateCopy's, less
            -- the CR 731.2i cut its token takes (Event.copiedTokenCard), and
            -- has to move together; both take CR 608.2h's last-known branch.
            -- Every later incarnation keeps those values (Object.duplicate);
            -- the scenario
            -- a-duplicate-of-a-clone-cast-and-resolved-is-the-piker proves it.
            duplicatesOf ref = Maybe.mapMaybe (\oid -> fmap (\card -> (card, Just (Event.copiedSnapshotWithLastKnown oid gs))) (Game.cardOfWithLastKnown oid gs)) (Slots.objectRefObjects legal resolving controller source gs ref)
            answered written answer = Maybe.fromMaybe (NonEmpty.head written) (Foldable.find (\candidate -> Common.conjuredName candidate == answer) (NonEmpty.toList written))
            -- The question `selection` names, put over a list of NAMES of two
            -- or more; a one-name list is taken outright.
            --
            -- A DRAFT first narrows the names to three drawn at random,
            -- distinct, each through Prompt.RandomCard. Three names or fewer
            -- are offered whole, no draw raised.
            -- data/scenarios/conjure/big-spender-drafts-the-chosen-card-of-three-drawn-at-random-from-its-spellbook.json
            -- proves both: a repeated draw and a choice outside the three are
            -- refused.
            offerOf names
              | drafted && Foldable.length names > 3 = Maybe.fromMaybe names . NonEmpty.nonEmpty <$> Game.drawDistinct Prompt.RandomCard 3 (NonEmpty.toList names)
              | otherwise = pure names
            pickName names = do
              offered <- offerOf names
              Maybe.fromMaybe (NonEmpty.head offered) <$> case selection of
                CardSelection.AtRandom -> Game.drawAmong Prompt.RandomCard (NonEmpty.toList offered)
                CardSelection.ByChoice -> Game.chooseAmong Prompt.ChooseConjuredCard conjuring (NonEmpty.toList offered)
            pickWritten written = fmap (\answer -> (answered written answer, Nothing)) (pickName (fmap Common.conjuredName written))
            -- One pick per card, the names drawn ahead of the first arrival.
            writtenPickers written count = case selection of
              CardSelection.AtRandom
                | not drafted && Foldable.length written > 1 -> fmap (\name -> pure (Just (answered written name, Nothing))) <$> Game.drawDistinct Prompt.RandomCard count (NonEmpty.toList (fmap Common.conjuredName written))
              _ -> pure (List.genericReplicate count (fmap Just (pickWritten written)))
            -- A REFERENCE pick (CR 108.1) asks the interpreter which of the
            -- reference's cards the filter admits -- ONCE, off the pre-effect board
            -- like the count -- then puts the written road's question over their
            -- names and looks the picked name up. Filtered, not trusted: an answer
            -- outside the names takes the head, and a card the lookup hands back
            -- that the filter does not admit is not conjured. A reference admitting
            -- nothing conjures nothing.
            referenceAmount from = FromReference.amount from >>= Common.evaluateForRecipient viewOf context gs resolving source conjuring
            pickReference predicate amount names = do
              found <- pickName names >>= Event.admittedReferenceCard predicate amount
              g <- State.get
              pure (fmap (\card -> (card, Nothing)) (found >>= (\x -> Game.cardOfPrinting x g)))
            referencePickers from count = do
              let amount = referenceAmount from
                  predicate = FromReference.filter from
              names <- Game.ask (Prompt.ReferenceCards predicate amount)
              pure $ case NonEmpty.nonEmpty (ListUtils.nubOrd names) of
                Nothing -> []
                Just offered -> replicate count (pickReference predicate amount offered)
            -- One pick per card conjured on the written and reference roads, and
            -- `n` entries per named object on the duplicate road, the whole count
            -- per object as the battlefield road below mints it. `pure` rather than
            -- a prompt for a duplicate: the object was named before the conjure ran.
            -- the scenario data/scenarios/conjure/gyox-conjures-one-duplicate-*.json proves the count reaches exile.
            pickers n = case cards of
              ConjureCards.Written written -> writtenPickers written (Integer.toNaturalSaturating n)
              ConjureCards.Duplicate ref -> pure (Foldable.concatMap (replicate (Integer.toIntSaturating n) . pure . Just) (duplicatesOf ref))
              ConjureCards.Reference from -> referencePickers from (Integer.toIntSaturating n)
            intoZone zone place n = fmap (Foldable.concatMap Maybe.catMaybes) (pickers n >>= traverse (\p -> p >>= traverse (\(card, copied) -> Event.conjure conjuring card copied zone LibraryPosition.defaultValue >>= \made -> made <$ Foldable.traverse_ place made) . Maybe.maybeToList))
            sink depth oid = do
              g <- State.get
              let places = Natural.length (Map.findWithDefault Seq.empty conjuring (GameState.library g))
              ordinal <- case depth of
                LibraryDepth.FromTop k -> pure k
                LibraryDepth.AtRandomInTop k -> case min k places of
                  reach
                    | reach < 2 -> pure 1
                    | otherwise -> fmap (max 1 . min reach) (Game.ask (Prompt.RandomNumber 1 reach))
              State.modify' (Game.sinkInLibrary (Natural.toIntSaturating ordinal - 1) conjuring oid)
            -- CR 508.4: into combat once the cards have entered, Create's road.
            onto entry n (card, copied) =
              Common.creatingIntoCombat
                (if ConjureEntry.attacking entry then Just AttackChoice.Any else Nothing)
                Nothing
                (Foldable.toList <$> Event.conjureOntoBattlefield settle conjuring card copied (Integer.toNaturalSaturating n) (ConjureEntry.tapped entry) attached)
        case Common.evaluateForRecipient viewOf context gs resolving source conjuring quantity of
          Just n
            | n > 0 -> case destination of
                ConjureDestination.Hand -> intoZone Zone.Hand (const (pure ())) n
                ConjureDestination.Library depth -> intoZone Zone.Library (\oid -> Foldable.traverse_ (\x -> sink x oid) depth) n
                ConjureDestination.Graveyard -> intoZone Zone.Graveyard (const (pure ())) n
                ConjureDestination.Exile -> intoZone Zone.Exile (const (pure ())) n
                -- One pick for the whole BATCH rather than one per card, which
                -- is the card conjureOntoBattlefield mints every member of its
                -- CR 614.12 entry loop from. Unprinted: several cards of a
                -- spellbook conjured onto the battlefield, which would be a
                -- pick each. Parun.EffectLintSpec's "no card conjures several
                -- picked cards but random or drafted spellbook cards off the
                -- battlefield" keeps it out of card data.
                --
                -- CR 110.5b's status (Foundry Groundbreaker's "tapped") reaches
                -- the mint rather than a tap afterwards, which the permanent's
                -- own CR 616.1 loop and every CR 603.6a watcher would have read
                -- as entering untapped.
                --
                -- Every batch enters at one moment, so `conjure`'s
                -- Event.together orders them all as one CR 613.7m batch: a
                -- regression fence, since no card in data/cards/ conjures a
                -- duplicate of two or more objects onto the battlefield.
                ConjureDestination.Battlefield entry -> case cards of
                  ConjureCards.Written written -> pickWritten written >>= onto entry n
                  ConjureCards.Duplicate ref -> Foldable.concat <$> traverse (onto entry n) (duplicatesOf ref)
                  ConjureCards.Reference from -> referencePickers from 1 >>= fmap Foldable.concat . traverse (\p -> p >>= fmap Foldable.concat . traverse (onto entry n) . Maybe.maybeToList)
          _ -> pure []
   in do
        gs <- State.get
        let conjurers = Common.apnapPlayersOf (Conjure.conjurer payload) legal resolving source controller gs
            batch = case Conjure.destination payload of
              ConjureDestination.Battlefield {} -> Event.simultaneously . Event.together
              _ -> id
        -- CR 303.4i's "attached to", read once ahead of the minting, Create's
        -- mAttached.
        attached <- case Conjure.destination payload of
          ConjureDestination.Battlefield entry -> traverse (hostsNamed resolving legal chosen) (ConjureEntry.attachedTo entry)
          _ -> pure Nothing
        conjured <- batch (Foldable.concat <$> traverse (conjureFor gs attached payload) conjurers)
        Common.bindObjects resolving (Conjure.slot payload) conjured

-- | CR 303.4i / 301.5e: the hosts an entry rider's slot names, for
-- Event.createTokens to judge: Nothing where the effect specified none, and
-- otherwise every host the slot names -- none for the rules' undefined object
-- (Preston Garvey, Minuteman at zero targets), several for Dunbarrow
-- Revivalist's "one of them", whose CR 608.2d choice among the legal hosts
-- Event.createTokens makes once the token exists.
specifiedHosts :: ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> EntryRiders.EntryRiders count ability -> Game.Type.Game (Maybe [Recipient.Recipient])
specifiedHosts resolving legal chosen entry = case EntryRiders.attachedTo entry of
  Nothing -> pure Nothing
  Just (EntryHost.Chosen {}) -> pure Nothing
  Just (EntryHost.Specified slot) -> Just <$> hostsNamed resolving legal chosen slot

-- | CR 303.4i: every object or player a slot names, as hosts. Selenia, the
-- Cursed Heart's scenario proves the player.
hostsNamed :: ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game [Recipient.Recipient]
hostsNamed resolving legal chosen slot = do
  objects <- Common.fromAmongMembers legal resolving chosen slot
  pure (fmap Recipient.ToObject objects <> Common.playersIn slot legal)

createCopy :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> CreateCopy.CreateCopy Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
createCopy settle resolving source controller legal chosen (CreateCopy.MkCreateCopy quantity original entry mSlot exceptions creator linked linkExiled) = do
  -- CR 108.1: a reference original is looked up, or picked, before the board
  -- is read, becomeCopy's posture below.
  outside <- referenceOriginal resolving source controller legal original
  -- Asked before the board is read (CR 608.2d), so Twilight Diviner's "a copy
  -- of one of them" is chosen. Common.LastKnown, since the copy only reads its
  -- pick: CR 608.2h's branch below answers for one that has left.
  sources <- case original of
    CopyOriginal.OfObject ref -> Common.askingObjects Common.LastKnown Nothing resolving source controller legal chosen ref
    CopyOriginal.Named _ -> pure []
    CopyOriginal.Defined _ -> pure []
    CopyOriginal.AtRandom _ -> pure []
  gs <- State.get
  -- CR 707.2 / 111.3: this many tokens per named permanent, carrying the copied
  -- permanent's COPIABLE values rather than its projection. All of it read off
  -- ONE `gs` (CR 608.2f).
  --
  -- The token's own card is the copied permanent's, so a reader going past the
  -- projection to Game.faceOf sees the same text the layer-1 snapshot does (CR
  -- 613.1a). CR 608.2h: both reads take the last known branch for a permanent
  -- already gone, and the pair has to move together.
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      -- CR 608.2h: the counters the copies enter with, settled ONCE off the
      -- pre-effect board, outside the loop over named permanents below.
      frozen = Common.freezeRiders viewOf context gs resolving source entry
      -- CR 508.4's rider, read ONCE off the pre-effect board for Create's
      -- reason.
      mAttack = Common.entryAttack legal resolving entry gs
      -- CR 111.2: whose copies, read the way Create's arm reads its creator.
      creators = Common.apnapPlayersOf creator legal resolving source controller gs
  -- CR 509.4's parenthetical, read the way Create's arm reads it and for the
  -- same reasons: the attacking creature the effect SPECIFIED, named by slot,
  -- once and ahead of the minting loop, through fromAmongMembers. Mirror
  -- Match's "a token that's a copy of that creature and that's blocking that
  -- creature" names the ForEach member it just copied, so the slot the ref
  -- reads and the slot this reads are one name.
  mBlocked <- case EntryRiders.blocking entry of
    Nothing -> pure Nothing
    -- CR 509.4's main clause: Combat asks the controller.
    Just EntryBlock.Chosen -> pure (Just BlockChoice.AnyAttacker)
    Just (EntryBlock.Specified blockedSlot) -> do
      named <- Common.fromAmongMembers legal resolving chosen blockedSlot
      pure $ case named of
        [attacker] -> Just (BlockChoice.SpecifiedAttacker attacker)
        _ -> Nothing
  -- CR 303.4i's specified host, read the way Create's arm reads it (Arna
  -- Kennerüd, Skycaptain's "attached to that creature").
  mSpecified <- specifiedHosts resolving legal chosen entry
  -- The count is Create's, read the same way and off the same `gs` (CR 707.1).
  minted <- case Quantity.evaluateFor viewOf context gs resolving source quantity of
    Just n
      | n > 0 ->
          -- CR 613.7m over copies of SEVERAL sources, which enter together:
          -- one batch across every createTokens call (Event.together).
          Event.simultaneously . Event.together . fmap Foldable.concat . Traversable.for creators $ \creating -> do
            -- CR 707.2 copies no counters, so the token arrives with what the
            -- EFFECT said alone (Littjara Mirrorlake), through
            -- Event.createTokens' own counter argument, CR 122.6's door, so CR
            -- 614.16's replacements see them.
            --
            -- CR 110.5b's tap state rides through the same funnel;
            -- Parun.EffectLintSpec lints that no CreateCopy in the pool sets a
            -- rider this arm does not read.
            --
            -- ONE call per creator, a lot per named permanent with the whole
            -- count: CR 614.12's entry loop is handed the batch, so the copies
            -- enter simultaneously and none may copy a sibling, and CR 616.1
            -- orders the lots' as-enters replacements (Event.enterLots). The
            -- scenario
            -- cr-616-1-second-harvest-s-splendor-copy-applied-first-notes-the-life-before-paying
            -- proves the order.
            --
            -- CR 707.9's exceptions are folded into the snapshot on the way in,
            -- so the excepted value is part of the token's own copiable values
            -- (CR 707.9b; Multiversal Recruitment). Nothing for the subject's
            -- own copiable values: CR 707.9c's retained original belongs to an
            -- object that already existed. Both faces of a double-faced copy
            -- take them (CR 707.8a).
            let except = Replacement.applyCopyExceptions source (Common.thisAbilitySource resolving gs) Nothing (Common.settleCopyExceptions (Quantity.evaluateFor viewOf context gs resolving source) exceptions)
                shapeOf (src, board) =
                  let copied = Event.copiedToken src board
                   in fmap (\card -> (card, Just copied {TokenCopy.values = except (TokenCopy.values copied), TokenCopy.turned = fmap except (TokenCopy.turned copied)}, Integer.toNaturalSaturating n)) (Event.copiedTokenCard src board)
                -- A reference original's values are read off a counterfactual
                -- board holding it (Event.mintOutside), becomeCopy's road, thrown
                -- away with the read. ONE pick for every creator and the whole
                -- count: no card in data/cards/ copies a reference card more than
                -- once per resolution, so this reading is a regression fence.
                counterfactual = fmap (\printingId -> Event.mintOutside controller printingId gs) outside
                originals = fmap (\src -> (src, gs)) sources <> Maybe.maybeToList counterfactual
            -- CR 303.4f's "any other applicable effects": the host the effect
            -- describes, drawn at random (Peacekeeper Avatar) from the Aura's
            -- own entryHostsFor off the counterfactual board, narrowed by the
            -- filter. Handed to createTokens as the one host it names, so CR
            -- 303.4g / 303.4i's "isn't created" is the funnel's own where none
            -- is legal.
            --
            -- Unprinted: a chosen host for an object in the game, or chosen by
            -- a player; Parun.EffectLintSpec keeps both out of card data, and a
            -- CreateCopy reads them as naming no host, Create's reading.
            attached <- case (EntryRiders.attachedTo entry, counterfactual) of
              (Just (EntryHost.Chosen CardSelection.AtRandom Nothing filter_), Just (subject, board)) -> do
                let offered = Maybe.mapMaybe Recipient.objectOf (Attach.entryHostsFor creating subject board)
                drawn <- Game.drawAmong Prompt.RandomObject (Slots.matchingFromAmong legal resolving controller source gs filter_ offered)
                pure (Just (fmap Recipient.ToObject (Maybe.maybeToList drawn)))
              _ -> pure mSpecified
            case NonEmpty.nonEmpty (Maybe.mapMaybe shapeOf originals) of
              Nothing -> pure []
              -- CR 508.4 / 509.4, Create's road.
              Just shapes -> Common.creatingIntoCombat mAttack mBlocked (Event.createTokens settle creating shapes Nothing (EntryRiders.tapped entry) (EntryRiders.counters frozen) attached (Common.resolvingMarks resolving gs))
    _ -> pure []
  -- Dance of Many's later abilities mean this token.
  Monad.when linked (State.modify' (\g -> Foldable.foldr (Common.linkEntrant resolving source) g minted))
  -- CR 607.1d / 607.2a: Hofri Ghostforge's tokens' "the exiled card" is the
  -- card this resolution exiled, so each token minted joins its link; a copy
  -- of a token is another object and reads nothing (Binding.isLinkedExile).
  -- Only a link already filed is joined: a card a replacement sent elsewhere
  -- is not in exile (CR 400.7).
  Foldable.for_ linkExiled $ \exiledSlot -> do
    exiled <- Common.fromAmongMembers legal resolving chosen exiledSlot
    let join link = link {ExileLink.tokens = ExileLink.tokens link <> Set.fromList minted}
    State.modify' (\g -> g {GameState.links = (GameState.links g) {Links.exiledWith = Foldable.foldr (Map.adjust join) (Links.exiledWith (GameState.links g)) exiled}})
  Common.bindObjects resolving mSlot minted

-- | CR 108.1: the card a copy's original names outside the game, interned --
-- the Oracle reference's card of that name, the effect's own defined card, or
-- one the reference admits chosen at random (Common.drawReferenceCards) -- and
-- Nothing for an object in the game. A reference admitting nothing copies
-- nothing (CR 111.12).
referenceOriginal :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> CopyOriginal.CopyOriginal Card.Type.Card -> Game.Type.Game (Maybe PrintingId.PrintingId)
referenceOriginal resolving source controller legal original = case original of
  CopyOriginal.Named name -> Game.lookUpCard name
  CopyOriginal.Defined card -> fmap Just (State.state (Game.intern (Printing.ofCard card)))
  CopyOriginal.OfObject _ -> pure Nothing
  CopyOriginal.AtRandom from -> Maybe.listToMaybe <$> Common.drawReferenceCards resolving source controller legal 1 from

becomeCopy :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> BecomeCopy.BecomeCopy Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
becomeCopy resolving source controller legal chosen (BecomeCopy.MkBecomeCopy original subjectRef duration exceptions newTargets) = do
  -- CR 108.1: a NAMED original is the card the Oracle reference gives the
  -- name, looked up before the board below is read. A DEFINED one is the
  -- effect's own card, interned as a token's is (Event.createTokens).
  named <- referenceOriginal resolving source controller legal original
  -- Asked before the board is read (CR 608.2d), createCopy's reason: Volatile
  -- Chimera's "choose a card at random". The scenario
  -- volatile-chimera-becomes-a-random-card-its-controller-exiled-before-the-game
  -- proves it.
  originals <- case original of
    CopyOriginal.OfObject ref -> Common.askingObjects Common.LastKnown Nothing resolving source controller legal chosen ref
    CopyOriginal.Named _ -> pure []
    CopyOriginal.Defined _ -> pure []
    CopyOriginal.AtRandom _ -> pure []
  let onStackIn g oid = Foldable.find ((== Zone.Stack) . Object.zone) (Game.lookupObject oid g)
      -- The copiable values, and the original's stack incarnation whose
      -- choices CR 707.2 hands on. A named, defined or random card's are
      -- Event.outsideSnapshot's; it is on no stack, so it hands on none.
      outside gs = fmap (\printingId -> (Event.outsideSnapshot controller printingId gs, Nothing)) named
      copiedOriginal gs = case original of
        CopyOriginal.OfObject _ -> case originals of
          [oid] -> Just (Event.copiedSnapshotWithLastKnown oid gs, onStackIn gs oid)
          _ -> Nothing
        CopyOriginal.Named _ -> outside gs
        CopyOriginal.Defined _ -> outside gs
        -- Unprinted: an effect making a permanent a copy of a random reference
        -- card, where a played card becomes one (Dakkon Blackblade Avatar,
        -- Cast.playedAsCopy); Parun.EffectLintSpec keeps it out of card data.
        CopyOriginal.AtRandom _ -> outside gs
  before <- State.get
  State.modify' $ \gs ->
    -- CR 707.1: each named subject becomes a copy of the ONE named original (CR
    -- 707.2), in whatever zone it already sits, no zone change happening (CR
    -- 707.4, 400.7). Both sides are enumerated ONCE off the same `gs` (CR
    -- 608.2f), so an illegal slot, a player recipient and a set that matched
    -- nothing copy nothing.
    --
    -- The snapshot is a VALUE, so CR 707.2b holds by construction. Written at
    -- layer 1 (CR 613.1a), so layers 2-7 re-apply over the new base (CR 707.4).
    -- WHERE it is written is what `duration` decides, below.
    --
    -- CR 707.9's exceptions are folded into the snapshot on the way in, so the
    -- excepted ability is part of the copy's own copiable values (CR 707.9a)
    -- rather than an effect layered over them.
    --
    -- "This ability" is the RESOLVING object's own (thisAbilitySource), read
    -- where CR 602.2a and CR 603.3 already carry it, since its source may have
    -- left (CR 113.7a).
    case copiedOriginal gs of
      Just (copied, mOriginal) ->
        let -- PER SUBJECT, because CR 707.9c's retained original value is the
            -- subject's own (Vesuvan Doppelganger's "it doesn't copy that
            -- creature's color"), and CR 707.4's road names a set. Read off
            -- the pre-effect `gs` like everything else here (CR 608.2f), so a
            -- subject written earlier in the fold does not change what a later
            -- one retains.
            snapshotFor subject = Replacement.applyCopyExceptions source (Common.thisAbilitySource resolving gs) (Just (Event.copiedSnapshot subject gs)) settled copied
            settled = Common.settleCopyExceptions (Quantity.evaluateFor (Slots.effectViewOf resolving source legal gs) (Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)) gs resolving source) exceptions
            write subject = Map.adjust (\o -> o {Object.bindings = Binding.setCopy (snapshotFor subject) (Object.bindings o)}) subject
            subjects = Slots.objectRefObjects legal resolving controller source gs subjectRef
            -- CR 707.2's second half, for a subject on the STACK: it acquires
            -- the original's "choices made when casting or activating it" --
            -- none when the original is not on the stack. Off the pre-effect
            -- `gs` for the reason above.
            acquire g = Foldable.foldr acquireOne g (filter (Maybe.isJust . onStackIn gs) subjects)
            acquireOne subject g =
              let g1 = g {GameState.objects = Map.adjust (Common.acquireChoices (PC.spell (snapshotFor subject)) (Game.acquisitionOf subject g) mOriginal) subject (GameState.objects g)}
               in maybe g1 (\o -> Common.rearmStackExile subject (snapshotFor subject) o g1) (Game.lookupObject subject g1)
         in case duration of
              -- CR 707.3: the card states no ending, so the copiable values go
              -- onto the subject itself (Binding.setCopy) and nothing has to
              -- remember them. CR 613.7 puts them over any stored row already
              -- covering the subject (Game.supersedeStoredCopies). CR 607.5:
              -- the abilities they bring are an acquisition of their own,
              -- named by a fresh timestamp, so nothing noted for the ones
              -- they replace is linked to them.
              Nothing ->
                let (ts, gs1) = Game.freshTimestamp gs
                    acquired o = o {Object.acquisition = Acquisition.Copied ts}
                 in acquire (Game.supersedeStoredCopies (Set.fromList subjects) gs1 {GameState.objects = Foldable.foldr (\subject -> Map.adjust acquired subject . write subject) (GameState.objects gs1) subjects})
              Just stated -> case Expiry.arm (Just resolving) legal controller source stated gs of
                -- CR 611.2b: the duration never started, so nothing is stored.
                Nothing -> gs
                Just expiry ->
                  -- CR 611.2c: the swept ids are frozen into the stored row,
                  -- so the set never changes afterwards. ONE timestamp over
                  -- the whole sweep, as ModifyTarget's arm takes, and the
                  -- sweep is split into a row per DISTINCT snapshot only
                  -- because CR 707.9c's retained value is each subject's own
                  -- -- two subjects sharing a snapshot share a row.
                  let (ts, gs1) = Game.freshTimestamp gs
                      row (pc, oids) =
                        ActiveCopy.MkActiveCopy
                          { ActiveCopy.source = source,
                            ActiveCopy.timestamp = ts,
                            ActiveCopy.expiry = expiry,
                            ActiveCopy.covers = CopyCoverage.These oids,
                            ActiveCopy.snapshot = pc,
                            ActiveCopy.turned = Nothing,
                            ActiveCopy.up = Nothing
                          }
                      rows = fmap row . Map.toList . Map.fromListWith Set.union $ fmap (\subject -> (snapshotFor subject, Set.singleton subject)) subjects
                   in acquire gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.copyEffects = rows <> StoredEffects.copyEffects (GameState.stored gs1)}}
      Nothing -> gs
  -- CR 707.10c's "its controller may choose new targets for it": each subject
  -- on the stack, asked of that spell's controller (CR 405.4), once it is the
  -- copy. Transcantation's ruling makes the prompt the spell's only road back
  -- to a target; one left without any doesn't resolve (CR 608.2b,
  -- Resolve.targetsAllIllegal). Through the re-aim's funnel, so a target
  -- chosen this way becomes one (CR 601.2c's event) for ward and Psychic
  -- Battle; data/scenarios/psychic-battle's Transcantation case proves it.
  Foldable.for_ (if newTargets then fmap snd (copiedOriginal before) else Nothing) $ \mOriginalOf ->
    Foldable.for_ (filter (Maybe.isJust . onStackIn before) (Slots.objectRefObjects legal resolving controller source before subjectRef)) $
      Common.retargetOne (\spellController -> Common.chooseNewTargetsFor (Maybe.isNothing mOriginalOf) source spellController spellController) True source

-- CR 113.6g: the object's own "can't be copied". A spell's is read off its
-- projection, so a copy effect's values (CR 707.2) and a layer-6 wipe (CR
-- 613.1f) both reach it, through last known information, since a ref can name a
-- spell that has left the stack (CR 608.2h). data/scenarios/transcantation
-- proves the copy. An activated ability has no card (CR 113.1c), so its own is
-- read off the ability its Source carries;
-- data/scenarios/gogo-master-of-mimicry proves it. No triggered ability says
-- it.
cantBeCopied :: ObjectId.ObjectId -> Object.Object -> StackObjectKind.StackObjectKind -> GameState.GameState -> Bool
cantBeCopied oid obj kind gs =
  Copyability.CantBeCopied == case kind of
    StackObjectKind.Spell -> PC.copyability (Projection.projectWithLastKnown Map.empty oid gs)
    StackObjectKind.ActivatedAbility -> case Object.source obj of
      Source.OfAbility a -> ActivatedAbility.copyability (ActivatedAbilitySource.ability a)
      _ -> Copyability.Copyable
    StackObjectKind.TriggeredAbility -> Copyability.Copyable

copyStackObject :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> CopyStackObject.CopyStackObject (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
copyStackObject resolving source controller legal (CopyStackObject.MkCopyStackObject ref targets quantity copierRef exceptions mSlot carrierRef) =
  let each :: [a] -> (a -> Game.Type.Game [b]) -> Game.Type.Game [b]
      each xs f = Foldable.concat <$> traverse f xs
      -- CR 614.1a: copying a SPELL is an instruction a row can resize (Twinning
      -- Staff), proposed once its count is known: the copies every plan above
      -- yields. Each copy a row adds keeps the original's decisions (CR 707.10;
      -- docs/decisions/what-an-additional-copy-of-a-spell-targets.md), and
      -- its copier places it among the others (Twinning Staff's ruling), asked
      -- as how many go onto the stack ahead of it. An ability's copies propose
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
        -- CR 707.10: `quantity` copies of each named object, each put onto the
        -- stack. The objects and the count are read ONCE off this `gs` (CR
        -- 608.2f, 608.2h); each copy is then minted against the live state,
        -- since a fresh id and a fresh timestamp are both counters the previous
        -- mint moved.
        --
        -- `copier` is who puts the copy onto the stack, so its owner,
        -- controller and CR 707.10c chooser (Meletis Charlatan), by default the
        -- resolving controller.
        --
        -- CR 405.3 / 101.4: each copier in turn order from the active player,
        -- the active team's in the order it likes (CR 805.6), puts every copy
        -- it controls onto the stack before the next copier does (Curse of
        -- Echoes' ruling). data/scenarios/curse-of-echoes-* prove it.
        let copiers = Common.apnapPlayersOf copierRef legal resolving source controller gs
            originals = Common.copyStackSubjects legal resolving controller source gs ref
            measure = Quantity.evaluateFor (Slots.effectViewOf resolving source legal gs) (Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)) gs resolving source
            copies = maybe 0 Integer.toIntSaturating (measure quantity)
            stated = Common.settleCopyExceptions measure exceptions
            overCopiers act = Event.inActiveTeamOrder (\_ _ -> True) copiers act []
        minted <- overCopiers $ \copier made -> do
          planned <- each originals $ \original ->
            -- CR 707.10's nouns: a spell (Game.isSpell) or an activated or
            -- triggered ability (Game.isAbility), each classifying off the
            -- object's ZONE and its Source. Every other LIVE object copies
            -- nothing: a card is CR 707.12's or 707.13's act, and a permanent
            -- the CreateCopy and BecomeCopy opcodes' subject.
            --
            -- Over an object that has LEFT the stack, CR 608.2h's last known
            -- information, which Snapshots.stackArchive keeps and the live
            -- board cannot. An effect that ARMED a copier files its own reading
            -- there (CR 702.50a's epic ability), so nothing here cases on which
            -- keyword armed it. WHICH archived object a ref can name is
            -- copyStackSubjects' question.
            each (Foldable.toList (if Game.isSpell original gs || Game.isAbility original gs then Game.lookupObject original gs else Map.lookup original (Snapshots.stackArchive (GameState.snapshots gs)))) $ \obj ->
              -- CR 113.6g: a spell or ability whose own ability says it can't be copied
              -- yields no copy, read off `gs` with the objects.
              -- data/scenarios/choreographed-sparks and
              -- data/scenarios/gogo-master-of-mimicry prove it.
              each (Foldable.toList (Common.copyOnStackOf (Object.source obj))) $ \(copySource, kind) -> do
                let -- CR 707.10's copy, built once for the real mint below and once for
                    -- CR 707.10e's legality check (Common.copyStatedTargets). It
                    -- IS the copied object with the few things CR 707.10 names
                    -- overwritten, so a new decision field is copied by
                    -- construction. Owner and controller are the seat `copier`
                    -- named; an ability object's owner is its controller. Damage,
                    -- counters and designations are zeroed, though nothing on the
                    -- stack carries any.
                    --
                    -- CR 707.2's copiable values are stamped for a SPELL only, an
                    -- ABILITY having no card behind it (CR 405.1); that no
                    -- ability copy is stamped is a REGRESSION FENCE. Read LIVE,
                    -- not last-known, except that an ARCHIVED spell re-stamps the
                    -- snapshot it was filed with.
                    --
                    -- CR 707.9's exceptions are folded into the snapshot on the way
                    -- in, exactly as the BecomeCopy arm above folds them, so Double
                    -- Major's "except it isn't legendary" is part of the copy's own
                    -- copiable values (CR 707.9b) and survives CR 707.10f's token.
                    -- `own` is Nothing for CreateCopy's reason: a copy put onto the
                    -- stack has no previous copiable values for CR 707.9c to retain.
                    --
                    -- CR 707.10g: a copy of a double-faced spell has both faces, so
                    -- the other face's values are stamped beside the shown one's,
                    -- for Game.turnedObject to swap in. data/scenarios/ertais-meddling's
                    -- Delver of Secrets case proves it of an archived original, and
                    -- double-major-copies-a-delver-of-secrets-spell-as-a-token-that-transforms
                    -- of a live one.
                    --
                    -- A raised intensity is not among them:
                    -- docs/decisions/what-intensity-a-copy-of-a-spell-has.md.
                    except = Replacement.applyCopyExceptions source (Common.thisAbilitySource resolving gs) Nothing (fmap settled stated)
                    -- CR 707.9b: a starting loyalty of X is the copied spell's X, a
                    -- number that copies of the copy take too:
                    -- docs/decisions/what-loyalty-a-copy-of-ob-nixilis-the-adversarys-token-enters-with.md.
                    settled exception = case exception of
                      CopyException.SetLoyalty Loyalty.Variable -> CopyException.SetLoyalty (Loyalty.Literal (Maybe.fromMaybe 0 (Binding.amountOf Binding.variableX (Object.bindings obj))))
                      _ -> exception
                    stampCopiable = case kind of
                      StackObjectKind.Spell | Maybe.isJust (Game.lookupObject original gs) -> let copied = Event.liveCopiedToken original gs in Binding.setTurnedCopy (fmap except (TokenCopy.turned copied)) . Binding.setOwnCopy (except (TokenCopy.values copied))
                      -- An ARCHIVED spell's exceptions are re-folded over the snapshot
                      -- Snapshots.stackArchive holds. A REGRESSION FENCE rather than a
                      -- proved line: no effect on a road to the archive carries an exception --
                      -- rule 702.50a's epic writes its own into the archived snapshot
                      -- (Keyword.withoutEpic), and a copy-this-spell keyword trigger
                      -- (Parun.Engine.Keyword.copiesOf) states none.
                      StackObjectKind.Spell -> maybe id (\pc -> Binding.setTurnedCopy (fmap except (Binding.turnedCopyOf (Object.bindings obj))) . Binding.setOwnCopy (except pc)) (Game.copyStampOf obj)
                      StackObjectKind.ActivatedAbility -> id
                      StackObjectKind.TriggeredAbility -> id
                    -- CR 201.5's slot. A copy of an ABILITY keeps the original's
                    -- `self` (CR 707.10b); a copy of a SPELL is itself the object
                    -- its text is on, so its `self` is the copy. CR 602.2a's
                    -- thisAbility slot is re-stamped with the copy's id:
                    -- data/scenarios/copy's Forsworn Paladin case proves the aim
                    -- moved, and its CR 707.10b Stifle cases that it answers once
                    -- the original has left the stack.
                    stampSelf copyId = case kind of
                      StackObjectKind.Spell -> Binding.setTriggerSource copyId
                      StackObjectKind.ActivatedAbility -> Binding.setThisAbility copyId
                      StackObjectKind.TriggeredAbility -> Binding.setThisAbility copyId
                    -- CR 607.5: the acquisition `obj` reads its choices by, a stored
                    -- copy row's where one covers it (Game.acquisitionOf); an archived
                    -- original's own, as it left the stack.
                    acquired = maybe (Object.acquisition obj) (const (Game.acquisitionOf original gs)) (Game.lookupObject original gs)
                    -- The copy minted as `copyId` at `ts`, its target slots `aimed` over
                    -- the copied decisions.
                    copyObject copyId ts aimed =
                      -- CR 707.10: a copy of a spell is no card. Its choices are
                      -- the ones `obj` made under the acquisition it reads them
                      -- by, re-keyed for the copy's Own below. data/scenarios/copy's
                      -- Twincast copy of a spell that became a copy of Liquid Fire
                      -- is the proof.
                      (Game.setSource copySource (Game.rekeyChoices acquired Acquisition.Own obj))
                        { -- CR 707.10 puts the copy ONTO THE STACK, so the zone is the
                          -- opcode's own rather than the copied object's -- which the
                          -- guard above has already established was the stack.
                          Object.zone = Zone.Stack,
                          Object.owner = copier,
                          Object.enteredUnder = Just copier,
                          Object.timestamp = ts,
                          Object.damage = 0,
                          Object.damageBySource = Map.empty,
                          Object.counters = Map.empty,
                          Object.counterTimestamps = Map.empty,
                          Object.designations = Set.empty,
                          -- CR 701.37c's X rides the designation, so it is zeroed
                          -- with it -- `designations` above, same sentence.
                          Object.designationValues = Map.empty,
                          Object.storedResults = Map.empty,
                          -- CR 707.10: the copy is created with these values.
                          Object.acquisition = Acquisition.Own,
                          -- CR 707.10 copies the alternative cost, but a copy isn't
                          -- CAST, so it keeps evoke's record and not escape's.
                          -- Object.castInstance comes over with it: a copy lacking
                          -- that instance (CR 707.2) arms nothing.
                          Object.castUsing = Keyword.copiedCastUsing (Object.castUsing obj),
                          -- CR 707.10: a copy isn't cast, so it was cast from no zone
                          -- (Filter.WasCastFrom). data/scenarios/planechase/cr-707-10-a-double-major-copy-of-a-caldaia-blitzed-giant-gets-neither-haste-nor-sacrifice.json
                          -- is the proof.
                          Object.castFrom = Nothing,
                          Object.castFromPileOf = Nothing,
                          -- CR 702.143c's foretold spell is one that "was a foretold
                          -- card before it was cast", and a copy was neither a card
                          -- nor cast (CR 707.10), so it was not foretold.
                          Object.foretold = Nothing,
                          -- CR 707.2: a keyword another object granted the
                          -- spell (CR 400.7g) is no copiable value. The
                          -- scenario
                          -- tannuk-steadfast-seconds-warp-is-not-copied-so-a-double-major-token-stays
                          -- proves it. Object.spliced comes over: splicing is a
                          -- choice made while casting (CR 601.2b, 707.10;
                          -- Everdream's ruling of 2019-06-14), which the
                          -- scenario
                          -- cr-707-10-a-copy-of-a-spliced-spell-has-the-spliced-text
                          -- proves.
                          Object.castGrants = [],
                          -- CR 123.1: stickers are not copiable. A regression
                          -- fence: no unit-1 board copies a stickered spell.
                          Object.stickers = Seq.empty,
                          -- CR 707.2: face-down status is not copied, though the
                          -- values it gives are, so a copy of a face-down spell is
                          -- a face-up nameless 2/2 that cannot be turned face up
                          -- (CR 707.2's Clone example; Ertai's Meddling's ruling).
                          -- data/scenarios/double-major-copies-a-face-down-spell-as-a-face-up-nameless-two-two-token
                          -- and data/scenarios/ertais-meddling's face-down case
                          -- prove it.
                          Object.facing = Facing.FaceUp,
                          -- CR 400.7d's record of what PAID, which CR 707.10
                          -- does not carry across: its objects-used-to-pay
                          -- sentence stops at objects, and mana isn't one.
                          -- data/scenarios/copy's Forsworn Paladin case proves
                          -- it.
                          Object.manaSpent = Mana.Type.MkMana [],
                          -- CR 707.10 likewise of the share of it spent on {X}.
                          -- data/scenarios/soul-burn's "sacrificing K'rrik" copy
                          -- is the proof.
                          Object.manaSpentOnX = Nothing,
                          -- CR 601.2b's record of how many Phyrexian symbols
                          -- were announced for life: rule 702.150a's compleated
                          -- asks about "the player who cast it", and a copy
                          -- isn't cast (CR 707.10). `announcedX` is carried
                          -- because CR 707.10 names the value of X outright,
                          -- and CR 107.3m reads it without asking who cast it.
                          -- data/scenarios/copy/cr-707-10-702-150a-a-copy-of-a-compleated-planeswalker-spell-enters-with-printed-loyalty.json
                          -- proves it.
                          Object.phyrexianLifePaid = 0,
                          -- CR 109.5's "you" is RE-STAMPED: the original's
                          -- names its caster or activator, and CR 707.10 makes
                          -- the copy's controller the seat `copier` named. Only
                          -- the RESERVED slots can need a write, this one and
                          -- `stampSelf`'s; every other binding is a DECISION,
                          -- which CR 707.10 copies verbatim, an ability's self
                          -- slot included (CR 707.10b).
                          --
                          -- CR 707.10d's and CR 707.10e's targets go over the
                          -- copied decisions where the effect chose them, and
                          -- are empty otherwise.
                          Object.bindings = Binding.setYou copier (stampSelf copyId (stampCopiable (Map.union aimed (Object.bindings obj))))
                        }
                    -- CR 707.10e: the copy as it would be put onto the stack, in no
                    -- zone's list as lastKnownOriginal puts an archived original, so
                    -- legality is judged off the copy's own characteristics (CR 707.2).
                    unminted board =
                      let (copyId, board1) = Game.freshObjectId board
                          (ts, _) = Game.freshTimestamp board1
                       in (copyId, board {GameState.objects = Map.insert copyId (copyObject copyId ts Map.empty) (GameState.objects board)})
                -- CR 707.10's answers, as the target maps to write: one EMPTY
                -- map where the copy keeps the copied decisions (rule 707.10c
                -- included, its offer below being a separate act), CR 707.10d's
                -- one map per candidate, in the order its controller chose, and
                -- CR 707.10e's single map for the target the effect states. An
                -- empty LIST is how the latter two say "a copy isn't created".
                -- Each map is paired with whether a player chose its targets
                -- (BecameTarget.chosen): rule 707.10c's controller does, and
                -- rule 707.10e's between targets a replacement multiplied or
                -- where the effect's own choice named the target
                -- (Common.copyStatedTargets).
                planned <- each
                  (Monad.void (filter (\_ -> not (cantBeCopied original obj kind gs)) [1 .. copies]))
                  $ \() -> case targets of
                    CopyTargets.Copied -> pure [(Map.empty, False)]
                    CopyTargets.ChosenByController -> pure [(Map.empty, True)]
                    CopyTargets.ForEach candidates -> fmap (fmap (\retarget -> (retarget, False))) (Common.copyForEachTargets controller copier resolving source legal original candidates)
                    CopyTargets.Stated newRef -> Common.copyStatedTargets controller copier resolving source legal unminted newRef
                arranged <- additionalCopies copier original kind planned
                -- Ertai's Meddling's carrier, the card put onto the stack as
                -- the copy, read off the pre-effect `gs`: one card, taken by
                -- the first copy the effect itself makes. This is copying
                -- (docs/decisions/ertais-meddling-returns-a-spell-by-copying-it.md),
                -- so the events below are a copy's and Twinning Staff adds a
                -- cardless one, which
                -- data/scenarios/ertais-meddling/twinning-staff-adds-a-cardless-copy-to-ertais-meddlings-returned-spell
                -- proves. A carrier naming no card makes no copy.
                let carried = foldMap (take 1 . Slots.objectRefObjects legal resolving controller source gs) carrierRef
                    carriers = if Maybe.isJust carrierRef && Foldable.null carried then [] else arranged
                    assign spare ((retarget, chose), additional) =
                      let (mine, rest) = if additional then (Nothing, spare) else (Maybe.listToMaybe spare, drop 1 spare)
                       in (rest, (original, put mine retarget chose additional))
                    put mine retarget chose additional = do
                      -- CR 707.10d / 707.10e with CR 115.7f: a target the effect re-aims
                      -- takes the replaced target's part of the division, reaimDivisions'
                      -- reading. An answer handing out other parts keeps the targets
                      -- alone, a regression fence: every pool copier re-aims one target,
                      -- which asks nothing. data/scenarios/divide's Precursor Golem case
                      -- proves the part carried.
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
                        -- The card itself moves onto the stack under the copier (CR
                        -- 400.7's new object, through the zone-change funnel), then takes
                        -- the copy's characteristics and decisions. It stays a card: its
                        -- Source, CR 108.3's owner and its identity are the arrival's.
                        Just card -> do
                          moved <- Event.changeZoneEntering Settle.none card Zone.Stack LibraryPosition.defaultValue EntryRiders.defaultValue (Just copier)
                          gsMoved <- State.get
                          case filter ((== Zone.Stack) . Object.zone . snd) (Maybe.mapMaybe (\sid -> fmap ((,) sid) (Game.lookupObject sid gsMoved)) (Foldable.toList moved)) of
                            (sid, arrival) : _ -> do
                              let carriedCopy = (copyObject sid (Object.timestamp arrival) aimed) {Object.source = Object.source arrival, Object.identity = Object.identity arrival, Object.owner = Object.owner arrival}
                              let placedCopy = gsMoved {GameState.objects = Map.insert sid carriedCopy (GameState.objects gsMoved)}
                              -- CR 702.34a's exile-as-it-leaves rides the copied cast
                              -- record (Object.castUsing): a card returned after a
                              -- flashback cast is exiled again (Ertai's Meddling's
                              -- ruling). A cardless copy has no card to exile.
                              State.put (Common.rearmStackExile sid (Event.copiedSnapshot sid placedCopy) carriedCopy placedCopy)
                              pure (Just sid)
                            [] -> pure Nothing
                      Traversable.for (Foldable.toList placed) $ \copyId -> do
                        Monad.when (kind == StackObjectKind.Spell) (State.modify' (Game.sharePaidExiles acquired original copyId))
                        -- CR 707.10c's chooser is the COPY's controller and not the
                        -- copying effect's: Meletis Charlatan's "that player may
                        -- choose new targets for the copy". Proved by
                        -- data/scenarios/copy's
                        -- cr-707-10-the-charlatan-s-copy-is-bob-s-and-bob-chooses-its.
                        -- An additional copy is offered it whatever the effect says
                        -- (Twinning Staff's ruling).
                        Monad.when (additional || targets == CopyTargets.ChosenByController) (Common.chooseNewTargetsFor False source copier copier copyId)
                        -- CR 115.1 / 707.10c: each target becomes a target of
                        -- the copy, and CR 702.21a's ward fires on it. EVERY
                        -- target, not only the re-chosen ones, since the copy
                        -- is itself a spell or ability (CR 707.10), so read
                        -- back off the board AFTER the re-target above.
                        --
                        -- CHOSEN only where a player decided them (`chose`), an
                        -- additional copy's offer included: Psychic Battle's "a
                        -- player chooses" does not see CR 707.10d's or
                        -- 707.10e's fixed targets, nor a copy whose effect
                        -- offers no new targets, which ward still does
                        -- (docs/decisions/which-targets-trigger-psychic-battle.md).
                        -- data/scenarios/psychic-battle's Precursor Golem and
                        -- Frontline Heroism cases prove it.
                        gsCopied <- State.get
                        Event.becameTarget gsCopied copyId kind copier Nothing (chose || additional) (Slots.targetsOnStack copyId gsCopied)
                        -- CR 707.10: a copy of a SPELL put onto the stack, which is not a
                        -- cast, is the event magecraft's "or copy" watches (SpellCast.copies).
                        -- An ABILITY's copy put onto the stack is Grip of Chaos's arrival
                        -- (TriggerCondition.PutOntoStack), proved by data/scenarios/grip-of-chaos.
                        State.modify' . Event.recordEvent $
                          if kind == StackObjectKind.Spell
                            then GameEvent.SpellCopied (SpellWasCopied.MkSpellWasCopied copier copyId)
                            else GameEvent.AbilityPutOntoStack (AbilityPutOntoStack.MkAbilityPutOntoStack copier copyId)
                        pure copyId
                pure (snd (Traversable.mapAccumL assign carried carriers))
          -- CR 405.3: the copies of several originals go on the stack in the order
          -- their controller chooses, first lowest (Display of Power's ruling),
          -- one question over every copy, so a second copy of one original may go
          -- between two of another (Finale of Promise). Copies of one original
          -- alone are in the order already chosen for them above.
          -- data/scenarios/display-of-power-puts-its-copies-on-the-stack-in-the-order-their-controller-chooses
          -- proves it.
          ordered <- if Set.size (Set.fromList (fmap fst planned)) > 1 then Common.askOrder resolving copier (Recipient.ToObject . fst) planned else pure planned
          fmap (made <>) (each ordered snd)
        -- The copies made, for a later instruction to name: Spinerock Tyrant's
        -- "those spells gain wither". data/scenarios/spinerock-tyrant proves it.
        Common.bindObjects resolving mSlot minted

-- CR 115.7d over each named spell or ability still on the stack, asked of each
-- player `chooser` names as the instruction begins (CR 608.2h), nobody where
-- it names none: Psychic Battle's tie.
chooseNewTargets :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ChooseNewTargets.ChooseNewTargets -> Game.Type.Game ()
chooseNewTargets resolving source controller legal (ChooseNewTargets.MkChooseNewTargets ref chooser) = do
  gs <- State.get
  Foldable.for_ (Slots.playerRefPlayers legal resolving source controller gs chooser) $ \who ->
    Monad.void $ Common.retargetEach (Common.chooseNewTargetsFor False source who) True legal resolving controller source ref

-- CR 115.7a / 115.7b, the same walk with the stricter re-aim. `onto` and
-- `barred` are read once, against the resolving effect's own bindings.
--
-- A player picks the new target unless it is drawn at random (Grip of Chaos) or
-- `onto` names it (Spellskite) rather than describing a kind to pick from, a
-- Filter sweep (Meddle's "another creature"), however many it admits: one legal
-- option is still picked
-- (docs/decisions/which-targets-trigger-psychic-battle.md).
changeTargets :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ChangeTargets.ChangeTargets -> Game.Type.Game ()
changeTargets resolving source controller legal (ChangeTargets.MkChangeTargets ref count onto barred selection) = do
  gs <- State.get
  let names r recipients = case recipients of
        RecipientRef.Players who -> Foldable.any (\x -> Foldable.elem x (Slots.playerRefPlayers legal resolving source controller gs who)) (Recipient.playerOf r)
        RecipientRef.Permanents objects -> Foldable.any (\x -> Foldable.elem x (Slots.objectRefObjects legal resolving controller source gs objects)) (Recipient.objectOf r)
      named r = Foldable.all (names r) onto && not (Foldable.any (names r) barred)
      describes recipients = case recipients of
        RecipientRef.Permanents (ObjectRef.EachMatching _) -> True
        _ -> False
      picked = selection == CardSelection.ByChoice && Foldable.all describes onto
  drew <- Common.retargetEach (Common.changeTargetsFor count named selection source controller) picked legal resolving controller source ref
  -- One instruction's draws, however many objects they re-aimed (Chef's Kiss's
  -- "the spell and the copy").
  Monad.when (Foldable.or drew) (State.modify' (Event.recordAct PlayerAction.SelectTargetAtRandom controller))

-- CR 107.3a: each named object still on the stack takes its new X; one that
-- left keeps no X to change. A stated quantity is read once, as the
-- instruction begins (CR 608.2h), and a negative one is CR 107.1b's 0; a
-- multiple is of each object's own X as it is applied.
setX :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SetX.SetX -> Game.Type.Game ()
setX resolving source controller legal (SetX.MkSetX value ref) = do
  gs <- State.get
  let evaluated quantity = fmap Integer.toNaturalSaturating (Quantity.evaluateFor (Slots.effectViewOf resolving source legal gs) (Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)) gs resolving source quantity)
      newX = case value of
        NewX.Becomes quantity -> const (evaluated quantity)
        NewX.Multiplied factor -> \obj -> Just (factor * Maybe.fromMaybe 0 (Binding.amountOf Binding.variableX (Object.bindings obj)))
      put obj = maybe obj (\n -> obj {Object.bindings = Map.insert Binding.variableX (Binding.toAmount n) (Object.bindings obj)}) (newX obj)
      onStack oid = Foldable.elem oid (TurnRegisters.stack (GameState.turn gs))
      named = filter onStack (Slots.objectRefObjects legal resolving controller source gs ref)
  State.modify (\g -> g {GameState.objects = Foldable.foldl' (flip (Map.adjust put)) (GameState.objects g) named})

armDelayedTrigger :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ArmDelayedTrigger.ArmDelayedTrigger (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
armDelayedTrigger resolving source controller legal arm@(ArmDelayedTrigger.MkArmDelayedTrigger name onset duration _ boon) = do
  gs <- State.get
  -- CR 608.2h's last-known fallback, and not belt and braces: the source can
  -- have left an opcode earlier in this same list, CR 400.7 having deleted the
  -- id `source` names. CR 603.7: a rule 702 keyword has no card text to declare
  -- the far end in, so a name a minted ability arms resolves against rule 702's
  -- own roster instead; the two namespaces are kept disjoint by Parun.CardSpec.
  case Foldable.asum [Projection.armedDelayedAbility resolving source arm gs, Keyword.mintedDelayedAbility name] of
    -- For a CARD's name the dataflow lint makes a dangling one a failing test,
    -- and this arm only keeps the executor total. A MINTED name has no such
    -- lint, so a forgotten roster row lands here and does nothing.
    Nothing -> pure ()
    Just ability ->
      -- CR 603.7d-f: the controller is the player who controlled the spell or
      -- ability AS IT RESOLVED, baked in now. A boon's holder replaces it, CR
      -- 114.2's "gets an emblem" reading of "gets a one-time boon"; one naming
      -- no single seat arms nothing. The entry is marked a boon for
      -- Quantity.Boons. Its source stays CR 603.7d's
      -- (docs/decisions/which-object-a-one-time-boons-damage-comes-from.md).
      -- The onset and the duration stay the arming text's, whose "you" is still
      -- the resolution's controller. The scenario "Loch Larent's boon makes the
      -- opponent's next creature spell enter tapped and stunned" proves it.
      --
      -- Binding.announcedTargets is left behind: it serves CR 601.2h's payment,
      -- and a copy given new targets (CR 707.10c) still carries the old group.
      -- A FENCE: no board in the suite arms a delayed ability off a retargeted
      -- copy.
      --
      -- CR 603.7c's environment takes its RECIPIENTS from the map the
      -- instruction was handed rather than off the object: Effect.ForEach binds
      -- its member only there (Nihiloor's scenario "steals from each
      -- opponent"), a repeated mode's occurrence finds its own slots there
      -- under their printed names (CR 700.2d), and CR 608.2b has already
      -- dropped an illegal target from it. Every other field of a slot the
      -- object holds is kept. Overriding a name the object ALSO holds is a
      -- REGRESSION FENCE.
      --
      -- CR 609.7a: less every object the delayed ability never mentions
      -- (Referent.slotReferredTo), which would be a source it refers to
      -- (Common.referredToSources) while it waits and once it has triggered.
      -- What names no object stays, read or not.
      let declared = Projection.delayedReadBy resolving source gs
          mentioned slot binding = Foldable.null (Common.referentsOfBindings (Map.singleton slot binding)) || Referent.slotReferredTo declared arm ability slot
          bound = maybe Map.empty Object.bindings (Game.lookupObject resolving gs)
          handedDown recipients binding = binding {Binding.Type.targets = if Set.null recipients then Nothing else Just recipients}
          captured =
            Map.filterWithKey mentioned . Map.delete Binding.announcedTargets . Map.filter (/= Binding.Type.empty) $
              Map.union (Map.intersectionWith handedDown legal bound) (Map.union bound (Map.map (\x -> handedDown x Binding.Type.empty) legal))
       in -- CR 603.7a's other end: the BOUNDARY, not a turn number, for one
          -- printed "on your next turn". Which turn that names is settled as
          -- that turn begins (Event.settleOnsets). CR 603.7b's stated duration:
          -- the OUTER Maybe is the card printing no duration; the inner one is
          -- Expiry.arm reporting that a printed duration never STARTED (CR
          -- 611.2b).
          let (kind, holders) = case boon of
                Nothing -> (DelayedKind.Ordinary, Just controller)
                Just ref -> (DelayedKind.OneTimeBoon, Common.oneSeat legal resolving source controller gs ref)
              -- CR 113.2c / 707.9a: "this ability" is the one resolving, in what
              -- the entry can arm by name too, a regression fence.
              settling = Common.settlingThisAbility resolving gs
           in Foldable.for_ holders $ \holder ->
                State.put (Event.armDelayed kind (settling ability) (fmap settling declared) source (Game.readingAcquisition resolving source gs source) (Just resolving) holder captured (Event.armOnset (Common.oneSeat legal resolving source controller gs) source controller gs onset) (duration >>= \d -> Expiry.arm (Just resolving) legal controller source d gs) gs)

replace :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Replace.Replace Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
replace resolving source controller legal (Replace.MkReplace duration uses origin condition re) =
  -- CR 614.3 / 615.3: install the floating replacement. Targetless and
  -- unprompted. CR 113.7: the SOURCE is this effect's source, which with the
  -- timestamp is the row's CR 614.5 identity. CR 614.15: the ORIGIN
  -- travels with the row rather than being re-derived.
  State.modify' $ \gs ->
    let context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
     in case Expiry.arm (Just resolving) legal controller source duration gs of
          -- CR 611.2b: the duration never started.
          Nothing -> gs
          Just expiry ->
            let (ts, gs1) = Game.freshTimestamp gs
                active =
                  ActiveReplacement.MkActiveReplacement
                    { -- CR 601.2c / 608.2b: "target player" is the player this
                      -- resolution's slot names now, BAKED for `controller`'s
                      -- reason below, in a relation and in a filter's
                      -- HeldByBound alike.
                      ActiveReplacement.effect = bakeAmount (Quantity.evaluateFor (Slots.effectViewOf resolving source legal gs) context gs resolving source) (Common.bakeRowPlayers (Filter.slotPlayers context) (Functor.runIdentity (Slots.overRelations (pure . Common.bakeRelation (Filter.slotPlayers context)) re))),
                      ActiveReplacement.source = source,
                      -- CR 109.5: the resolution's controller, BAKED now --
                      -- the source is a spell CR 608.2n is about to put in a
                      -- graveyard, so it will have no controller to project
                      -- when the row is consulted.
                      ActiveReplacement.controller = controller,
                      ActiveReplacement.timestamp = ts,
                      ActiveReplacement.expiry = expiry,
                      ActiveReplacement.uses = uses,
                      ActiveReplacement.origin = origin,
                      ActiveReplacement.spellExile = Nothing,
                      -- CR 614.1: the clause's printed "if" rides the row and
                      -- is asked as the event would happen, never latched here
                      -- (see Parun.Types.ActiveReplacement).
                      ActiveReplacement.condition = condition,
                      ActiveReplacement.rider = Nothing,
                      -- The resolution's slot bindings, captured because the
                      -- resolution and its object are about to end (CR 603.7c's
                      -- reason). The row's `condition` is asked against these
                      -- too (Replacement.collect).
                      --
                      -- NARROWED to the slots THIS ROW and its clause name:
                      -- referredToSources reads this map as CR 609.7a's objects
                      -- referred to by an effect waiting to apply, and a slot
                      -- an unrelated earlier effect of the same resolution
                      -- bound is not one.
                      --
                      -- Players too, which a rewrite's "any target" names (CR
                      -- 115.4): Words of War's target is chosen as the ability
                      -- is activated (CR 602.2b), so the queued damage reads it
                      -- here.
                      ActiveReplacement.slots =
                        Map.restrictKeys
                          (Map.unionWith (<>) (fmap (Set.map Recipient.ToObject) (Filter.slotObjects context)) (fmap (Set.map Recipient.ToPlayer) (Filter.slotPlayers context)))
                          (Map.keysSet (Slots.replacementRowSlots re) <> foldMap (Map.keysSet . Slots.conditionSlots) condition),
                      -- CR 608.2h, installDamageRow's bake, naming this
                      -- resolution as the shield's creator, which a delayed
                      -- ability it arms compares (CR 603.7, "regenerates this
                      -- way"; Parun.Types.Regenerated).
                      ActiveReplacement.choices = (SourceContext.choicesOf (Game.readingAcquisition resolving source gs source) source gs) {SourceChoices.resolution = Just resolving}
                    }
             in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.replacements = active : StoredEffects.replacements (GameState.stored gs1)}}

-- CR 608.2h / 611.2d: a row's number is determined once, as this resolution
-- installs the row; one that cannot be determined is left standing. A slot it
-- names dies with the resolution (Common.bindAmountSlot). The scenarios
-- power-leak-still-prevents-when-the-aura-has-left and
-- aladdins-lamp-keeps-its-x-after-it-has-left (CR 107.3a) prove it. An entry
-- row's counter count is settled likewise, reading the spell rather than the
-- permanent (docs/decisions/whose-mana-value-runadis-x-reads.md), and the board
-- before the entry, proved by
-- torgal-a-fine-hound-counts-dogs-and-wolves-as-its-trigger-resolves.
bakeAmount :: (Quantity.Type.Quantity -> Maybe Integer) -> ReplacementEffect.ReplacementEffect card ability effect -> ReplacementEffect.ReplacementEffect card ability effect
bakeAmount evaluate re =
  let settled = fmap Quantity.Type.Literal . evaluate
   in case re of
        ReplacementEffect.DamageR damage@DamageR.MkDamageR {DamageR.rewrite = DamageRewrite.PreventUpTo span_ quantity}
          | Just literal <- settled quantity ->
              ReplacementEffect.DamageR damage {DamageR.rewrite = DamageRewrite.PreventUpTo span_ literal}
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
laterPayment :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> LaterPayment.LaterPayment (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
laterPayment resolving source controller legal (LaterPayment.MkLaterPayment duration cost effects) =
  State.modify' $ \gs -> case Expiry.arm (Just resolving) legal controller source duration gs of
    -- CR 611.2b: the duration never started.
    Nothing -> gs
    Just expiry ->
      let (createdAt, g1) = Game.freshTimestamp gs
          row =
            ActiveLaterPayment.MkActiveLaterPayment
              { ActiveLaterPayment.cost = cost,
                ActiveLaterPayment.payoff =
                  PreventionRider.MkPreventionRider
                    { PreventionRider.effects = effects,
                      PreventionRider.targets = legal,
                      PreventionRider.controller = controller,
                      PreventionRider.source = source,
                      PreventionRider.kind = Common.onStackKind resolving gs,
                      PreventionRider.obligation = RiderObligation.Mandatory,
                      PreventionRider.eachSource = False
                    },
                ActiveLaterPayment.createdAt = createdAt,
                ActiveLaterPayment.expiry = expiry
              }
       in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.laterPayments = StoredEffects.laterPayments (GameState.stored g1) <> [row]}}

preventNextDamage :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PreventNextDamage.PreventNextDamage (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
preventNextDamage resolving source controller legal (PreventNextDamage.MkPreventNextDamage duration kind ref whatRecipient whoRecipient sourceFilter printedSource quantity riderEffects) = do
  -- CR 615.3 / 615.7: install a floating prevention shield, consulted at the
  -- damage funnel until it is spent or the duration expires. Its own opcode
  -- because the pattern has to name the shielded permanent or player by id,
  -- which card data cannot. Through Damage.watchedRecipient, so a permanent
  -- that can be dealt no damage now is shielded if it can be later.
  --
  -- ONE ROW PER NAMED RECIPIENT (CR 615.11), but ONE ROW ALTOGETHER for a card
  -- that DESCRIBES its recipients (Divine Deflection's "you and/or permanents
  -- you control"): CR 615.7's plain shield, one countdown whatever it is
  -- around. A card writing both spellings is read as the description alone,
  -- since a second row would be a second shield the card never printed.
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      describedRecipient = (whatRecipient, whoRecipient)
      described = Maybe.isJust whatRecipient || Maybe.isJust whoRecipient
      recipients = Maybe.mapMaybe (Damage.watchedRecipient gs) (foldMap (Common.objectRefRecipients legal resolving controller source gs) ref)
      -- The recipient each row this resolution installs bakes: one row naming
      -- nobody for a described shield, and one per named recipient otherwise.
      rows = if described then [Nothing] else fmap Just recipients
      -- CR 615.5: the additional effect, BAKED onto the row with this
      -- resolution's legal targets and CR 109.5's "you".
      rider = Common.preventionRider legal controller source (Common.onStackKind resolving gs) RiderObligation.Mandatory riderEffects
      -- HOW MUCH, read once per row, so a named row is handed its recipient's
      -- part of CR 601.2d's division (Quantity.Share), DealDamage's posture. A
      -- target CR 608.2b found illegal has no row, so its part shields nobody:
      -- data/scenarios/divide's Remedy case proves it. An unevaluable amount
      -- installs no row, DealDamage's posture too.
      amountOf row = Quantity.evaluateFor viewOf (maybe context (\recipient -> context {Filter.shares = Binding.sharesOf recipient (Slots.slotBindings resolving gs)}) row) gs resolving source quantity
      -- CR 615.7: a shield of 0 can prevent nothing, so none is installed --
      -- and neither is CR 609.7a's choice raised when no row is, a choice
      -- existing only to be baked into a row. CR 608.2b's gone target leaves a
      -- named shield no recipient, so there is nothing to shield. A DESCRIBED
      -- shield always has its one row, its recipients being read at the
      -- damage event rather than settled here.
      shields = do
        row <- rows
        Just n <- [amountOf row]
        Monad.guard (n > 0)
        pure (row, Integer.toNaturalSaturating n)
  Monad.unless (Foldable.null shields) $ do
    -- CR 609.7a: "the source is chosen when the effect is created", so the
    -- choice is made ONCE here and every shield this resolution installs
    -- watches the object it landed on.
    sourceChoice <- Common.chooseDamageSource controller resolving context gs sourceFilter
    case (sourceFilter, sourceChoice) of
      -- The card asked for a source and CR 609.7a's pool was empty, so
      -- there is nothing to shield against and no row is installed --
      -- stricter than printed rather than weaker, which a row watching
      -- every source would be.
      (Just _, Nothing) -> pure ()
      _ ->
        State.modify' $ \g0 ->
          Foldable.foldl' (\g (row, amount) -> Common.installDamageRow resolving legal (Filter.slotObjects context) controller source duration kind (DamageRewrite.PreventNext amount) False Uses.Unlimited rider printedSource describedRecipient g (row, sourceChoice)) g0 shields

preventAllDamage :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PreventAllDamage.PreventAllDamage (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
preventAllDamage resolving source controller legal (PreventAllDamage.MkPreventAllDamage duration kind ref whatRecipient whoRecipient direction sourceFilter printedSource riderEffects riderObligation) = do
  -- CR 615.1 / 615.3: one floating shield per object the ref names, ended by
  -- the duration alone. The recipient side goes through Damage.watchedRecipient
  -- as PreventNextDamage's does; the source side is an ObjectId.
  --
  -- ONE ROW ALTOGETHER for a card that DESCRIBES its recipients (Pack Leader's
  -- "to Dogs you control"): CR 611.2c leaves that set live, so the row carries
  -- the predicate and Replacement re-asks it at each damage event. A card
  -- writing both conjoins them: a DealtTo ref bakes one row per named
  -- recipient, each also re-asking the description (Silhouette); beside DealtBy
  -- the ref names the SOURCE and the description the recipients.
  gs <- State.get
  let named = foldMap (Common.objectRefRecipients legal resolving controller source gs) ref
      -- Through effectContext rather than Filter.contextFor, so CR 609.7a's
      -- candidates are narrowed against this resolution's own slot bindings
      -- and CR 109.5's "you" rather than against an empty slot map.
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      recipients = Maybe.mapMaybe (Damage.watchedRecipient gs) named
      -- The recipient each row this resolution installs bakes: one per named
      -- recipient, and one row naming nobody for a shield whose card names
      -- none -- a described one, or Pay No Heed's "prevent all damage a source
      -- of your choice would deal this turn", whose Nothing recipient is
      -- DamagePattern's "every recipient". The `ref` is what tells that apart
      -- from CR 608.2b's gone target, which is a card that DID name a
      -- recipient and lost it: that one installs nothing.
      rows = maybe [Nothing] (const (fmap Just recipients)) ref
      -- CR 615.5's additional effect. With no amount to count down, "this way"
      -- is what THIS application prevented, which Prevention.amounts carries.
      rider = Common.preventionRider legal controller source (Common.onStackKind resolving gs) riderObligation riderEffects
  -- Which SIDE of the damage event the ref's objects sit on, and which
  -- question the source half of the row answers.
  case direction of
    -- A DealtBy row watches CR 120.1's source, always an OBJECT, so a player
    -- the ref named drops out. A card describing no recipient names none on the
    -- row, so the damage Dovin, Hand of Control's permanent would deal to a
    -- PLAYER is prevented too.
    --
    -- The source here is CR 601.2c's TARGET, so CR 609.7a's chosenSource field
    -- is not read: a card writing both would be naming two sources (see
    -- Parun.Types.PreventAllDamage). It gets the trivial predicate beside the
    -- id, CR 615.9's recheck being of a CHOSEN source's printed properties.
    --
    -- CR 609.7b's PRINTED properties are threaded on this side too; every
    -- by-direction card in data/cards/ leaves them trivial.
    --
    -- The DESCRIBED recipient conjoins on the row (Goblin Furrier's "to snow
    -- creatures"). `rows` is not consulted here: the fold is over the ids the
    -- ref named.
    DamageDirection.DealtBy ->
      State.modify' $ \g0 -> Foldable.foldl' (Common.installDamageRow resolving legal (Filter.slotObjects context) controller source duration kind DamageRewrite.PreventAll False Uses.Unlimited rider printedSource (whatRecipient, Nothing)) g0 (fmap (\oid -> (Nothing, Just (Filter.Type.And [], oid))) (Maybe.mapMaybe Recipient.objectOf named))
    DamageDirection.DealtTo ->
      -- No row is CR 608.2b's gone target -- a named recipient that left -- so
      -- there is nothing to shield and CR 609.7a's choice, a choice existing
      -- only to be baked into a row, is not raised either. PreventNextDamage's
      -- posture. A DESCRIBED shield always has its one row, its recipients
      -- being read at the damage event rather than settled here, and so does a
      -- shield naming no recipient at all (`rows` above).
      Monad.unless (Foldable.null rows) $ do
        -- CR 609.7a: "the source is chosen when the effect is created", so the
        -- choice is made ONCE here and every shield this resolution installs
        -- watches the object it landed on.
        sourceChoice <- Common.chooseDamageSource controller resolving context gs sourceFilter
        case (sourceFilter, sourceChoice) of
          -- The card asked for a source and CR 609.7a's pool was empty, so
          -- there is nothing to shield against and no row is installed --
          -- stricter than printed rather than weaker, which a row watching
          -- every source would be.
          (Just _, Nothing) -> pure ()
          _ -> State.modify' $ \g0 -> Foldable.foldl' (Common.installDamageRow resolving legal (Filter.slotObjects context) controller source duration kind DamageRewrite.PreventAll False Uses.Unlimited rider printedSource (whatRecipient, whoRecipient)) g0 (fmap (\recipient -> (recipient, sourceChoice)) rows)

nextDamageInstance :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> NextDamageInstance.NextDamageInstance (Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Game.Type.Game ()
nextDamageInstance resolving source controller legal (NextDamageInstance.MkNextDamageInstance duration kind ref whatRecipient whoRecipient direction sourceFilter printedSource riderEffects outcome) = do
  -- CR 615.8: install a shield over ONE instance of damage from one source,
  -- chosen, targeted or described (CR 609.7b). The rewrite is PreventAll, the
  -- whole event and never CR 615.7's arithmetic, and Uses.Once (CR 614.3) makes
  -- it the NEXT instance.
  --
  -- CR 609.7b: a use is spent by Replacement.spendPrevented, once the batch is
  -- settled, and only where the shield actually prevented some damage. The
  -- scenario forcefield-is-not-used-up-by-a-hit-it-prevents-none-of proves it.
  --
  -- ONE ROW PER NAMED OBJECT, and ONE ROW ALTOGETHER for a card describing its
  -- recipients (Shadowbane's "to you and/or creatures you control"), read live
  -- at the damage event (CR 611.2c), so its one use is spent by the first
  -- instance to either. A card writing both spellings is read as the
  -- description alone.
  gs <- State.get
  let context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      named = foldMap (Common.objectRefRecipients legal resolving controller source gs) ref
      describedRecipient = (whatRecipient, whoRecipient)
      described = Maybe.isJust whatRecipient || Maybe.isJust whoRecipient
      -- The recipient each DealtTo row bakes: nobody for a described shield.
      rows = if described then [Nothing] else fmap Just (Maybe.mapMaybe (Damage.watchedRecipient gs) named)
      -- CR 615.5's additional effect, run as part of the prevention rather
      -- than put on the stack: Reverse Damage's life, Deflecting Palm's damage
      -- back.
      rider = Common.preventionRider legal controller source (Common.onStackKind resolving gs) RiderObligation.Mandatory riderEffects
      rewrite = case outcome of
        NextDamageOutcome.Prevented -> DamageRewrite.PreventAll
        -- CR 615.1's partial prevention of the one instance: Forcefield's
        -- "prevent all but 1 of that damage". Uses.Once still makes it the NEXT
        -- instance.
        NextDamageOutcome.PreventedAllBut surviving -> DamageRewrite.PreventAllBut surviving
        NextDamageOutcome.PreventedHalf rounding -> DamageRewrite.PreventHalf rounding
        NextDamageOutcome.AlsoToSourceController -> DamageRewrite.AlsoToSourceController
        NextDamageOutcome.Multiplied times -> DamageRewrite.Scale (Scaling.Multiply times)
      install shields = State.modify' (\g0 -> Foldable.foldl' (Common.installDamageRow resolving legal (Filter.slotObjects context) controller source duration kind rewrite False Uses.Once rider printedSource describedRecipient) g0 shields)
  case direction of
    -- Awe Strike's "the next time target creature would deal damage": the ref
    -- names CR 120.1's source, always an object, so CR 609.7a's choice is not
    -- asked and the id gets the trivial predicate, PreventAllDamage's DealtBy
    -- branch exactly. The recipient description is the event's far end,
    -- conjoined onto each row: Mercenaries' "to you", where Awe Strike's
    -- describes none and watches its source's damage to anyone. A gone target
    -- names nothing, so nothing is installed (CR 608.2b).
    DamageDirection.DealtBy ->
      install (fmap (\oid -> (Nothing, Just (Filter.Type.And [], oid))) (Maybe.mapMaybe Recipient.objectOf named))
    -- No row is CR 608.2b's gone target, so there is nothing to shield and CR
    -- 609.7a's choice -- a choice existing only to be baked into a row -- is
    -- not raised either. The sibling shields' posture. A described shield
    -- always has its one row.
    DamageDirection.DealtTo ->
      Monad.unless (Foldable.null rows) $ do
        -- CR 609.7a: "the source is chosen when the effect is created", so the
        -- choice is made ONCE here. A shield naming its source by CR 609.7b's
        -- properties instead (Circle of Solace) asks no one.
        sourceChoice <- Common.chooseDamageSource controller resolving context gs sourceFilter
        case (sourceFilter, sourceChoice) of
          -- CR 609.7a's pool was empty, so there is nothing to shield and no row
          -- is installed -- stricter than printed rather than weaker, which a
          -- row watching every source would be.
          (Just _, Nothing) -> pure ()
          _ -> install (fmap (\recipient -> (recipient, sourceChoice)) rows)

redirectDamage :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> RedirectDamage.RedirectDamage -> Game.Type.Game ()
redirectDamage resolving source controller legal (RedirectDamage.MkRedirectDamage duration kind amount srcRef whatRecipient whoRecipient destRef sourceFilter uses whatSource direction optional) = do
  -- CR 614.9: install a floating redirection effect. BOTH sides are baked here,
  -- known only at resolution: `from` into DamagePattern.whichRecipient
  -- (whichSource beside DealtBy), the destination into the rewrite, each
  -- recipient through Damage.watchedRecipient. The rule's own guard is re-asked
  -- at redirect time, in Event.apply, the destination being able to leave.
  --
  -- ONE ROW PER NAMED RECIPIENT (Carom), and ONE ROW ALTOGETHER for a card that
  -- DESCRIBES its recipients (Harm's Way): one countdown read live at each
  -- damage event (CR 611.2c). A card writing both spellings is read as the
  -- description alone.
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      namedOf = Common.objectRefRecipients legal resolving controller source gs
      recipientsOf = Maybe.mapMaybe (Damage.watchedRecipient gs) . namedOf
      -- Through effectContext rather than Filter.contextFor, for
      -- PreventAllDamage's reason: CR 609.7a's candidates are narrowed against
      -- this resolution's own slot bindings and CR 109.5's "you".
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      describedRecipient = (whatRecipient, whoRecipient)
      described = Maybe.isJust whatRecipient || Maybe.isJust whoRecipient
      redirected = foldMap recipientsOf srcRef
      -- The recipient each row this resolution installs bakes: one row naming
      -- nobody for a described redirection, and one per named recipient
      -- otherwise.
      rows = if described then [Nothing] else fmap Just redirected
      -- CR 615.7's counted shape on this rewrite, its amount evaluated ONCE as
      -- the effect is created (Harm's Way's "the next 2 damage"); Nothing is
      -- Turn the Tables' uncounted "all". A redirection of 0 can move nothing,
      -- so none is installed, PreventNextDamage's posture; an unevaluable
      -- amount is a no-op, DealDamage's.
      rewriteTo dest = case amount of
        Nothing -> Just (DamageRewrite.Redirect dest)
        Just quantity -> case Quantity.evaluateFor viewOf context gs resolving source quantity of
          Just n | n > 0 -> Just (DamageRewrite.RedirectNext (Integer.toNaturalSaturating n) dest)
          _ -> Nothing
  -- EXACTLY ONE destination (CR 614.9). None means CR 608.2b's target is
  -- already gone, so no row is installed. A controller is read at the event
  -- instead, there being no damage event yet to read it off.
  let destinations = case destRef of
        RedirectDestination.Fixed ref -> fmap RedirectDestination.Fixed (recipientsOf ref)
        RedirectDestination.ControllerOf direction' -> [RedirectDestination.ControllerOf direction']
      install rewrite = State.modify' . flip (Foldable.foldl' (Common.installDamageRow resolving legal (Filter.slotObjects context) controller source duration kind rewrite optional uses Nothing whatSource describedRecipient))
  case (direction, fmap rewriteTo destinations) of
    -- Mirror Strike's "by target unblocked creature": `from` names CR 120.1's
    -- SOURCE, so each row bakes that id beside the recipient description,
    -- PreventAllDamage's DealtBy branch exactly -- the trivial predicate beside
    -- the id, CR 609.7a's choice not asked. A gone target names nothing, so
    -- nothing is installed (CR 608.2b).
    (DamageDirection.DealtBy, [Just rewrite]) ->
      install rewrite (fmap (\oid -> (Nothing, Just (Filter.Type.And [], oid))) (foldMap (Maybe.mapMaybe Recipient.objectOf . namedOf) srcRef))
    (DamageDirection.DealtTo, [Just rewrite]) ->
      -- No recipient to redirect FROM is CR 608.2b's gone target, so there is
      -- nothing to install and CR 609.7a's choice -- a choice existing only to
      -- be baked into a row -- is not raised either. The prevention opcodes'
      -- posture. A DESCRIBED redirection always has its one row, its
      -- recipients being read at the damage event rather than settled here.
      Monad.unless (Foldable.null rows) $ do
        -- CR 609.7a: "the source is chosen when the effect is created", so the
        -- choice is made ONCE here and every row this resolution installs
        -- watches the object it landed on.
        sourceChoice <- Common.chooseDamageSource controller resolving context gs sourceFilter
        case (sourceFilter, sourceChoice) of
          -- The card asked for a source and CR 609.7a's pool was empty, so
          -- there is nothing to redirect and no row is installed -- stricter
          -- than printed rather than weaker, which a row watching every source
          -- would be.
          (Just _, Nothing) -> pure ()
          _ -> install rewrite (fmap (\recipient -> (recipient, sourceChoice)) rows)
    _ -> pure ()

skipPhase :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SkipPhase.SkipPhase -> Game.Type.Game ()
skipPhase resolving source controller legal (SkipPhase.MkSkipPhase ref selector uses duration count) = do
  -- CR 614.1b: "skip" is a replacement effect, installed floating because a
  -- sorcery's skip outlives the sorcery (CR 614.3). CR 614.10a: `count` rows
  -- for each named player, never merged; Replacement.consume spends the one it
  -- applied. The count is read ONCE, and one that cannot be evaluated makes no
  -- rows (CR 107.2).
  --
  -- "Next" is Uses.Once under Duration.Indefinite, waiting however many turns
  -- it must (CR 614.10a); "all combat phases of their next turn" is
  -- Uses.Unlimited under a window that Replacement.collect holds back until
  -- that turn (Expiry.begun). A window that cannot begin stores nothing
  -- (Expiry.arm).
  --
  -- CR 805.8: under the shared team turns option one effect naming several
  -- players on a team skips that team's step once, so the team's first named
  -- player takes the one row. Replacement.applies matches it for the team.
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      rows = Integer.toNaturalSaturating (Maybe.fromMaybe 0 (Quantity.evaluateFor viewOf context gs resolving source count))
      named = Foldable.foldl' (\kept pid -> if Foldable.any (Turn.sharesTurn gs pid) kept then kept else kept <> [pid]) [] (Slots.playerRefPlayers legal resolving source controller gs ref)
      install pid g = case Expiry.arm (Just resolving) legal controller source duration g of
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
                                  -- The player the resolution named, baked now. Card
                                  -- data cannot name one (see
                                  -- Parun.Types.PhasePattern).
                                  PhasePattern.whosePhase = ControllerRelation.Among (Set.singleton pid)
                                },
                            PhaseR.rewrite = PhaseRewrite.Skip
                          },
                    ActiveReplacement.source = source,
                    -- CR 109.5: the resolution's controller, not `pid` above,
                    -- which the effect NAMED; nothing reads this, Among
                    -- resolving against no "you".
                    ActiveReplacement.controller = controller,
                    ActiveReplacement.timestamp = ts,
                    ActiveReplacement.expiry = expiry,
                    ActiveReplacement.uses = uses,
                    ActiveReplacement.origin = ReplacementOrigin.Other,
                    ActiveReplacement.spellExile = Nothing,
                    -- No clause: CR 614.10a's skip states none (see
                    -- Parun.Types.ActiveReplacement).
                    ActiveReplacement.condition = Nothing,
                    ActiveReplacement.rider = Nothing,
                    ActiveReplacement.slots = Map.empty,
                    -- CR 608.2h, installDamageRow's bake; a PhaseR reads none.
                    ActiveReplacement.choices = SourceContext.choicesOf (Game.readingAcquisition resolving source g source) source g
                  }
           in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.replacements = active : StoredEffects.replacements (GameState.stored g1)}}
  State.modify' (\g -> Foldable.foldl' (flip install) g (Foldable.concatMap (List.genericReplicate rows) named))

affectPlayers :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> AffectPlayers.AffectPlayers -> Game.Type.Game ()
affectPlayers resolving source controller legal (AffectPlayers.MkAffectPlayers duration affected playerEffect) =
  -- CR 611.1 / 613.11: install the stored player effect. CR 109.5: the
  -- CONTROLLER is baked in now. A SCOPED set is not baked, CR 611.2c letting a
  -- rules-modifying effect reach objects it did not begin with, so it is
  -- re-resolved on every read. A NAMED or AllBut set is, the bindings that
  -- answer a target slot (CR 601.2c) being gone once this resolution is over;
  -- an unfilled or illegal slot stores nothing (CR 608.2b).
  --
  -- Unprinted: an AllBut reference naming several seats, which would need them
  -- baked as one set rather than one row each, since
  -- Parun.Engine.PlayerEffect.applies reads every row alone.
  -- Parun.EffectLintSpec's "no card excepts several seats from a stored player
  -- effect" keeps it out of card data.
  State.modify' $ \gs ->
    let baked = case affected of
          AffectedPlayers.Scoped scope -> [AffectedPlayers.Scoped (Plane.teamScope source gs scope)]
          -- Through playerRefPlayers so the reference is read exactly as every
          -- other opcode reads one, CR 608.2b's empty answer included, and an
          -- object's owner off CR 608.2h's last-known record (Reflector Mage's
          -- "that creature's owner", its creature back in hand).
          AffectedPlayers.Named ref ->
            fmap AffectedPlayers.Named (Slots.playerRefPlayers legal resolving source controller gs ref)
          AffectedPlayers.AllBut ref ->
            fmap AffectedPlayers.AllBut (Slots.playerRefPlayers legal resolving source controller gs ref)
        -- CR 601.2c / 608.2b: a zone reference inside the payload reads this
        -- resolution's bindings, so it is baked here too (Sen Triplets' "that
        -- player's hand"). As in Parun.Engine.Condition.bakeBound, a slot
        -- naming nobody is left standing and reads as naming nobody, rather
        -- than falling back to some other seat.
        --
        -- An object's controller or owner is fixed NOW, as the seat it names at
        -- resolution (CR 608.2h), not baked to the object: only a CR 611.2b
        -- condition is re-checked later. A regression fence: no card in
        -- data/cards/ puts any of these references in a player effect.
        atResolution ref = case ref of
          PlayerRef.HolderOfBound {} -> seatNow ref
          _ -> Quantity.bakePlayerRef (Binding.playersIn legal) Map.empty ref
        seatNow ref = case Slots.playerRefPlayers legal resolving source controller gs ref of
          [pid] -> PlayerRef.Specific pid
          _ -> ref
        -- CR 702.16k / 608.2h: a player a Filter names by its slot is fixed
        -- likewise (Eon Frolicker's "you gain protection from that player",
        -- whose scenario proves it). So is the source's chosen player, as the
        -- scenario
        -- guardian-archon-gives-you-and-a-permanent-protection-from-the-chosen-opponent
        -- proves, and a number a slot holds (Filter.boundOperand), a bound
        -- object's measure read through effectContext's CR 608.2h last-known
        -- reader: Living Breakthrough's "the same mana value as that spell".
        chosenPlayer = Game.firstChosenPlayer =<< Game.choiceWithLastKnown Chosen.Players (Game.readingAcquisition resolving source gs source) source gs
        withPlayers = Functor.runIdentity (Children.playerEffectChildren Children.playerEffectLeaves {Children.playerFilter = Functor.Identity . Keyword.withChosenPlayer chosenPlayer . Filter.bakeBound (Binding.playersIn legal) Map.empty Map.empty (Filter.boundOperand context)} (PlayerEffect.mapPlayerRefs atResolution playerEffect))
        -- CR 608.2h / 611.2d: a number the stored effect counts with is
        -- determined once, now. Mutated Cultist's "for each counter removed
        -- this way" reads tallies that die with this resolution. One that
        -- cannot be determined is left standing, bakeAmount's posture.
        context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
        settle quantity = maybe quantity Quantity.Type.Literal (Quantity.evaluateFor (Slots.effectViewOf resolving source legal gs) context gs resolving source quantity)
        -- So is where a cast limit counted from now starts, Irencrag
        -- Feat's "one more" (PlayerEffect.startCastCount).
        withAmounts = PlayerEffect.startCastCount gs (Functor.runIdentity (PlayerEffect.overResolutionQuantities (pure . settle) withPlayers))
        -- CR 601.2c / 608.2b: a DamagePattern's `boundRecipient` names a slot
        -- that dies with this resolution, so the recipient is written into
        -- `whichRecipient` here (Whippoorwill's "THAT CREATURE").
        --
        -- Through the LIST applicative: a slot naming several recipients stores
        -- one effect apiece, one naming none stores nothing (rule 608.2b's
        -- illegal target), and a pattern naming no slot yields exactly one
        -- effect, unchanged.
        bakedEffects = PlayerEffect.overDamagePatterns (Common.bakeDamagePatternRecipient legal resolving controller source gs) withAmounts
        -- CR 611.2b: a duration that never started stores nothing. A window
        -- naming "that player" (Expiry.perSeat) is one window per affected
        -- player, each its own row over that one seat: Sphinx's Decree's
        -- opponents each have a different next turn, so the set is fixed as
        -- the effect begins.
        armed = case Expiry.perSeat duration of
          Nothing -> do
            expiry <- Maybe.maybeToList (Expiry.arm (Just resolving) legal controller source duration gs)
            scope <- baked
            pure (scope, expiry)
          Just seated ->
            do
              pid <- Game.stillPlaying gs
              Monad.guard (Foldable.any (PlayerEffect.applies pid controller gs) baked)
              expiry <- Maybe.maybeToList (Expiry.arm (Just resolving) legal controller source (seated pid) gs)
              pure (AffectedPlayers.Named pid, expiry)
        install g ((scope, expiry), bakedEffect) =
          let (ts, g1) = Game.freshTimestamp g
              active =
                ActivePlayerEffect.MkActivePlayerEffect
                  { ActivePlayerEffect.source = source,
                    ActivePlayerEffect.controller = controller,
                    -- CR 608.2h: the choices made so far, determined once as
                    -- the effect begins (Parun.Types.ActivePlayerEffect).
                    ActivePlayerEffect.choices = SourceContext.choicesOf (Game.readingAcquisition resolving source gs source) source gs,
                    ActivePlayerEffect.timestamp = ts,
                    ActivePlayerEffect.began = Bookkeeping.nextEventGroup (GameState.bookkeeping gs),
                    ActivePlayerEffect.expiry = expiry,
                    ActivePlayerEffect.scope = scope,
                    ActivePlayerEffect.effect = bakedEffect,
                    ActivePlayerEffect.ability = Slots.resolvingAbilityName resolving gs,
                    -- The slots the effect's Filters name, captured now for
                    -- the Replace arm's reason (CR 601.2c, 608.2b): Vexing
                    -- Shusher's "target spell". A slot this resolution left
                    -- unbound is filled later, by the cast that uses a grant
                    -- beside it (Parun.Engine.Cast.bindUser).
                    ActivePlayerEffect.slots = Map.restrictKeys (Filter.slotObjects context) (Map.keysSet (Slots.playerEffectFilterSlots bakedEffect))
                  }
           in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.playerEffects = active : StoredEffects.playerEffects (GameState.stored g1)}}
     in Foldable.foldl' install gs ((,) <$> armed <*> bakedEffects)

requireBlock :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> RequireBlock.RequireBlock -> Game.Type.Game ()
requireBlock resolving source controller legal (RequireBlock.MkRequireBlock duration blockerRef attackerRef arity) =
  -- CR 509.1c / 613.11: store one row per (blocker, attacker) pair the two
  -- sides name. A Named side is enumerated ONCE (CR 608.2f); an illegal slot on
  -- either side (CR 608.2b) stores nothing
  -- (docs/decisions/whether-a-creature-must-block-an-illegal-target.md). A
  -- Matching class is one row, its bound players baked now, since CR 611.2c
  -- keeps a requirement on a declaration dynamic (Alluring Scent). An absent
  -- attacker is one row naming none (Predatory Rampage). How many requirements
  -- the rows state is `arity`, read at Parun.Engine.BlockRequirement.
  State.modify' $ \gs -> case Expiry.arm (Just resolving) legal controller source duration gs of
    -- CR 611.2b: the duration never started, so nothing is stored.
    Nothing -> gs
    Just expiry ->
      let restricted side = case side of
            RestrictedCreatures.Named ref -> fmap RestrictedCreatures.Named (Slots.objectRefObjects legal resolving controller source gs ref)
            RestrictedCreatures.Matching f -> [RestrictedCreatures.Matching (Common.storedClass legal resolving controller source gs f)]
          blockers = restricted blockerRef
          attackers = maybe [Nothing] (fmap Just . restricted) attackerRef
          (ts, gs1) = Game.freshTimestamp gs
          stored = do
            blocker <- blockers
            attacker <- attackers
            pure
              ActiveBlockRequirement.MkActiveBlockRequirement
                { ActiveBlockRequirement.source = source,
                  ActiveBlockRequirement.controller = controller,
                  ActiveBlockRequirement.timestamp = ts,
                  ActiveBlockRequirement.expiry = expiry,
                  ActiveBlockRequirement.blocker = blocker,
                  ActiveBlockRequirement.attacker = attacker,
                  ActiveBlockRequirement.arity = arity
                }
       in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.blockRequirements = stored <> StoredEffects.blockRequirements (GameState.stored gs1)}}

prohibit :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Prohibit.Prohibit -> Game.Type.Game ()
prohibit resolving source controller legal (Prohibit.MkProhibit what duration affected) =
  -- CR 611.2a / 613.11: store one prohibition per permanent a Named ref names,
  -- or ONE row for a Matching class, as ForbidAttack does below: the ref is
  -- enumerated ONCE (CR 608.2f), and an illegal slot (CR 608.2b) stores
  -- nothing; the class reaches permanents that arrive after this resolution (CR
  -- 611.2c; Exhaustion), its bound players baked now.
  --
  -- CR 613.11 keeps each out of the layers, so the row is read through
  -- Parun.Engine.RestrictedCreatures.prohibited and never by a projection. CR
  -- 701.19c makes the Regenerate row a property the DESTRUCTION acquires, at
  -- Event.resolveDestruction.
  State.modify' $ \gs -> case Expiry.arm (Just resolving) legal controller source duration gs of
    -- CR 611.2b: the duration never started, or a "for as long as" one has
    -- already ended (Wall of Stolen Identity gone before its trigger
    -- resolved), so nothing is stored.
    Nothing -> gs
    Just expiry ->
      let subjects = case affected of
            RestrictedCreatures.Named ref -> fmap RestrictedCreatures.Named (Slots.objectRefObjects legal resolving controller source gs ref)
            RestrictedCreatures.Matching f -> [RestrictedCreatures.Matching (Common.storedClass legal resolving controller source gs f)]
          (ts, gs1) = Game.freshTimestamp gs
          stored =
            fmap
              ( \subject ->
                  ActiveObjectProhibition.MkActiveObjectProhibition
                    { ActiveObjectProhibition.source = source,
                      ActiveObjectProhibition.controller = controller,
                      ActiveObjectProhibition.timestamp = ts,
                      ActiveObjectProhibition.expiry = expiry,
                      ActiveObjectProhibition.what = what,
                      ActiveObjectProhibition.affected = subject
                    }
              )
              subjects
       in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.objectProhibitions = stored <> StoredEffects.objectProhibitions (GameState.stored gs1)}}

forbidAttack :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ForbidAttack.ForbidAttack -> Game.Type.Game ()
forbidAttack resolving source controller legal (ForbidAttack.MkForbidAttack duration affected aimedAt) =
  -- CR 508.1c / 611.1: store one restriction per permanent a Named ref names,
  -- or ONE row for a Matching class. The ref is enumerated ONCE (CR 608.2f),
  -- and an illegal slot (CR 608.2b) stores nothing, which is Netter en-Dal's
  -- fizzle.
  --
  -- The class is NOT enumerated (CR 611.2c): it reaches creatures that enter
  -- after this resolution, the Filter being re-read at each declaration. Its
  -- bound player and object slots are baked now, since they are gone once this
  -- resolution is over. So is CR 109.5's controller, the source being in a
  -- graveyard by the time "you" is asked of the row.
  --
  -- CR 613.11 keeps a restriction on a declaration out of the layers, so the
  -- row is read at Parun.Engine.CombatRestriction.attackProhibited (or, aimed,
  -- at cantAttackPlayer there) and never by a projection.
  State.modify' $ \gs -> case Expiry.arm (Just resolving) legal controller source duration gs of
    -- CR 611.2b: the duration never started, so nothing is stored.
    Nothing -> gs
    Just expiry ->
      let subjects = case affected of
            RestrictedCreatures.Named ref -> fmap RestrictedCreatures.Named (Slots.objectRefObjects legal resolving controller source gs ref)
            RestrictedCreatures.Matching f -> [RestrictedCreatures.Matching (Common.storedClass legal resolving controller source gs f)]
          -- A slot's players baked now, one row each, for the class's reason:
          -- the binding is gone once this resolution is over. A slot naming
          -- nobody stores nothing (Chaos Dragon's "those players"). The
          -- permanents filter is a class, baked as the affected one is.
          baked = fmap (\aim -> aim {AimedAt.permanents = fmap (Common.storedClass legal resolving controller source gs) (AimedAt.permanents aim)}) aimedAt
          aims = case baked of
            Just aim@(AimedAt.MkAimedAt (AimedPlayers.EachInSlot slot) _ _) ->
              fmap (\pid -> Just aim {AimedAt.defenders = AimedPlayers.BoundPlayer pid}) (Slots.playerRefPlayers legal resolving source controller gs (PlayerRef.EachInSlot slot))
            Just aim@(AimedAt.MkAimedAt (AimedPlayers.Scoped scope) _ _) -> [Just aim {AimedAt.defenders = AimedPlayers.Scoped (Plane.teamScope source gs scope)}]
            _ -> [baked]
          (ts, gs1) = Game.freshTimestamp gs
          stored = do
            subject <- subjects
            aim <- aims
            pure
              ActiveAttackProhibition.MkActiveAttackProhibition
                { ActiveAttackProhibition.source = source,
                  ActiveAttackProhibition.controller = controller,
                  ActiveAttackProhibition.timestamp = ts,
                  ActiveAttackProhibition.expiry = expiry,
                  ActiveAttackProhibition.affected = subject,
                  ActiveAttackProhibition.aimedAt = aim
                }
       in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.attackProhibitions = stored <> StoredEffects.attackProhibitions (GameState.stored gs1)}}

forbidBeingBlocked :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ForbidBeingBlocked.ForbidBeingBlocked -> Game.Type.Game ()
forbidBeingBlocked resolving source controller legal (ForbidBeingBlocked.MkForbidBeingBlocked duration f barred allowed) =
  -- CR 509.1b / 611.2c: store ONE row for the class, ForbidAttack's Matching
  -- arm and for its reasons -- not enumerated, so a creature that enters after
  -- this resolution is inside it; bound players baked now; CR 109.5's
  -- controller stored. Read at
  -- Parun.Engine.CombatRestriction.storedEvasions, or at its blockedLimits
  -- where the row allows some blockers; never by a projection.
  State.modify' $ \gs -> case Expiry.arm (Just resolving) legal controller source duration gs of
    -- CR 611.2b: the duration never started, so nothing is stored.
    Nothing -> gs
    Just expiry ->
      let (ts, gs1) = Game.freshTimestamp gs
          stored =
            ActiveEvasion.MkActiveEvasion
              { ActiveEvasion.source = source,
                ActiveEvasion.controller = controller,
                ActiveEvasion.timestamp = ts,
                ActiveEvasion.expiry = expiry,
                ActiveEvasion.affected = Common.storedClass legal resolving controller source gs f,
                ActiveEvasion.blockers = Common.storedClass legal resolving controller source gs barred,
                ActiveEvasion.allowed = allowed
              }
       in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.evasions = stored : StoredEffects.evasions (GameState.stored gs1)}}

waiveRule :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> WaiveRule.WaiveRule -> Game.Type.Game ()
waiveRule resolving source controller legal (WaiveRule.MkWaiveRule duration f waives while) =
  -- CR 611.2c: ONE row for the class, forbidBeingBlocked's posture and for its
  -- reasons; the gate's slots baked now (Expiry.While's move). Read at
  -- Parun.Engine.RulePermission.granted, never by a projection.
  State.modify' $ \gs -> case Expiry.arm (Just resolving) legal controller source duration gs of
    -- CR 611.2b: the duration never started, so nothing is stored.
    Nothing -> gs
    Just expiry ->
      let (ts, gs1) = Game.freshTimestamp gs
          stored =
            ActiveRuleWaiver.MkActiveRuleWaiver
              { ActiveRuleWaiver.source = source,
                ActiveRuleWaiver.controller = controller,
                ActiveRuleWaiver.timestamp = ts,
                ActiveRuleWaiver.expiry = expiry,
                ActiveRuleWaiver.affected = Common.liveClass legal resolving controller source gs f,
                ActiveRuleWaiver.waives = waives,
                ActiveRuleWaiver.while = Condition.bakeBound legal <$> while
              }
       in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.ruleWaivers = stored : StoredEffects.ruleWaivers (GameState.stored gs1)}}

requireAttack :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> RequireAttack.RequireAttack -> Game.Type.Game ()
requireAttack resolving source controller legal (RequireAttack.MkRequireAttack duration attackerRef defenderRef) =
  -- CR 508.1d / 613.11: store one requirement per (attacker, defender) pair,
  -- rule 508.1d counting requirements PER CREATURE. A Named ref is RequireBlock's
  -- twin: enumerated ONCE for CR 608.2f's simultaneity, and an illegal slot (CR
  -- 608.2b) stores nothing, which is Alluring Siren's fizzle. A Matching class
  -- is ForbidAttack's: one row per defender, its bound players baked now, since
  -- CR 611.2c keeps a requirement on a declaration dynamic.
  State.modify' $ \gs -> case Expiry.arm (Just resolving) legal controller source duration gs of
    -- CR 611.2b: the duration never started, so nothing is stored.
    Nothing -> gs
    Just expiry ->
      let attackers = case attackerRef of
            RestrictedCreatures.Named ref -> fmap RestrictedCreatures.Named (Slots.objectRefObjects legal resolving controller source gs ref)
            RestrictedCreatures.Matching f -> [RestrictedCreatures.Matching (Common.storedClass legal resolving controller source gs f)]
          -- A permanent becomes the announcement CR 508.1b names it by as of
          -- now -- a planeswalker (CR 306.6) or a battle (CR 310.5) -- and
          -- anything else stores nothing. One no longer attackable at the
          -- declaration is pruned there by membership
          -- (Parun.Engine.AttackRequirement's fromStored). A requirement naming
          -- no defender stores one row per attacker, obeyed by any
          -- announcement.
          defenders = case defenderRef of
            Nothing -> [Nothing]
            Just (RecipientRef.Players ref) -> fmap (Just . AttackTarget.OfPlayer) (Slots.playerRefPlayers legal resolving source controller gs ref)
            Just (RecipientRef.Permanents ref) -> fmap Just (Maybe.mapMaybe announcement (Slots.objectRefObjects legal resolving controller source gs ref))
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
                { ActiveAttackRequirement.source = source,
                  ActiveAttackRequirement.controller = controller,
                  ActiveAttackRequirement.timestamp = ts,
                  ActiveAttackRequirement.expiry = expiry,
                  ActiveAttackRequirement.attacker = attacker,
                  ActiveAttackRequirement.defender = defender
                }
       in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.attackRequirements = stored <> StoredEffects.attackRequirements (GameState.stored gs1)}}

createEmblem :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> CreateEmblem.CreateEmblem Card.Type.Card -> Game.Type.Game ()
createEmblem resolving source controller legal (CreateEmblem.MkCreateEmblem card player) = do
  gs <- State.get
  -- CR 114.2: each player the reference names gets an emblem, in APNAP order
  -- (CR 608.2f). A target slot CR 608.2b found illegal names nobody.
  --
  -- CR 607.2d: the emblem's "the chosen type" is the choice this resolution
  -- made, which was written to the source, so each emblem takes the source's
  -- choices as its own and keeps them whatever the source later becomes or
  -- chooses (CR 608.2d). data/scenarios' oko-shadowmoor-scion-s-emblem pair
  -- proves it.
  --
  -- CR 607.1d: the source is the emblem's creator, whose exiled cards its
  -- OfCreator pile reads (Object.creator).
  Foldable.for_ (Common.apnapPlayersOf player legal resolving source controller gs) $ \getter -> do
    minted <- Event.createEmblem getter card
    Foldable.for_ minted $ \emblem ->
      State.modify' (\g -> Game.handChoices (Game.readingAcquisition resolving source g source) source emblem g {GameState.objects = Map.adjust (\o -> o {Object.creator = Just source}) emblem (GameState.objects g)})

becomeMonarch :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Crowned.Crowned Crown.Crown MonarchTarget.MonarchTarget -> Game.Type.Game ()
becomeMonarch resolving source controller legal (Crowned.MkCrowned crown target) = do
  gs <- State.get
  let newMonarch = Common.oneSeat legal resolving source controller gs $ case target of
        MonarchTarget.TheController -> PlayerRef.Relative PlayerRelation.You
        -- CR 726.2: the controller of the ability's bound source, read from the
        -- reserved trigger-source slot through CR 608.2h's last known
        -- information: the creature that stole the crown by connecting is
        -- routinely dead by the time this resolves -- it traded with its
        -- blocker in the same damage step. Same reading as
        -- Event.Binding.combatDamagerOn, which admitted the damager.
        MonarchTarget.ControllerOfSource -> PlayerRef.HolderOfBound Holder.Controller Hop.Itself Binding.triggerSource
        -- CR 601.2c's chosen player, re-checked under CR 608.2b: the slot is a
        -- TARGET, so an illegal one crowns nobody while the rest of the ability
        -- still resolves.
        MonarchTarget.InSlot slot -> PlayerRef.InSlot slot
  case newMonarch of
    Nothing -> pure ()
    -- CR 101.2: a "can't become the monarch" effect outranks this instruction
    -- and the crown does not move. Read here rather than at the three
    -- MonarchTarget arms, so every route this opcode has is stopped at once.
    Just p | crown == Crown.Monarch && PlayerEffect.prohibitsBecomingMonarch p gs -> pure ()
    -- CR 726.3's handoff, the CR 603.2 event and CR 726's exile watches are all
    -- Monarch.crown's, so no caller can move the crown without them.
    Just p -> State.modify' (Monarch.crown crown p)

-- CR 727.1: the initiative moves, whichever InitiativeTarget named the taker.
takeTheInitiative :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> InitiativeTarget.InitiativeTarget -> Game.Type.Game ()
takeTheInitiative resolving source controller legal target = do
  gs <- State.get
  let taker = Common.oneSeat legal resolving source controller gs $ case target of
        InitiativeTarget.TheController -> PlayerRef.Relative PlayerRelation.You
        -- CR 727.2: the controller of the ability's bound source, for
        -- Effect.BecomeMonarch ControllerOfSource's reason one rule over.
        InitiativeTarget.ControllerOfSource -> PlayerRef.HolderOfBound Holder.Controller Hop.Itself Binding.triggerSource
  case taker of
    Nothing -> pure ()
    -- CR 727.3's hand-off, CR 727.5's re-take and the CR 603.2 event are all
    -- Initiative.takeInitiative's, so no caller can move the designation
    -- without them. No eligibility gate, where the crown has one: rule 727
    -- states no "can't take the initiative" effect.
    Just p -> State.modify' (Initiative.takeInitiative p)

-- Each permanent the slot names gains the designation (CR 702.112a, CR 701.37a,
-- CR 701.60a) -- a state write, not a CR 613 modification. Read as
-- ObjectRef.InSlot, so a group an earlier instruction of the resolution bound
-- counts, proved by
-- frantic-scapegoat-triggers-once-per-manifest-of-valgavoths-onslaught.
--
-- GameEvent.BecameDesignated is emitted only on a TRANSITION (CR 701.60d); a
-- player recipient, an illegal slot (CR 608.2b) and an id naming no object all
-- write nothing, and so does a permanent that can't gain the mark
-- (Common.mayGainDesignation).
--
-- Parun.Engine.Prepare.mintOnDesignated is CR 723.3c's copy, run in the same
-- breath as the write because the rule says "AS a permanent ... gains the
-- prepared designation".
designate :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Designate.Designate -> Game.Type.Game ()
designate resolving source controller legal (Designate.MkDesignate designation slot mValue) = do
  targets <- State.gets (\gs -> Slots.objectRefObjects legal resolving controller source gs (ObjectRef.InSlot slot))
  Foldable.for_ targets $ \target -> do
    gs <- State.get
    -- CR 701.37c's X, settled against the RESOLUTION -- the ability's own
    -- source and slots, `Effect.Create`'s reading of its count -- so a
    -- "Monstrosity X" reads the X its activation announced (CR 601.2b) and
    -- not a live board. Written on the TRANSITION alone, with the mark, so
    -- CR 701.37a's second monstrosity leaves the first value standing.
    let value =
          Quantity.evaluateFor (Slots.effectViewOf resolving source legal gs) (Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)) gs resolving source
            =<< mValue
        mark o = o {Object.designations = Set.insert designation (Object.designations o)}
        recordValue o = maybe o (\n -> o {Object.designationValues = Map.insert designation (Integer.toNaturalSaturating n) (Object.designationValues o)}) value
    Monad.when (Common.mayGainDesignation designation target gs) $ do
      State.modify'
        (\g -> g {GameState.objects = Map.adjust (recordValue . mark) target (GameState.objects g)})
      State.modify' (Event.recordEvent (GameEvent.BecameDesignated (BecameDesignated.MkBecameDesignated designation target)))
      Prepare.mintOnDesignated designation target

-- CR 717.2a: "This Class's level becomes N." A state write on the slot's
-- permanent, a level being a designation (CR 717.2b).
--
-- BECOMES rather than increments: the level bar's own
-- ActivationRestriction.OnlyIf is what keeps the ladder in order, and nothing
-- is re-checked here (CR 113.7a). A player recipient, an illegal slot (CR
-- 608.2b) and an id naming no object all write nothing.
--
-- GameEvent.ClassLevelSet is emitted only on a TRANSITION, the level before
-- read through CR 717.2d's default, so a Class never levelled crosses from 1.
-- The WRITE is unguarded: having a level is observable where it was absent (CR
-- 717.2b).
--
-- The guard is a REGRESSION FENCE, kept for CR 603.2: no card in `data/cards/`
-- carries Effect.SetClassLevel outside a level bar, and a bar cannot set the
-- level it already has.
--
-- The only place in the engine that CHANGES a permanent's level.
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
-- mark named, or ends every goad on the permanent (Goad.ungoad). Everything that reads a mark reads the set live -- CR
-- 701.60c's menace and can't-block, and Parun.Engine.Prepare.copyStands, whose
-- CR 723.3c sweep then removes the prepare copy -- so nothing else has to be
-- undone. An illegal slot (CR 608.2b), a player recipient and a set that matched
-- nothing all arrive as the empty list.
undesignate :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Undesignate.Undesignate -> Game.Type.Game ()
undesignate resolving source controller legal (Undesignate.MkUndesignate designation ref) =
  State.modify' $ \gs ->
    let strip = case designation of
          LosableDesignation.Mark mark -> \oid g -> g {GameState.objects = Map.adjust (\o -> o {Object.designations = Set.delete mark (Object.designations o)}) oid (GameState.objects g)}
          LosableDesignation.Goaded -> Goad.ungoad
     in Foldable.foldr strip gs (Slots.objectRefObjects legal resolving controller source gs ref)

-- CR 709.5f and CR 709.5g: choose a half of each permanent the ref names that
-- the setting admits, and give or take the appropriate unlocked designation.
--
-- The CANDIDATES come from Parun.Engine.Room's CR 709.5c derivation, and the
-- answer is FILTERED back through them rather than trusted. No candidate leaves
-- the instruction doing nothing (CR 101.3); a SINGLE candidate is not asked
-- about.
--
-- A player recipient, an illegal slot (CR 608.2b) and an id naming no object
-- all write nothing, objectRefObjects naming none of them.
setHalfLocked :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SetHalfLocked.SetHalfLocked -> Game.Type.Game ()
setHalfLocked resolving source controller legal (SetHalfLocked.MkSetHalfLocked every locked ref) = do
  named <- State.gets (\gs -> Slots.objectRefObjects legal resolving controller source gs ref)
  Foldable.for_ named $ \target -> do
    gs <- State.get
    let halves = fmap Face.name (if locked then Room.unlockedHalves target gs else Room.lockedHalves target gs)
    case halves of
      [] -> pure ()
      _ : _
        -- "each locked door", which names them rather than choosing among
        -- them, so CR 709.5f's "chooses" has nothing to ask and no prompt
        -- is raised. The unlock is ONE write for CR 709.5i's sake; the
        -- lock is a fold, rule 709.5g having no completion to record.
        | every ->
            if locked
              then Foldable.traverse_ (Event.lockHalf target) halves
              else Event.unlockHalves controller target (Set.fromList halves)
        | otherwise -> do
            picked <- Game.chooseAmong (\decider who -> Prompt.ChooseHalf decider who target) controller halves
            Foldable.for_ picked $ \half ->
              if locked then Event.lockHalf target half else Event.unlockHalves controller target (Set.singleton half)

-- CR 310.9f: the resolving controller becomes the slot's battle's protector,
-- the previous one ceasing to be. A state write on Object.protector, which CR
-- 310.9g keeps through a type change; CR 704.5y repairs a protector who can't
-- be one, and CR 506.4 takes the battle out of combat
-- (Parun.Engine.Combat.noteAttackingNothing). An illegal slot (CR 608.2b)
-- writes nothing.
becomeProtector :: PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game ()
becomeProtector controller legal slot = case Slots.legalOne slot legal >>= Recipient.objectOf of
  Nothing -> pure ()
  Just battle -> State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.protector = Just controller}) battle (GameState.objects g)})

-- CR 702.100b and CR 702.149c: the slot's permanent evolves or trains only if
-- the placement put one or more counters on it, so a placement replaced away
-- (CR 614.16) or forbidden marks nothing. The event names that permanent, each
-- rule's "it". The scenario "CR 702.100b a placement Solemnity forbids is no
-- evolution" proves the gate.
counterAndMark :: PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PermanentActed.PermanentActed () () () () SlotName.SlotName -> Game.Type.Game ()
counterAndMark controller legal (PermanentActed.MkPermanentActed action slot () () () ()) = case Slots.legalOne slot legal >>= Recipient.objectOf of
  Nothing -> pure ()
  Just target -> do
    placed <- Event.putCounters (CounterCause.ByEffect controller) target CounterKind.PlusOnePlusOne 1
    Monad.when (placed > 0) (State.modify' (Event.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed action target Nothing Nothing [] Nothing))))

-- CR 702.134a's counter and CR 702.134c's marker: rule 702.134c fires on the
-- mentor ability RESOLVING, so the event is recorded however many counters CR
-- 614.16 left to place. The event names the resolving ability's SOURCE and the
-- slot's creature, in that order.
mentor :: ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game ()
mentor source controller legal slot = case Slots.legalOne slot legal >>= Recipient.objectOf of
  Nothing -> pure ()
  Just target -> do
    _ <- Event.putCounters (CounterCause.ByEffect controller) target CounterKind.PlusOnePlusOne 1
    State.modify' (Event.recordEvent (GameEvent.Mentored (Mentored.MkMentored source target)))

-- CR 702.110a's sacrifice and CR 702.110b's marker. The creature is CHOSEN as
-- the effect is applied (CR 608.2d) rather than targeted, so the candidates are
-- swept live and asked about only at two or more. FILTERED, not trusted (#222).
--
-- Rule 702.110a's "you may" is the clause's Optionality.Optional, which
-- Parun.Engine.Resolve has already answered.
--
-- The marker is unconditional given a victim: Common.exploitable offers only
-- what CR 701.21a and CR 101.2 let this controller sacrifice.
--
-- The sacrifice and the marker are ONE event (Event.simultaneously): rule
-- 702.110b makes the sacrifice the exploit, so CR 603.10a's look-back offers an
-- exploiter that sacrificed itself its own trigger.
exploit :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Game.Type.Game ()
exploit settle resolving source controller legal = do
  gs <- State.get
  let candidates = Common.exploitable legal resolving source controller gs
  victims <- Maybe.maybeToList <$> Game.chooseAmong (\decider who pool -> Prompt.ChoosePermanent decider who source pool Seq.empty Nothing) controller candidates
  Foldable.for_ victims $ \victim -> Event.simultaneously $ do
    Event.sacrifice settle controller victim
    State.modify' (Event.recordEvent (GameEvent.Exploited (Exploited.MkExploited source victim)))

-- CR 702.174c's marker, Firebend's reading of who gives it: `controller`
-- controls the resolving gift spell or gift triggered ability.
giveGift :: PlayerId.PlayerId -> Game.Type.Game ()
giveGift controller = State.modify' (Event.recordAct PlayerAction.GiveGift controller)

-- CR 732.1: the GAME gains the designation; what that entails is
-- Parun.Engine.Daytime's. Nobody is named and nothing is prompted.
itBecomes :: Daytime.Daytime -> Game.Type.Game ()
itBecomes designation = do
  _ <- Daytime.becomes designation
  pure ()

-- CR 701.3a / 702.6a: the SOURCE moves, relocating it if it is already attached
-- elsewhere; AttachTarget below moves the slot's TARGET instead. Event.attach
-- is the one funnel CR 701.3's move goes through.
--
-- CR 301.5c: where a slot names SEVERAL objects (CR 614.16 having multiplied
-- the create that defined it, so living weapon's "it" stands for two Germs),
-- the Equipment's own controller chooses: Attach.arbitrate, through
-- attachToSlot (CR 303.4d is its Aura twin).
--
-- A player an earlier ChoosePlayer bound arrives through `legal`, which
-- runCarrying fills from it (Curse of Leeches); an `attaching` choice offers
-- only players the Aura can enchant (CR 608.2d).
attach :: ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game ()
attach resolving source legal = attachToSlot resolving legal [source]

-- CR 701.3a: each mover to what the slot names -- to the one of SEVERAL that the
-- mover's own controller picks (Common.attachTogether).
attachToSlot :: ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> [ObjectId.ObjectId] -> SlotName.SlotName -> Game.Type.Game ()
attachToSlot resolving legal movers slot = do
  gs <- State.get
  Common.attachTogether ((,) <$> movers <*> Slots.attachDestinations slot resolving legal gs)

-- CR 702.6e: the same move with the slot's planeswalker treated as a creature
-- by CR 301.5's legality test. Rule 702.6e's minted ability is the writer, and
-- its slot is a target, so there is no group to arbitrate.
attachAsThoughCreature :: ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game ()
attachAsThoughCreature source legal slot = Foldable.for_ (Slots.legalOne slot legal) (Event.attachAsThoughCreature source)

-- CR 701.3a, the other direction: the SLOT's target moves, to a destination
-- chosen now rather than targeted.
attachTarget :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> AttachTarget.AttachTarget -> Game.Type.Game ()
attachTarget resolving source controller legal (AttachTarget.MkAttachTarget slot filter_) =
  case Slots.legalOne slot legal of
    -- An unfilled slot, or one CR 608.2b has since made illegal: no-op.
    Just recipient -> case Recipient.objectOf recipient of
      Nothing -> pure () -- a player recipient: nothing on the battlefield moves
      Just subject -> do
        gs <- State.get
        -- The destinations the card's own text admits that the subject would
        -- move to (CR 608.2d, 701.3a; Simic Guildmage's ruling of 2006-05-01);
        -- CR 609.3 where there is none. Proved by the scenario
        -- cr-608-2d-stonehewer-giant-offers-no-creature-the-equipment-can-t-equip.
        -- The elision at one candidate is Attach.chooseHost's.
        --
        -- Through effectContext and NOT Filter.contextFor, so this resolution's
        -- own reads answer here (CR 608.2c): Simic Guildmage's destination asks
        -- who controls the permanent its TARGET slot's Aura is attached to
        -- (Filter.ControllerRelatesToBound under Hop.Host).
        destination <- Attach.chooseHost controller subject (Attach.movable subject (Attach.hostsFor (Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)) subject filter_ gs) gs)
        -- Proposed as a bare ToObject; Event.attach re-tags it the way the
        -- subject's own enchant slot references it. Always a different object
        -- than the current host, so CR 701.3c's restamp is always earned. In a
        -- loop it waits for the pass to end (Common.poolFor), which
        -- inventory-management-chooses-every-creature-before-any-attachment-moves
        -- proves.
        Foldable.for_ destination (\host -> Common.attachTogether [(subject, Recipient.ToObject host)])
    _ -> pure ()

-- CR 303.4d / CR 301.5c: the same move, with the destination filter read as
-- "each" rather than "one of". The candidates are AttachTarget's, so CR 109.5's
-- "you" stays the ASKING ability's, and only the arbitration differs:
-- Attach.arbitrate asks the SUBJECT's controller instead of the resolving
-- controller.
attachTargetToEach :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> AttachTarget.AttachTarget -> Game.Type.Game ()
attachTargetToEach resolving source controller legal (AttachTarget.MkAttachTarget slot filter_) =
  case Slots.legalOne slot legal of
    Just recipient -> case Recipient.objectOf recipient of
      Nothing -> pure ()
      Just subject -> do
        gs <- State.get
        destination <- Attach.arbitrate subject (Attach.hostsFor (Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)) subject filter_ gs)
        Foldable.traverse_ (Event.attach subject . Recipient.ToObject) destination
    _ -> pure ()

-- CR 701.3a: the MOVER is whatever a binding names (Sigarda's Aid's "it", CR
-- 400.7e's entrant under Binding.became) and the DESTINATION is targeted, CR
-- 608.2b having already dropped an illegal one from `legal`, or an earlier
-- instruction bound it (Nahiri, the Lithomancer's "to it"), and attachToSlot
-- asks where that is several tokens.
--
-- The mover is read through objectRefObjects rather than legalOne so that a
-- GROUP binding names every member (CR 713.8c's two cards); each is attached to
-- the one destination, CR 301.5c's limit being on the Equipment and not on the
-- creature.
attachBound :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> AttachBound.AttachBound -> Game.Type.Game ()
attachBound resolving source controller legal (AttachBound.MkAttachBound subject destination) = do
  gs <- State.get
  attachToSlot resolving legal (Slots.objectRefObjects legal resolving controller source gs (ObjectRef.InSlot subject)) destination

-- CR 701.3a with the mover a GROUP and one destination chosen now: Glamer
-- Spinners' "attach all Auras enchanting target permanent to another permanent
-- with the same controller".
--
-- The movers are gathered FIRST, since the destination's Filter.CanHostSubject
-- is asked of all of them (Attach.groupHostsFor). The destination is the
-- resolving controller's to choose (CR 608.2d), and asked even when nothing
-- moves, since the instruction still makes the choice, but never offering what
-- no mover could go to where there is one it could
-- (cr-301-5c-nahiri-the-lithomancer-equips-one-of-two-kor-and-is-offered-no-food
-- proves it). None admitted: nothing moves (CR 609.3). A mover that cannot go
-- there stays put (CR 701.3b, CR 303.4j), which Event.attach applies.
attachAll :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> AttachAll.AttachAll -> Game.Type.Game ()
attachAll resolving source controller legal chosen (AttachAll.MkAttachAll ref filter_) = do
  -- CR 608.2d: a mover picked here is one some destination would take.
  let attachable oid = Common.groupAttaches legal resolving source controller filter_ [oid]
  movers <- Common.askingObjects (Common.Possible State.get attachable) Nothing resolving source controller legal chosen ref
  gs <- State.get
  let hosts = Common.groupDestinations legal resolving source controller filter_ movers gs
      takes host = Foldable.any (\mover -> Maybe.isJust (Attach.attachmentFor mover (Recipient.ToObject host) gs)) movers
      able = filter takes hosts
  destination <- Game.chooseAmong (\decider who pool -> Prompt.ChoosePermanent decider who source pool Seq.empty Nothing) controller (if Foldable.null able then hosts else able)
  -- Proposed as a bare ToObject; Event.attach re-tags it per mover, as
  -- AttachTarget's arm says.
  Foldable.for_ destination (\host -> Common.attachTogether (fmap (\mover -> (mover, Recipient.ToObject host)) movers))

-- CR 701.3d: move each named permanent off its host, leaving it on the
-- battlefield, through Event.detach so each is a becomes-unattached event. The
-- movers are gathered ONCE (CR 608.2f), off the board before any moves, and in
-- one event group. CR 702.151b's creature-type removal on a reconfigure
-- Equipment ends with the attachment, Keyword.reconfigured's affected set
-- re-asking Object.attachedTo.
unattach :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
unattach resolving source controller legal chosen ref = do
  movers <- Common.askingObjects Common.Present Nothing resolving source controller legal chosen ref
  Event.simultaneously (Foldable.for_ movers Event.detach)

exileHaunting :: Settle.Settle -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ExileHaunting.ExileHaunting -> Game.Type.Game ()
exileHaunting settle resolving legal (ExileHaunting.MkExileHaunting card slot) =
  case Slots.legalOne slot legal of
    Just recipient -> case Recipient.objectOf recipient of
      Nothing -> pure ()
      Just haunted -> do
        -- The card is read LIVE off the resolving object, never out of
        -- `chosen`: rule 702.55a's "it" is the graveyard incarnation the death
        -- minted (CR 400.7e), and CR 115.10a makes it no target.
        --
        -- EVERY card the slot holds: a merged or melded creature dies as
        -- several cards (CR 731.3c, 713.8c), each exiled haunting the one
        -- target (CR 702.55b).
        -- data/scenarios/mutate/cr-731-3c-702-55b-a-mutated-creature-with-haunt-exiles-both-cards-haunting-its-t.json
        -- proves it.
        cards <- Common.slotBoundObjects resolving Map.empty card
        -- CR 400.7 mints the exiled incarnations, all in one event (CR 608.2f);
        -- CR 702.55b's link is filed against THOSE ids, which puts the ability
        -- in exile for CR 113.6k. A cancelled move (CR 614.6) leaves no link.
        --
        -- The link names the object the ability TARGETED, so it goes on
        -- matching after that object has stopped being a creature, and is
        -- what LeavingPermanent.Haunted compares against.
        arrived <- Event.changeZonesTogether settle (fmap (\oid -> (oid, Zone.Exile)) (Maybe.fromMaybe [] cards))
        Foldable.for_ (Foldable.concatMap Foldable.toList arrived) $ \newId ->
          State.modify' (\g -> g {GameState.links = (GameState.links g) {Links.haunting = Map.insert newId haunted (Links.haunting (GameState.links g))}})
    _ -> pure ()
