{-# LANGUAGE Safe #-}

module Parun.Types.OfferCast where

import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OutsideOffer as OutsideOffer
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2g: offer a player the cast of the objects a reference names, or of
-- cards outside the game.
data OfferCast = MkOfferCast
  { -- | Which cards are on offer (CR 601.3), Nothing for none in the game.
    ref :: Maybe ObjectRef.ObjectRef,
    -- | CR 400.11: which cards outside the game are on offer too, if any.
    outsideTheGame :: Maybe OutsideOffer.OutsideOffer,
    -- | CR 608.2g: who casts, and so makes CR 601.2's announcements.
    caster :: PlayerRef.PlayerRef,
    -- | Whether CR 608.2g's effect instructs the cast or allows it.
    --
    -- An instruction may still go undone: CR 601.3 can prohibit the cast, its
    -- cost can be unpayable, and CR 118.8c can hand the question back.
    optionality :: CastObligation.CastObligation,
    -- | CR 601.1a: whether the offer is to cast the card, or to play it, as a land too (CR 305.2a).
    verb :: PermissionVerb.PermissionVerb,
    -- | The riders the cast carries, if any.
    offer :: CastOffer.CastOffer,
    -- | Whether the offer admits one of the cards `ref` names or any number of them.
    repetition :: CastRepetition.CastRepetition,
    -- | CR 707.12: whether a copy of each object `ref` names is offered, not the object itself.
    copied :: Bool,
    -- | CR 724.2: the resolving controller controls the caster while the spell cast resolves.
    controlWhileResolving :: Bool,
    -- | CR 607.2d: the spell cast takes the choices the source's own abilities made, for a card's other face.
    handingChoices :: Bool,
    -- | CR 601.2c: what the cast must target, Nothing for whatever its caster chooses.
    targeting :: Maybe ObjectRef.ObjectRef,
    -- | CR 400.7h: the slot for the spell cast, unbound if declined or reversed (CR 601.2e).
    slot :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
