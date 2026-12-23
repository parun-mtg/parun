{-# LANGUAGE Safe #-}

module Parun.Codec.ActOnPermanentsSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ActOnPermanents as ActOnPermanents
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActOnPermanents as ActOnPermanents
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.EntryAct as EntryAct
import qualified Parun.Types.EntryExtent as EntryExtent
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SacrificeCause as SacrificeCause
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ActOnPermanents" $ do
  Spec.it s "MkActOnPermanents, a counter kind stated" $
    CommonSpec.assertCodec
      s
      ActOnPermanents.codec
      ( ActOnPermanents.MkActOnPermanents
          { ActOnPermanents.each = Quantity.Literal 1,
            ActOnPermanents.filter = Filter.HasCardType CardType.Creature,
            ActOnPermanents.kind = Just CounterKind.PlusOnePlusOne,
            ActOnPermanents.act = EntryAct.Sacrifice SacrificeCause.Ordinary,
            ActOnPermanents.extent = EntryExtent.AnyNumber,
            ActOnPermanents.size = Nothing
          }
      )
      " {\"act\":{\"type\":\"Sacrifice\",\"value\":\"Ordinary\"},\"each\":{\"type\":\"Literal\",\"value\":1},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"kind\":{\"type\":\"PlusOnePlusOne\"}} "
  -- The key is REQUIRED rather than elided: a null is a real answer here (the
  -- sacrifice places no counters), not an absence.
  Spec.it s "MkActOnPermanents, no counter kind" $
    CommonSpec.assertCodec
      s
      ActOnPermanents.codec
      ( ActOnPermanents.MkActOnPermanents
          { ActOnPermanents.each = Quantity.Literal 1,
            ActOnPermanents.filter = Filter.HasCardType CardType.Creature,
            ActOnPermanents.kind = Nothing,
            ActOnPermanents.act = EntryAct.Sacrifice SacrificeCause.Ordinary,
            ActOnPermanents.extent = EntryExtent.AnyNumber,
            ActOnPermanents.size = Nothing
          }
      )
      " {\"act\":{\"type\":\"Sacrifice\",\"value\":\"Ordinary\"},\"each\":{\"type\":\"Literal\",\"value\":1},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"kind\":null} "
  -- CR 702.82a's devour 3: the multiplier is on the wire, so a row that scales
  -- and one that does not are different values.
  Spec.it s "MkActOnPermanents, a per-sacrifice multiplier" $
    CommonSpec.assertCodec
      s
      ActOnPermanents.codec
      ( ActOnPermanents.MkActOnPermanents
          { ActOnPermanents.each = Quantity.Literal 3,
            ActOnPermanents.filter = Filter.HasCardType CardType.Creature,
            ActOnPermanents.kind = Just CounterKind.PlusOnePlusOne,
            ActOnPermanents.act = EntryAct.Sacrifice SacrificeCause.Ordinary,
            ActOnPermanents.extent = EntryExtent.AnyNumber,
            ActOnPermanents.size = Nothing
          }
      )
      " {\"act\":{\"type\":\"Sacrifice\",\"value\":\"Ordinary\"},\"each\":{\"type\":\"Literal\",\"value\":3},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"kind\":{\"type\":\"PlusOnePlusOne\"}} "
  -- CR 702.82b restated as N (Thromok the Insatiable): the multiplier names the
  -- slot the sacrifice itself writes, so the counters are the count squared.
  Spec.it s "MkActOnPermanents, a multiplier naming the sacrifice's own count" $
    CommonSpec.assertCodec
      s
      ActOnPermanents.codec
      ( ActOnPermanents.MkActOnPermanents
          { ActOnPermanents.each = Quantity.InSlot (SlotName.MkSlotName (Text.pack "thatMany")),
            ActOnPermanents.filter = Filter.HasCardType CardType.Creature,
            ActOnPermanents.kind = Just CounterKind.PlusOnePlusOne,
            ActOnPermanents.act = EntryAct.Sacrifice SacrificeCause.Ordinary,
            ActOnPermanents.extent = EntryExtent.AnyNumber,
            ActOnPermanents.size = Nothing
          }
      )
      " {\"act\":{\"type\":\"Sacrifice\",\"value\":\"Ordinary\"},\"each\":{\"type\":\"InSlot\",\"value\":\"thatMany\"},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"kind\":{\"type\":\"PlusOnePlusOne\"}} "
  -- CR 702.82b: the row a devour keyword mints, whose sacrifices are devoured.
  Spec.it s "MkActOnPermanents, a devour row" $
    CommonSpec.assertCodec
      s
      ActOnPermanents.codec
      ( ActOnPermanents.MkActOnPermanents
          { ActOnPermanents.each = Quantity.Literal 1,
            ActOnPermanents.filter = Filter.HasCardType CardType.Creature,
            ActOnPermanents.kind = Just CounterKind.PlusOnePlusOne,
            ActOnPermanents.act = EntryAct.Sacrifice SacrificeCause.Devour,
            ActOnPermanents.extent = EntryExtent.AnyNumber,
            ActOnPermanents.size = Nothing
          }
      )
      " {\"act\":{\"type\":\"Sacrifice\",\"value\":\"Devour\"},\"each\":{\"type\":\"Literal\",\"value\":1},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"kind\":{\"type\":\"PlusOnePlusOne\"}} "
  -- CR 614.1a: Sheltered Valley's row, every matching permanent and no choice.
  Spec.it s "MkActOnPermanents, every matching permanent" $
    CommonSpec.assertCodec
      s
      ActOnPermanents.codec
      ( ActOnPermanents.MkActOnPermanents
          { ActOnPermanents.each = Quantity.Literal 1,
            ActOnPermanents.filter = Filter.HasCardType CardType.Land,
            ActOnPermanents.kind = Nothing,
            ActOnPermanents.act = EntryAct.Sacrifice SacrificeCause.Ordinary,
            ActOnPermanents.extent = EntryExtent.EveryMatching,
            ActOnPermanents.size = Nothing
          }
      )
      " {\"act\":{\"type\":\"Sacrifice\",\"value\":\"Ordinary\"},\"each\":{\"type\":\"Literal\",\"value\":1},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"kind\":null,\"extent\":\"EveryMatching\"} "
  -- CR 122.1: Sin, Unending Cataclysm's row, counters removed.
  Spec.it s "MkActOnPermanents, counters removed" $
    CommonSpec.assertCodec
      s
      ActOnPermanents.codec
      ( ActOnPermanents.MkActOnPermanents
          { ActOnPermanents.each = Quantity.Literal 2,
            ActOnPermanents.filter = Filter.HasCardType CardType.Creature,
            ActOnPermanents.kind = Just CounterKind.PlusOnePlusOne,
            ActOnPermanents.act = EntryAct.RemoveCounters,
            ActOnPermanents.extent = EntryExtent.AnyNumber,
            ActOnPermanents.size = Nothing
          }
      )
      " {\"act\":{\"type\":\"RemoveCounters\"},\"each\":{\"type\":\"Literal\",\"value\":2},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"kind\":{\"type\":\"PlusOnePlusOne\"}} "
  -- CR 613.2a: the size Dracoplasm becomes, power and toughness told apart.
  Spec.it s "MkActOnPermanents, a size" $
    CommonSpec.assertCodec
      s
      ActOnPermanents.codec
      ( ActOnPermanents.MkActOnPermanents
          { ActOnPermanents.each = Quantity.Literal 1,
            ActOnPermanents.filter = Filter.HasCardType CardType.Creature,
            ActOnPermanents.kind = Nothing,
            ActOnPermanents.act = EntryAct.Sacrifice SacrificeCause.Ordinary,
            ActOnPermanents.extent = EntryExtent.AnyNumber,
            ActOnPermanents.size = Just (CharacteristicPT.MkCharacteristicPT (Quantity.Literal 2) (Quantity.Literal 3))
          }
      )
      " {\"act\":{\"type\":\"Sacrifice\",\"value\":\"Ordinary\"},\"each\":{\"type\":\"Literal\",\"value\":1},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"kind\":null,\"size\":{\"power\":{\"type\":\"Literal\",\"value\":2},\"toughness\":{\"type\":\"Literal\",\"value\":3}}} "

  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ActOnPermanents.codec
