{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.CausedBy where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordFamily as KeywordFamily
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.StackObjectKind as StackObjectKind
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CausedBy as CausedBy

-- | A bare object keyed by the record's field names, the condition written with
-- whichever codec its parameter takes.
codec :: (Typeable.Typeable condition) => Codec.Codec condition -> Codec.Codec (CausedBy.CausedBy condition)
codec condition = Fields.object $ do
  controller <- Fields.required "controller" PlayerRelation.codec CausedBy.controller
  -- Defaulted: only "championed" narrows by the ability, only "a white instant
  -- or sorcery spell" by kind and source.
  sourceKeyword <- Fields.defaulted "sourceKeyword" Nothing (Common.maybe KeywordFamily.codec) CausedBy.sourceKeyword
  sourceKind <- Fields.defaulted "sourceKind" Nothing (Common.maybe StackObjectKind.codec) CausedBy.sourceKind
  sourceFilter <- Fields.defaulted "sourceFilter" Nothing (Common.maybe (Filter.codec Keyword.codec)) CausedBy.sourceFilter
  narrowed <- Fields.required "condition" condition CausedBy.condition
  pure
    CausedBy.MkCausedBy
      { CausedBy.controller = controller,
        CausedBy.sourceKeyword = sourceKeyword,
        CausedBy.sourceKind = sourceKind,
        CausedBy.sourceFilter = sourceFilter,
        CausedBy.condition = narrowed
      }
