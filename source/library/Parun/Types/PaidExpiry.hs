{-# LANGUAGE Safe #-}

module Parun.Types.PaidExpiry where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.EventExpiry as EventExpiry
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 116.2c's pay-to-end offer, as the game remembers it: the price, the player
-- who may pay it, and the resolution that made it.

-- The PlayerId is the printed payer, baked at arming time
-- (Parun.Engine.Expiry.arm): CR 109.5's "you" is whoever activated the ability,
-- whoever controls its source afterwards.
--
-- `resolution` is what a payment ends: every effect that one spell or ability
-- stored and nothing else from the same source.
data PaidExpiry = MkPaidExpiry
  { player :: PlayerId.PlayerId,
    -- | UntilPaid.cost: Nothing is the source's ransom, read as it is paid.
    cost :: Maybe (Cost.Cost Keyword.Keyword),
    resolution :: ObjectId.ObjectId,
    -- | UntilPaid.orEvent, armed.
    orEvent :: Maybe EventExpiry.EventExpiry
  }
  deriving (Eq, Ord, Show)
