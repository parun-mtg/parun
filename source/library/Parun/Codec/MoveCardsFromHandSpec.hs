{-# LANGUAGE Safe #-}

module Parun.Codec.MoveCardsFromHandSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.MoveCardsFromHand as MoveCardsFromHand
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.MoveCardsFromHand as MoveCardsFromHand

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (MoveCardsFromHand.MoveCardsFromHand Keyword.Keyword)
codec = MoveCardsFromHand.codec Keyword.codec

rejects :: (Stack.HasCallStack, Applicative m) => Spec.Spec m n -> String -> m ()
rejects s json =
  Spec.assertBool
    s
    (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack json)))
    "expected a decode failure"

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.MoveCardsFromHand" $ do
  -- CR 406.2: Cadaverous Bloom's exile, the default destination.
  Spec.it s "Exile" $
    CommonSpec.assertCodec
      s
      codec
      (MoveCardsFromHand.MkMoveCardsFromHand (CostAmount.Fixed 1) (Filter.And []) CostDestination.Exile)
      " {\"count\":{\"type\":\"Fixed\",\"value\":1},\"whichCards\":{\"type\":\"And\",\"value\":[]}} "
  -- CR 400.3: Leashling's card on top of the library.
  Spec.it s "LibraryTop" $
    CommonSpec.assertCodec
      s
      codec
      (MoveCardsFromHand.MkMoveCardsFromHand (CostAmount.Fixed 1) (Filter.And []) CostDestination.LibraryTop)
      " {\"count\":{\"type\":\"Fixed\",\"value\":1},\"destination\":\"LibraryTop\",\"whichCards\":{\"type\":\"And\",\"value\":[]}} "
  -- Unprinted: the bottom of a library, so refused.
  Spec.it s "rejects LibraryBottom" $
    rejects s "{\"count\":{\"type\":\"Fixed\",\"value\":1},\"destination\":\"LibraryBottom\",\"whichCards\":{\"type\":\"And\",\"value\":[]}}"
  -- Unprinted: more than one card on top, so refused.
  Spec.it s "rejects two cards on top" $
    rejects s "{\"count\":{\"type\":\"Fixed\",\"value\":2},\"destination\":\"LibraryTop\",\"whichCards\":{\"type\":\"And\",\"value\":[]}}"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
