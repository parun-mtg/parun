{-# LANGUAGE Safe #-}
{-# LANGUAGE ScopedTypeVariables #-}

module Parun.Codec.AttackedSubjectSpec where

import qualified Data.Either as Either
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackedSubject as AttackedSubject
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackedSubject as AttackedSubject
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.CrownHeld as CrownHeld
import qualified Parun.Types.CrownMoment as CrownMoment
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.SourcePlayer as SourcePlayer

spec :: forall m n. (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s =
  let rejects :: (Stack.HasCallStack) => String -> m ()
      rejects json =
        Spec.assertBool
          s
          (Either.isLeft (Codec.decode AttackedSubject.codec =<< Common.parse (Text.pack json)))
          "expected a decode failure"
   in Spec.describe s "Parun.Codec.AttackedSubject" $ do
        Spec.it s "Related" $
          CommonSpec.assertCodec s AttackedSubject.codec (AttackedSubject.Related PlayerRelation.You (Set.singleton AttackTargetKind.OfPlayer)) " {\"type\":\"Related\",\"value\":{\"relation\":\"You\"}} "
        Spec.it s "Related with a planeswalker" $
          CommonSpec.assertCodec s AttackedSubject.codec (AttackedSubject.Related PlayerRelation.AnyPlayer (Set.fromList [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker])) " {\"type\":\"Related\",\"value\":{\"kinds\":[\"OfPlayer\",\"OfPlaneswalker\"],\"relation\":\"AnyPlayer\"}} "
        Spec.it s "rejects a battle" $ rejects "{\"type\":\"Related\",\"value\":{\"kinds\":[\"OfPlayer\",\"OfBattle\"],\"relation\":\"AnyPlayer\"}}"
        Spec.it s "rejects no kind" $ rejects "{\"type\":\"Related\",\"value\":{\"kinds\":[],\"relation\":\"AnyPlayer\"}}"
        Spec.it s "NamedBySource Enchanted" $
          CommonSpec.assertCodec s AttackedSubject.codec (AttackedSubject.NamedBySource SourcePlayer.Enchanted (Set.singleton AttackTargetKind.OfPlayer)) " {\"type\":\"NamedBySource\",\"value\":{\"player\":{\"type\":\"Enchanted\"}}} "
        Spec.it s "NamedBySource Chosen" $
          CommonSpec.assertCodec s AttackedSubject.codec (AttackedSubject.NamedBySource SourcePlayer.Chosen (Set.singleton AttackTargetKind.OfPlayer)) " {\"type\":\"NamedBySource\",\"value\":{\"player\":{\"type\":\"Chosen\"}}} "
        Spec.it s "NamedBySource with a planeswalker" $
          CommonSpec.assertCodec s AttackedSubject.codec (AttackedSubject.NamedBySource SourcePlayer.Enchanted (Set.fromList [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker])) " {\"type\":\"NamedBySource\",\"value\":{\"kinds\":[\"OfPlayer\",\"OfPlaneswalker\"],\"player\":{\"type\":\"Enchanted\"}}} "
        Spec.it s "NamedBySource rejects a battle" $ rejects "{\"type\":\"NamedBySource\",\"value\":{\"kinds\":[\"OfPlayer\",\"OfBattle\"],\"player\":{\"type\":\"Enchanted\"}}}"
        Spec.it s "Source" $
          CommonSpec.assertCodec s AttackedSubject.codec AttackedSubject.Source " {\"type\":\"Source\"} "
        Spec.it s "PlayerWho" $
          CommonSpec.assertCodec
            s
            AttackedSubject.codec
            (AttackedSubject.PlayerWho (Condition.Compares (Compares.MkCompares (Quantity.IsMonarch (CrownHeld.MkCrownHeld SoleDesignation.Initiative PlayerRef.Candidate CrownMoment.Now)) Comparison.AtLeast (Quantity.Literal 1))))
            " {\"type\":\"PlayerWho\",\"value\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"IsMonarch\",\"value\":{\"crown\":\"Initiative\",\"player\":{\"type\":\"Candidate\"}}},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":1}}}} "
        Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AttackedSubject.codec
