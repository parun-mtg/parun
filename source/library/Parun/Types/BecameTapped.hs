{-# LANGUAGE Safe #-}

module Parun.Types.BecameTapped where

import qualified Data.Set as Set
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.TapCause as TapCause

-- | CR 701.26a: one permanent became tapped, the player who tapped it --- the
-- player an effect instructed (CR 608.2c), a cost's payer, the attacking player
-- (CR 508.1f), a regenerating permanent's controller (CR 701.19a) --- and why.
data BecameTapped = MkBecameTapped
  { permanent :: ObjectId.ObjectId,
    tapper :: PlayerId.PlayerId,
    cause :: TapCause.TapCause,
    -- | CR 608.2i: its card types as it became tapped, unforced until read.
    cardTypes :: Set.Set CardType.CardType
  }
  deriving (Eq, Ord, Show)
