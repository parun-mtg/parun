{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.ChoiceOfCounters where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Parun.Codec.WithCounters as WithCounters
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChoiceOfCounters as ChoiceOfCounters
import qualified Parun.Types.WithCounters as WithCounters.Type

-- | Rejects a count of zero or at least the pool's size: neither offers a choice.
codec :: Codec.Codec ChoiceOfCounters.ChoiceOfCounters
codec =
  let check choice =
        let size = Map.size (WithCounters.Type.counters (ChoiceOfCounters.from choice))
            n = ChoiceOfCounters.count choice
         in if n >= 1 && toInteger n < toInteger size
              then Right choice
              else Left (Text.pack ("a choice of counters takes 1 to " <> show (size - 1) <> " of its " <> show size <> " kinds, not " <> show n))
   in Fields.objectWith check $ do
        from <- Fields.required "from" WithCounters.codec ChoiceOfCounters.from
        count <- Fields.required "count" Common.natural ChoiceOfCounters.count
        pure
          ChoiceOfCounters.MkChoiceOfCounters
            { ChoiceOfCounters.from = from,
              ChoiceOfCounters.count = count
            }
