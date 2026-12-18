{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.BlockTrigger where

import qualified Data.Text as Text
import qualified Parun.Codec.Batching as Batching
import qualified Parun.Codec.BlockCount as BlockCount
import qualified Parun.Codec.BlockRole as BlockRole
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PairwiseFrame as PairwiseFrame
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Batching as BatchingType
import qualified Parun.Types.BlockCount as BlockCountType
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.Filter as FilterType
import qualified Parun.Types.PairwiseFrame as PairwiseFrameType

-- | A bare object keyed by the record's field names. The source's own creature
-- Once, the Source frame, EachOccurrence and no condition write no key.
--
-- Unprinted: a Counterpart frame beside a count other than EachCreature, which
-- the matcher does not read (counterpartPairs).
codec :: Codec.Codec BlockTrigger.BlockTrigger
codec = Fields.objectWith counterpartPairs $ do
  role <- Fields.required "role" BlockRole.codec BlockTrigger.role
  creature <- Fields.defaulted "creature" FilterType.IsSource (Filter.codec Keyword.codec) BlockTrigger.creature
  count <- Fields.defaulted "count" BlockCountType.Once BlockCount.codec BlockTrigger.count
  frame <- Fields.defaulted "frame" PairwiseFrameType.Source PairwiseFrame.codec BlockTrigger.frame
  batching <- Fields.defaulted "batching" BatchingType.EachOccurrence Batching.codec BlockTrigger.batching
  while_ <- Fields.defaulted "while" Nothing (Common.maybe Condition.codec) BlockTrigger.while
  pure
    BlockTrigger.MkBlockTrigger
      { BlockTrigger.role = role,
        BlockTrigger.creature = creature,
        BlockTrigger.count = count,
        BlockTrigger.frame = frame,
        BlockTrigger.batching = batching,
        BlockTrigger.while = while_
      }

-- The Unprinted fence above: a Counterpart frame only on CR 509.3b / 509.3d's
-- pairwise count.
counterpartPairs :: BlockTrigger.BlockTrigger -> Either Text.Text BlockTrigger.BlockTrigger
counterpartPairs t = case (BlockTrigger.frame t, BlockTrigger.count t) of
  (PairwiseFrameType.Counterpart, BlockCountType.EachCreature _) -> Right t
  (PairwiseFrameType.Counterpart, _) -> Left (Text.pack "Blocks: a Counterpart frame beside a count other than EachCreature is unprinted and not supported")
  (PairwiseFrameType.Source, _) -> Right t
