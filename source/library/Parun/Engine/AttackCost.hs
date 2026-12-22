{-# LANGUAGE Safe #-}

-- CR 508.1c / 508.1h / 613.11: the continuous effects that make ATTACKING COST
-- something. One of the modules on the axis CR 613.11 reaches past the layer
-- system (alongside Parun.Engine.PlayerEffect, Parun.Engine.BlockRequirement,
-- Parun.Engine.AttackRequirement and Parun.Engine.CombatRestriction). None is a
-- layer, and no layer of Parun.Engine.Projection rewrites them.
--
-- This module's question is wider than its siblings' by its second argument,
-- which comes from the card read through CR 508.1b's announcement -- Ghostly
-- Prison says "attacking YOU", Sphere of Safety "attacking you or planeswalkers
-- you control" -- rather than from any rule about costs.
--
-- Parun.Engine.Combat asks this module for COSTS and never learns which card
-- wrote one -- each cost is tagged with the PERMANENT it is printed on, or the
-- object whose resolution installed it (costsOn below), which is an id and not
-- an identity: Combat pays what the tag names and never reads its text.
module Parun.Engine.AttackCost where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.AttackCostScope as AttackCostScope
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PerCreature as PerCreature
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.RuleAbilities as RuleAbilities

-- CR 508.1h read for ONE announced attack: what must this creature's controller
-- pay for it to attack THAT target? One entry per printed cost in force,
-- unpooled, because CR 508.1h is what totals them.
--
-- The TARGET is an argument rather than derived from the combat record, because
-- CR 508.1b's announcement is step (b) and the total cost is step (h). Combat
-- asks this of a declaration not yet written to the record, and again of a
-- target no creature has been assigned to -- Combat.attackCeilingGiven applies CR
-- 508.1d's cost clause per (creature, target) pair, so it asks about
-- announcements nobody has made.
--
-- The "you" -- where the printing has one -- is the source's controller (CR
-- 109.5), or the player a stored row applies to, asked of the TARGET rather than of the defending player. WHICH announcements that covers is the card's
-- own Parun.Types.AttackCostScope: Ghostly Prison's ruling is that a creature
-- that can't attack you can still attack a planeswalker you control, so under
-- the narrow arm an AttackTarget.OfPlaneswalker is untaxed even when the
-- planeswalker's controller holds the Prison, while Sphere of Safety's "or
-- planeswalkers you control" (CR 306.6) taxes exactly that attack. The direction
-- matters as much as the exemption under both arms: a Prison its own controller
-- is attacking WITH taxes nothing.
--
-- AttackTarget.OfBattle is untaxed under both PROTECTING arms, and that is a rule
-- rather than an omission: attacking a battle someone protects is not attacking
-- that player at all (CR 310.9b). Under EveryAttack it is taxed like any other
-- announcement, Oppressive Rays' sentence naming no player to be protected.
--
-- Each share is TAGGED with the permanent that printed it, and that pairing is
-- the answer to "what object is a cost to attack on?". CR 508.1h adds several
-- printed costs into one total, so the total itself is on no object at all;
-- each PART is on the permanent whose text states it, which is what a component
-- naming "this" (Parun.Types.CostComponent's SacrificeThis, TapThis) would have
-- to mean, and what a criterion's `Not IsSource` frames. Parun.Engine.Cost.payToll
-- is what keeps the tags apart while adding the mana halves together.
--
-- Empty for the board almost every game is played on: the battlefield walk
-- stops at `Face.attackCosts face` for every permanent that prints none, so no
-- projection is forced (#200).
costsOn :: ObjectId.ObjectId -> AttackTarget.AttackTarget -> GameState.GameState -> [(ObjectId.ObjectId, Cost.Cost Keyword.Keyword)]
costsOn attacker target gs =
  let -- Hoisted out of the walk as CombatRestriction.restricted hoists them, and
      -- both unforced until some permanent actually declares a cost.
      setEffs = Projection.setLandSubtypeEffects gs
      removed = Projection.abilityRemoval gs
      -- CR 613.11 puts these effects after every layer, so the subject set is
      -- read against the FULL projection rather than a partial one.
      view = Projection.project attacker gs
      grants = Projection.controlGrants gs
      -- CR 613.1f: what a stored grant gave the permanent, whose gates
      -- Projection.grantedRuleAbilities has asked already, with no CR 612.1
      -- word swap (CR 612.3) -- CombatRestriction.gathered's reading.
      grantedRules = Projection.grantedRuleAbilities gs
      fromGrant source = Foldable.concatMap (fromCost source) (RuleAbilities.attackCosts (grantedRules source))
      fromPermanent source = case RuleAbilities.attackCosts (Projection.ruleAbilitiesOf source gs) of
        -- Every permanent in almost every game.
        [] -> []
        costs ->
          -- The same two ability losses CombatRestriction.restricted asks
          -- about: CR 305.7's basic-land subtype set, and CR 604.2 against a
          -- CR 613.1f layer-6 removal. CR 613.11 / 601.2f put this after every
          -- layer, which is why the CR 305.7 gate is liveAfterLayers rather
          -- than liveGiven -- the same reason `view` above is the full
          -- projection.
          if (Foldable.null setEffs || Projection.liveAfterLayers setEffs source gs)
            && not (removed source)
            then
              -- CR 612.1 over the source's own text, CombatRestriction.gathered's
              -- reading: the swap is the source's, as the cost is printed there.
              let changes = Projection.readerTextChanges source gs
               in Foldable.concatMap (fromCost source) (if Foldable.null changes then costs else fmap (Projection.rewriteAttackCost changes) costs)
            else []
      -- CR 508.1b's announcement judged against the protected player. The
      -- wide arm asks the same question of the planeswalker's controller, which
      -- is CR 306.6's separate thing to attack rather than a second player: the
      -- guard is deliberately `Just c ==` on a controller that must EXIST, since
      -- two Nothings would otherwise tax an attack on a planeswalker nobody
      -- controls.
      --
      -- EveryAttack is the arm that reads NEITHER the target nor the controller:
      -- Oppressive Rays taxes the creature and not a player, so it covers an
      -- attack on a battle (CR 310.9b) as readily as one on its own controller.
      -- Ordered ahead of the controller lookup for that reason -- a taxing
      -- permanent nobody controls would otherwise stop taxing.
      protects protected ac = case AttackCost.scope ac of
        AttackCostScope.EveryAttack -> True
        AttackCostScope.Controller -> case protected of
          Nothing -> False
          Just owner -> target == AttackTarget.OfPlayer owner
        AttackCostScope.ControllerAndPlaneswalkers -> case protected of
          Nothing -> False
          Just owner -> case target of
            AttackTarget.OfPlayer pid -> pid == owner
            AttackTarget.OfPlaneswalker pw -> Projection.controllerOf pw gs == Just owner
            AttackTarget.OfBattle _ -> False
      -- CR 508.1h reads the share LIVE, here, from the board the caller handed
      -- this function; the lock-in belongs to Parun.Engine.Combat.declareAttackers,
      -- which binds totalCost's answer once. CR 109.5's "you" for the count is
      -- the cost's own (fromCostOver), and the source is the taxing object so
      -- that a Filter.IsSource written inside the count names it.
      --
      -- The taxed creature is bound under Binding.attackingCreature, so a count
      -- of "that creature"'s own counters aims there through AgainstSlot (Nils,
      -- Discipline Enforcer); the bare object stays the source, Myr Prototype's
      -- "on it".
      --
      -- An unanswerable count contributes no symbols rather than blocking the
      -- attack -- the honest reading, since a Quantity that cannot say how many
      -- has not said "many". No printed counted share can reach it: every one
      -- counts permanents in a zone or counters on a permanent, which always
      -- answers.
      shareOf you source ac = case AttackCost.perAttacker ac of
        PerCreature.Fixed cost -> [cost]
        PerCreature.Counted quantity ->
          let framed = Projection.sourceContext gs you source
              context = framed {Filter.slotObjects = Map.insert Binding.attackingCreature (Set.singleton attacker) (Filter.slotObjects framed)}
              generic n = Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic (Integer.toNaturalSaturating n)])) []
           in Maybe.maybeToList (fmap generic (Quantity.evaluate (Projection.fullView gs) context gs source quantity))
      -- CR 611.3a: an "as long as" is asked live, once per cost, with CR
      -- 109.5's "you" the cost's own.
      inForce you source ac = case AttackCost.while ac of
        Nothing -> True
        Just condition ->
          Condition.holds
            (Projection.fullView gs)
            (Projection.sourceContext gs you source)
            gs
            source
            condition
      fromCost source = let owner = Projection.controllerOf source gs in fromCostOver owner owner source
      -- `protected` is whom the scope protects, `you` CR 109.5's "you" of the
      -- cost's own words. A printed cost's are both its permanent's controller.
      fromCostOver protected you source ac =
        if inForce you source ac
          && protects protected ac
          && Projection.affectsFramed (\context -> context {Filter.perspective = you}) grants (Projection.fullViewGiven Map.empty grants gs) source attacker (AttackCost.subject ac) view gs
          then fmap ((,) source) (shareOf you source ac)
          else []
      -- CR 611.2a: a cost a resolution installed over a player (Forbidding
      -- Spirit's "until your next turn"), which protects that player and
      -- outlives the object that resolved. Its "you" is the row's controller,
      -- since that object may have left the battlefield; its tag is that object.
      --
      -- An EveryAttack row (War Tax) protects nobody, so it is read over the
      -- one player it charges, the attacker's controller (CR 508.1h), and
      -- counted once per row rather than once per player it applies to.
      payer = Projection.controllerOf attacker gs
      fromRows pid =
        Foldable.concatMap
          (\(row, ac) -> foldMap (\source -> fromCostOver (Just pid) (RowSource.controller row) source ac) (RowSource.object row))
          (filter (readOver pid . AttackCost.scope . snd) (Maybe.mapMaybe (traverse (either Just (const Nothing))) (PlayerEffect.combatCostsOver pid gs)))
      readOver pid scope = (scope == AttackCostScope.EveryAttack) == (payer == Just pid)
   in Foldable.concatMap (\source -> fromPermanent source <> fromGrant source) (Set.toList (GameState.battlefield gs))
        <> Foldable.concatMap fromRows (Map.keys (GameState.players gs))

-- CR 508.1h: every printed cost in force on every announced attack, determined
-- together. Ghostly Prison's "{2} for each creature" is performed rather than
-- restated -- the multiplication is the fold, so three taxed attackers owe three
-- shares.
--
-- A LIST and not one added-up cost, which is CR 508.1h read past its mana half:
-- adding {2} to {2} is {4}, and adding "sacrifice a land" to "sacrifice a land"
-- is two sacrifices that keep the permanents that demanded them. The adding is
-- Parun.Engine.Cost.payToll's, which pools the mana so CR 508.1i opens ONE window
-- and pays each non-mana half against its own tag.
--
-- CR 508.1h then locks the total in, which is the CALLER's to honour and cannot
-- be honoured here: this is a pure function of a game state.
-- Combat.declareAttackers calls it once, binds the result, and pays THAT.
totalCost :: Map.Map ObjectId.ObjectId AttackTarget.AttackTarget -> GameState.GameState -> [(ObjectId.ObjectId, Cost.Cost Keyword.Keyword)]
totalCost declaration gs =
  Foldable.concatMap (\(oid, target) -> costsOn oid target gs) (Map.toList declaration)
