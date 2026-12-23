{-# LANGUAGE Safe #-}

module Parun.Codec.TargetedSubjectSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TargetedSubject as TargetedSubject
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.TargetedSubject as TargetedSubject

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TargetedSubject" $ do
  Spec.it s "Permanent" $
    CommonSpec.assertCodec s TargetedSubject.codec (TargetedSubject.Permanent ActingPermanent.Self) " {\"type\":\"Permanent\",\"value\":{\"type\":\"Self\"}} "
  Spec.it s "Player" $
    CommonSpec.assertCodec s TargetedSubject.codec (TargetedSubject.Player PlayerRelation.You) " {\"type\":\"Player\",\"value\":\"You\"} "
  Spec.it s "PlayerOrPermanent" $
    CommonSpec.assertCodec s TargetedSubject.codec (TargetedSubject.PlayerOrPermanent PlayerRelation.AnyPlayer (ActingPermanent.Matching Filter.IsToken)) " {\"type\":\"PlayerOrPermanent\",\"value\":{\"player\":\"AnyPlayer\",\"permanent\":{\"type\":\"Matching\",\"value\":{\"type\":\"IsToken\"}}}} "
  Spec.it s "NamedBySource Chosen" $
    CommonSpec.assertCodec s TargetedSubject.codec (TargetedSubject.NamedBySource SourcePlayer.Chosen) " {\"type\":\"NamedBySource\",\"value\":{\"type\":\"Chosen\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s TargetedSubject.codec
