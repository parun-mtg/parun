{-# LANGUAGE Safe #-}

module Parun.Codec.MoveSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Move as Move
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Activation as Activation.Type
import qualified Parun.Types.Answer as Answer.Type
import qualified Parun.Types.Casting as Casting.Type
import qualified Parun.Types.ChangeWord as ChangeWord.Type
import qualified Parun.Types.Choices as Choices.Type
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Move as Move.Type
import qualified Parun.Types.OptionalDecision as OptionalDecision.Type
import qualified Parun.Types.Paying as Paying.Type
import qualified Parun.Types.PaymentDecision as PaymentDecision.Type
import qualified Parun.Types.Reference as Reference.Type
import qualified Parun.Types.Reply as Reply.Type
import qualified Parun.Types.SlotName as SlotName.Type
import qualified Parun.Types.Subtype as Subtype.Type
import qualified Parun.Types.Taking as Taking.Type
import qualified Parun.Types.TextWord as TextWord.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Move" $ do
  Spec.it s "Cast" $
    CommonSpec.assertCodec s Move.codec (Move.Type.Cast (Casting.Type.MkCasting (ref "bolt") Choices.Type.none Nothing Nothing)) " {\"Cast\":{\"object\":\"$bolt\"}} "
  Spec.it s "PlayLand" $
    CommonSpec.assertCodec s Move.codec (Move.Type.PlayLand (ref "land")) " {\"PlayLand\":\"$land\"} "
  Spec.it s "Activate" $
    CommonSpec.assertCodec s Move.codec (Move.Type.Activate (Activation.Type.MkActivation (ref "stone") Nothing Choices.Type.none)) " {\"Activate\":{\"object\":\"$stone\"}} "
  Spec.it s "Attack" $
    CommonSpec.assertCodec s Move.codec (Move.Type.Attack (Seq.fromList [ref "bear", ref "wolf"])) " {\"Attack\":[\"$bear\",\"$wolf\"]} "
  Spec.it s "Block is keyed by blocker" $
    CommonSpec.assertCodec s Move.codec (Move.Type.Block (Map.singleton (ref "wall") (Set.singleton (ref "bear")))) " {\"Block\":{\"$wall\":[\"$bear\"]}} "
  Spec.it s "AssignDamage is keyed by recipient" $
    CommonSpec.assertCodec s Move.codec (Move.Type.AssignDamage (Map.fromList [(ref "first", 1), (ref "second", 1)])) " {\"AssignDamage\":{\"$first\":1,\"$second\":1}} "
  Spec.it s "ChooseDefender" $
    CommonSpec.assertCodec s Move.codec (Move.Type.ChooseDefender (Label.Type.MkLabel (Text.pack "bob"))) " {\"ChooseDefender\":\"bob\"} "
  Spec.it s "ChooseAttackTarget" $
    CommonSpec.assertCodec s Move.codec (Move.Type.ChooseAttackTarget (ref "bob")) " {\"ChooseAttackTarget\":\"$bob\"} "
  Spec.it s "OrderTimestamps" $
    CommonSpec.assertCodec s Move.codec (Move.Type.OrderTimestamps (Seq.fromList [ref "first", ref "second"])) " {\"OrderTimestamps\":[\"$first\",\"$second\"]} "
  Spec.it s "ChooseOptional" $
    CommonSpec.assertCodec s Move.codec (Move.Type.ChooseOptional OptionalDecision.Type.Exercises) " {\"ChooseOptional\":\"Exercises\"} "
  Spec.it s "ChooseToPay" $
    CommonSpec.assertCodec s Move.codec (Move.Type.ChooseToPay (Paying.Type.MkPaying PaymentDecision.Type.Pays Choices.Type.none)) " {\"ChooseToPay\":{\"decision\":\"Pays\"}} "
  Spec.it s "ChooseTargets is keyed by slot" $
    CommonSpec.assertCodec s Move.codec (Move.Type.ChooseTargets (Map.singleton (SlotName.Type.MkSlotName (Text.pack "target")) (Seq.singleton (ref "moon")))) " {\"ChooseTargets\":{\"target\":[\"$moon\"]}} "
  Spec.it s "OrderTriggers, null for a sourceless trigger" $
    CommonSpec.assertCodec s Move.codec (Move.Type.OrderTriggers (Seq.fromList [Just (ref "ghoul"), Nothing])) " {\"OrderTriggers\":[\"$ghoul\",null]} "
  Spec.it s "ChooseCopyTarget" $
    CommonSpec.assertCodec s Move.codec (Move.Type.ChooseCopyTarget (Just (ref "bear"))) " {\"ChooseCopyTarget\":\"$bear\"} "
  Spec.it s "ChooseCopyTarget declined" $
    CommonSpec.assertCodec s Move.codec (Move.Type.ChooseCopyTarget Nothing) " {\"ChooseCopyTarget\":null} "
  Spec.it s "Answer" $
    CommonSpec.assertCodec s Move.codec (Move.Type.Answer (Answer.Type.MkAnswer (Text.pack "ChooseDiscard") (Reply.Type.Array [Reply.Type.Text (Text.pack "@card")]) False)) " {\"Answer\":{\"prompt\":\"ChooseDiscard\",\"with\":[\"@card\"]}} "
  Spec.it s "ChooseWordSwap" $
    CommonSpec.assertCodec s Move.codec (Move.Type.ChooseWordSwap (ChangeWord.Type.MkChangeWord (TextWord.Type.SubtypeWord (Subtype.Type.Listed ListedSubtype.Goblin)) (TextWord.Type.SubtypeWord (Subtype.Type.Listed ListedSubtype.Elf)))) " {\"ChooseWordSwap\":{\"from\":{\"type\":\"Goblin\"},\"to\":{\"type\":\"Elf\"}}} "
  Spec.it s "Take" $
    CommonSpec.assertCodec s Move.codec (Move.Type.Take (Taking.Type.MkTaking (Text.pack "TurnFaceUp $piker Manifest") Choices.Type.none)) " {\"Take\":{\"action\":\"TurnFaceUp $piker Manifest\"}} "

  Spec.it s "Concede" $
    CommonSpec.assertCodec s Move.codec Move.Type.Concede " \"Concede\" "
  Spec.it s "Pass" $
    CommonSpec.assertCodec s Move.codec Move.Type.Pass " \"Pass\" "

ref :: String -> Reference.Type.Reference
ref = Reference.Type.Labelled . Label.Type.MkLabel . Text.pack
