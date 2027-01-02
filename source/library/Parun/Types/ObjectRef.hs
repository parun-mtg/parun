{-# LANGUAGE Safe #-}

module Parun.Types.ObjectRef where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Set as Set
import qualified Parun.Types.AttachedToBound as AttachedToBound
import qualified Parun.Types.AttackedBy as AttackedBy
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.DamageSources as DamageSources
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.EachCardInGraveyard as EachCardInGraveyard
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FromAnywhere as FromAnywhere
import qualified Parun.Types.HostOfBound as HostOfBound
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.RandomCardInGraveyard as RandomCardInGraveyard
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TopOfGraveyard as TopOfGraveyard
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TopOfLibraryUntil as TopOfLibraryUntil

-- | Which objects an object-affecting effect names. Only InSlot, whose objects
-- were named before the effect runs, can name a target, and AllOf by holding
-- one (CR 115.10a).
data ObjectRef
  = -- | CR 601.2c / 608.2b: the objects a slot holds, a target or a defined group (CR 115.10a).
    InSlot SlotName.SlotName
  | -- | CR 109.2: every permanent matching the filter, swept as the effect executes (CR 608.2h).
    EachMatching (Filter.Filter Keyword.Keyword)
  | -- | CR 109.2a: every card matching the filter in the graveyards the ZoneScope names.
    EachCardInGraveyard EachCardInGraveyard.EachCardInGraveyard
  | -- | CR 109.2a: every card in the resolving controller's hand.
    EachCardInYourHand
  | -- | CR 400.1 / 109.2a: every matching card in the hands or libraries named, which is no search.
    --
    -- (Parun.BoardEffectSpec's "a sweep is not a search")
    EachCardInHiddenZone EachCardInHiddenZone.EachCardInHiddenZone
  | -- | CR 108.2: every card the filter matches, in every zone at once, never a token or a copy.
    EachCard (Filter.Filter Keyword.Keyword)
  | -- | CR 903.3: each commander of the players named, in every zone, phased out or a token included.
    EachCommander PlayerRef.PlayerRef
  | -- | CR 109.1: every object matching the filter, in every zone at once, and each that comes to later.
    --
    -- Written in a Face.gameStartActions alone (Parun.EffectLintSpec): what a
    -- resolving spell or ability modifies is fixed as it begins (CR 611.2c).
    EachAnywhere (Filter.Filter Keyword.Keyword)
  | -- | CR 607.2a: every matching card, or only the top one, of a linked exile pile of the source.
    EachCardInExiledPile EachCardInExiledPile.EachCardInExiledPile
  | -- | CR 702.99a: every matching card in exile encoded on this effect's source.
    EachCardEncodedOnSource (Maybe (Filter.Filter Keyword.Keyword))
  | -- | CR 109.2b: every spell on the stack matching the filter, abilities excluded (CR 113.9).
    EachSpell (Filter.Filter Keyword.Keyword)
  | -- | CR 113.9: every activated or triggered ability matching the filter, spells excluded.
    EachAbility (Filter.Filter Keyword.Keyword)
  | -- | CR 405.1: every object on the stack matching the filter, spell or ability.
    EachOnStack (Filter.Filter Keyword.Keyword)
  | -- | CR 120.3a: the players a PlayerRef names, narrowed by any filter (Parun.ReplacementSpec).
    Players PlayersWho.PlayersWho
  | -- | CR 401.2 / 121.1: the top cards of the libraries named, deepest named last.
    TopOfLibrary TopOfLibrary.TopOfLibrary
  | -- | CR 401.2: a library's top cards through the match completing the count, or up to a cap.
    TopOfLibraryUntil TopOfLibraryUntil.TopOfLibraryUntil
  | -- | CR 404.1: the matching cards at one end of the graveyards named, newest named first.
    --
    -- A graveyard's top is the last of its pile, the opposite end from a
    -- library's (Parun.Engine.Game.insertIntoZone).
    TopOfGraveyard TopOfGraveyard.TopOfGraveyard
  | -- | CR 608.2d: distinct graveyard cards, chosen as the effect runs (Parun.MassEffectSpec).
    --
    -- A question, which only the opcodes in Parun.EffectLintSpec's
    -- inertChoosers may carry.
    ChosenCardInGraveyard ChosenCardInGraveyard.ChosenCardInGraveyard
  | -- | CR 608.2d / 402.3: matching cards in a hand, chosen as the effect runs by whoever's it is.
    --
    -- Unprinted: a target in a hidden zone. Parun has no target pool over one,
    -- so this is never a target.
    ChosenCardInHand ChosenCardInHand.ChosenCardInHand
  | -- | CR 608.2d: a card chosen out of the group a slot holds.
    ChosenCardFromAmong ChosenCardFromAmong.ChosenCardFromAmong
  | -- | CR 608.2c: every card in the group a slot holds that the filter matches, or the first.
    EachCardFromAmong EachCardFromAmong.EachCardFromAmong
  | -- | CR 701.20a / 701.9b: cards drawn at random from the hidden zones named.
    RandomCard RandomCard.RandomCard
  | -- | CR 404.1 / 608.2c: cards drawn at random from the graveyards the ZoneScope names.
    RandomCardInGraveyard RandomCardInGraveyard.RandomCardInGraveyard
  | -- | CR 608.2b / 608.2d: one of what the ref names as the effect runs, at random or chosen.
    OneAmong CardSelection.CardSelection ObjectRef
  | -- | CR 608.2d: the matching objects of a shared zone its chooser picks as the effect runs.
    ChosenPermanents ChosenPermanents.ChosenPermanents
  | -- | CR 303.4b / 301.5a / 608.2h / 400.7f: what is or last was attached to a slot's object.
    AttachedToBound AttachedToBound.AttachedToBound
  | -- | CR 508.1b / 608.2h: the player, planeswalker or, where it says so, battle a slot's creature attacks.
    AttackedBy AttackedBy.AttackedBy
  | -- | CR 303.4b / 301.5a / 608.2h: what a slot's object is attached to, or was as it left.
    HostOfBound HostOfBound.HostOfBound
  | -- | CR 120.1 / 608.2h: who then controlled the latest source admitted to damage you this turn.
    LastDamagerController (Filter.Filter Keyword.Keyword)
  | -- | CR 120.1 / 608.2h: each source of a turn's damage admitted, as it is now or last was.
    DamageSources DamageSources.DamageSources
  | -- | CR 400.7j: the object a slot holds, followed to wherever it is now.
    FromAnywhere FromAnywhere.FromAnywhere
  | -- | CR 113.10 / 607.2a: in a granted ability, the objects this names as the grant applies.
    AtGrant ObjectRef
  | -- | AtGrant's baked half: these objects, while each is still the object it was (CR 400.7).
    --
    -- Runtime-only: no card may write it.
    Specific (Set.Set ObjectId.ObjectId)
  | -- | CR 608.2f: every object each ref names, as one action on all of them (Parun.MeldSpec).
    AllOf (NonEmpty.NonEmpty ObjectRef)
  deriving (Eq, Ord, Show)
