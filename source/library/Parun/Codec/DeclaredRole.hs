{-# LANGUAGE Safe #-}

module Parun.Codec.DeclaredRole where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.AttackTargetKind as AttackTargetKind
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AttackTargetKind as AttackTargetKind.Type
import qualified Parun.Types.BlockRoads as BlockRoads
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.PlayerRelation as PlayerRelation.Type

-- | Takes the Filter codec, which embeds this one.
codec :: (Eq partner, Typeable.Typeable partner) => Codec.Codec partner -> Codec.Codec (DeclaredRole.DeclaredRole PlayerRelation.Type.PlayerRelation partner)
codec partnerCodec =
  Arm.tagged
    tagOf
    [ Arm.optionalPayload "Attacked" attacked (maybe (DeclaredRole.Attacked Nothing Nothing Nothing) (\(kind, defender, attackingPlayer) -> DeclaredRole.Attacked kind defender attackingPlayer)) (\x -> case x of DeclaredRole.Attacked Nothing Nothing Nothing -> Just Nothing; DeclaredRole.Attacked kind defender attackingPlayer -> Just (Just (kind, defender, attackingPlayer)); _ -> Nothing),
      Arm.optionalPayload "Blocked" partnerCodec DeclaredRole.Blocked (\x -> case x of DeclaredRole.Blocked y -> Just y; _ -> Nothing),
      Arm.optionalPayload "BlockedBy" partnerCodec (DeclaredRole.BlockedBy . fmap ((,) BlockRoads.AnyRoad)) (\x -> case x of DeclaredRole.BlockedBy Nothing -> Just Nothing; DeclaredRole.BlockedBy (Just (BlockRoads.AnyRoad, y)) -> Just (Just y); _ -> Nothing),
      Arm.payload "BlockedByExceptEntering" partnerCodec (DeclaredRole.BlockedBy . Just . (,) BlockRoads.ExceptEntering) (\x -> case x of DeclaredRole.BlockedBy (Just (BlockRoads.ExceptEntering, y)) -> Just y; _ -> Nothing),
      Arm.nullary "Enlisted" DeclaredRole.Enlisted
    ]

tagOf :: DeclaredRole.DeclaredRole player partner -> String
tagOf x = case x of
  DeclaredRole.Attacked {} -> "Attacked"
  DeclaredRole.Blocked {} -> "Blocked"
  DeclaredRole.BlockedBy (Just (BlockRoads.ExceptEntering, _)) -> "BlockedByExceptEntering"
  DeclaredRole.BlockedBy _ -> "BlockedBy"
  DeclaredRole.Enlisted {} -> "Enlisted"

-- | DeclaredRole.Attacked's three keys, each optional; the bare tag is none.
attacked :: Codec.Codec (Maybe AttackTargetKind.Type.AttackTargetKind, Maybe PlayerRelation.Type.PlayerRelation, Maybe PlayerRelation.Type.PlayerRelation)
attacked =
  Fields.object $
    (,,)
      <$> Fields.optional "kind" AttackTargetKind.codec (\(kind, _, _) -> kind)
      <*> Fields.optional "defender" PlayerRelation.codec (\(_, defender, _) -> defender)
      <*> Fields.optional "attackingPlayer" PlayerRelation.codec (\(_, _, attackingPlayer) -> attackingPlayer)
