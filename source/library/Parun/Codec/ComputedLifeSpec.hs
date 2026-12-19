{-# LANGUAGE Safe #-}

module Parun.Codec.ComputedLifeSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ComputedLife as ComputedLife
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.ComputedLife as ComputedLife
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LifePerCounter as LifePerCounter
import qualified Parun.Types.Rounding as Rounding

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (ComputedLife.ComputedLife Keyword.Keyword)
codec = ComputedLife.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ComputedLife" $ do
  Spec.it s "HalfLife" $
    Common.assertCodec
      s
      codec
      (ComputedLife.HalfLife Rounding.Up)
      " {\"type\":\"HalfLife\",\"value\":\"Up\"} "
  Spec.it s "CommanderColorCount" $
    Common.assertCodec
      s
      codec
      ComputedLife.CommanderColorCount
      " {\"type\":\"CommanderColorCount\"} "
  Spec.it s "CardsInHand" $
    Common.assertCodec
      s
      codec
      ComputedLife.CardsInHand
      " {\"type\":\"CardsInHand\"} "
  -- Tornado's 3 life for each velocity counter.
  Spec.it s "PerCounterOnThis" $
    Common.assertCodec
      s
      codec
      (ComputedLife.PerCounterOnThis LifePerCounter.MkLifePerCounter {LifePerCounter.life = 3, LifePerCounter.kind = CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "velocity"))})
      " {\"type\":\"PerCounterOnThis\",\"value\":{\"kind\":{\"type\":\"Named\",\"value\":\"velocity\"},\"life\":3}} "
  Spec.it s "has a schema" $ Common.assertHasSchema s codec
