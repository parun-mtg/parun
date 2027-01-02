{-# LANGUAGE Safe #-}

module Parun.Codec.CopyDomainSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CopyDomain as CopyDomain
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CopyDomain" $ do
  Spec.it s "InZone (Superior Spider-Man)" $
    CommonSpec.assertCodec s CopyDomain.codec (CopyDomain.InZone Zone.Graveyard) " {\"type\":\"InZone\",\"value\":\"Graveyard\"} "
  Spec.it s "InPile (Dinosaur Headdress)" $
    CommonSpec.assertCodec s CopyDomain.codec (CopyDomain.InPile ExiledPile.CraftMaterials) " {\"type\":\"InPile\",\"value\":{\"type\":\"CraftMaterials\"}} "
  Spec.it s "InSlot (Mystic Reflection)" $
    CommonSpec.assertCodec s CopyDomain.codec (CopyDomain.InSlot (SlotName.MkSlotName (Text.pack "target"))) " {\"type\":\"InSlot\",\"value\":\"target\"} "
  Spec.it s "FlipHalf (Curse of the Fire Penguin)" $
    CommonSpec.assertCodec s CopyDomain.codec CopyDomain.FlipHalf " {\"type\":\"FlipHalf\"} "
  Spec.it s "Named (The Inspector Inspector)" $
    CommonSpec.assertCodec s CopyDomain.codec (CopyDomain.Named (CardName.MkCardName (Text.pack "Thraben Inspector"))) " {\"type\":\"Named\",\"value\":\"Thraben Inspector\"} "
  Spec.it s "AtRandom (The Zabulous Cosplayer)" $
    CommonSpec.assertCodec s CopyDomain.codec (CopyDomain.AtRandom (Text.pack "vintage")) " {\"type\":\"AtRandom\",\"value\":\"vintage\"} "
