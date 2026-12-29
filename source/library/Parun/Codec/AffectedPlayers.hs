{-# LANGUAGE Safe #-}

module Parun.Codec.AffectedPlayers where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.PlayerScope as PlayerScope
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.AffectedPlayers as AffectedPlayers

-- | Tagged: a nested PlayerScope, or the thing the second arm names. PARAMETRIC
-- in that second thing: a CARD writes @AffectedPlayers PlayerRef@ and
-- Parun.Types.ActivePlayerEffect holds @AffectedPlayers PlayerId@.
-- Parun.FilterPositionLintSpec's "no card writes a Specific PlayerRef" keeps a
-- seat out of a card.
codec ::
  (Typeable.Typeable player) =>
  Codec.Codec player ->
  Codec.Codec (AffectedPlayers.AffectedPlayers player)
codec playerCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "Scoped" PlayerScope.codec AffectedPlayers.Scoped (\x -> case x of AffectedPlayers.Scoped y -> Just y; _ -> Nothing),
      Arm.payload "Named" playerCodec AffectedPlayers.Named (\x -> case x of AffectedPlayers.Named y -> Just y; _ -> Nothing),
      Arm.payload "AllBut" playerCodec AffectedPlayers.AllBut (\x -> case x of AffectedPlayers.AllBut y -> Just y; _ -> Nothing)
    ]

tagOf :: AffectedPlayers.AffectedPlayers player -> String
tagOf x = case x of
  AffectedPlayers.Scoped {} -> "Scoped"
  AffectedPlayers.Named {} -> "Named"
  AffectedPlayers.AllBut {} -> "AllBut"
