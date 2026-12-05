{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.DrawR where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.ControllerRelation as ControllerRelation
import qualified Parun.Codec.DrawRewrite as DrawRewrite
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordFamily as KeywordFamily
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DrawR as DrawR

codec :: (Eq effect, Typeable.Typeable effect) => Codec.Codec effect -> Codec.Codec (DrawR.DrawR effect)
codec effectCodec = Fields.object $ do
  whose <- Fields.required "whose" ControllerRelation.codec DrawR.whose
  exceptFirstInDrawStep <- Fields.defaulted "exceptFirstInDrawStep" False Common.boolean DrawR.exceptFirstInDrawStep
  sourceKeyword <- Fields.defaulted "sourceKeyword" Nothing (Common.maybe KeywordFamily.codec) DrawR.sourceKeyword
  sourceFilter <- Fields.defaulted "sourceFilter" Nothing (Common.maybe (Filter.codec Keyword.codec)) DrawR.sourceFilter
  rewrite <- Fields.required "rewrite" (DrawRewrite.codec effectCodec) DrawR.rewrite
  pure
    DrawR.MkDrawR
      { DrawR.whose = whose,
        DrawR.exceptFirstInDrawStep = exceptFirstInDrawStep,
        DrawR.sourceKeyword = sourceKeyword,
        DrawR.sourceFilter = sourceFilter,
        DrawR.rewrite = rewrite
      }
