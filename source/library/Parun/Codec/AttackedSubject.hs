{-# LANGUAGE Safe #-}

module Parun.Codec.AttackedSubject where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.AttackTargetKind as AttackTargetKind
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.SourcePlayer as SourcePlayer
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackedSubject as AttackedSubject

codec :: Codec.Codec AttackedSubject.AttackedSubject
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Related" (ofKinds "relation" PlayerRelation.codec) (uncurry AttackedSubject.Related) (\x -> case x of AttackedSubject.Related relation kinds -> Just (relation, kinds); _ -> Nothing),
      Arm.payload "NamedBySource" (ofKinds "player" SourcePlayer.codec) (uncurry AttackedSubject.NamedBySource) (\x -> case x of AttackedSubject.NamedBySource player kinds -> Just (player, kinds); _ -> Nothing),
      Arm.nullary "Source" AttackedSubject.Source,
      Arm.payload "PlayerWho" Condition.codec AttackedSubject.PlayerWho (\x -> case x of AttackedSubject.PlayerWho y -> Just y; _ -> Nothing)
    ]

tagOf :: AttackedSubject.AttackedSubject -> String
tagOf x = case x of
  AttackedSubject.Related {} -> "Related"
  AttackedSubject.NamedBySource {} -> "NamedBySource"
  AttackedSubject.Source -> "Source"
  AttackedSubject.PlayerWho {} -> "PlayerWho"

-- | Whose player or permanent, under its own key, and "kinds", defaulting to the player alone, as "attacks
-- you" and "attack a player" read.
--
-- Unprinted: a battle among the kinds, or none. Both are refused, and
-- Parun.Codec.AttackedSubjectSpec proves the refusals.
ofKinds :: (Typeable.Typeable a) => String -> Codec.Codec a -> Codec.Codec (a, Set.Set AttackTargetKind.AttackTargetKind)
ofKinds key whose =
  Fields.objectWith kindsArePrinted $
    (,)
      <$> Fields.required key whose fst
      <*> Fields.defaulted "kinds" (Set.singleton AttackTargetKind.OfPlayer) (Common.set AttackTargetKind.codec) snd

kindsArePrinted :: (a, Set.Set AttackTargetKind.AttackTargetKind) -> Either Text.Text (a, Set.Set AttackTargetKind.AttackTargetKind)
kindsArePrinted x@(_, kinds)
  | Set.null kinds = Left (Text.pack "AttackedSubject: a subject admitting no kind is unprinted and not supported")
  | Set.member AttackTargetKind.OfBattle kinds = Left (Text.pack "AttackedSubject: a subject admitting a battle is unprinted and not supported")
  | otherwise = Right x
