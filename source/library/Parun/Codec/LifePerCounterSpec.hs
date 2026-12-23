{-# LANGUAGE Safe #-}

module Parun.Codec.LifePerCounterSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.LifePerCounter as LifePerCounter
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LifePerCounter as LifePerCounter

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (LifePerCounter.LifePerCounter Keyword.Keyword)
codec = LifePerCounter.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LifePerCounter" $ do
  -- Tornado's 3 life for each velocity counter.
  Spec.it s "MkLifePerCounter" $
    CommonSpec.assertCodec
      s
      codec
      LifePerCounter.MkLifePerCounter {LifePerCounter.life = 3, LifePerCounter.kind = CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "velocity"))}
      " {\"kind\":{\"type\":\"Named\",\"value\":\"velocity\"},\"life\":3} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
