{-# LANGUAGE Safe #-}

-- CR 706 past the roll itself: rule 706.6's ignored roll, and rule 706.2's
-- modifiers that reach a roll from a source other than its own instruction. The
-- replaceable event itself is Parun.Engine.Event.Propose's proposeDiceRoll.
module Parun.Engine.Dice where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifiedRoll as ModifiedRoll
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RerollReach as RerollReach
import qualified Parun.Types.RollAdjustment as RollAdjustment
import qualified Parun.Types.RollModifier as RollModifier
import qualified Parun.Types.RollShift as RollShift
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.ShownDie as ShownDie
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.StoredResult as StoredResult
import qualified Parun.Types.SwapSource as SwapSource
import qualified Parun.Types.TapPermanents as TapPermanents
import qualified Parun.Types.ThrowResult as ThrowResult
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- | The CR 706.2 modifiers in force over the rolls `pid` is making, read fresh
-- for EACH die rather than once for the instruction: a reroll of the first
-- die can move the board the second die's offer is read off.
-- Parun.Engine.Coin.statementsFor deliberately differs.
modifiersFor :: PlayerId.PlayerId -> Game.Type.Game [(Maybe ObjectId.ObjectId, ModifiedRoll.ModifiedRoll)]
modifiersFor pid = fmap (PlayerEffect.rollModifiers pid) State.get

-- | CR 706.2b's first step: which of the modifiers in force offer a REROLL of a
-- die of `sides` that came up `natural`. The NATURAL result, because rerolls come
-- before any increase or decrease. The matching modifiers and not a Bool,
-- because each carries its own COST and payer (CR 706.2a).
--
-- An unstated `sides` or `natural` matches every roll.
--
-- `natural` is Nothing where the offer is over several dice at once, and then a
-- modifier stating a number is not one of them; no printing states both.
rerollOffers :: RerollReach.RerollReach -> Natural.Natural -> Maybe Natural.Natural -> [(Maybe ObjectId.ObjectId, ModifiedRoll.ModifiedRoll)] -> [(Maybe ObjectId.ObjectId, ModifiedRoll.ModifiedRoll)]
rerollOffers reach sides natural modifiers =
  let matches modifier =
        ModifiedRoll.modifier modifier == RollModifier.Reroll reach
          && Foldable.all (== sides) (ModifiedRoll.sides modifier)
          && Foldable.all (\stated -> natural == Just stated) (ModifiedRoll.natural modifier)
   in filter (matches . snd) modifiers

-- | Each reroll modifier reaching a permanent that is a die outside any roll
-- (Pippa, Duchess of Dice's ruling), with the object stating it, the die, and
-- the player who rerolls it, the die's owner
-- (docs/decisions/who-rolled-a-die-creatures-die.md). Only a modifier
-- reaching that die alone and stating no number:
-- docs/decisions/whether-monitor-monitor-rerolls-a-die-creature-outside-a-roll.md.
-- One with no object behind it has no payer and is not offered.
shownDieRerolls :: GameState.GameState -> [(ObjectId.ObjectId, ModifiedRoll.ModifiedRoll, ObjectId.ObjectId, PlayerId.PlayerId)]
shownDieRerolls gs =
  do
    die <- Game.diceOnBattlefield gs
    Just obj <- [Game.lookupObject die gs]
    let roller = Object.owner obj
    Just shown <- [Object.die obj]
    (Just stated, offer) <- rerollOffers RerollReach.ThatDie (ShownDie.sides shown) Nothing (PlayerEffect.rollModifiers roller gs)
    pure (stated, offer, die, roller)

-- | CR 706.2b's SECOND step: which of the modifiers in force offer to increase
-- or decrease the result of a die of `sides`, or to swap it for another number
-- where the die is `numbered` (CR 706.7).
--
-- `natural` is not read: it is a reroll's narrowing, and no increase-or-decrease
-- printing states one.
adjustOffers :: Bool -> Natural.Natural -> [(Maybe ObjectId.ObjectId, ModifiedRoll.ModifiedRoll)] -> [(Maybe ObjectId.ObjectId, ModifiedRoll.ModifiedRoll, Either SwapSource.SwapSource RollShift.RollShift)]
adjustOffers numbered sides modifiers =
  let reaches modifier = Foldable.all (== sides) (ModifiedRoll.sides modifier)
      shiftOf (stated, modifier) = case ModifiedRoll.modifier modifier of
        RollModifier.Reroll _ -> Nothing
        RollModifier.Shift shift ->
          if not (RollShift.mandatory shift) && reaches modifier then Just (stated, modifier, Right shift) else Nothing
        RollModifier.Swap source -> if numbered && reaches modifier then Just (stated, modifier, Left source) else Nothing
   in Maybe.mapMaybe shiftOf modifiers

-- | CR 706.2a: how far the modifiers in force that nobody is asked about move
-- the result of each die of `sides`.
mandatoryShift :: Natural.Natural -> [(Maybe ObjectId.ObjectId, ModifiedRoll.ModifiedRoll)] -> Integer
mandatoryShift sides modifiers =
  let moved (_, modifier) = case ModifiedRoll.modifier modifier of
        RollModifier.Reroll _ -> 0
        RollModifier.Shift shift
          | RollShift.mandatory shift && Foldable.all (== sides) (ModifiedRoll.sides modifier) -> case NonEmpty.head (RollShift.ways shift) of
              RollAdjustment.Increase -> toInteger (RollShift.amount shift)
              RollAdjustment.Decrease -> negate (toInteger (RollShift.amount shift))
          | otherwise -> 0
        RollModifier.Swap _ -> 0
   in Foldable.sum (fmap moved modifiers)

-- | The numbers a swap off this permanent can put in place of a die's result,
-- each with the characteristic it is, or Nothing for a stored result: a
-- creature's base power and toughness, none where it is no creature (CR 208.3;
-- vedalken-squirrel-whacker-that-is-no-creature-exchanges-nothing), or the
-- results stored on it of a die of `sides`
-- (docs/decisions/which-dice-a-stored-result-can-be-used-for.md).
swapNumbers :: Natural.Natural -> Maybe ObjectId.ObjectId -> GameState.GameState -> SwapSource.SwapSource -> [(Maybe Measure.Measure, Integer)]
swapNumbers sides stated gs source = case stated of
  Nothing -> []
  Just oid -> case source of
    SwapSource.BasePowerOrToughness ->
      let projected = Projection.project oid gs
       in Maybe.catMaybes
            [ fmap ((,) (Just Measure.BasePower)) (ProjectedCharacteristics.basePower projected),
              fmap ((,) (Just Measure.BaseToughness)) (ProjectedCharacteristics.baseToughness projected)
            ]
    SwapSource.StoredResult -> do
      stored <- foldMap (Map.keys . Game.storedResultsUnder (Game.acquisitionOf oid gs)) (Game.lookupObject oid gs)
      Monad.guard (StoredResult.sides stored == sides)
      pure (Nothing, toInteger (StoredResult.value stored))

-- | What a swap does to the permanent, `result` being the number the die gives
-- up: an exchanged characteristic becomes it, as CR 701.12g's layer-7b effect,
-- for as long as the permanent is that object, and a stored result stops being
-- stored.
takeSwapped :: ObjectId.ObjectId -> Natural.Natural -> (Maybe Measure.Measure, Integer) -> Integer -> GameState.GameState -> GameState.GameState
takeSwapped oid sides (measure, given) result gs = case measure of
  Nothing ->
    let used = StoredResult.MkStoredResult {StoredResult.sides = sides, StoredResult.value = Integer.toNaturalSaturating given}
     in gs {GameState.objects = Map.adjust (Game.unstoring (Game.acquisitionOf oid gs) (Map.singleton used 1)) oid (GameState.objects gs)}
  Just which ->
    let new = Just (Quantity.Literal result)
        setting = if which == Measure.BasePower then SetBasePowerToughness.MkSetBasePowerToughness new Nothing else SetBasePowerToughness.MkSetBasePowerToughness Nothing new
        (ts, stamped) = Game.freshTimestamp gs
        eff =
          ContinuousEffect.MkContinuousEffect
            { ContinuousEffect.source = oid,
              ContinuousEffect.timestamp = ts,
              ContinuousEffect.expiry = Expiry.Never,
              ContinuousEffect.modification = Modification.SetBasePowerToughness setting,
              ContinuousEffect.textBoxes = Nothing,
              ContinuousEffect.affected = Affected.TheseObjects (Set.singleton oid)
            }
     in stamped {GameState.stored = (GameState.stored stamped) {StoredEffects.continuousEffects = eff : StoredEffects.continuousEffects (GameState.stored stamped)}}

-- | CR 706.2b: which of the competing modifiers `roller` applies next, each
-- tagged with its payer and the object that states it, and the rest. Every
-- candidate must already be applicable now. `dieOf` names the one die a candidate
-- reaches, by its place in the roll and its natural result, Nothing where it
-- reaches the roll as a whole. Also which die one player's own effect reaches,
-- `roller` being that player (CR 608.2d, throwSettled's `offeringAll`).
--
-- Asked whenever two or more stand, the roller's own included
-- (data/scenarios/dice's "CR 706.2b the roller picks among their own
-- modifiers"). FILTERED, NOT TRUSTED: an index past the end takes the first.
pickModifier :: PlayerId.PlayerId -> (a -> Maybe (Natural.Natural, ThrowResult.ThrowResult)) -> [(PlayerId.PlayerId, Maybe ObjectId.ObjectId, a)] -> Game.Type.Game (Maybe ((PlayerId.PlayerId, Maybe ObjectId.ObjectId, a), [(PlayerId.PlayerId, Maybe ObjectId.ObjectId, a)]))
pickModifier roller dieOf candidates = case candidates of
  [] -> pure Nothing
  first : rest
    | Foldable.null rest -> pure (Just (first, rest))
    | otherwise -> do
        gs <- State.get
        index <- Game.choose (Prompt.ChooseRollModifier (Decide.deciderFor roller gs) roller (fmap (\(_, stated, reached) -> (stated, dieOf reached)) (first :| rest)))
        pure $ case List.genericSplitAt index candidates of
          (before, chosen : after) -> Just (chosen, before <> after)
          _ -> Just (first, rest)

-- | Whether a modifier's printed budget still admits it; a
-- once-each-of-your-turns budget only on `payer`'s own turn as well (CR 805.4a's
-- team turn included), `payer` being the modifier's "you" (CR 109.5). A budgeted
-- modifier with no object behind it has nowhere to be spent and is not offered;
-- no printing has one.
withinLimit :: GameState.GameState -> PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> ModifiedRoll.ModifiedRoll -> Bool
withinLimit gs payer stated modifier =
  let unspent = case stated of
        Nothing -> False
        Just oid -> Set.notMember (Game.acquisitionOf oid gs, modifier) (Map.findWithDefault Set.empty oid (Turn.keyedThisTurn Set.union TurnRegisters.rollModifiersUsedThisTurn gs))
   in case ModifiedRoll.limit modifier of
        PermissionLimit.Unlimited -> True
        PermissionLimit.OnceEachTurn -> unspent
        PermissionLimit.OnceEachOfYourTurns -> Turn.isActive gs payer && unspent
        -- A modifier is never a stored row with a use to drop.
        PermissionLimit.OncePerEffect -> False

-- | Whether two offers state the same question to the same payer, so asking
-- both is asking among indistinguishable options. Two free offers always are.
-- Two with a CR 706.2a cost are where the modifier is the same and unbudgeted
-- (`withinLimit` then reads no object), and paying the cost reads nothing of
-- the object stating it (data/scenarios/dice's
-- cr-706-2b-offers-from-walls-nothing-tells-apart-are-one-question).
sameOffer :: (PlayerId.PlayerId, Maybe ObjectId.ObjectId, ModifiedRoll.ModifiedRoll) -> (PlayerId.PlayerId, Maybe ObjectId.ObjectId, ModifiedRoll.ModifiedRoll) -> Bool
sameOffer (payer, stated, offer) (payer', stated', offer') =
  payer == payer' && case (ModifiedRoll.cost offer, ModifiedRoll.cost offer') of
    (Nothing, Nothing) -> True
    (Just cost, Just _) ->
      offer == offer'
        && ModifiedRoll.limit offer == PermissionLimit.Unlimited
        && Maybe.isJust stated
        && Maybe.isJust stated'
        && readsNoStater cost
    _ -> False

-- Whether paying this cost reads nothing of the object it is paid against.
-- CONSERVATIVE, an allowlist: any mana (whose spending a restriction may read
-- the object by), a component other than tapping a fixed number of
-- permanents, or a Filter atom other than those read of the candidate and of
-- the payer alone, answers False, which only keeps two offers apart.
readsNoStater :: Cost.Cost keyword -> Bool
readsNoStater cost =
  let component c = case c of
        CostComponent.TapPermanents tap -> case TapPermanents.count tap of
          CostAmount.Fixed _ -> candidateOnly (TapPermanents.whichPermanents tap)
          CostAmount.Announced _ -> False
          CostAmount.PlayerCount _ -> False
        _ -> False
      candidateOnly f = case f of
        Filter.And fs -> Foldable.all candidateOnly fs
        Filter.Or fs -> Foldable.all candidateOnly fs
        Filter.Not g -> candidateOnly g
        Filter.HasSubtype _ -> True
        Filter.HasCardType _ -> True
        Filter.IsTapped -> True
        -- "You" is the payer, whom both offers share.
        Filter.HeldBy _ (ControllerRelation.Related _) -> True
        _ -> False
   in maybe False (Foldable.null . ManaCost.unwrap) (Cost.mana cost) && Foldable.all component (Cost.components cost)

-- | A no-op for an unbudgeted modifier.
spendLimit :: Maybe ObjectId.ObjectId -> ModifiedRoll.ModifiedRoll -> GameState.GameState -> GameState.GameState
spendLimit = overUses Set.insert

-- | `spendLimit` undone, for a modifier whose payment failed (CR 734.1).
unspendLimit :: Maybe ObjectId.ObjectId -> ModifiedRoll.ModifiedRoll -> GameState.GameState -> GameState.GameState
unspendLimit = overUses Set.delete

-- | A change to which of the object's budgeted modifiers were taken this turn.
overUses :: ((Acquisition.Acquisition, ModifiedRoll.ModifiedRoll) -> Set.Set (Acquisition.Acquisition, ModifiedRoll.ModifiedRoll) -> Set.Set (Acquisition.Acquisition, ModifiedRoll.ModifiedRoll)) -> Maybe ObjectId.ObjectId -> ModifiedRoll.ModifiedRoll -> GameState.GameState -> GameState.GameState
overUses change stated modifier gs = case stated of
  Just oid
    | ModifiedRoll.limit modifier /= PermissionLimit.Unlimited ->
        gs
          { GameState.turn =
              (GameState.turn gs)
                { TurnRegisters.rollModifiersUsedThisTurn = Map.alter (Monad.mfilter (not . Set.null) . Just . change (Game.acquisitionOf oid gs, modifier) . Maybe.fromMaybe Set.empty) oid (TurnRegisters.rollModifiersUsedThisTurn (GameState.turn gs))
                }
          }
  _ -> gs

-- | CR 706.6: throw away the `n` lowest of these rolls. An ignored roll HAPPENED,
-- so the caller has already asked for every face. `valueOf` is the number a roll
-- is compared by: a die's result, or the 1 or 20 a coin stands for; the planar
-- die has none (CR 901.3a), so its caller gives every roll one value.
--
-- ONE AT A TIME, re-finding the minimum after each: over [1,1,5] a single ignore
-- leaves [1,5] and a second [5].
--
-- A TIE is asked about only where `keyOf`, what else a roll carries, tells the
-- tied rolls apart; otherwise the first is taken. An index past the end ignores
-- the first.
ignoreLowest :: (Ord k) => PlayerId.PlayerId -> (a -> Integer) -> (a -> k) -> (a -> (Natural.Natural, PlayerId.PlayerId, [GameEvent.GameEvent], [Natural.Natural])) -> Natural.Natural -> [a] -> Game.Type.Game [a]
ignoreLowest roller valueOf keyOf shownOf n rolls = case NonEmpty.nonEmpty rolls of
  Just held | n > 0 -> do
    let low = Foldable.minimum (fmap valueOf held)
        tied = fmap fst (filter (\(_, roll) -> valueOf roll == low) (zip [0 :: Int ..] rolls))
        firstOfEach seen indices = case indices of
          [] -> []
          i : rest -> case drop i rolls of
            roll : _
              | Set.member (keyOf roll) seen -> firstOfEach seen rest
              | otherwise -> i : firstOfEach (Set.insert (keyOf roll) seen) rest
            [] -> firstOfEach seen rest
    dropped <- case firstOfEach Set.empty tied of
      first : rest@(_ : _) -> do
        gs <- State.get
        answer <- Game.choose (Prompt.ChooseDieResult (Decide.deciderFor roller gs) roller Nothing True (fmap (\i -> maybe (Integer.toNaturalSaturating low, roller, [], []) shownOf (Maybe.listToMaybe (drop i rolls))) (first :| rest)))
        pure (Maybe.fromMaybe first (Maybe.listToMaybe (List.genericDrop answer (first : rest))))
      first : _ -> pure first
      -- Unreachable: the minimum of a non-empty list is one of its members.
      [] -> pure 0
    let (before, after) = splitAt dropped rolls
    ignoreLowest roller valueOf keyOf shownOf (n - 1) (before <> drop 1 after)
  _ -> pure rolls
