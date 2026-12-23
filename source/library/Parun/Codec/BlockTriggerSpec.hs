{-# LANGUAGE Safe #-}

module Parun.Codec.BlockTriggerSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.BlockTrigger as BlockTrigger
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.Quantity as Quantity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BlockTrigger" $ do
  -- Pride Guardian's "whenever this creature blocks".
  Spec.it s "the defaults write no key" $
    CommonSpec.assertCodec
      s
      BlockTrigger.codec
      (BlockTrigger.MkBlockTrigger BlockRole.Blocker Filter.IsSource BlockCount.Once PairwiseFrame.Source Batching.EachOccurrence Nothing)
      " {\"role\":\"Blocker\"} "
  -- Venom's "whenever enchanted creature becomes blocked by a creature".
  Spec.it s "a creature and a count write their keys" $
    CommonSpec.assertCodec
      s
      BlockTrigger.codec
      (BlockTrigger.MkBlockTrigger BlockRole.Attacker (Filter.HasAttached Filter.IsSource) (BlockCount.EachCreature (Filter.And [])) PairwiseFrame.Source Batching.EachOccurrence Nothing)
      " {\"role\":\"Attacker\",\"creature\":{\"type\":\"HasAttached\",\"value\":{\"type\":\"IsSource\"}},\"count\":{\"type\":\"EachCreature\",\"value\":{\"type\":\"And\",\"value\":[]}}} "
  -- Neyith of the Dire Hunt's "whenever one or more creatures you control ...
  -- become blocked".
  Spec.it s "a batch writes its key" $
    CommonSpec.assertCodec
      s
      BlockTrigger.codec
      (BlockTrigger.MkBlockTrigger BlockRole.Attacker (Filter.HasCardType CardType.Creature) BlockCount.Once PairwiseFrame.Source Batching.OneOrMore Nothing)
      " {\"role\":\"Attacker\",\"creature\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"batching\":\"OneOrMore\"} "
  -- Burning Sun Cavalry's "blocks while you control a Dinosaur".
  Spec.it s "a condition writes its key" $
    CommonSpec.assertCodec
      s
      BlockTrigger.codec
      (BlockTrigger.MkBlockTrigger BlockRole.Blocker Filter.IsSource BlockCount.Once PairwiseFrame.Source Batching.EachOccurrence (Just (Condition.Compares (Compares.MkCompares (Quantity.Literal 0) Comparison.Exactly (Quantity.Literal 0)))))
      " {\"role\":\"Blocker\",\"while\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"Literal\",\"value\":0},\"comparison\":\"Exactly\",\"threshold\":{\"type\":\"Literal\",\"value\":0}}}} "
  Spec.it s "Counterpart frame" $
    CommonSpec.assertCodec
      s
      BlockTrigger.codec
      (BlockTrigger.MkBlockTrigger BlockRole.Attacker (Filter.HasCardType CardType.Creature) (BlockCount.EachCreature (Filter.HasCardType CardType.Creature)) PairwiseFrame.Counterpart Batching.EachOccurrence Nothing)
      " {\"role\":\"Attacker\",\"creature\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"count\":{\"type\":\"EachCreature\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"frame\":\"Counterpart\"} "
  Spec.it s "rejects a Counterpart frame beside a count other than EachCreature" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode BlockTrigger.codec =<< Common.parse (Text.pack "{\"role\":\"Attacker\",\"count\":{\"type\":\"AtLeast\",\"value\":{\"floor\":2}},\"frame\":\"Counterpart\"}")))
      "expected a decode failure"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s BlockTrigger.codec
