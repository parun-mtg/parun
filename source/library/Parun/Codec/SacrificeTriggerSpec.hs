{-# LANGUAGE Safe #-}

module Parun.Codec.SacrificeTriggerSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.SacrificeTrigger as SacrificeTrigger
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SacrificeCause as SacrificeCause
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SacrificeTrigger" $ do
  -- Mayhem Devil's "whenever a player sacrifices a permanent".
  Spec.it s "EachOccurrence writes no batching key" $
    CommonSpec.assertCodec
      s
      SacrificeTrigger.codec
      (SacrificeTrigger.MkSacrificeTrigger (PlayerActsOn.MkPlayerActsOn PlayerRelation.AnyPlayer (Filter.And [])) Batching.EachOccurrence Nothing Nothing)
      " {\"player\":\"AnyPlayer\",\"filter\":{\"type\":\"And\",\"value\":[]}} "
  -- Camellia, the Seedmiser's "whenever you sacrifice one or more Foods".
  Spec.it s "OneOrMore writes its key" $
    CommonSpec.assertCodec
      s
      SacrificeTrigger.codec
      (SacrificeTrigger.MkSacrificeTrigger (PlayerActsOn.MkPlayerActsOn PlayerRelation.You (Filter.And [])) Batching.OneOrMore Nothing Nothing)
      " {\"player\":\"You\",\"filter\":{\"type\":\"And\",\"value\":[]},\"batching\":\"OneOrMore\"} "
  -- Kresh the Bloodbraided Avatar's "whenever a creature you control is
  -- devoured" (CR 702.82b).
  Spec.it s "a narrowed cause writes its key" $
    CommonSpec.assertCodec
      s
      SacrificeTrigger.codec
      (SacrificeTrigger.MkSacrificeTrigger (PlayerActsOn.MkPlayerActsOn PlayerRelation.You (Filter.And [])) Batching.EachOccurrence (Just SacrificeCause.Devour) Nothing)
      " {\"player\":\"You\",\"filter\":{\"type\":\"And\",\"value\":[]},\"cause\":\"Devour\"} "
  -- Foul Emissary's "when you sacrifice this creature while casting a spell
  -- with emerge" (CR 601.2).
  Spec.it s "a cast keyword writes its key" $
    CommonSpec.assertCodec
      s
      SacrificeTrigger.codec
      (SacrificeTrigger.MkSacrificeTrigger (PlayerActsOn.MkPlayerActsOn PlayerRelation.You Filter.IsSource) Batching.EachOccurrence Nothing (Just (KeywordDesignator.OfFamily KeywordFamily.Emerge)))
      " {\"player\":\"You\",\"filter\":{\"type\":\"IsSource\"},\"whileCasting\":{\"type\":\"OfFamily\",\"value\":\"Emerge\"}} "
  -- Unprinted, and refused: another player's sacrifice while you cast.
  Spec.it s "rejects whileCasting on another player's sacrifice" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode SacrificeTrigger.codec =<< Common.parse (Text.pack "{\"player\":\"Opponent\",\"filter\":{\"type\":\"IsSource\"},\"whileCasting\":{\"type\":\"OfFamily\",\"value\":\"Emerge\"}}")))
      "expected a decode failure"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s SacrificeTrigger.codec
