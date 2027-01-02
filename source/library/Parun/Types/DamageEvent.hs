{-# LANGUAGE Safe #-}

module Parun.Types.DamageEvent where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Zone as Zone

-- | One instance of damage: a source dealt `amount` to `target`.
--
-- Every field past the first four is captured as the damage is dealt, because
-- it may be unaskable later (Parun.Engine.Event.Damage.damageEvent).
data DamageEvent = MkDamageEvent
  { source :: ObjectId.ObjectId,
    target :: Recipient.Recipient,
    amount :: Natural.Natural,
    -- | CR 120.10: this event's share of the excess its batch dealt the permanent; 0 for a player.
    --
    -- 0 until Parun.Engine.Damage.processDamage settles the batch.
    excess :: Natural.Natural,
    -- | CR 702.2e: whether the source had deathtouch WHEN THIS DAMAGE WAS DEALT.
    dealtByDeathtouch :: Bool,
    -- | CR 702.90d: whether the source had infect WHEN THIS DAMAGE WAS DEALT.
    dealtByInfect :: Bool,
    -- | CR 702.80b: whether the source had wither WHEN THIS DAMAGE WAS DEALT.
    --
    -- Read only for damage to a CREATURE (CR 120.3d): CR 120.3a's life-loss
    -- exception names infect alone.
    dealtByWither :: Bool,
    -- | CR 702.164b: the source's TOTAL TOXIC VALUE, for combat damage to a player (CR 120.3g).
    dealtByToxic :: Natural.Natural,
    -- | CR 702.15b: whom its lifelink pays, the source's controller or owner; Nothing without one.
    --
    -- Resolved at deal time (CR 702.15c), since asking later would read a board
    -- the CR 616.1 replacement loop has already moved.
    dealtByLifelink :: Maybe PlayerId.PlayerId,
    -- | CR 702.76a / 702.173a: WHO controlled the source when this damage was dealt, if anyone.
    dealtByController :: Maybe PlayerId.PlayerId,
    -- | CR 702.76a / 702.173a: the source's CREATURE TYPES when this damage was dealt.
    dealtByCreatureTypes :: Set.Set Subtype.Subtype,
    -- | CR 702.173a: whether the source was a COMMANDER (CR 903.3) when this damage was dealt.
    dealtByCommander :: Bool,
    -- | CR 120.1: the source's CARD TYPES when this damage was dealt.
    dealtByCardTypes :: Set.Set CardType.CardType,
    -- | CR 205.4: the source's SUPERTYPES when this damage was dealt.
    dealtBySupertypes :: Set.Set Supertype.Supertype,
    -- | CR 105.2: the source's COLORS when this damage was dealt.
    dealtByColors :: Set.Set Color.Color,
    -- | CR 201.2a: the source's NAMES when this damage was dealt.
    dealtByNames :: Set.Set CardName.CardName,
    -- | CR 400.1: the zone the source was in, or last was (CR 608.2h), when this damage was dealt.
    dealtFromZone :: Maybe Zone.Zone,
    -- | CR 115.1 / 601.2c: the source's own targets by slot then; empty if it was not on the stack.
    dealtByTargets :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient),
    -- | CR 115.1 / 609.1: the targets by slot of the spell or ability whose effect dealt this.
    causeTargets :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient),
    -- | CR 120.3: the recipient's card types as this damage was dealt; empty for a player.
    --
    -- Stamped with `excess` by Parun.Engine.Damage.processDamage, and empty
    -- until then.
    recipientCardTypes :: Set.Set CardType.CardType,
    -- | CR 120.3: who controlled the recipient, stamped likewise; Nothing for a player.
    recipientController :: Maybe PlayerId.PlayerId,
    -- | CR 120.4b: a creature recipient's toughness before results (CR 120.4c), stamped likewise.
    recipientToughness :: Maybe Integer,
    -- | CR 510 vs CR 608: combat damage or not, set at deal time.
    kind :: DamageKind.DamageKind,
    -- | CR 615.12: this event's damage can't be prevented, by the effect dealing it.
    unpreventable :: Bool,
    -- | Squirrellink's, on the source WHEN THIS DAMAGE WAS DEALT; it pays `dealtByController`.
    dealtBySquirrellink :: Bool,
    -- | Proliferatelink's, likewise.
    dealtByProliferatelink :: Bool,
    -- | Onionfect's, likewise.
    dealtByOnionfect :: Bool,
    -- | The effect dealing it says "psychic damage" (The Countering Runner).
    psychic :: Bool,
    -- | CR 701.14a: a creature dealt it by fighting, or by biting another creature.
    --
    -- docs/decisions/which-damage-a-biting-creature-deals-and-when-it-is-lethal.md.
    fightOrBite :: Bool,
    -- | CR 120.6: whether this event alone was lethal to a creature, stamped likewise; False for a player.
    lethal :: Bool
  }
  deriving (Eq, Ord, Show)
