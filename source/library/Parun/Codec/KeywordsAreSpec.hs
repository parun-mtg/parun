{-# LANGUAGE Safe #-}

module Parun.Codec.KeywordsAreSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.KeywordsAre as KeywordsAre
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordsAre as KeywordsAre.Type
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.Reference as Reference.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.KeywordsAre" $ do
  Spec.it s "an object, a keyword and a count" $
    CommonSpec.assertCodec s KeywordsAre.codec (KeywordsAre.Type.MkKeywordsAre (Reference.Type.Labelled (Label.Type.MkLabel (Text.pack "bird"))) Keyword.Type.Flying 1) " {\"object\":\"$bird\",\"keyword\":{\"type\":\"Flying\"},\"count\":1} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s KeywordsAre.codec
