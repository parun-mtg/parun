{-# LANGUAGE Safe #-}

module Parun.Codec.ExileTopFromGraveyardSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExileTopFromGraveyard as ExileTopFromGraveyard
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ExileTopFromGraveyard as ExileTopFromGraveyard
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (ExileTopFromGraveyard.ExileTopFromGraveyard Keyword.Keyword)
codec = ExileTopFromGraveyard.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExileTopFromGraveyard" $ do
  -- Spinning Darkness's "the top three black cards of your graveyard".
  Spec.it s "MkExileTopFromGraveyard" $
    CommonSpec.assertCodec
      s
      codec
      ( ExileTopFromGraveyard.MkExileTopFromGraveyard
          { ExileTopFromGraveyard.count = 3,
            ExileTopFromGraveyard.whichCards = Filter.HasColor Color.Black
          }
      )
      " {\"count\":3,\"whichCards\":{\"type\":\"HasColor\",\"value\":\"Black\"}} "
  -- Unprinted: a count of 0, so refused.
  Spec.it s "rejects a count of 0" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":0,\"whichCards\":{\"type\":\"And\",\"value\":[]}}")))
      "expected a decode failure"
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s codec
