{-# LANGUAGE Safe #-}

module Parun.Codec.OrElseSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.OrElse as OrElse
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.OrElseLoop as OrElseLoop
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

toJson :: OrElse.OrElse -> Value.Value
toJson = Codec.encode OrElse.codec

fromJson :: Value.Value -> Either Text.Text OrElse.OrElse
fromJson = Codec.decode OrElse.codec

-- One constructor, so six cases: the unmarked chooser, which is elided, a group
-- of three, a card that names somebody else, CR 701.55a's villainous flag,
-- elided the same way, a random group drawing two, whose selection and count
-- are elided likewise when unmarked, a choice made per member, and a drafted one.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.OrElse" $ do
  Spec.it s "a branch announced by the resolving controller writes only its siblings" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (OrElse.MkOrElse (Set.singleton (ClauseIndex.MkClauseIndex 1)) (PlayerRef.Relative PlayerRelation.You) False CardSelection.ByChoice 1 False Nothing)
      " {\"siblings\":[1]} "
  Spec.it s "a member of a group of three writes both its siblings" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (OrElse.MkOrElse (Set.fromList [ClauseIndex.MkClauseIndex 0, ClauseIndex.MkClauseIndex 2]) (PlayerRef.Relative PlayerRelation.You) False CardSelection.ByChoice 1 False Nothing)
      " {\"siblings\":[0,2]} "
  Spec.it s "and one the whole table announces writes the chooser" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (OrElse.MkOrElse (Set.singleton (ClauseIndex.MkClauseIndex 0)) (PlayerRef.Relative PlayerRelation.AnyPlayer) False CardSelection.ByChoice 1 False Nothing)
      " {\"siblings\":[0],\"chooser\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}} "
  Spec.it s "CR 701.55a a villainous choice writes the flag" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (OrElse.MkOrElse (Set.singleton (ClauseIndex.MkClauseIndex 1)) (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) True CardSelection.ByChoice 1 False Nothing)
      " {\"siblings\":[1],\"chooser\":{\"type\":\"InSlot\",\"value\":\"target\"},\"villainous\":true} "
  Spec.it s "a group drawing two branches at random writes its selection and count" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (OrElse.MkOrElse (Set.fromList [ClauseIndex.MkClauseIndex 1, ClauseIndex.MkClauseIndex 2]) (PlayerRef.Relative PlayerRelation.You) False CardSelection.AtRandom 2 False Nothing)
      " {\"siblings\":[1,2],\"selection\":\"AtRandom\",\"count\":2} "
  Spec.it s "CR 608.2f a choice made per member writes its loop" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (OrElse.MkOrElse (Set.singleton (ClauseIndex.MkClauseIndex 1)) (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) True CardSelection.ByChoice 1 False (Just (OrElseLoop.MkOrElseLoop (SlotName.MkSlotName (Text.pack "creatures")) (SlotName.MkSlotName (Text.pack "creature")))))
      " {\"siblings\":[1],\"chooser\":{\"type\":\"InSlot\",\"value\":\"target\"},\"villainous\":true,\"forEach\":{\"members\":\"creatures\",\"slot\":\"creature\"}} "
  Spec.it s "a choice among three random branches writes that it is drafted" $
    CommonSpec.assertJsonCodec
      s
      toJson
      fromJson
      (OrElse.MkOrElse (Set.fromList [ClauseIndex.MkClauseIndex 1, ClauseIndex.MkClauseIndex 2]) (PlayerRef.Relative PlayerRelation.You) False CardSelection.ByChoice 1 True Nothing)
      " {\"siblings\":[1,2],\"drafted\":true} "
