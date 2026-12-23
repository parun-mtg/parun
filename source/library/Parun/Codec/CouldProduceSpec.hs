{-# LANGUAGE Safe #-}

module Parun.Codec.CouldProduceSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CouldProduce as CouldProduce
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CouldProduce as CouldProduce
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaType as ManaType

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CouldProduce" $ do
  Spec.it s "MkCouldProduce, every key" $
    CommonSpec.assertCodec
      s
      CouldProduce.codec
      ( CouldProduce.MkCouldProduce
          { CouldProduce.among = Filter.HasCardType CardType.Land,
            CouldProduce.types = ManaFilter.NotOfType ManaType.Colorless
          }
      )
      " {\"among\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"types\":{\"type\":\"NotOfType\",\"value\":{\"type\":\"Colorless\"}}} "
  Spec.it s "rejects a Produced filter" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CouldProduce.codec =<< Common.parse (Text.pack "{\"among\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"types\":{\"type\":\"Produced\",\"value\":{\"Supertype\":\"Snow\"}}}")))
      "expected a decode failure"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CouldProduce.codec
