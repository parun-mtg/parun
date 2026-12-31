{-# LANGUAGE Safe #-}

module Parun.Types.PlayerRef where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.AttackedDuring as AttackedDuring
import qualified Parun.Types.AttackingPlayers as AttackingPlayers
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Superlative as Superlative

-- | CR 400.1: whose zone a scope folds over, or whose MANA POOL a ManaCount reads (CR 106.4).
--
-- Unlike Parun.Types.PlayerScope, this can name a binding slot, but its
-- Relative arm cannot say "each opponent" (CR 102.3) as one value.
-- Parun.Types.ZoneScope has both.
data PlayerRef
  = -- | Every player minus the players a slot names, the perspective included unless named.
    --
    -- A SLOT NAMING NOBODY EXCLUDES NOBODY: a drawn subgame has no winner, and
    -- "each player who doesn't win" is then the whole table (Shahrazad).
    EachPlayerExcept SlotName.SlotName
  | -- | CR 102.2 / 102.3: every opponent minus the players a slot names, so never the perspective.
    --
    -- A SLOT NAMING NOBODY EXCLUDES NOBODY here too.
    EachOpponentExcept SlotName.SlotName
  | -- | CR 102.3: every player standing in this relation to the one player a slot names.
    RelativeToBound PlayerRelation.PlayerRelation SlotName.SlotName
  | -- | CR 109.5 / 102.2: every player in this relation to the evaluation context's perspective.
    --
    -- For a SHARED zone (CR 400.1) AnyPlayer is the only meaningful value,
    -- which Parun.Codec.InZone enforces as card data is decoded.
    Relative PlayerRelation.PlayerRelation
  | -- | The one player bound in a slot; a slot naming several names nobody.
    InSlot SlotName.SlotName
  | -- | EVERY player a slot names: a CR 603.5 "may", a CR 118.12 gate's answer or CR 115.3 targets.
    --
    -- A slot naming nobody names nobody, unlike EachPlayerExcept. Non-player
    -- recipients are dropped rather than refused.
    EachInSlot SlotName.SlotName
  | -- | Runtime-only: one particular player, baked for an InSlot as a CR 611.2b duration begins.
    --
    -- NO CARD MAY WRITE IT. The codec cannot enforce that (an Expiry serialises
    -- through Parun.Codec.Condition); Parun.CardSpec's pool sweep does.
    Specific PlayerId.PlayerId
  | -- | The player a fold or a per-player instruction or effect is currently looking at.
    --
    -- A fold's is resolved in Parun.Engine.Quantity; the others are substituted
    -- before the fold runs (Parun.Engine.Quantity.forCandidate), at the
    -- quantity's own references and a nested count's SCOPE, never at that
    -- count's per-member quantity, which the fold supplies its own candidate
    -- for.
    --
    -- Outside a quantity: Parun.Types.Search.owner, a duration's seat
    -- (Parun.Engine.Expiry.perSeat) and a target slot's `amount`
    -- (Parun.Engine.Target.slotContext).
    --
    -- Undeterminable ANYWHERE ELSE, deliberately: the effect does nothing,
    -- rather than silently substituting "you".
    Candidate
  | -- | CR 108.3 / 108.4 / 110.2: a slot's object's controller or owner, or its host's (CR 303.4b).
    --
    -- Read through CR 608.2h: the sentence generally MOVES the object first,
    -- and a card in a hand has no controller (CR 108.4), so a resolution's
    -- caller supplies Parun.Engine.Projection.controllerAsMoved.
    --
    -- Undeterminable for a slot naming no object, or several.
    HolderOfBound Holder.Holder Hop.Hop SlotName.SlotName
  | -- | CR 608.2h: the holders of every object the slots name, groups included.
    HoldersOfBound Holder.Holder Hop.Hop (NonEmpty.NonEmpty SlotName.SlotName)
  | -- | CR 607.2a / 108.3: the owners of the cards in exile a slot's object links to in this pile.
    OwnersOfExiledBy ExiledPile.ExiledPile SlotName.SlotName
  | -- | CR 303.4b / 303.4m / 608.2h: the player a slot's object is attached to, or was as it left.
    PlayerHostOfBound SlotName.SlotName
  | -- | CR 508.1b / 608.2h: whom a slot's creature is attacking, or was as it left, or in a window.
    AttackedByBound (Maybe AttackedDuring.AttackedDuring) SlotName.SlotName
  | -- | CR 508.5: the defending player for a slot's creature, attacking or removed from combat.
    DefendingPlayerOfBound SlotName.SlotName
  | -- | Runtime-only: one object's controller or owner, as of each check (CR 611.2b, 108.3, 108.4).
    --
    -- Written by Parun.Engine.Quantity.bakePlayerRef; no card may write it.
    HolderOfObject Holder.Holder ObjectId.ObjectId
  | -- | CR 113.10 / 608.2h: in a granted ability, the player this names as the grant applies.
    AtGrant PlayerRef
  | -- | CR 614.1c / CR 702.174b / CR 608.2h: the player a slot's object CHOSE, by which choice.
    --
    -- PlayerChoice.Targeted asks instead whom its ability targeted (CR 607.1),
    -- several players at once.
    ChosenPlayerOfBound SlotName.SlotName PlayerChoice.PlayerChoice
  | -- | CR 508.6: the players attacking the player a slot names, narrowed by relation.
    --
    -- (data/scenarios/count/cr-508-6-two-creatures-from-one-attacker-count-as-one-player-attacking.json)
    Attacking AttackingPlayers.AttackingPlayers
  | -- | CR 110.1 / 119.1 / 122.1: the players leading or trailing the table on a measure.
    Superlative Superlative.Superlative
  | -- | CR 119.3: every player each reference names, a player named twice named twice.
    --
    -- Only in the positions Parun.FilterPositionLintSpec's Together sweep
    -- admits.
    Together (NonEmpty.NonEmpty PlayerRef)
  | -- | CR 102.1 / 802.2: the players holding a role.
    InRole PlayerRole.PlayerRole
  | -- | CR 103.1 / 800.5: this neighbor of the perspective, or of the player a slot names.
    Neighbor Neighbor.Neighbor (Maybe SlotName.SlotName)
  | -- | CR 104.3: the players who have lost the game, for a Scope.OverPlayers count.
    LostTheGame
  deriving (Eq, Ord, Show)
