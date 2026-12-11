{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.ChosenCounters where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Filter as Filter
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChosenCounters as ChosenCounters

-- | The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (ChosenCounters.ChosenCounters keyword)
codec keywordCodec = Fields.object $ do
  kind <- Fields.required "kind" (CounterKind.codec keywordCodec) ChosenCounters.kind
  whichPermanent <- Fields.required "whichPermanent" (Filter.codec keywordCodec) ChosenCounters.whichPermanent
  pure ChosenCounters.MkChosenCounters {ChosenCounters.kind = kind, ChosenCounters.whichPermanent = whichPermanent}
