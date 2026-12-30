{-# LANGUAGE Safe #-}

module Parun.Types.ActivatedAbility where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.DefinedX as DefinedX
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.Quantity as Quantity

-- | CR 602.1 / 700.2 / 602.2b: "[cost]: [effect]", modal-capable.
-- Action.Activate carries the value, never an index. Parametric in `card`
-- because a concrete Modal Card would cycle with Card.
data ActivatedAbility card ability = MkActivatedAbility
  { cost :: Cost.Cost Keyword.Keyword,
    -- | CR 602.2b through CR 601.2b: the choices inside its cost, settled as the cost is announced.
    costChoices :: [CostChoice.CostChoice],
    -- | CR 101.1: its own words' ceilings on its X (CR 602.2b); Face.maximumX is a spell's.
    maximumX :: [Quantity.Quantity],
    -- | CR 107.3c: the X its own text defines, evaluated once at CR 601.2b; Nothing if chosen.
    definedX :: Maybe DefinedX.DefinedX,
    modal :: Modal.Modal card ability,
    -- | CR 602.5: the clauses of its "activate only ..." rider, ALL of which must hold.
    restrictions :: [ActivationRestriction.ActivationRestriction],
    -- | CR 602.1b: who may activate this ability, CR 602.2's default unless it says otherwise.
    activator :: Activator.Activator,
    -- | CR 611.3a: the clause of the static ability that gives the object this one, or Nothing.
    --
    -- Re-asked on every read, AFTER the layer fold
    -- (Parun.Engine.Projection.abilitiesGiven), at the caller's own layer
    -- depth; of a card in a graveyard too (CR 113.6m, CR 702.178b).
    condition :: Maybe Condition.Condition,
    -- | Its name for the card's other clauses; abilities can share one, and a removal takes all.
    name :: Maybe AbilityName.AbilityName,
    -- | CR 702: the keyword whose rules this is under, by ORIGIN and not wording, or Nothing.
    --
    -- Two writers: Parun.Engine.Keyword's minters, for an ability a keyword
    -- STATES (CR 702.6a), and the card, for a keyword that ADDS RULES to one it
    -- prints (CR 702.177a). Parun.Engine.Keyword.addsRulesToPrintedAbility is
    -- the line (Parun.CardSpec's "no card claims a keyword minted",
    -- Parun.ActivateSpec's "a printed twin of
    -- rule 702.6a's ability").
    keyword :: Maybe Keyword.Keyword,
    -- | CR 113.6g: whether an effect may copy this ability once it is on the stack.
    copyability :: Copyability.Copyability,
    -- | CR 115.10a / 602.2b: the player chosen before X and targets, who is not a target.
    chosenPlayer :: Maybe PlayerSlot.PlayerSlot
  }
  deriving (Eq, Ord, Show)
