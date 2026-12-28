{-# LANGUAGE Safe #-}

module Parun.Types.ActivationProhibition where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Keyword as Keyword

-- | CR 602.5 / CR 101.2: one printed ACTIVATION PROHIBITION -- an effect saying
-- an object's "activated abilities can't be activated". Arrest and Volrath's
-- Curse state it of every one of them; Realmbreaker's Grasp states it of every
-- one but a mana ability.
--
-- A printed static carrier alongside Parun.Types.StaticAbility,
-- Parun.Types.PlayerStaticAbility, Parun.Types.CombatRestriction,
-- Parun.Types.ObjectRestriction and its siblings.
-- Parun.Types.BlockRequirement's header argues why neither of the first two can
-- hold one, and every step of that argument holds here unchanged: CR 613.1's
-- layers compute an OBJECT's characteristics and "can't be activated" is not
-- one of them, and a PlayerScope names PLAYERS where this names a permanent.
--
-- NOT a Parun.Types.Modification, for the reason
-- Parun.Types.ObjectRestriction states at length: CR 613.11 puts a continuous
-- effect that "affects game rules rather than objects" outside the layer
-- system, CR 101.2a holds rule 101.2 clear of adding abilities to objects
-- and removing them, and no layer of Parun.Engine.Projection rewrites them. Losing the ability and
-- being unable to activate it are observably different -- an ability nothing
-- removed still triggers Parun.Types.Filter's keyword reads and still answers
-- Tsabo's Web -- so a layer-6 removal would be the wrong reading rather than a
-- cheaper one.
--
-- The PLAYER-scoped sentence is not this type. Sen Triplets' "your opponents
-- can't ... activate abilities" names players and reaches
-- Parun.Types.PlayerEffect's CantActivateAbilities; CR 701.35a's detain names one
-- permanent a resolution already chose, and rides that permanent as
-- Object.detainedUntil. This is the printed sentence AIMED AT AN OBJECT, which
-- neither of those can say.
--
-- The STORED counterpart -- a prohibition a resolution puts on a permanent for a
-- duration, Deadlock Trap's "this turn" -- is Parun.Types.Prohibit and the
-- Parun.Types.ActiveObjectProhibition rows it leaves; both roads meet at
-- Parun.Engine.ActivationProhibition.cantActivateGiven.
--
-- Gathered LIVE from the battlefield on every activation window and never
-- captured, the posture every sibling carrier takes: an Arrest that left the
-- battlefield lifts its prohibition with nothing to unwind.
--
-- Open-half card data, classified rather than identified:
-- Parun.Engine.ActivationProhibition is the only module that may read this type,
-- and it answers a Bool about one object and one ability's facts.
data ActivationProhibition = MkActivationProhibition
  { -- | Whose activated abilities can't be activated. An Affected, not a bare
    -- ObjectId, so the set is re-derived at every window -- the field name every
    -- sibling restriction spells, and for its reason: it names the RESTRICTED
    -- objects, never something they act on.
    affected :: Affected.Affected,
    -- | Which of the object's activated abilities it reaches (CR 605.1a's kind,
    -- CR 107.5's {T}): Realmbreaker's Grasp's "unless they're mana abilities",
    -- Serra Bestiary's "with {T} in their costs". Every one for Arrest.
    criteria :: ActivationCriteria.ActivationCriteria Keyword.Keyword,
    -- | CR 116.2d: the name this face gives the ability stating the
    -- prohibition, so that face's own SpecialAction.IgnoreThisUntilEndOfTurn
    -- can say WHICH effect a payment ignores. Parun.Types.AffectedUnless.name on
    -- the combat carrier and Parun.Types.PlayerStaticAbility.name on the player
    -- axis, with the same meaning and the same dataflow lint.
    --
    -- Nothing for Arrest and Realmbreaker's Grasp, which grant no such
    -- permission. Volrath's Curse names this row and its two combat
    -- restrictions alike, one sentence declaring all three. A CR 613.1f
    -- Modification.LoseNamedAbility reads it too.
    name :: Maybe AbilityName.AbilityName
  }
  deriving (Eq, Ord, Show)
