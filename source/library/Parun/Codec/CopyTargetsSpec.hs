{-# LANGUAGE Safe #-}

module Parun.Codec.CopyTargetsSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CopyTargets as CopyTargets
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayersWho as PlayersWho

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CopyTargets" $ do
  Spec.it s "Copied" $
    CommonSpec.assertCodec s CopyTargets.codec CopyTargets.Copied " {\"type\":\"Copied\"} "
  Spec.it s "ChosenByController" $
    CommonSpec.assertCodec s CopyTargets.codec CopyTargets.ChosenByController " {\"type\":\"ChosenByController\"} "
  Spec.it s "ForEach" $
    CommonSpec.assertCodec
      s
      CopyTargets.codec
      (CopyTargets.ForEach (ObjectRef.AllOf (ObjectRef.EachMatching (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)) :| [ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.AnyPlayer) Nothing Nothing)])))
      " {\"type\":\"ForEach\",\"value\":{\"type\":\"AllOf\",\"value\":[{\"type\":\"EachMatching\",\"value\":{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"You\"}}},{\"type\":\"Players\",\"value\":{\"players\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}}}]}} "
  Spec.it s "Stated" $
    CommonSpec.assertCodec
      s
      CopyTargets.codec
      (CopyTargets.Stated (ObjectRef.EachMatching Filter.IsSource))
      " {\"type\":\"Stated\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"IsSource\"}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CopyTargets.codec
