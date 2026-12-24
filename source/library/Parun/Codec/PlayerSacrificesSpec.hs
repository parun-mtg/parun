{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerSacrificesSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerSacrifices as PlayerSacrifices
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerSacrifices" $ do
  -- CR 701.21: the players the reference names each sacrifice this many
  -- permanents matching the filter -- the filter, not the reference, says which
  -- permanents qualify.
  Spec.it s "MkPlayerSacrifices, all three keys" $
    CommonSpec.assertCodec
      s
      PlayerSacrifices.codec
      ( PlayerSacrifices.MkPlayerSacrifices
          { PlayerSacrifices.players = PlayerRef.EachInSlot (SlotName.MkSlotName (Text.pack "player")),
            PlayerSacrifices.who = Nothing,
            PlayerSacrifices.filter = Filter.HasCardType CardType.Creature,
            PlayerSacrifices.also = [],
            PlayerSacrifices.quantity = Quantity.Literal 1,
            PlayerSacrifices.permanents = Nothing,
            PlayerSacrifices.buried = Nothing,
            PlayerSacrifices.selection = CardSelection.ByChoice
          }
      )
      " {\"players\":{\"type\":\"EachInSlot\",\"value\":\"player\"},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"quantity\":{\"type\":\"Literal\",\"value\":1}} "
  -- CR 608.2h: the permanents sacrificed, bound for a later read (Consume).
  Spec.it s "MkPlayerSacrifices, with permanents" $
    CommonSpec.assertCodec
      s
      PlayerSacrifices.codec
      ( PlayerSacrifices.MkPlayerSacrifices
          { PlayerSacrifices.players = PlayerRef.EachInSlot (SlotName.MkSlotName (Text.pack "player")),
            PlayerSacrifices.who = Nothing,
            PlayerSacrifices.filter = Filter.HasCardType CardType.Creature,
            PlayerSacrifices.also = [],
            PlayerSacrifices.quantity = Quantity.Literal 1,
            PlayerSacrifices.permanents = Just (SlotName.MkSlotName (Text.pack "sacrificed")),
            PlayerSacrifices.buried = Nothing,
            PlayerSacrifices.selection = CardSelection.ByChoice
          }
      )
      " {\"players\":{\"type\":\"EachInSlot\",\"value\":\"player\"},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"permanents\":\"sacrificed\"} "
  -- CR 400.7j: the cards put into a graveyard, an independent key (Eumidian
  -- Wastewaker).
  Spec.it s "MkPlayerSacrifices, with buried" $
    CommonSpec.assertCodec
      s
      PlayerSacrifices.codec
      ( PlayerSacrifices.MkPlayerSacrifices
          { PlayerSacrifices.players = PlayerRef.EachInSlot (SlotName.MkSlotName (Text.pack "player")),
            PlayerSacrifices.who = Nothing,
            PlayerSacrifices.filter = Filter.HasCardType CardType.Creature,
            PlayerSacrifices.also = [],
            PlayerSacrifices.quantity = Quantity.Literal 1,
            PlayerSacrifices.permanents = Nothing,
            PlayerSacrifices.buried = Just (SlotName.MkSlotName (Text.pack "buried")),
            PlayerSacrifices.selection = CardSelection.ByChoice
          }
      )
      " {\"players\":{\"type\":\"EachInSlot\",\"value\":\"player\"},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"buried\":\"buried\"} "
  -- The players narrowed by a player Filter (Desolation).
  Spec.it s "MkPlayerSacrifices, with who" $
    CommonSpec.assertCodec
      s
      PlayerSacrifices.codec
      ( PlayerSacrifices.MkPlayerSacrifices
          { PlayerSacrifices.players = PlayerRef.Relative PlayerRelation.AnyPlayer,
            PlayerSacrifices.who = Just (Filter.TappedForManaThisTurn (Filter.HasCardType CardType.Land)),
            PlayerSacrifices.filter = Filter.HasCardType CardType.Land,
            PlayerSacrifices.also = [],
            PlayerSacrifices.quantity = Quantity.Literal 1,
            PlayerSacrifices.permanents = Nothing,
            PlayerSacrifices.buried = Nothing,
            PlayerSacrifices.selection = CardSelection.ByChoice
          }
      )
      " {\"players\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"},\"who\":{\"type\":\"TappedForManaThisTurn\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"quantity\":{\"type\":\"Literal\",\"value\":1}} "
  -- CR 701.21a with nobody choosing (Tyrant of Discord).
  Spec.it s "MkPlayerSacrifices, at random" $
    CommonSpec.assertCodec
      s
      PlayerSacrifices.codec
      ( PlayerSacrifices.MkPlayerSacrifices
          { PlayerSacrifices.players = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            PlayerSacrifices.who = Nothing,
            PlayerSacrifices.filter = Filter.And [],
            PlayerSacrifices.also = [],
            PlayerSacrifices.quantity = Quantity.Literal 1,
            PlayerSacrifices.permanents = Just (SlotName.MkSlotName (Text.pack "sacrificed")),
            PlayerSacrifices.buried = Nothing,
            PlayerSacrifices.selection = CardSelection.AtRandom
          }
      )
      " {\"players\":{\"type\":\"InSlot\",\"value\":\"target\"},\"filter\":{\"type\":\"And\",\"value\":[]},\"quantity\":{\"type\":\"Literal\",\"value\":1},\"permanents\":\"sacrificed\",\"selection\":\"AtRandom\"} "
  Spec.it s "MkPlayerSacrifices, with also" $
    CommonSpec.assertCodec
      s
      PlayerSacrifices.codec
      ( PlayerSacrifices.MkPlayerSacrifices
          { PlayerSacrifices.players = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            PlayerSacrifices.who = Nothing,
            PlayerSacrifices.filter = Filter.HasCardType CardType.Creature,
            PlayerSacrifices.also = [Filter.HasCardType CardType.Land],
            PlayerSacrifices.quantity = Quantity.Literal 1,
            PlayerSacrifices.permanents = Nothing,
            PlayerSacrifices.buried = Nothing,
            PlayerSacrifices.selection = CardSelection.ByChoice
          }
      )
      " {\"players\":{\"type\":\"InSlot\",\"value\":\"target\"},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"also\":[{\"type\":\"HasCardType\",\"value\":\"Land\"}],\"quantity\":{\"type\":\"Literal\",\"value\":1}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PlayerSacrifices.codec
