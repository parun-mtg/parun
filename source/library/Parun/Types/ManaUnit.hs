{-# LANGUAGE Safe #-}

module Parun.Types.ManaUnit where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaRider as ManaRider
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SpendTrigger as SpendTrigger

-- | One unit of mana in a pool. What is asked of its source is stamped at
-- production, since mana outlives its source and CR 400.7 mints a fresh id on
-- every zone change.
--
-- Both producers must stamp every field:
-- Parun.Engine.Production.manaOptionsOfGiven for a mana ability paid inline
-- (CR 605.3b), and Parun.Engine.Resolve.Arms.Damage.addMana for one that
-- resolves (CR 605.4a, 605.5a). One tag waits for the whole ability
-- (Parun.Engine.Mana.producing). CR 106.13's transfer moves whole units
-- (Parun.Engine.Mana.moveMana).
data ManaUnit = MkManaUnit
  { manaType :: ManaType.ManaType,
    tags :: Set.Set ProductionTag.ProductionTag,
    -- | CR 106.4: whether the player loses this mana as a step or phase ends.
    retention :: ManaRetention.ManaRetention,
    -- | CR 106.6: every restriction spending this mana must satisfy, empty for no restriction.
    --
    -- (data/scenarios/mana/cr-106-6-a-leyline-immersion-unit-and-a-piracy-unit-are-one-option-to-spend.json)
    restrictions :: Set.Set ManaRestriction.ManaRestriction,
    -- | CR 106.6: what this mana does to the spell or ability it is spent on.
    --
    -- Never read by Parun.Engine.Mana.admitsUnder, which would turn a rider
    -- into a restriction.
    rider :: Maybe ManaRider.ManaRider,
    -- | CR 106.6: the delayed trigger (CR 603.7a) this mana's production created, if any.
    spendTrigger :: Maybe SpendTrigger.SpendTrigger,
    -- | CR 607.2d: the source's choices; Nothing if no restriction reads them or it was gone.
    --
    -- Baked in at production: the source may have left the battlefield by the
    -- time the mana is spent.
    sourceChoices :: Maybe SourceChoices.SourceChoices,
    -- | CR 607.2a: the last card exiled with the source at production, if a restriction asks.
    --
    -- A cast from exile renames it to the spell the card becomes
    -- (Parun.Engine.Cast.followIntoPools, CR 601.2a).
    sourceLastExiled :: Maybe ObjectId.ObjectId,
    -- | CR 106.6: its source's watermark at production, if a restriction asks and it had one.
    sourceWatermark :: Maybe Text.Text,
    -- | CR 106.3: the object that produced this mana, which may be gone (CR 400.7).
    --
    -- Nothing unless some ability asks: a plain unit must stay equal to every
    -- other of its type, or CR 601.2h's choice among them is asked for nothing.
    producer :: Maybe ObjectId.ObjectId,
    -- | CR 105.4 / 109.5: another player is still to choose this color, `manaType` a placeholder.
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
      sourceWatermark = Nothing,
      producer = Nothing,
      undecided = False
    }
