{-# LANGUAGE Safe #-}

-- applyOneEffect's arms from dealDamage to exchangeBlocks, one function per
-- Effect constructor, cut from Parun.Engine.Resolve.Effect along its order so the
-- arms compile in parallel. Each takes the recursion of Parun.Engine.Resolve.Effect
-- it calls back into, then the resolution parameters its body reads, then the
-- constructor's fields.
module Parun.Engine.Resolve.Arms.Damage where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Either as Either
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
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Choice as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Damage as Event
import qualified Parun.Engine.Event.Destruction as Event
import qualified Parun.Engine.Event.Library as Event
import qualified Parun.Engine.Event.Outside as Event
import qualified Parun.Engine.Event.Propose as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Resolve.Common as Common
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Restamp as Restamp
import qualified Parun.Engine.Sector as Sector
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.TextWord as TextWord
import qualified Parun.Engine.Throwing as Throwing
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.ActivateManaAbilities as ActivateManaAbilities
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AnnouncedChoice as AnnouncedChoice
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.AttackChoice as AttackChoice
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CarryOver as CarryOver
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.ChangeText as ChangeText
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChooseCastSpell as ChooseCastSpell
import qualified Parun.Types.ChooseDamageSource as ChooseDamageSource
import qualified Parun.Types.ChooseGroup as ChooseGroup
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.ChoosePlayerAtRandom as ChoosePlayerAtRandom
import qualified Parun.Types.ChoseSecretly as ChoseSecretly
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControlDuration as ControlDuration
import qualified Parun.Types.ControlPlayer as ControlPlayer
import qualified Parun.Types.ControlPlayerNext as ControlPlayerNext
import qualified Parun.Types.ControlSpan as ControlSpan
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestroyedPermanents as DestroyedPermanents
import qualified Parun.Types.DiceReading as DiceReading
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.ExchangeBlocks as ExchangeBlocks
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Fight as Fight
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FlipCoin as FlipCoin
import qualified Parun.Types.FlipCount as FlipCount
import qualified Parun.Types.FlipStop as FlipStop
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Grouping as Grouping
import qualified Parun.Types.HandActionPerformer as HandActionPerformer
import qualified Parun.Types.JoinAttack as JoinAttack
import qualified Parun.Types.JoinedAttack as JoinedAttack
import qualified Parun.Types.LandedThrow as LandedThrow
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LoopPick as LoopPick
import qualified Parun.Types.LoopPool as LoopPool
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaAdded as ManaAdded
import qualified Parun.Types.ManaAddedCause as ManaAddedCause
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveMana as MoveMana
import qualified Parun.Types.NoteKind as NoteKind
import qualified Parun.Types.Noted as Noted
import qualified Parun.Types.NumberFloor as NumberFloor
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OpenSearch as OpenSearch
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.OutsideDestination as OutsideDestination
import qualified Parun.Types.PastRoll as PastRoll
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerControl as PlayerControl
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RemoveFromCombat as RemoveFromCombat
import qualified Parun.Types.ReselectAttack as ReselectAttack
import qualified Parun.Types.ReselectedAttack as ReselectedAttack
import qualified Parun.Types.Result as Result
import qualified Parun.Types.RollDie as RollDie
import qualified Parun.Types.RollEnd as RollEnd
import qualified Parun.Types.RollExtreme as RollExtreme
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchPlace as SearchPlace
import qualified Parun.Types.SearchPortion as SearchPortion
import qualified Parun.Types.SecretChoice as SecretChoice
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.ShownDie as ShownDie
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.StoredResult as StoredResult
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TurnFaceDown as TurnFaceDown
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Unblocking as Unblocking
import qualified Parun.Types.Zone as Zone

dealDamage :: (Game.Type.Game Result.Result -> Game.Type.Game ()) -> (Game.Type.Game Result.Result -> Settle.Settle) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> DealDamage.DealDamage -> Game.Type.Game ()
dealDamage runPreventionRiders settleWith runSubgame resolving source controller legal (DealDamage.MkDealDamage parts dealer sweep excess mTally mDamaged mExcessTally unpreventable) = do
  -- CR 101.4 / 608.2h: judged on the board the event it is part of began on,
  -- where a payment is part of it too (Common.joinsPayments): the scenario
  -- osseous-sticktwister-s-damage-counts-a-weakness-sacrificed-beside-it
  -- proves it.
  gs <- Common.actionBoard resolving source
  let viewOf = Slots.effectViewOf resolving source legal gs
      -- CR 120.1a: damage only to a battle, creature, or planeswalker, so every
      -- object an ObjectRef names goes through Damage.damageRecipient and none
      -- is trusted. A player recipient survives untouched (CR 115.4, CR 120.3a).
      recipientsOf ref = Maybe.mapMaybe (Damage.damageRecipient gs) (Common.objectRefRecipients legal resolving controller source gs ref)
      -- WHO DEALS IT (CR 120.1): `source` is CR 113.7's default, and a `dealer`
      -- slot is CR 120.2b's exception. Resolved here and carried on the
      -- DamageEvent, so every later reader of "what dealt this" sees the
      -- redirected source. CR 608.2b applies to a dealer as to a recipient: a
      -- dealer whose target went illegal names no object and deals nothing.
      --
      -- EVERY object the slot names deals (Allies at Last), each paired with
      -- the context its amount is read in: the slot naming that dealer alone,
      -- so "equal to their power" is each one's own. A sweep (CR 608.2h) is
      -- found now and bound under the same name, Judgment of Alexander's
      -- commanders.
      bindings = Slots.slotBindings resolving gs
      dealers = case dealer of
        Nothing -> [(source, Slots.effectContext gs resolving controller source legal bindings)]
        Just slot ->
          fmap (\oid -> (oid, Slots.effectContextNaming slot oid gs resolving controller source legal bindings)) (ListUtils.nubOrd (Slots.objectRefObjects legal resolving controller source gs (Maybe.fromMaybe (ObjectRef.InSlot slot) sweep)))
  pool <- State.gets (Scratch.loopPool . GameState.scratch)
  (dealtEvents, excessDealt) <- do
    -- HOW MUCH, read ONCE PER RECIPIENT off the clause that named it: Acidic
    -- Soil's "damage to each player equal to the number of lands they
    -- control" is one amount per seat, and Char's "4 damage to any target and
    -- 2 damage to you" is one amount per clause. Still one action under CR
    -- 608.2f, since every read is against the same pre-effect state. Both
    -- kinds of recipient get it, keyed to recipientSeat. An unevaluable
    -- amount drops that recipient, and so does a zero (CR 120.8).
    --
    -- CR 601.2d's division is read the same way, each recipient handed its
    -- own part (Quantity.Share). A target CR 608.2b found illegal is never
    -- reached, so its part is dealt to nobody rather than reassigned:
    -- data/scenarios/divide's Forked Lightning case proves it.
    let amountFor context quantity recipient =
          let sharing = context {Filter.shares = Binding.sharesOf recipient (Slots.slotBindings resolving gs)}
           in case Common.recipientSeat source gs recipient of
                Nothing -> Quantity.evaluateFor viewOf sharing gs resolving source quantity
                Just pid -> Common.evaluateForRecipient viewOf sharing gs resolving source pid quantity
        -- ONE event list from EVERY clause the instruction names, so a
        -- sentence naming objects and players at once -- Molten Disaster's
        -- "each creature without flying and each player" -- reaches
        -- applyDamage as a single CR 608.2f batch rather than one per clause.
        --
        -- And one EVENT per recipient within that batch
        -- (docs/decisions/whether-one-instruction-naming-a-recipient-twice-deals-one-damage-event.md),
        -- which is Replacement.oneEventPerRecipient's business: two clauses can
        -- name the same recipient -- Char aimed at its own caster -- and one
        -- source dealing damage to one recipient at one moment deals one event.
        --
        -- And from every DEALER: several objects dealing under one
        -- instruction deal at once (CR 608.2f), each its own event's source
        -- (CR 120.1).
        -- data/scenarios/allies-at-last-a-shield-is-divided-between-its-two-dealers.json
        -- proves the batch.
        aimed =
          do
            (dealt, context) <- dealers
            part <- Foldable.toList parts
            recipient <- recipientsOf (DamagePart.ref part)
            Just n <- [amountFor context (DamagePart.quantity part) recipient]
            Monad.guard (n > 0)
            -- CR 615.12's "the damage can't be prevented" rides each event,
            -- so it outlives no event this instruction deals.
            pure (Event.damageEvent gs DamageKind.Noncombat (Just resolving) dealt recipient (Integer.toNaturalSaturating n)) {DamageEvent.unpreventable = unpreventable}
        events = Replacement.oneEventPerRecipient aimed
        -- CR 120.4a, and BEFORE applyDamage's CR 120.4b, against the same
        -- pre-effect state every amount was read against.
        (rewritten, excessMoved) = Damage.redirectExcess gs excess events
    case pool of
      -- One member's part of a loop's damage, dealt with every other's as the
      -- pass ends (Common.dealingTogether).
      Just (LoopPool.Damage earlier) -> ([], 0) <$ State.modify' (Common.setPool (Just (LoopPool.Damage (earlier <> Seq.fromList rewritten))))
      _ | Foldable.null rewritten -> pure ([], 0)
      _ -> do
        settled <- dealBatch runPreventionRiders settleWith runSubgame rewritten
        -- "This way" is what this instruction's dealer dealt (CR 120.1): a
        -- redirect keeps the dealer, and Eye for an Eye's added damage is its
        -- own, the scenario eye-for-an-eye-damage-back-is-not-damage-dealt-this-way.
        --
        -- Unprinted: the excess several dealers deal one recipient together
        -- (CR 120.10). Each dealer's is counted against its own bar, and
        -- Parun.Codec.DealDamage refuses several dealers beside a tally.
        --
        -- CR 120.4a: an instruction that sends the excess elsewhere counts what
        -- it sent instead, before prevention.
        let dealtBy dealt = filter ((== dealt) . DamageEvent.source) settled
            excessLeft = Foldable.sum (fmap (\(dealt, _) -> Damage.excessDealt gs dealt (fmap DamageEvent.target events) (dealtBy dealt)) dealers)
        pure (filter ((\x -> Foldable.elem x (fmap fst dealers)) . DamageEvent.source) settled, if Maybe.isJust excess then excessMoved else excessLeft)
  -- Syphon Soul's "the damage dealt this way": the SETTLED total, after CR
  -- 615's prevention had its say, so a shielded player contributes only what
  -- got through. Bound even at 0, LoseLife's tally's posture.
  Foldable.for_ mTally $ \slot -> State.modify' (Common.bindAmountSlot resolving slot (Foldable.sum (fmap DamageEvent.amount dealtEvents)))
  -- Goblin Negotiation's "excess damage dealt to that creature this way", the
  -- same posture.
  Foldable.for_ mExcessTally $ \slot -> State.modify' (Common.bindAmountSlot resolving slot excessDealt)
  -- Incinerate's "a creature dealt damage this way" and Chandra, Roaring
  -- Flame's "each player dealt damage this way": the recipients the settled
  -- events reached (CR 120.4b), so one whose damage was all prevented (CR
  -- 615.6) is not among them. The objects bound onto `resolving` as a group,
  -- Destroy's `permanents` shape, and the players beside them as recipients,
  -- PlayerRef.EachInSlot's read; nothing is bound when nothing was damaged.
  Foldable.for_ mDamaged $ \slot -> do
    let hit = ListUtils.nubOrd (Maybe.mapMaybe (Recipient.objectOf . DamageEvent.target) dealtEvents)
        players = Set.fromList (Maybe.mapMaybe (Recipient.playerOf . DamageEvent.target) dealtEvents)
        binding =
          (Binding.toPlayers players)
            { Binding.Type.objects = if Foldable.null hit then Nothing else Just (Seq.fromList hit)
            }
    Monad.unless (Foldable.null hit && Set.null players) (State.modify' (Common.overHolderBindings resolving (Map.insert slot binding)))

-- CR 608.2f's "each such action is processed simultaneously": deal these events
-- as ONE batch, not one call per recipient, answering what was dealt, and run
-- what follows from it inside this resolution. CR 614.1a: what a run-effects
-- rewrite put in a replaced event's place comes first, then CR 615.5's
-- "immediately afterward", the additional effect of a shield this damage spent.
dealBatch :: (Game.Type.Game Result.Result -> Game.Type.Game ()) -> (Game.Type.Game Result.Result -> Settle.Settle) -> Game.Type.Game Result.Result -> [DamageEvent.DamageEvent] -> Game.Type.Game [DamageEvent.DamageEvent]
dealBatch runPreventionRiders settleWith runSubgame events = do
  settled <- Damage.applyDamage (settleWith runSubgame) events
  Settle.queued (settleWith runSubgame)
  runPreventionRiders runSubgame
  pure settled

-- CR 701.14. Every clause of the rule is one line here, and none of them is a
-- read of what the effect IS: the amounts come off the projection, the kind is
-- data, and the pair guard is arithmetic on two Maybes.
fight :: (Game.Type.Game Result.Result -> Game.Type.Game ()) -> (Game.Type.Game Result.Result -> Settle.Settle) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Fight.Fight -> Game.Type.Game ()
fight runPreventionRiders settleWith runSubgame resolving controller legal payload = do
  gs <- State.get
  let (firsts, seconds) = Common.fightSides resolving legal payload gs
  pairs <- if Fight.paired payload then pairFighters controller firsts seconds else pure (zip firsts seconds)
  excessDealt <- case pairs of
    [] -> pure 0
    -- The excess is the first pair's: Parun.Codec.Fight refuses a paired
    -- fight's tally.
    ((oneId, _), (twoId, _)) : _ -> do
      -- CR 701.14d: "the damage dealt when a creature fights ISN'T COMBAT
      -- DAMAGE", so DamageKind.Noncombat and never the combat damage path.
      -- Each creature is its own blow's source (CR 120.2b), which is what makes
      -- an ordinary fight two dealers and a self-fight one.
      --
      -- Zero is dropped rather than dealt (CR 120.8), the same guard the
      -- DealDamage arm above writes.
      let blow dealer victim amount =
            if amount > 0
              then [Event.damageEvent gs DamageKind.Noncombat (Just resolving) dealer (Recipient.ToCreature victim) (Integer.toNaturalSaturating amount)]
              else []
          -- CR 701.14c: "if a creature fights itself, it deals damage to
          -- itself equal to TWICE its power" -- ONE event, not two of its
          -- power. Every observer that sums (marked damage, CR 120.4a's
          -- excess, lifelink, CR 615.7's amount-based shield) agrees either
          -- way; one that counts events (CR 122.1c's shield counters, a
          -- damage trigger) does not, which is why the rule bothers to say
          -- it.
          --
          -- Both reads of the same power off the same pre-effect state, so
          -- doubling one is the same number as summing the two; written as
          -- the rule words it.
          blows ((one, onePower), (two, twoPower))
            | one == two = blow one one (2 * onePower)
            | otherwise = blow one two onePower <> blow two one twoPower
          events = Foldable.concatMap blows pairs
      -- Each creature fought, whatever damage it dealt: a 0-power fighter
      -- still fights (CR 701.14a). One act for a self-fight (CR 701.14c).
      -- data/scenarios/foe-razer-regent-grows-each-creature-you-control-that-fought.json
      -- proves it. They fight simultaneously (CR 608.2f), so the acts are one
      -- event group:
      -- data/scenarios/card-trigger/neyith-of-the-dire-hunt-draws-once-when-two-creatures-you-control-fight.json
      -- proves it.
      State.modify' . Event.simultaneouslyPure $ \g ->
        Foldable.foldl'
          (\h oid -> Event.recordEvent (GameEvent.PermanentActed (PermanentActed.MkPermanentActed PermanentAction.Fight oid Nothing Nothing [] Nothing)) h)
          g
          (ListUtils.nubOrd (Foldable.concatMap (\((one, _), (two, _)) -> [one, two]) pairs))
      -- ONE batch: CR 701.14a's "each of those creatures deals damage" is one
      -- action, so the two blows land simultaneously and a creature that dies
      -- to the first still dealt the second. A paired fight's pairs share it,
      -- Ezuri's Predation's ruling of 2015-11-04 that the fights happen at the
      -- same time:
      -- data/scenarios/ezuris-predation-fights-every-pair-in-one-damage-batch.json
      -- proves it.
      if Foldable.null events
        then pure 0
        else do
          settled <- dealBatch runPreventionRiders settleWith runSubgame events
          -- CR 120.10, the DealDamage arm's reading: what the first creature
          -- SETTLED on the second (CR 120.4b), against the second's bar on the
          -- board the fight began on, which counts damage already marked and
          -- the first's deathtouch (Damage.excessThreshold), the card's
          -- ruling of 2025-10-02.
          -- data/scenarios/the-last-agni-kai-counts-a-deathtouch-fighters-second-point-as-excess.json
          -- proves the dealer.
          pure (Damage.excessDealt gs oneId [Recipient.ToCreature twoId] (filter ((== oneId) . DamageEvent.source) settled))
  -- The Last Agni Kai's "is dealt excess damage this way". Bound even at 0,
  -- DealDamage's excessTally's posture, and so when no fight happens (CR
  -- 701.14b).
  Foldable.for_ (Fight.excessTally payload) $ \slot -> State.modify' (Common.bindAmountSlot resolving slot excessDealt)

-- CR 608.2d: the resolving controller pairs each member of the smaller group
-- with a different member of the other, one ChoosePermanent per member of the
-- smaller (the first group's at equal size), so a larger group's extras fight
-- nothing. Elided where one candidate is left (Game.chooseAmong). The pairs
-- are ordered by the asking order.
pairFighters :: PlayerId.PlayerId -> [(ObjectId.ObjectId, Integer)] -> [(ObjectId.ObjectId, Integer)] -> Game.Type.Game [((ObjectId.ObjectId, Integer), (ObjectId.ObjectId, Integer))]
pairFighters controller firsts seconds =
  let pairEach subjects pool = fmap (reverse . fst) (Foldable.foldlM (pickFor pool) ([], Set.empty) subjects)
      pickFor pool (made, taken) subject = do
        let remaining = filter ((\x -> Set.notMember x taken) . fst) pool
            picks = if Set.null taken then Seq.empty else Seq.singleton (controller, taken)
        answer <- Game.chooseAmong (\decider who offered -> Prompt.ChoosePermanent decider who (fst subject) offered picks Nothing) controller (fmap fst remaining)
        pure $ case answer >>= \oid -> Foldable.find ((== oid) . fst) remaining of
          Just other -> ((subject, other) : made, Set.insert (fst other) taken)
          Nothing -> (made, taken)
   in if Foldable.length seconds < Foldable.length firsts
        then fmap (fmap (\(two, one) -> (one, two))) (pairEach seconds firsts)
        else pairEach firsts seconds

modifyTarget :: Maybe GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ModifyTarget.ModifyTarget (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
modifyTarget began resolving source controller legal chosen modify@(ModifyTarget.MkModifyTarget _ _ ref _) = do
  -- The affected objects are enumerated once, by the same sweep every
  -- ObjectRef-taking opcode uses. Nothing to affect (an illegal slot per CR
  -- 608.2b, a set that matched nothing) arrives as the empty list.
  --
  -- The CHOSEN ref is asked through askingObjects instead, Effect.Pair's
  -- reason: CR 608.2d's choice is an ask, which the pure sweep cannot make.
  -- Mirkwood Trapper's "that player chooses an attacking creature. It gets
  -- +2/+0" is the reader.
  --
  -- `began` is the board an earlier part of the same instruction began on
  -- (Common.applyClauseStep), which the objects and the values are read off
  -- (CR 611.2c, 608.2h). The scenario
  -- smugglers-surprise-protects-a-creature-whose-hexproof-costs-its-petroglyphs-bonus
  -- proves the objects' half,
  -- fatal-frenzy-reads-its-x-before-the-trample-costs-a-petroglyphs-bonus the
  -- values'.
  board <- State.gets (\live -> maybe live (\was -> Common.boardAsOf resolving source was live) began)
  affected <- Common.askingObjects (maybe Common.Present (const (Common.Possible (pure board) (\_ _ -> True))) began) Nothing resolving source controller legal chosen ref
  State.modify' (modified board resolving source controller legal modify affected)

-- modifyTarget over the objects its reference named, as a state function:
-- Parun.Engine.Resolve.wouldDestroyOf asks it of a board nothing resolved on.
-- `board` is the one its values are read off (CR 608.2h).
modified :: GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ModifyTarget.ModifyTarget (GrantedAbility.GrantedAbility Card.Type.Card) -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
modified board resolving source controller legal (ModifyTarget.MkModifyTarget duration modification ref each) affected gs =
  -- CR 611.2c's third sentence: an effect modifying no characteristic and no
  -- controller (CR 613.11's layer, a classification) keeps a described group
  -- live, so a creature matching only later is in it, and the effect is stored
  -- even while nothing matches. One frozen value serves every member, so a
  -- per-object `each` keeps the frozen sets.
  let live = case (ref, each) of
        (ObjectRef.EachMatching f, Nothing) | Projection.layer modification == Layer.Rules -> Just f
        _ -> Nothing
   in case (live, Common.frozenAffected gs affected) of
        (Nothing, []) -> gs
        (_, targets) -> case Expiry.arm (Just resolving) legal controller source duration gs of
          -- CR 611.2b: the duration never started, so nothing is stored.
          Nothing -> gs
          Just expiry ->
            -- CR 611.2c: the swept ids are frozen into the stored effect, so the
            -- set never changes afterwards, unless `live` kept it a class. ONE
            -- effect over the whole set, which is one timestamp for CR 613.7 to
            -- order.
            --
            -- CR 608.2h / 611.2d: the VALUE is locked here too, against the
            -- SOURCE (CR 113.7a) and its controller, not an affected object.
            -- CR 601.2b's announced X is read off `resolving` instead, since
            -- only the ability object holds it. A quantity that cannot be
            -- evaluated now is undetermined for good, so nothing is stored.
            --
            -- Through effectContext and NOT Filter.contextFor, so the resolution's
            -- own slot bindings ride along: Rush of Blood's X is the power of the
            -- creature in its own target slot, and a slotless context answers
            -- Nothing and stores nothing at all.
            --
            -- With `each` named, CR 701.10b's "that creature's power" instead: the
            -- freeze runs once per affected object with that object bound under
            -- the name, and each gets an effect of its own value.
            --
            -- A name the modification states for the resolving ability's own
            -- object is that object's ability as acquired beside it
            -- (Binding.nameAsRead), so an acquired Gliding Licid's "loses this
            -- ability" names that ability alone; a name stated for another
            -- object stays as written. A REGRESSION FENCE: the Licid's attach
            -- re-timestamps the grant past the removal (CR 613.7e), so no
            -- board observes the qualified name.
            let context = Slots.effectContext board resolving controller source legal (Slots.slotBindings resolving board)
                asRead = case modification of
                  Modification.LoseNamedAbility name | targets == [source] -> Modification.LoseNamedAbility (Binding.nameAsRead (Slots.resolvingAbilityName resolving gs) name)
                  _ -> modification
                freezeFor objs ctx = (objs, Projection.freezeQuantities (Slots.effectViewOf resolving source legal board) board resolving source ctx asRead)
                frozenSets = case each of
                  Nothing -> [freezeFor targets context]
                  Just slot -> fmap (\t -> freezeFor [t] (Slots.effectContextNaming slot t board resolving controller source legal (Slots.slotBindings resolving board))) targets
                -- CR 113.11: a part adding a keyword is not created for an
                -- object that can't have it now, and never comes back. The
                -- scenario archetype-of-courage/cr-113-11-a-resolved-grant-is-not-created-and-stays-gone-after-the-archetype-leaves
                -- proves it.
                store swept g m = case (live, Projection.admitting gs m swept) of
                  (Nothing, []) -> g
                  (_, objs) -> stored objs g m
                stored objs g m =
                  let (ts, g1) = Game.freshTimestamp g
                      eff =
                        ContinuousEffect.MkContinuousEffect
                          { ContinuousEffect.source = source,
                            ContinuousEffect.timestamp = ts,
                            ContinuousEffect.expiry = expiry,
                            ContinuousEffect.modification = m,
                            ContinuousEffect.textBoxes = Projection.exchangedTextBoxes m objs g,
                            ContinuousEffect.affected = maybe (Affected.TheseObjects (Set.fromList objs)) (Affected.Matching . Common.liveClass legal resolving controller source gs) live
                          }
                   in g1 {GameState.stored = (GameState.stored g1) {StoredEffects.continuousEffects = eff : StoredEffects.continuousEffects (GameState.stored g1)}}
                -- CR 608.2h: a granted ability's AtGrant seats and objects are fixed
                -- now, Hellish Rebuke's caster and the card Massimo, the Magician
                -- exiled among them; their scenarios prove it.
                storeSet g (objs, frozen) = case frozen of
                  Nothing -> g
                  Just m -> Foldable.foldl' (store objs) g (fmap (Common.bakeAtGrant (Common.oneSeat legal resolving source controller board) (Slots.objectRefObjects legal resolving controller source board) . bakeActivator) (Common.expandGrant legal resolving controller source board m))
                -- CR 109.5 / 602.1b: a reference to who may activate a granted
                -- ability, written outside its quotes, is the grant's own text,
                -- so its "you" is this resolution's controller (Martyrdom's
                -- "Only you"), baked now as the seat it names. data/scenarios'
                -- Martyrdom files prove it.
                --
                -- Unprinted: a reference naming several players or none stays
                -- unbaked, read from the receiver's controller, and a static
                -- grant's is never baked. Parun.AbilitySlotLintSpec's "CR 602.1b
                -- no card grants an activated ability whose activator names
                -- other than you" keeps both out of card data.
                bakeActivator m = case m of
                  Modification.GainAbility (GrantedAbility.Activated a)
                    | Activator.Player who <- ActivatedAbility.activator a,
                      [p] <- Slots.playerRefPlayers legal resolving source controller gs who ->
                        Modification.GainAbility (GrantedAbility.Activated a {ActivatedAbility.activator = Activator.Player (PlayerRef.Specific p)})
                  _ -> m
             in Foldable.foldl' storeSet gs frozenSets

-- CR 608.2d: a word swap is not among CR 601.2b-d's announcements, so the
-- choice is made here, as the effect applies. Observable: a countered Magical
-- Hack is never asked.
changeText :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ChangeText.ChangeText -> Game.Type.Game ()
changeText resolving source controller legal (ChangeText.MkChangeText families newWord slot duration) = case Slots.legalOne slot legal of
  Just recipient -> case Recipient.objectOf recipient of
    Nothing -> pure ()
    Just target -> do
      gs0 <- State.get
      let decider = Decide.deciderFor controller gs0
          -- CR 612.2: which words are offered is a CLASSIFICATION of the
          -- effect (which families), never its identity; the "can't be Wall"
          -- restriction rides in from the data as `newWord`.
          question = Prompt.ChooseWordSwap decider controller resolving slot families newWord
      answer <- Game.choose question
      -- CR 612.2: an unswappable answer is filtered, not trusted (the
      -- chooseAmong posture), and a card leaving no legal swap changes
      -- nothing. Proved by Parun.CounterspellSpec's TextSwapLegality.
      Foldable.for_ (if TextWord.swappable families newWord answer then Just answer else TextWord.firstSwap families newWord) $ \(from, to) -> State.modify' $ \gs ->
        -- CR 611.2a's Indefinite unless the card states a duration (Crystal
        -- Spray's "until end of turn"), armed through Expiry like the other
        -- storing arms; Nothing when the duration has already passed.
        case Expiry.arm (Just resolving) legal controller source duration gs of
          Nothing -> gs
          Just expiry ->
            -- CR 611 / 612: a continuous effect over the one target, with the
            -- announced (from, to) baked in. Resolve constructs the
            -- Modification but never cases on one.
            let (ts, gs1) = Game.freshTimestamp gs
                eff =
                  ContinuousEffect.MkContinuousEffect
                    { ContinuousEffect.source = source,
                      ContinuousEffect.timestamp = ts,
                      ContinuousEffect.expiry = expiry,
                      ContinuousEffect.modification = Modification.ChangeWord (ChangeWord.MkChangeWord from to),
                      ContinuousEffect.textBoxes = Nothing,
                      ContinuousEffect.affected = Affected.TheseObjects (Set.singleton target)
                    }
             in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.continuousEffects = eff : StoredEffects.continuousEffects (GameState.stored gs1)}}
  -- CR 608.2b: an illegal target is not affected by this part, and CR 608.2d's
  -- announcement belongs to an effect that IS applied, so nothing is asked.
  _ -> pure ()

-- The second place mana is PRODUCED into a pool (CR 106.3) -- the MoveMana arm
-- below puts mana in one without producing any. An ACTIVATED mana ability is
-- applied by Cost.tapForMana and never resolves (CR 605.3b), and CR 605.4a's
-- triggered one reaches this arm through performTriggeredManaAbility rather
-- than off the stack; what resolves here in the ordinary way is a triggered
-- producer CR 605.1b leaves out, Burning-Tree Emissary's shape.
--
-- CR 605.1b's "mana being added to a player's mana pool" is recorded here as
-- well as on Cost's road, one event per recipient, carrying
-- ManaAddedCause.Resolution so that CR 605.5a can tell the two apart
-- (Parun.Engine.ManaAbility.firedFromManaAbility). A trigger watching it is
-- therefore an ORDINARY triggered ability and uses the stack, which
-- data/scenarios/mana's CR 605.5a Caged Sun scenario proves off Crumbling
-- Vestige.
--
-- CR 605.4a's inline road reaches this arm too, and its addition is a
-- Resolution like any other: CR 605.5a's question is whether an ACTIVATED
-- mana ability added the mana, and a triggered mana ability is not one. What
-- the activation itself added is recorded by Parun.Engine.Cost.tapForManaWith
-- instead, and carries ManaAddedCause.ManaAbility.
--
-- CR 106.4: into the pool of the player the effect names, read through
-- playerRefPlayers like every other slot read (CR 608.2b). The type and the CR
-- 106.3 tags come from the ability's SOURCE, the payment path's own readers.
-- The RETENTION (CR 106.4) and CR 106.6's two clauses -- the restriction and
-- the rider -- are what come off the INSTRUCTION instead, stamped onto every
-- unit it adds (CR 106.6a).
--
-- The RIDER's stamp here is a regression fence rather than a proven behaviour:
-- both printings that write one (Boseiju, Who Shelters All and Delighted
-- Halfling) are mana abilities and take the inline CR 605.3b road instead, so
-- neutralising this line leaves the whole suite green. CR 106.6a states it
-- anyway, which is why the line is here. The CR 607.2a sourceLastExiled stamp
-- is a fence for the same reason: Ice Cauldron, its one producer, is a mana
-- ability too. So is the spend trigger's: Pyromancer's Goggles is one.
addMana :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ManaAddition.ManaAddition -> Game.Type.Game ()
addMana resolving source controller legal (ManaAddition.MkManaAddition ref production count retention restriction rider whenSpent choosesColor) = do
  gs0 <- State.get
  -- CR 106.3: how many units this ONE instruction adds, read off the board at
  -- RESOLUTION rather than off the card -- Cabal Coffers' "for each Swamp you
  -- control". Parun.Engine.Production.manaOptionsOfGiven evaluates the same quantity
  -- for CR 605.3b's inline road, so the offer and the addition measure one
  -- board. A negative count adds nothing, and an undeterminable one reads 0.
  let howMany = max 0 (Integer.toIntSaturating (Maybe.fromMaybe 0 (Quantity.evaluateFor (Slots.effectViewOf resolving source legal gs0) (Slots.effectContext gs0 resolving controller source legal (Slots.slotBindings resolving gs0)) gs0 resolving source count)))
      sourceHere = Projection.project source gs0
      unitOf manaType =
        ManaUnit.MkManaUnit
          { ManaUnit.manaType = manaType,
            ManaUnit.tags = Production.productionTagsGiven sourceHere source gs0,
            ManaUnit.retention = retention,
            ManaUnit.restrictions = Set.fromList (Maybe.maybeToList restriction),
            ManaUnit.rider = rider,
            ManaUnit.spendTrigger = Production.spendTriggerOf (Just resolving) legal (Slots.resolvingAbilityName resolving gs0) controller source gs0 =<< whenSpent,
            ManaUnit.sourceChoices = Production.sourceChoicesOf restriction (Game.readingAcquisition resolving source gs0 source) source gs0,
            ManaUnit.sourceLastExiled = Production.lastExiledWith restriction (Slots.resolvingAbilityName resolving gs0) (Game.readingAcquisition resolving source gs0 source) source gs0,
            ManaUnit.producer = Production.producerOf sourceHere source gs0,
            ManaUnit.undecided = False
          }
      -- CR 614.1a: False Dawn's "spells and abilities you control that would
      -- add colored mana instead add that much white mana", applied to the
      -- type each unit is added as.
      final manaType = ManaUnit.manaType (Replacement.resolutionUnit gs0 controller source (unitOf manaType))
      -- CR 605.1b's event, per recipient. Nothing is recorded where the
      -- instruction added no mana: an addition of none is no addition, and CR
      -- 605.1b's clause is about mana that arrived.
      recordAdded pid manaTypes =
        Monad.when (howMany > 0) $
          State.modify'
            ( Event.recordEvent
                ( GameEvent.ManaAdded
                    ( ManaAdded.MkManaAdded
                        { ManaAdded.player = pid,
                          ManaAdded.source = source,
                          ManaAdded.mana = manaTypes,
                          ManaAdded.cause = ManaAddedCause.Resolution
                        }
                    )
                )
            )
      -- CR 608.2c: the "that color" a later instruction reads is the colour of
      -- the mana added, written where Counters.chooseQuality writes a choice.
      -- With several recipients the last one's stands; no printing has both.
      --
      -- Foraging Wickermaw, the one printing (Scryfall o:"that color" o:"mana of
      -- any color", 2026-11-13), is a mana ability and takes
      -- Parun.Engine.Cost.tapForManaWith's road, so Synthetic Prism Myr's
      -- targeted ability is what reaches this one, in data/scenarios/mana-source.
      -- Common.endOwnChoices ends the write with the resolution.
      choose manaTypes =
        Monad.when choosesColor $
          State.modify' (Game.recordChoice Chosen.Colors (Game.readingAcquisition resolving source gs0 source) (const (Just (Mana.colorsAmong manaTypes))) source)
      -- Who is asked CR 105.4's or CR 106.8's question, in APNAP order (CR
      -- 101.4). Not Common.apnapPlayersOf: a recipient outside the turn order
      -- goes last rather than losing the mana CR 106.4 puts in their pool.
      choosers = ListUtils.nubOrd (Replacement.bySeat gs0 Just (Slots.playerRefPlayers legal resolving source controller gs0 ref))
  case Production.produced (Just controller) legal (Game.readingAcquisition resolving source gs0 source) source gs0 production of
    -- A settled run needs no question; the COUNT is how many times this one
    -- instruction adds it, and a clause adding mana of two DIFFERENT types
    -- writes two effects, run in printed order (CR 608.2c) -- except CR
    -- 607.2e's noted run and CR 701.10f's doubled pool, each one instruction
    -- of mixed types (Ice Cauldron, Doubling Cube). An empty run is CR
    -- 607.2d's "the chosen color" with nothing chosen, nothing noted or an
    -- empty pool: adding nothing is the honest answer.
    Production.Settles printed ->
      let run = fmap final printed
          units = Foldable.concat (replicate howMany (fmap unitOf run))
          recipients = Slots.playerRefPlayers legal resolving source controller gs0 ref
       in Monad.unless (Foldable.null run) $ do
            State.modify' (\gs -> Foldable.foldr (\pid -> Mana.addMana pid units) gs recipients)
            Foldable.traverse_ (\pid -> recordAdded pid (Set.fromList run)) recipients
            Monad.unless (Foldable.null recipients) (choose (Foldable.concat (replicate howMany run)))
    -- Several types is CR 105.4's choice, and it is the RECIPIENT's: CR 106.3
    -- has the effect instruct a player to add the mana, and CR 106.4 puts it in
    -- that player's pool. CR 101.4: several recipients are asked in APNAP
    -- order (`choosers`).
    --
    -- CR 105.4's choice is made ONCE for the whole instruction, which is what
    -- "two mana of any one color they choose" says (Stadium Vendors): the
    -- count replicates the unit the answer settled rather than asking again.
    -- "In any combination of colors" asks once per unit instead: Sarkhan,
    -- Fireblood's +1 (data/scenarios/sarkhan-fireblood-rummages-and-makes-mana-only-for-dragons.json).
    -- "Of different colors" asks once per run (Production.colorRuns) over the
    -- colours not yet picked: Open the Omenpaths
    -- (data/scenarios/open-the-omenpaths-adds-two-mana-of-two-colors.json).
    Production.Offers spread offered ->
      Foldable.for_ choosers $ \pid -> do
        -- Through Game.chooseAmong, the instruction being mandatory.
        -- Production.produced answers Offers only for two or more types.
        let pickAmong = Game.chooseAmong (\decider who -> Prompt.ChooseManaType decider who resolving) pid
            pick = fmap (Maybe.fromMaybe (NonEmpty.head offered)) (pickAmong (NonEmpty.toList offered))
            -- "Of different colors": each pick drops out of the next
            -- offer, the last one left taken unasked.
            pickDistinct runs candidates = case runs of
              [] -> pure []
              run : rest -> pickAmong candidates >>= maybe (pure []) (\picked -> (replicate run picked <>) <$> pickDistinct rest (filter (/= picked) candidates))
        manaTypes <-
          fmap final <$> case spread of
            ColorSpread.OneColor -> fmap (replicate howMany) pick
            ColorSpread.AnyCombination -> Monad.replicateM howMany pick
            ColorSpread.DifferentColors perColor -> pickDistinct (Production.colorRuns perColor howMany) (NonEmpty.toList offered)
        State.modify' (Mana.addMana pid (fmap unitOf manaTypes))
        recordAdded pid (Set.fromList manaTypes)
        choose manaTypes
    -- CR 106.8: each hybrid symbol asks the recipient which half it adds, once
    -- per unit of the count, in printed order; Elemental Resonance's ruling
    -- (2006-05-01) lets {W/U}{W/U} add {W}{U}. The recipients are asked as
    -- Offers' are.
    Production.PerSymbol symbols ->
      let added pid (symbol, halves@(first :| others)) = case others of
            [] -> pure (snd first)
            _ -> do
              half <- Maybe.fromMaybe (fst first) <$> Game.chooseAmong (\decider who -> Prompt.ChooseHybridHalf decider who resolving symbol) pid (fmap fst (NonEmpty.toList halves))
              pure (maybe (snd first) snd (Foldable.find ((==) half . fst) (NonEmpty.toList halves)))
       in Foldable.for_ choosers $ \pid -> do
            manaTypes <- fmap final . Foldable.concat <$> Monad.replicateM howMany (Foldable.concat <$> traverse (added pid) symbols)
            Monad.unless (Foldable.null manaTypes) $ do
              State.modify' (Mana.addMana pid (fmap unitOf manaTypes))
              recordAdded pid (Set.fromList manaTypes)
              choose manaTypes

-- CR 608.2c's instruction, carried out by somebody other than this spell's
-- controller: Drain Power's first sentence has the TARGETED player activate a
-- mana ability of each of their lands. Each activation then runs by CR 605.3,
-- and CR 602.2 is what makes every choice in it that player's -- only an
-- object's controller can activate its activated ability.
--
-- Through Cost.tapForMana, the funnel EVERY activation goes through, so this
-- road cannot come apart from the payment one: WHICH mana ability and which
-- colour are asked of the permanent's controller (Prompt.ChooseManaYield's
-- decider), the ability's own cost is paid by that player, CR 605.3b keeps it
-- off the stack, CR 405.6c's other effects run inline and CR 605.4a's triggered
-- mana abilities are applied where they stand. The engine picks none of it.
--
-- WHICH permanents: the ones each actor CONTROLS matching the filter, which is
-- where "they control" lives -- the filter itself is read in the SPELL's
-- context, where CR 109.5's "you" is its controller and not the actor
-- (Parun.Types.ActivateManaAbilities' haddock). Frozen before the first
-- activation, so a land that pays for another's ability by sacrificing itself
-- does not shorten the list mid-sweep; a permanent gone by the time its turn
-- comes simply offers nothing.
--
-- The ORDER within one actor's batch is the ACTOR's: CR 605.3a says when a
-- player may activate a mana ability and not in which order several of them
-- are activated, and CR 609.3's "as much as possible" makes an order that
-- leaves one permanent's ability unpayable a legal outcome rather than a
-- licence to reorder around it. Observable wherever one land's mana pays for
-- another's ability -- Mystic Gate after a Plains, which data/scenarios/mana's
-- "CR 605.3a the order the batch is activated in is the targeted player's"
-- scenario proves.
--
-- Asked at two or more, ON THE COUNT ALONE, as Prompt.OrderTimestamps' caller
-- is: whether two orders are distinguishable turns on choices this actor has
-- not made yet -- which mana ability of each permanent (Prompt.ChooseManaYield)
-- and what its cost then leaves in the pool -- so no gate here can tell. A
-- batch of one is one order.
activateManaAbilities :: (Game.Type.Game Result.Result -> ManaAbilityPerformer.ManaAbilityPerformer) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ActivateManaAbilities.ActivateManaAbilities -> Game.Type.Game ()
activateManaAbilities performManaAbility runSubgame resolving source controller legal (ActivateManaAbilities.MkActivateManaAbilities ref filter_) = do
  gs0 <- State.get
  let matching = Slots.battlefieldMatching legal resolving controller source gs0 filter_
      theirs pid = filter (\oid -> Projection.controllerOf oid gs0 == Just pid) matching
  -- CR 101.4's APNAP order over several actors, apnapPlayersOf's own
  -- intersection; Drain Power names one.
  Foldable.for_ (Common.apnapPlayersOf ref legal resolving source controller gs0) $ \pid -> do
    let batch = theirs pid
    ordered <- case batch of
      _ : _ : _ -> do
        gs1 <- State.get
        answer <- Game.choose (Prompt.OrderManaActivations (Decide.deciderFor pid gs1) pid batch)
        -- Filtered, not trusted: Game.permute keeps the gathered order for an
        -- answer that is not a permutation of the offered indices.
        pure (Game.permute batch answer)
      _ -> pure batch
    Foldable.traverse_ (Cost.tapForMana (performManaAbility runSubgame) pid) ordered

-- CR 106.13: one player loses all their unspent mana and another adds "the mana
-- lost this way". WHOLE UNITS cross (Mana.moveMana), which is the rule's second
-- sentence -- what produced the mana, its CR 106.4 retention and both of CR
-- 106.6's clauses are unchanged because nothing is re-derived.
--
-- The parenthetical -- "these may be the same player" -- falls out of the order
-- Mana.moveMana writes in: the pools empty first, so a card naming one player
-- on both sides nets the mana once. No gainer is CR 106.4's plain loss (Mana
-- Short).
--
-- The tally is how much mana the losers lost (Pygmy Hippo's "the amount of
-- mana that player lost this way"), bound even where it is none.
moveMana :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> MoveMana.MoveMana -> Game.Type.Game ()
moveMana settle resolving source controller legal (MoveMana.MkMoveMana fromRef toRef mTally) = do
  gs <- State.get
  lost <- Mana.moveMana settle (Common.apnapPlayersOf fromRef legal resolving source controller gs) (foldMap (\ref -> Common.apnapPlayersOf ref legal resolving source controller gs) toRef)
  Foldable.for_ mTally $ \slot -> State.modify' (Common.bindAmountSlot resolving slot lost)

search :: Settle.Settle -> (Game.Type.Game Result.Result -> ManaAbilityPerformer.ManaAbilityPerformer) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Search.Search -> Game.Type.Game ()
search settle performManaAbility runSubgame resolving source controller legal (Search.MkSearch searcherRef ownerRef zones outside quantity filter_ descriptions upTo destination counters underRef subject foundSlot handSlot librarySlot differentIn exactly andOr printedPortion selection total sharing) =
  -- CR 701.23a: match each candidate through its own CR 613 projection --
  -- rule 613.1 names no zone, so a card in any of the searched zones is folded
  -- exactly as a permanent is, and CR 208.2a's characteristic-defining power
  -- rides along at layer 7a.
  --
  -- Through effectContext and NOT Filter.contextFor, so the resolution's own
  -- slots ride along and a search filter naming one is answerable: Bifurcate's
  -- "with the same name as target nontoken creature" is CR 201.2a's
  -- Filter.Shares Name Bound over the slot the spell targeted, which a bare
  -- context would have answered False for on every card in the library.
  -- Parun.ResolveSpec's Bifurcate cases are what prove it.
  --
  -- A FUNCTION of the board rather than a value, so the slots come with it: CR
  -- 608.2c has the clauses carried out in order, so a slot an earlier clause of
  -- this same resolution bound is read here rather than as it stood when the
  -- arm was entered.
  --
  -- CR 109.5's "you" is the resolving controller, which effectContext supplies
  -- as the perspective; a search filter in the pool names no player, so no
  -- candidate's answer turns on it.
  --
  -- CR 701.3a: one candidate's VIEW carries the field no projection can fill --
  -- whether the CANDIDATE could legally be attached to the object this
  -- instruction fixes (Auratouched Mage's "an Aura card that could enchant
  -- it"). WHICH object that is comes from Search.subject: the searching
  -- ability's own SOURCE where the card says "it" of itself (CR 113.7), and
  -- otherwise the one object a slot this resolution has bound names --
  -- Sovereigns of Lost Alara's "that creature", CR 506.5's lone attacker, which
  -- its trigger stamped under Binding.attackingCreature. Answered by
  -- Attach.attachableWithLastKnown, whose live half is the same function the
  -- move goes through, so the offer and the move cannot disagree -- and whose
  -- other half is CR 608.2h: a source killed while its own trigger was on the
  -- stack is read as it MOST RECENTLY existed, so the search still finds the
  -- card that could have enchanted it, and putFound's own CR 608.2h branch is
  -- where that card then goes. Lazy, so a filter that never names
  -- Filter.CanAttachToSubject pays nothing for it.
  --
  -- A slot naming one PLAYER rather than an object makes that player the host
  -- (CR 303.4b): Curse of Misfortunes' "attached to that player", the enchanted
  -- player its BindPlayers clause bound. The scenarios
  -- curse-of-misfortunes-* are the proof.
  --
  -- A slot naming no object or player, or more than one, leaves rule 701.3a's question
  -- with nothing to be about, and the atom is False for every candidate -- a
  -- search that finds nothing rather than one that finds anything. The same
  -- reading putFound takes for where the card then goes, so the offer and the
  -- move agree there too.
  --
  -- No recursion to bound: this is called from a resolution rather than from
  -- inside a CR 613 fold, so the projections that question reaches start fresh.
  --
  -- CR 201.4's chosen names ride along with the slots, effectContext filling
  -- them for every position of a resolution alike (Ancient Vendetta's "cards
  -- with that name"). A function of the board rather than a value for the same
  -- reason the slots are: the clause that chose the name is an earlier one of
  -- this same resolution.
  let searchContext g = Slots.effectContext g resolving controller source legal (Slots.slotBindings resolving g)
      subjectOf g = case subject of
        Nothing -> Just (Recipient.ToObject source)
        Just slot ->
          let context = searchContext g
           in maybe (fmap Recipient.ToPlayer (Filter.soleInSlot Filter.slotPlayers slot context)) (Just . Recipient.ToObject) (Filter.soleInSlot Filter.slotObjects slot context)
      attachableTo searcher g oid host = case host of
        Recipient.ToPlayer _ -> Maybe.isJust (Attach.entryAttachmentFor searcher oid host g)
        _ -> Maybe.maybe False (\h -> Attach.attachableWithLastKnown searcher oid h g) (Recipient.objectOf host)
      viewOfCandidate searcher g oid =
        (Projection.viewOfObject oid g)
          { Filter.canAttachToSubject = Maybe.maybe False (attachableTo searcher g oid) (subjectOf g)
          }
      -- Search.descriptions: a candidate is a card some description admits,
      -- and which description each found card answers for is settled over
      -- the found set (Common.matchDescriptions). The scenarios
      -- gem-of-becoming-finds-underground-sea-as-the-swamp and
      -- gem-of-becoming-finds-one-card-per-description are the proof, and
      -- gem-of-becoming-may-leave-a-description-unfound that the descriptions
      -- state a quality (CR 701.23b).
      admits
        | Seq.null descriptions = filter_
        | otherwise = Filter.Type.And [filter_, Filter.Type.Or (Foldable.toList descriptions)]
      fits searcher g oid = Filter.matches (searchContext g) (viewOfCandidate searcher g oid)
      -- CR 608.2d: a put's pick offers no card that can't enter
      -- (Common.mayBePut).
      matches1 searcher g oid = fits searcher g oid admits && Common.mayBePut resolving source controller legal zones destination underRef searcher oid g
      described searcher g = Common.matchDescriptions (fits searcher g) descriptions
      -- CR 400.2: the library and the hand are the hidden zones. CR 701.23b,
      -- CR 701.23c and CR 701.23d are each scoped to a hidden zone, so this is
      -- what decides, PER ZONE, whether a find may be declined.
      isHidden zone = zone == Zone.Library || zone == Zone.Hand
      -- The places the printed "and/or" names: the zones, and outside the
      -- game where the card says so (CR 701.23j) and its destination can take
      -- a card from there -- see outsideArrival.
      places =
        Set.map SearchPlace.InZone zones
          <> (if outside && Maybe.isJust (Common.outsideArrival destination) then Set.singleton SearchPlace.OutsideTheGame else Set.empty)
   in do
        gs0 <- State.get
        -- Search.searcher names who searches; Search.owner names whose zones
        -- are read and whose library is shuffled. The searcher is prompted and
        -- offered CR 601.3's cast. Neither is `controller` except where a ref
        -- says so. CR 701.23i supplies the order, for searchers and owners alike.
        --
        -- CR 701.23i and CR 101.4: every searcher looks at the same cards and
        -- decides in APNAP order, and only then does anything move. So the
        -- first pass below only looks, answering each search's decision for the
        -- second to make; the finds are put and the libraries shuffled after the
        -- last decision, and a later searcher of the same library is offered what
        -- an earlier one found. One searcher of several libraries looks through
        -- them all before choosing from any (Jace, Architect of Thought's ruling
        -- of 2012-10-01), which
        -- visibility/cr-701-23a-private-look-jace-architect-of-thought-shows-every-library-before-the-first-pick
        -- proves.
        let inApnapOrder r = Common.apnapPlayersOf r legal resolving source controller gs0
            searchers = inApnapOrder searcherRef
            -- "Each player searches THEIR library" (Jungle Wayfinder) is ONE
            -- instruction applied per player, not the cross product of two
            -- folds: the zones read are whichever searcher this pass has
            -- reached. Rule 701.23a says only how to look, so which player's
            -- zones those are comes from the card's own sentence rather than
            -- from the rule. That is Parun.Types.PlayerRef.Candidate's reading,
            -- and the substitution is the same move Parun.Engine.Quantity
            -- .forCandidate makes for a per-player amount. Every other ref
            -- names a set of its own, so Extract's You/InSlot pair still
            -- crosses -- one searcher over one owner.
            -- Search.under: the player a found card enters the battlefield
            -- under (CR 110.2a), read on the board the cap reads (CR 608.2h).
            -- A ref naming no one player leaves it the searcher's: an ability
            -- whose one target is gone does not resolve (CR 608.2b), and no
            -- card prints a ref naming several.
            --
            -- Unprinted: a search's EntryController naming anything but a
            -- player's control -- an owner's, which hands the find to the owner
            -- of the zones searched, an instructed player or each owner,
            -- either of whom would put it there in the searcher's place, or a
            -- division, whose slot the search has yet to bind;
            -- Parun.EffectLintSpec keeps them out of card data.
            underFor searcher owner = case underRef of
              Just (EntryController.Stated (Just who)) -> case inApnapOrder who of
                [player] -> player
                _ -> searcher
              Just (EntryController.Stated Nothing) -> owner
              Just (EntryController.Instructed _) -> searcher
              Just EntryController.EachOwner -> searcher
              Just (EntryController.Divided _) -> searcher
              Nothing -> searcher
            ownersFor searcher = case ownerRef of
              PlayerRef.Candidate -> [searcher]
              _ -> inApnapOrder ownerRef
            -- How many cards this searcher may find (CR 701.23a), one count
            -- however many zones the card names, so a two-zone search caps the
            -- two together. PER SEARCHER (Common.evaluateForRecipient), every
            -- count off the same `gs0`: Winds of Abandon's "for each creature
            -- exiled this way, its controller searches", which the scenarios
            -- winds-of-abandon-overloaded-* prove. An unevaluable or
            -- non-positive quantity comes out as 0. A search that states no count at all -- Mana Severance's
            -- "any number of land cards" -- comes out as Nothing, and is bounded
            -- by what the searched zones hold, which is CR 701.23a's "all cards
            -- in that zone".
            capFor searcher = fmap (maybe 0 Integer.toNaturalSaturating . Common.evaluateForRecipient (Slots.effectViewOf resolving source legal gs0) (Slots.effectContext gs0 resolving controller source legal (Slots.slotBindings resolving gs0)) gs0 resolving source searcher) quantity
            -- Search.portion: the cards of the library the card itself names,
            -- a top count (Assemble the Team) read once on the same board (CR
            -- 608.2h), or the library cards a slot names (Phyrexian Portal's
            -- pile). It narrows the look and nothing else:
            -- docs/decisions/whether-a-search-printed-over-a-portion-of-a-library-searches-that-library.md.
            -- The scenarios assemble-the-team-* and phyrexian-portal-* are the
            -- proof.
            printedTop = case printedPortion of
              Just (SearchPortion.Top count) -> Just (evaluateCap count)
              Just (SearchPortion.Among _) -> Nothing
              Nothing -> Nothing
            printedAmong g = case printedPortion of
              Just (SearchPortion.Among slot) -> Just (Map.findWithDefault Set.empty slot (Filter.slotObjects (searchContext g)))
              Just (SearchPortion.Top _) -> Nothing
              Nothing -> Nothing
            -- CR 608.2h: what a found card enters with (Search.counters, CR
            -- 122.6) is determined once, on the board the cap reads.
            entering = Common.freezeCounters (Slots.effectViewOf resolving source legal gs0) (Slots.effectContext gs0 resolving controller source legal (Slots.slotBindings resolving gs0)) gs0 resolving source counters
            -- Search.total (CR 608.2d): may a card join the others found
            -- under the printed total? Each is weighed as the card it is
            -- where it is searched for (CR 701.23a), so an {X} in a library
            -- card's cost is 0 (CR 202.3e) -- Protean Hulk's ruling of
            -- 2018-03-16. The most is read once, on the board the cap reads
            -- (CR 608.2h). The scenario
            -- protean-hulk-dies-and-finds-creature-cards-within-total-mana-value-6
            -- is the proof.
            withinTotal g taken oid = maybe True (\cap_ -> Common.withinTotal (Quantity.evaluateFor (Slots.effectViewOf resolving source legal g) (searchContext g) g resolving) evaluateCap cap_ taken oid) total
            evaluateCap q = case Quantity.evaluateFor (Slots.effectViewOf resolving source legal gs0) (Slots.effectContext gs0 resolving controller source legal (Slots.slotBindings resolving gs0)) gs0 resolving source q of
              Just n | n > 0 -> Integer.toNaturalSaturating n
              _ -> 0
        looks <- fmap Foldable.concat . Traversable.for searchers $ \searcher -> Traversable.for (ownersFor searcher) $ \owner -> do
          let cap = capFor searcher
          -- CR 101.2: a player who can't search libraries does not, and finds
          -- nothing there. Asked BEFORE CR 601.3's offer below, which is made
          -- WHILE SEARCHING. The rest of the instruction still happens -- CR
          -- 701.23 says only how to look, so the shuffle is the card's own.
          --
          -- The prohibition names LIBRARIES (Leonin Arbiter), so it removes
          -- that one zone rather than the whole instruction: a prohibited
          -- searcher still looks through the graveyard the same card named.
          --
          -- Asked per (searcher, owner) pair and handed this resolution's own
          -- controller, because a prohibition narrows on both axes: whose
          -- library is looked through, and who controls the spell or ability
          -- causing the look (Ashiok, Dream Render). `controller` is CR
          -- 405.4's controller of the object whose instructions these are.
          prohibited <- State.gets (PlayerEffect.prohibitsSearching searcher owner controller)
          -- CR 614.1a, 701.23f (Aven Mindcensor): the cards of the library
          -- this searcher looks through in place of the whole, or Nothing
          -- where nothing replaces the search. Fixed ONCE, as the pass
          -- begins, so a card CR 601.3's cast takes out of it exposes no
          -- other (the card's 2021-03-19 ruling). Only the library is
          -- narrowed, and the shuffle below is still of all of it. The
          -- scenarios aven-mindcensor-* are the proof.
          --
          -- A printed portion (Search.portion) is a second source for the
          -- same cards, and only the cards both reach are searched -- the
          -- lesser of two tops:
          -- docs/decisions/what-a-replaced-search-leaves-of-a-search-printed-over-a-portion.md.
          --
          -- A top counts cards, so a token awaiting CR 704.5d is none of them
          -- (CR 108.2b), which
          -- cr-108-2b-a-token-on-top-of-a-library-is-not-one-of-aven-mindcensor-s-top-four-cards
          -- proves.
          --
          -- CR 701.23h: an instruction that continues a search (Tithe's second)
          -- keeps the portion that search was replaced with.
          -- claim-jumper-s-second-search-stays-in-aven-mindcensor-s-first-top-four
          -- proves it.
          continuing <- State.gets (Foldable.find (\x -> OpenSearch.searcher x == searcher && OpenSearch.owner x == owner) . Scratch.openSearches . GameState.scratch)
          narrowed <- State.gets $ \g -> case continuing of
            Just begun -> OpenSearch.portion begun
            Nothing -> fmap (\n -> Set.fromList (List.genericTake n (Game.cardsIn Zone.Library owner g))) (PlayerEffect.searchPortion searcher g)
          portion <- State.gets $ \g ->
            let library = Game.cardsIn Zone.Library owner g
                topOf n = Set.fromList (List.genericTake n library)
                parts = fmap topOf (Maybe.maybeToList printedTop) <> fmap (Set.intersection (Set.fromList library)) (Maybe.maybeToList narrowed <> Maybe.maybeToList (printedAmong g))
             in if Foldable.null parts then Nothing else Just (List.foldl1' Set.intersection parts)
          let inPortion zone oid = zone /= Zone.Library || maybe True (Set.member oid) portion
          -- The printed "and/or": the searcher picks which of the zones the
          -- card names to look through -- Delivery Moogle's "your library
          -- and/or graveyard" -- and the rest of the instruction, the shuffle
          -- included, follows the CHOICE rather than the printing.
          --
          -- Filtered, not trusted, and never empty: an answer naming a zone
          -- the card did not, or naming none at all, takes every named zone.
          -- Prompt.ChooseSearchZones says why the empty answer is not the
          -- searcher's to give. Raised only where the card prints "and/or"
          -- (Search.andOr) over two or more places: Ancient Vendetta's "and"
          -- looks through every one.
          --
          -- Offered over the card's own zones rather than over the
          -- prohibition-filtered set just below, since CR 101.2 stops the
          -- looking and not the card's other instructions -- the shuffle among
          -- them. Read LIVE rather than off gs0: CR 601.3's cast happens
          -- during an earlier searcher's pass, so a later pass asks over a
          -- board this resolution has already moved.
          --
          -- Outside the game is one of the places on offer where the card
          -- names it (CR 701.23j), though CR 400.11 makes it no zone: Invasion
          -- of Arcavios's searcher may take it alone, and then shuffles
          -- nothing and is forced to find nothing.
          chosenPlaces <-
            if Set.size places < 2 || not andOr
              then pure places
              else do
                gsZones <- State.get
                answer <- Game.choose (Prompt.ChooseSearchZones (Decide.deciderFor searcher gsZones) searcher places)
                let kept = Set.intersection answer places
                pure (if Set.null kept then places else kept)
          let chosenZones =
                Set.fromList
                  ( do
                      SearchPlace.InZone zone <- Set.toList chosenPlaces
                      pure zone
                  )
              searchedZones = if prohibited then Set.delete Zone.Library chosenZones else chosenZones
              -- CR 701.23h: a card the search already found answers for no later
              -- instruction of it, though it stays where it was
              -- (SearchDestination.Stay). The scenario
              -- doubling-chant-finds-a-same-named-creature-card-for-each-creature
              -- proves it.
              unfound oid = maybe True (Set.notMember oid . OpenSearch.found) continuing
              -- CR 701.23j: "a card THEY own", so the pool is the searcher's,
              -- whoever `owner` names. Read LIVE, the zones' reason above.
              lookOutside = Set.member SearchPlace.OutsideTheGame chosenPlaces
              -- "While they're searching their library" (Opposition Agent):
              -- a searcher looking through their OWN library, which CR
              -- 101.2's prohibition above can take away.
              ownLibrary = searcher == owner && Set.member Zone.Library searchedZones
          -- CR 724.2: for this searcher's look and their decision, the player whose
          -- row says so makes their decisions (CR 724.5) -- the find, and CR
          -- 601.3's offer. A control row rather than a local decider, so every
          -- prompt raised inside either, the offered cast's included, reads
          -- it through Decide.deciderFor. Derived as the look begins: nothing
          -- inside one search instruction can end it, since state-based
          -- actions wait for priority (CR 704.3) and the controlled player
          -- pays only with their own resources (CR 724.5a).
          searchController <-
            if ownLibrary
              then State.gets (PlayerEffect.searchingController searcher)
              else pure Nothing
          let searchControl (you, stamp) = PlayerControl.MkPlayerControl {PlayerControl.decider = Decider.MkDecider you, PlayerControl.duration = ControlDuration.WhileSearching, PlayerControl.manaFromLandsOnly = False, PlayerControl.timestamp = stamp}
          Foldable.for_ searchController (State.modify' . Common.pushControl searcher . searchControl)
          -- CR 616.1: which Opposition Agent's exile replaces where the finds
          -- go, chosen by the searcher -- under the control row just pushed,
          -- whoever decides for them -- and elided at one.
          exiler <-
            if ownLibrary
              then State.gets (PlayerEffect.exilersWhileSearching searcher) >>= Game.chooseAmong (\decider who pool -> Prompt.ChoosePermanent decider who source pool Seq.empty Nothing) searcher
              else pure Nothing
          -- CR 601.3 (Panglacial Wurm): the chance to cast is offered AT THE
          -- SEARCH, not when the resolution began, so earlier effects of the
          -- resolution have already happened. Both spells and abilities reach
          -- here. The Wurm's "while you're searching your library" makes the
          -- offer the SEARCHER's, only where the library being searched is
          -- their own, and only where a LIBRARY is among the zones being looked
          -- through.
          --
          -- That last conjunct is a REGRESSION FENCE rather than a proven
          -- behaviour. It is now REACHABLE -- a searcher may take the graveyard
          -- half of an "and/or" alone -- but observing it needs a castable
          -- library card on the board at the same time, which no case builds;
          -- removing it reddens nothing.
          --
          -- CR 701.23a: the searcher looks at ALL cards in each zone searched,
          -- not only the matches (Event.look). The scenario
          -- visibility/cr-701-23a-private-look-rampant-growth-shows-the-whole-library-to-its-searcher-alone
          -- is the proof.
          --
          -- Both come AHEAD of the zero-cap shortcut below: a search for zero
          -- cards is still a search, which looks and may cast, though it finds
          -- nothing. The scenario
          -- visibility/cr-701-23a-private-look-oreskos-explorer-s-search-for-none-still-looks
          -- is the proof.
          Monad.unless (Set.null searchedZones) $ do
            -- CR 701.23a: "whenever [a player] searches their library" (Ob
            -- Nixilis, Unshackled), recorded before the find, so a search that
            -- finds nothing is still one. Not for an instruction continuing a
            -- search (CR 701.23h):
            -- clarion-ultimatum-is-one-search-to-archivist-of-oghma and
            -- tithe-s-two-searches-are-one-to-archivist-of-oghma prove it.
            Monad.when (ownLibrary && Maybe.isNothing continuing) (State.modify' (Event.recordAct PlayerAction.SearchLibrary searcher))
            Monad.when (searcher == owner && Set.member Zone.Library searchedZones) (Cast.castWhileSearching portion (performManaAbility runSubgame) searcher)
            looking <- State.get
            Foldable.for_ (Set.toAscList searchedZones) $ \zone -> Foldable.traverse_ (Event.look searcher) (filter (inPortion zone) (Game.cardsIn zone owner looking))
          Foldable.for_ searchController (State.modify' . Common.popControl searcher . searchControl)
          pure $ do
            Foldable.for_ searchController (State.modify' . Common.pushControl searcher . searchControl)
            outsideAvailable <-
              if lookOutside
                then State.gets (Event.outsideOffer admits source searcher)
                else pure Map.empty
            -- A cap of zero asks nothing and finds nothing: one legal answer is
            -- no choice to put to a player. An unbounded search has no such
            -- shortcut -- its cap is not known until the zones are read.
            (found, foundOutside) <-
              if (Set.null searchedZones && Map.null outsideAvailable) || cap == Just 0
                then pure ([], [])
                else do
                  gs <- State.get
                  -- ONE prompt over the union, not one per zone: the card prints
                  -- one instruction with one count, and asking per zone would cap
                  -- per zone. The zone is kept alongside its candidates because
                  -- CR 701.23b's permission is a property of the ZONE.
                  --
                  -- A card the total refuses even alone is no match: no find
                  -- can hold it (Search.total).
                  let byZone = fmap (\zone -> (zone, filter (\oid -> inPortion zone oid && unfound oid && matches1 searcher gs oid && withinTotal gs [] oid) (Game.cardsIn zone owner gs))) (Set.toAscList searchedZones)
                      matches = Foldable.concatMap snd byZone
                      outsideCopies = Foldable.sum (Map.elems outsideAvailable)
                      -- CR 701.23a bounds an unbounded search by the places: every
                      -- card the filter admits is findable, and no more.
                      capHere = Maybe.fromMaybe (List.genericLength matches + outsideCopies) cap
                      decider = Decide.deciderFor searcher gs
                      -- CR 701.23j: the found group is one group over both
                      -- halves, so a card out there is held to Search.differentIn
                      -- and Search.descriptions beside the zones' finds (Left),
                      -- one candidate per copy (Right). Turtles Forever's
                      -- cases in Parun.OutsideTheGameSpec are the proof.
                      outsideCandidates = fmap Right (Foldable.concatMap (\(card, n) -> List.genericReplicate n card) (Map.toAscList outsideAvailable))
                      valuesOf = either (Target.objectDiffering differentIn gs) (\card -> Event.outsideDiffering differentIn card gs)
                      fitsEither = either (fits searcher gs) (\card d -> Map.member card (Event.outsideOffer d source searcher gs))
                      keptTogether = Common.matchDescriptions fitsEither descriptions . Event.differingKept valuesOf
                      -- Search.exactly: the answer must be a group of as many
                      -- cards as the places can give, up to the count (CR 101.1,
                      -- 609.3). Validated, not filled: which cards make up the
                      -- group is the searcher's choice. Search.descriptions'
                      -- half bounds the count by each constraint alone, not by
                      -- both together; a REGRESSION FENCE, no card printing
                      -- "exactly" beside several descriptions.
                      candidates = fmap Left matches <> outsideCandidates
                      required = min (Event.mostDifferingOf capHere (fmap valuesOf candidates)) (List.genericLength (Common.matchDescriptions fitsEither descriptions candidates))
                      -- How many cards out there could still join a zone answer
                      -- under Search.differentIn, toward `required`.
                      outsideJoining given =
                        let taken = foldMap (Foldable.fold . valuesOf . Left) given
                            joins card = maybe False (Set.disjoint taken) (valuesOf card)
                         in Event.mostDifferingOf required (fmap valuesOf (filter joins outsideCandidates))
                      -- CR 701.23a: a find is cards matching the description, so
                      -- an answer the filters below would cut down -- more than
                      -- the count, two sharing a Search.differentIn value, two
                      -- sharing no Search.sharing value, one no description
                      -- admits -- is asked again, not trimmed.
                      -- Under Search.exactly a zone answer the cards out there
                      -- can complete is whole.
                      admissible given =
                        keptTogether (fmap Left given) == fmap Left given
                          && Common.sharingKept sharing gs given == given
                          && ( if exactly
                                 then List.genericLength given <= required && List.genericLength given + outsideJoining given >= required
                                 else List.genericLength given <= capHere
                             )
                      -- RE-ASKED when illegal, Parun.Engine.Engine's CR 603.3d
                      -- shape: a repeat of an answer already refused is taken
                      -- as it stands, since a pure decider repeats itself and
                      -- answering on its behalf is the one thing this may not
                      -- do. Keyed on the answer narrowed to the offer, so the
                      -- recursion terminates.
                      ask rejected = do
                        given <- ListUtils.nubOrd . filter (\x -> Foldable.elem x matches) <$> Game.choose (Prompt.Search decider searcher matches capHere)
                        if admissible given || Set.member given rejected then pure given else ask (Set.insert given rejected)
                  -- Search.selection: at random, the searcher says HOW MANY
                  -- of the matches to find and chance says which, as
                  -- Common.randomCards does: CR 701.23b's permission to find
                  -- fewer is "that player's", and the card hands only the pick
                  -- to chance. Asked only where some match lies in a zone
                  -- mayDecline allows; elsewhere the count is the cap. The
                  -- scenario enigma-sphinx-avatar-s-searcher-may-decline-the-
                  -- random-find is the proof. Over the matches the look above
                  -- already narrowed, so a replaced search draws from its
                  -- portion: enigma-sphinx-avatar-s-random-find-stays-in-aven-
                  -- mindcensor-s-top-four is the proof. Drawing up to the cap
                  -- leaves the completion below nothing.
                  let mayDecline zone = exactly || upTo || (isHidden zone && Filter.statesAQuality admits)
                      randomCount
                        | Foldable.any (\(zone, inZone) -> not (Foldable.null inZone) && mayDecline zone) byZone =
                            min capHere <$> Game.choose (Prompt.ChooseNumber decider searcher resolving 0 NumberFloor.Least (Just capHere) Set.empty)
                        | otherwise = pure capHere
                  answer <-
                    if Set.null searchedZones
                      then pure []
                      else case selection of
                        CardSelection.AtRandom -> randomCount >>= \count -> Game.drawDistinct Prompt.RandomObject count matches
                        CardSelection.ByChoice
                          -- Search.total: one card at a time, each ask over the
                          -- matches the total still admits beside the cards
                          -- already found, and each declinable (Search.upTo), so
                          -- no answer breaks the total and the engine never
                          -- picks the find. Game.pickCounted's posture. The
                          -- scenarios protean-hulk-* are the proof.
                          | Maybe.isJust total -> Game.pickWithin (\room_ -> Game.chooseUpTo (flip Foldable.elem) (Just 1) room_ (Prompt.Search decider searcher room_ 1)) (withinTotal gs) (Just capHere) matches
                          | otherwise -> ask Set.empty
                  -- CR 701.23a: every card found is one the filter admits.
                  -- Filtered, not trusted, deduplicated, and truncated to the cap:
                  -- an inadmissible answer is still taken when repeated.
                  -- What a SHORT answer leaves is the difference between CR
                  -- 701.23b and CR 701.23d, and it is settled PER ZONE: CR
                  -- 701.23b, CR 701.23c and CR 701.23d each speak of a HIDDEN
                  -- zone, and CR 400.2 makes the graveyard public, so a search of
                  -- a graveyard must find what it can even where the same search
                  -- of a library need not. CR 701.23b's own Splinter example says
                  -- exactly that. So a short answer is COMPLETED from the matches
                  -- the searcher passed over in the zones that may NOT be
                  -- declined.
                  --
                  -- Only the FIRST of the two ways to decline is the rule's
                  -- and so scoped to a hidden zone: CR 701.23b's "isn't required
                  -- to find" for a filter stating a quality. Search.upTo -- a
                  -- card's own "up to" or "any number of" -- is the CARD's own
                  -- permission, printed over the whole instruction, so it holds
                  -- in a public zone too. A search stating no count without it is
                  -- "all cards", which leaves a public zone's matches nothing to
                  -- decline: the scenarios extirpate-must-find-every-graveyard-
                  -- match-but-may-leave-the-hand-and-library-ones and its
                  -- Counterbore twin are the proof.
                  --
                  -- Search.upTo is proven over a PUBLIC zone, where the first
                  -- disjunct cannot answer for it: Bruna, Light of Alabaster's
                  -- scenario
                  -- (cr-701-3a-whole-card-bruna-light-of-alabaster-gathers-auras-
                  -- as-she-attacks.json) leaves a Pacifism in her graveyard
                  -- unchosen, and Ancient Vendetta's (cr-701-23a-whole-card-
                  -- ancient-vendetta-s-up-to-lets-alice-leave-the-named-cards-in-
                  -- bob-s-graveyard.json) two named cards in bob's.
                  --
                  -- Search.exactly validated its answer above, which is then the
                  -- whole find: nothing completes it.
                  let -- Search.differentIn: "with different names" (CR
                      -- 201.2b), "with different powers", "don't share a mana
                      -- value". Filtered, not trusted: a card sharing a value
                      -- with one kept ahead of it is dropped, as is one sharing no
                      -- Search.sharing value with them. The completion
                      -- below is not held to it, which no card reaches: every
                      -- card in data/cards/ printing one says "up to" or
                      -- "exactly". Nor to Search.total or Search.sharing, which
                      -- Parun.Codec.Search refuses without Search.upTo.
                      picked = List.genericTake capHere . described searcher gs . Common.sharingKept sharing gs . Common.differing differentIn gs . ListUtils.nubOrd $ filter (\oid -> Foldable.elem oid matches) answer
                      forced = Foldable.concatMap snd (filter (not . mayDecline . fst) byZone)
                      filler = filter (\oid -> Foldable.notElem oid picked) forced
                      -- CR 701.23j: the searcher "MAY choose" a card out there,
                      -- so nothing forces a find outside the game, and what the
                      -- zones' find left of the one count is its ceiling. Asked
                      -- AFTER that find and BEFORE the completion below, so a
                      -- card taken from outside is what spares a public zone's
                      -- match -- Invasion of Arcavios's searcher who wants her
                      -- sideboard's sorcery over her graveyard's.
                      --
                      -- Held to the group the zones' find began, and under
                      -- Search.exactly owing what it left of `required`.
                      outsideRoom = min (capHere - min capHere (List.genericLength picked)) outsideCopies
                      outsideLeast = if exactly then min outsideRoom (required - min required (List.genericLength picked)) else 0
                      keepOutside outs = Either.rights (keptTogether (fmap Left picked <> fmap Right outs))
                  outsidePicked <- case NonEmpty.nonEmpty (Map.toList outsideAvailable) of
                    Just offered
                      | outsideRoom > 0 -> do
                          outsideAnswer <- Game.choose (Prompt.ChooseFromOutsideTheGame decider searcher offered outsideLeast outsideRoom)
                          pure (Event.settleOutside keepOutside outsideAvailable outsideLeast outsideRoom outsideAnswer)
                    _ -> pure []
                  let room = capHere - min capHere (List.genericLength picked + List.genericLength outsidePicked)
                  -- The completion keeps every description to one card: picked
                  -- already answers for its own, so what described adds after
                  -- them is filler that still leaves a matching. A REGRESSION
                  -- FENCE: every printed description states a quality and every
                  -- such card searches a library, so nothing is completed.
                  pure (picked <> List.genericTake room (drop (Foldable.length picked) (described searcher gs (picked <> filler))), outsidePicked)
            Foldable.for_ searchController (State.modify' . Common.popControl searcher . searchControl)
            -- CR 701.23h: the search stays open until its library is shuffled
            -- (Event.shuffleLibraryExcept).
            let others = Seq.filter (\x -> OpenSearch.searcher x /= searcher || OpenSearch.owner x /= owner)
                continued = OpenSearch.MkOpenSearch searcher owner narrowed (foldMap OpenSearch.found continuing <> Set.fromList found)
            Monad.when (Set.member Zone.Library searchedZones) $
              State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.openSearches = others (Scratch.openSearches (GameState.scratch gs)) Seq.|> continued}})
            pure (searcher, owner, chosenZones, searchedZones, found, foundOutside, exiler)
        decisions <- Traversable.sequenceA looks
        -- Where the cards go is the CARD's instruction, not rule 701.23's;
        -- CR 701.23e says the same of the reveal. The searcher is the
        -- revealer (CR 701.20a), and the cards go in the order the searcher
        -- named them.
        --
        -- A card an earlier find has already moved is no longer in the zones
        -- this searcher looked through, and is skipped: two searchers of one
        -- library may find the same card (CR 701.23i), and it moves once, as
        -- the first of them in APNAP order sends it. Parun.ResolveSpec's
        -- Synthetic Shared Excavation case proves the card moves once; the
        -- skip itself is a REGRESSION FENCE, since that card exiles and the
        -- move of a ceased object (CR 400.7) already does nothing, so
        -- removing it reddens nothing.
        --
        -- Every card found moves as ONE event (CR 608.2f) on ONE board, the
        -- one the event began on, so the cards entering together see each
        -- other (CR 603.6a), take CR 613.7m's order as one batch
        -- (Event.together), and each CR 616.1 loop collects its candidates
        -- off `before`. The bracket and the board are a REGRESSION FENCE: no
        -- board in the suite finds two cards that could observe each other,
        -- so removing them reddens nothing.
        --
        -- CR 614.12: what an earlier find put onto the battlefield is a
        -- sibling of every later find's entry (`sofar`), held off the board
        -- that entry is judged on. The scenario
        -- cr-614-12-explosive-vegetation-s-second-basic-does-not-count-the-first
        -- proves it.
        before <- State.get
        (arrivals, fromHand) <- Event.simultaneously . Event.together . fmap (Foldable.fold . reverse . snd) . (\step -> Foldable.foldlM step (Set.empty, []) decisions) $ \(sofar0, acc) (searcher, owner, chosenZones, _, found, foundOutside, exiler) -> do
          -- Read HERE rather than when the arm was entered, the reason the
          -- context above is a function of the board: CR 608.2c carries the
          -- clauses out in order, so the slot an earlier clause bound is read
          -- as it stands now.
          host <- State.gets subjectOf
          let stillThere gs oid = Foldable.any (\zone -> Foldable.elem oid (Game.zoneMembers zone owner gs)) (Set.toList chosenZones)
          (sofar, (fromZones, handArrivals)) <- fmap (fmap (Foldable.fold . reverse)) . (\step -> Foldable.foldlM step (sofar0, []) found) $ \(siblings, done) oid -> do
            present <- State.gets (\x -> stillThere x oid)
            moved <- case (present, exiler) of
              (False, _) -> pure []
              (True, Nothing) -> Common.putFound settle resolving before siblings searcher (underFor searcher owner) host destination entering oid
              (True, Just agent) -> [] <$ (Common.exileFoundFor agent =<< Event.changeZoneInBatchReturning settle before oid Zone.Exile)
            pure (Foldable.foldr Set.insert siblings moved, (moved, if Foldable.elem oid (Game.zoneMembers Zone.Hand owner before) then moved else []) : done)
          -- CR 400.11b: a card found outside the game is brought in rather
          -- than moved, the reveal riding along as it arrives (#2450). Where
          -- the search leaves its finds for a later clause, the card stays out
          -- there (CR 400.11), an object standing for it is what the slot binds
          -- (Event.holdFound), and the reveal is of that object and lasts the
          -- resolution, as putFound's Reveal arm keeps an in-zone find's (CR
          -- 701.20a). The window is a REGRESSION FENCE: no case reads it while
          -- the resolution runs, so removing it reddens nothing.
          fromOutside <- case (Common.outsideArrival destination, exiler) of
            (Nothing, _) -> pure []
            (Just (Just arrival, revealIt), Nothing) -> Event.bringChosen (Event.arrivalOf arrival) revealIt searcher foundOutside
            (Just (Nothing, revealIt), Nothing) -> do
              held <- Maybe.catMaybes <$> traverse (Event.holdFound Game.freshObjectId searcher) foundOutside
              Monad.when revealIt (Foldable.traverse_ (Event.revealResolving resolving searcher) held)
              pure held
            (Just _, Just agent) -> [] <$ (Common.exileFoundFor agent . Seq.fromList =<< Event.bringChosen (Event.arrivalOf OutsideDestination.Exile) False searcher foundOutside)
          pure (sofar, (fromZones <> fromOutside, handArrivals) : acc)
        -- The shuffle is the CARD's instruction too (CR 701.23h, CR 701.24b).
        -- The library shuffled is the one that was READ, so the seat is the
        -- owner -- and only where a LIBRARY is among the zones a searcher
        -- CHOSE. Delivery Moogle's "if you search your library this way,
        -- shuffle" is that condition printed: a searcher who took the
        -- graveyard half alone shuffles nothing.
        --
        -- An unconditional "then shuffle" reads chosenZones rather than
        -- searchedZones, since CR 101.2's prohibition stops the looking and not
        -- the card's other instructions
        -- (cr-101-2-a-prohibited-player-does-not-search-but-still-shuffles).
        -- Every search of an "and/or" that shuffles prints the condition instead
        -- (Parun.EffectLintSpec), which a prohibited search does not meet (CR
        -- 101.3): cr-101-2-whole-card-leonin-arbiter-stops-delivery-moogle-s-library-half-not-its-
        -- proves it.
        --
        -- ONCE per library, however many searchers read it: the card prints
        -- one "then shuffle" of that library, not one per searcher.
        --
        -- NOT where the destination is Reveal, which leaves the found cards
        -- in the library for a later clause to read or move: there the card
        -- prints its shuffle after those clauses (CR 608.2c), as its own
        -- Effect.Shuffle, so a found card is never shuffled while a later
        -- clause still names it -- CR 701.24b's exclusion, and CR 701.20d's
        -- new object for a card Grim Reminder leaves behind. Nor where it is
        -- Stay: Doomsday prints no shuffle at all, and a later clause of its
        -- own puts the finds on top. The scenario
        -- cr-701-23d-whole-card-doomsday-stacks-the-five-it-found-and-exiles-the-rest
        -- is the proof.
        --
        -- RevealThenTop's and Top's found cards are still in the library at
        -- its shuffle, and CR 701.24b leaves them out of it: not reordered,
        -- they stay the objects the search found until they are put on top,
        -- which reorders them (CR 701.20d). Several go on top in the order
        -- their owner states (CR 401.4, arrangeInLibrary). The scenarios
        -- cr-701-24b-mystical-tutor-s-find-is-left-out-of-the-shuffle-and-put-on-top,
        -- unrevealed and one library per searcher
        -- cr-701-24b-scheming-symmetry-puts-each-searcher-s-find-on-top-of-their-own-library,
        -- and, several finds in one library,
        -- cr-107-3a-whole-card-insidious-dreams-discards-two-finds-two-and-stacks-them-in-order
        -- are the proof.
        let librariesIn zonesOf = ListUtils.nubOrd (fmap (\(_, owner, _, _, _, _, _) -> owner) (filter (Set.member Zone.Library . zonesOf) decisions))
            searchedLibraries = librariesIn (\(_, _, _, searchedZones, _, _, _) -> searchedZones)
            shuffled
              | not (Common.shufflesAfter destination) = []
              | andOr = searchedLibraries
              | otherwise = librariesIn (\(_, _, chosenZones, _, _, _, _) -> chosenZones)
            leftOut
              | Maybe.isJust (Common.putsOnTop destination) = Set.fromList arrivals
              | otherwise = Set.empty
        -- CR 614.6 / 608.2c: what a replacement made follow an entry (Land
        -- Equilibrium's sacrifice) is part of the put, so it runs before the
        -- shuffle, the card's next instruction. The scenario
        -- cr-614-6-rampant-growth-shuffles-in-the-land-wheel-of-sun-and-moon-put-on-the-bottom
        -- proves it. Inside a ForEach pass it waits for the pass to end
        -- (Resolve.Effect.runEntryEffects), and so does the shuffle
        -- (Common.runPendingShuffles). A search putting its finds on top
        -- shuffles at once, its put being after the shuffle: no ForEach in
        -- data/cards/ (2026-12-20) searches to the top.
        Settle.entryEffects settle (const True)
        open <- State.gets Event.eventOpen
        if open && Maybe.isNothing (Common.putsOnTop destination)
          then State.modify' (\gs -> gs {GameState.scratch = (GameState.scratch gs) {Scratch.pendingShuffles = Scratch.pendingShuffles (GameState.scratch gs) <> Seq.fromList (fmap ((,) (Scratch.causing (GameState.scratch gs))) shuffled)}})
          else Foldable.for_ shuffled (Event.shuffleLibraryExcept leftOut)
        placed <- case Common.putsOnTop destination of
          Just beneath -> do
            onTop <- Foldable.concat <$> traverse (\oid -> Foldable.toList <$> Event.changeZoneAttaching settle Nothing Set.empty oid Zone.Library LibraryPosition.Top Nothing TapState.Untapped Map.empty Nothing Nothing Facing.FaceUp False False CarryOver.NotCarried False Seq.empty) (reverse arrivals)
            owners <- State.gets (\gs -> ListUtils.nubOrd (Maybe.mapMaybe (\oid -> fmap Object.owner (Game.lookupObject oid gs)) onTop))
            Foldable.for_ owners (\owner -> Common.arrangeInLibrary (Just owner) onTop Nothing (Nothing, owner))
            -- CR 401.7: Long-Term Plans' "third from the top", sunk from the
            -- top as Arms.Zones' moveOne sinks LibraryPlacement.Beneath's
            -- arrival; Game.sinkInLibrary's clamp is the rule's "fewer than N
            -- cards". One card only: Parun.Codec.Search refuses a depth
            -- beside any other quantity. The scenarios named for CR 401.7 and
            -- Long-Term Plans are the proof.
            let sink oid = do
                  landed <- State.gets (Game.lookupObject oid)
                  Foldable.for_ landed $ \obj -> State.modify' (Game.sinkInLibrary (Natural.toIntSaturating beneath) (Object.owner obj) oid)
            Monad.when (beneath > 0) (Foldable.for_ onTop sink)
            pure onTop
          Nothing -> pure arrivals
        -- CR 608.2c: "that card" in a later clause, or in a delayed ability
        -- this resolution arms (CR 603.7c), is what arrived.
        Common.bindObjects resolving foundSlot placed
        Common.bindObjects resolving handSlot fromHand
        -- Search.librarySlot: the owners whose library a searcher really looked
        -- through, for a later clause's "if you search your library this way" (CR
        -- 608.2c). The scenarios
        -- aether-searcher-shuffles-after-casting-a-card-found-in-the-library,
        -- aether-searcher-does-not-shuffle-after-searching-only-the-hand and
        -- prishes-wanderings-under-ashiok-shuffles-but-counters-nothing are the
        -- proof.
        Foldable.for_ librarySlot $ \slot ->
          Monad.unless (Foldable.null searchedLibraries) (State.modify' (Common.bindPlayerSlot resolving slot (Set.fromList searchedLibraries)))

-- Exile every card in every graveyard as ONE event (CR 608.2f), so "one or
-- more cards leave your graveyard" fires once (CR 603.2c). "Every graveyard"
-- is CR 102.1's players still in the game, not the keys of
-- GameState.players, which keep a departed seat's row -- and CR 801.10's
-- within the controller's range, which CR 801.18 lifts for a planar source
-- (Plane.rangePerspective).
exileAllGraveyards :: Settle.Settle -> ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
exileAllGraveyards settle source controller = do
  gs <- State.get
  let gyCards = Foldable.concatMap (\pid -> Game.cardsIn Zone.Graveyard pid gs) (Players.table (Plane.rangePerspective source controller gs) gs)
  Monad.void (Event.changeZonesTogether settle (fmap (\c -> (c, Zone.Exile)) gyCards))

-- CR 103.5b (Serum Powder): the count is the hand size BEFORE the exile, which
-- is why this is one opcode rather than an exile followed by a Draw. Both
-- halves go through the usual funnels, so a short deck still loses at the first
-- upkeep exactly as the mulligan redraw already does.
--
-- `settle` lands what a replacement queued in one draw's place before the next
-- (CR 614.11a), the Draw arm's.
exileHandThenDraw :: Settle.Settle -> PlayerId.PlayerId -> Game.Type.Game ()
exileHandThenDraw settle controller = do
  gs <- State.get
  let handIds = Game.zoneMembers Zone.Hand controller gs
  Monad.void (Event.changeZonesTogether settle (fmap (\oid -> (oid, Zone.Exile)) handIds))
  got <- Event.drawSeries DrawKind.Other settle Set.empty controller (Natural.length handIds)
  -- CR 603.12: the Draw arm's shortfall. A REGRESSION FENCE: nothing arms a
  -- reflexive after it.
  Monad.when (Foldable.length got < Foldable.length handIds) Common.fallShort

-- CR 607.2e: a note filed against the SOURCE, under the acquisition the noting
-- ability came with (CR 607.5), whose linked ability reads it back.
-- ManaSpent's is the ACTIVATION's CR 602.2b payment, recorded on the
-- ability object as Object.manaSpent (ManaProduction.Noted); Ice Cauldron's
-- ruling counts the mana spent and not X, so a cost reduction changes nothing.
-- Number's is its quantity evaluated now (Quantity.NotedNumber): Sigarda's
-- Splendor's live life total (CR 119.3), replacing the earlier note. With a
-- player it is no note but CR 607.1's linked action, ADDED to each named
-- player's running total, so a repeated resolution (Panharmonicon) counts too
-- (CR 607.3's sum): Soulgorger Orgg's LoseLife tally, read per recipient. An
-- undetermined number notes nothing, leaving the earlier note.
noteFor :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> NoteKind.NoteKind -> Game.Type.Game ()
noteFor resolving source controller legal kind = do
  acquisition <- State.gets (\gs -> Game.readingAcquisition resolving source gs source)
  let viewOf = Slots.effectViewOf resolving source legal
      contextOf gs = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
  noted <- case kind of
    NoteKind.ManaSpent -> do
      spent <- State.gets (foldMap (Mana.Type.unwrap . Object.manaSpent) . Game.lookupObject resolving)
      pure (Just (Noted.NotedMana (Seq.fromList (fmap ManaUnit.manaType spent))))
    NoteKind.Number quantity Nothing -> do
      gs <- State.get
      pure (Noted.NotedNumber <$> Quantity.evaluateFor (viewOf gs) (contextOf gs) gs resolving source quantity)
    NoteKind.Number quantity (Just ref) -> do
      gs <- State.get
      let earlier = case Game.noteUnder acquisition source gs of
            Just (Noted.NotedTally tally) -> tally
            _ -> Map.empty
          numberFor pid = (,) pid <$> Common.evaluateForRecipient (viewOf gs) (contextOf gs) gs resolving source pid quantity
          numbers = Map.fromList (Maybe.mapMaybe numberFor (Slots.playerRefPlayers legal resolving source controller gs ref))
      pure (if Map.null numbers then Nothing else Just (Noted.NotedTally (Map.unionWith (+) earlier numbers)))
  Foldable.for_ noted $ \value -> State.modify' (\gs -> gs {GameState.notes = Map.insertWith Map.union source (Map.singleton acquisition value) (GameState.notes gs)})

-- CR 728.1/728.1a: restart the game, with this ability's controller as the new
-- starting player; the rebuild lives in Setup, reached through a generic opcode
-- rather than Karn's identity. CR 728.4: this resolves several frames deep, and
-- the rebuild replaces the game those frames are running, so
-- GameState.restartSignal is how they unwind. CR 728.5: the exempted cards are
-- swept BEFORE the rebuild, the only state in which the exemption can be read;
-- putting them back is a separate effect of the same ability.
--
-- CR 728.6 needs no code of its own: a subgame runs in its own frame
-- (Parun.Engine.Engine.playSubgame), which a restart inside it cannot reach
-- out of, and the game loop exits the instant GameState.result is Just, so a
-- main-game effect can only ever read the restarted subgame's winner.
restartGame :: (Game.Type.Game Result.Result -> HandActionPerformer.HandActionPerformer) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Maybe ObjectRef.ObjectRef -> Game.Type.Game ()
restartGame performHandAction runSubgame resolving source controller legal exempt = do
  gs <- State.get
  let exempted = case exempt of
        Nothing -> Set.empty
        Just ref -> Set.fromList (Slots.objectRefObjects legal resolving controller source gs ref)
  Setup.restartGame (performHandAction runSubgame) exempted controller

-- CR 730.1/730.5: run the nested game to completion, then bind its outcome.
--
-- CR 730.1b: what the main game may read is the subgame's WINNER, so the slot
-- holds the winners (a player, or CR 104.2c's whole team) and a Drawn
-- subgame binds nothing -- Shahrazad's "each player who doesn't win" is
-- PlayerRef.EachPlayerExcept over that slot, and gets the drawn case for
-- free. The roster the complement is taken against is Game.stillPlaying's,
-- the set Setup.subgameStateFrom seated.
--
-- The winner is bound onto `resolving` -- the object ON THE STACK -- and not
-- onto `source`, because that is what the next effect's re-read looks at: both
-- resolveSpellWith and resolveModesWith re-read the stack object's bindings
-- before each effect. The two coincide for a spell, which resolveSpellWith
-- passes as both, and differ for an ability, whose source is the permanent it
-- came from (CR 113.7) -- so binding onto `source` left an ability's follow-on
-- reading an unbound slot; see #137.
--
-- That object may not survive the subgame it started: CR 730.4 offers the main
-- game's stack to a wish cast inside, so the subgame can take this very spell's
-- card. bindPlayerSlot files the winner off-object when that has happened and
-- liveBindings reads it back, which is CR 730.5's "finishes resolving, even if
-- it was created by a spell card that's no longer on the stack".
playSubgame :: Game.Type.Game Result.Result -> ObjectId.ObjectId -> SlotName.SlotName -> Game.Type.Game ()
playSubgame runSubgame resolving slot = do
  result <- runSubgame
  case result of
    Result.Won winner -> State.modify' (Common.bindPlayerSlot resolving slot (Set.singleton winner))
    -- CR 104.2c: each player on the winning team wins.
    Result.TeamWon team -> do
      gs <- State.get
      State.modify' (Common.bindPlayerSlot resolving slot (Map.keysSet (Map.filter (== team) (Teams.unwrap (Game.teams gs)))))
    Result.Drawn -> pure ()

-- CR 608.2d: "choose an opponent" (Skullwinder) or "choose a player" (Stadium
-- Vendors), announced as this effect is applied and bound so the sentence
-- after it can say "that player". NOT A TARGET (CR 115.10a), so nothing was
-- announced at CR 601.2c and the pick is made here, against the board as this
-- effect runs.
--
-- WHICH players are offered is the payload's PlayerScope, read through
-- PlayerEffect.playersInScope against CR 109.5's "you" -- the resolving
-- controller -- so this arm classifies the choice and never names a card: the
-- players still in the game within the controller's range (CR 102.1, 801.5a).
-- CR 102.2 leaves "an opponent" nothing to decide at two seats, where "a
-- player" there has two candidates and must be asked. The ask is
-- Players.chooseOne. Nobody in scope binds nothing, so the following sentence
-- names no player and does nothing (CR 101.3).
--
-- The players the payload's `excluding` slot names are not offered: in a CR
-- 608.2f loop, Binding.chosenForOthers, so "choose a different opponent" for
-- each member never repeats one. Proved by the scenario
-- dack-fayden-helping-hand-gives-each-creature-to-a-different-opponent.
--
-- An `attaching` choice offers only players the objects that slot names could
-- become attached to (CR 701.3a, 608.2d), so Curse of Leeches is never put onto
-- a player it cannot enchant, nor is an Aura The Unluckiest Planeswalker moves.
-- Proved by the scenarios
-- curse-of-leeches-is-not-offered-a-player-with-protection-from-its-controller
-- and the-unluckiest-planeswalker-offers-each-aura-only-opponents-it-can-enchant.
--
-- A `linked` choice is also written to the source as "the chosen player"
-- (CR 607.2d), under the acquisition its abilities read, replacing an earlier
-- one; choosing nobody leaves it as it was. Proved by the scenario
-- imprison-this-insolent-wretch-keeps-the-chosen-opponent-s-permanents-tapped.
--
-- A `secret` one is shown to its chooser alone, who may reveal it later
-- (Event.recordSecretChoice). Proved by the scenario
-- stalking-leonin-reveals-the-chosen-opponent-and-exiles-their-attacker.
--
-- The `chooser` picks (CR 608.2d); the offer is still read against "you", the
-- controller. Proved by the scenario
-- choose-your-champion-lets-only-you-and-the-chosen-player-cast-and-attack.
--
-- Unless `perspective` names another seat: Shared Fate's "one of their
-- opponents'" offers the drawing player's opponents. Proved by the scenario
-- shared-fate-offers-the-drawing-player-s-opponents-and-plays-only-what-they-exiled.
--
-- A player whose library is empty is still offered
-- (docs/decisions/whether-shared-fate-offers-an-opponent-whose-library-is-empty.md).
choosePlayer :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ChoosePlayer.ChoosePlayer -> Game.Type.Game ()
choosePlayer resolving source controller legal choice = do
  -- CR 608.2d: the seat the chooser names picks; one naming nobody picks nothing (CR 101.3).
  seat <- Common.askedChooser resolving source controller legal (ChoosePlayer.chooser choice)
  gs <- State.get
  let slot = ChoosePlayer.slot choice
      excluded = foldMap (\name -> Map.findWithDefault Set.empty name (Binding.slotPlayers (Slots.slotBindings resolving gs))) (ChoosePlayer.excluding choice)
      attached = foldMap (Slots.objectRefObjects legal resolving controller source gs . ObjectRef.InSlot) (ChoosePlayer.attaching choice)
      hosts pid = Foldable.all (\mover -> Attach.canHostPlayer mover pid gs) attached
      -- CR 109.5: the scope's "you", one seat; naming nobody or several offers nobody (CR 101.3).
      perspective = case ChoosePlayer.perspective choice of
        PlayerRef.Relative PlayerRelation.You -> Just controller
        ref -> case Common.decidersOf legal resolving source controller gs ref of
          [named] -> Just named
          _ -> Nothing
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      offered = Common.playersWho (Slots.effectViewOf resolving source legal gs) context gs (ChoosePlayer.who choice) . filter (\pid -> Set.notMember pid excluded && hosts pid) $ Maybe.fromMaybe [] (perspective >>= (\you -> PlayerEffect.playersInScope (Just source) (Plane.rangePerspective source controller gs) (Just you) gs (ChoosePlayer.scope choice)))
  chosenPlayer <- maybe (pure Nothing) (\who -> Players.chooseOne who source Nothing offered) seat
  Foldable.for_ chosenPlayer $ \pid -> do
    State.modify' (Common.bindPlayerSlot resolving slot (Set.singleton pid))
    acquisition <- State.gets (\g -> Game.readingAcquisition resolving source g source)
    Monad.when (ChoosePlayer.linked choice) $
      State.modify' (Game.recordChoice Chosen.Players acquisition (Just . Map.insert (PlayerChoice.ChosenPlayer ChoiceOrdinal.First) pid . Maybe.fromMaybe Map.empty) source)
    -- CR 608.2d: announced, unless secret.
    Foldable.for_ seat $ \who ->
      if ChoosePlayer.secret choice
        then Event.recordSecretChoice acquisition (SecretChoice.MkSecretChoice who source (AnnouncedChoice.MkPlayer pid))
        else Event.announce who source [AnnouncedChoice.MkPlayer pid]

-- ChoosePlayer's twin with the decision replaced by randomness (Ruhan of the
-- Fomori's "choose an opponent at random", Strax, Sontaran Nurse's "choose a
-- player at random"): the same fold, the same bind, and the same CR 608.2d
-- moment -- only the question changes. CR 701.9b's distinction between "at
-- random" and "the player chooses" is why it is a separate opcode and a
-- separate prompt.
--
-- WHICH players are offered is the payload's PlayerScope, read through the
-- same PlayerEffect.playersInScope the deciding twin above reads, against CR
-- 109.5's "you" -- so the offer can hold
-- the resolving controller (PlayerScope.Related AnyPlayer) and this arm still
-- classifies rather than naming a card. Nobody in scope binds nothing (CR 101.3); CR 102.2 leaves
-- PlayerScope.Related Opponent nothing to pick at two seats.
--
-- The players `excluding` names are left out, read as the pick is made and
-- without CR 801.10's cut. Proved by the territorial-hellkite scenarios.
--
-- ONE prompt where the deciding twin picks between two: Prompt.RandomPlayer
-- carries no Decider, so there is no promise about the chooser for a second
-- constructor to make.
--
-- Through Game.drawAmong: the question goes to the INTERPRETER, and the engine
-- does not roll and no player picks.
choosePlayerAtRandom :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ChoosePlayerAtRandom.ChoosePlayerAtRandom -> Game.Type.Game ()
choosePlayerAtRandom resolving source controller legal choice = do
  gs <- State.get
  let slot = ChoosePlayerAtRandom.slot choice
      excluded = foldMap (Common.decidersOf legal resolving source controller gs) (ChoosePlayerAtRandom.excluding choice)
      candidates = filter (\pid -> Foldable.notElem pid excluded) (Maybe.fromMaybe [] (PlayerEffect.playersInScope (Just source) (Plane.rangePerspective source controller gs) (Just controller) gs (ChoosePlayerAtRandom.scope choice)))
  chosenPlayer <- Game.drawAmong Prompt.RandomPlayer candidates
  Foldable.for_ chosenPlayer $ \pid -> State.modify' (Common.bindPlayerSlot resolving slot (Set.singleton pid))

-- CR 609.7a: the resolving controller chooses a source among the rule's
-- candidates the payload's Filter admits, through the shields' own ask
-- (Common.chooseDamageSource), and the pick is bound for a later instruction
-- to name. An empty pool binds nothing, so that instruction names nothing (CR
-- 101.3). Proved by the desperate-gambit scenarios.
chooseDamageSource :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ChooseDamageSource.ChooseDamageSource -> Game.Type.Game ()
chooseDamageSource resolving source controller legal (ChooseDamageSource.MkChooseDamageSource filter_ slot) = do
  gs <- State.get
  let context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
  picked <- Common.chooseDamageSource controller resolving context gs (Just filter_)
  Foldable.for_ picked $ \(_, oid) -> State.modify' (Common.bindObjectsSlot resolving slot (Seq.singleton oid))

-- CR 608.2d / 608.2i: the resolving controller chooses a player who cast a
-- spell this turn the payload's Filter admits as it became cast (Filter.castViews,
-- in range per CR 801.11) and is still in the game (CR 102.1, 800.4a), then
-- one of that player's such spells, each elided at one candidate. The spell is
-- bound as the object it was on the stack, the id the damage log names as the
-- source, so Quantity.DamageDealtThisTurn aimed at it reads what that spell
-- dealt (Backdraft). Nobody to choose binds nothing,
-- so the instruction after it names nobody (CR 101.3). Proved by the backdraft
-- scenarios.
chooseCastSpell :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ChooseCastSpell.ChooseCastSpell -> Game.Type.Game ()
chooseCastSpell resolving source controller legal (ChooseCastSpell.MkChooseCastSpell filter_ playerSlot spellSlot) = do
  gs <- State.get
  let context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      cast = Maybe.mapMaybe (\view -> (,) <$> Filter.controller view <*> Filter.identity view) (filter (\view -> Filter.matches context view filter_) (Foldable.toList (Filter.castViews context)))
      casters = filter (\pid -> Foldable.elem pid (Game.stillPlaying gs)) (ListUtils.nubOrd (fmap fst cast))
  chosenPlayer <- Players.chooseOne controller source Nothing casters
  Foldable.for_ chosenPlayer $ \caster -> do
    State.modify' (Common.bindPlayerSlot resolving playerSlot (Set.singleton caster))
    chosenSpell <- Game.chooseAmong (\decider who -> Prompt.ChooseCardFromAmong decider who resolving) controller (fmap snd (filter ((== caster) . fst) cast))
    Foldable.for_ chosenSpell $ \oid -> do
      State.modify' (Common.bindObjectsSlot resolving spellSlot (Seq.singleton oid))
      Event.announce controller source [AnnouncedChoice.MkPlayer caster, AnnouncedChoice.MkCard oid]

-- CR 608.2d: the seat the payload names picks any number of the matching
-- permanents -- Archfiend of Depravity's "that player chooses up to two
-- creatures they control" -- and the pick is bound as a group for a later
-- instruction to act on, through Filter.IsBound ("the rest") or InSlot.
-- chosenPermanents is ObjectRef.ChosenPermanents' ask, CR 800.4g included; a
-- ref naming nobody asks nobody and binds nothing (CR 101.3). Proved by
-- Parun.BoardEffectSpec's "CR 608.2d that player chooses the two they keep and
-- sacrifices the rest".
--
-- CR 700.3 where a pile chooser is named: the pick is one pile and the rest of
-- the matching permanents the other, and the pile chooser's pile is what is
-- bound -- Stand or Fall, through Common.takePile. Proved by the combat-effect
-- scenarios "CR 700.3 / 509.1b Stand or Fall" and "CR 700.3 / 802.2 Stand or
-- Fall at three seats".
--
-- CR 700.3 where a rest slot is named: the pick is one pile, asked as a
-- division, and the rest of the matching permanents the other, each bound --
-- Raging River's "left" and "right". Proved by the raging-river scenarios.
--
-- CR 101.4b: inside a loop, the pick joins Scratch.loopPicks beside its
-- chooser -- the seat asked, or where nobody was, the one seat the chooser ref
-- names -- so a later pick's prompt carries it. Proved by
-- Parun.BoardEffectSpec's "CR 101.4b each player is told the earlier players'
-- picks" (Covetous Elegy) and "CR 101.4b the later opponent is told the earlier
-- one's pick, asked or not" (Summon: Valefor). A pick from a hand is
-- recorded unnamed (CR 101.4a), proved by the worldpurge scenario's View of
-- bob's prompt. A pile chooser's take is Common.takePile's to record.
--
-- A secret pick is shown to its chooser and whoever controls them (CR 724.4)
-- alone, until the loop ends (Zones.forEach). Proved by
-- data/scenarios/call-to-the-void-*.json.
--
-- Unprinted: a secret pile chooser, whose take is recorded in the open.
--
-- CR 607.2d: a linked choice is also assigned to the source's record for the
-- acquisition the resolving ability came with (CR 607.5), replacing an earlier
-- one and an empty pick clearing it:
-- docs/decisions/a-linked-choice-made-again-replaces-the-earlier-one.md. The
-- Zenos yae Galvus scenarios prove it.
choosePermanents :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ChoosePermanents.ChoosePermanents -> Game.Type.Game ()
choosePermanents resolving source controller legal (ChoosePermanents.MkChoosePermanents choice slot pileChooser rest linked act secret) = do
  let offered = Common.offeredFor act legal resolving source controller
  candidates <- State.gets (\gs -> Slots.chosenCandidates legal resolving controller source gs choice)
  picked <- case pileChooser of
    Nothing -> do
      let purpose = maybe AnyNumberOf.Permanents (const AnyNumberOf.IntoPile) rest
      (asked, picked) <- Common.chosenPermanents offered purpose legal resolving controller source choice
      gs <- State.get
      let named = case Common.decidersOf legal resolving source controller gs (ChosenPermanents.chooser choice) of
            [seat] -> Just seat
            _ -> Nothing
          public oid = maybe False (not . Game.isHiddenZone) (Game.zoneOf oid gs)
      Foldable.for_ (Foldable.asum [asked, named]) $ \seat ->
        Monad.unless (Foldable.null picked) $ do
          State.modify' (Common.recordLoopPick (LoopPick.MkLoopPick seat (Set.fromList (filter public picked)) secret))
          Monad.when secret . Foldable.for_ picked $ \oid ->
            State.modify' (Event.recordEvent (GameEvent.ChoseSecretly (ChoseSecretly.MkChoseSecretly (SecretChoice.MkSecretChoice seat source (AnnouncedChoice.MkCard oid)) (Decide.privyTo seat gs))))
      Monad.when (Maybe.isJust rest) $
        State.modify' (Common.recordPiles legal resolving source controller (ChosenPermanents.chooser choice) asked candidates)
      pure picked
    Just chooserRef -> do
      gs <- State.get
      let matching = Slots.chosenCandidates legal resolving controller source gs choice
      (asked, split) <- case matching of
        [_] -> pure (Nothing, matching)
        _ -> Common.chosenPermanents offered AnyNumberOf.IntoPile legal resolving controller source choice
      State.modify' (Common.recordPiles legal resolving source controller (ChosenPermanents.chooser choice) asked matching)
      Common.takePile resolving source controller legal chooserRef matching split
  Monad.unless (Foldable.null picked) (State.modify' (Common.bindObjectsSlot resolving slot (Seq.fromList picked)))
  let note g = Game.recordChoice Chosen.Objects (Game.readingAcquisition resolving source g source) (const (if Foldable.null picked then Nothing else Just (Set.fromList picked))) source g
  Monad.when linked (State.modify' note)
  Foldable.for_ rest $ \restSlot -> do
    let others = filter (\x -> Foldable.notElem x picked) candidates
    Monad.unless (Foldable.null others) (State.modify' (Common.bindObjectsSlot resolving restSlot (Seq.fromList others)))

-- CR 702.158d: "choose one of the three sector designations, then perform
-- that action on each creature with that designation". The resolving
-- controller is asked -- three candidates, so never elided -- and the
-- permanents in the chosen sector are bound as a group, ChoosePermanents'
-- posture, for the following instruction's Filter.IsBound. An empty sector
-- binds nothing, so that instruction acts on nothing (CR 101.3).
--
-- CR 700.3: Raging River's "choose "left" or "right"" over the piles an
-- earlier instruction bound, asked as Prompt.ChoosePile. Piles alike are one
-- candidate, which is not asked: the label is read only through its pile.
-- The prompt names the object the choice is for, where the payload says.
-- Proved by the raging-river scenarios; an opponent chooser by the
-- cr-700-3-hostile-negotiations scenario.
--
-- At random nobody chooses: Prompt.RandomNumber draws a pile's position, so
-- piles alike are each as likely as any other (Whims of the Fates' ruling,
-- 2014-02-01), and the pile drawn is bound; not asked where every pile is
-- alike. Proved by the whims-of-the-fates scenario and Parun.BoardEffectSpec's
-- "CR 700.3 every player separates before any pile is drawn".
--
-- Unprinted: a random sector, which binds nothing here; Parun.Types.ChooseGroup's
-- selection names the lint keeping it out.
chooseGroup :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ChooseGroup.ChooseGroup -> Game.Type.Game ()
chooseGroup resolving source controller legal (ChooseGroup.MkChooseGroup among slot about chooser selection) = do
  subject <- State.gets (\gs -> Maybe.fromMaybe source (Maybe.listToMaybe . Slots.objectRefObjects legal resolving controller source gs =<< about))
  -- CR 608.2d: the seat the chooser names picks; one naming nobody picks nothing (CR 101.3).
  seat <- case selection of
    CardSelection.AtRandom -> pure Nothing
    CardSelection.ByChoice -> Common.askedChooser resolving source controller legal chooser
  members <- case (selection, seat, among) of
    (CardSelection.AtRandom, _, Grouping.Piles slots) -> do
      gs <- State.get
      let piles = fmap (Slots.objectRefObjects legal resolving controller source gs . ObjectRef.InSlot) (NonEmpty.toList slots)
          most = Natural.length piles
      drawn <- case ListUtils.nubOrd piles of
        _ : _ : _ -> max 1 . min most <$> Game.ask (Prompt.RandomNumber 1 most)
        _ -> pure 1
      pure (Maybe.fromMaybe [] (lookup drawn (zip [1 ..] piles)))
    (CardSelection.AtRandom, _, Grouping.Sectors) -> pure []
    (_, Nothing, _) -> pure []
    (_, Just who, Grouping.Sectors) -> do
      picked <- Game.chooseAmong (\decider asked -> Prompt.ChooseDesignation decider asked subject) who (NonEmpty.toList Sector.sectors)
      gs <- State.get
      let inSector sector oid = maybe False (Set.member sector . Object.designations) (Game.lookupObject oid gs)
      pure (foldMap (\sector -> filter (inSector sector) (Set.toList (GameState.battlefield gs))) picked)
    (_, Just who, Grouping.Piles slots) -> do
      gs <- State.get
      let piles = ListUtils.nubOrd (fmap (Set.fromList . Slots.objectRefObjects legal resolving controller source gs . ObjectRef.InSlot) (NonEmpty.toList slots))
      foldMap Set.toList <$> Game.chooseAmong (\decider asked offered -> Prompt.ChoosePile decider asked subject offered (Common.earlierPicks who gs)) who piles
  Monad.unless (Foldable.null members) (State.modify' (Common.bindObjectsSlot resolving slot (Seq.fromList members)))

-- CR 706.1: roll a die of the stated kind, and bind CR 706.4's result at the
-- slot for a later effect of this same resolution to read (Ancient Copper
-- Dragon's "roll a d20. You create a number of Treasure tokens equal to the
-- result").
--
-- Game.ask and not Game.choose, since a die result is not CR 104.4b's optional
-- action: nobody is deciding, so there is nothing to usurp. The question goes
-- to the INTERPRETER -- the engine never rolls. Filtered rather than trusted,
-- against CR 706.1a's outcomes "numbered from 1 to N", BOTH ends included, so
-- an answer outside the range leaves the floor standing rather than a value no
-- die could show; the instruction is mandatory, so there is no third option.
--
-- CR 706.2: the natural result is the face, and the instruction's own modifier
-- is added to it to give the RESULT, which is what this binds (Diviner's
-- Portent). ORDER IS LOAD-BEARING: CR 706.1a bounds the face at 1..N and no
-- rule bounds the sum, so the filter runs on the face and the modifier is added
-- after -- a d20 answered 20 with a modifier of 5 is a result of 25, past the
-- die's own top face. CR 107.1b for a sum a negative modifier drove below zero.
--
-- CR 706.2b's two steps are taken in the rule's order: throwSettled's
-- `offeringAll`, the rerolls over each die and over several at once in one
-- pick, and then `adjusting`, once every die is up.
--
-- CR 706.1's roll is also the PlayerAction.RollDice TriggerCondition.PlayerActs watches
-- (Feywild Trickster). Recorded under each ROLLER, not `source`: rule 706.1's
-- instruction is aimed at a PLAYER, RollDie's `roller`, read against CR
-- 109.5's "you" -- the resolving controller. Several rollers throw in APNAP
-- order (CR 101.4), all at once (CR 608.2f), each through proposeDice as the
-- player CR 706.2b's pick and CR 706.2a's modifiers belong to, and each chooses
-- their own CR 706.4 result.
--
-- One writer per road: Prompt.RollDie is asked from throwSettled alone, and
-- this arm records the roll it throws -- a reroll records its own, see
-- throwSettled's `recordRerolls`.
--
-- Recorded as each roller's number is fixed, so CR 603.10 checks it against the
-- board it left, not one a later roller's, or a tie reroll's, payment left:
-- the scenario
-- cr-603-10-ricochet-s-first-roll-triggers-a-brazen-dwarf-sacrificed-for-its-tie-reroll
-- proves it. Where several roll, `slot` binds the highest result any of them
-- used and `extreme` the players at one end of them (Chaos Dragon, Ricochet).
--
-- ONE ENTRY PER INSTRUCTION, however many dice CR 706.1's count named, where
-- FlipCoin below records one per coin: the condition reading this event is
-- Feywild Trickster's "whenever you roll one or more dice", which the printed
-- words scope to the instruction rather than to the die. An instruction that
-- rolls no dice at all records nothing, having rolled none; a reroll is a
-- roll of its own and records its own.
rollDieArm :: (Game.Type.Game Result.Result -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> Natural.Type.Natural -> Game.Type.Game Integer -> Game.Type.Game (Game.Type.Game (LandedThrow.LandedThrow ([Natural.Type.Natural], [(PlayerId.PlayerId, [(PlayerId.PlayerId, Natural.Type.Natural)])], [Natural.Type.Natural])))) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> RollDie.RollDie -> Game.Type.Game ()
rollDieArm proposeDice runSubgame resolving source controller legal rollDie = do
  before <- State.get
  let sides = RollDie.sides rollDie
      -- How many dice the instruction NAMES -- what a CR 614.1a row is then
      -- offered below, and not necessarily how many are thrown. Read ONCE
      -- before the first of them, FlipCoin's count below and for its reason:
      -- the number is part of the instruction, and re-reading it per die would
      -- let a count over the board throw a different number than the
      -- instruction named. CR 107.2's
      -- posture for a quantity that cannot be evaluated: no dice at all.
      named =
        Integer.toNaturalSaturating
          ( Maybe.fromMaybe
              0
              ( Quantity.evaluateFor
                  (Slots.effectViewOf resolving source legal before)
                  (Slots.effectContext before resolving controller source legal (Slots.slotBindings resolving before))
                  before
                  resolving
                  source
                  (RollDie.count rollDie)
              )
          )
      -- CR 706.6: the rolls past the ones the instruction keeps, read off the
      -- number NAMED, so a die a CR 614.1a row adds brings its own ignore.
      ignored = maybe 0 (Natural.minusSaturating named) (RollDie.keep rollDie)
  let perDie :: Game.Type.Game Integer
      perDie = do
        gs <- State.get
        let viewOf = Slots.effectViewOf resolving source legal gs
            context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
        -- CR 706.2, read AFTER the roll as the rule words it, and per die:
        -- the rule adds the modifier to the natural result of a roll, so a
        -- count above one adds it to each. CR 107.2's posture for a modifier
        -- that cannot be evaluated: no modifier at all.
        pure $ case RollDie.modifier rollDie of
          Nothing -> 0
          Just quantity -> Maybe.fromMaybe 0 (Quantity.evaluateFor viewOf context gs resolving source quantity)
      -- CR 801.10's table: a roller is one the instruction names, which
      -- playerRefPlayers cuts to the controller's range, in APNAP order (CR
      -- 101.4).
      rollers = Common.apnapPlayersOf (RollDie.roller rollDie) legal resolving source controller before
      -- CR 608.2f: these players' dice are thrown at once, each roll recorded as
      -- its number is fixed
      -- (docs/decisions/which-board-a-rolls-trigger-is-checked-against.md).
      rollAll throwing = do
        throws <- Traversable.for throwing $ \roller ->
          fmap
            ( LandedThrow.finishing
                ( \(results, throwers, thrown) -> do
                    Monad.unless (Foldable.null thrown) (Common.recordRoll roller sides throwers thrown)
                    pure (roller, results)
                )
            )
            <$> proposeDice runSubgame roller sides named ignored perDie
        Throwing.together throws >>= traverse (uncurry using)
      using roller results = do
        used <- case (RollDie.store rollDie, RollDie.reading rollDie) of
          -- CR 706.8a: a storing instruction keeps every result rather than
          -- using one, so CR 706.4's reading is never asked.
          (Just _, _) -> pure Nothing
          -- CR 706.4's total: every result read at once, so there is nothing to
          -- choose, and the total of no dice is zero rather than unbound.
          (Nothing, DiceReading.Total) -> pure (Just (Foldable.sum results))
          -- CR 706.4's text reading each of two results on its own: no choice
          -- (Celebr-8000 prints none), the first die rolled at `slot` and the
          -- second at `other`. The card's readers are symmetric in the two, so
          -- which die lands where is unobservable. Any other number of results
          -- leaves both unbound, `other`'s posture below.
          (Nothing, DiceReading.Both) -> case results of
            [first, second] -> do
              Foldable.for_ (RollDie.other rollDie) $ \other -> State.modify' (Common.bindAmountSlot resolving other second)
              pure (Just first)
            _ -> pure Nothing
          -- CR 706.4's text counting the results of a class, each read after
          -- its modifiers (CR 706.2). Of no dice, none, as the total above.
          (Nothing, DiceReading.Matching first second) -> do
            let counted kind = List.genericLength (filter (Condition.isNumber kind . toInteger) results)
            Foldable.for_ ((,) <$> RollDie.other rollDie <*> second) $ \(other, kind) ->
              State.modify' (Common.bindAmountSlot resolving other (counted kind))
            pure (Just (counted first))
          (Nothing, DiceReading.ChooseOne) -> Traversable.for (NonEmpty.nonEmpty results) $ \offered -> do
            gs <- State.get
            -- CR 706.4: WHICH result the instruction uses, where it threw more
            -- than one ("roll two d6 and choose one result"). A choice and not a
            -- roll, so it goes through Game.choose and CR 724.5's controller may
            -- make it. Elided where every result is the same number: both
            -- bindings below come out the same whichever die is named, so no
            -- board can tell the answers apart. FILTERED, NOT TRUSTED, the
            -- ChooseBolster posture: an index past the end takes the first die
            -- rolled.
            index <-
              if Foldable.all (== NonEmpty.head offered) (NonEmpty.tail offered)
                then pure 0
                else do
                  answer <- Game.choose (Prompt.ChooseDieResult (Decide.deciderFor roller gs) roller (Just resolving) False (fmap (\n -> (n, roller, [], [])) offered))
                  pure (if answer < List.genericLength results then answer else 0)
            -- CR 706.4's "the other result", off the same throw rather than
            -- re-derived from the count, FlipCoin's `misses` below and for its
            -- reason. Only a two-die instruction has an "other": at any other
            -- count what is left is not one number, and the slot stays unbound
            -- rather than guessing which of them the card meant. Parun.CardSpec's
            -- lint keeps data/cards/ to counts this can answer for, and to one
            -- roller.
            Foldable.for_ (RollDie.other rollDie) $ \other ->
              case fmap snd (filter (\(i, _) -> i /= index) (zip [0 ..] results)) of
                [rest] -> State.modify' (Common.bindAmountSlot resolving other rest)
                _ -> pure ()
            pure (Replacement.at results index (NonEmpty.head offered))
        pure (roller, used, results)
      usedBy current = do
        (roller, Just n, _) <- current
        pure (roller, n)
      -- Ricochet's "reroll to break ties, if necessary": the players tied for
      -- the lowest result reroll, each a fresh roll of the instruction's own
      -- (CR 706.1), in APNAP order, until one is lowest
      -- (docs/decisions/who-rerolls-ricochets-tie.md). Bounded by the tie
      -- alone: an answerer that ties forever never ends it, as a die that did
      -- would not. Each reroll is a roll a "whenever you roll" trigger sees.
      -- Each round is judged among the `contenders` alone, the players the last
      -- tie left: a standing result outside it neither wins nor ties, as the
      -- scenario
      -- cr-706-1-the-players-tied-for-the-lowest-roll-reroll-until-one-is-lowest--bystander
      -- proves. Returns the renewed table and the lowest contenders.
      breakTies contenders current =
        let standing = filter (\(roller, _) -> Foldable.elem roller contenders) (usedBy current)
            lowest = case fmap Foldable.minimum (NonEmpty.nonEmpty (fmap snd standing)) of
              Just low -> fmap fst (filter (\(_, n) -> n == low) standing)
              Nothing -> []
         in if Foldable.length lowest > 1
              then do
                again <- rollAll lowest
                let renewed row@(roller, _, _) = Maybe.fromMaybe row (Foldable.find (\(r, _, _) -> r == roller) again)
                breakTies lowest (fmap renewed current)
              else pure (current, lowest)
  opening <- rollAll rollers
  (rolled, lowest) <- case fmap RollExtreme.end (RollDie.extreme rollDie) of
    Just RollEnd.LowestBreakingTies -> breakTies rollers opening
    Just RollEnd.Highest -> pure (opening, [])
    Nothing -> pure (opening, [])
  let kept = usedBy rolled
  Foldable.for_ (NonEmpty.nonEmpty (fmap snd kept)) $ \results -> do
    State.modify' (Common.bindAmountSlot resolving (RollDie.slot rollDie) (Foldable.maximum results))
    Foldable.for_ (RollDie.extreme rollDie) $ \(RollExtreme.MkRollExtreme end slot) -> do
      let extremes = case end of
            RollEnd.Highest -> fmap fst (filter (\(_, m) -> m == Foldable.maximum results) kept)
            RollEnd.LowestBreakingTies -> lowest
      State.modify' (Common.bindPlayerSlot resolving slot (Set.fromList extremes))
  -- CR 706.1: each roller's total, filed against the rolling ability for
  -- Quantity.RollTotalsThisTurn. Only an ability's: a spell has no "this
  -- ability" to roll for.
  ability <- State.gets (fmap Object.source . Game.lookupObject resolving)
  let fileTotals rolling = Foldable.for_ rolled $ \(roller, _, results) ->
        Monad.unless (Foldable.null results) . State.modify' $ \g ->
          let past = PastRoll.MkPastRoll {PastRoll.ability = rolling, PastRoll.resolution = resolving, PastRoll.roller = roller, PastRoll.total = toInteger (Foldable.sum results)}
           in g {GameState.turn = (GameState.turn g) {TurnRegisters.rollsThisTurn = TurnRegisters.rollsThisTurn (GameState.turn g) |> past}}
  Foldable.for_ ability $ \rolling -> case rolling of
    Source.OfAbility _ -> fileTotals rolling
    Source.OfTrigger _ -> fileTotals rolling
    _ -> pure ()
  -- CR 706.8a: every kept result, noted with its kind of die, on the slot's
  -- permanent.
  Foldable.for_ (RollDie.store rollDie >>= \slot -> Slots.legalOne slot legal >>= Recipient.objectOf) $ \target -> do
    acquisition <- State.gets (\g -> Game.readingAcquisition resolving source g target)
    State.modify' (Common.storeOn acquisition target sides (foldMap (\(_, _, results) -> results) rolled))

-- CR 706.2b's reroll or a coin's reflip, asked for by the ability Goblin
-- Bookie activates inside throwDice's window or Parun.Engine.Resolve.Effect's
-- reflipWindow, through Scratch.rethrowRequested. The die is thrown again
-- once the ability is done, by throwSettled's `rethrowOne`, as the activating
-- player's CR 706.1 roll; the coin by Parun.Engine.Event.Flip.flipSettled.
--
-- A permanent that IS a die is "any die" too (Pippa, Duchess of Dice's
-- rulings: a Die creature "can be rerolled at any time"). The controller
-- chooses one (CR 608.2d, choose, not target) and `rerollShownDie` rerolls it
-- as theirs; inside a roll the die or coin under way is a further answer
-- (Prompt.ChooseRerolledDie), asked only where a Die creature stands. With no
-- roll under way and no die, nothing happens.
--
-- A Die creature whose own reroll is being thrown (Scratch.rerolling) is not
-- offered: rerolling it IS rethrowing that throw (CR 706.2b), the answer
-- Nothing gives when it is the throw in its window, and a further reroll of
-- it would be overwritten by the result its throw keeps. The scenario
-- cr-706-2b-goblin-bookie-inside-a-die-creature-s-reroll-rerolls-that-throw
-- proves it.
--
-- Not implemented: choosing a Die creature whose reroll is thrown further out
-- than the current throw, to reroll that throw once the inner one is done; it
-- is not offered (#8628).
rethrow :: (Game.Type.Game Result.Result -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> Natural.Type.Natural -> Game.Type.Game Integer -> Game.Type.Game ([Natural.Type.Natural], [(PlayerId.PlayerId, [(PlayerId.PlayerId, Natural.Type.Natural)])], [Natural.Type.Natural])) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> PlayerId.PlayerId -> Game.Type.Game ()
rethrow throwDice runSubgame resolving controller = do
  gs <- State.get
  let dice = filter (\x -> Set.notMember x (Scratch.rerolling (GameState.scratch gs))) (Game.diceOnBattlefield gs)
  if Maybe.isJust (Scratch.throwing (GameState.scratch gs))
    then do
      picked <- Game.mayChooseAmong (\decider who offered -> Prompt.ChooseRerolledDie decider who resolving offered) controller dice
      case picked of
        Nothing -> State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.rethrowRequested = True}})
        Just oid -> rerollShownDie throwDice runSubgame controller oid
    else do
      picked <- Game.chooseAmong (\decider who offered -> Prompt.ChoosePermanent decider who resolving offered Seq.empty Nothing) controller dice
      Foldable.for_ picked (rerollShownDie throwDice runSubgame controller)

-- | Reroll the die permanent `oid` is, as `roller`'s roll: one die of its kind
-- through throwDice -- so CR 706.2's modifiers and CR 614.1a's replacements
-- reach it, and the throw is `roller`'s CR 706.1 roll, Pippa, Duchess of
-- Dice's rulings having a reroll be one -- and the die shows the new result.
-- Nothing where `oid` is no die. The throw runs with `oid` in
-- Scratch.rerolling, restored on the way out.
--
-- Recorded with its final result, as an original roll: it modifies no roll
-- under way, so an adjustment after it (Night Shift of the Living Dead's)
-- modifies this one, where throwSettled's `recordRerolls` reads a reroll at
-- the face it came up.
rerollShownDie :: (Game.Type.Game Result.Result -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> Natural.Type.Natural -> Game.Type.Game Integer -> Game.Type.Game ([Natural.Type.Natural], [(PlayerId.PlayerId, [(PlayerId.PlayerId, Natural.Type.Natural)])], [Natural.Type.Natural])) -> Game.Type.Game Result.Result -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
rerollShownDie throwDice runSubgame roller oid = do
  gs <- State.get
  Foldable.for_ (Game.lookupObject oid gs >>= Object.die) $ \shown -> do
    let setRerolling held g = g {GameState.scratch = (GameState.scratch g) {Scratch.rerolling = held}}
        before = Scratch.rerolling (GameState.scratch gs)
    State.modify' (setRerolling (Set.insert oid before))
    (results, throwers, rolled) <- throwDice runSubgame roller (ShownDie.sides shown) 1 0 (pure 0)
    State.modify' (setRerolling before)
    Monad.unless (Foldable.null rolled) (Common.recordRoll roller (ShownDie.sides shown) throwers rolled)
    Foldable.for_ (Maybe.listToMaybe results) $ \result ->
      State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.die = fmap (\d -> d {ShownDie.result = result}) (Object.die o)}) oid (GameState.objects g)})

-- CR 706.8b: the controller chooses which of the slot's stored results to
-- reroll, rolls one die of each noted kind per result through throwDice --
-- so CR 706.2's modifiers and CR 614.1a's replacements reach it, and each
-- kind's throw records CR 706.1's event -- and the new results replace the
-- old.
--
-- CR 607.5 / 706.8c: only the results the resolving ability's own pair
-- stored, so a copy's reroll finds none its printed pair stored.
rerollStoredResults :: (Game.Type.Game Result.Result -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> Natural.Type.Natural -> Game.Type.Game Integer -> Game.Type.Game ([Natural.Type.Natural], [(PlayerId.PlayerId, [(PlayerId.PlayerId, Natural.Type.Natural)])], [Natural.Type.Natural])) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game ()
rerollStoredResults throwDice runSubgame resolving source controller legal slot = Foldable.for_ (Slots.legalOne slot legal >>= Recipient.objectOf) $ \target -> do
  gs <- State.get
  let acquisition = Game.readingAcquisition resolving source gs target
      stored = foldMap (Game.storedResultsUnder acquisition) (Game.lookupObject target gs)
  Monad.unless (Map.null stored) $ do
    answer <- Game.choose (Prompt.ChooseStoredRerolls (Decide.deciderFor controller gs) controller target stored)
    -- FILTERED, NOT TRUSTED: each count clamped to what the object holds.
    let rerolled = Map.filter (> 0) (Map.intersectionWith min answer stored)
        kinds = Map.fromListWith (+) (fmap (Bifunctor.first StoredResult.sides) (Map.toList rerolled))
    thrown <- Traversable.for (Map.toList kinds) $ \(dieSides, n) -> do
      (results, throwers, rolled) <- throwDice runSubgame controller dieSides n 0 (pure 0)
      Monad.unless (Foldable.null rolled) (Common.recordRoll controller dieSides throwers rolled)
      pure (dieSides, results)
    -- Swapped only once every die is up, in the rule's order.
    let unstore o = o {Object.storedResults = Map.filter (not . Map.null) (Map.adjust (\held -> Map.differenceWith (\have gone -> if have > gone then Just (have - gone) else Nothing) held rerolled) acquisition (Object.storedResults o))}
    State.modify' (\g -> g {GameState.objects = Map.adjust unstore target (GameState.objects g)})
    Foldable.for_ thrown $ \(dieSides, results) -> State.modify' (Common.storeOn acquisition target dieSides results)

-- CR 705.1's flip, its tally bound as RollDie's result is.
--
-- ONE INSTRUCTION, however many coins: CR 705.1 and CR 705.2 speak only of one
-- coin's flip, and Flock of Rabid Sheep's "flip X coins" is one
-- instruction. The slot binds a TALLY over them -- how many flips the flipper
-- won, or how many coins came up heads, per Parun.Types.CoinReading -- which on
-- the one-coin instruction Winter Sky prints is the 1 or 0 it always was. Mirror
-- March's "flip a coin until you lose a flip" is one instruction too, its slot
-- the flips won before the loss.
--
-- No filtering back, unlike RollDie: CR 705.1's coin has exactly two sides and
-- Parun.Types.CoinFace has exactly two constructors, so every answer is in
-- range.
--
-- The flippers are the seats `flipper` names in APNAP order (CR 101.4) --
-- `controller`, CR 109.5's "you", for most printings, Mana Clash's two players
-- and Goblin Assassin's every player flipping at once -- and CR 705.2's last
-- sentence keeps everyone else out of each flip, so each flipper calls their own
-- coin. The tallies sum over them.
--
-- CR 705.1's flip is also the event TriggerCondition.FlipsCoin watches (Tavern
-- Scoundrel, Karplusan Minotaur), recorded
-- under the flipper: the instruction is aimed at that player, and CR 705.2's
-- last sentence keeps every other seat out of it. EVERY coin is recorded, won or lost -- Parun.Types.CoinFlipped
-- says why the outcome is a field rather than the presence of an entry -- and
-- one entry per coin, since the event is the log of flips rather than of
-- instructions.
--
-- THREE WRITERS, three roads. Parun.Engine.Event's ChoiceByCoinFlip arm is the
-- flip made as a permanent enters (Molten Sentry) and Parun.Engine.Cost's
-- CostComponent.FlipCoin arm is the flip a COST names (Karplusan Minotaur),
-- each recording its own CoinFlipped. Every road that flips records, which is
-- what keeps this event the log of CR 705.1 flips rather than of one opcode.
--
-- Recorded per coin and so BEFORE the binding, where the roll above records
-- after it: the tally is not settled until the last coin, and nothing observes
-- the order -- a trigger CR 603.3 places goes on the stack only once this
-- resolution finishes.
--
-- CR 705.3's second clause is the `stated` half: an effect may state that this
-- player WINS the flip, and then the call and the face are both ignored
-- ("ignore the actual results of that flip and use the indicated results
-- instead"). Its first clause -- the stated FACE -- is applied inside
-- Parun.Engine.Event.Flip.flipSettled, before the comparison here sees the face at
-- all, which is why a statement of heads alone still loses this flip against a
-- call of tails.
flipCoinArm :: (Game.Type.Game Result.Result -> Settle.Settle) -> Game.Type.Game Result.Result -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> FlipCoin.FlipCoin -> Game.Type.Game ()
flipCoinArm settleWith runSubgame resolving source controller legal chosen flipCoin = do
  gs <- State.get
  let viewOf = Slots.effectViewOf resolving source legal gs
      context = Slots.effectContext gs resolving controller source legal (Slots.slotBindings resolving gs)
      flippers = Common.apnapPlayersOf (FlipCoin.flipper flipCoin) legal resolving source controller gs
      -- `each` naming the flipper, whose own coin is theirs.
      flippersOwn = FlipCoin.each flipCoin == Just FlipCoin.eachFlipper
  -- The objects and players the coins belong to, swept ONCE before the first
  -- coin (CR 608.2h), so a coin's owner is fixed before any coin is flipped.
  owners <-
    if flippersOwn
      then pure (Just [])
      else traverse (Common.loopMembers resolving source controller legal chosen) (FlipCoin.each flipCoin)
  -- How many coins the instruction flips, read ONCE before the first of
  -- them: the number is part of the instruction, and re-reading it per coin
  -- would let a count over the board flip a different number than the
  -- instruction named. CR 107.2's posture for a quantity that cannot be
  -- evaluated: no coins at all. One per owner where the coins belong to
  -- something. Nothing for a flip repeated until it is lost, which fixes no
  -- number.
  let fixed = case owners of
        Just members -> Just (\flipper -> fmap Just (if flippersOwn then [Recipient.ToPlayer flipper] else members))
        Nothing -> case FlipCoin.count flipCoin of
          FlipCount.Coins quantity -> Just (const (List.genericReplicate (Integer.toNaturalSaturating (Maybe.fromMaybe 0 (Quantity.evaluateFor viewOf context gs resolving source quantity))) Nothing))
          FlipCount.UntilLoss {} -> Nothing
      -- The most flips an until-loss flip makes, read ONCE before the first
      -- coin as `fixed` is (CR 608.2h): Squee's Revenge's "that many times or
      -- until you lose a flip". Nothing where only a loss or a choice stops it.
      most = case FlipCoin.count flipCoin of
        FlipCount.UntilLoss (FlipStop.AtLossOrCount quantity) -> Just (Integer.toNaturalSaturating (Maybe.fromMaybe 0 (Quantity.evaluateFor viewOf context gs resolving source quantity)))
        FlipCount.UntilLoss {} -> Nothing
        FlipCount.Coins {} -> Nothing
      -- CR 705.2's flips, whole, belong to Event.flipTogether, which is also
      -- the road a COST'S flip takes: every flipper's calls, then every coin,
      -- then the reflips and Krark's Thumb's ignores (CR 608.2f), the statements
      -- of CR 705.3 read once per flipper. That function's comment argues the
      -- order, and data/scenarios/coin/cr-705-2-only-the-flipping-player-calls-*.json
      -- proves the call's by what the engine ASKED rather than by anything the
      -- board shows.
      flipAll = Event.flipTogether (settleWith runSubgame) (FlipCoin.reading flipCoin)
      -- Until a loss, each flip waits on the one before it, so none is flipped "at
      -- once" with another and the statements are read afresh per flip: Edgar wins
      -- only the first
      -- (docs/decisions/which-of-mirror-marchs-flips-edgars-statement-reaches.md).
      --
      -- Unprinted: a statement that the flipper wins every flip makes an
      -- until-loss flip CR 104.4b's loop, which is not detected; Parun.CardSpec's
      -- "a stated coin flip is the turn's first" keeps it out of card data.
      --
      -- Unprinted: an until-loss flip by anyone but its controller (every printing
      -- says "you"). Parun.CardSpec's "an until-loss coin flip is a win/lose flip
      -- by its controller" keeps it out of card data.
      --
      -- CR 608.2d: Fiery Gambit's "or choose to stop flipping" is asked after
      -- each WON flip, before the next coin; a lost flip ends the flipping
      -- with nothing to ask. Parun.Types.FlipStop's AtLoss asks nothing, and
      -- its AtLossOrCount stops once `most` flips are won, flipping none when
      -- that number is zero.
      untilLost flipper wins
        | maybe False (wins >=) most = pure []
        | otherwise = do
            won <- fmap (== [[True]]) (flipAll [(flipper, [Nothing])])
            if won
              then do
                again <- case FlipCoin.count flipCoin of
                  FlipCount.UntilLoss FlipStop.AtLossOrChoice -> do
                    gs' <- State.get
                    fmap (== OptionalDecision.Exercises) (Game.choose (Prompt.ChooseRepeat (Decide.deciderFor flipper gs') flipper resolving (wins + 1)))
                  FlipCount.UntilLoss FlipStop.AtLoss -> pure True
                  FlipCount.UntilLoss FlipStop.AtLossOrCount {} -> pure True
                  FlipCount.Coins {} -> pure True
                if again then (won :) <$> untilLost flipper (wins + 1) else pure [won]
              else pure [won]
  -- Bound AFTER every coin, since the slots read all of one instruction's flips.
  outcomes <- case fixed of
    Just coins -> flipAll (fmap (\flipper -> (flipper, coins flipper)) flippers)
    Nothing -> traverse (\flipper -> untilLost flipper (0 :: Natural.Type.Natural)) flippers
  case owners of
    Nothing -> do
      let tally = List.genericLength (Foldable.concatMap (filter id) outcomes) :: Natural.Type.Natural
      State.modify' (Common.bindAmountSlot resolving (FlipCoin.slot flipCoin) tally)
      -- The flips that did NOT match, off the same coins. WHICH sentence of CR
      -- 705.2 that is depends on the reading: for a win/lose flip it is
      -- "otherwise, the player loses the flip", and for one that cares only about
      -- the face it is the first sentence's tails, where no player wins or loses
      -- at all. Either way it is the complement of the tally above, so the two are
      -- bound from one set of flips rather than one being re-derived from the
      -- count. The scenario
      -- yusri-fortunes-flame-draws-per-win-and-burns-you-per-loss proves both.
      Foldable.for_ (FlipCoin.misses flipCoin) $ \misses ->
        State.modify' (Common.bindAmountSlot resolving misses (List.genericLength (Foldable.concatMap (filter not) outcomes)))
    -- The owners whose coin hit and missed, the same two readings of the same
    -- coins, as groups on `resolving`: Destroy's `permanents` shape, which
    -- slotGroup reads off live GameState. The scenario
    -- rakdos-the-showstopper-destroys-each-creature-whose-coin-comes-up-tails
    -- proves which creature each coin is. Nothing is bound for an empty side, so
    -- a later "destroy each creature whose coin comes up tails" finds an unbound
    -- slot and does nothing (CR 101.3).
    Just members -> do
      let sided want = ListUtils.nubOrd $ do
            (flipper, flips) <- zip flippers outcomes
            (owner, hit) <- zip (if flippersOwn then [Recipient.ToPlayer flipper] else members) flips
            Monad.guard (hit == want)
            pure owner
          bindSide slot side = do
            let objects = Maybe.mapMaybe Recipient.objectOf side
                players = do
                  Recipient.ToPlayer pid <- side
                  pure pid
            Monad.unless (Foldable.null objects) (State.modify' (Common.bindObjectsSlot resolving slot (Seq.fromList objects)))
            Monad.unless (Foldable.null players) (State.modify' (Common.bindPlayerSlot resolving slot (Set.fromList players)))
      bindSide (FlipCoin.slot flipCoin) (sided True)
      Foldable.for_ (FlipCoin.misses flipCoin) (\x -> bindSide x (sided False))

controlPlayerNext :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ControlPlayerNext.ControlPlayerNext -> Game.Type.Game ()
controlPlayerNext resolving source controller legal next =
  State.modify' $ \gs ->
    case (Slots.legalOne (ControlPlayerNext.slot next) legal, Slots.playerRefPlayers legal resolving source controller gs (ControlPlayerNext.decider next)) of
      (Just (Recipient.ToPlayer target), [decider]) ->
        -- CR 724.1: schedule control of `target` by the player the effect names
        -- (CR 724.5), stamped NOW, as the effect is created.
        let (stamp, stamped) = Game.freshTimestamp gs
            duration = case ControlPlayerNext.during next of
              ControlSpan.NextTurn -> ControlDuration.UntilTurnEnds
              ControlSpan.NextCombatPhase -> ControlDuration.UntilCombatEnds
            row =
              PlayerControl.MkPlayerControl
                { PlayerControl.decider = Decider.MkDecider decider,
                  PlayerControl.duration = duration,
                  -- CR 724.7: neither Mindslaver nor Secret of Bloodbending
                  -- prints a restriction.
                  PlayerControl.manaFromLandsOnly = False,
                  PlayerControl.timestamp = stamp
                }
            -- CR 724.1a: added after any row already pending, not in place of
            -- it, that rule's "overwrite" being the continuous-effect sense
            -- (Common.pushControl): an earlier effect works again once every
            -- later one is over or its controller has left
            -- (docs/decisions/whether-a-later-player-controlling-effect-ends-an-earlier-one.md).
            after new old = old <> new
            schedule g pid = g {GameState.pendingControl = Map.insertWith after pid (pure row) (GameState.pendingControl g)}
         in Foldable.foldl' schedule stamped (Common.controlledTeam decider target stamped)
      -- Not a player recipient, or either player an illegal target (CR 608.2b):
      -- no-op.
      _ -> gs

-- CR 724.2: control that takes hold NOW and lapses when this object finishes
-- resolving, which Parun.Engine.Stack.resolveTopWith is what performs -- the
-- one place that knows a resolution has ended.
--
-- Written into the live GameState.control rather than scheduled, which is the
-- whole difference from the arm above: rule 724.1b's control waits for a turn,
-- and this one is spent inside the resolution that installed it. CR 724.1a is
-- pushControl's, not Map.insert's -- a live control on the same player is
-- layered under rather than destroyed.
controlPlayerThisResolution :: PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ControlPlayer.ControlPlayer -> Game.Type.Game ()
controlPlayerThisResolution controller legal (ControlPlayer.MkControlPlayer slot landsOnly) =
  State.modify' $ \gs ->
    case Slots.legalOne slot legal of
      Just (Recipient.ToPlayer target) ->
        let (stamp, stamped) = Game.freshTimestamp gs
            row =
              PlayerControl.MkPlayerControl
                { PlayerControl.decider = Decider.MkDecider controller,
                  PlayerControl.duration = ControlDuration.UntilResolutionEnds,
                  PlayerControl.manaFromLandsOnly = landsOnly,
                  PlayerControl.timestamp = stamp
                }
         in Foldable.foldl' (\g pid -> Common.pushControl pid row g) stamped (Common.controlledTeam controller target stamped)
      -- Not a player recipient or an illegal slot (CR 608.2b): no-op.
      _ -> gs

destroy :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Destroy.Destroy -> Game.Type.Game ()
destroy settle resolving source controller legal chosen (Destroy.MkDestroy ref regenerability mSlot mBuried mPermanents) = do
  -- CR 701.8: destroy them through the single funnel -- indestructible (CR
  -- 702.12b) and regeneration (CR 701.19a) are Event.destroy's to decide, and
  -- the card's own CR 701.19c rider rides along. ONE batch, not one call per
  -- victim (CR 608.2f). An illegal slot (CR 608.2b), a non-object recipient, or
  -- a set that matched nothing all arrive here as the empty list. Through
  -- askingObjects, so Capricious Efreet's "one of them at random" is drawn, and
  -- from what can be destroyed (CR 608.2d, 702.12b).
  victims <- Common.askingObjects (Common.Possible State.get (Common.mayBeActedOn CausedAct.Destroy resolving source controller)) Nothing resolving source controller legal chosen ref
  destroyed <- Event.destroyReturning settle regenerability victims
  -- CR 701.8b: "destroyed this way" is what the funnel DESTROYED, never what
  -- the sweep named. Bound onto `resolving` so a later effect of the same
  -- resolution reads it as Quantity.InSlot, through live GameState rather
  -- than through `chosen`, which carries recipients rather than amounts. Bound
  -- even when nothing was destroyed: zero is an answer, where an unbound slot
  -- would make the rider's quantity unevaluable instead.
  Foldable.for_ mSlot $ \slot ->
    State.modify' (Common.bindAmountSlot resolving slot (Natural.length destroyed))
  -- The other reading of the same printed phrase: what was "put into a
  -- graveyard this way", for Come Back Wrong's "return it to the battlefield"
  -- to name.
  Foldable.for_ mBuried $ \slot -> Common.bindBuried resolving slot destroyed
  -- The THIRD reading, and the only one that keeps a controller: the PERMANENTS
  -- CR 701.8 destroyed, under the ids they held on the battlefield, for
  -- Effect.ForEach to walk one at a time -- Rampage of the Clans' "for each
  -- permanent destroyed this way, its controller creates a 3/3 green Centaur
  -- creature token". `fst`, not `snd`: the incarnation the graveyard move
  -- minted is a different object (CR 400.7), and a card in a graveyard has no
  -- controller (CR 108.4) so CR 108.4a would answer with its OWNER -- a
  -- different player for anything that was stolen. Only these ids answer "its
  -- controller", through CR 608.2h's last known information.
  --
  -- The funnel's own answer and not the sweep (CR 701.8b): an indestructible
  -- permanent (CR 702.12b) and a regenerated one (CR 701.8c) were not
  -- destroyed, so neither is walked. The Destroyed reading has no board filter
  -- of `buried`'s kind: what its rider asks about is the destruction, not where
  -- the remains landed, so a CR 614 replacement sending the card to exile
  -- changes nothing there.
  --
  -- The Died reading is the exception: "died this way" asks where the remains
  -- landed (CR 700.4), so it keeps a permanent only when at least one of its
  -- arrivals is in a graveyard, and once however many cards it was -- a melded
  -- permanent is one object that died (CR 713.8e), where `buried` holds both
  -- cards. Scenarios reign-of-terror-counts-a-destroyed-melded-creature-as-one-death
  -- and its exiled-instead pair prove it.
  --
  -- Bound onto `resolving` as a GROUP, `buried`'s shape and for its reason:
  -- slotGroup reads live GameState unconditionally. Nothing is bound when
  -- nothing qualifies, so the loop finds an unbound slot and runs no
  -- iterations (CR 101.3).
  Foldable.for_ mPermanents $ \permanents -> do
    after <- State.get
    let died (_, arrivals) = Foldable.any (\oid -> Common.isInAGraveyard oid after) arrivals
        (slot, kept) = case permanents of
          DestroyedPermanents.Destroyed named -> (named, destroyed)
          DestroyedPermanents.Died named -> (named, filter died destroyed)
    Monad.unless (Foldable.null kept) (State.modify' (Common.bindObjectsSlot resolving slot (Seq.fromList (fmap fst kept))))

sacrifice :: Settle.Settle -> ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SacrificeEffect.SacrificeEffect -> Game.Type.Game ()
sacrifice settle resolving source controller legal chosen (SacrificeEffect.MkSacrificeEffect ref sacrificer mSacrificed mPermanents) = do
  -- CR 701.21 through the single funnel, which is NOT Event.destroy (CR
  -- 701.21a): a sacrifice is not a destruction, so indestructible (CR 702.12b)
  -- and a regeneration shield leave it alone.
  --
  -- The victims come from askingObjects, objectRefObjects' sweep plus
  -- CR 608.2d's asked ref: Golgothian Sylex's EachMatching sweeps the
  -- battlefield, and God-Eternal Bontu's ChosenPermanents is asked here.
  -- Its InSlot arm keeps what a bare SlotName did: a slot a Create bound to a
  -- GROUP names every token at once, in mint order, ahead of the target read
  -- and owing CR 608.2b nothing; an illegal slot (CR 608.2b) and a player
  -- recipient both arrive here as the empty list. CR 603.7c's zone check
  -- applies per MEMBER rather than to the whole word: a member that is gone is
  -- simply not affected, and the rest still are.
  --
  -- ONE event over the whole sweep, not one call per victim: CR 608.2f makes
  -- an action an instruction takes on multiple objects simultaneous, so every
  -- member's CR 616.1 loop reads the board the batch began on -- All Is Dust
  -- sacrificing Rest in Peace beside another coloured permanent exiles both.
  -- Parun.EventSpec's All Is Dust case is the proof.
  -- CR 608.2d: a pick is offered only what this resolution can cause to be
  -- sacrificed, judged where the funnel judges it (Common.actionBoard).
  board <- Common.actionBoard resolving source
  victims <- Common.askingObjects (Common.Possible (pure board) (Common.sacrificeable sacrificer resolving source controller)) Nothing resolving source controller legal chosen ref
  gs <- State.get
  Event.sacrificeAll settle (Maybe.mapMaybe (Common.sacrificerFor sacrificer controller board) victims)
  -- "That many" is what the funnel SACRIFICED, never what the sweep named
  -- (Common.sacrificedBetween). Bound even at zero, the Destroy arm's `slot` and
  -- for its reason.
  Foldable.for_ mSacrificed $ \slot -> do
    after <- State.get
    State.modify' (Common.bindAmountSlot resolving slot (Natural.length (Common.sacrificedBetween gs after)))
  -- WHICH permanents the funnel sacrificed, under their battlefield ids so a
  -- later reader takes CR 608.2h's last known information. A group, and
  -- unbound when nothing was sacrificed, the Destroy arm's `permanents`.
  Foldable.for_ mPermanents $ \slot -> do
    after <- State.get
    let sacrificed = Common.sacrificedBetween gs after
    Monad.unless (Foldable.null sacrificed) (State.modify' (Common.bindObjectsSlot resolving slot (Seq.fromList sacrificed)))

turnFaceDown :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> TurnFaceDown.TurnFaceDown (GrantedAbility.GrantedAbility Card.Type.Card) -> Game.Type.Game ()
turnFaceDown resolving source controller legal (TurnFaceDown.MkTurnFaceDown ref listed) = do
  -- CR 708.2: ONE assignment to Object.facing per victim is the whole effect.
  -- What each permanent becomes is the list the effect carries (CR 708.2a's
  -- 2/2 when it lists nothing); the rule calls those copiable values, so this
  -- is CR 613.2b's layer 1b, a copiable swap performed by Game.faceOf.
  -- FaceDownReason.TurnedFaceDown is CR 708.6's other half: it closes CR
  -- 701.40b's turn-face-up procedure and leaves CR 702.37e's open. No CR 400.7
  -- incarnation is minted, so the object id, marked damage, counters,
  -- attachments and statuses all ride through -- the mirror of
  -- Event.performTurnFaceUp.
  --
  -- The TIMESTAMP does NOT ride through, and it is the one thing on that list
  -- that does not: CR 613.7f gives a permanent a new one each time it turns
  -- face down. Written by Game.turnFacing, the primitive the turn-face-up road
  -- shares, so one rule has one writer.
  --
  -- CR 708.2b is the guard below: an effect that LISTS its own values would
  -- otherwise overwrite the list already there, and a permanent it spares
  -- records no PermanentAction.TurnFaceDown either. Parun.FaceDownSpec's "CR 708.2b
  -- Synthetic Veiled Witness draws nothing off a permanent already face down"
  -- proves it.
  --
  -- The victims are enumerated ONCE (CR 608.2f), as RemoveFromCombat's fold
  -- below does; an illegal slot (CR 608.2b), a player recipient and an empty
  -- match all turn nothing over. CR 608.2f's own secondary sentence never
  -- engages -- turning A face down cannot change whether B may be, so the
  -- turnings are processed simultaneously -- and what IS asked below is a
  -- different question: which of the simultaneous CR 613.7f stamps is earlier.
  --
  -- A permanent already face down is turned no further, and neither is one
  -- CR 712.13 / 731.2j forbids (Game.isDoubleFacedPermanent), both read off
  -- the gather's board rather than the fold's; the two agree, turning one
  -- permanent face down leaving another's facing and cards alone.
  --
  -- LEFT fold, where RemoveFromCombat's is a right one, and the stamp above is
  -- why: the fold hands out timestamps, so it must run `ordered` forwards for
  -- the earlier stamp to go to the permanent CR 613.7m put first.
  gs0 <- State.get
  let alreadyDown target = maybe False (Facing.isFaceDown . Object.facing) (Map.lookup target (GameState.objects gs0))
      -- CR 708.2: only a permanent is turned face down, so a slot naming one that
      -- has left turns nothing and records nothing.
      turnable target = Set.member target (GameState.battlefield gs0) && not (alreadyDown target || Game.isDoubleFacedPermanent target gs0)
      faceUp = filter turnable (Slots.objectRefObjects legal resolving controller source gs0 ref)
  ordered <- Restamp.order faceUp
  State.modify'
    ( \gs ->
        Foldable.foldl'
          (flip (Game.turnFacing (Facing.FaceDown FaceDownState.MkFaceDownState {FaceDownState.reason = FaceDownReason.TurnedFaceDown, FaceDownState.listed = listed, FaceDownState.turnsUpBefore = Set.empty})))
          gs
          ordered
    )
  -- CR 701.27b: one event per permanent that actually turned, after the writes,
  -- so a trigger's Filter reads the face-down permanent (CR 603.10).
  Foldable.traverse_ (State.modify' . Event.recordEvent . GameEvent.PermanentActed . (\oid -> PermanentActed.MkPermanentActed PermanentAction.TurnFaceDown oid Nothing Nothing [] Nothing)) ordered
  -- CR 611.2a: "until this creature is turned face down" (Vesuvan
  -- Shapeshifter) ends here, for each permanent that actually turned. This
  -- arm is the only road that turns a permanent face down.
  Foldable.traverse_ (State.modify' . Expiry.sweep . Expiry.TurnedFaceDown) ordered

-- CR 708 through Event.turnFaceUpByEffect, the funnel CR 116.2b's special
-- action shares: this arm decides only WHICH permanent, never what turning it
-- over does. CR 701.40g lives inside that funnel and so applies here without
-- this arm knowing the rule exists.
--
-- Read as any ObjectRef is, so a slot an earlier clause CHOSE into (Bustle's
-- "you may turn a creature you control face up", CR 608.2d) is reached as a
-- target slot is, and a linked exiled pile (CR 607.2a, Pyxis of Pandemonium)
-- without binding it first; an illegal target (CR 608.2b) turns nothing.
--
-- The effect's controller is who turns it (Parun.Types.TurnedFaceUp), whoever
-- controls the permanent: Hauntwoods Shrieker reaches an opponent's.
--
-- CR 406.3: a card exiled face down is turned face up in exile, after which
-- any player may examine it (Hostile Negotiations' "turn a pile of your choice
-- face up"). Proved by Parun.BoardEffectSpec's HostileNegotiations case.
turnFaceUp :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
turnFaceUp resolving source controller legal ref = do
  gs <- State.get
  let named = Slots.objectRefObjects legal resolving controller source gs ref
      exiledDown oid = Game.zoneOf oid gs == Just Zone.Exile && maybe False Object.exiledFaceDown (Game.lookupObject oid gs)
      (exiled, permanents) = List.partition exiledDown named
  State.modify' (\g -> g {GameState.objects = Foldable.foldl' (flip (Map.adjust (\o -> o {Object.exiledFaceDown = False}))) (GameState.objects g) exiled})
  Foldable.traverse_ (Event.turnFaceUpByEffect controller) permanents

removeFromCombat :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> RemoveFromCombat.RemoveFromCombat -> Game.Type.Game ()
removeFromCombat resolving source controller legal (RemoveFromCombat.MkRemoveFromCombat ref unblocking) =
  State.modify' $ \gs ->
    -- CR 506.4: through Game.removeFromCombat, the one performer of every
    -- clause of that rule, so CR 509.1h's asymmetry comes along for free;
    -- Combat.removeUnblocking adds that rule's unblocking to it. Unprompted
    -- and undirected: the rule leaves nothing to ask.
    --
    -- The victims are enumerated ONCE (CR 608.2f), as Untap's fold above does;
    -- an illegal slot (CR 608.2b), a player recipient and an empty match all
    -- remove nothing, and a permanent already out of combat needs no guard.
    let remove = case unblocking of
          Unblocking.StayBlocked -> Game.removeFromCombat
          Unblocking.SoleBlockedUnblocked -> Combat.removeUnblocking
     in Foldable.foldr remove gs (Slots.objectRefObjects legal resolving controller source gs ref)

becomesBlocked :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game ()
becomesBlocked legal slot =
  State.modify' $ \gs ->
    case Slots.legalOne slot legal of
      Just recipient -> case Recipient.objectOf recipient of
        Nothing -> gs -- a player recipient is not in combat
        -- CR 509.1h: through Combat.becomeBlocked, which owns every write of
        -- the blocked status and carries CR 509.3c's event. Unprompted and
        -- undirected: no creature blocks, so there is nothing to ask.
        Just target -> Combat.becomeBlocked target gs
      -- Illegal slot (CR 608.2b) or a non-object recipient: no-op.
      _ -> gs

-- CR 509.3a's effect road for each named creature, through
-- Combat.blockAttacker, which owns the choice, its candidates and the events.
-- The resolving controller chooses (False Orders' "of your choice").
blockAttacker :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectRef.ObjectRef -> Game.Type.Game ()
blockAttacker resolving source controller legal ref = do
  gs <- State.get
  Foldable.traverse_ (Combat.blockAttacker controller) (Slots.objectRefObjects legal resolving controller source gs ref)

-- CR 508.4's "an effect states that a creature is attacking". Alongside goes
-- through Combat.joinAttack, which owns the choice and its candidates, the
-- resolving controller choosing (Tahngarth, First Mate's "choose"). ThatPlayer
-- is the effect specifying, so nobody chooses, and that player's planeswalkers
-- are no candidates; data/scenarios/midnight-crusader-shuttle proves it. Either
-- names one player or nothing happens.
joinAttack :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> JoinAttack.JoinAttack -> Game.Type.Game ()
joinAttack resolving source controller legal (JoinAttack.MkJoinAttack ref attacked) = do
  gs <- State.get
  let (player, join) = case attacked of
        JoinedAttack.Alongside attacking -> (attacking, Combat.joinAttack controller)
        JoinedAttack.ThatPlayer defending -> (defending, Combat.putOntoBattlefieldAttacking . AttackChoice.Specified . AttackTarget.OfPlayer)
  case Slots.playerRefPlayers legal resolving source controller gs player of
    [pid] -> Foldable.traverse_ (join pid) (Slots.objectRefObjects legal resolving controller source gs ref)
    _ -> pure ()

-- CR 508.7 for each named creature. Among goes through Combat.reselectAttack,
-- which owns the candidates and the decline, the resolving controller choosing
-- (Capricopian's and Portal Mage's "you may"). ThatPlayer is the effect
-- specifying, so nobody chooses, joinAttack's reading: it names one player or
-- nothing happens.
reselectAttack :: ObjectId.ObjectId -> ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ReselectAttack.ReselectAttack -> Game.Type.Game ()
reselectAttack resolving source controller legal (ReselectAttack.MkReselectAttack ref attacked) = do
  gs <- State.get
  let move = case attacked of
        ReselectedAttack.Among kinds -> Just (Combat.reselectAttack kinds controller)
        ReselectedAttack.ThatPlayer player -> case Slots.playerRefPlayers legal resolving source controller gs player of
          [pid] -> Just (Combat.redirectAttack (AttackTarget.OfPlayer pid))
          _ -> Nothing
  Foldable.for_ move $ \each -> Foldable.traverse_ each (Slots.objectRefObjects legal resolving controller source gs ref)

-- CR 509.3b's third producer, through Combat.switchBlockers, which owns the
-- whole reassignment: General Jarkeld's hypothetical legality test over CR
-- 509.1b's restrictions, CR 509.1h's
-- keeping of the departed attacker's blocked status, and the events.
-- Unprompted and undirected -- General Jarkeld's sentence names every creature
-- that moves and which attacker it moves to, leaving nothing to ask.
--
-- Exactly TWO recipients, which is the slot's printed count (CR 601.2c), read
-- with legalMany as Effect.ExchangeLifeTotals' BetweenTargets is. Anything
-- else is CR 608.2b having taken one of the pair away, and the sentence has no
-- half to carry out.
switchBlockers :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> SlotName.SlotName -> Game.Type.Game ()
switchBlockers legal slot =
  State.modify' $ \gs ->
    case Maybe.mapMaybe Recipient.objectOf (Slots.legalMany slot legal) of
      [firstAttacker, secondAttacker] -> Combat.switchBlockers firstAttacker secondAttacker gs
      _ -> gs

-- CR 509.3a's effect road, through Combat.exchangeBlocks, which owns the gate
-- and the events (Sorrow's Path). Both targets or nothing: CR 608.2b having
-- taken one away leaves no exchange to make.
exchangeBlocks :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ExchangeBlocks.ExchangeBlocks -> Game.Type.Game ()
exchangeBlocks legal (ExchangeBlocks.MkExchangeBlocks firstSlot secondSlot) =
  State.modify' $ \gs ->
    case (Slots.legalOne firstSlot legal >>= Recipient.objectOf, Slots.legalOne secondSlot legal >>= Recipient.objectOf) of
      (Just firstBlocker, Just secondBlocker) -> Combat.exchangeBlocks firstBlocker secondBlocker gs
      _ -> gs
