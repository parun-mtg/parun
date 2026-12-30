{-# LANGUAGE Safe #-}

module Parun.Types.ManaUnit where

import qualified Data.Set as Set
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaRider as ManaRider
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SpendTrigger as SpendTrigger

-- | One unit of mana in a pool.
--
-- Parun.Types.ProductionTag is the CLOSED half: observable facts about the
-- production event that the engine determines with no card knowledge. The
-- RESTRICTION is the OPEN half: a predicate over the object being paid for,
-- evaluated through the one generic matcher (Parun.Engine.Filter.matches).
-- Parun.Types.ManaRetention is a DURATION something must end (CR 514.2, CR
-- 500.5a), from the wording of the effect that added the mana.
--
-- No source ObjectId but `producer`'s narrow one: mana outlives its source,
-- and CR 400.7 mints a fresh id on every zone change. What a CR 106.6
-- restriction asks about the source is instead a VALUE stamped at production,
-- by both producers: Parun.Engine.Production.manaOptionsOfGiven for a mana
-- ability paid inline (CR 605.3b), and Parun.Engine.Resolve.Arms.Damage.addMana
-- for one that resolves (CR 605.4a, 605.5a). CR 106.13's transfer stamps
-- nothing: it moves whole units between pools (Parun.Engine.Mana.moveMana).
data ManaUnit = MkManaUnit
  { manaType :: ManaType.ManaType,
    tags :: Set.Set ProductionTag.ProductionTag,
    -- | CR 106.4: whether the player loses this mana as a step or phase ends.
    -- Read off the ADDITION (Parun.Types.ManaAddition) rather than off the
    -- source, and by BOTH producers -- Parun.Engine.Production.manaOptionsOfGiven for
    -- a mana ability paid inline (Synthetic Lasting Spring) and
    -- Parun.Engine.Resolve.Arms.Damage.addMana for one that resolves off the
    -- stack (Shizuko, Caller of Autumn).
    retention :: ManaRetention.ManaRetention,
    -- | CR 106.6: every restriction spending this mana must satisfy, empty for
    -- mana that may be spent on anything. Parun.Engine.Mana.admitsUnder asks
    -- all of them against the payment's subject.
    --
    -- Stamped off the ADDITION (Parun.Types.ManaAddition; CR 106.6a) by BOTH
    -- producers: Parun.Engine.Production.manaOptionsOfGiven for a mana ability
    -- paid inline (Mishra's Workshop) and
    -- Parun.Engine.Resolve.Arms.Damage.addMana for one that resolves off the
    -- stack (Geosurge). A grant the mana was taken under adds its own (Piracy,
    -- Parun.Engine.Mana.restrictUnit).
    --
    -- A SET, not one field per origin: units under equal restrictions are one
    -- option (data/scenarios' "CR 106.6 a Leyline Immersion unit and a Piracy
    -- unit are one option to spend").
    restrictions :: Set.Set ManaRestriction.ManaRestriction,
    -- | CR 106.6's second shape: what this mana DOES to the spell it is spent
    -- on, or Nothing. @Just r@ names the objects the clause is about and
    -- what happens to one (Parun.Types.ManaRider). Stamped by both producers
    -- off the ADDITION (CR 106.6a).
    --
    -- READ off the spent units (CR 400.7d, Parun.Types.Object.manaSpent) by
    -- Parun.Engine.ManaRider, and deliberately NOT by
    -- Parun.Engine.Mana.admitsUnder: that would turn an unconditional rider
    -- into an unconditional restriction.
    rider :: Maybe ManaRider.ManaRider,
    -- | CR 106.6's third shape: the delayed triggered ability (CR 603.7a) this
    -- mana's production created, which triggers when the mana is spent to
    -- cast a spell its filter matches (Pyromancer's Goggles) or to activate
    -- an ability (Sunken Palace). Stamped by both producers off the
    -- ADDITION's Parun.Types.WhenSpent, and read off the spent units by
    -- Parun.Engine.Cost.armSpendTriggers.
    spendTrigger :: Maybe SpendTrigger.SpendTrigger,
    -- | CR 607.2d: what this mana's SOURCE had chosen as it entered (CR
    -- 614.1c), so that a CR 106.6 restriction can read it (Pillar of
    -- Origins, Throne of Eldraine). Nothing for mana from a source that is
    -- gone, which reads as nothing chosen, and for mana whose restriction
    -- reads no choice.
    --
    -- BAKED in at production by both producers and not looked up: the source
    -- may have left the battlefield by the time the mana is spent.
    sourceChoices :: Maybe SourceChoices.SourceChoices,
    -- | CR 607.2a: the last card exiled with this mana's SOURCE when the mana
    -- was produced, for Filter.IsLastExiledWithSource (Ice Cauldron).
    -- Nothing for mana whose restriction doesn't ask. Stamped by both
    -- producers off Parun.Engine.Production.lastExiledWith.
    --
    -- Once the card leaves exile it is a new object (CR 400.7) the mana no
    -- longer names, but for the cast itself: Parun.Engine.Cast.followIntoPools
    -- renames the card to the spell it becomes (CR 601.2a).
    sourceLastExiled :: Maybe ObjectId.ObjectId,
    -- | CR 106.3: the object that produced this mana, for
    -- Filter.PaidWithManaFromSource (Tecutlan, the Searing Rift). Stamped by
    -- both producers off Parun.Engine.Production.producerOf.
    --
    -- Nothing unless, as the mana is made, the producer's projection or any
    -- object's copiable values (a later copy effect's, CR 707.2) hold an
    -- ability asking that question, so a plain unit stays equal to every other
    -- of its type and CR 601.2h's choice of which to spend is asked only where
    -- it is observable. The id dangles by design (CR 400.7).
    producer :: Maybe ObjectId.ObjectId,
    -- | CR 105.4 / 109.5: somebody other than the activator is still to choose
    -- this mana's color (Parun.Engine.Production.undecided), `manaType` holding
    -- the place. Only mana being offered; a pool's is always settled.
    undecided :: Bool
  }
  deriving (Eq, Ord, Show)

-- | One unit of a type with nothing else said of it.
plain :: ManaType.ManaType -> ManaUnit
plain t =
  MkManaUnit
    { manaType = t,
      tags = Set.empty,
      retention = ManaRetention.Ordinary,
      restrictions = Set.empty,
      rider = Nothing,
      spendTrigger = Nothing,
      sourceChoices = Nothing,
      sourceLastExiled = Nothing,
      producer = Nothing,
      undecided = False
    }
