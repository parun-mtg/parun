{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.CardArrivedIn where

import qualified Data.Set as Set
import qualified Parun.Codec.WhichTurn as WhichTurn
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardArrivedIn as CardArrivedIn
import qualified Parun.Types.WhichTurn as WhichTurn.Type

-- | A bare object keyed by the record's field names, as Parun.Codec.MovedBetween
-- is. `excluding` is defaulted rather than required because the empty set is what
-- CR 713.8e's "changed zones" asks -- no condition on the origin -- rather than
-- a convenience. `turn` defaults to this turn, as Parun.Codec.LifeTally's does.
codec :: Codec.Codec CardArrivedIn.CardArrivedIn
codec = Fields.object $ do
  to <- Fields.required "to" Zone.codec CardArrivedIn.to
  excluding <- Fields.defaulted "excluding" Set.empty (Common.set Zone.codec) CardArrivedIn.excluding
  turn <- Fields.defaulted "turn" WhichTurn.Type.ThisTurn WhichTurn.codec CardArrivedIn.turn
  pure CardArrivedIn.MkCardArrivedIn {CardArrivedIn.to = to, CardArrivedIn.excluding = excluding, CardArrivedIn.turn = turn}
