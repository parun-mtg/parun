{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.DealtDamageTo where

import qualified Data.Data as Data
import qualified Parun.Types.Actor as Actor
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagedParty as DamagedParty
import qualified Parun.Types.Lookback as Lookback

-- | The payload of Parun.Types.Filter's DealtDamageTo arm: who dealt damage to
-- whom, which damage counts (CR 120.1), and how far back.
data DealtDamageTo = MkDealtDamageTo
  { party :: DamagedParty.DamagedParty,
    -- | Nothing for any damage; Just Combat for CR 510.2's combat damage
    -- alone -- Witch-king of Angmar's "dealt combat damage to you".
    kind :: Maybe DamageKind.DamageKind,
    -- | The turn in progress, the combat phase in progress, or every turn the
    -- candidate has been this object.
    window :: Lookback.Lookback,
    -- | Whose damage is asked about: the candidate's, the source's, or a
    -- slot's object's.
    dealer :: Actor.Actor
  }
  deriving (Data.Data, Eq, Ord, Show)
