{-# LANGUAGE Safe #-}

-- Typed doors that settle one proposed event through the CR 616.1 loop and
-- answer what happened: untapping, a player's counters, a life gain or loss, damage's
-- counter loss, a step or phase beginning, a die roll and an instruction's coin flips.
module Parun.Engine.Event.Propose where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Coin as Coin
import qualified Parun.Engine.Event.Core as Core
import qualified Parun.Engine.Event.Flip as Flip
import qualified Parun.Engine.Event.Life as Life
import qualified Parun.Engine.Event.Record as Record
import qualified Parun.Engine.Event.Status as Status
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Throwing as Throwing
import qualified Parun.Engine.UntapRestriction as UntapRestriction
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.CoinReading as CoinReading
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.EnclosingEvent as EnclosingEvent
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.LandedThrow as LandedThrow
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCountersPlaced as PlayerCountersPlaced
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SkipWindow as SkipWindow
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Throw as Throw
import qualified Parun.Types.ThrowKind as ThrowKind

-- CR 701.26b: untap one permanent, letting CR 614 have its say first. The
-- single funnel every route that untaps goes through, but for CR 502.3's
-- turn-based action (Parun.Engine.Engine.untapAll), which calls `proposeUntap`
-- directly so that its own write and event stay simultaneous.
--
-- GameEvent.BecameUntapped is recorded only where `proposeUntap` said the
-- permanent will untap. A permanent that ENTERS untapped never comes through
-- here (CR 603.2e).
untap :: ObjectId.ObjectId -> Game.Type.Game ()
untap oid = do
  survives <- proposeUntap oid
  Monad.when survives . State.modify' $ \gs ->
    Record.recordEvent (GameEvent.BecameUntapped oid) gs {GameState.objects = Status.writeUntappedIn oid (GameState.objects gs)}

-- `untap`'s replacement half, split out so CR 502.3's simultaneous untap can
-- run it over a whole set before writing any of them.
--
-- An already-untapped permanent proposes nothing (CR 701.26b): otherwise it
-- would shed a CR 122.1d stun counter every untap step.
--
-- False means a replacement took the event and has already done its own work,
-- or that an effect says the permanent can't become untapped: asked BEFORE the
-- replacements (CR 614.17c), so the stun counter stays on it.
proposeUntap :: ObjectId.ObjectId -> Game.Type.Game Bool
proposeUntap oid = do
  gs <- State.get
  case Game.lookupObject oid gs of
    Just obj
      | Object.tapped obj == TapState.Tapped && not (UntapRestriction.cantBecomeUntapped oid gs) -> do
          outcome <- Core.applyReplacements (ProposedEvent.WouldUntap oid)
          pure (Maybe.isJust (outcome >>= Replacement.asUntap))
    _ -> pure False

-- CR 122.1 / 122.6: putCounters' player half -- the ONE place a player's
-- counters go up. Takes a batch of simultaneous placements, one each (cause,
-- player, the kinds and counts one action gives them; CR 608.2f), and answers
-- how many of each kind actually landed, which the CR 616.1 loop may have
-- changed.
--
-- Two passes, so the batch's outcome does not depend on its order: every
-- placement is settled first, then written. A placement that a bar installed by
-- a SIBLING's replacement now prohibits is not written
-- (docs/decisions/whether-simultaneous-poison-counters-meet-melira-the-living-cures-bar.md);
-- the bar its own replacement installed never stops it (the CounterR arm's
-- reason). Proved by
-- data/scenarios/team/cr-810-10c-melira-the-living-cure-s-bar-stops-a-teammate-s-simultaneous-poison*.
--
-- One CR 616.1 loop per placement, whatever its kinds (CR 614.5), proved by the
-- scenario
-- proliferate-orders-winding-constrictor-and-vorinclex-once-for-every-kind-on-a-player.
putPlayerCounters :: [(PlayerId.PlayerId, Map.Map CounterCause.CounterCause (Map.Map PlayerCounterKind.PlayerCounterKind Natural.Type.Natural))] -> Game.Type.Game ()
putPlayerCounters placements = do
  settled <- Traversable.for placements $ \(pid, asked) -> do
    -- CR 101.2 with CR 122.1: a player an effect in force says can't get counters
    -- gets none (Solemnity, Melira, Sylvok Outcast). putCountersTogether's gate on
    -- the player axis, ahead of CR 616.1's loop for CR 614.17c's reason. What left
    -- in the same event still says so (Game.eventBoard), proved by the scenario
    -- osseous-sticktwister-s-infect-damage-gives-no-poison-beside-a-sacrificed-solemnity.
    allowed <- State.gets ((\gs -> Map.filter (not . Map.null) (fmap (Map.filterWithKey (\kind _ -> not (PlayerEffect.prohibitsCounters pid kind gs))) asked)) . Game.eventBoard)
    resolved <- if Map.null allowed then pure Nothing else resolvePlayerCounters pid allowed
    -- Past the gate, a prohibition in force now is one this placement's own
    -- replacement installed.
    ownBars <- State.gets (\gs -> foldMap (\(target, shares) -> Set.filter (\kind -> PlayerEffect.prohibitsCounters target kind gs) (foldMap Map.keysSet shares)) resolved)
    pure (resolved, ownBars)
  Foldable.for_ settled $ \(resolved, ownBars) -> Foldable.for_ resolved $ \(target, shares) -> do
    -- Zero is the guard putCounters puts on its own write, and the two
    -- shrinking scalings are what make it reachable here: half of one
    -- counter, rounded down, and one counter minus one, are replacements
    -- that remove the event.
    landing <- State.gets (\gs -> fmap (Map.filterWithKey (\kind n -> n > 0 && (Set.member kind ownBars || not (PlayerEffect.prohibitsCounters target kind gs)))) shares)
    -- CR 810.10: the counters happen to the player and land on their
    -- team's shared count, which every sharer holds (Game.counterSharers).
    --
    -- One event per putter and kind, for the player the placement named: the
    -- sharers' count is one count (CR 810.10), so "before" is the target's.
    Foldable.for_ (Map.toAscList landing) $ \(cause, kinds) ->
      Foldable.for_ (Map.toAscList kinds) $ \(settledKind, settledCount) ->
        State.modify' $ \gs ->
          let bump p = p {Player.counters = Map.insertWith (+) settledKind settledCount (Player.counters p)}
              before = maybe 0 (Map.findWithDefault 0 settledKind . Player.counters) (Map.lookup target (GameState.players gs))
              placed = PlayerCountersPlaced.MkPlayerCountersPlaced (CounterCause.putter cause) target settledKind before (before + settledCount)
           in Record.recordEvent (GameEvent.PlayerCountersPut placed) gs {GameState.players = Foldable.foldl' (flip (Map.adjust bump)) (GameState.players gs) (Game.counterSharers settledKind target gs)}

-- CR 122.1: resolveCounters for a player recipient, and read the same way -- the
-- cause rides the event and the rows decide which causes they reach.
resolvePlayerCounters :: PlayerId.PlayerId -> Map.Map CounterCause.CounterCause (Map.Map PlayerCounterKind.PlayerCounterKind Natural.Type.Natural) -> Game.Type.Game (Maybe (PlayerId.PlayerId, Map.Map CounterCause.CounterCause (Map.Map PlayerCounterKind.PlayerCounterKind Natural.Type.Natural)))
resolvePlayerCounters pid shares = do
  outcome <- Core.applyReplacements (ProposedEvent.WouldPutPlayerCounters pid shares)
  pure (outcome >>= Replacement.asPlayerCounters)

-- CR 120.3c / 120.3h / 120.4c: settle how many counters of a kind damage
-- removes from a permanent, and answer with the settled count. Like
-- resolveLifeLoss it does not write: Parun.Engine.Damage.processDamage owns
-- the removal and its record. Zero proposes nothing. `asOf` is
-- resolveLifeLossSpent's, so Deification's "as long as you control a creature"
-- is judged before the batch (its ruling: the last creature dying in the same
-- combat damage step still leaves it applying).
resolveCounterLoss :: Settle.Settle -> Maybe GameState.GameState -> ObjectId.ObjectId -> CounterKind.CounterKind Keyword.Type.Keyword -> Natural.Type.Natural -> Game.Type.Game Natural.Type.Natural
resolveCounterLoss settle asOf oid kind n =
  if n == 0
    then pure 0
    else do
      outcome <- Core.applyReplacementsIn settle asOf Set.empty Set.empty (ProposedEvent.WouldLoseCountersToDamage oid kind n)
      pure (maybe 0 (\(_, _, settled) -> settled) (outcome >>= Replacement.asCounterLoss))

-- CR 119.3 / 608.2f: settle the losses of life several players have in one
-- event, one proposal each, judged on `board`, the one the event began on;
-- answer each who would lose any with the settled amount, in APNAP order (CR
-- 101.4). The life totals are written and the records left to the caller.
--
-- Teammates share a life total, so each one's loss counts for the other's floor
-- (CR 810.9a, 120.4d). Every proposal is written first; each player's own comes
-- back off while it settles, so a teammate's loss counts settled if settled
-- already and as proposed if not
-- (docs/decisions/how-teammates-life-floors-share-one-damage-event.md). A loss
-- that can't happen is never proposed:
-- data/scenarios/team/cr-810-9-archon-of-coronation-* proves it.
--
-- A row replacing the whole reduction (Replacement.replacesReduction) takes
-- back every sharer's loss, settled or not, so none is left for it to meet
-- again (CR 614.5):
-- docs/decisions/whether-enduring-angel-replaces-both-teammates-losses.md.
-- Where such a row is one of a CR 616.1 choice, whoever settles first makes it,
-- so the active team names its order (CR 805.6): the scenarios
-- cr-805-6-the-active-team-names-which-teammate-picks-between-their-enduring-angels
-- and cr-805-6-one-enduring-angel-for-both-teammates-raises-no-order prove it.
settleLosses :: Settle.Settle -> GameState.GameState -> LifeLossCause.LifeLossCause -> Map.Map PlayerId.PlayerId Natural.Type.Natural -> Game.Type.Game [(PlayerId.PlayerId, Natural.Type.Natural)]
settleLosses settle board cause owed = do
  let lose pid n = State.modify' (Game.adjustLife pid (negate n))
      proposed = Map.filterWithKey (\pid n -> n > 0 && not (PlayerEffect.prohibitsLosingLife cause pid board)) owed
      seated = List.sortOn (Replacement.seatOf (Game.apnapOrder board)) (Map.keys proposed)
      affecting = Projection.replacementsAffecting board
      -- The rows of `board` replacing a whole reduction, applicable or not.
      whole gs = Replacement.collect affecting False Replacement.replacesReduction board (StoredEffects.replacements (GameState.stored gs))
      contested gs pid =
        let total = Map.findWithDefault 0 pid proposed
            rows = Replacement.applicable affecting (Just board) (Game.adjustLife pid (toInteger total) gs) (ProposedEvent.WouldLoseLife cause pid total)
         in Foldable.any Replacement.replacesReduction rows && not (Replacement.interchangeable gs rows)
      -- `standing` is each player's loss as now written.
      settleOne pid standing = do
        let total = Map.findWithDefault 0 pid standing
        lose pid (negate (toInteger total))
        rows <- State.gets whole
        (n, applied) <- Core.resolveLifeLossSpent settle (Just board) Set.empty cause pid total
        lose pid (toInteger n)
        let after = Map.insert pid n standing
        if not (Set.null applied) && Foldable.any (\row -> Set.member (ReplacementCandidate.identity row) applied) rows
          then do
            let replaced = Map.restrictKeys after (Set.fromList (Game.lifeSharers pid board))
            Foldable.for_ (Map.toList replaced) (\(sharer, loss) -> lose sharer (negate (toInteger loss)))
            pure (Map.union (fmap (const 0) replaced) after)
          else pure after
  Foldable.for_ (Map.toList proposed) (\(pid, total) -> lose pid (toInteger total))
  settled <- Record.inActiveTeamOrder (Foldable.any . contested) seated settleOne proposed
  pure (fmap (\pid -> (pid, Map.findWithDefault 0 pid settled)) seated)

-- CR 119.3 / 119.10 / 120.3f: settle how much life a player actually gains, and
-- answer with the settled amount, 0 where a row replaced the gain outright. The
-- one funnel every gain goes through, so a row cannot reach one road and miss
-- another.
--
-- It does not WRITE the life total: every caller owns that write, and the
-- lifelink one has to keep its record out of a CR 510.2 bracket its caller
-- opened.
--
-- CR 119.7's restriction is asked AHEAD of the proposal: under it no gain
-- happens at all and no replacement of it does anything. The scenario
-- cr-119-7-bob-s-giant-cindermaw-stops-alice-gaining-anything is the proof.
--
-- `settle` is drawSeries', for the draws Lich makes in the gain's place.
--
-- CR 609.1: the gain's cause is the spell or ability whose effect is being
-- performed (Game.gainOrDrawCause), read live since the gain has not happened
-- yet; Nothing for combat damage's lifelink, which no spell or ability causes;
-- see
-- docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md.
-- The rain-of-gore scenarios in data/scenarios/life-replacement prove it.
resolveLifeGain :: Settle.Settle -> PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game Natural.Type.Natural
resolveLifeGain settle pid n = do
  cause <- State.gets Game.gainOrDrawCause
  Core.resolveLifeGainSpent settle Set.empty cause pid n

-- CR 119.3: each player's losses made at once, answering how much life was lost
-- in all, settled together in APNAP order (settleLosses): the scenario
-- torment-of-hailfire-s-losses-meet-their-replacements-in-turn-order proves it.
-- One proposal for a player's whole loss, a replacement getting one opportunity
-- to affect it (CR 614.5): the scenario
-- rottenmouth-viper-transforms-enduring-angel-once-for-two-blight-counters
-- proves it. Each loss is still its own to a trigger where the settled whole
-- divides into them (Rottenmouth Viper's ruling of 2024-07-26), which
-- exquisite-blood-triggers-for-each-of-rottenmouth-viper-s-losses proves.
loseTogether :: Settle.Settle -> LifeLossCause.LifeLossCause -> Map.Map PlayerId.PlayerId (Seq.Seq Natural.Type.Natural) -> Game.Type.Game Natural.Type.Natural
loseTogether settle cause losses = do
  board <- State.gets (\live -> maybe live EnclosingEvent.board (Snapshots.enclosingEvent (GameState.snapshots live)))
  settlements <- settleLosses settle board cause (fmap Foldable.sum losses)
  Foldable.for_ settlements $ \(pid, settled) -> do
    Foldable.for_ (settledParts (Map.findWithDefault Seq.empty pid losses) settled) $ \n ->
      State.modify' (\gs -> Record.recordEvent (Life.lifeLost cause pid n gs) gs)
  pure (Foldable.sum (fmap snd settlements))

-- CR 119.3: loseTogether for gains, one proposal and then a gain apiece the same
-- way (docs/decisions/whether-losses-of-life-at-one-moment-are-replaced-together.md),
-- in APNAP order (CR 616.1): the scenario
-- cr-616-1-two-players-life-gains-are-replaced-in-turn-order proves the order,
-- seeds-of-innocence-under-leyline-of-hope-is-one-life-gain-for-three-artifacts
-- the proposal, and ajani-s-pridemate-triggers-for-each-of-seeds-of-innocence-s-gains
-- the gains.
gainTogether :: Settle.Settle -> Map.Map PlayerId.PlayerId (Seq.Seq Natural.Type.Natural) -> Game.Type.Game ()
gainTogether settle gains = do
  gs <- State.get
  Foldable.for_ (Replacement.bySeat gs (Just . fst) (Map.toList gains)) $ \(pid, parts) -> do
    settled <- resolveLifeGain settle pid (Foldable.sum parts)
    Foldable.for_ (settledParts parts settled) (Life.gainLifeTotal pid)

-- A settled whole as the parts it was proposed as, where it still divides into
-- them; else whole. No part is zero (CR 119.9, 119.10).
settledParts :: Seq.Seq Natural.Type.Natural -> Natural.Type.Natural -> Seq.Seq Natural.Type.Natural
settledParts parts settled =
  let whole = Foldable.sum parts
      (scale, rest) = if whole == 0 then (0, settled) else quotRem settled whole
   in Seq.filter (> 0) (if rest == 0 then fmap (* scale) parts else Seq.singleton settled)

-- CR 706.1's instruction to roll dice, as a replaceable event. The ONE road
-- every roll takes: Parun.Engine.Resolve.Effect.proposeDice calls it once per
-- roll, before the first die, and its CR 706.2b reroll once per die rerolled.
--
-- HERE rather than in Parun.Engine.Dice: CR 614's loop lives in this module, on
-- the importing side of that edge.
--
-- Takes the die, the count and the CR 706.6 ignore the INSTRUCTION named and
-- answers the settled roll (Parun.Types.Throw). A count of ZERO raises nothing.
--
-- Answers Left where CR 614.6 replaced the roll with a coin flip (Pokey, the
-- Scallywagg): the coins are called HERE, through `Flip.flipSettled`, and the
-- answer is the numbers they stand for, each beside its coin's CR 705.1 event
-- for the caller to record. No die was thrown, so the caller records no roll.
--
-- A cancelled event is unreachable -- no arm of Parun.Types.DieRollRewrite
-- replaces the roll with nothing, so the fallback is the instruction's own
-- dice, none ignored.
proposeDiceRoll :: (PlayerId.PlayerId -> NonEmpty.NonEmpty (Maybe Recipient.Recipient, CoinFace.CoinFace) -> [Natural.Type.Natural] -> Game.Type.Game (Maybe Natural.Type.Natural)) -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> Natural.Type.Natural -> Game.Type.Game (Either (Game.Type.Game (LandedThrow.LandedThrow [(Natural.Type.Natural, GameEvent.GameEvent)])) Throw.Throw)
proposeDiceRoll reflip pid sides named ignore = do
  let proposed = Throw.MkThrow {Throw.thrower = pid, Throw.kind = ThrowKind.Dice sides, Throw.units = Seq.replicate (Natural.toIntSaturating named) 1, Throw.ignored = ignore, Throw.ignoredAtWill = 0, Throw.instead = False}
  if named == 0
    then pure (Right proposed)
    else do
      settled <- replacedThrow proposed
      case Throw.kind settled of
        ThrowKind.Dice _ -> pure (Right settled)
        -- Unreachable: no row turns a roll into the planar die.
        ThrowKind.PlanarDie -> pure (Right settled)
        ThrowKind.Coins -> do
          statements <- Coin.statementsFor (Just (Throw.thrower settled))
          -- A coin for a die thrown for a member is the member's too.
          member <- State.gets (Scratch.thrownFor . GameState.scratch)
          land <- Flip.flipSettled reflip (Throw.thrower settled) statements [(member, settled, Nothing)]
          pure (Left (fmap (LandedThrow.finishing (pure . fmap (\(face, _, flipped) -> (Flip.resultOfFace face, flipped)) . Foldable.concat)) land))

-- | A roll of at least one die through CR 614's loop, for `proposeDiceRoll`
-- and the planar die (CR 901.9), which no row turns into coins.
replacedThrow :: Throw.Throw -> Game.Type.Game Throw.Throw
replacedThrow proposed = do
  outcome <- Core.applyReplacements (ProposedEvent.WouldThrow proposed)
  pure (Maybe.fromMaybe proposed (outcome >>= Replacement.asThrow))

-- CR 705's flips of one instruction, whole: each player's number of coins, all
-- flipped at once (CR 608.2f), answering coin by coin whether each hit -- was
-- won, or came up heads, per the reading. The ONE road for the flips an effect
-- or a cost makes, so TriggerCondition.FlipsCoin watches both alike.
--
-- In rule 705.2's own order: every CALL comes first and through Game.choose,
-- because it is a choice CR 724 lets a controller usurp; the FACES come after
-- and through Game.ask, because nobody decides how a coin lands. A flip that
-- cares only about its face asks no call.
--
-- CR 705.3's statements are read once per player, before any coin is recorded
-- (Parun.Engine.Coin.statementsFor says why). A stated WIN ignores the call and
-- the face; a stated FACE is applied inside `Flip.flipSettled`, before the
-- comparison here sees it, so a statement of heads alone still loses this flip
-- against a call of tails.
--
-- Where Pokey, the Scallywagg rolled instead, the instruction sees the face the
-- roll is read as against the call, and no CR 705.1 event is recorded ("it
-- counts as rolling a die, not flipping a coin").
--
-- Each player flips a coin for each entry of their list: the object or player
-- the coin is for (Rakdos, the Showstopper), which the questions over it name,
-- or Nothing.
flipTogether :: Settle.Settle -> CoinReading.CoinReading -> [(PlayerId.PlayerId, [Maybe Recipient.Recipient])] -> Game.Type.Game [[Bool]]
flipTogether settle reading flippers = do
  proposals <- Traversable.for (zip [0 :: Int ..] flippers) $ \(seat, (pid, coins)) -> do
    statements <- Coin.statementsFor (Just pid)
    calls <- Traversable.for coins $ \member -> case reading of
      CoinReading.Wins -> fmap ((,) member . Just) (Throwing.throwingFor member (Flip.callCoin pid))
      CoinReading.Heads -> pure (member, Nothing)
    let hit (place, (face, wins)) = case Maybe.listToMaybe (List.genericDrop place calls) >>= snd of
          Just called -> ((seat, place), wins || face == Just called)
          Nothing -> ((seat, place), face == Just CoinFace.Heads)
    throws <- Core.proposeFlips settle pid calls statements
    pure (fmap (fmap (LandedThrow.finishing (pure . fmap hit))) throws)
  -- By flipper and then in the order called, a coin rolled for among them.
  settled <- fmap (Map.fromList . Foldable.concat) (Throwing.together (Foldable.concat proposals))
  pure (fmap (\(seat, _) -> Map.elems (Map.filterWithKey (\(at, _) _ -> at == seat) settled)) (zip [0 ..] flippers))

-- CR 500.11 / 614.10: settle whether a step, phase or turn begins at all, on
-- the turn of `pid`. False means a skip took it, and proceeding past it,
-- however far that reaches, is then the caller's whole obligation (CR 614.1b).
--
-- A Bool, since PhaseR is the only effect the class admits and it only ever
-- cancels or leaves the event standing.
beginsPhase :: SkipWindow.SkipWindow -> PlayerId.PlayerId -> Game.Type.Game Bool
beginsPhase selector pid = do
  outcome <- Core.applyReplacements (ProposedEvent.WouldBeginPhase selector pid)
  pure (Maybe.isJust (outcome >>= Replacement.asPhaseBegin))
