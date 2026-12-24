{-# LANGUAGE Safe #-}

module Parun.Codec.ChoosePermanentsSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChoosePermanents as ChoosePermanents
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.PickedAct as PickedAct
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChoosePermanents" $ do
  Spec.it s "MkChoosePermanents, the resolving controller choosing elides the chooser" $
    CommonSpec.assertCodec
      s
      ChoosePermanents.codec
      ( ChoosePermanents.MkChoosePermanents
          { ChoosePermanents.permanents = ChosenPermanents.MkChosenPermanents (Filter.HasCardType CardType.Creature) (PlayerRef.Relative PlayerRelation.You) (HowMany.UpTo Nothing) Nothing Zone.Battlefield Set.empty CardSelection.ByChoice Set.empty,
            ChoosePermanents.slot = SlotName.MkSlotName (Text.pack "chosen"),
            ChoosePermanents.pileChooser = Nothing,
            ChoosePermanents.rest = Nothing,
            ChoosePermanents.linked = False,
            ChoosePermanents.act = Nothing,
            ChoosePermanents.secret = False
          }
      )
      " {\"permanents\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"count\":{\"type\":\"UpTo\"}},\"slot\":\"chosen\"} "
  Spec.it s "MkChoosePermanents, another seat choosing up to two" $
    CommonSpec.assertCodec
      s
      ChoosePermanents.codec
      ( ChoosePermanents.MkChoosePermanents
          { ChoosePermanents.permanents = ChosenPermanents.MkChosenPermanents (Filter.HasCardType CardType.Creature) (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))) (HowMany.UpTo (Just (Quantity.Literal 2))) Nothing Zone.Battlefield Set.empty CardSelection.ByChoice Set.empty,
            ChoosePermanents.slot = SlotName.MkSlotName (Text.pack "chosen"),
            ChoosePermanents.pileChooser = Nothing,
            ChoosePermanents.rest = Nothing,
            ChoosePermanents.linked = False,
            ChoosePermanents.act = Nothing,
            ChoosePermanents.secret = False
          }
      )
      " {\"permanents\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"chooser\":{\"type\":\"InSlot\",\"value\":\"thatPlayer\"},\"count\":{\"type\":\"UpTo\",\"value\":{\"type\":\"Literal\",\"value\":2}}},\"slot\":\"chosen\"} "
  Spec.it s "MkChoosePermanents, a pile split whose piles a slot's seat chooses between" $
    CommonSpec.assertCodec
      s
      ChoosePermanents.codec
      ( ChoosePermanents.MkChoosePermanents
          { ChoosePermanents.permanents = ChosenPermanents.MkChosenPermanents (Filter.HasCardType CardType.Creature) (PlayerRef.Relative PlayerRelation.You) (HowMany.UpTo Nothing) Nothing Zone.Battlefield Set.empty CardSelection.ByChoice Set.empty,
            ChoosePermanents.slot = SlotName.MkSlotName (Text.pack "chosen"),
            ChoosePermanents.pileChooser = Just (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "defender"))),
            ChoosePermanents.rest = Nothing,
            ChoosePermanents.linked = False,
            ChoosePermanents.act = Nothing,
            ChoosePermanents.secret = False
          }
      )
      " {\"permanents\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"count\":{\"type\":\"UpTo\"}},\"slot\":\"chosen\",\"pileChooser\":{\"type\":\"InSlot\",\"value\":\"defender\"}} "
  Spec.it s "MkChoosePermanents, a division whose other pile is bound too" $
    CommonSpec.assertCodec
      s
      ChoosePermanents.codec
      ( ChoosePermanents.MkChoosePermanents
          { ChoosePermanents.permanents = ChosenPermanents.MkChosenPermanents (Filter.HasCardType CardType.Creature) (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "defender"))) (HowMany.UpTo Nothing) Nothing Zone.Battlefield Set.empty CardSelection.ByChoice Set.empty,
            ChoosePermanents.slot = SlotName.MkSlotName (Text.pack "left"),
            ChoosePermanents.pileChooser = Nothing,
            ChoosePermanents.rest = Just (SlotName.MkSlotName (Text.pack "right")),
            ChoosePermanents.linked = False,
            ChoosePermanents.act = Nothing,
            ChoosePermanents.secret = False
          }
      )
      " {\"permanents\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"chooser\":{\"type\":\"InSlot\",\"value\":\"defender\"},\"count\":{\"type\":\"UpTo\"}},\"slot\":\"left\",\"rest\":\"right\"} "
  Spec.it s "MkChoosePermanents, a choice a linked ability reads back (CR 607.2d)" $
    CommonSpec.assertCodec
      s
      ChoosePermanents.codec
      ( ChoosePermanents.MkChoosePermanents
          { ChoosePermanents.permanents = ChosenPermanents.MkChosenPermanents (Filter.HasCardType CardType.Creature) (PlayerRef.Relative PlayerRelation.You) HowMany.one Nothing Zone.Battlefield Set.empty CardSelection.ByChoice Set.empty,
            ChoosePermanents.slot = SlotName.MkSlotName (Text.pack "chosen"),
            ChoosePermanents.pileChooser = Nothing,
            ChoosePermanents.rest = Nothing,
            ChoosePermanents.linked = True,
            ChoosePermanents.act = Nothing,
            ChoosePermanents.secret = False
          }
      )
      " {\"permanents\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"slot\":\"chosen\",\"linked\":true} "
  Spec.it s "MkChoosePermanents, a permanent chosen at random" $
    CommonSpec.assertCodec
      s
      ChoosePermanents.codec
      ( ChoosePermanents.MkChoosePermanents
          { ChoosePermanents.permanents = ChosenPermanents.MkChosenPermanents (Filter.HasCardType CardType.Creature) (PlayerRef.Relative PlayerRelation.You) HowMany.one Nothing Zone.Battlefield Set.empty CardSelection.AtRandom Set.empty,
            ChoosePermanents.slot = SlotName.MkSlotName (Text.pack "chosen"),
            ChoosePermanents.pileChooser = Nothing,
            ChoosePermanents.rest = Nothing,
            ChoosePermanents.linked = False,
            ChoosePermanents.act = Nothing,
            ChoosePermanents.secret = False
          }
      )
      " {\"permanents\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"selection\":\"AtRandom\"},\"slot\":\"chosen\"} "
  Spec.it s "MkChoosePermanents, a permanent chosen to be exiled" $
    CommonSpec.assertCodec
      s
      ChoosePermanents.codec
      ( ChoosePermanents.MkChoosePermanents
          { ChoosePermanents.permanents = ChosenPermanents.MkChosenPermanents (Filter.HasCardType CardType.Creature) (PlayerRef.Relative PlayerRelation.You) HowMany.one Nothing Zone.Battlefield Set.empty CardSelection.ByChoice Set.empty,
            ChoosePermanents.slot = SlotName.MkSlotName (Text.pack "chosen"),
            ChoosePermanents.pileChooser = Nothing,
            ChoosePermanents.rest = Nothing,
            ChoosePermanents.linked = False,
            ChoosePermanents.act = Just (PickedAct.Caused CausedAct.Exile),
            ChoosePermanents.secret = False
          }
      )
      " {\"permanents\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"slot\":\"chosen\",\"act\":\"Exile\"} "
  Spec.it s "MkChoosePermanents, a secret pick" $
    CommonSpec.assertCodec
      s
      ChoosePermanents.codec
      ( ChoosePermanents.MkChoosePermanents
          { ChoosePermanents.permanents = ChosenPermanents.MkChosenPermanents (Filter.HasCardType CardType.Creature) (PlayerRef.Relative PlayerRelation.You) HowMany.one Nothing Zone.Battlefield Set.empty CardSelection.ByChoice Set.empty,
            ChoosePermanents.slot = SlotName.MkSlotName (Text.pack "chosen"),
            ChoosePermanents.pileChooser = Nothing,
            ChoosePermanents.rest = Nothing,
            ChoosePermanents.linked = False,
            ChoosePermanents.act = Nothing,
            ChoosePermanents.secret = True
          }
      )
      " {\"permanents\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"slot\":\"chosen\",\"secret\":true} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ChoosePermanents.codec
