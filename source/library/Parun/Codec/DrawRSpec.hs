{-# LANGUAGE Safe #-}

module Parun.Codec.DrawRSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DrawR as DrawR
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DrawR as DrawR
import qualified Parun.Types.DrawRewrite as DrawRewrite
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DrawR" $ do
  -- CR 614.11 / 121.6: Words of Worship.
  Spec.it s "MkDrawR" $
    CommonSpec.assertCodec
      s
      (DrawR.codec Common.natural)
      (DrawR.MkDrawR (ControllerRelation.Related PlayerRelation.You) False False False Nothing Nothing (DrawRewrite.GainLife 5))
      " {\"whose\":{\"type\":\"You\"},\"rewrite\":{\"type\":\"GainLife\",\"value\":5}} "
  -- CR 504.1 / 614.1a: Alhammarret's Archive.
  Spec.it s "exceptFirstInDrawStep" $
    CommonSpec.assertCodec
      s
      (DrawR.codec Common.natural)
      (DrawR.MkDrawR (ControllerRelation.Related PlayerRelation.You) True False False Nothing Nothing (DrawRewrite.DrawInstead 2))
      " {\"whose\":{\"type\":\"You\"},\"exceptFirstInDrawStep\":true,\"rewrite\":{\"type\":\"DrawInstead\",\"value\":2}} "
  -- CR 614.1a: the limit alone, so the two Bools cannot trade places.
  Spec.it s "firstEachTurn" $
    CommonSpec.assertCodec
      s
      (DrawR.codec Common.natural)
      (DrawR.MkDrawR (ControllerRelation.Related PlayerRelation.You) False True False Nothing Nothing (DrawRewrite.DrawInstead 4))
      " {\"whose\":{\"type\":\"You\"},\"firstEachTurn\":true,\"rewrite\":{\"type\":\"DrawInstead\",\"value\":4}} "
  Spec.it s "exceptFirstEachTurn" $
    CommonSpec.assertCodec
      s
      (DrawR.codec Common.natural)
      (DrawR.MkDrawR (ControllerRelation.Related PlayerRelation.You) False False True Nothing Nothing (DrawRewrite.DrawInstead 2))
      " {\"whose\":{\"type\":\"You\"},\"exceptFirstEachTurn\":true,\"rewrite\":{\"type\":\"DrawInstead\",\"value\":2}} "
  -- CR 702.29a / 113.7: Unpredictable Cyclone's "a cycling ability of another
  -- nonland card".
  Spec.it s "sourceKeyword and sourceFilter" $
    CommonSpec.assertCodec
      s
      (DrawR.codec Common.natural)
      (DrawR.MkDrawR (ControllerRelation.Related PlayerRelation.You) False False False (Just KeywordFamily.Cycling) (Just (Filter.Not Filter.IsSource)) (DrawRewrite.DrawInstead 2))
      " {\"whose\":{\"type\":\"You\"},\"sourceKeyword\":\"Cycling\",\"sourceFilter\":{\"type\":\"Not\",\"value\":{\"type\":\"IsSource\"}},\"rewrite\":{\"type\":\"DrawInstead\",\"value\":2}} "
