{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.LifePerCounter where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.LifePerCounter as LifePerCounter

-- | The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (LifePerCounter.LifePerCounter keyword)
codec keywordCodec = Fields.object $ do
  life <- Fields.required "life" Common.natural LifePerCounter.life
  kind <- Fields.required "kind" (CounterKind.codec keywordCodec) LifePerCounter.kind
  pure LifePerCounter.MkLifePerCounter {LifePerCounter.life = life, LifePerCounter.kind = kind}
