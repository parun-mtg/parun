{-# LANGUAGE Safe #-}

module Parun.Codec.SchemaSpec where

import qualified Data.Either as Either
import qualified Data.Map.Strict as Map
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.Scenario as Scenario
import qualified Parun.Codec.Schema as Schema
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonSchema.Define as Define
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Schema" $ do
  -- Define.define memoizes on the name alone, so a name the two formats both
  -- file with different bodies would keep whichever ran first.
  Spec.it s "every definition is the one its format files alone" $ do
    let alone codec = Define.definitions (Define.run (Codec.schema codec))
        conflicts = Map.filter (uncurry (/=)) (Map.intersectionWith (,) (alone Card.codec) (alone Scenario.codec))
    Spec.assertEq s (Map.keys conflicts) []
    Spec.assertEq s (Define.definitions Schema.document) (Map.union (alone Card.codec) (alone Scenario.codec))
  -- Rendering walks every definition's body, where a codec's own spec forces
  -- only what its literals reach.
  Spec.it s "the whole document renders to an object" $
    Spec.assertBool
      s
      (Either.isRight (Common.asObject =<< Common.parse (Common.render (Define.toValue Schema.document))))
      "expected the document to be an object"
