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

-- | CR 400.1: whose zone a scope folds over, per-player zones being a player's
-- own. And whose MANA POOL, since CR 106.4 attaches a pool to a player exactly as
-- CR 400.1 attaches a library, so Parun.Types.ManaCount uses this type too and
-- Parun.Engine.Count.playersFor resolves both.
--
-- Deliberately NOT Parun.Types.PlayerScope, which looks like the same type.
-- PlayerScope is resolved against a perspective and nothing else; this can also
-- name a binding slot, which PlayerEffect's evaluator has no way to resolve. A
-- target pool needs BOTH readings and neither type whole, which is what
-- Parun.Types.ZoneScope is: this type's Relative arm cannot say
-- "each opponent" (CR 102.3) as one value, and PlayerScope has no slot.
data PlayerRef
  = -- | Every player minus the players a slot names -- Shahrazad's "each player who
    -- doesn't win the subgame", where the slot holds the subgame's winner, or
    -- CR 104.2c's winning team.
    --
    -- NOT Relative Opponent: the excluded seat is the one a slot names, which
    -- need not be the perspective, and the set keeps the perspective in it when
    -- the slot names somebody else. NOT InSlot's complement either -- that arm
    -- names ONE player, and this is the rest of the table.
    --
    -- A SLOT NAMING NOBODY EXCLUDES NOBODY, so the set is every player. That is
    -- the reading the producer needs rather than a fallback: a drawn subgame has
    -- no winner, and "each player who doesn't win" is then the whole table. It is
    -- also why this is a slot-EXCLUSION rather than a slot-read -- an unfilled
    -- slot makes InSlot's readers no-op, and here it must widen instead.
    EachPlayerExcept SlotName.SlotName
  | -- | EachPlayerExcept narrowed to CR 102.2 / 102.3's opponents -- CR 702.116a's "each
    -- opponent other than defending player", where the slot holds the player the
    -- myriad creature attacked.
    --
    -- A THIRD arm rather than a flag on the one above, for that arm's own reason:
    -- the two are different printed phrases, and the seat they differ over is the
    -- perspective's own, which myriad must drop (the attacking player is nobody's
    -- opponent) and Shahrazad must keep.
    --
    -- A SLOT NAMING NOBODY EXCLUDES NOBODY here too, so the set is every
    -- opponent.
    EachOpponentExcept SlotName.SlotName
  | -- | CR 102.3: every player standing in this relation to the one player a slot
    -- names -- Standstill's "each of that player's opponents".
    RelativeToBound PlayerRelation.PlayerRelation SlotName.SlotName
  | -- | CR 109.5 / 102.2, resolved against the evaluation context's perspective.
    -- @Relative AnyPlayer@ is CR 102.1's whole table, and every player's copy of
    -- a zone; for a SHARED zone (CR 400.1) it is the only meaningful value, which
    -- Parun.Codec.InZone enforces as card data is decoded (#161).
    Relative PlayerRelation.PlayerRelation
  | -- | The player bound in a slot -- Sudden Impact's "that player's hand", where
    -- the slot was filled by targeting (CR 601.2c).
    InSlot SlotName.SlotName
  | -- | InSlot's PLURAL twin: EVERY player a slot names -- the seats that took
    -- CR 603.5's "may" (Binding.mayPlayers, Jungle Wayfinder), those a CR
    -- 118.12 gate's answer put in Binding.gatePlayers (Bellowing Mauler), or a
    -- target slot's (CR 115.3, Parker Luck).
    --
    -- Not a widening of InSlot, whose contract is the printed "that player": it
    -- reads through Binding.onlyOne, so a slot naming several names nobody.
    --
    -- A slot naming NOBODY names nobody here too, unlike EachPlayerExcept.
    -- Non-player recipients are dropped rather than refused.
    EachInSlot SlotName.SlotName
  | -- | InSlot's BAKED half, and runtime-only: one particular player, named
    -- outright. Parun.Engine.Condition.bakeBound substitutes it for an InSlot as a
    -- CR 611.2b duration begins, so a "for as long as" condition naming the
    -- player a trigger's event bound (Garland, Royal Kidnapper's "for as long as
    -- they're the monarch") still answers once the resolution that stored it is
    -- over and its bindings are unreachable. Filter.HeldByPlayer is the same
    -- move one type over, and Modification.SetController's baked controller is the
    -- older precedent.
    --
    -- NO CARD MAY WRITE IT -- only a resolution knows a PlayerId -- which the
    -- codec cannot enforce (it is total both ways, since an Expiry serialises
    -- through Parun.Codec.Condition) and Parun.CardSpec's pool sweep does.
    Specific PlayerId.PlayerId
  | -- | The player a fold or a per-player instruction is currently looking at:
    -- a Parun.Types.Scope.OverPlayers candidate (Malignus' "the highest life
    -- total among your opponents"), the player an instruction is applying to
    -- (Shahrazad's "THEIR life"), or the one a static ability would affect
    -- (Angelic Arbiter).
    --
    -- The fold's is resolved in Parun.Engine.Quantity, off
    -- Parun.Engine.Filter.playerView's identity; Parun.Engine.Count.playersFor
    -- holds no candidate. The others are answered by substitution before the
    -- fold runs (Parun.Engine.Quantity.forCandidate): at the quantity's own
    -- references and at a nested count's SCOPE, never at that count's
    -- per-member quantity, which the fold supplies its own candidate for.
    --
    -- Outside a quantity: Parun.Types.Search.owner (substituted by the
    -- Effect.Search arm), a duration's seat (Parun.Engine.Expiry.perSeat), and
    -- a target slot's `amount` (Parun.Engine.Target.slotContext).
    --
    -- Undeterminable ANYWHERE ELSE, deliberately: it reads Nothing and the
    -- effect does nothing, rather than silently substituting "you".
    Candidate
  | -- | CR 108.3 / 108.4 / 110.2: the controller or owner of the object a slot
    -- names, or of the permanent that object is attached to (CR 303.4b) --
    -- Spikeshell Harrier's "that opponent", Soul Bleed's "enchanted creature's
    -- controller". InSlot reads a slot whose recipient IS a player.
    --
    -- CR 608.2h is load-bearing: the sentence generally MOVES the object first,
    -- and a card in a hand has no controller (CR 108.4).
    -- Parun.Engine.Players.named answers through the controller read its caller
    -- supplies, a resolution's being Parun.Engine.Projection.controllerAsMoved.
    --
    -- Undeterminable where no view can answer: a slot naming no object, or
    -- several.
    HolderOfBound Holder.Holder Hop.Hop SlotName.SlotName
  | -- | CR 608.2h: HolderOfBound's plural, the holders of every object the slots name, groups included.
    HoldersOfBound Holder.Holder Hop.Hop (NonEmpty.NonEmpty SlotName.SlotName)
  | -- | CR 607.2a / 108.3: the owners of the cards in exile the object a slot
    -- names links to in this pile, GO TO JAIL's "the exiled card's owner".
    OwnersOfExiledBy ExiledPile.ExiledPile SlotName.SlotName
  | -- | CR 303.4b / 303.4m / 608.2h: the player the object a slot names is
    -- attached to, or was as it left, Paradox Haze's "enchanted player".
    PlayerHostOfBound SlotName.SlotName
  | -- | CR 508.1b / 608.2h: the players the creature a slot names is attacking,
    -- or was as it left (Nothing, Capricopian), or attacked in a window (Angel of Destiny's "this turn",
    -- Territorial Hellkite's "your last combat", CR 109.5's "you").
    AttackedByBound (Maybe AttackedDuring.AttackedDuring) SlotName.SlotName
  | -- | CR 508.5: the defending player for the creature a slot names, attacking or
    -- removed from combat: the attacked player, planeswalker's controller or
    -- battle's protector (Mercadia's Downfall).
    DefendingPlayerOfBound SlotName.SlotName
  | -- | HolderOfBound's BAKED half, and runtime-only: the controller or owner of
    -- one particular object, read at each check (CR 611.2b, 108.3, 108.4).
    -- Written by Parun.Engine.Quantity.bakePlayerRef; no card may write it.
    HolderOfObject Holder.Holder ObjectId.ObjectId
  | -- | CR 113.10 / 608.2h: in a granted ability, the player this names as
    -- the grant applies (Takklemaggot's "that player").
    AtGrant PlayerRef
  | -- | CR 614.1c / CR 702.174b: the player the object a slot names CHOSE, by
    -- which choice -- "the chosen player" of the gift ability Parun.Engine.Keyword
    -- mints per instance, read off the object CR 113.7a's source slot holds.
    --
    -- HolderOfBound's shape one field over, and a separate arm for the reason
    -- that one is separate from InSlot: the slot holds an OBJECT, and what is
    -- asked of it is a record rather than a characteristic. Stuffy Doll's damage
    -- reads it through Parun.Types.ObjectRef's Players. A permanent that has left
    -- answers through CR 608.2h's last known information. PlayerChoice.Targeted
    -- asks instead whom its ability targeted (CR 607.1), several players at once.
    ChosenPlayerOfBound SlotName.SlotName PlayerChoice.PlayerChoice
  | -- | CR 508.6: the players attacking the player a slot names, narrowed by
    -- relation -- Curse of Vitality's "each opponent attacking that player".
    --
    -- A SET, like Relative AnyPlayer and Relative Opponent and unlike the two slot-reading
    -- arms above, which name one seat each. The card text is a plural and the rule
    -- it quotes is a predicate over the table, so the arm folds the roster rather
    -- than indirecting through one player.
    --
    -- Not derivable from Relative plus a filter: parun has no predicate over
    -- players outside this type, and the fact being asked -- who controls a
    -- creature attacking a given player -- is about the combat record rather than
    -- about a characteristic.
    --
    -- Folded off the live combat record by Parun.Engine.Players.named, for an
    -- effect's recipient and a Scope or ManaCount alike. Parun.CountSpec's
    -- Synthetic Toll of the Siege proves the count.
    Attacking AttackingPlayers.AttackingPlayers
  | -- | CR 110.1 / 119.1 / 122.1: the players leading or trailing the table on a measure.
    Superlative Superlative.Superlative
  | -- | CR 119.3: every player each reference names, a player named twice named
    -- twice -- Angel of Destiny's "you and that player each gain". Only an
    -- Effect.GainLife's, Effect.Draw's or Discard.Counted's player, a
    -- discarded RandomCard's, an
    -- Effect.FlipCoin's flippers, an Effect.Create's creator, a PayGate's payer,
    -- a QualityChooser.EachPlayer's players, an Optionality's deciders or an
    -- OrElse's chooser, Parun.FilterPositionLintSpec's Together sweep.
    Together (NonEmpty.NonEmpty PlayerRef)
  | -- | CR 102.1 / 802.2: the players holding a role --
    -- Stand or Fall's "for each defending player". PlayerScope's InRole, for a
    -- position that takes a PlayerRef.
    InRole PlayerRole.PlayerRole
  | -- | CR 103.1 / 800.5: this neighbor of the perspective -- Barroom Brawl's
    -- "the opponent to your left", Hithlain Rope's "the player to your right".
    Neighbor Neighbor.Neighbor
  | -- | CR 104.3: the players who have lost the game, for a Scope.OverPlayers count (Rampant Frogantua).
    LostTheGame
  deriving (Eq, Ord, Show)
