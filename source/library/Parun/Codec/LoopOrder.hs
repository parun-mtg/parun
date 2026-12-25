{-# LANGUAGE Safe #-}

module Parun.Codec.LoopOrder where

import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SeatSide as SeatSide
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SeatSide as SeatSide

codec :: Codec.Codec LoopOrder.LoopOrder
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Apnap" LoopOrder.Apnap,
      Arm.payload "StartingWith" startingWith (uncurry LoopOrder.StartingWith) (\x -> case x of LoopOrder.StartingWith y z -> Just (y, z); _ -> Nothing),
      Arm.nullary "ByController" LoopOrder.ByController
    ]

tagOf :: LoopOrder.LoopOrder -> String
tagOf x = case x of
  LoopOrder.Apnap {} -> "Apnap"
  LoopOrder.StartingWith {} -> "StartingWith"
  LoopOrder.ByController {} -> "ByController"

-- | The player a walk starts with, and the side it proceeds toward, absent for
-- turn order.
startingWith :: Codec.Codec (PlayerRef.PlayerRef, Maybe SeatSide.SeatSide)
startingWith =
  Fields.object $
    (,)
      <$> Fields.required "player" PlayerRef.codec fst
      <*> Fields.optional "toward" SeatSide.codec snd
