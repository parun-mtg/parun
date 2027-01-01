{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- | How the search bot (Parun.Play.Search) and its playouts pay mana: the
-- payments under way, and the source or mana that still covers them all.
module Parun.Play.Search.Payment where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Set as Set
import qualified Parun.Engine.Cost as Engine.Cost
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Engine.Mana as Engine.Mana
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Claim as Claim
import qualified Parun.Types.ClaimAxis as ClaimAxis
import qualified Parun.Types.Commitment as Commitment
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaOption as ManaOption
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Source as Source
import qualified Parun.Types.TapState as TapState

-- | A payment of mana a player is making.
data Debt = MkDebt
  { debtor :: PlayerId.PlayerId,
    -- | Its whole cost.
    price :: ManaCost.ManaCost,
    -- | The source whose mana ability they are activating to pay it, and the
    -- mana it is to add, where known (CR 605.3b).
    activating :: Maybe (ObjectId.ObjectId, [ManaUnit.ManaUnit]),
    -- | The mana already chosen to pay it (CR 601.2h).
    unitsSpent :: [ManaUnit.ManaUnit],
    -- | What the rest of the cost taps, and so no source for it (CR 118.3).
    spokenFor :: [ObjectId.ObjectId]
  }
  deriving (Eq, Show)

-- | A payment of `cost` by `pid`, just begun, the rest of the cost tapping
-- `taps`.
owe :: PlayerId.PlayerId -> ManaCost.ManaCost -> [ObjectId.ObjectId] -> Debt
owe pid cost taps = MkDebt {debtor = pid, price = cost, activating = Nothing, unitsSpent = [], spokenFor = taps}

-- | The payments under way once `prompt` is asked in `gs`, those under way
-- before it given, the innermost first: a mana ability's own cost is paid
-- inside the payment it is activated for (CR 602.2b), until its source is
-- tapped or gone. None is under way as a player receives priority, and a cost
-- other than theirs is a payment of its own.
debtsAt :: Prompt.Prompt r -> GameState.GameState -> [Debt] -> [Debt]
debtsAt prompt gs before =
  let closing owed = case owed of
        _ : debt : outer
          | Just (source, _) <- activating debt, not (untapped source gs) -> closing (debt : outer)
        _ -> owed
      open = closing before
      resting owed = case owed of
        debt : outer -> debt {activating = Nothing} : outer
        [] -> []
   in case prompt of
        Prompt.ChooseAction {} -> []
        Prompt.ChooseManaSource _ pid cost _ unpaid -> case dropWhile (\debt -> debtor debt /= pid || price debt /= cost) open of
          debt : outer -> resting (debt {unitsSpent = []} : outer)
          [] -> [owe pid cost (foldMap (\oid -> tappedToActivate pid oid gs) unpaid)]
        _ -> resting open

-- | The payments under way once `prompt`, asked in `gs`, is answered: the cost
-- of the way chosen to tap a source, or of its one way, is paid next.
answeredTo :: Prompt.Prompt r -> r -> GameState.GameState -> [Debt] -> [Debt]
answeredTo prompt answer gs owed =
  let activated source units = case owed of
        debt : outer -> debt {activating = Just (source, units)} : outer
        [] -> []
      tapped pid source option =
        fmap (\cost -> owe pid cost []) (filter (\cost -> untapped source gs && not (Foldable.null (ManaCost.unwrap cost))) (Foldable.toList (Cost.mana (ManaOption.cost option))))
          <> activated source (Production.yieldUnits option)
      chose pid chosen = case chosen of
        Nothing -> owed
        Just source -> case Production.manaOptionsOf (Just pid) source gs of
          [option] -> tapped pid source option
          _ -> activated source []
   in case prompt of
        Prompt.ChooseManaSource _ pid _ _ _ -> chose pid answer
        Prompt.ChooseExtraManaSource _ pid _ -> chose pid answer
        Prompt.ChooseManaYield _ pid source _ -> tapped pid source answer
        Prompt.ChooseManaToSpend {} | debt : outer <- owed -> debt {unitsSpent = answer : unitsSpent debt} : outer
        _ -> owed

-- | The permanents the cost of the ability `oid` on the stack taps, `pid`
-- having no choice of them: the one the ability is of, for a {T}.
tappedToActivate :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
tappedToActivate pid oid gs = case fmap Object.source (Engine.Game.lookupObject oid gs) of
  Just (Source.OfAbility src) -> foldMap Set.toList (filter ((== 1) . Set.size) (tapPools pid (ActivatedAbilitySource.source src) (ActivatedAbilitySource.ability src) gs))
  _ -> []

-- | What each part of the cost of `oid`'s ability that taps permanents may tap
-- (CR 602.2b).
tapPools :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> [Set.Set ObjectId.ObjectId]
tapPools pid oid ability gs = fmap Claim.pool (filter ((== ClaimAxis.Tapping) . Claim.axis) (Engine.Cost.claimsOf (Snapshot.each gs) Map.empty pid oid (Cost.components (ActivatedAbility.cost ability))))

-- | Whether `oid` is a permanent still untapped.
untapped :: ObjectId.ObjectId -> GameState.GameState -> Bool
untapped oid gs = fmap Object.tapped (Engine.Game.lookupObject oid gs) == Just TapState.Untapped

-- | The search bot's answer to a payment prompt in `gs`, `owed` the payments
-- under way ('debtsAt'), where it finds one: the source 'paymentSource' finds
-- needed, the mana leaving the fewest sources to tap ('sourcesNeeded'), and no
-- source past what covers the cost (CR 601.2g, 605.3a, 605.3b). It pays a mana
-- ability's own cost keeping the mana the payments around it need, activating
-- further sources where the pool does not hold enough for both. Parun.SearchChoicesSpec's Boulderfall
-- beside Nykthos, Shrine to Nyx is the proof.
paymentAnswer :: [Debt] -> Prompt.Prompt r -> GameState.GameState -> Maybe r
paymentAnswer owed prompt gs =
  let pool pid = Mana.unwrap (Engine.Game.poolOf pid gs)
      -- Whether each of these pools still pays for all but the innermost
      -- payment.
      keeping pid = covers (snd (payability pid gs)) (drop 1 owed) []
   in case prompt of
        -- Nothing else to tap, so nothing to ask the board.
        Prompt.ChooseManaSource _ _ _ (only :| []) _ -> Just (Just only)
        Prompt.ChooseManaSource _ pid _ candidates _ -> fmap Just (paymentSource pid owed candidates gs)
        Prompt.ChooseExtraManaSource _ pid candidates -> case owed of
          debt : _ : _
            | not (Foldable.any (keeping pid) (poolsAfter (price debt) (pool pid))) -> Just (paymentSource pid owed candidates gs)
          _ -> Just Nothing
        Prompt.ChooseManaYield _ pid _ yields ->
          let costing option = fmap (\needed -> (Foldable.length needed, option)) (sourcesNeeded pid (answeredTo prompt option gs owed) [] gs)
           in Monad.guard (not (Foldable.null owed)) *> fmap (snd . Foldable.minimumBy (Ord.comparing fst)) (NonEmpty.nonEmpty (Maybe.mapMaybe costing (NonEmpty.toList yields)))
        Prompt.ChooseManaToSpend _ pid units -> case owed of
          debt : _ : _ -> Foldable.find (\unit -> keeping pid (List.delete unit (pool pid List.\\ unitsSpent debt))) (NonEmpty.toList units)
          _ -> Nothing
        _ -> Nothing

-- | The player a prompt 'paymentAnswer' may answer asks.
paymentPayer :: Prompt.Prompt r -> Maybe PlayerId.PlayerId
paymentPayer prompt = case prompt of
  Prompt.ChooseManaSource _ pid _ _ _ -> Just pid
  Prompt.ChooseExtraManaSource _ pid _ -> Just pid
  Prompt.ChooseManaYield _ pid _ _ -> Just pid
  Prompt.ChooseManaToSpend _ pid _ -> Just pid
  _ -> Nothing

-- | Every pool paying this cost out of `pool` could leave (CR 601.2h).
poolsAfter :: ManaCost.ManaCost -> [ManaUnit.ManaUnit] -> [[ManaUnit.ManaUnit]]
poolsAfter cost pool = case Engine.Mana.plan [] ManaSpending.AsProduced 0 cost (Mana.MkMana pool) of
  Just (steps, _) -> Set.toList (Engine.Mana.leftovers [] steps pool)
  Nothing -> []

-- | Whether this pool pays for every payment under way beside `pays`'s sources
-- ('payability') less these, those being activated and those the rest of a
-- cost taps: each payment with those
-- inside it, out of the pool and what is activated for any of them, since a
-- mana ability's mana comes after its cost.
covers :: (ManaCost.ManaCost -> [ObjectId.ObjectId] -> [ManaUnit.ManaUnit] -> Bool) -> [Debt] -> [ObjectId.ObjectId] -> [ManaUnit.ManaUnit] -> Bool
covers pays owed without pool =
  let busy = fmap fst (Maybe.mapMaybe activating owed) <> foldMap spokenFor owed
      together inner = ManaCost.MkManaCost (foldMap (ManaCost.unwrap . price) inner)
      promised inner = foldMap snd (Maybe.mapMaybe activating inner)
   in Foldable.all (\inner -> pays (together inner) (ListUtils.nubOrd (busy <> without)) (pool <> promised inner)) (drop 1 (List.inits owed))

-- | The candidate among the 'sourcesNeeded' tapped at least loss; Nothing where
-- none is.
paymentSource :: PlayerId.PlayerId -> [Debt] -> NonEmpty.NonEmpty ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
paymentSource pid owed candidates gs = do
  needed <- sourcesNeeded pid owed (NonEmpty.toList candidates) gs
  Foldable.find (\source -> Foldable.elem source candidates) (reverse needed)

-- | A group of `pid`'s mana sources, none to spare, paying for every payment
-- under way ('covers'); Nothing where all of them don't. The sources are set
-- aside one at a time while the rest still pays (CR 601.2g): those not
-- `offered` first, then creatures, which could attack or block, then those
-- making the most types of mana. Setting a source aside claims it on the
-- tapping axis (CR 118.3), so one whose ability does not tap it is never
-- needed. Given in that order, the one best tapped first last.
sourcesNeeded :: PlayerId.PlayerId -> [Debt] -> [ObjectId.ObjectId] -> GameState.GameState -> Maybe [ObjectId.ObjectId]
sourcesNeeded pid owed offered gs =
  let (sources, pays) = payability pid gs
      board = Projection.projectAll gs
      paysWithout without = covers pays owed without (Mana.unwrap (Engine.Game.poolOf pid gs))
      creature source = maybe False (Set.member CardType.Creature . ProjectedCharacteristics.cardTypes) (Map.lookup source board)
      types source = Set.size (Set.fromList (fmap ManaUnit.manaType (Foldable.concatMap Production.yieldUnits (Production.manaOptionsOfGiven board source gs))))
      others = filter (\source -> Foldable.notElem source offered) sources
      spared = List.sortOn (\source -> Ord.Down (creature source, types source))
      every = spared others <> spared (reverse offered)
      aside = Foldable.foldl' (\kept source -> if paysWithout (source : kept) then source : kept else kept) [] every
   in if paysWithout [] then Just (filter (\source -> Foldable.notElem source aside) every) else Nothing

-- | `pid`'s mana sources, and whether a pool of this mana pays a cost beside
-- every source but these. One sweep of `gs`'s board answers every question
-- (Mana.canPayCommittingGiven).
payability :: PlayerId.PlayerId -> GameState.GameState -> ([ObjectId.ObjectId], ManaCost.ManaCost -> [ObjectId.ObjectId] -> [ManaUnit.ManaUnit] -> Bool)
payability pid gs =
  let board = Snapshot.whole gs
      swept = Engine.Mana.supplySourcesGiven Engine.Cost.manaActivations board pid
      clauses = Engine.Mana.costClausesFor ManaSpending.AsProduced (Engine.Mana.sourceClauses swept) pid (PaymentSubject.ForNeither Nothing ManaNarrowing.none) gs
      sources = Engine.Mana.manaSourcesGiven Set.empty Engine.Cost.manaActivations board pid
      tapped oid = Claim.MkClaim {Claim.axis = ClaimAxis.Tapping, Claim.pool = Set.singleton oid, Claim.count = 1, Claim.selection = Nothing}
      pays cost aside pool = Engine.Mana.canPayCommittingGiven (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced clauses swept pid mempty {Commitment.claims = fmap tapped aside} cost (Engine.Mana.setPool pid (Mana.MkMana pool) gs)
   in (sources, pays)
