{-# LANGUAGE Safe #-}

module Parun.Codec.DeclaredRole where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.AttackTargetKind as AttackTargetKind
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.DeclaredRole as DeclaredRole

-- | Takes the Filter codec, which embeds this one.
codec :: (Typeable.Typeable partner) => Codec.Codec partner -> Codec.Codec (DeclaredRole.DeclaredRole partner)
codec partnerCodec =
  Arm.tagged
    tagOf
    [ Arm.optionalPayload "Attacked" AttackTargetKind.codec DeclaredRole.Attacked (\x -> case x of DeclaredRole.Attacked y -> Just y; _ -> Nothing),
      Arm.optionalPayload "Blocked" partnerCodec DeclaredRole.Blocked (\x -> case x of DeclaredRole.Blocked y -> Just y; _ -> Nothing),
      Arm.payload "BlockedBy" partnerCodec DeclaredRole.BlockedBy (\x -> case x of DeclaredRole.BlockedBy y -> Just y; _ -> Nothing)
    ]

tagOf :: DeclaredRole.DeclaredRole partner -> String
tagOf x = case x of
  DeclaredRole.Attacked {} -> "Attacked"
  DeclaredRole.Blocked {} -> "Blocked"
  DeclaredRole.BlockedBy {} -> "BlockedBy"
