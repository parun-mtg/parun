{-# LANGUAGE Safe #-}

module Parun.Codec.LoopTally where

import qualified Data.Map.Strict as Map
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.Phase as Phase
import qualified Parun.Codec.Timestamp as Timestamp
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.LoopTally as LoopTally
import qualified Parun.Types.Timestamp as Timestamp.Type

-- | An object keyed by the record's field names, each defaulting to its value
-- in a tally just restarted.
codec :: Codec.Codec LoopTally.LoopTally
codec =
  Fields.object $
    LoopTally.MkLoopTally
      <$> Fields.defaulted "links" Map.empty (Common.naturalMap ObjectId.codec Common.natural) LoopTally.links
      <*> Fields.defaulted "current" 0 Common.natural LoopTally.current
      <*> Fields.defaulted "longest" 0 Common.natural LoopTally.longest
      <*> Fields.defaulted "steps" Map.empty (Common.multiset Phase.codec) LoopTally.steps
      <*> Fields.defaulted "passes" [] (Common.list Common.natural) LoopTally.passes
      <*> Fields.defaulted "halfway" (Timestamp.Type.MkTimestamp 0) Timestamp.codec LoopTally.halfway
