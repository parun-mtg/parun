{-# LANGUAGE Safe #-}

module Parun.Codec.DestructionRSpec where

import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.DestructionR as DestructionR
import qualified Parun.Codec.Effect as Effect
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DestructionR" $ do
  -- CR 701.19a, "regenerate this creature": the rule names the subject.
  Spec.it s "MkDestructionR (no subject)" $
    CommonSpec.assertCodec
      s
      (DestructionR.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DestructionR.MkDestructionR {DestructionR.matching = Nothing, DestructionR.rewrite = DestructionRewrite.Regenerate Seq.Empty})
      " {\"rewrite\":{\"type\":\"Regenerate\"}} "
  -- CR 614.1a, Pyramids' "the next time target land would be destroyed".
  Spec.it s "MkDestructionR (a printed subject)" $
    CommonSpec.assertCodec
      s
      (DestructionR.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      (DestructionR.MkDestructionR {DestructionR.matching = Just (Filter.IsBound (SlotName.MkSlotName (Text.pack "land"))), DestructionR.rewrite = DestructionRewrite.Heal Nothing})
      " {\"matching\":{\"type\":\"IsBound\",\"value\":\"land\"},\"rewrite\":{\"type\":\"Heal\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (DestructionR.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
