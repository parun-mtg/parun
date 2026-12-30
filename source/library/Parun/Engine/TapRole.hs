{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- CR 508.1f / 508.1j: what a payment loses as attackers become tapped, told
-- creature by creature. Parun.Engine.Combat's searches for a declaration a
-- player can pay for ask it which creatures they need not tell apart.
module Parun.Engine.TapRole where

import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Monoid as Monoid
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Interchangeable as Interchangeable
import qualified Parun.Engine.Interchangeable.Mentions as Mentions
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.Stored as Stored
import qualified Parun.Types.Activations as Activations
import qualified Parun.Types.ActiveObjectProhibition as ActiveObjectProhibition
import qualified Parun.Types.ActivePlayerEffect as ActivePlayerEffect
import qualified Parun.Types.ActiveRuleWaiver as ActiveRuleWaiver
import qualified Parun.Types.Claim as Claim
import qualified Parun.Types.ClaimAxis as ClaimAxis
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CounterClaim as CounterClaim
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.StoredKind as StoredKind
import qualified Parun.Types.Zone as Zone

-- | What tapping each of these creatures takes from a payment of `tolls`:
-- nothing (Right []), what its own plain mana ability adds before and after
-- (Mana.sourcePlain), or what only it and those interchangeable with it could
-- (Left the first of them). `after` is `before` with them all tapped. Two whose
-- answers are equal can trade places in any declaration without changing
-- whether its costs of these kinds can be paid.
--
-- Sound where no text a payment reads asks whether a permanent is tapped or
-- declared (readsStatus): a creature's being tapped is then seen only by a cost
-- that taps or untaps it. A plain source adds the same whichever of its kind is
-- used, unless something else in the payment could take one.
--
-- Unprinted: a cost that taps one permanent and untaps another, payable on
-- neither board.
tapRoles :: [ObjectId.ObjectId] -> [(PlayerId.PlayerId, ObjectId.ObjectId, Cost.Type.Cost Keyword.Keyword)] -> GameState.GameState -> GameState.GameState -> ObjectId.ObjectId -> Either ObjectId.ObjectId [Maybe [(Mana.Supply, Natural.Natural)]]
tapRoles candidates tolls before after =
  let payers = ListUtils.nubOrd (Maybe.mapMaybe (\oid -> Projection.controllerOf oid before) candidates)
      boards = fmap (\board -> (board, fmap (\pid -> Cost.midPaymentSources pid board) payers)) [before, after]
      sources = Foldable.concatMap snd boards
      makes = Set.fromList (Foldable.concatMap Mana.sourceIds sources)
      -- What each source, or a toll, takes besides itself.
      taking = do
        from <- sources
        (source, routes) <- zip (Mana.sourceIds from) (Mana.sourceRoutes from)
        (activations, _, _, own) <- routes
        each <- [activations, own]
        fmap (fmap (Set.delete source)) (claimed (Activations.claims each) (Activations.takes each))
      tolled = do
        (board, _) <- boards
        (pid, source, cost) <- tolls
        let components = Cost.Type.components cost
        claimed (Cost.paymentClaimsOf (Snapshot.each board) Map.empty pid source components) (Cost.counterClaimsOf Map.empty pid source components board)
      claimed claims counters =
        fmap (\claim -> (Foldable.elem (Claim.axis claim) [ClaimAxis.Tapping, ClaimAxis.Untapping], Claim.pool claim)) claims
          <> fmap (\claim -> (False, Set.map fst (Map.keysSet (CounterClaim.carried claim)))) counters
      turning = Set.unions (fmap snd (filter fst (taking <> tolled)))
      taken = Set.unions (fmap snd (taking <> tolled))
      plainly oid = fmap (\(_, from) -> Foldable.asum (fmap (Map.lookup oid . Mana.sourcePlain) from)) boards
      sourced oid = fmap (\(_, from) -> Foldable.any (Foldable.elem oid . Mana.sourceIds) from) boards
      told = readsStatus (Set.fromList candidates) before
      twins = Interchangeable.objectsAmong (Projection.projectAll before) before candidates
      representative oid = Maybe.fromMaybe oid (Foldable.find (twins oid) candidates)
   in \oid ->
        if told || Set.member oid turning
          then Left (representative oid)
          else
            if Set.notMember oid makes
              then Right []
              else
                if Set.notMember oid taken && fmap Maybe.isJust (plainly oid) == sourced oid
                  then Right (plainly oid)
                  else Left (representative oid)

-- Does any text that could bear on paying a cost ask whether a permanent is
-- tapped (CR 110.5) or was declared as an attacker: a static ability, a
-- replacement, a mana ability, or a stored effect of one of those kinds? One
-- that asks it only of its own source counts where that is one of `changing`,
-- the permanents whose answer may change. Every object outside a library is
-- read, whether or not its abilities function there, which can only answer True
-- too often.
readsStatus :: Set.Set ObjectId.ObjectId -> GameState.GameState -> Bool
readsStatus changing gs =
  let (board, off) = Projection.projectBoard gs
      asleep oid = fmap Object.zone (Map.lookup oid (GameState.objects gs)) == Just Zone.Library
      rows :: StoredKind.StoredKind r -> r -> Monoid.Any
      rows kind row = case kind of
        StoredKind.Continuous -> Mentions.affectedNames asking (ContinuousEffect.affected row) <> Mentions.modificationNames asking granted (ContinuousEffect.modification row) <> Mentions.expiryNames asking (ContinuousEffect.expiry row)
        StoredKind.Copy -> mempty
        StoredKind.PlayerEffect -> Mentions.playerEffectNames asking (ActivePlayerEffect.effect row) <> Mentions.expiryNames asking (ActivePlayerEffect.expiry row)
        StoredKind.BlockRequirement -> mempty
        StoredKind.AttackRequirement -> mempty
        StoredKind.ObjectProhibition -> case ActiveObjectProhibition.affected row of
          RestrictedCreatures.Named _ -> mempty
          RestrictedCreatures.Matching criterion -> Mentions.filterNames asking criterion
        StoredKind.AttackProhibition -> mempty
        StoredKind.Evasion -> mempty
        StoredKind.RuleWaiver -> Mentions.filterNames asking (ActiveRuleWaiver.affected row) <> foldMap (Mentions.conditionNames asking) (ActiveRuleWaiver.while row)
        StoredKind.IgnoredAbility -> mempty
        StoredKind.Replacement -> Mentions.activeReplacementNames asking row
        StoredKind.DelayedTrigger -> mempty
        StoredKind.LaterPayment -> mempty
        StoredKind.CopyCast -> mempty
        StoredKind.PendingPreventionRider -> mempty
        StoredKind.PendingReplacementEffect -> mempty
        StoredKind.PendingSkipEffect -> mempty
        StoredKind.PendingEntryEffect -> mempty
      -- A stored effect's source, or what an ability is lent to, may be any
      -- object.
      asking = Mentions.readsStatus True
      granted = Mentions.grantedAbilityNames asking (const mempty)
      text oid = textOf (Mentions.readsStatus (Set.member oid changing))
      textOf reading pc =
        foldMap (Mentions.staticAbilityNames reading granted) (PC.staticAbilities pc <> fmap snd (PC.grantedStaticAbilities pc) <> PC.storedStaticAbilities pc)
          <> foldMap (Mentions.playerStaticAbilityNames reading) (PC.playerAbilities pc <> fmap snd (PC.grantedPlayerAbilities pc))
          <> foldMap (Mentions.ruleAbilitiesNames reading) [PC.ruleAbilities pc, PC.grantedRuleAbilities pc, PC.storedRuleAbilities pc]
          <> foldMap (Mentions.characteristicPTNames reading) (PC.characteristicPT pc)
          <> foldMap (Mentions.printedReplacementNames reading (const mempty) granted (Mentions.effectNames reading (const mempty) granted)) (PC.replacementEffects pc)
          <> foldMap (Mentions.activatedAbilityNames reading (const mempty) granted) (filter ManaAbility.isManaAbility (PC.activatedAbilities pc))
          <> foldMap (Mentions.triggeredAbilityNames reading (const mempty) granted) (filter ManaAbility.mayBeTriggeredManaAbility (PC.triggeredAbilities pc))
   in Monoid.getAny
        ( Map.foldMapWithKey text board
            <> Map.foldMapWithKey text (Map.filterWithKey (\oid _ -> not (asleep oid)) off)
            <> Stored.foldRows rows (GameState.stored gs)
        )
