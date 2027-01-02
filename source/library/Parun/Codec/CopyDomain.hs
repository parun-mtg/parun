{-# LANGUAGE Safe #-}

module Parun.Codec.CopyDomain where

import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.ExiledPile as ExiledPile
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.CopyDomain as CopyDomain

codec :: Codec.Codec CopyDomain.CopyDomain
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "InZone" Zone.codec CopyDomain.InZone (\x -> case x of CopyDomain.InZone y -> Just y; _ -> Nothing),
      Arm.payload "InPile" ExiledPile.codec CopyDomain.InPile (\x -> case x of CopyDomain.InPile y -> Just y; _ -> Nothing),
      Arm.payload "InSlot" SlotName.codec CopyDomain.InSlot (\x -> case x of CopyDomain.InSlot y -> Just y; _ -> Nothing),
      Arm.nullary "FlipHalf" CopyDomain.FlipHalf,
      Arm.payload "Named" CardName.codec CopyDomain.Named (\x -> case x of CopyDomain.Named y -> Just y; _ -> Nothing),
      Arm.payload "AtRandom" Common.text CopyDomain.AtRandom (\x -> case x of CopyDomain.AtRandom y -> Just y; _ -> Nothing)
    ]

tagOf :: CopyDomain.CopyDomain -> String
tagOf x = case x of
  CopyDomain.InZone {} -> "InZone"
  CopyDomain.InPile {} -> "InPile"
  CopyDomain.InSlot {} -> "InSlot"
  CopyDomain.FlipHalf -> "FlipHalf"
  CopyDomain.Named {} -> "Named"
  CopyDomain.AtRandom {} -> "AtRandom"
