{-# LANGUAGE Safe #-}

module Parun.JsonCodec.FieldsSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Spec as Spec

data Example = MkExample
  { size :: Integer,
    label :: Maybe Integer
  }
  deriving (Eq, Ord, Show)

size2 :: Codec.Codec Integer
size2 = Common.integer

codec :: Codec.Codec Example
codec =
  Fields.object $
    MkExample
      <$> Fields.required "size" size2 size
      <*> Fields.defaulted "label" Nothing (Common.maybe size2) label

-- | Rejects a zero 'size', proving 'objectWith' runs its check on the
-- assembled record.
nonZeroSize :: Example -> Either Text.Text Example
nonZeroSize e =
  if size e == 0
    then Left (Text.pack "size must not be zero")
    else Right e

codecWith :: Codec.Codec Example
codecWith =
  Fields.objectWith nonZeroSize $
    MkExample
      <$> Fields.required "size" size2 size
      <*> Fields.defaulted "label" Nothing (Common.maybe size2) label

-- | 'Example' inside a record of its own, its keys written beside @name@.
data Wrapped = MkWrapped
  { name :: Text.Text,
    inner :: Example
  }
  deriving (Eq, Ord, Show)

wrappedCodec :: Codec.Codec Wrapped
wrappedCodec =
  Fields.object $
    MkWrapped
      <$> Fields.required "name" Common.text name
      <*> Fields.contramap
        inner
        ( MkExample
            <$> Fields.required "size" size2 size
            <*> Fields.defaulted "label" Nothing (Common.maybe size2) label
        )

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.JsonCodec.Fields" $ do
  Spec.it s "writes a required field" $
    CommonSpec.assertCodec s codec MkExample {size = 1, label = Nothing} " {\"size\":1} "

  Spec.it s "writes a defaulted field only when it differs" $
    CommonSpec.assertCodec s codec MkExample {size = 1, label = Just 2} " {\"size\":1,\"label\":2} "

  Spec.it s "reads an explicit null as the default" $
    CommonSpec.assertFromJson s (Codec.decode codec) " {\"size\":1,\"label\":null} " MkExample {size = 1, label = Nothing}

  -- Absence alone is the default: a file saying @"keywords": null@ is malformed
  -- rather than empty.
  Spec.it s "rejects an explicit null for a defaulted field that is no Maybe" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode (Fields.object (Fields.defaulted "k" [] (Common.list Common.integer) id)) =<< Common.parse (Text.pack " {\"k\":null} ")))
      "expected a decode failure"

  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s codec

  Spec.it s "contramap writes a nested record's fields into its parent's object" $
    CommonSpec.assertCodec s wrappedCodec MkWrapped {name = Text.pack "x", inner = MkExample {size = 1, label = Just 2}} " {\"name\":\"x\",\"size\":1,\"label\":2} "

  Spec.describe s "objectWith" $ do
    Spec.it s "round trips a value the check accepts" $
      CommonSpec.assertCodec s codecWith MkExample {size = 1, label = Nothing} " {\"size\":1} "

    Spec.it s "rejects a value the check rejects" $
      Spec.assertBool
        s
        (Either.isLeft (Codec.decode codecWith =<< Common.parse (Text.pack " {\"size\":0} ")))
        "expected a decode failure"
