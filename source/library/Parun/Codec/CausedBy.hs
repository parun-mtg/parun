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
codec condition =
  Fields.object $
    CausedBy.MkCausedBy
      <$> Fields.required "controller" PlayerRelation.codec CausedBy.controller
      -- Defaulted: only "causes its controller to" asks it.
      <*> Fields.defaulted "toController" False Common.boolean CausedBy.toController
      -- Defaulted: only "championed" narrows by the ability, only "a white instant
      -- or sorcery spell" by kind and source.
      <*> Fields.defaulted "sourceKeyword" Nothing (Common.maybe KeywordFamily.codec) CausedBy.sourceKeyword
      <*> Fields.defaulted "sourceKind" Nothing (Common.maybe StackObjectKind.codec) CausedBy.sourceKind
      <*> Fields.defaulted "sourceFilter" Nothing (Common.maybe (Filter.codec Keyword.codec)) CausedBy.sourceFilter
      <*> Fields.required "condition" condition CausedBy.condition
