{-# LANGUAGE Safe #-}

module Parun.Types.OfferCast where

import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2g: offer a player the cast of the objects a reference names, or of
-- the cards they own outside the game, under CR 310.12b's riders.
data OfferCast = MkOfferCast
  { -- | WHICH cards are on offer. CR 601.3's offer ranges over a SET as often
    -- as over one card (Shell of the Last Kappa's
    -- ObjectRef.EachCardInExiledPile, CR 607.2a). Several cards is a CHOICE
    -- first, one Prompt.ChooseOfferedCastSpell, and `repetition` below says
    -- whether it is asked once or over again.
    --
    -- Nothing where the offer names no object in the game, which only
    -- `outsideTheGame` below makes an offer of anything.
    ref :: Maybe ObjectRef.ObjectRef,
    -- | CR 400.11: whether the offer also ranges over the cards the caster owns
    -- outside the game (Spawnsire of Ulamog), Parun.Types.CastFromZone's
    -- `outsideTheGame` beside `ref` as it is beside that type's `from`.
    outsideTheGame :: Bool,
    -- | WHO casts. Rule 608.2g says "a player" rather than the resolving
    -- controller, and CR 601.2's announcements then belong to whoever that is --
    -- Wild Evocation's "that player casts it" is the upkeep player, not the
    -- enchantment's controller. Defaulted to the resolving controller, which is
    -- what CR 310.12b's and CR 702.94a's offers mean.
    caster :: PlayerRef.PlayerRef,
    -- | Whether the cast is CR 608.2g's "instructs" or its "allows" (Wild
    -- Evocation's "if able" is the mandatory one).
    --
    -- Mandatory does NOT mean the cast always happens: CR 601.3's prohibitions
    -- and an unpayable cost still stop it. Nor does it always remove the
    -- question -- CR 118.8c hands it back where the mandatory additional cost
    -- names cards of a stated quality in a hidden zone
    -- (Parun.Engine.Cost.statesHiddenQuality).
    optionality :: CastObligation.CastObligation,
    -- | CR 601.1a: whether the offer is to cast the card, or to PLAY it -- cast
    -- it, or play it as a land under CR 305.2a (Word of Command, Windbrisk
    -- Heights).
    verb :: PermissionVerb.PermissionVerb,
    -- | Elided when the offer carries neither rider, which is an ordinary cast
    -- of the card.
    offer :: CastOffer.CastOffer,
    -- | Whether the offer admits ONE of the cards `ref` names or any number of
    -- them -- the axis `optionality` above is not. Fevered Suspicion's "you may
    -- cast any number of spells from among those nonland cards" writes both: a
    -- may, repeated.
    repetition :: CastRepetition.CastRepetition,
    -- | CR 707.12: whether what is offered is a COPY of each object `ref`
    -- names, created in the zone that object is in, rather than the object
    -- itself (Mizzix's Mastery).
    --
    -- A field of THIS type and not of CastOffer because it changes WHICH
    -- OBJECTS the offer ranges over: Parun.Engine.Resolve.Effect's offerCast
    -- mints the copies before CR 601.3's choice, and `repetition` above then
    -- asks per copy (CR 707.12a).
    copied :: Bool,
    -- | CR 724.2: the resolving controller controls the caster while the spell
    -- this offer casts resolves (Word of Command).
    controlWhileResolving :: Bool,
    -- | CR 400.7h: the slot the SPELL this offer's cast puts on the stack is
    -- bound under, for a later sentence of the same effect to name (Storm of
    -- Memories' "if that spell would be put into a graveyard"). Left unbound by
    -- a declined offer and by CR 601.2e's reversal.
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
