{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.LifeChange where

import qualified Parun.Codec.Cause as Cause
import qualified Parun.Codec.LifeLossCause as LifeLossCause
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.LifeChange as LifeChange

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be. Runtime-only: GameEvent serialises transcripts,
-- never card data. A gain's Nothing cause writes no key, nor does a Nothing
-- causedBy.
codec :: Codec.Codec LifeChange.LifeChange
codec = Fields.object $ do
  player <- Fields.required "player" PlayerId.codec LifeChange.player
  amount <- Fields.required "amount" Common.natural LifeChange.amount
  first <- Fields.required "first" Common.boolean LifeChange.first
  cause <- Fields.defaulted "cause" Nothing (Common.maybe LifeLossCause.codec) LifeChange.cause
  causedBy <- Fields.defaulted "causedBy" Nothing (Common.maybe Cause.codec) LifeChange.causedBy
  pure
    LifeChange.MkLifeChange
      { LifeChange.player = player,
        LifeChange.amount = amount,
        LifeChange.first = first,
        LifeChange.cause = cause,
        LifeChange.causedBy = causedBy
      }
