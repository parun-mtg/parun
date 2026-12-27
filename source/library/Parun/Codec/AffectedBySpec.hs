{-# LANGUAGE Safe #-}

module Parun.Codec.AffectedBySpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AffectedBy as AffectedBy
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AffectedBy as AffectedBy
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.RuleChange as RuleChange

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AffectedBy" $ do
  Spec.it s "CR 611.2a a resolved spell's, until end of turn" $
    CommonSpec.assertCodec
      s
      AffectedBy.codec
      (AffectedBy.MkAffectedBy (Just (ObjectId.MkObjectId 3)) (Just (CardName.MkCardName (Text.pack "Act of Treason"))) (Set.fromList [Layer.Control, Layer.Ability]) Set.empty Set.empty (Just Expiry.AtCleanup))
      "{\"source\":3,\"name\":\"Act of Treason\",\"layers\":[\"Control\",\"Ability\"],\"expiry\":{\"type\":\"AtCleanup\"}}"
  Spec.it s "CR 400.2 / 611.3b a static ability's, its source hidden" $
    CommonSpec.assertCodec s AffectedBy.codec (AffectedBy.MkAffectedBy Nothing Nothing (Set.singleton Layer.ModifyPT) Set.empty Set.empty Nothing) "{\"layers\":[\"ModifyPT\"]}"
  Spec.it s "CR 613.11 one that applies in no layer" $
    CommonSpec.assertCodec
      s
      AffectedBy.codec
      (AffectedBy.MkAffectedBy (Just (ObjectId.MkObjectId 3)) (Just (CardName.MkCardName (Text.pack "Stun"))) Set.empty (Set.singleton (RuleChange.Prohibited Prohibition.Block)) Set.empty (Just Expiry.AtCleanup))
      "{\"source\":3,\"name\":\"Stun\",\"rules\":[{\"type\":\"Prohibited\",\"value\":{\"type\":\"Block\"}}],\"expiry\":{\"type\":\"AtCleanup\"}}"
  Spec.it s "CR 603.7 a delayed trigger" $
    CommonSpec.assertCodec
      s
      AffectedBy.codec
      (AffectedBy.MkAffectedBy (Just (ObjectId.MkObjectId 3)) Nothing Set.empty Set.empty (Set.singleton Nothing) Nothing)
      "{\"source\":3,\"triggers\":[null]}"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AffectedBy.codec
