{-# LANGUAGE Safe #-}

module Parun.Codec.RepeatSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Repeat as Repeat
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Again as Again
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Repeat as Repeat
import qualified Parun.Types.SlotName as SlotName

-- | Instantiated at 'Text.Text' for Parun.Codec.ForEachSpec's reason.
codec :: Codec.Codec (Repeat.Repeat Text.Text)
codec = Repeat.codec Common.text

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Repeat" $ do
  -- Trade Secrets' shape: the target opponent chooses.
  Spec.it s "MkRepeat" $
    CommonSpec.assertCodec
      s
      codec
      ( Repeat.MkRepeat
          { Repeat.again = Again.AskPlayer (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))),
            Repeat.body = Seq.fromList [Text.pack "they draw", Text.pack "you draw"],
            Repeat.ifDone = Seq.empty,
            Repeat.gate = Nothing,
            Repeat.otherChooser = Nothing,
            Repeat.ifAgain = Seq.empty,
            Repeat.payGate = Nothing,
            Repeat.across = Set.empty
          }
      )
      " {\"again\":{\"type\":\"AskPlayer\",\"value\":{\"type\":\"InSlot\",\"value\":\"target\"}},\"body\":[\"they draw\",\"you draw\"]} "
  -- Delina, Wild Mage's shape: asked only on a roll of 15 or more.
  Spec.it s "MkRepeat with a gate" $
    CommonSpec.assertCodec
      s
      codec
      ( Repeat.MkRepeat
          { Repeat.again = Again.AskPlayer (PlayerRef.Relative PlayerRelation.You),
            Repeat.body = Seq.fromList [Text.pack "roll", Text.pack "copy"],
            Repeat.ifDone = Seq.empty,
            Repeat.gate = Just (Condition.Compares (Compares.MkCompares (Quantity.InSlot (SlotName.MkSlotName (Text.pack "result"))) Comparison.AtLeast (Quantity.Literal 15))),
            Repeat.otherChooser = Nothing,
            Repeat.ifAgain = Seq.empty,
            Repeat.payGate = Nothing,
            Repeat.across = Set.empty
          }
      )
      " {\"again\":{\"type\":\"AskPlayer\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"body\":[\"roll\",\"copy\"],\"gate\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"InSlot\",\"value\":\"result\"},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":15}}}} "
  -- Game of Chaos's shape: the gate picks who is asked, and going again first
  -- doubles the stakes.
  Spec.it s "MkRepeat with another chooser and instructions before each further run" $
    CommonSpec.assertCodec
      s
      codec
      ( Repeat.MkRepeat
          { Repeat.again = Again.AskPlayer (PlayerRef.Relative PlayerRelation.You),
            Repeat.body = Seq.singleton (Text.pack "flip"),
            Repeat.ifDone = Seq.empty,
            Repeat.gate = Just (Condition.Compares (Compares.MkCompares (Quantity.InSlot (SlotName.MkSlotName (Text.pack "won"))) Comparison.AtLeast (Quantity.Literal 1))),
            Repeat.otherChooser = Just (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))),
            Repeat.ifAgain = Seq.singleton (Text.pack "double"),
            Repeat.payGate = Nothing,
            Repeat.across = Set.empty
          }
      )
      " {\"again\":{\"type\":\"AskPlayer\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"body\":[\"flip\"],\"gate\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"InSlot\",\"value\":\"won\"},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":1}}},\"otherChooser\":{\"type\":\"InSlot\",\"value\":\"target\"},\"ifAgain\":[\"double\"]} "
  -- Another Round's shape: X more runs, nobody asked.
  Spec.it s "MkRepeat with a count" $
    CommonSpec.assertCodec
      s
      codec
      ( Repeat.MkRepeat
          { Repeat.again = Again.MoreTimes (Quantity.InSlot (SlotName.MkSlotName (Text.pack "X"))),
            Repeat.body = Seq.fromList [Text.pack "exile", Text.pack "return"],
            Repeat.ifDone = Seq.empty,
            Repeat.gate = Nothing,
            Repeat.otherChooser = Nothing,
            Repeat.ifAgain = Seq.empty,
            Repeat.payGate = Nothing,
            Repeat.across = Set.empty
          }
      )
      " {\"again\":{\"type\":\"MoreTimes\",\"value\":{\"type\":\"InSlot\",\"value\":\"X\"}},\"body\":[\"exile\",\"return\"]} "
  -- Shrouded Lore's shape: paying {1} is going again.
  Spec.it s "MkRepeat with a pay gate" $
    CommonSpec.assertCodec
      s
      codec
      ( Repeat.MkRepeat
          { Repeat.again = Again.AskPlayer (PlayerRef.Relative PlayerRelation.You),
            Repeat.body = Seq.singleton (Text.pack "choose"),
            Repeat.ifDone = Seq.empty,
            Repeat.gate = Nothing,
            Repeat.otherChooser = Nothing,
            Repeat.ifAgain = Seq.empty,
            Repeat.payGate =
              Just
                PayGate.MkPayGate
                  { PayGate.payer = PlayerRef.Relative PlayerRelation.You,
                    PayGate.grouping = PayerGrouping.Severally,
                    PayGate.cost = CostChoice.MkCostChoice (Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1]), Cost.components = []} :| []),
                    PayGate.basis = Nothing,
                    PayGate.branch = PayBranch.IfPaid Nothing,
                    PayGate.obligation = PayObligation.Optional,
                    PayGate.perEach = Nothing,
                    PayGate.x = Nothing,
                    PayGate.offeredAt = Nothing,
                    PayGate.marks = Map.empty
                  },
            Repeat.across = Set.empty
          }
      )
      " {\"again\":{\"type\":\"AskPlayer\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"body\":[\"choose\"],\"payGate\":{\"payer\":{\"type\":\"Relative\",\"value\":\"You\"},\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":1}]},\"branch\":\"IfPaid\"}} "
  -- Dance with Calamity's shape: a slot joined across runs.
  Spec.it s "MkRepeat with across" $
    CommonSpec.assertCodec
      s
      codec
      ( Repeat.MkRepeat
          { Repeat.again = Again.AskPlayer (PlayerRef.Relative PlayerRelation.You),
            Repeat.body = Seq.singleton (Text.pack "exile"),
            Repeat.ifDone = Seq.empty,
            Repeat.gate = Nothing,
            Repeat.otherChooser = Nothing,
            Repeat.ifAgain = Seq.empty,
            Repeat.payGate = Nothing,
            Repeat.across = Set.singleton (SlotName.MkSlotName (Text.pack "exiled"))
          }
      )
      " {\"again\":{\"type\":\"AskPlayer\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"body\":[\"exile\"],\"across\":[\"exiled\"]} "
  -- Kindle the Carnage's shape: the body is a cost, and the rest its "if you do".
  Spec.it s "MkRepeat with ifDone" $
    CommonSpec.assertCodec
      s
      codec
      ( Repeat.MkRepeat
          { Repeat.again = Again.AskPlayer (PlayerRef.Relative PlayerRelation.You),
            Repeat.body = Seq.singleton (Text.pack "discard"),
            Repeat.ifDone = Seq.singleton (Text.pack "deal damage"),
            Repeat.gate = Nothing,
            Repeat.otherChooser = Nothing,
            Repeat.ifAgain = Seq.empty,
            Repeat.payGate = Nothing,
            Repeat.across = Set.empty
          }
      )
      " {\"again\":{\"type\":\"AskPlayer\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"body\":[\"discard\"],\"ifDone\":[\"deal damage\"]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
