{-# LANGUAGE Safe #-}

module Parun.Types.ObjectRef where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Set as Set
import qualified Parun.Types.AttachedToBound as AttachedToBound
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
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.RandomCardInGraveyard as RandomCardInGraveyard
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TopOfGraveyard as TopOfGraveyard
import qualified Parun.Types.TopOfLibrary as TopOfLibrary
import qualified Parun.Types.TopOfLibraryUntil as TopOfLibraryUntil

-- | WHICH OBJECTS an object-affecting effect names -- the object-side counterpart
-- of Parun.Types.PlayerRef.
--
-- InSlot stands apart from the other arms: its objects were named BEFORE the
-- effect runs -- a slot, filled at cast or as the ability was placed -- where
-- every other arm's are found AS it runs. That is the distinction CR 115.10a
-- draws: only InSlot can name a target, and AllOf only by holding one.
data ObjectRef
  = -- | CR 601.2c / 608.2b: the objects bound in a slot -- the one Recipient a
    -- target or a reserved binding put there, or every member where the slot
    -- holds a group, which is a definition rather than a target (CR 115.10a).
    InSlot SlotName.SlotName
  | -- | CR 109.2 / Day of Judgment: every permanent on the battlefield matching
    -- the Filter, swept when the effect executes (CR 608.2h).
    EachMatching (Filter.Filter Keyword.Keyword)
  | -- | CR 109.2a / Rise of the Dark Realms: every card matching the Filter in the
    -- graveyards the payload's ZoneScope names.
    EachCardInGraveyard EachCardInGraveyard.EachCardInGraveyard
  | -- | CR 109.2a / Ignorant Bliss: every card in the resolving controller's hand,
    -- nullary because CR 400.2's hidden zone and CR 109.5's "you" leave neither a
    -- player nor a filter to state.
    EachCardInYourHand
  | -- | CR 400.1 / 109.2a / Amnesia, Leveler, Mindblaze: every card the
    -- optional Filter matches in the hands or libraries the payload names. Not
    -- CR 701.23a's search, so no search trigger fires and CR 701.24 shuffles
    -- nothing -- proved by Parun.BoardEffectSpec's "CR 701.23a a sweep is not a
    -- search, and CR 701.24 shuffles nothing".
    EachCardInHiddenZone EachCardInHiddenZone.EachCardInHiddenZone
  | -- | CR 108.2: every card the Filter matches, in every zone at once --
    -- Static Discharge's "cards you own" (HeldBy Owner) and Glimmervoid Basin's
    -- "card not on the battlefield". Never a token or a copy, which CR 108.2
    -- keeps out of "card".
    EachCard (Filter.Filter Keyword.Keyword)
  | -- | CR 607.2a / Hoarding Dragon, Synthetic Split Reliquary: every card in
    -- exile in one of this effect's source's linked piles, narrowed by the
    -- optional Filter, or only its top card (Parallel Thoughts).
    EachCardInExiledPile EachCardInExiledPile.EachCardInExiledPile
  | -- | CR 702.99a / Last Thoughts: every card in exile encoded on this effect's
    -- source, narrowed by the optional Filter.
    EachCardEncodedOnSource (Maybe (Filter.Filter Keyword.Keyword))
  | -- | CR 109.2b / Swift Silence: every spell on the stack matching the Filter,
    -- abilities excluded (CR 113.9).
    EachSpell (Filter.Filter Keyword.Keyword)
  | -- | CR 113.9 / Kadena's Silencer: every activated or triggered ability on the
    -- stack matching the Filter, spells excluded (CR 112.1). The arm above's
    -- mirror, over the other kind of object the zone holds.
    EachAbility (Filter.Filter Keyword.Keyword)
  | -- | CR 405.1 / Glen Elendra's Answer: every object on the stack matching the
    -- Filter, without either arm above's kind test.
    EachOnStack (Filter.Filter Keyword.Keyword)
  | -- | CR 120.3a: the players a PlayerRef names, narrowed by an optional
    -- player Filter -- Molten Disaster's "each player", Soul Immolation's "each
    -- opponent", the seat Stuffy Doll chose, Deflecting Palm's "that source's
    -- controller" and Disorder's "each player who controls a white creature".
    -- Parun.ReplacementSpec's Molten Disaster case proves that a clause naming
    -- this arm beside an EachMatching is one CR 608.2f batch.
    Players PlayersWho.PlayersWho
  | -- | CR 401.2 / 121.1 / Count on Luck, Act on Impulse: the cards on top of the
    -- libraries the payload's PlayerRef names, as deep as its Quantity, deepest
    -- named last.
    TopOfLibrary TopOfLibrary.TopOfLibrary
  | -- | CR 401.2 / Treasure Hunt, Open the Way: the cards on top of a library down
    -- to and INCLUDING the one whose match completes the payload's count, or
    -- its cap in cards if that comes first (Thought Dissector).
    TopOfLibraryUntil TopOfLibraryUntil.TopOfLibraryUntil
  | -- | CR 404.1 / Soldevi Digger, Phyrexian Grimoire, Corpse Dance, Phyrexian
    -- Furnace: the cards at one end of the graveyards the payload's PlayerRef
    -- names that match its Filter, as many as its Quantity, newest named first --
    -- the top being the LAST members of the pile, the opposite end from the
    -- library arms above (Parun.Engine.Game.insertIntoZone appends a graveyard
    -- arrival). No prompt:
    -- CR 404.2 leaves the order out of the players' hands, so a depth names
    -- exactly those cards.
    TopOfGraveyard TopOfGraveyard.TopOfGraveyard
  | -- | CR 608.2d / Port of Karfell: a card in a graveyard matching the Filter,
    -- chosen as the effect runs rather than targeted (CR 115.1).
    --
    -- The payload's count is what Fall of the Thran's "each player returns two
    -- land cards from their graveyard" states, and the picks it names are
    -- DISTINCT -- Parun.MassEffectSpec's "CR 608.2d each player returns two
    -- DISTINCT land cards from their own graveyard" is what proves it.
    --
    -- A QUESTION rather than a read, asked by
    -- Parun.Engine.Resolve.Common.askingObjects; Parun.EffectLintSpec's
    -- inertChoosers states which opcodes may carry it.
    ChosenCardInGraveyard ChosenCardInGraveyard.ChosenCardInGraveyard
  | -- | CR 608.2d / 402.3 / Karn Liberated: cards in a hand matching the Filter,
    -- as many as the payload's count, chosen as the effect runs by the seat whose
    -- hand it is -- which is why one PlayerRef does the chooser's and the zone's
    -- duty at once.
    --
    -- Unprinted: a target in a hidden zone. Parun has no target pool over one,
    -- so this is never a target.
    ChosenCardInHand ChosenCardInHand.ChosenCardInHand
  | -- | CR 608.2d / Commune with the Gods: a card chosen out of the group a slot
    -- holds -- the printed "from among them" -- read through
    -- Parun.Engine.Resolve.Common.fromAmongMembers.
    ChosenCardFromAmong ChosenCardFromAmong.ChosenCardFromAmong
  | -- | CR 608.2c / Mulch: every card in the group a slot holds that the Filter
    -- matches -- the printed "all land cards revealed this way", the arm above's
    -- plural and a read rather than a question.
    EachCardFromAmong EachCardFromAmong.EachCardFromAmong
  | -- | CR 701.20a / 701.9b / Merfolk Spy, Fall, Hymn to Tourach, and Alchemy's
    -- seek / Gate to Seatower: the cards randomness names out of the hidden
    -- zones the PlayerRef names, asked of the interpreter through
    -- Prompt.RandomObject and filtered back against the candidates.
    RandomCard RandomCard.RandomCard
  | -- | CR 404.1 / 608.2c / Ghoulraiser, Make a Wish: the cards randomness names
    -- out of the graveyards the ZoneScope names, asked of the interpreter through
    -- Prompt.RandomObject and filtered back against the candidates. The arm above
    -- over a PUBLIC zone (CR 400.2), which is why a ZoneScope stands where that
    -- arm's single PlayerRef does.
    RandomCardInGraveyard RandomCardInGraveyard.RandomCardInGraveyard
  | -- | CR 608.2b / 608.2d: one object out of what the inner ref names as the
    -- effect runs, drawn at random (Capricious Efreet) or chosen by the resolving
    -- controller (Zack Fair's "an Equipment that was attached to Zack Fair").
    OneAmong CardSelection.CardSelection ObjectRef
  | -- | CR 608.2d: the permanents on the battlefield -- or the objects
    -- in another shared zone, Mirror of Fate's exile -- matching the payload's
    -- Filter that its chooser picks as the effect runs, one or up to a ceiling
    -- (Hanweir Battlements, Wormfang Crab; Tovolar, Dire Overlord, Teferi, Hero
    -- of Dominaria). Parun.Engine.Resolve.Common.chosenPermanents asks it.
    ChosenPermanents ChosenPermanents.ChosenPermanents
  | -- | CR 303.4b / 301.5a / 608.2h / 400.7f: the permanents attached to the object a slot holds,
    -- or attached as it left, or the Aura cards those became (Rhuk, Hexgold Nabber; Fumble; Cass, Hand of Vengeance).
    AttachedToBound AttachedToBound.AttachedToBound
  | -- | CR 508.1b / 608.2h: the player or planeswalker, never a battle, the creature
    -- a slot holds is attacking, or was attacking as it left (Scorch Spitter).
    AttackedBy SlotName.SlotName
  | -- | CR 303.4b / 301.5a / 608.2h: the object the one a slot holds is attached to, or was as that one left, by that id, when the payload's filter admits it.
    HostOfBound HostOfBound.HostOfBound
  | -- | CR 120.1 / 608.2h: who controlled the latest source the Filter admits to damage you this turn, as it dealt it.
    LastDamagerController (Filter.Filter Keyword.Keyword)
  | -- | CR 120.1 / 608.2h: each source of this turn's damage the payload admits,
    -- as it is now or last existed (Maelstrom Archangel Avatar's "each creature
    -- you controlled at the time it dealt combat damage to a player this turn").
    DamageSourcesThisTurn DamageSources.DamageSources
  | -- | CR 400.7j with the printed "from anywhere": the object a slot holds,
    -- followed to wherever it is now.
    FromAnywhere FromAnywhere.FromAnywhere
  | -- | CR 113.10 / 607.2a: in a granted ability, the objects this names as the
    -- grant applies (Massimo, the Magician's "the exiled card").
    AtGrant ObjectRef
  | -- | AtGrant's BAKED half, and runtime-only: these objects, while each is
    -- still the object it was (CR 400.7). Written by
    -- Parun.Engine.Resolve.Common.bakeAtGrant; no card may write it.
    Specific (Set.Set ObjectId.ObjectId)
  | -- | CR 608.2f: every object each ref names, as one action on all of them --
    -- Hanweir Battlements' source and chosen permanent, proved by Parun.MeldSpec's
    -- "CR 608.2f the pair leaves the battlefield in one event".
    AllOf (NonEmpty.NonEmpty ObjectRef)
  deriving (Eq, Ord, Show)
