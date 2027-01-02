{-# LANGUAGE Safe #-}

module Parun.Codec.LifeLossRewriteSpec where

import qualified Data.Sequence as Seq
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.Effect as Effect
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.Codec.LifeLossRewrite as LifeLossRewrite
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Effect as Effect.Type
import qualified Parun.Types.LifeLossRewrite as LifeLossRewrite
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Scaling as Scaling

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LifeLossRewrite" $ do
  -- Worship's "reduces it to 1 instead".
  Spec.it s "LeaveAtLeast" $
    CommonSpec.assertCodec
      s
      (LifeLossRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (LifeLossRewrite.LeaveAtLeast 1)
      " {\"type\":\"LeaveAtLeast\",\"value\":1} "
  -- Bloodletter of Aclazotz' "they lose twice that much life instead".
  Spec.it s "Scaled" $
    CommonSpec.assertCodec
      s
      (LifeLossRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (LifeLossRewrite.Scaled (Scaling.Multiply 2))
      " {\"type\":\"Scaled\",\"value\":{\"type\":\"Multiply\",\"value\":2}} "
  -- Ashiok, Wicked Manipulator's "exile that many cards from the top of your
  -- library instead".
  Spec.it s "ExileFromTopOfYourLibrary" $
    CommonSpec.assertCodec
      s
      (LifeLossRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      LifeLossRewrite.ExileFromTopOfYourLibrary
      " {\"type\":\"ExileFromTopOfYourLibrary\"} "
  -- Strong, the Brutish Thespian's "you gain life rather than lose life from
  -- radiation".
  Spec.it s "GainInstead" $
    CommonSpec.assertCodec
      s
      (LifeLossRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      LifeLossRewrite.GainInstead
      " {\"type\":\"GainInstead\"} "
  -- Enduring Angel's "instead transform this creature and your life total
  -- becomes 3".
  Spec.it s "TransformSourceOrLose" $
    CommonSpec.assertCodec
      s
      (LifeLossRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (LifeLossRewrite.TransformSourceOrLose 3)
      " {\"type\":\"TransformSourceOrLose\",\"value\":3} "
  -- CR 118.12: Lich's Duel Mastery's "If you can't" after the effects.
  Spec.it s "RunEffects" $
    CommonSpec.assertCodec
      s
      (LifeLossRewrite.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (LifeLossRewrite.RunEffects (Seq.fromList [Effect.Type.Proliferate Nothing]) (Seq.fromList [Effect.Type.LoseGame (PlayerRef.Relative PlayerRelation.You)]))
      " {\"type\":\"RunEffects\",\"value\":{\"effects\":[{\"type\":\"Proliferate\"}],\"ifCant\":[{\"type\":\"LoseGame\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}]}} "
