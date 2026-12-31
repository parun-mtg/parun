{-# LANGUAGE Safe #-}

module Parun.Codec.TappedForKeywordSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TappedForKeyword as TappedForKeyword
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TappedForKeyword as TappedForKeyword

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TappedForKeyword" $ do
  -- CR 702.171c. Two ids, so a codec that crossed the two sides of the relation
  -- goes red.
  Spec.it s "MkTappedForKeyword, every key" $
    CommonSpec.assertCodec
      s
      TappedForKeyword.codec
      ( TappedForKeyword.MkTappedForKeyword
          { TappedForKeyword.keyword = TapKeyword.Saddle,
            TappedForKeyword.permanent = ObjectId.MkObjectId 1,
            TappedForKeyword.creature = ObjectId.MkObjectId 2
          }
      )
      " {\"keyword\":\"Saddle\",\"permanent\":1,\"creature\":2} "
