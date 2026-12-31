{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerRefSpec where

import qualified Data.Either as Either
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackedDuring as AttackedDuring
import qualified Parun.Types.AttackingPlayers as AttackingPlayers
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Gift as Gift
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerMeasure as PlayerMeasure
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Superlative as Superlative

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerRef" $ do
  -- CR 102.1's whole table has one spelling, the relation every reader judges.
  Spec.it s "Relative AnyPlayer is the whole table" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.Relative PlayerRelation.AnyPlayer)
      " {\"type\":\"Relative\",\"value\":\"AnyPlayer\"} "
  Spec.it s "Relative" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.Relative PlayerRelation.You)
      " {\"type\":\"Relative\",\"value\":\"You\"} "
  Spec.it s "InSlot" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")))
      " {\"type\":\"InSlot\",\"value\":\"target\"} "
  Spec.it s "EachInSlot" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.EachInSlot (SlotName.MkSlotName (Text.pack "thoseWhoMay")))
      " {\"type\":\"EachInSlot\",\"value\":\"thoseWhoMay\"} "
  Spec.it s "Specific" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.Specific (PlayerId.MkPlayerId 1))
      " {\"type\":\"Specific\",\"value\":1} "
  Spec.it s "Candidate" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      PlayerRef.Candidate
      " {\"type\":\"Candidate\"} "
  Spec.it s "HolderOfBound host controller" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.HolderOfBound Holder.Controller Hop.Host (SlotName.MkSlotName (Text.pack "self")))
      " {\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Controller\",\"hop\":\"Host\",\"slot\":\"self\"}} "
  Spec.it s "HolderOfBound controller" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (SlotName.MkSlotName (Text.pack "permanent")))
      " {\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Controller\",\"hop\":\"Itself\",\"slot\":\"permanent\"}} "
  Spec.it s "HolderOfBound owner" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.HolderOfBound Holder.Owner Hop.Itself (SlotName.MkSlotName (Text.pack "permanent")))
      " {\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Owner\",\"hop\":\"Itself\",\"slot\":\"permanent\"}} "
  Spec.it s "HoldersOfBound controller" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.HoldersOfBound Holder.Controller Hop.Itself (SlotName.MkSlotName (Text.pack "destroyed") :| [SlotName.MkSlotName (Text.pack "exiled")]))
      " {\"type\":\"HoldersOfBound\",\"value\":{\"holder\":\"Controller\",\"hop\":\"Itself\",\"slots\":[\"destroyed\",\"exiled\"]}} "
  Spec.it s "HolderOfObject controller" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.HolderOfObject Holder.Controller (ObjectId.MkObjectId 7))
      " {\"type\":\"HolderOfObject\",\"value\":{\"holder\":\"Controller\",\"object\":7}} "
  Spec.it s "HolderOfObject owner" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.HolderOfObject Holder.Owner (ObjectId.MkObjectId 7))
      " {\"type\":\"HolderOfObject\",\"value\":{\"holder\":\"Owner\",\"object\":7}} "
  Spec.it s "AtGrant" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.AtGrant (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (SlotName.MkSlotName (Text.pack "thatDepartedPermanent"))))
      " {\"type\":\"AtGrant\",\"value\":{\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Controller\",\"hop\":\"Itself\",\"slot\":\"thatDepartedPermanent\"}}} "
  Spec.it s "OwnersOfExiledBy" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.OwnersOfExiledBy ExiledPile.OwnAbilities (SlotName.MkSlotName (Text.pack "self")))
      " {\"type\":\"OwnersOfExiledBy\",\"value\":{\"pile\":{\"type\":\"OwnAbilities\"},\"slot\":\"self\"}} "
  Spec.it s "PlayerHostOfBound" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.PlayerHostOfBound (SlotName.MkSlotName (Text.pack "self")))
      " {\"type\":\"PlayerHostOfBound\",\"value\":\"self\"} "
  Spec.it s "AttackedByBound" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.AttackedByBound Nothing (SlotName.MkSlotName (Text.pack "self")))
      " {\"type\":\"AttackedByBound\",\"value\":\"self\"} "
  Spec.it s "AttackedThisTurnByBound" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.AttackedByBound (Just AttackedDuring.ThisTurn) (SlotName.MkSlotName (Text.pack "self")))
      " {\"type\":\"AttackedThisTurnByBound\",\"value\":\"self\"} "
  Spec.it s "AttackedLastCombatByBound" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.AttackedByBound (Just AttackedDuring.TheirLastCombat) (SlotName.MkSlotName (Text.pack "self")))
      " {\"type\":\"AttackedLastCombatByBound\",\"value\":\"self\"} "
  Spec.it s "DefendingPlayerOfBound" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.DefendingPlayerOfBound (SlotName.MkSlotName (Text.pack "attacker")))
      " {\"type\":\"DefendingPlayerOfBound\",\"value\":\"attacker\"} "
  Spec.it s "Together" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.Together (PlayerRef.Relative PlayerRelation.You :| [PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "thatPlayer"))]))
      " {\"type\":\"Together\",\"value\":[{\"type\":\"Relative\",\"value\":\"You\"},{\"type\":\"InSlot\",\"value\":\"thatPlayer\"}]} "
  -- CR 614.1c / CR 702.174b: HolderOfBound's shape one record over.
  Spec.it s "ChosenPlayerOfBound" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.ChosenPlayerOfBound (SlotName.MkSlotName (Text.pack "permanent")) (PlayerChoice.Promised Gift.Card (KeywordInstance.Own 2)))
      " {\"type\":\"ChosenPlayerOfBound\",\"value\":[\"permanent\",{\"type\":\"Promised\",\"value\":[{\"type\":\"Card\"},{\"type\":\"Own\",\"value\":2}]}]} "
  Spec.it s "Attacking" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.Attacking (AttackingPlayers.MkAttackingPlayers PlayerRelation.Opponent (SlotName.MkSlotName (Text.pack "attackedPlayer"))))
      " {\"type\":\"Attacking\",\"value\":{\"relation\":\"Opponent\",\"attacked\":\"attackedPlayer\"}} "
  Spec.it s "Superlative" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.Superlative (Superlative.MkSuperlative (PlayerMeasure.CountersOf PlayerCounterKind.Point) Comparison.AtLeast PlayerRelation.AnyPlayer))
      " {\"type\":\"Superlative\",\"value\":{\"measure\":{\"type\":\"CountersOf\",\"value\":\"Point\"},\"comparison\":\"AtLeast\"}} "
  Spec.it s "InRole" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.InRole PlayerRole.Defending)
      " {\"type\":\"InRole\",\"value\":\"Defending\"} "
  -- Barroom Brawl's "the opponent to your left".
  Spec.it s "Neighbor of a slot's player, in turn order" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.Neighbor (Neighbor.MkNeighbor Nothing PlayerRelation.AnyPlayer) (Just (SlotName.MkSlotName (Text.pack "first"))))
      " {\"type\":\"Neighbor\",\"value\":{\"of\":\"first\"}} "
  Spec.it s "Neighbor" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.Neighbor (Neighbor.MkNeighbor (Just SeatSide.Leftward) PlayerRelation.Opponent) Nothing)
      " {\"type\":\"Neighbor\",\"value\":{\"side\":\"Leftward\",\"relation\":\"Opponent\"}} "
  -- Rampant Frogantua's "each player who has lost the game".
  Spec.it s "LostTheGame" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      PlayerRef.LostTheGame
      " {\"type\":\"LostTheGame\"} "
  Spec.it s "EachOpponentExcept" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.EachOpponentExcept (SlotName.MkSlotName (Text.pack "defendingPlayer")))
      " {\"type\":\"EachOpponentExcept\",\"value\":\"defendingPlayer\"} "
  -- Standstill's "each of that player's opponents".
  Spec.it s "RelativeToBound" $
    CommonSpec.assertCodec
      s
      PlayerRef.codec
      (PlayerRef.RelativeToBound PlayerRelation.Opponent (SlotName.MkSlotName (Text.pack "thatPlayer")))
      " {\"type\":\"RelativeToBound\",\"value\":{\"relation\":\"Opponent\",\"slot\":\"thatPlayer\"}} "
  Spec.it s "an unknown tag is rejected" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"type\":\"EachOpponent\"} ") >>= Codec.decode PlayerRef.codec))
      "expected a decode failure"
