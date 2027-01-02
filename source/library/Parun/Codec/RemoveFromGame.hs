{-# LANGUAGE Safe #-}

module Parun.Codec.RemoveFromGame where

import qualified Numeric.Natural as Natural
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerRef as PlayerRef.Type
import qualified Parun.Types.RemoveFromGame as RemoveFromGame

codec :: Codec.Codec RemoveFromGame.RemoveFromGame
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Objects" ObjectRef.codec RemoveFromGame.Objects (\x -> case x of RemoveFromGame.Objects ref -> Just ref; _ -> Nothing),
      Arm.nullary "ChosenName" RemoveFromGame.ChosenName,
      Arm.payload "FromSideboard" sideboardCodec (uncurry RemoveFromGame.FromSideboard) (\x -> case x of RemoveFromGame.FromSideboard player count -> Just (player, count); _ -> Nothing)
    ]

-- FromSideboard's payload: whose, and how many.
sideboardCodec :: Codec.Codec (PlayerRef.Type.PlayerRef, Natural.Natural)
sideboardCodec =
  Fields.object $
    (,)
      <$> Fields.required "player" PlayerRef.codec fst
      <*> Fields.required "count" Common.natural snd

tagOf :: RemoveFromGame.RemoveFromGame -> String
tagOf x = case x of
  RemoveFromGame.Objects {} -> "Objects"
  RemoveFromGame.ChosenName {} -> "ChosenName"
  RemoveFromGame.FromSideboard {} -> "FromSideboard"
