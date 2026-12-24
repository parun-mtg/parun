{-# LANGUAGE Safe #-}

module Parun.Types.ManaNarrowing where

import qualified Data.Set as Set
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.XConfinement as XConfinement

-- | CR 601.2h / 602.2b: the mana a payment's own spend rule admits, resolved
-- from its Parun.Types.ManaSpecification -- the types (Nothing for any), and
-- the production tags every mana must carry (CR 106.3). Throne of Eldraine's
-- chosen colour narrows the first, Security Rhox's Treasures the second.
--
-- Asked of the mana before CR 106.6's restrictions on the mana itself
-- (Parun.Engine.Mana.subjectAllows).
--
-- The announced cost narrows nothing: it is the one fact about the payment's
-- cost that Parun.Engine.Cost.substituteX erases, carried beside the narrowing
-- because every road asking CR 106.6's question already carries this record.
--
-- Nor does the X confinement: it narrows the mana X takes and no other, so
-- Parun.Engine.Cost.confineX lays it on the total cost.
data ManaNarrowing = MkManaNarrowing
  { types :: Maybe (Set.Set ManaType.ManaType),
    tags :: Set.Set ProductionTag.ProductionTag,
    -- | CR 107.3 / 601.2b: the mana cost as announced, its {X} still a symbol,
    -- which Rosheen Meanderer's "costs that contain {X}" reads once the cost
    -- paid has none left (Parun.Engine.Mana.admitsUnder).
    announcedCost :: ManaCost.ManaCost,
    -- | CR 601.2h / 602.2b: the mana an activation's X admits
    -- (Parun.Types.ActivationRestriction.SpendOnlyOnX), Nothing for any.
    onX :: Maybe XConfinement.XConfinement
  }
  deriving (Eq, Ord, Show)

-- | A narrowing admitting every mana.
none :: ManaNarrowing
none = MkManaNarrowing Nothing Set.empty (ManaCost.MkManaCost []) Nothing
