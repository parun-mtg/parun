{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.TimesHappened where

import qualified Parun.Codec.Happening as Happening
import qualified Parun.Codec.WhichTurn as WhichTurn
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.TimesHappened as TimesHappened
import qualified Parun.Types.WhichTurn as WhichTurn.Type

-- | A bare object keyed by the record's field names. `turn` is
-- 'Fields.defaulted', so a card asking about this turn writes only `happening`.
codec :: Codec.Codec TimesHappened.TimesHappened
codec = Fields.object $ do
  happening <- Fields.required "happening" Happening.codec TimesHappened.happening
  turn <- Fields.defaulted "turn" WhichTurn.Type.ThisTurn WhichTurn.codec TimesHappened.turn
  pure TimesHappened.MkTimesHappened {TimesHappened.happening = happening, TimesHappened.turn = turn}
