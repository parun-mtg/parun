{-# LANGUAGE Safe #-}

module Parun.Codec.ChoiceOfCountersSpec where

import qualified Data.Either as Either
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChoiceOfCounters as ChoiceOfCounters
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChoiceOfCounters as ChoiceOfCounters
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.WithCounters as WithCounters

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s =
  let pool = WithCounters.MkWithCounters (Map.fromList [(CounterKind.Keyword Keyword.Deathtouch, Quantity.Literal 1), (CounterKind.Keyword Keyword.Lifelink, Quantity.Literal 1)])
   in Spec.describe s "Parun.Codec.ChoiceOfCounters" $ do
        Spec.it s "MkChoiceOfCounters" $
          CommonSpec.assertCodec
            s
            ChoiceOfCounters.codec
            ( ChoiceOfCounters.MkChoiceOfCounters
                { ChoiceOfCounters.from = pool,
                  ChoiceOfCounters.count = 1
                }
            )
            " {\"count\":1,\"from\":[{\"count\":{\"type\":\"Literal\",\"value\":1},\"kind\":{\"type\":\"Keyword\",\"value\":{\"type\":\"Deathtouch\"}}},{\"count\":{\"type\":\"Literal\",\"value\":1},\"kind\":{\"type\":\"Keyword\",\"value\":{\"type\":\"Lifelink\"}}}]} "
        Spec.it s "rejects a count offering no choice" $ do
          let decoded n = Common.parse (Text.pack ("{\"count\":" <> show (n :: Int) <> ",\"from\":[{\"count\":{\"type\":\"Literal\",\"value\":1},\"kind\":{\"type\":\"Keyword\",\"value\":{\"type\":\"Deathtouch\"}}},{\"count\":{\"type\":\"Literal\",\"value\":1},\"kind\":{\"type\":\"Keyword\",\"value\":{\"type\":\"Lifelink\"}}}]}")) >>= Codec.decode ChoiceOfCounters.codec
          Spec.assertBool s (Either.isLeft (decoded 0)) "zero"
          Spec.assertBool s (Either.isLeft (decoded 2)) "the whole pool"
        Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ChoiceOfCounters.codec
