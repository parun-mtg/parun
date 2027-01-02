{-# LANGUAGE Safe #-}

module Parun.Types.ManaNarrowing where

import qualified Data.Set as Set
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.XConfinement as XConfinement

-- | CR 601.2h / 602.2b: the mana a payment's own spend rule admits: its types
-- (Nothing for any), and the production tags every mana must carry (CR 106.3).
--
-- `announcedCost`, `makesTokens` and `resolving` narrow nothing, and `onX` only the mana X takes
-- (Parun.Engine.Cost.confineX).
data ManaNarrowing = MkManaNarrowing
  { types :: Maybe (Set.Set ManaType.ManaType),
    tags :: Set.Set ProductionTag.ProductionTag,
    -- | CR 107.3 / 601.2b: the mana cost as announced, {X} still a symbol, unlike the cost paid.
    announcedCost :: ManaCost.ManaCost,
    -- | CR 601.2h / 602.2b: the mana an activation's X admits, Nothing for any.
    onX :: Maybe XConfinement.XConfinement,
    -- | CR 111.1: whether the spell or ability paid for could create a token (Parun.Engine.TokenMaking).
    --
    -- Unprinted: a mana ability costing mana and making a token, which says
    -- False. Parun.CardSpec's "CR 106.6 no card writes a mana ability that costs
    -- mana and makes a token" keeps it out of card data.
    makesTokens :: Bool,
    -- | CR 118.12: the source of what is resolving as the cost is paid; Nothing off a resolution.
    resolving :: Maybe ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)

-- | A narrowing admitting every mana.
none :: ManaNarrowing
none = MkManaNarrowing Nothing Set.empty (ManaCost.MkManaCost []) Nothing False Nothing

-- | One admitting every mana, for a cost paid as an ability of this source resolves.
resolvingFrom :: ObjectId.ObjectId -> ManaNarrowing
resolvingFrom source = none {resolving = Just source}
