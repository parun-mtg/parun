{-# LANGUAGE Safe #-}

module Parun.Codec.Prevention where

import qualified Parun.Codec.CandidateId as CandidateId
import qualified Parun.Codec.DamagePrevented as DamagePrevented
import qualified Parun.Codec.PreventionRider as PreventionRider
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Prevention as Prevention

-- | `by` is CR 615.13's GROUPING key, so an encoder dropping it would let two
-- instances' preventions decode as one -- and it is the same identity the
-- GameEvent this becomes carries, which is what "prevented this way" compares
-- against (Parun.Types.DamagePrevented).
--
-- `amounts` is Parun.Codec.DamagePrevented.amountsCodec, a count per recipient
-- within each source, canonical and with a count of 0 sayable -- CR 615.12's
-- inert application is exactly that entry. `offered` is the same map over the
-- damage met rather than stopped.
--
-- `rider` is 'Fields.required' over 'Common.maybe' rather than defaulted, the
-- posture Parun.Codec.Combat takes: the absent case is an explicit null.
codec :: Codec.Codec Prevention.Prevention
codec =
  Fields.object $
    Prevention.MkPrevention
      <$> Fields.required "by" CandidateId.codec Prevention.by
      <*> Fields.required "amounts" DamagePrevented.amountsCodec Prevention.amounts
      <*> Fields.required "offered" DamagePrevented.amountsCodec Prevention.offered
      <*> Fields.required "rider" (Common.maybe PreventionRider.codec) Prevention.rider
