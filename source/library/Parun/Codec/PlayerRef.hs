{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerRef where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Codec.AttackingPlayers as AttackingPlayers
import qualified Parun.Codec.ExiledPile as ExiledPile
import qualified Parun.Codec.Holder as Holder
import qualified Parun.Codec.Hop as Hop
import qualified Parun.Codec.Neighbor as Neighbor
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerChoice as PlayerChoice
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.PlayerRole as PlayerRole
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.Superlative as Superlative
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AttackedDuring as AttackedDuring
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

-- | The wire format is the hand-written pair's, which 'Arm.tagged' emits
-- identically; what the conversion added is the schema. "Candidate",
-- "HolderOfBound" and "EachPlayerExcept" are the tags written since.
codec :: Codec.Codec PlayerRef.PlayerRef
codec =
  Arm.tagged
    tagOf
    [ -- The table minus one seat, which a card writes: Shahrazad's "each player
      -- who doesn't win the subgame".
      Arm.payload "EachPlayerExcept" SlotName.codec PlayerRef.EachPlayerExcept (\x -> case x of PlayerRef.EachPlayerExcept y -> Just y; _ -> Nothing),
      Arm.payload "EachOpponentExcept" SlotName.codec PlayerRef.EachOpponentExcept (\x -> case x of PlayerRef.EachOpponentExcept y -> Just y; _ -> Nothing),
      -- Relative from a bound player's perspective, which a card writes:
      -- Standstill's "each of that player's opponents".
      Arm.payload "RelativeToBound" relativeToBound (uncurry PlayerRef.RelativeToBound) (\x -> case x of PlayerRef.RelativeToBound y z -> Just (y, z); _ -> Nothing),
      Arm.payload "Relative" PlayerRelation.codec PlayerRef.Relative (\x -> case x of PlayerRef.Relative y -> Just y; _ -> Nothing),
      Arm.payload "InSlot" SlotName.codec PlayerRef.InSlot (\x -> case x of PlayerRef.InSlot y -> Just y; _ -> Nothing),
      -- InSlot's plural, which a card writes: Jungle Wayfinder's searchers are
      -- every seat that took CR 603.5's "may".
      Arm.payload "EachInSlot" SlotName.codec PlayerRef.EachInSlot (\x -> case x of PlayerRef.EachInSlot y -> Just y; _ -> Nothing),
      -- CR 611.2b's baked half. Decodable because an Expiry.While serialises its
      -- whole Condition (CR 603.7b's delayed ability), never because a card may
      -- write one -- Parun.CardSpec sweeps the pool for that.
      Arm.payload "Specific" PlayerId.codec PlayerRef.Specific (\x -> case x of PlayerRef.Specific y -> Just y; _ -> Nothing),
      -- The fold's own candidate, which a card DOES write: Malignus names it
      -- inside an Aggregation.Greatest over Scope.OverPlayers.
      Arm.nullary "Candidate" PlayerRef.Candidate,
      -- CR 608.2h's reference, which a card writes: Spikeshell Harrier names the
      -- controller of the permanent its trigger targeted, The Deck of Many
      -- Things the owner of a creature it reanimated, Soul Bleed the controller
      -- of the creature it enchants.
      Arm.payload "HolderOfBound" holderOfBound (\(h, o, y) -> PlayerRef.HolderOfBound h o y) (\x -> case x of PlayerRef.HolderOfBound h o y -> Just (h, o, y); _ -> Nothing),
      -- Its plural, which a card writes: Krenko's Buzzcrusher asks the
      -- controller of each land it destroyed.
      Arm.payload "HoldersOfBound" holdersOfBound (\(h, o, y) -> PlayerRef.HoldersOfBound h o y) (\x -> case x of PlayerRef.HoldersOfBound h o y -> Just (h, o, y); _ -> Nothing),
      -- The arm above, baked: decodable for Specific's reason, and swept out of
      -- card data beside it.
      Arm.payload "HolderOfObject" holderOfObject (uncurry PlayerRef.HolderOfObject) (\x -> case x of PlayerRef.HolderOfObject h y -> Just (h, y); _ -> Nothing),
      -- A grant's own reference, which a card writes: Takklemaggot's "that
      -- player".
      Arm.payload "AtGrant" codec PlayerRef.AtGrant (\x -> case x of PlayerRef.AtGrant y -> Just y; _ -> Nothing),
      -- CR 607.2a's linked exile, which a card writes: GO TO JAIL names "the
      -- exiled card's owner".
      Arm.payload "OwnersOfExiledBy" ownersOfExiledBy (uncurry PlayerRef.OwnersOfExiledBy) (\x -> case x of PlayerRef.OwnersOfExiledBy y z -> Just (y, z); _ -> Nothing),
      Arm.payload "PlayerHostOfBound" SlotName.codec PlayerRef.PlayerHostOfBound (\x -> case x of PlayerRef.PlayerHostOfBound y -> Just y; _ -> Nothing),
      Arm.payload "AttackedByBound" SlotName.codec (PlayerRef.AttackedByBound Nothing) (\x -> case x of PlayerRef.AttackedByBound Nothing y -> Just y; _ -> Nothing),
      Arm.payload "AttackedThisTurnByBound" SlotName.codec (PlayerRef.AttackedByBound (Just AttackedDuring.ThisTurn)) (\x -> case x of PlayerRef.AttackedByBound (Just AttackedDuring.ThisTurn) y -> Just y; _ -> Nothing),
      Arm.payload "AttackedLastCombatByBound" SlotName.codec (PlayerRef.AttackedByBound (Just AttackedDuring.TheirLastCombat)) (\x -> case x of PlayerRef.AttackedByBound (Just AttackedDuring.TheirLastCombat) y -> Just y; _ -> Nothing),
      Arm.payload "DefendingPlayerOfBound" SlotName.codec PlayerRef.DefendingPlayerOfBound (\x -> case x of PlayerRef.DefendingPlayerOfBound y -> Just y; _ -> Nothing),
      Arm.payload "ChosenPlayerOfBound" (Common.tuple SlotName.codec PlayerChoice.codec) (uncurry PlayerRef.ChosenPlayerOfBound) (\x -> case x of PlayerRef.ChosenPlayerOfBound y z -> Just (y, z); _ -> Nothing),
      -- CR 508.6's set, which a card writes: Curse of Vitality names "each
      -- opponent attacking that player".
      Arm.payload "Attacking" AttackingPlayers.codec PlayerRef.Attacking (\x -> case x of PlayerRef.Attacking y -> Just y; _ -> Nothing),
      -- The table's leaders on a measure, which a card writes: Raiders'
      -- Allegiance rewards "each player with the most point counters".
      Arm.payload "Superlative" Superlative.codec PlayerRef.Superlative (\x -> case x of PlayerRef.Superlative y -> Just y; _ -> Nothing),
      -- The turn's role holders, which a card writes: Stand or Fall's "for each
      -- defending player".
      Arm.payload "InRole" PlayerRole.codec PlayerRef.InRole (\x -> case x of PlayerRef.InRole y -> Just y; _ -> Nothing),
      -- A seat beside yours, which a card writes: Barroom Brawl's "the opponent
      -- to your left".
      Arm.payload "Neighbor" Neighbor.codec PlayerRef.Neighbor (\x -> case x of PlayerRef.Neighbor y -> Just y; _ -> Nothing),
      -- The players gone from the table, which a card writes: Rampant
      -- Frogantua's "each player who has lost the game".
      Arm.nullary "LostTheGame" PlayerRef.LostTheGame,
      -- Several references together, which a card writes: Angel of Destiny's
      -- "you and that player".
      Arm.payload "Together" (Common.nonEmpty codec) PlayerRef.Together (\x -> case x of PlayerRef.Together y -> Just y; _ -> Nothing)
    ]

tagOf :: PlayerRef.PlayerRef -> String
tagOf x = case x of
  PlayerRef.EachPlayerExcept {} -> "EachPlayerExcept"
  PlayerRef.EachOpponentExcept {} -> "EachOpponentExcept"
  PlayerRef.RelativeToBound {} -> "RelativeToBound"
  PlayerRef.Relative {} -> "Relative"
  PlayerRef.InSlot {} -> "InSlot"
  PlayerRef.EachInSlot {} -> "EachInSlot"
  PlayerRef.Specific {} -> "Specific"
  PlayerRef.Candidate {} -> "Candidate"
  PlayerRef.HolderOfBound {} -> "HolderOfBound"
  PlayerRef.HoldersOfBound {} -> "HoldersOfBound"
  PlayerRef.OwnersOfExiledBy {} -> "OwnersOfExiledBy"
  PlayerRef.PlayerHostOfBound {} -> "PlayerHostOfBound"
  PlayerRef.AttackedByBound Nothing _ -> "AttackedByBound"
  PlayerRef.AttackedByBound (Just AttackedDuring.ThisTurn) _ -> "AttackedThisTurnByBound"
  PlayerRef.AttackedByBound (Just AttackedDuring.TheirLastCombat) _ -> "AttackedLastCombatByBound"
  -- Unprinted: "attacked during its controller's last turn" or "since their
  -- last upkeep"; no arm decodes either.
  PlayerRef.AttackedByBound (Just AttackedDuring.TheirLastTurn) _ -> "AttackedLastTurnByBound"
  PlayerRef.AttackedByBound (Just AttackedDuring.SinceTheirLastUpkeep) _ -> "AttackedSinceLastUpkeepByBound"
  PlayerRef.DefendingPlayerOfBound {} -> "DefendingPlayerOfBound"
  PlayerRef.HolderOfObject {} -> "HolderOfObject"
  PlayerRef.AtGrant {} -> "AtGrant"
  PlayerRef.ChosenPlayerOfBound {} -> "ChosenPlayerOfBound"
  PlayerRef.Attacking {} -> "Attacking"
  PlayerRef.Superlative {} -> "Superlative"
  PlayerRef.InRole {} -> "InRole"
  PlayerRef.Neighbor {} -> "Neighbor"
  PlayerRef.LostTheGame {} -> "LostTheGame"
  PlayerRef.Together {} -> "Together"

-- | The relation, and the slot naming the player it is judged from.
relativeToBound :: Codec.Codec (PlayerRelation.PlayerRelation, SlotName.SlotName)
relativeToBound =
  Fields.object $
    (,)
      <$> Fields.required "relation" PlayerRelation.codec fst
      <*> Fields.required "slot" SlotName.codec snd

-- | The object-player read keyed by name: which of its players, which object,
-- and the slot naming the object it starts from.
holderOfBound :: Codec.Codec (Holder.Holder, Hop.Hop, SlotName.SlotName)
holderOfBound =
  Fields.object $
    (,,)
      <$> Fields.required "holder" Holder.codec (\(h, _, _) -> h)
      <*> Fields.required "hop" Hop.codec (\(_, o, _) -> o)
      <*> Fields.required "slot" SlotName.codec (\(_, _, y) -> y)

-- | holderOfBound's plural: the slots, non-empty.
holdersOfBound :: Codec.Codec (Holder.Holder, Hop.Hop, NonEmpty.NonEmpty SlotName.SlotName)
holdersOfBound =
  Fields.object $
    (,,)
      <$> Fields.required "holder" Holder.codec (\(h, _, _) -> h)
      <*> Fields.required "hop" Hop.codec (\(_, o, _) -> o)
      <*> Fields.required "slots" (Common.nonEmpty SlotName.codec) (\(_, _, y) -> y)

-- | The object-player read baked: which of its players, and the object.
holderOfObject :: Codec.Codec (Holder.Holder, ObjectId.ObjectId)
holderOfObject =
  Fields.object $
    (,)
      <$> Fields.required "holder" Holder.codec fst
      <*> Fields.required "object" ObjectId.codec snd

-- | The linked-exile read keyed by name: which pile, and the slot naming the
-- object the pile is linked to.
ownersOfExiledBy :: Codec.Codec (ExiledPile.ExiledPile, SlotName.SlotName)
ownersOfExiledBy =
  Fields.object $
    (,)
      <$> Fields.required "pile" ExiledPile.codec fst
      <*> Fields.required "slot" SlotName.codec snd
