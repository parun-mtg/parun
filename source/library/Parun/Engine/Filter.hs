{-# LANGUAGE Safe #-}

module Parun.Engine.Filter where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Functor.Identity as Identity
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Monoid as Monoid
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Void as Void
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Engine.NameWords as NameWords
import qualified Parun.Engine.NoteList as NoteList.Engine
import qualified Parun.Engine.RulesText as RulesText
import qualified Parun.Engine.Sector as Sector
import qualified Parun.Engine.Subtype as Subtype.Engine
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Natural as Natural.Extra
import qualified Parun.Types.AbilityFacts as AbilityFacts
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityTrait as AbilityTrait
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActedOn as ActedOn
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.Actor as Actor
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AnchorPool as AnchorPool
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.BlockRoads as BlockRoads
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockStatus as BlockStatus
import qualified Parun.Types.BoundMeasure as BoundMeasure
import qualified Parun.Types.CandidateScope as CandidateScope
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSide as CardSide
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.ChoiceReading as ChoiceReading
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControllerGrant as ControllerGrant
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterLinked as CounterLinked
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagedParty as DamagedParty
import qualified Parun.Types.DealtDamageTo as DealtDamageTo
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.DifferingValue as DifferingValue
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.ExileMark as ExileMark
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Expansion as Expansion
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FilterPerspective as FilterPerspective
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HoldsBound as HoldsBound
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordCostPart as KeywordCostPart
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LetterPlace as LetterPlace
import qualified Parun.Types.LibraryDeparture as LibraryDeparture
import qualified Parun.Types.Links as Links
import qualified Parun.Types.Lookback as Lookback
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.NameChooser as NameChooser
import qualified Parun.Types.NamePlace as NamePlace
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.NoteList as NoteList
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OtherCandidates as OtherCandidates
import qualified Parun.Types.PairedAction as PairedAction
import qualified Parun.Types.Pairing as Pairing
import qualified Parun.Types.Parity as Parity
import qualified Parun.Types.ParityOperand as ParityOperand
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerMeasure as PlayerMeasure
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.PrintedFact as PrintedFact
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingBorder as PrintingBorder
import qualified Parun.Types.PrintingFacts as PrintingFacts
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.PrintingMark as PrintingMark
import qualified Parun.Types.ProducedType as ProducedType
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Rarity as Rarity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SelfInclusion as SelfInclusion
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.SourceLink as SourceLink
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.Status as Status
import qualified Parun.Types.StickerContent as StickerContent
import qualified Parun.Types.StickerKind as StickerKind
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.StoredResult as StoredResult
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TallyShare as TallyShare
import qualified Parun.Types.TapCount as TapCount
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TextBoxPrint as TextBoxPrint
import qualified Parun.Types.Ties as Ties
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

-- The characteristics a Filter atom consults. Built by the projection on the
-- battlefield and stack, by the printed card elsewhere (both in
-- Parun.Engine.Projection), or by `playerView` for a player.
--
-- A field read off the object is empty, False or Nothing where no object stands
-- behind the view, unless its note says otherwise.
data View = MkView
  { -- CR 201.1 / 709.4a: the candidate's names, so that HasName asks
    -- MEMBERSHIP. Read off the CR 613 projection wherever there is an object,
    -- in any zone, and off the printed face where the builder holds only a
    -- face.
    --
    -- Empty for a player, an ability on the stack (CR 405.1) and a face-down
    -- object (CR 708.2a).
    names :: Set.Set CardName.CardName,
    -- | CR 113.6b: the names N for which effects from spells named N count the
    -- candidate as a card named N while it is in a graveyard
    -- (Parun.Types.Face.countsAsNamedFor), read off the projection, so a
    -- layer-6 wipe empties it.
    countsAsNamedFor :: Set.Set CardName.CardName,
    -- | CR 113.3d: how many creatures the candidate is to Parun.Engine.Count's
    -- counts of creatures (Parun.Types.Face.countsAsCreatures); Nothing is one.
    countsAsCreatures :: Maybe Natural.Natural,
    -- | CR 207.1: the candidate's rules text, without the reminder text in it
    -- (CR 207.2a).
    rulesText :: Text.Text,
    -- | CR 207.2c / 701: the ability words and keyword actions its text names, as
    -- RulesText writes them; none once its abilities are lost.
    textNames :: Set.Set Text.Text,
    cardTypes :: Set.Set CardType.CardType,
    supertypes :: Set.Set Supertype.Supertype,
    colors :: Set.Set Color.Color,
    -- | PC.damageColors: the colours the candidate's damage is read as coming
    -- from where they differ from `colors`, which only
    -- Parun.Engine.Replacement.damageSourceView reads. Nothing on a snapshot.
    damageColors :: Maybe (Set.Set Color.Color),
    subtypes :: Set.Set Subtype.Subtype,
    -- CR 702: the candidate's keyword abilities, each with how many instances
    -- it has: HasKeyword asks membership, and Measure.TotalKeywordValue sums
    -- (CR 702.164b). Read from the PROJECTION on the battlefield (CR 613.1f)
    -- and from the printed card off it.
    keywords :: Map.Map Keyword.Type.Keyword Natural.Natural,
    -- CR 702.5a: the candidate's enchant abilities, read like `keywords`.
    enchant :: [TargetSlot.TargetSlot],
    power :: Maybe Integer,
    -- CR 208.1: read as `power` is, and Nothing wherever it is.
    toughness :: Maybe Integer,
    -- CR 208.4b: `power` and `toughness` as layer 7b left them, off the
    -- projection's stamp (ProjectedCharacteristics.basePower) or a printed
    -- face's boxes, and Nothing wherever `power` is.
    basePower :: Maybe Integer,
    baseToughness :: Maybe Integer,
    -- CR 208.2: the printed numbers beside them
    -- (ProjectedCharacteristics.printedPower), Nothing in the same places.
    printedPower :: Maybe Integer,
    printedToughness :: Maybe Integer,
    -- Alchemy's intensity (Parun.Types.ProjectedCharacteristics.intensity),
    -- read off the projection in every zone.
    intensity :: Maybe Integer,
    -- CR 202.3: the candidate's mana value, off the CR 613 projection on the
    -- battlefield (CR 707.2) and the printed cost elsewhere.
    --
    -- Just for every OBJECT, an ability on the stack included (CR 109.1,
    -- 202.3a; Parun.CounterspellSpec's Synthetic Weigh the Trigger group).
    -- Nothing for a player, or an event snapshot carrying no object.
    manaValue :: Maybe Integer,
    -- CR 202.1: the mana cost itself, read where `manaValue` is, and Nothing
    -- also for a CR 202.1b land. Not recoverable from the value.
    manaCost :: Maybe ManaCost.ManaCost,
    -- CR 207.1 / 208.1: the digits written in its mana cost, text box, power and
    -- toughness (Parun.Engine.Numeral.shown).
    numerals :: Set.Set Natural.Natural,
    controller :: Maybe PlayerId.PlayerId,
    -- CR 108.3 / 111.2: the candidate's OWNER, off Object.owner, which only
    -- Game.setOwner rewrites, so no projection is consulted.
    --
    -- An object view answers it in every zone, where CR 108.4 gives a card
    -- outside the battlefield and the stack no controller. An event snapshot
    -- answers both off the arm rather than off an object
    -- (Count.viewOfSnapshot), and one whose object left no CR 608.2h record
    -- behind answers neither.
    --
    -- Nothing for a player view, or a printed card being matched by a search.
    owner :: Maybe PlayerId.PlayerId,
    -- CR 400.1: which ZONE the candidate object is in, off Object.zone: a zone
    -- is no characteristic (CR 109.3), so no CR 613 layer writes one.
    --
    -- Nothing for a player view, an event snapshot, a printed card being
    -- matched by a search, and an object outside the game (CR 400.11).
    zone :: Maybe Zone.Zone,
    -- CR 601.2a: which zone the candidate was moved to the stack FROM when it
    -- was cast, off Parun.Types.Object.castFrom. Not derivable from `zone` (CR
    -- 400.7). Nothing for everything that was never cast.
    castFrom :: Maybe CastOrigin.CastOrigin,
    -- CR 400.1 / 601.2a: whose hand, library or graveyard `castFrom` was, off
    -- Parun.Types.Object.castFromPileOf.
    castFromPileOf :: Maybe PlayerId.PlayerId,
    -- CR 400.7d / 601.2a: who cast the candidate spell, or the spell the
    -- candidate permanent was, off Parun.Engine.Game.casterOf. Nothing wherever
    -- `castFrom` is.
    castBy :: Maybe PlayerId.PlayerId,
    -- CR 305.1: who played the candidate permanent as a land, off
    -- Object.landPlayedBy.
    landPlayedBy :: Maybe PlayerId.PlayerId,
    -- CR 310.9e: the candidate's protector, off Object.protector (or
    -- LastKnown.protector). Nothing for anything not a battle as it entered (CR
    -- 310.9a).
    protector :: Maybe PlayerId.PlayerId,
    -- CR 406.3 / 607.2a: who the exiling instruction told to exile the
    -- candidate, off Object.exiledBy. Nothing for anything not in exile.
    exiledBy :: Maybe PlayerId.PlayerId,
    -- CR 110.2a: who is putting the candidate onto the battlefield, off
    -- Scratch.enteringPutters, or who put it there, off its arrival's
    -- Moved.putBy (Parun.Engine.Count.snapshotView). Nothing outside the
    -- candidate's own entry loop and an arrival look-back.
    putter :: Maybe PlayerId.PlayerId,
    -- CR 115.1: what the candidate TARGETS, for a spell or ability on the
    -- stack, read live off its target-slot bindings
    -- (Parun.Engine.Projection.View.targetsOfStackObject) so that CR 115.7's
    -- change-of-target is seen at once. The union over the slots: TargetsSource
    -- and TargetsPlayer ask membership, never arity.
    --
    -- Empty for everything that targets nothing, and for a spell read at the
    -- CASTABILITY gate, which runs before CR 601.2c has chosen anything:
    -- Parun.Engine.Cast.castProposed says what that costs.
    targets :: Set.Set Recipient.Recipient,
    -- The view of each recipient above, for TargetsOnlyOne's and
    -- TargetsMatching's nests. Filled by
    -- Parun.Engine.Projection.View.targetViewsOfStackObject, through the
    -- bounded `peers` reader `attachedToView` takes.
    --
    -- LAZY on purpose: every stack object's view would otherwise project its
    -- targets whether or not any filter asks.
    --
    -- A key of `targets` missing here is a target whose object is gone (CR
    -- 608.2b), and the atom answers False for it.
    targetViews :: Map.Map Recipient.Recipient View,
    -- CR 601.2c: how many targets the candidate has, an object counted once per
    -- instance of the word "target" that chose it -- the ARITY `targets`
    -- forgets by taking the union. Zero wherever `targets` is empty.
    targetCount :: Natural.Natural,
    -- Which object this view is OF. Nothing for a printed card off the
    -- battlefield, which is not an object, so IsSource is False there.
    identity :: Maybe ObjectId.ObjectId,
    -- Which PLAYER this view is of, when the candidate is a player rather than
    -- an object (CR 115.1's "target opponent"). Nothing for every object view.
    -- The two candidate kinds share one View type because Filter.matches folds
    -- And/Or/Not over whatever it is given and would otherwise need two trees.
    playerIdentity :: Maybe PlayerId.PlayerId,
    -- CR 508.1k: is this candidate an attacking creature right now? Not a
    -- characteristic (CR 109.3), so read from TurnRegisters.combat, or for an
    -- object that has left off CR 608.2h's record of it
    -- (Parun.Engine.Count.lastKnownView).
    attacking :: Bool,
    -- CR 506.5 / 506.6: among which attackers is this candidate attacking alone
    -- right now? Read off the same map as `attacking`, and empty wherever that
    -- is False.
    attackingAlone :: Set.Set AloneAmong.AloneAmong,
    -- CR 508.1b: WHICH PLAYER is this candidate attacking? The value
    -- `attacking`'s key maps to in Combat.attackers.
    --
    -- Nothing also for an attacking creature whose AttackTarget is a
    -- planeswalker or a battle: CR 509.1a and CR 802.4a keep "that player"
    -- apart from "a planeswalker they control", so this is never CR 508.5's
    -- defending player (Parun.Engine.Defender).
    --
    -- An attack look-back's member answers whom it was declared attacking,
    -- `attacking` or not (Parun.Engine.Count.snapshotView).
    attackingPlayer :: Maybe PlayerId.PlayerId,
    -- CR 508.1b: WHICH planeswalker is this candidate attacking, and WHO
    -- CONTROLS it? Disjoint from `attackingPlayer` by construction. The
    -- CONTROLLER, which CR 613.1b's layer 2 can move, never CR 108.3's owner.
    -- Nothing wherever `attacking` is False.
    attackingPlaneswalker :: Maybe (ObjectId.ObjectId, PlayerId.PlayerId),
    -- CR 508.1b: the view of the BATTLE this candidate is attacking, whole
    -- because its holders come apart: CR 310.12a puts a Siege's protector among
    -- its controller's opponents. Nothing wherever `attacking` is False.
    attackingBattle :: Maybe View,
    -- CR 508.3b / 805.10c: the attacking players who DECLARED an attack at this
    -- candidate this COMBAT PHASE. Off Combat.declaredAttackedBy, a LOOK-BACK
    -- within the phase, so CR 506.4's removal from combat leaves it standing.
    --
    -- A PLAYER candidate can answer it too, but only when filled from the board
    -- by Parun.Engine.Count.playerView.
    declaredAttackedBy :: Set.Set PlayerId.PlayerId,
    -- CR 509.1g: is this candidate a blocking creature right now? Read from
    -- TurnRegisters.combat: Combat.blockers is keyed by attacker, and a
    -- blocking creature is a MEMBER of some attacker's set.
    blocking :: Bool,
    -- CR 506.5: is it blocking, and no other creature?
    blockingAlone :: Bool,
    -- CR 509.1h: is this candidate a blocked or an unblocked creature right
    -- now, or neither -- not attacking, or blockers not yet declared? Read off
    -- the same map as `blocking`, but from its KEYS, which is
    -- Parun.Engine.Combat.isBlocked's question and never `blocking`'s.
    blockStatus :: Maybe BlockStatus.BlockStatus,
    -- CR 509.1g: the creatures blocking this candidate right now, the member
    -- set Combat.blockers keeps under its key. Empty wherever `blockStatus` is
    -- not Just Blocked.
    blockers :: Set.Set ObjectId.ObjectId,
    -- CR 509.1g: the attacking creatures this candidate is blocking right now:
    -- the keys of Combat.blockers whose member set holds it. Empty for a
    -- creature whose every attacker has left combat (Combat.blockingNothing),
    -- which `blocking` still counts. Count.lastKnownView answers it for a
    -- departed blocker from LastKnown.blocking (CR 603.10a).
    blocked :: Set.Set ObjectId.ObjectId,
    -- CR 702.22c / 702.22f: the other creatures still attacking in this
    -- candidate's band, through Game.bandmatesOf. Count.lastKnownView answers
    -- it for a departed attacker from LastKnown.bandmates (CR 608.2h).
    bandmates :: Set.Set ObjectId.ObjectId,
    -- CR 509.1g: `blocked`'s attackers as views, through `peers`, for
    -- IsBlocking Just's nest. Lazy in its spine for `attachedViews`' reason.
    blockedViews :: [View],
    -- CR 608.2i: did this candidate attack, enlist or block earlier this turn?
    -- A look-back read of the turn-scoped GameEvent log. Every role a
    -- declaration answers, so an attack puts @Attacked@ in with and without its
    -- announced kind, and with and without its defending player (CR 506.2). The
    -- roles that carry no partner; `blocksThisTurn` answers those that do. Each
    -- beside the narrowest window its declaration falls in (`windowReaches`).
    --
    -- LAZY: filling it folds the whole turn's event log.
    declaredThisTurn :: Set.Set (AttackWindow.AttackWindow, DeclaredRole.DeclaredRole PlayerId.PlayerId Void.Void),
    -- CR 509.3b / 509.3d / 608.2i: each block this candidate was part of this
    -- turn, by its role in it, with the partner as it stood at the block
    -- (Parun.Engine.Count.blocksThisTurn), beside the narrowest window the
    -- block falls in (`windowReaches`) and the narrowest roads (`roadsReach`).
    -- LAZY for `declaredThisTurn`'s reason, and in its spine for
    -- `attachedViews`'.
    blocksThisTurn :: [(AttackWindow.AttackWindow, BlockRoads.BlockRoads, BlockRole.BlockRole, View)],
    -- CR 508.1a: the players during whose own most recent turn this candidate
    -- was declared as an attacker (Game.attackedInOwnLastTurns). Keyed rather
    -- than one answer because AttackedInControllersLastTurn asks the
    -- CONTROLLER's turn, and a caller may re-aim `controller` after the builder
    -- ran. LAZY for `declaredThisTurn`'s reason.
    attackedInOwnLastTurns :: Set.Set PlayerId.PlayerId,
    -- CR 508.1a-d: could this candidate have been declared as an attacker in
    -- one of this turn's declare attackers steps? Membership of
    -- TurnRegisters.couldAttackThisTurn.
    couldAttackThisTurn :: Bool,
    -- CR 508.1a: was this candidate DECLARED as an attacker this COMBAT PHASE?
    -- Not `attacking`: CR 506.4 removal ends the attacking and leaves the
    -- declaration standing, and CR 508.1k writes `attacking` only after CR
    -- 508.1j's payment while this is written before it.
    declaredAttackerThisCombat :: Bool,
    -- CR 509.1a: the same question on CR 509's side, against `blocking` and CR
    -- 509.1g.
    declaredBlockerThisCombat :: Bool,
    -- CR 506.7: did an effect require this candidate to attack as this combat
    -- phase's attackers were declared? Membership of Combat.hadToAttack.
    hadToAttackThisCombat :: Bool,
    -- | CR 701.15b: is the candidate goaded? Object.goadedBy or PC.goadedBy
    -- non-empty.
    goaded :: Bool,
    -- CR 121.1, 701.17a, 701.25a: how this candidate left a library earlier
    -- this turn. LAZY for `declaredThisTurn`'s reason.
    leftLibraryThisTurn :: Set.Set LibraryDeparture.LibraryDeparture,
    -- CR 120.1 / 608.2i: the damage this candidate was DEALT earlier this turn.
    -- LAZY, like the fields above.
    --
    -- Not Object.damage: marked damage can be removed (CR 120.6, 701.69a) or
    -- never marked (CR 120.3d, 120.3e). The events themselves, so a source
    -- filter can judge each source as it dealt the damage (dealtByView).
    dealtDamageThisTurn :: [DamageEvent.DamageEvent],
    -- CR 120.1 / 608.2i: the same for every EARLIER turn, off
    -- Game.damageBeforeThisTurn, which Lookback.AsThisObject joins to
    -- `dealtDamageThisTurn`. An object's are by its id (CR 400.7); a player is
    -- the same throughout. Lazy for its reason.
    dealtDamageBeforeThisTurn :: [DamageEvent.DamageEvent],
    -- CR 119.3 / 608.2i: did this PLAYER candidate lose life earlier this turn?
    -- Filled by Parun.Engine.Count.playerView; False for every object.
    lostLifeThisTurn :: Bool,
    -- CR 700.10: was this candidate the source of an ability activated this
    -- turn? Read off TurnRegisters.activationsThisTurn, and LAZY for
    -- `declaredThisTurn`'s reason.
    activatedThisTurn :: Bool,
    -- CR 603.2 / 608.2i: what this candidate did earlier this turn, as the
    -- object it is now, read off the turn's log (Game.permanentActOf); LAZY for
    -- `declaredThisTurn`'s reason.
    actedThisTurn :: Set.Set PermanentAction.PermanentAction,
    -- CR 400.7 / 608.2i: the zone change earlier this turn that made this
    -- candidate the object it is now, if there was one (Game.arrivalThisTurn).
    -- LAZY for `declaredThisTurn`'s reason.
    arrivalThisTurn :: Maybe MovedBetween.MovedBetween,
    -- CR 400.7 / 608.2i: the same arrival over every turn since each player's
    -- own most recent turn ended, keyed by that player
    -- (Game.arrivalSinceOwnLastTurn); a player it is not within has no key.
    -- Keyed because EnteredThisTurn's SinceOwnLastTurn window turns on the
    -- perspective, which the builders that fill this field do not hold. LAZY
    -- for `arrivalThisTurn`'s reason.
    arrivalSinceOwnLastTurn :: Map.Map PlayerId.PlayerId MovedBetween.MovedBetween,
    -- CR 506.1 / 608.2i: the same arrival over the combat phase in progress
    -- alone (Game.arrivalThisCombat). LAZY for `arrivalThisTurn`'s reason.
    arrivalThisCombat :: Maybe MovedBetween.MovedBetween,
    -- CR 110.2 / 608.2i: the player this candidate entered the battlefield
    -- under, if it entered this turn (Game.enteredUnderThisTurn). LAZY for
    -- `arrivalThisTurn`'s reason.
    enteredUnderThisTurn :: Maybe PlayerId.PlayerId,
    -- CR 701.9a / 400.7k: whether a discard earlier this turn made this
    -- candidate the object it is now, or exiled the madness card whose declined
    -- trigger did (Game.discardedThisTurn). LAZY for `arrivalThisTurn`'s reason.
    discardedThisTurn :: Bool,
    -- CR 702.122c / 702.110b: which objects did this candidate crew or exploit
    -- earlier this turn? The candidate's half of the relation; the Vehicle the
    -- card means by "it" is the source on the Context. LAZY, like the fields
    -- above.
    actedOnThisTurn :: Set.Set (PairedAction.PairedAction, ObjectId.ObjectId),
    -- CR 702.51c: which spells did this candidate convoke earlier this turn,
    -- and which permanents did those spells become? The PERMANENTS are in the
    -- set beside the spells because a spell is gone by the time its own entry
    -- trigger resolves (CR 400.7d). LAZY, like the fields above.
    convokedThisTurn :: Set.Set ObjectId.ObjectId,
    -- CR 602.2b / 601.2h: which sources' activated abilities was this candidate
    -- tapped to pay for earlier this turn, each beside the keyword whose cost
    -- it paid (CR 702.171c's saddling)? LAZY, and a field of its own so a
    -- saddler never satisfies ActedOnThisTurn.
    tappedToPayThisTurn :: Set.Set (ObjectId.ObjectId, Maybe KeywordFamily.KeywordFamily),
    -- CR 122: how many counters of each kind moved on this candidate earlier
    -- this turn, each kind beside its putter (CR 122.6a) on the Right or, for a
    -- removal, its CounterChange.remover on the Left? Every
    -- GameEvent.CountersPut and GameEvent.CountersRemoved naming it, summed,
    -- LAZY for `actedOnThisTurn`'s reason; countersMoved relates the mover to
    -- the perspective, which the builders that fill this field do not hold.
    countersMovedThisTurn :: Map.Map (Either (Maybe PlayerId.PlayerId) PlayerId.PlayerId, CounterKind.CounterKind Keyword.Type.Keyword) Natural.Natural,
    -- CR 120.1 / 608.2i: whom did this candidate deal damage to earlier this
    -- turn? Every recipient of a GameEvent.DamageDealt it was the source of,
    -- each beside that event's CR 510 / 608 kind, the recipient's card types as
    -- it was dealt the damage (CR 120.3) and whether it was dealt during the
    -- combat phase in progress (CR 506.1). LAZY for `actedOnThisTurn`'s reason.
    dealtDamageTo :: Set.Set (Recipient.Recipient, DamageKind.DamageKind, Set.Set CardType.CardType, Bool),
    -- CR 120.1 / 400.7: the same answer for every EARLIER turn this candidate
    -- has been this object, off Game.damageBeforeThisTurn, which
    -- Lookback.AsThisObject joins to `dealtDamageTo`. Lazy for its reason.
    dealtDamageEarlier :: Set.Set (Recipient.Recipient, DamageKind.DamageKind, Set.Set CardType.CardType),
    -- CR 302.6: has this candidate's CONTROLLER controlled it continuously
    -- since their most recent turn began? Object.sickness compared against the
    -- PROJECTED controller, so that layer 2 moving the seat and
    -- Parun.Engine.Summoning.checkControlContinuity clearing the settle agree.
    controlledSinceTurnBegan :: Bool,
    -- CR 303.4 / 110.1 / 701.3a: the HOST this candidate is attached to, viewed
    -- as a candidate in its own right, for AttachedTo's nested Filter.
    --
    -- Nothing where the candidate is attached to nothing, to a PLAYER, or to an
    -- object no longer on the battlefield -- the stale window CR 704.5m closes
    -- on the next state-based-action pass.
    --
    -- Recursive, and LAZY for cost: only reaching INSIDE the host's view costs
    -- a projection, and Projection.viewOfCharacteristics is itself called from
    -- inside Projection.affectsGiven while a projection is being computed. A
    -- forced nest terminates even on an attachment CYCLE, because the builder's
    -- reader (`peers`) is bounded at its caller's own depth rather than
    -- re-entering `gather`, and the filter is finite.
    --
    -- View has no derived Eq, Ord or Show because of this field: a structural
    -- walk would not terminate on an attachment cycle.
    attachedToView :: Maybe View,
    -- CR 400.7 / 608.2h: the object this candidate was before the move that
    -- made it, as its last known information shows it (Count.departedAs). LAZY
    -- for `leftLibraryThisTurn`'s reason.
    beforeMoveView :: Maybe View,
    -- CR 303.4b / 301.5a: the permanents attached TO this candidate, each
    -- viewed as a candidate in its own right, for HasAttached's nested Filter.
    -- Gathered by sweeping the battlefield, since the attachment is stored on
    -- the ATTACHED permanent.
    --
    -- A list because View has no Eq or Ord (see `attachedToView`), and because
    -- its lazy SPINE keeps the battlefield sweep off a filter that never names
    -- the atom. Order carries nothing.
    --
    -- Empty for a player candidate: Parun.Engine.Count.bakePerspective answers
    -- HasAttached instead, ahead of this field being read. Only attachers on
    -- the BATTLEFIELD. A departed candidate's are instead what was attached as
    -- it left, each as it last existed (Count.lastKnownView, CR 603.10a).
    --
    -- Recursive, and therefore LAZY, for `attachedToView`'s reason and with its
    -- termination argument.
    attachedViews :: [View],
    -- CR 701.3a / 301.5a / 303.4b: WHICH object or player this candidate is
    -- attached to, for IsAttachedTo to compare against its anchor.
    --
    -- Deliberately NOT narrowed to a host on the battlefield the way
    -- `attachedToView` is; see
    -- Parun.Engine.Projection.View.viewOfCharacteristics. For an object that
    -- has left, the host it had as it left (Parun.Types.LastKnown.host).
    attachedTo :: Maybe Recipient.Recipient,
    -- CR 701.3a: could the SUBJECT of the attach now being performed legally be
    -- attached to this candidate?
    --
    -- In the per-candidate View rather than in Context because it needs the
    -- subject's enchant ability (CR 702.5a) AND the candidate's projected
    -- characteristics. Filled by Parun.Engine.Attach's hostsAmong and
    -- groupHostsFor from Attach.attachmentFor, the function that performs the
    -- move, so the offer and the move cannot disagree.
    --
    -- False outside an attach, so Parun.FilterPositionLintSpec's "no card asks
    -- CanHostSubject" rejects the atom in every position no attach frames.
    -- CR 303.4k's is not exempt: there the enchant-ability conjunct is the
    -- rule's rather than the card's (Attach.turnUpHosts).
    canHostSubject :: Bool,
    -- CR 701.3a read the other way: could THIS CANDIDATE legally be attached to
    -- the object or player the surrounding instruction fixes
    -- (Parun.Types.Search.subject)?
    --
    -- Filled by Parun.Engine.Resolve.Arms.Damage.search from
    -- Parun.Engine.Attach.attachableWithLastKnown, whose live half is the
    -- function that performs the move and whose other half is CR 608.2h's
    -- reading of a host that has left the battlefield; a player host asks
    -- Attach.entryAttachmentFor alone.
    --
    -- LAZY: filling it projects the candidate and sweeps the battlefield for
    -- the fixed host's admission.
    --
    -- False outside a search, so Parun.FilterPositionLintSpec's "no card asks
    -- CanAttachToSubject" rejects the atom in every other position.
    canAttachToSubject :: Bool,
    -- CR 608.2d: could this candidate be put onto the battlefield under some
    -- player still in the game? LAZY, for canAttachToSubject's cost reason.
    -- Parun.Engine.Resolve.Common.asEntrant alone fills it; False everywhere
    -- else, where Parun.FilterPositionLintSpec keeps a card from asking it.
    canEnterBattlefield :: Bool,
    -- CR 111.1 / 111.6: is this candidate a token rather than a card? Read from
    -- Object.source (Parun.Engine.Game.isToken), never from a projection: CR
    -- 111.3 makes a token's effect-defined characteristics equivalent to
    -- printed ones, so no characteristic distinguishes the two.
    token :: Bool,
    -- CR 108.2: is this candidate a card? Read from Object.source
    -- (Parun.Engine.Game.isCardObject) for `token`'s reason. False for a token,
    -- a copy, an ability and an emblem.
    isCard :: Bool,
    -- CR 903.3: is this candidate a card designated as a commander? Read from
    -- Parun.Engine.Commander.isCommander, never from a projection: the
    -- designation is no characteristic.
    commander :: Bool,
    -- CR 108.2: is this candidate an Un-card (Card.unCard)? Read from
    -- Object.source (Parun.Engine.Game.isUnCard) for `token`'s reason.
    unCard :: Bool,
    -- CR 103.2a: whose starting deck the candidate's card is from, off
    -- Parun.Engine.Ante.startingDeckOf. No characteristic either.
    startingDeckOf :: Maybe PlayerId.PlayerId,
    -- CR 113.3b: the facts IsActivatedAbility's criteria ask (abilityMeets) of
    -- an ACTIVATED ability on the stack, rather than CR 113.3c's triggered one.
    -- Read from Object.source (Parun.Engine.Game.activatedAbilityFacts), no
    -- characteristic (CR 109.3). Nothing for every other candidate.
    activatedAbility :: Maybe AbilityFacts.AbilityFacts,
    -- CR 602.2b: the mana in an activated ability's activation cost, its analog
    -- of a spell's mana cost, which ManaCostHasSymbol reads beside `manaCost`.
    -- Nothing wherever `activatedAbility` is, or where the cost has no mana.
    activationCost :: Maybe ManaCost.ManaCost,
    -- CR 113.1c: is this candidate an ability on the stack AT ALL, of either of
    -- CR 113.3's kinds (Parun.Engine.Game.isAbility)? No characteristic (CR
    -- 109.3).
    ability :: Bool,
    -- CR 114.5: is this candidate an emblem? Read from Object.source
    -- (Parun.Engine.Game.isEmblem).
    emblem :: Bool,
    -- CR 113.7: the view of the object this ability came from, for
    -- Filter.FromSource's nest. Filled only by
    -- Parun.Engine.Projection.View.viewOfCharacteristics, through CR 113.7a's
    -- last known information once the source has left. Nothing for every
    -- candidate that is not an ability on the stack.
    abilitySource :: Maybe View,
    -- | CR 110.5a's tap status, read straight off the object.
    tapped :: Bool,
    -- | CR 110.5's other status category, read straight off Object.facing.
    --
    -- Scoped to NO zone there: CR 708.4 has a face-down SPELL carrying the same
    -- value. Never Object.exiledFaceDown, which CR 110.5d says has no
    -- correlation to this.
    --
    -- A past cast's is answered by its event
    -- (Parun.Types.SpellWasCast.faceDown).
    faceDown :: Bool,
    -- | CR 708.12's "the characteristics of that object ignoring any continuous
    -- effects": the view of each side of the CARD REPRESENTING the candidate,
    -- built off its printed face by Parun.Engine.Projection.View.viewOfCard,
    -- for Filter.RepresentedByCard's nest.
    --
    -- CardSide.Shown is read through Parun.Engine.Game.faceUpFaceOf rather than
    -- Game.faceOf, where CR 708.2a's substitution lives.
    --
    -- CardSide.Back is absent for a card with no back face (Card.backFace).
    --
    -- CardSide.Original is a card's front face or what a token was created
    -- with, the one side a token has.
    --
    -- Empty for an object neither a card nor a token. Empty at
    -- Parun.Engine.Projection.View.viewOfCard's own site too, where the
    -- candidate IS a printed face and a nest would recur forever.
    representedCard :: Map.Map CardSide.CardSide View,
    -- | CR 406.3's "exiled face down", which has no correlation to `faceDown`
    -- (CR 110.5d).
    --
    -- No zone test needed: Object.exiledFaceDown is written only by the move
    -- into exile, and CR 400.7 mints a fresh incarnation on the way out.
    exiledFaceDown :: Bool,
    -- | CR 702.185b / 702.143c: the exile marks the candidate carries, read
    -- live off Object.warped and Object.foretold. CR 400.7's new incarnation
    -- clears the first; Parun.Engine.Cast carries the second onto the spell a
    -- foretold card is cast as.
    exileMarks :: Set.Set ExileMark.ExileMark,
    -- | CR 701.27h's "transformed permanent". Not a characteristic (CR
    -- 712.6c/e): the CURRENT face comes off the object and the battlefield off
    -- the board.
    transformed :: Bool,
    -- CR 712.1: is this candidate represented by a double-faced card or token?
    -- Read off the card behind Object.source
    -- (Parun.Engine.Game.isDoubleFacedCard), never the projection: a Clone
    -- copying a double-faced permanent is one-faced (CR 701.27d). False for a
    -- candidate with no card behind it.
    doubleFaced :: Bool,
    -- Is this candidate one permanent that several cards, or a card and a
    -- token, represent (Parun.Engine.Game.sourceIsCombined)? Off Object.source,
    -- never the projection: a copy of one is one object alone.
    combined :: Bool,
    -- The printing the candidate's own card is, off Object.source
    -- (Parun.Engine.Game.shownPrintingOf), never the projection: no
    -- characteristic (CR 109.3) and not copiable (CR 707.2). Nothing for a
    -- candidate with no card of its own, or face down.
    printing :: Maybe Printing.Printing,
    -- The artist and the expansion symbol an effect gave the candidate
    -- (Parun.Engine.Game.printedChanges), which stand in for `printing`'s own.
    printedChanges :: Map.Map PrintedQuality.PrintedQuality Text.Text,
    -- CR 111.1: the tokens the candidate's card could create
    -- (Parun.Engine.TokenMaking.cardTokens), each as the token it defines, or
    -- Nothing for a copy. Off the printed card, as `representedCard` is.
    createdTokens :: [Maybe View],
    -- What its text box bears beside rules text (CR 207.2, 207.3) where an
    -- effect moved one (CR 612.5), else Nothing, for `printing`'s own.
    textBoxPrint :: Maybe TextBoxPrint.TextBoxPrint,
    -- | CR 122.1: the counters on the candidate, counted per kind. Not a
    -- characteristic (CR 109.3).
    --
    -- SUPPLIED by the caller rather than looked up here, which lets
    -- Parun.Engine.Projection.viewWithLastKnown hand over CR 608.2h's record
    -- for an object whose id names nothing.
    --
    -- An event snapshot of a MOVE has them: CR 608.2i looks back at what the
    -- object HAD, which Parun.Engine.Count.snapshotView answers off the same CR
    -- 608.2h record. Its CARD shape is the exception and reads the object that
    -- ARRIVED, which has only the counters an ability kept on it (CR 122.2).
    counters :: Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Natural,
    -- | CR 123.1 / 123.4: what each sticker on the candidate says, in placement
    -- order. Off the object: CR 123.1 keeps stickers out of the copiable
    -- values.
    stickers :: Seq.Seq StickerContent.StickerContent,
    -- CR 701.54a-b: which player this candidate is the Ring-bearer FOR, off
    -- Object.ringBearerFor. It remembers the player because CR 701.54a ends the
    -- designation when another player gains control
    -- (Parun.Engine.Ring.endOnControlChange).
    ringBearerFor :: Maybe PlayerId.PlayerId,
    -- CR 702.95b: which creature this candidate is paired with, and under whom,
    -- off Object.paired.
    paired :: Maybe Pairing.Pairing,
    -- CR 702.55b: whether a card in exile haunts this candidate now, off
    -- Links.haunting (Game.isHaunted).
    haunted :: Bool,
    -- Which of Parun.Types.Designation's marks this candidate has, off
    -- Object.designations. A departed permanent's are CR 608.2h's record's
    -- (Count.lastKnownView).
    --
    -- What CR 701.60c hangs off `Suspected` does NOT come through here:
    -- Parun.Engine.Projection.designationGathered and
    -- Parun.Engine.CombatRestriction.inForce hold no view and read the object
    -- directly.
    designations :: Set.Set Designation.Designation,
    -- CR 701.37c: the value each of this candidate's marks was set with, off
    -- Object.designationValues.
    designationValues :: Map.Map Designation.Designation Natural.Natural,
    -- Which side of each permanent this candidate was put to, off Object.sides.
    sides :: Map.Map ObjectId.ObjectId SeatSide.SeatSide,
    -- CR 706.8a: the die results stored on this candidate for the abilities it
    -- has now (CR 607.5, Parun.Engine.Game.acquisitionOf), off
    -- Object.storedResults.
    storedResults :: Map.Map StoredResult.StoredResult Natural.Natural,
    -- The result the die this candidate IS shows, off Object.die.
    dieResult :: Maybe Natural.Natural,
    -- CR 717.2b: the level designation on this candidate, off
    -- Object.classLevel. Not a Parun.Types.Designation: CR 717.2d gives an
    -- unlevelled permanent a level, where an unset mark has no value.
    --
    -- CR 717.2d's "treated as though its level is 1" is deliberately NOT
    -- applied here: Parun.Engine.Quantity's ClassLevel arm defaults at the
    -- read.
    classLevel :: Maybe ClassLevel.ClassLevel,
    -- CR 120.3e: Object.damage, read live. LastKnown files none, and no printed
    -- card asks it of what has left.
    markedDamage :: Natural.Natural,
    -- CR 709.5c: the halves holding an unlocked designation, read live off
    -- Object.unlockedHalves. LastKnown files none, and no printed card counts a
    -- departed Room's doors.
    unlockedHalves :: Set.Set RoomHalf.RoomHalf,
    -- CR 709.5c: the halves WITHOUT that designation among the halves the
    -- object has (Game.halvesOf), on the battlefield only --
    -- Parun.Engine.Room.lockedHalves' gate.
    lockedHalves :: Set.Set RoomHalf.RoomHalf,
    -- CR 601.2b: how many times was each optional additional cost a keyword of
    -- this candidate offers declared? Read off Object.paidCosts, or off
    -- LastKnown.paidCosts for an object that has left its zone (CR 608.2h), and
    -- empty for a cast's snapshot.
    --
    -- Filled for a permanent a kicked spell became as well as for the spell CR
    -- 702.33d designates: CR 400.7d's exception to the forgetting.
    paidCosts :: Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Natural),
    -- CR 702.104b: did the opponent CR 702.104a let this candidate's controller
    -- choose have it enter with the +1/+1 counters? Off Object.tributePaid.
    tributePaid :: Bool,
    -- CR 601.2b / 400.7d: the keyword whose candidate cost this candidate was
    -- cast for, off Object.castUsing, or LastKnown.castUsing for an object that
    -- has left its zone (CR 608.2h).
    castUsing :: Maybe Keyword.Type.Keyword,
    -- CR 400.7 / 608.2h: the keyword whose ability put this candidate onto the
    -- battlefield, off Object.enteredUsing, or LastKnown.enteredUsing for an
    -- object that has left it.
    enteredUsing :: Maybe Keyword.Type.Keyword,
    -- CR 719.3c / 719.3d: is this candidate a prototyped spell, or a permanent
    -- that was one, or a copy of either? PC.prototyped off the projection,
    -- which is how a Clone of one answers (its own Object.prototyped is False),
    -- or'd with Object.prototyped, which a spell copy carries (CR 707.10) and
    -- which answers for an original whose copiable values are something else's.
    prototyped :: Bool,
    -- CR 723.3c / 723.3d: was this candidate cast as a prepare spell, or is it
    -- a copy of one? Off Object.castPrepared.
    preparedSpell :: Bool,
    -- CR 700.2 / 700.2d / 700.2e: for a modal spell, how many times its
    -- controller chose a mode for it, repeats counted, 0 when another player
    -- chose; Nothing for every other candidate.
    modesChosen :: Maybe Natural.Natural,
    -- CR 701.6a: could this spell counter a spell (Modal.countersSpell)?
    countersSpell :: Bool,
    -- CR 601.2i: for a spell, its place among every spell any player cast this
    -- turn, itself included; Nothing for an object that was never cast (CR
    -- 707.10) and for a permanent, whose id is not the spell's (CR 400.7).
    castOrdinal :: Maybe Natural.Natural,
    -- CR 716.2a / 721.2a / 723.2a: the layouts whose inset frame this candidate
    -- has, used or not (CR 716.3b). A copiable value (CR 716.2b), so a Clone of
    -- an adventurer has one (data/scenarios/mysterious-pathlighter-*):
    -- Count.insetFramesOf over the copiable values, and empty where there are
    -- none.
    insetFrames :: Set.Set Layout.Layout,
    -- CR 400.7d / CR 107.4h: the production tags of the mana that was spent to
    -- cast the spell this candidate is, or was, or to activate the CR 602.2a
    -- ability it is -- read off Object.manaSpent, or LastKnown.manaSpent for
    -- one that has left (CR 608.2h). `manaSpent` below is the same record
    -- unclassified.
    --
    -- KEYED by tag, the value being the colours (CR 106.1a) of the units that
    -- carried it, since a card conjoins the two over ONE unit -- "{S} of any of
    -- that spell's colors". A key is present for every tag spent, with an empty
    -- set where every unit was colourless (CR 106.1b), so membership is
    -- TagWasSpent's whole question.
    manaSpentTagColors :: Map.Map ProductionTag.ProductionTag (Set.Set Color.Color),
    -- | CR 601.2h: the mana spent to pay for this candidate -- the units
    -- `manaSpentTagColors` classifies, read off the same records.
    manaSpent :: Mana.Mana,
    -- | CR 107.3 / 601.2h: the mana that paid the candidate's X
    -- (Parun.Types.Object.manaSpentOnX), none where nothing recorded any.
    manaSpentOnX :: Mana.Mana,
    -- CR 602.1 / 605.1a: the kind and CR 602.1a activation cost of each
    -- activated ability the candidate has, one entry per ability (CR 113.2c's
    -- instances each counting), sorted. Not the ability list, because this
    -- module holds no board to measure an ability against.
    --
    -- Filled by the builders that hold an ability list, since classifying an
    -- ability (CR 605.1a) means importing Parun.Engine.ManaAbility.
    --
    -- LAZY, for attachedToView's cost reason: filling it re-asks CR 702.178a's
    -- grant condition, which reaches a second projection, and `affects` builds
    -- a view from inside a projection already.
    --
    -- Bounded like attachedToView: the condition is asked through the reader
    -- Parun.Engine.Projection.View.viewOfCharacteristics was handed, so a
    -- filter forcing this from inside the fold reads the board at that caller's
    -- own layer (CR 613.1).
    --
    -- WIDER than the ability list, by exactly CR 305.6's intrinsic mana
    -- ability, which no ability list holds: every builder answers it through
    -- Parun.Engine.Subtype's intrinsicMana -- intrinsicManaOf where there is a
    -- projection to read CR 613.1f's layer-6 removal off
    -- (Parun.ProjectionSpec's "a Mountain has an activated ability in every").
    activatedAbilityCosts :: [(AbilityKind.AbilityKind, Cost.Cost Keyword.Type.Keyword)],
    -- CR 113.1a / 113.3: does the candidate have any ability at all, keywords
    -- and intrinsic abilities included? The abilities it reads are the ones the
    -- object HAS, so CR 702.29b's cycling counts in a graveyard. LAZY, for
    -- activatedAbilityCosts' reason, whose disjunct it is. For Just a trait,
    -- does one of them have it (Count.characteristicsHaveAbility)?
    hasAbility :: Maybe AbilityTrait.AbilityTrait -> Bool,
    -- CR 702.184c / 702.179d: what this candidate gives its controller, read
    -- off the projection, and empty for a printed face (CR 113.6).
    controllerGrants :: Set.Set ControllerGrant.ControllerGrant,
    -- CR 613.11: how this candidate counts toward each keyword that taps it, on
    -- a permanent matching the paired filter. The projected mirror of
    -- ProjectedCharacteristics.tapCounts, empty for a printed face.
    tapCounts :: Map.Map TapKeyword.TapKeyword [(Filter.Filter Keyword.Type.Keyword, TapCount.TapCount)],
    -- CR 700.5a: how much this candidate's player abilities raise its
    -- controller's devotion (Parun.Engine.Devotion.bonusOf). Read off the
    -- COPIABLE list, which no later layer strips, so a permanent that lost its
    -- abilities still counts.
    devotionBonus :: Natural.Natural,
    -- Whether ProjectedCharacteristics.loyaltyMeasure is its toughness; False
    -- wherever no projection stands behind the view.
    loyaltyIsToughness :: Bool,
    -- CR 306.5a: a planeswalker's printed loyalty off the battlefield
    -- (`loyaltyOffBattlefield`). Nothing on the battlefield, where CR 306.5c's
    -- counters answer.
    printedLoyalty :: Maybe Integer
  }

-- `view` as if `spent` were the mana spent to pay for it, whole and none of it
-- on X (Binding.paidMana).
spending :: Mana.Mana -> View -> View
spending spent view = view {manaSpent = spent, manaSpentTagColors = spentTagColors spent, manaSpentOnX = Mana.MkMana []}

-- CR 400.7d / 107.4h: `manaSpentTagColors` of a mana-spent record. unionsWith
-- and not the Map monoid, which is left-biased: two units sharing a tag must
-- contribute BOTH their colours.
spentTagColors :: Mana.Mana -> Map.Map ProductionTag.ProductionTag (Set.Set Color.Color)
spentTagColors spent =
  Map.unionsWith
    Set.union
    (fmap (\unit -> Map.fromSet (const (foldMap Set.singleton (ManaSymbolText.colorOfManaType (ManaUnit.manaType unit)))) (ManaUnit.tags unit)) (Mana.unwrap spent))

-- The view of a PLAYER candidate, which is not an object (CR 109.1): it can
-- answer only the player's own identity. Atoms asking a player about the board,
-- a zone, the turn's log or the combat record are baked first by
-- Parun.Engine.Count.bakePerspective, or read off a field
-- Parun.Engine.Count.playerView FILLS.
playerView :: PlayerId.PlayerId -> View
playerView pid = nobodyView {playerIdentity = Just pid}

-- CR 120.1 / 608.2h: a damage event's source as it was when it dealt the
-- damage, off the event's deal-time riders. Any other characteristic reads as
-- nobodyView's empty answer; a reader asking one adds its rider.
dealtByView :: DamageEvent.DamageEvent -> View
dealtByView ev =
  nobodyView
    { identity = Just (DamageEvent.source ev),
      controller = DamageEvent.dealtByController ev,
      cardTypes = DamageEvent.dealtByCardTypes ev,
      supertypes = DamageEvent.dealtBySupertypes ev,
      colors = DamageEvent.dealtByColors ev,
      names = DamageEvent.dealtByNames ev,
      subtypes = DamageEvent.dealtByCreatureTypes ev,
      commander = DamageEvent.dealtByCommander ev,
      zone = DamageEvent.dealtFromZone ev
    }

-- CR 115.1 / 603.10: `view`, a damage event's source, aiming at what it aimed
-- at as it dealt the damage (DamageEvent.dealtByTargets), each target seen as
-- `viewOf` answers -- so TargetsOnlyOne reads a spell that has since left the
-- stack, and a target the damage killed.
withDealtTargets :: (Recipient.Recipient -> Maybe View) -> DamageEvent.DamageEvent -> View -> View
withDealtTargets viewOf ev view =
  let bySlot = DamageEvent.dealtByTargets ev
      aimed = Set.unions (Map.elems bySlot)
   in view
        { targets = aimed,
          targetViews =
            Map.fromList
              ( do
                  r <- Set.toList aimed
                  Just v <- [viewOf r]
                  pure (r, v)
              ),
          targetCount = Foldable.sum (fmap Natural.Extra.length (Map.elems bySlot))
        }

-- CR 115.1: `context` framed so IsTarget asks whether a candidate was one of a
-- damage event's deal-time targets, `bySlot` -- the source's own
-- (DamageEvent.dealtByTargets) or the cause's (DamageEvent.causeTargets). Every
-- object it aimed at, under Binding.announcedTargets.
dealtTargetsContext :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Context -> Context
dealtTargetsContext bySlot context =
  let aimed = Set.fromList (Maybe.mapMaybe Recipient.objectOf (Set.toList (Set.unions (Map.elems bySlot))))
   in context {slotObjects = Map.insert Binding.announcedTargets aimed (slotObjects context)}

-- playerView short of the player's identity: every axis empty, False or the
-- default, since a player is no object (CR 109.1). The DEFAULT notes mark what
-- a player can answer, and who does. dealtByView builds on it for a source that
-- may no longer exist.
nobodyView :: View
nobodyView =
  MkView
    { -- CR 109.1 / 109.3: only an object has a name.
      names = Set.empty,
      countsAsNamedFor = Set.empty,
      countsAsCreatures = Nothing,
      rulesText = Text.empty,
      textNames = Set.empty,
      cardTypes = Set.empty,
      supertypes = Set.empty,
      colors = Set.empty,
      damageColors = Nothing,
      subtypes = Set.empty,
      keywords = Map.empty,
      enchant = [],
      power = Nothing,
      toughness = Nothing,
      basePower = Nothing,
      baseToughness = Nothing,
      printedPower = Nothing,
      printedToughness = Nothing,
      intensity = Nothing,
      manaValue = Nothing,
      manaCost = Nothing,
      numerals = Set.empty,
      controller = Nothing,
      owner = Nothing,
      commander = False,
      unCard = False,
      startingDeckOf = Nothing,
      zone = Nothing,
      castFrom = Nothing,
      castFromPileOf = Nothing,
      castBy = Nothing,
      landPlayedBy = Nothing,
      protector = Nothing,
      exiledBy = Nothing,
      putter = Nothing,
      targets = Set.empty,
      targetViews = Map.empty,
      targetCount = 0,
      identity = Nothing,
      playerIdentity = Nothing,
      attacking = False,
      attackingAlone = Set.empty,
      attackingPlayer = Nothing,
      attackingPlaneswalker = Nothing,
      attackingBattle = Nothing,
      -- CR 508.3b: the DEFAULT and not the answer:
      -- Parun.Engine.Count.playerView overwrites it from TurnRegisters.combat.
      declaredAttackedBy = Set.empty,
      blocking = False,
      blockingAlone = False,
      blockStatus = Nothing,
      blockers = Set.empty,
      blocked = Set.empty,
      bandmates = Set.empty,
      blockedViews = [],
      -- CR 506.2: the DEFAULT and not the answer: Parun.Engine.Count.playerView
      -- overwrites it from that player's declarations.
      declaredThisTurn = Set.empty,
      blocksThisTurn = [],
      attackedInOwnLastTurns = Set.empty,
      couldAttackThisTurn = False,
      declaredAttackerThisCombat = False,
      declaredBlockerThisCombat = False,
      hadToAttackThisCombat = False,
      goaded = False,
      leftLibraryThisTurn = Set.empty,
      -- CR 120.1: the DEFAULT and not the answer, here and in the field below:
      -- Parun.Engine.Count.playerView overwrites both, and every road a player
      -- candidate travels builds the view through it
      -- (data/scenarios/damage/cr-120-1-needle-drop-can-be-aimed-at-the-damaged-player-and-not-at-the-untouched-seats.json).
      dealtDamageThisTurn = [],
      dealtDamageBeforeThisTurn = [],
      -- The DEFAULT and not the answer: Parun.Engine.Count.playerView
      -- overwrites it from Game.lifeChangedIn.
      lostLifeThisTurn = False,
      activatedThisTurn = False,
      actedThisTurn = Set.empty,
      arrivalThisTurn = Nothing,
      arrivalSinceOwnLastTurn = Map.empty,
      arrivalThisCombat = Nothing,
      enteredUnderThisTurn = Nothing,
      discardedThisTurn = False,
      actedOnThisTurn = Set.empty,
      convokedThisTurn = Set.empty,
      tappedToPayThisTurn = Set.empty,
      countersMovedThisTurn = Map.empty,
      dealtDamageTo = Set.empty,
      dealtDamageEarlier = Set.empty,
      controlledSinceTurnBegan = False,
      attachedToView = Nothing,
      beforeMoveView = Nothing,
      -- CR 303.4b: an Aura can enchant a player, so empty is the DEFAULT and
      -- not the answer: Parun.Engine.Count.bakePerspective rewrites the
      -- HasAttached atom against the board instead of filling this field.
      attachedViews = [],
      attachedTo = Nothing,
      -- CR 701.3a's question can be asked about a player (CR 702.5d), but not
      -- here: only Parun.Engine.Attach's hostsAmong and groupHostsFor fill this
      -- field, and their candidates are objects.
      canHostSubject = False,
      -- Likewise: only Parun.Engine.Resolve.Arms.Damage.search fills it, and
      -- its candidates are cards.
      canAttachToSubject = False,
      canEnterBattlefield = False,
      token = False,
      isCard = False,
      activatedAbility = Nothing,
      activationCost = Nothing,
      ability = False,
      emblem = False,
      abilitySource = Nothing,
      tapped = False,
      faceDown = False,
      representedCard = Map.empty,
      exiledFaceDown = False,
      exileMarks = Set.empty,
      transformed = False,
      doubleFaced = False,
      combined = False,
      printing = Nothing,
      createdTokens = [],
      printedChanges = Map.empty,
      textBoxPrint = Nothing,
      -- CR 122.1: a player's counters are Player.counters, read by
      -- Quantity.PlayerCounters. This field is the OBJECT half.
      counters = Map.empty,
      stickers = Seq.empty,
      ringBearerFor = Nothing,
      paired = Nothing,
      haunted = False,
      designations = Set.empty,
      designationValues = Map.empty,
      sides = Map.empty,
      storedResults = Map.empty,
      dieResult = Nothing,
      classLevel = Nothing,
      markedDamage = 0,
      unlockedHalves = Set.empty,
      lockedHalves = Set.empty,
      paidCosts = Map.empty,
      tributePaid = False,
      castUsing = Nothing,
      enteredUsing = Nothing,
      prototyped = False,
      preparedSpell = False,
      modesChosen = Nothing,
      countersSpell = False,
      castOrdinal = Nothing,
      insetFrames = Set.empty,
      manaSpentTagColors = Map.empty,
      manaSpent = Mana.MkMana [],
      manaSpentOnX = Mana.MkMana [],
      activatedAbilityCosts = [],
      hasAbility = const False,
      controllerGrants = Set.empty,
      tapCounts = Map.empty,
      devotionBonus = 0,
      loyaltyIsToughness = False,
      printedLoyalty = Nothing
    }

-- The perspective the match is relative to: who counts as "you" (CR 109.5), and
-- which object the surrounding effect comes from. Both are Nothing when no
-- player and no source frame the match (an off-battlefield search).
--
-- An atom reading a field left empty matches nothing, unless the field's note
-- says otherwise.
data Context = MkContext
  { -- | CR 808.1: which team each player is on, so that the relation atoms can
    -- take CR 102.3's teammates out of a candidate's opponents
    -- (Parun.Engine.Game.teams). Teams.none is CR 102.4's game that is not
    -- played between teams, which is what a match with no board behind it gets.
    teams :: Teams.Teams,
    perspective :: Maybe PlayerId.PlayerId,
    -- | CR 901.12c: the perspective's "you" reads as its team, for an ability
    -- of a planar card in a Two-Headed Giant game (Plane.readsYouAsTeam). Off,
    -- "you" is the perspective alone.
    youIsTeam :: Bool,
    source :: Maybe ObjectId.ObjectId,
    -- CR 202.3 / 208.1: the SOURCE's measures, for the Measures atom's OfSource
    -- operand; a measure the source lacks has no key, but a missing power or
    -- toughness is CR 107.2's 0 (CR 208.3). Filled, with the source fields
    -- below that say so, by Parun.Engine.Projection.withCharacteristicsOf
    -- through last known information (CR 608.2b, 608.2h), and in CR 509.1b's
    -- pairwise restrictions by the creature being compared
    -- (Projection.pairwiseContext).
    --
    -- LAZY, and load-bearingly so: filling it costs a projection of the source.
    --
    -- Empty in contextFor and inside the CR 613 layer fold, whose contexts
    -- (Parun.Engine.SourceContext) cannot project their own source, but for the
    -- measures, counters and names Parun.Engine.Projection.affectedContext
    -- fills there and the measures and names modificationContext does; the
    -- operand then matches nothing, and Parun.FilterPositionLintSpec keeps a
    -- card out of those positions.
    sourceMeasures :: Map.Map Measure.Measure Integer,
    -- CR 105.2: the SOURCE's colours, for Shares Color Source. Filled with
    -- sourceMeasures. A SET rather than a Maybe: empty is the right answer both
    -- where it is unfilled and for a colourless source.
    sourceColors :: Set.Set Color.Color,
    -- | CR 601.2h / 602.2b / 106.1a: the colours of the mana spent to cast or
    -- activate the resolving spell or ability, for Shares Color SpentMana.
    -- Filled by Parun.Engine.Resolve.Slots.effectContext; empty where unfilled,
    -- and for colourless mana (CR 106.1b).
    spentColors :: Set.Set Color.Color,
    -- | CR 702.158e: the SOURCE's sector designations, for Shares Sector
    -- Source. Filled with sourceMeasures; empty where unfilled and for a source
    -- in no sector alike.
    sourceSectors :: Set.Set Designation.Designation,
    -- The SOURCE's watermarks, for Shares Watermark Source. Filled with
    -- sourceMeasures, and by Parun.Engine.Mana.admitsUnder off the MANA UNIT
    -- (Parun.Types.ManaUnit.sourceWatermarks) for sourceChosenSubtype's reason.
    sourceWatermarks :: Set.Set Text.Text,
    -- CR 201.1 / 709.4a: the NAMES of the SOURCE, for Shares Name Source.
    -- Filled with sourceMeasures, and inside the layer fold by
    -- Parun.Engine.Projection's modificationContext and affectedContext; a SET
    -- for sourceColors' reason (CR 708.2a's nameless object).
    sourceNames :: Set.Set CardName.CardName,
    -- CR 205.3m: the SOURCE's creature types, for Shares CreatureType Source.
    -- Filled with sourceMeasures; a SET for sourceColors' reason.
    sourceCreatureTypes :: Set.Set Subtype.Subtype,
    -- CR 508.1b: the player or planeswalker the SOURCE is attacking, for Shares
    -- Attacked Source. Filled with sourceMeasures.
    sourceAttacked :: Set.Set AttackTarget.AttackTarget,
    -- CR 120.1: View.dealtDamageTo's answer for the SOURCE, for DealtDamageTo's
    -- Source dealer. Filled with sourceMeasures, and lazy for its reason.
    sourceDealtDamage :: Set.Set (Recipient.Recipient, DamageKind.DamageKind, Set.Set CardType.CardType, Bool),
    -- CR 120.1 / 400.7: View.dealtDamageEarlier's answer for the source. Filled
    -- with sourceMeasures.
    sourceDealtDamageEarlier :: Set.Set (Recipient.Recipient, DamageKind.DamageKind, Set.Set CardType.CardType),
    -- CR 702.122c / 702.110b: View.actedOnThisTurn's answer for the SOURCE, for
    -- ActedOnThisTurn's Source actor. Filled with sourceMeasures, and lazy for
    -- its reason.
    sourceActedOn :: Set.Set (PairedAction.PairedAction, ObjectId.ObjectId),
    -- CR 400.7: the object the SOURCE was before the move this turn that made
    -- it (Count.departedAs), for BecameSource. Filled with sourceMeasures, and
    -- lazy for its reason.
    sourceBefore :: Maybe ObjectId.ObjectId,
    -- CR 509.1g: the attackers the SOURCE is blocking (View.blocked), for
    -- IsBlockPartnerOf Source Attacker. Through last known information once it
    -- has left (CR 608.2b, 608.2h), when CR 506.4 has pruned it from
    -- Combat.blockers. Filled with sourceMeasures, and lazy for its reason.
    sourceBlocked :: Set.Set ObjectId.ObjectId,
    -- CR 702.22c: the SOURCE's bandmates (View.bandmates), for
    -- BandmateOfSource; through last known information once it has left (CR
    -- 608.2h). Filled with sourceMeasures, and lazy for its reason.
    sourceBandmates :: Set.Set ObjectId.ObjectId,
    -- CR 122.1: the SOURCE's counters, for the OfSourceCounters operand. Filled
    -- with sourceMeasures, and lazy for its reason; Nothing where unfilled, so
    -- the operand then matches nothing rather than reading 0.
    sourceCounters :: Maybe (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Natural),
    -- CR 202.3, the computed half: the number the TARGET SLOT being matched
    -- names as its bound (Parun.Types.TargetSlot's `amount`), already
    -- evaluated, for the Measures atom's EnclosingAmount operand.
    --
    -- Filled only where a card states such an amount and `const Nothing`
    -- elsewhere, where Parun.FilterPositionLintSpec's "no card compares against
    -- an enclosing amount" keeps a card out.
    --
    -- Read for the CANDIDATE'S CONTROLLER (CR 109.4), which a target slot's
    -- amount names as PlayerRef.Candidate, per candidate at CR 601.2c and CR
    -- 608.2b alike.
    --
    -- LAZY, and load-bearingly so: filling it costs a whole Quantity
    -- evaluation.
    slotAmount :: Maybe PlayerId.PlayerId -> Maybe Integer,
    -- CR 601.2b: the slot NAMES a computed bound and the announcement that
    -- fixes it has not been made yet, so `slotAmount` is Nothing for a reason
    -- that is not "no bound was stated". The atoms that read it do not narrow
    -- then: CR 700.2a's mode is refused only for what the announcement cannot
    -- change (Parun.Engine.Target.fillableModesGiven).
    --
    -- False in contextFor, and at CR 601.2c and CR 608.2b, where the
    -- announcement holds the number and a bound that still cannot be read is
    -- vacuously False. Parun.Engine.Target.slotContext is the ONE site that can
    -- set it True.
    boundUnannounced :: Bool,
    -- CR 601.2b: this match runs ahead of the announcement of X, and nothing
    -- bound holds it yet, so an AmountInSlot operand reading X narrows nothing
    -- (relatesTo). False in contextFor; set only by
    -- Parun.Engine.Target.slotContext, beside boundUnannounced.
    xUnannounced :: Bool,
    -- CR 508.5: the DEFENDING PLAYER for the source, for ControlledByRole
    -- Defending. One player for an attacking source; for a source with no
    -- attack to resolve it, CR 802.2a's every defending player the controller
    -- could choose.
    --
    -- LAZY, and load-bearingly so: filling it costs a control-grant walk.
    defendingPlayers :: [PlayerId.PlayerId],
    -- CR 102.1 / 805.4a: the ACTIVE PLAYERS -- one, or every member of the
    -- active team under shared team turns -- for ControlledByRole Active.
    -- Filled by contextIn (Turn.activePlayers).
    activePlayers :: [PlayerId.PlayerId],
    -- CR 726.3 / 727.3: the player who has a designation, for ControlledByRole
    -- Holding. Filled by contextIn (Turn.holderOf).
    designee :: SoleDesignation.SoleDesignation -> Maybe PlayerId.PlayerId,
    -- CR 800.5 / 103.1: the players still in the game in seating order, each
    -- seated to the left of the one before and the first to the left of the
    -- last, for ControllerRelation.Neighbor. Filled by contextIn, uncut by
    -- range: the filter's reader cuts the object matched, which an out-of-range
    -- neighbor controls in range only as a battle a player in range protects
    -- (CR 801.2d).
    seated :: [PlayerId.PlayerId],
    -- The player the surrounding effect is CURRENTLY BEING APPLIED TO, for
    -- HeldByRecipient. Supplied by whichever caller asks once per player.
    --
    -- NOT `perspective` re-pointed: CR 109.5's "you" is the resolving spell's
    -- controller for the whole quantity, so a card reading both "they control"
    -- and "you control" needs the two to disagree.
    recipient :: Maybe PlayerId.PlayerId,
    -- CR 601.2d / 608.2d: what each divided slot's division gave the recipient
    -- the surrounding effect is CURRENTLY BEING APPLIED TO, for Quantity.Share.
    -- Filled by Parun.Engine.Resolve.Arms.Damage's DealDamage and
    -- PreventNextDamage arms, once per recipient; empty everywhere else, where
    -- Share answers Nothing.
    shares :: Map.Map SlotName.SlotName Natural.Natural,
    -- The objects the surrounding announcement's or resolution's slots name,
    -- which an evaluator cannot derive.
    --
    -- A SET per slot, because a slot may name several objects (CR 601.2c,
    -- 115.10a). The readers that can take no more than one ask through
    -- `soleInSlot`. An EMPTY set never appears -- a slot naming nothing is an
    -- absent key -- so `Map.member` and "names something" are the same
    -- question.
    --
    -- Parun.Engine.Binding.objectsBySlot decides what each slot names, and
    -- Parun.Engine.Projection.framedBySlots fills this field with every field
    -- derived from it.
    --
    -- contextFor leaves it empty, so every atom that reads it is vacuously
    -- False or Nothing: a caller inside a resolution must pass the resolution's
    -- own context instead. Parun.Engine.Event.Outside.eligible leaves it empty
    -- too (CR 400.11c; Parun.OutsideTheGameSpec), and
    -- Parun.FilterPositionLintSpec's CR 400.11c lint keeps a card out of that
    -- position.
    slotObjects :: Map.Map SlotName.SlotName (Set.Set ObjectId.ObjectId),
    -- CR 115.1 / 707.10e: whether the spell or ability a slot holds could have
    -- this object as its every target, for CouldBeTargetedBy. Filled at CR
    -- 603.4's two checks and in a resolution's effectContext
    -- (Parun.Engine.Resolve.Slots.framedByRetargets); `const (const False)`
    -- elsewhere, where Parun.FilterPositionLintSpec's CR 603.4 lint keeps a
    -- card out. LAZY for slotAmount's reason.
    slotCouldTarget :: SlotName.SlotName -> Recipient.Recipient -> Bool,
    -- CR 106.7: the types of mana an object could produce, for
    -- CouldProduceTypeOf, which runs each ability on the board
    -- (Parun.Engine.Production.couldProduce). Supplied by a target slot's
    -- context, a resolution's effectContext and a spell's reduction of its own
    -- cost; `const Set.empty` elsewhere, where Parun.FilterPositionLintSpec's
    -- "no card asks CouldProduceTypeOf" keeps a card out.
    couldProduce :: ObjectId.ObjectId -> Set.Set ManaType.ManaType,
    -- CR 702.122d / 702.196b / 101.2: per keyword cost part, the objects an
    -- effect in force says can't pay it, for CantPayKeywordCost. Filled by
    -- Parun.Engine.Cost.criterionAmongGiven alone. LAZY VALUES, and
    -- load-bearingly so: filling one walks the battlefield. EMPTY elsewhere, so
    -- `Not (CantPayKeywordCost _)` admits every candidate.
    cantPayKeywordCost :: Map.Map KeywordCostPart.KeywordCostPart (Set.Set ObjectId.ObjectId),
    -- CR 201.1 / 709.4a: the NAMES of the objects the slots hold, for Shares
    -- Name Bound. Filled by Parun.Engine.Projection.framedBySlots for a target
    -- slot's Filter and every one of a resolution's positions, where a name an
    -- Effect.ChooseCardName bound joins them (CR 201.4).
    --
    -- LAZY, and load-bearingly so: filling it costs one projection per bound
    -- object.
    --
    -- Empty in contextFor, so the atom is vacuously False in a position
    -- framedBySlots does not frame -- the ATOM's choice:
    -- ControllerRelatesToBound chooses True. Parun.FilterPositionLintSpec's
    -- CR 709.4a lint keeps a card out of those positions.
    slotNames :: Map.Map SlotName.SlotName (Set.Set CardName.CardName),
    -- CR 702.47a / 608.2h: the names of the cards spliced onto the spells the
    -- slots hold, for Shares Name at Anchor.Spliced, read as the spell last
    -- existed on the stack, since CR 702.47e strips the splice once it leaves.
    -- Otherwise as `slotNames`, and under the same lint.
    slotSplicedNames :: Map.Map SlotName.SlotName (Set.Set CardName.CardName),
    -- CR 110.2: the CONTROLLERS of the objects the slots hold, for
    -- ControllerRelatesToBound. Filled and lazy as `slotNames`, through CR
    -- 608.2h's last-known reader. A PLAYER a slot holds is here as themselves.
    --
    -- Parun.FilterPositionLintSpec's CR 110.2 lint keeps a card out of the
    -- positions this is empty in, where the atom is a silent True.
    --
    -- ABSENT and EMPTY differ: a missing key is a slot nothing has named yet --
    -- CR 601.2c's offer, made before either target is chosen -- and an empty
    -- set is a bound object with no controller (CR 108.4). The atom widens on
    -- the first and refuses on the second.
    slotControllers :: Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId),
    -- CR 110.2 with CR 303.4b: the controllers of the permanents the objects
    -- the slots hold are ATTACHED TO, for ControllerRelatesToBound under
    -- Hop.Host.
    --
    -- Lazy, filled by Parun.Engine.Projection.framedBySlots, and empty
    -- elsewhere, where the atom is a silent False;
    -- Parun.FilterPositionLintSpec's "no card asks a hopped
    -- ControllerRelatesToBound" keeps a card out of those positions.
    --
    -- Read LIVE rather than through CR 608.2h's last-known reader: the host is
    -- a question about the board as the ability resolves. CR 608.2b has already
    -- dropped a target Aura that left.
    slotHostControllers :: Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId),
    -- CR 205.2a with CR 303.4b: the CARD TYPES of the permanent the SUBJECT of
    -- the attach now being performed is attached to, for
    -- HostOfSubjectHasCardType. The same for every candidate, so here rather
    -- than beside View's `canHostSubject`; Parun.Engine.Attach.hostsAmong fills
    -- it into the Context it took from its caller.
    --
    -- Empty everywhere else, where the atom is a silent False, and
    -- Parun.FilterPositionLintSpec's CR 205.2a lint keeps a card out of those
    -- positions. Empty is also an honest answer inside an attach, for a subject
    -- attached to nothing or to a player (CR 303.4b).
    --
    -- Read through the PROJECTION (CR 613), not the printed face.
    subjectHostCardTypes :: Set.Set CardType.CardType,
    -- CR 205.3m: the CREATURE TYPES of the objects the slots hold, for Shares
    -- CreatureType Bound. Filled by Parun.Engine.Projection.framedBySlots;
    -- empty elsewhere, where the atom widens, and
    -- Parun.FilterPositionLintSpec's CR 205.3m lint keeps a card out of those
    -- positions. Each member's types under its controller (CR 110.2), Nothing
    -- for one with none, so a narrowed Bound reads one player's members and a
    -- plain one the union.
    slotCreatureTypes :: Map.Map SlotName.SlotName (Map.Map (Maybe PlayerId.PlayerId) (Set.Set Subtype.Subtype)),
    -- CR 205.2a: the CARD TYPES of the objects the slots hold, for Shares
    -- CardType Bound. Filled, widening and fenced as `slotCreatureTypes`.
    slotCardTypes :: Map.Map SlotName.SlotName (Set.Set CardType.CardType),
    -- CR 105.2: the COLOURS of the objects the slots hold, for Shares Color
    -- Bound. Filled, widening and fenced as `slotCreatureTypes`. A resolution's
    -- slot holding mana answers with the mana's colours
    -- (Parun.Engine.Resolve.Slots.framedByMana).
    slotColors :: Map.Map SlotName.SlotName (Set.Set Color.Color),
    -- CR 608.2c: the MEASURES of the object a resolution's slot holds, for the
    -- Measures atom's OfBound operand. Filled, lazy and last-known (CR 608.2h)
    -- as `slotCreatureTypes`; empty elsewhere, where the atom is vacuously
    -- False, and Parun.FilterPositionLintSpec's CR 208.1 lint keeps a card out
    -- of those positions.
    --
    -- ONE number per slot and measure: a slot naming several objects has no key
    -- at all.
    slotMeasures :: Map.Map (SlotName.SlotName, Measure.Measure) Integer,
    -- CR 601.2c / 603.2: the PLAYERS the slots name -- `slotObjects`' player
    -- half (Parun.Engine.Binding.playersBySlot), filled beside it by
    -- Parun.Engine.Projection.framedBySlots.
    --
    -- A replacement's CONDITION reads the players Parun.Types.ActiveReplacement
    -- captured beside its objects. Its PATTERN names a slot's player through
    -- ControllerRelation.InSlot instead, baked as the row is installed.
    --
    -- Parun.Engine.Count.playersFor reads it too: it is handed CR 113.7's
    -- SOURCE, but an ability's targets and its trigger's bindings are stamped
    -- on the ABILITY object on the stack, so a read off the source's bindings
    -- answers nothing for every ability.
    --
    -- ABSENT and EMPTY differ, as in slotControllers: a missing key is a
    -- position that bound no such slot, where playersFor falls back to the
    -- source's own bindings, and an empty set is a slot bound to no player,
    -- which it declines.
    slotPlayers :: Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId),
    -- CR 120.1: each object a slot binds, beside View.dealtDamageTo's and
    -- View.dealtDamageEarlier's answers for it, for DealtDamageTo's InSlot
    -- dealer. Filled by Parun.Engine.Projection.framedBySlots by id, so a
    -- departed target still answers (CR 400.7), with a key for every slot it
    -- names, so one naming no object refuses; lazy for sourceDealtDamage's
    -- reason.
    slotDealtDamage :: Map.Map SlotName.SlotName [(ObjectId.ObjectId, Set.Set (Recipient.Recipient, DamageKind.DamageKind, Set.Set CardType.CardType, Bool), Set.Set (Recipient.Recipient, DamageKind.DamageKind, Set.Set CardType.CardType))],
    -- CR 601.2b / 603.2: the NUMBERS the surrounding announcement's bindings
    -- hold, keyed by slot -- "that much" as the trigger's own event stamped it
    -- (Parun.Engine.Binding.eventAmount), the X a caster just named
    -- (Parun.Engine.Binding.variableX), and the amount an effect of the
    -- resolution itself stamped on a slot
    -- (Parun.Engine.Resolve.Common.bindAmountSlot).
    --
    -- Parun.Engine.Quantity's InSlot arm has no other way to reach an
    -- announcement not yet stamped on an object: CR 603.3d chooses a trigger's
    -- targets before the ability object carries any binding, and CR 601.2c a
    -- spell's before Cast.castProposed stamps the X onto it. Likewise CR
    -- 107.3m's announced X, which Parun.Engine.Condition.interveningAmounts and
    -- Parun.Engine.Projection.printedRowLives read off the entering PERMANENT,
    -- since CR 400.7 left it with no bindings to stamp it on.
    --
    -- Empty in contextFor, so a bound evaluated outside a target slot and
    -- outside a resolution reads no announcement; what that ANSWERS is
    -- Parun.Engine.Quantity's InSlot arm's call.
    boundAmounts :: Map.Map SlotName.SlotName Integer,
    -- | CR 123.6e's "that sticker": the sticker an earlier instruction bound at
    -- each slot.
    slotStickers :: Map.Map SlotName.SlotName StickerRef.StickerRef,
    -- | CR 701.38a: the player-vote tallies an earlier instruction bound at
    -- each slot, for Parun.Engine.Quantity's VotesReceived.
    slotVotes :: Map.Map SlotName.SlotName (Map.Map PlayerId.PlayerId Natural.Natural),
    -- CR 303.4b's "enchanted": WHICH object the SOURCE is attached to, for
    -- IsHostOfSource. Filled by Parun.Engine.SourceContext with every other
    -- source-derived field: live off the board, or for a source that has left,
    -- the host it had as it left (CR 608.2h, Game.hostWithLastKnown).
    --
    -- Nothing in contextFor, where the atom answers False;
    -- Parun.FilterPositionLintSpec's "no card asks IsHostOfSource" keeps a card
    -- out of those positions.
    sourceAttachedTo :: Maybe ObjectId.ObjectId,
    -- CR 108.3 / 303.4b / 508.5 / 607.2d / 607.2f: the players the SOURCE
    -- names, for IsAttackingPlayer's, HeldBy's and IsPlayer's NamedBySource.
    -- Filled by Parun.Engine.SourceContext through its
    -- sourcePlayersWithLastKnown. Empty in contextFor, where the atom answers
    -- False; Parun.FilterPositionLintSpec's CR 303.4b lint keeps a card out of
    -- those positions.
    sourcePlayers :: Map.Map SourcePlayer.SourcePlayer (Set.Set PlayerId.PlayerId),
    -- The object the surrounding Quantity is evaluated against, which
    -- IsAttachedTo Evaluated compares a candidate's host with and IsEvaluated
    -- the candidate itself. Filled by Parun.Engine.Quantity's Count and
    -- DamageDealtThisTurn arms, and with the damage's source (CR 120.1) by
    -- Parun.Engine.Replacement.matchesDamageRecipient; Nothing everywhere else,
    -- where the atoms answer False. Parun.FilterPositionLintSpec's CR 613.4c
    -- lint keeps a card to the filled positions and the grant
    -- Parun.Engine.Projection bakes first.
    evaluated :: Maybe ObjectId.ObjectId,
    -- That object's view, for Shares at Evaluated. `evaluated`'s filler,
    -- position and lint; the view the Count arm was handed, so the CR 613
    -- projection's and not the printed characteristics. Nothing where unfilled,
    -- and the atom then answers False.
    evaluatedView :: Maybe View,
    -- CR 903.3e: the creature types of the perspective player's commanders, at
    -- their current characteristics in any zone, for Shares CreatureType
    -- YourCommander. Filled by Parun.Engine.Projection.framedByCommanders,
    -- which a spend trigger's match calls
    -- (Parun.Engine.ManaRider.spentOnMatches); empty everywhere else, so the
    -- atom answers False, and Parun.FilterPositionLintSpec keeps a card to that
    -- position.
    commanderCreatureTypes :: Set.Set Subtype.Subtype,
    -- The objects linked to the SOURCE each way, as those objects, for
    -- LinkedToSource; EnteredWith's are its reading abilities' alone (CR 400.7,
    -- 607.5). Filled from GameState.links by Parun.Engine.SourceContext. LAZY:
    -- filling it scans the relation.
    sourceLinked :: SourceLink.SourceLink -> Set.Set ObjectId.ObjectId,
    -- CR 607.1 / 607.5: which way an effect of the SOURCE's reading abilities
    -- moved counters on each object, as that object, for CounterLinkedToSource.
    -- sourceLinked's twin, filled from Links.counteredWith. LAZY.
    sourceCountered :: Map.Map ObjectId.ObjectId (Set.Set (CounterLinked.CounterLinked Keyword.Type.Keyword)),
    -- CR 108.3: the OWNER of the SOURCE, for Shares Owner Source (CR 702.140a).
    -- Off Object.owner rather than off `perspective`: CR 109.5's "you" is the
    -- CONTROLLER. Filled by Parun.Engine.SourceContext; the atom is MINTED by
    -- the rule (Parun.Engine.Keyword.mutateTarget), and
    -- Parun.FilterPositionLintSpec's CR 702.140a lint keeps card data from
    -- writing it.
    --
    -- Nothing in contextFor and for a source the state no longer holds, and the
    -- atom answers False on that Nothing.
    sourceOwner :: Maybe PlayerId.PlayerId,
    -- CR 201.4: the names the SOURCE has chosen, keyed by the player who chose
    -- each, for HasChosenName. Filled by Parun.Engine.SourceContext.
    --
    -- The SOURCE's; a name bound at a slot instead (ChooseCardName.bound) is in
    -- slotNames. Both a resolution's choice (CR 608.2d) and an as-enters one
    -- (CR 614.1c) land in Parun.Types.ObjectChoices.names.
    --
    -- Read LIVE rather than captured when the resolution began: CR 608.2c lets
    -- a later clause see the name an earlier one chose.
    --
    -- Empty in contextFor, where the atom is vacuously False.
    -- Parun.FilterPositionLintSpec's CR 201.4 lint keeps a card out; it is an
    -- ALLOWLIST, narrower than where this field is filled.
    sourceChosenNames :: Map.Map PlayerId.PlayerId (Set.Set CardName.CardName),
    -- CR 123.6: what the stickers on the permanent whose PROTECTION ability
    -- wrote the filter say, for NameStartsLikeCarrierSticker. Filled by the
    -- four positions CR 702.16 reads a quality in (CR 702.16b-f).
    --
    -- The CARRIER's and not `source`'s: CR 702.16b's quality is matched AGAINST
    -- the aiming object, so Parun.Engine.Target puts that object in `source`
    -- and the protected candidate here.
    --
    -- Read LIVE off the board: CR 609.7b rechecks a prevention shield's source
    -- half at the event.
    --
    -- Empty elsewhere, where the atom is vacuously False, and
    -- Parun.FilterPositionLintSpec's CR 123.6 lint keeps a card out of those
    -- positions.
    carrierStickers :: Seq.Seq StickerContent.StickerContent,
    -- CR 702.16b / CR 702.16k: the controller of the spell or ability being
    -- AIMED, which CR 702.16k's targeting clause names beside the source
    -- object's. Filled only by Parun.Engine.Target.targetable, for a permanent
    -- and (through Parun.Engine.PlayerEffect.protectedFromGiven) a player
    -- alike.
    --
    -- Nothing in the other positions CR 702.16 reads a quality in, whose
    -- clauses name objects the player controls, so the atom's arm reads the
    -- matched OBJECT instead.
    --
    -- NESTED: the outer Maybe says whether an aiming spell or ability frames
    -- the match, and the inner is CR 109.5's "you" for it, which the caller may
    -- not know (see Parun.Engine.Target's `perspective`). An unknown "you"
    -- names nobody and adds nothing to the source's two halves.
    --
    -- Not derivable from the aiming object's own view: CR 113.8 with CR 109.5
    -- fix an activated ability's controller as the player who activated it, so
    -- a source stolen in response keeps its activator here (the
    -- cast-prohibition scenario "an opponent's ability still can't target the
    -- protected player once she steals its source in response").
    aimingController :: Maybe (Maybe PlayerId.PlayerId),
    -- CR 105.2: the colours the SOURCE chose as it entered (CR 614.1c), for
    -- HasChosenColor and Quantity.ChosenColorsItIs. Filled by
    -- Parun.Engine.SourceContext (CR 607.2d). CR 106.6's mana restriction reads
    -- it off the MANA UNIT instead (Parun.Engine.Mana.admitsUnder), for
    -- sourceChosenSubtype's reason. A granted bare protection quality never
    -- reaches it: Parun.Engine.Keyword.withChoices bakes the choice out, a
    -- static grant's as it applies and a resolution's as it is stored.
    --
    -- ObjectChoices.colors is per-incarnation (CR 707.6 does not copy it).
    --
    -- Empty in contextFor, where the atom is vacuously False, and
    -- Parun.FilterPositionLintSpec's CR 607.2d lint keeps a card out of those
    -- positions.
    sourceChosenColors :: Set.Set Color.Color,
    -- CR 905.2b: what is on a player's list of notes, for Noted, which asks the
    -- perspective player's. Filled by contextIn.
    notesOn :: PlayerId.PlayerId -> NoteList.NoteList -> Seq.Seq DraftNote.DraftNote,
    -- CR 607.2n: Links.exiledBeforeGame, for IsExiledWithSource's
    -- WithCardsNamed pile. Filled by contextIn.
    exiledBeforeGame :: Map.Map ObjectId.ObjectId CardName.CardName,
    -- CR 109.5: each player (GameState.players), for the Measures atom's Yours
    -- operand, which asks the perspective player's counters or life total.
    -- Filled by contextIn; empty in contextFor, where the operand reads
    -- nothing.
    playerRecords :: Map.Map PlayerId.PlayerId Player.Player,
    -- CR 110.2: does this player match HeldByMatching's nested player Filter,
    -- in the given Context? Parun.Engine.Count.playerMatches, so the nest's
    -- board atoms (Controls) are baked for that player. Filled by
    -- Parun.Engine.SourceContext.framedWith; admits no one in contextFor and
    -- contextIn.
    holderMatches :: Context -> PlayerId.PlayerId -> Filter.Filter Keyword.Type.Keyword -> Bool,
    -- CR 205.3: the subtypes the SOURCE chose as it entered (CR 614.1c), for
    -- HasChosenSubtype. Filled and fenced as sourceChosenColors.
    --
    -- Parun.Engine.Mana.admitsUnder overrides it from the MANA UNIT
    -- (Parun.Types.ManaUnit.sourceChoices), because a CR 106.6 restriction is
    -- asked when the source may be gone (CR 106.6a).
    sourceChosenSubtype :: Maybe (NonEmpty.NonEmpty ChosenSubtype.ChosenSubtype),
    -- CR 205.2a: the card type the SOURCE chose as it entered (CR 614.1c), for
    -- HasChosenCardType. Filled where sourceChosenColors is.
    sourceChosenCardType :: Maybe (NonEmpty.NonEmpty CardType.CardType),
    -- CR 607.2d: the printed qualities the SOURCE chose, for
    -- HasChosenPrinted. Filled where sourceChosenColors is.
    sourceChosenPrinted :: Map.Map PrintedQuality.PrintedQuality Text.Text,
    -- CR 607.2d: the numbers the SOURCE chose, in order, for Quantity.ChosenNumber
    -- and NameStickerTest.BeginningWithChosenLetter. Filled where
    -- sourceChosenColors is.
    sourceChosenNumbers :: Maybe (NonEmpty.NonEmpty Natural.Natural),
    -- | The year chosen for the SOURCE's card as its deck's commander
    -- (Commander.chosenYearOf), for Operand.ChosenYear. Filled by
    -- Parun.Engine.SourceContext.framedWith.
    sourceChosenYear :: Maybe Natural.Natural,
    -- CR 607.2d: the objects the SOURCE last chose (ObjectChoices.objects), for
    -- IsChosenObject. Filled where sourceExiled is.
    sourceChosenObjects :: Set.Set ObjectId.ObjectId,
    -- CR 607.2a: the last card exiled with the source, for
    -- IsLastExiledWithSource. Filled by one caller only,
    -- Parun.Engine.Mana.admitsUnder, off the MANA UNIT
    -- (Parun.Types.ManaUnit.sourceLastExiled) for sourceChosenSubtype's reason.
    -- Nothing everywhere else, so the atom is vacuously False there, and
    -- Parun.FilterPositionLintSpec keeps a card to a mana restriction.
    sourceLastExiled :: Maybe ObjectId.ObjectId,
    -- CR 607.2a: every card in exile linked to the source, with its link, for
    -- IsExiledWithSource. Filled for every source by
    -- Parun.Engine.SourceContext.framedWith, and keyed by the object, so the
    -- link outlives the permanent becoming a copy that keeps the referring
    -- ability (CR 607.1a).
    sourceExiled :: Map.Map ObjectId.ObjectId ExileLink.ExileLink,
    -- CR 607.5: the acquisition of the source's abilities the reading ability
    -- came with, under which it reads sourceExiled and Quantity's exiled piles
    -- (Binding.isLinkedExile). Set by Parun.Engine.SourceContext.withChoices;
    -- Nothing in contextFor, where a reader falls back to the source's
    -- acquisition now (Parun.Engine.Game.acquisitionOf).
    sourceAcquisition :: Maybe Acquisition.Acquisition,
    -- | CR 607.5: the name of the ability doing the reading, for what it means
    -- by "exiled with" its source (Binding.isLinkedExile). Nothing for a reader
    -- the source has as its own, which is every static ability, and in
    -- contextFor.
    reader :: Maybe AbilityName.AbilityName,
    -- | CR 801.11: the player whose range of influence bounds what the ability
    -- sees, where that is not `perspective` (Parun.Engine.Count.reachOf): a
    -- player-effect row's controller, whose filter may read the affected player
    -- as "you" (Parun.Engine.PlayerEffect.contextFor).
    ranger :: Maybe PlayerId.PlayerId,
    -- CR 608.2d: every candidate the enclosing position offers, by its view,
    -- for the Measures atom's OfEachOtherCandidate operand. Filled by
    -- amongCandidates and by Parun.Engine.Projection.affectsFramed, for a
    -- static ability's Matching set; Nothing everywhere else, so the operand is
    -- vacuously False there, and Parun.FilterPositionLintSpec keeps a card to
    -- those positions. `Just Map.empty` is the pool-gathering read: with no
    -- other candidate to compare against, every comparison holds.
    candidateMeasures :: Maybe (Map.Map ObjectId.ObjectId View),
    -- CR 109.2 / 801.11: the projected view of every permanent the reader sees
    -- (Parun.Engine.SourceContext.seenPermanents), for Shares at
    -- Anchor.AnyObject's Permanents. Filled lazily by
    -- Parun.Engine.Projection.framedBySlots and
    -- Parun.Engine.SourceContext.framedWith; empty in contextFor, so the atom
    -- is vacuously False there, and Parun.FilterPositionLintSpec keeps a card
    -- to the positions it is filled in.
    battlefieldViews :: Seq.Seq View,
    -- CR 404.1: the projected view of every card in every graveyard, for Shares
    -- at Anchor.AnyObject's GraveyardCards; filled and left empty exactly as
    -- battlefieldViews is.
    graveyardViews :: Seq.Seq View,
    -- CR 406.1: the view of every card in exile, for Shares at
    -- Anchor.AnyObject's ExiledCards. Filled lazily where sourceExiled is, so a
    -- nested IsExiledWithSource reads the source's pile.
    exiledViews :: Seq.Seq View,
    -- CR 401.2: the view of the top card of every library, for Shares at
    -- Anchor.AnyObject's LibraryTops; filled and left empty exactly as
    -- exiledViews is.
    libraryTopViews :: Seq.Seq View,
    -- CR 401.1: the view of every card in every library, for Shares at
    -- Anchor.AnyObject's LibraryCards; filled and left empty exactly as
    -- exiledViews is.
    libraryViews :: Seq.Seq View,
    -- CR 601.2i / 801.11: the view of every spell cast this turn within the
    -- reader's range, as it became cast, for Shares at Anchor.AnyObject's
    -- SpellsCastThisTurn; filled and left empty exactly as battlefieldViews is.
    castViews :: Seq.Seq View,
    -- CR 608.2c: the views of the objects each slot holds, for Shares at
    -- Anchor.AnyObject's BoundAt. Filled lazily by
    -- Parun.Engine.Projection.framedBySlots through CR 608.2h's last-known
    -- reader; empty in contextFor, so the atom is vacuously False there, and
    -- Parun.FilterPositionLintSpec keeps a card to the positions it is filled
    -- in.
    slotViews :: Map.Map SlotName.SlotName (Seq.Seq View),
    -- | CR 107.2 / 208.3: an object's missing power or toughness reads 0 in
    -- Parun.Engine.Quantity's Measure arm rather than Nothing. Set by
    -- Parun.Engine.Condition.holds and
    -- Parun.Engine.Resolve.Slots.effectContext, and cleared for an AtMost
    -- limit, which skips a number its object lacks.
    zeroMissingPowerToughness :: Bool,
    -- | CR 800.4i: a count over what one specific player who has left the game
    -- controls or holds reads what they had just before leaving
    -- (Parun.Engine.Count.departedHoldings). Set where a one-shot effect or CR
    -- 603.4's "if" reads; unset, a continuous effect's or a state trigger's
    -- context, which reads the board as it is
    -- (docs/decisions/what-a-count-reads-of-a-player-who-has-left-the-game.md).
    recallsDeparted :: Bool,
    -- | CR 601.2i: what a quantity read on the board the source spell became
    -- cast on, for Parun.Engine.Quantity's AsCast arm. Filled lazily by
    -- Parun.Engine.Projection.framedWith; 0 in contextFor, which frames no
    -- spell's casting.
    asCast :: Quantity.Quantity -> Maybe Integer,
    -- | CR 701.8a: views of the permanents the stack object this id names would
    -- destroy if it resolved now, for the WouldDestroy atom. Filled lazily by
    -- Parun.Engine.Resolve.gateHolds, a clause's if.
    wouldDestroy :: ObjectId.ObjectId -> [View],
    -- | CR 405.1: the view of every object on the stack, for the TargetedBy
    -- atom, and of each a slot names that has left it, as it last existed (CR
    -- 608.2h). Filled lazily by Parun.Engine.SourceContext.framedWith, the
    -- departed by Parun.Engine.Projection.framedBySlots; empty in contextFor,
    -- so the atom is vacuously False there, and Parun.FilterPositionLintSpec
    -- keeps a card to the positions it is filled in.
    stackViews :: Seq.Seq View
  }

-- A Context for every match whose Filter cannot name a context-relative atom.
-- An atom reading a field left empty here matches nothing, and
-- Parun.FilterPositionLintSpec's lints keep a card to the positions that fill
-- it. `activePlayers` and `designee` have no lint: contextIn fills them for
-- every Context built over a game.
--
-- The exceptions ADMIT candidates when their slot has no key, so only their
-- lints guard them: ControllerRelatesToBound under Hop.Itself, Shares
-- CreatureType, CardType and Color at Anchor.Bound, IsAttachedTo at
-- Anchor.Bound, and DealtDamageTo by an InSlot dealer.
--
-- An atom added here owes both halves: which way its unfilled read answers, and
-- what holds a card to the positions that fill it.
contextFor :: Teams.Teams -> Maybe PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> Context
contextFor t p s = MkContext {teams = t, perspective = p, youIsTeam = False, source = s, sourceMeasures = Map.empty, sourceCounters = Nothing, sourceColors = Set.empty, spentColors = Set.empty, sourceSectors = Set.empty, sourceWatermarks = Set.empty, sourceNames = Set.empty, sourceCreatureTypes = Set.empty, sourceAttacked = Set.empty, sourceDealtDamage = Set.empty, sourceDealtDamageEarlier = Set.empty, sourceActedOn = Set.empty, sourceBefore = Nothing, sourceBlocked = Set.empty, sourceBandmates = Set.empty, slotAmount = const Nothing, defendingPlayers = [], activePlayers = [], designee = const Nothing, seated = [], recipient = Nothing, shares = Map.empty, slotObjects = Map.empty, slotCouldTarget = const (const False), couldProduce = const Set.empty, cantPayKeywordCost = Map.empty, slotNames = Map.empty, slotSplicedNames = Map.empty, slotControllers = Map.empty, slotHostControllers = Map.empty, subjectHostCardTypes = Set.empty, slotCreatureTypes = Map.empty, slotCardTypes = Map.empty, slotColors = Map.empty, slotMeasures = Map.empty, slotPlayers = Map.empty, slotDealtDamage = Map.empty, boundAmounts = Map.empty, slotStickers = Map.empty, slotVotes = Map.empty, boundUnannounced = False, xUnannounced = False, sourceAttachedTo = Nothing, sourcePlayers = Map.empty, evaluated = Nothing, evaluatedView = Nothing, commanderCreatureTypes = Set.empty, sourceLinked = const Set.empty, sourceCountered = Map.empty, sourceOwner = Nothing, sourceChosenNames = Map.empty, carrierStickers = Seq.empty, aimingController = Nothing, sourceChosenColors = Set.empty, notesOn = \_ _ -> Seq.empty, exiledBeforeGame = Map.empty, playerRecords = Map.empty, holderMatches = \_ _ _ -> False, sourceChosenSubtype = Nothing, sourceChosenCardType = Nothing, sourceChosenPrinted = Map.empty, sourceChosenNumbers = Nothing, sourceChosenYear = Nothing, sourceChosenObjects = Set.empty, sourceLastExiled = Nothing, sourceExiled = Map.empty, sourceAcquisition = Nothing, reader = Nothing, ranger = Nothing, candidateMeasures = Nothing, battlefieldViews = Seq.empty, graveyardViews = Seq.empty, exiledViews = Seq.empty, libraryTopViews = Seq.empty, libraryViews = Seq.empty, castViews = Seq.empty, slotViews = Map.empty, zeroMissingPowerToughness = False, recallsDeparted = False, asCast = const (Just 0), wouldDestroy = const [], stackViews = Seq.empty}

-- contextFor over a game, filled from the state: its teams (CR 102.4), active
-- players (CR 102.1, 805.4a), designations (CR 726.3, 727.3), notes (CR
-- 905.2b), what was exiled before it (CR 607.2n), players (CR 109.5) and who is
-- still seated (CR 800.5).
contextIn :: GameState.GameState -> Maybe PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> Context
contextIn gs p s = (contextFor (GameSettings.teams (MatchScope.settings (GameState.match gs))) p s) {activePlayers = Turn.activePlayers gs, designee = \designation -> Turn.holderOf designation gs, seated = filter (\pid -> maybe False ((== Status.Playing) . Player.status) (Map.lookup pid (GameState.players gs))) (GameState.seating gs), notesOn = NoteList.Engine.notesOn (GameState.players gs), exiledBeforeGame = Links.exiledBeforeGame (GameState.links gs), playerRecords = GameState.players gs}

-- CR 122.6 / 122.6a: how many counters of this kind, or of any kind for
-- Nothing, moved this way on the candidate this turn, the mover judged against
-- the perspective. The field holds the candidate's own id's moves, so CR
-- 400.7's new object starts with none. A motion naming a player is 0 with no
-- perspective.
countersMoved :: Context -> CounterMotion.CounterMotion -> Maybe (CounterKind.CounterKind Keyword.Type.Keyword) -> View -> Natural.Natural
countersMoved context motion kind view =
  let moved admits = Foldable.sum (Map.filterWithKey (\(mover, placed) _ -> Foldable.all (== placed) kind && admits mover) (countersMovedThisTurn view))
      related relation mover = maybe False (\you -> relationHolds context relation you mover) (perspective context)
   in case motion of
        CounterMotion.Put relation -> moved (either (const False) (related relation))
        CounterMotion.Removed Nothing -> moved Either.isLeft
        CounterMotion.Removed (Just relation) -> moved (either (maybe False (related relation)) (const False))
        -- Unprinted: counting what a player's damage took off, which the field
        -- doesn't hold. Parun.Codec.Filter.countersMovedThisTurn refuses it.
        CounterMotion.TakenOff _ -> 0

-- | PlayerRelation.holds over the context's teams, the relation as
-- 'readRelation' reads it.
relationHolds :: Context -> PlayerRelation.PlayerRelation -> PlayerId.PlayerId -> PlayerId.PlayerId -> Bool
relationHolds context relation = PlayerRelation.holds (teams context) (readRelation context relation)

-- | A relation as this context reads it: its "you" the team where CR 901.12c
-- says so (youIsTeam).
readRelation :: Context -> PlayerRelation.PlayerRelation -> PlayerRelation.PlayerRelation
readRelation context relation = if youIsTeam context then PlayerRelation.asPlanarTeam relation else relation

-- | CR 800.5 / 103.1: the player ControllerRelation.Neighbor names, off the
-- perspective or the one player the slot names. Nothing where the anchor is
-- unreadable.
--
-- Unprinted: a neighbor in turn order here, which would need the context to know
-- a reversal (Turn.orderReversed). Parun.Codec.Neighbor.sided refuses it.
neighborOfAnchor :: Context -> Neighbor.Neighbor -> Maybe SlotName.SlotName -> Maybe PlayerId.PlayerId
neighborOfAnchor context neighbor anchor =
  let named = case anchor of
        Nothing -> perspective context
        Just slot -> soleInSlot slotPlayers slot context
   in named >>= neighborOf (teams context) False (seated context) neighbor

-- | CR 800.5 / 103.1: the nearest player to one side of @from@, or next in turn
-- order where no side is named (CR 101.4), standing in the neighbor's relation
-- to them, over the players still in the game in seating order. A departed seat
-- is passed over
-- (docs/decisions/whether-the-player-to-your-left-closes-up-over-a-seat-that-emptied.md),
-- and so is one outside the relation
-- (docs/decisions/whether-the-opponent-to-your-left-passes-over-a-teammate.md).
-- One out of range is not, and the caller drops it
-- (docs/decisions/whether-a-neighbor-out-of-range-is-passed-over.md). Nothing
-- where @from@ is not seated, or nobody else stands in the relation.
neighborOf :: Teams.Teams -> Bool -> [PlayerId.PlayerId] -> Neighbor.Neighbor -> PlayerId.PlayerId -> Maybe PlayerId.PlayerId
neighborOf roster turnsRightward seats neighbor from = case break (== from) seats of
  (before, _ : after) ->
    let leftward = after <> before
        walked = case Neighbor.side neighbor of
          Just SeatSide.Leftward -> leftward
          Just SeatSide.Rightward -> reverse leftward
          Nothing -> if turnsRightward then reverse leftward else leftward
     in Foldable.find (PlayerRelation.holds roster (Neighbor.relation neighbor) from) walked
  _ -> Nothing

-- The ONE object or player a slot names, `side` picking slotObjects or
-- slotPlayers. Nothing where it names several: a reader that cannot take a
-- group must not silently take one of its members.
--
-- Over the WHOLE slot's objects, where Binding.oneBySlot reads its targets
-- alone. No card reaches the difference: Binding.oneBySlot's note names the two
-- lints.
soleInSlot :: (Context -> Map.Map SlotName.SlotName (Set.Set a)) -> SlotName.SlotName -> Context -> Maybe a
soleInSlot side slot context = case Set.toList (Map.findWithDefault Set.empty slot (side context)) of
  [x] -> Just x
  _ -> Nothing

-- CR 107.2: a view whose missing power or toughness reads 0.
withMissingPowerToughness :: View -> View
withMissingPowerToughness view = view {power = Just (Maybe.fromMaybe 0 (power view)), toughness = Just (Maybe.fromMaybe 0 (toughness view))}

-- What Context.sourceMeasures and slotMeasures hold of one object.
measuresOf :: View -> Map.Map Measure.Measure Integer
measuresOf view =
  Map.fromList
    ( do
        measure <- Measure.every
        Just n <- [measureOf measure view]
        pure (measure, n)
    )

-- CR 608.2d: the candidates a choice or a trigger offers for a Filter that may
-- compare each against every other one (Operand.OfEachOtherCandidate). The pool
-- is what would be offered were the comparison absent, gathered with every such
-- comparison holding (`Just Map.empty`), then narrowed by them. A Filter
-- without the operand is matched once, lazily. In the order given; a candidate
-- whose view has no identity (a player) is never in the pool.
amongCandidates :: Context -> (a -> View) -> Filter.Filter Keyword.Type.Keyword -> [a] -> [a]
amongCandidates context viewOf filter_ candidates
  | comparesCandidates filter_ =
      let against pool candidate = matches context {candidateMeasures = Just pool} (viewOf candidate) filter_
          pooled = filter (against Map.empty) candidates
       in filter
            ( against
                ( Map.fromList
                    ( do
                        candidate <- pooled
                        let view = viewOf candidate
                        Just oid <- [identity view]
                        pure (oid, view)
                    )
                )
            )
            pooled
  | otherwise = filter (\candidate -> matches context (viewOf candidate) filter_) candidates

-- Does the Filter carry an Operand.OfEachOtherCandidate anywhere?
comparesCandidates :: Filter.Filter keyword -> Bool
comparesCandidates predicate = case predicate of
  Filter.Measures (Measures.MkMeasures _ _ (Operand.OfEachOtherCandidate _)) -> True
  Filter.HasCounters _ (Operand.OfEachOtherCandidate _) _ -> True
  _ -> Monoid.getAny (Const.getConst (Children.filterChildren (Children.descending (Const.Const . Monoid.Any . comparesCandidates)) predicate))

-- Does the Filter ask anywhere whether its candidate is tapped (CR 110.5) or
-- what counters it has (CR 122.1), either of which a mana ability can change?
readsStatus :: Filter.Filter keyword -> Bool
readsStatus predicate = case predicate of
  Filter.IsTapped -> True
  Filter.HasCountersOfAnyKind -> True
  Filter.HasCounters {} -> True
  _ -> Monoid.getAny (Const.getConst (Children.filterChildren (Children.descending (Const.Const . Monoid.Any . readsStatus)) predicate))

-- Does the Filter carry `atom` anywhere?
carries :: (Eq keyword) => Filter.Filter keyword -> Filter.Filter keyword -> Bool
carries atom predicate =
  predicate == atom || Monoid.getAny (Const.getConst (Children.filterChildren (Children.descending (Const.Const . Monoid.Any . carries atom)) predicate))

-- CR 607.2d: does the Filter carry an atom reading a choice of its source? In a
-- context whose source chose nothing, every such atom is undefined.
readsChoice :: Filter.Filter keyword -> Bool
readsChoice = readsUndefinedChoice (contextFor Teams.none Nothing Nothing)

-- CR 607.5a: does the Filter carry an atom reading a choice the context's
-- source never made ("undefined")? Each such atom is False in `matches`, so a
-- filter negating it or a count comparing it with zero would hold, which is
-- what a caller asks this to refuse.
--
-- Unprinted: a filter that also admits what no choice decides (an Or), or one
-- for whose source colorless was chosen (CR 105.2c), which the context does not
-- record, would need a finer answer.
readsUndefinedChoice :: Context -> Filter.Filter keyword -> Bool
readsUndefinedChoice context predicate = case predicate of
  Filter.HasChosenName _ -> Map.null (sourceChosenNames context)
  Filter.HasChosenColor _ | Set.null (sourceChosenColors context) -> True
  Filter.HasChosenSubtype reading -> Foldable.null (foldMap (ChoiceOrdinal.chosenBy reading (const True)) (sourceChosenSubtype context))
  Filter.HasChosenCardType ordinal -> Maybe.isNothing (ChoiceOrdinal.chosenAt ordinal =<< sourceChosenCardType context)
  Filter.HasChosenPrinted quality -> Map.notMember quality (sourceChosenPrinted context)
  Filter.MeasureParity _ ParityOperand.ChosenParity -> Maybe.isNothing (sourceChosenNumber context)
  Filter.NameHasChosenLetter _ -> Maybe.isNothing (sourceChosenNumbers context)
  Filter.Measures (Measures.MkMeasures _ _ Operand.ChosenNumber) -> Maybe.isNothing (sourceChosenNumber context)
  Filter.Measures (Measures.MkMeasures _ _ Operand.ChosenYear) -> Maybe.isNothing (sourceChosenYear context)
  Filter.HeldBy _ (ControllerRelation.NamedBySource SourcePlayer.Chosen) -> Map.notMember SourcePlayer.Chosen (sourcePlayers context)
  _ -> Monoid.getAny (Const.getConst (Children.filterChildren (Children.descending (Const.Const . Monoid.Any . readsUndefinedChoice context)) predicate))

-- | Whether a printed face's name, types, subtypes and colours decide the
-- filter, so a card read that far (Parun.Codec.Card.decodeCharacteristics)
-- answers it as the whole card does (CR 612.7). Any other atom answers False,
-- which reads the whole card.
readsCharacteristicsOnly :: Filter.Filter keyword -> Bool
readsCharacteristicsOnly predicate = case predicate of
  Filter.And fs -> Foldable.all readsCharacteristicsOnly fs
  Filter.Or fs -> Foldable.all readsCharacteristicsOnly fs
  Filter.Not f -> readsCharacteristicsOnly f
  Filter.HasCardType _ -> True
  Filter.HasSupertype _ -> True
  Filter.HasSubtype _ -> True
  Filter.HasColor _ -> True
  Filter.HasName _ -> True
  _ -> False

-- CR 208.1 / 202.3: the number a Measure names on a view, Nothing where the
-- object has none (CR 208.3's noncreature, a player).
measureOf :: Measure.Measure -> View -> Maybe Integer
measureOf measure = case measure of
  Measure.Power -> power
  Measure.Toughness -> toughness
  Measure.TotalPowerAndToughness -> \view -> (+) <$> power view <*> toughness view
  Measure.TotalToughnessAndManaValue -> \view -> (+) <$> toughness view <*> manaValue view
  Measure.BasePower -> basePower
  Measure.BaseToughness -> baseToughness
  Measure.PrintedPower -> printedPower
  Measure.PrintedToughness -> printedToughness
  Measure.ManaValue -> manaValue
  Measure.ColorCount -> Just . toInteger . Set.size . colors
  Measure.NameCount -> Just . toInteger . Set.size . names
  Measure.CreatureTypeCount -> Just . toInteger . Set.size . Set.filter Subtype.Engine.isCreatureType . subtypes
  Measure.CardTypeCount -> Just . toInteger . Set.size . cardTypes
  -- CR 306.5: only a planeswalker has loyalty. Off the battlefield it is the
  -- printed number (CR 306.5a); on it, its counters (CR 306.5c), or its
  -- toughness under Modification.LoyaltyIs, as Projection.loyaltyOf
  -- answers.
  Measure.Loyalty -> \view ->
    if Set.member CardType.Planeswalker (cardTypes view)
      then Just $ case printedLoyalty view of
        Just n -> n
        Nothing
          | loyaltyIsToughness view -> maybe 0 (max 0) (toughness view)
          | otherwise -> toInteger (Map.findWithDefault 0 CounterKind.Loyalty (counters view))
      else Nothing
  Measure.MarkedDamage -> Just . toInteger . markedDamage
  Measure.UnlockedDoors -> Just . toInteger . Set.size . unlockedHalves
  Measure.LockedDoors -> Just . toInteger . Set.size . lockedHalves
  Measure.AlphabeticalPlace -> Set.lookupMin . Set.map NameWords.alphabeticalPlace . names
  Measure.ModesChosen -> fmap toInteger . modesChosen
  -- Counted per instance of the word "target", not per recipient: a spell aimed
  -- at one creature through two of them has two targets, which Deflection's
  -- ruling refuses ("targets the same player or object multiple times") and
  -- Filter.TargetsOnlyOne admits (Parun.TargetSpec's Deflection group).
  Measure.TargetCount -> Just . toInteger . targetCount
  Measure.ActivatedAbilityCount -> Just . toInteger . Foldable.length . activatedAbilityCosts
  -- CR 702.164b: 0 for an object with no ability of the family.
  Measure.TotalKeywordValue f -> Just . toInteger . Keyword.totalValue f . keywords
  Measure.CastOrdinal -> fmap toInteger . castOrdinal
  Measure.CollectorNumber -> \view -> fmap toInteger (identityOf view >>= PrintingIdentity.numeral)
  Measure.ReleaseYear -> fmap toInteger . releaseYear
  Measure.CapitalLetterCount -> Just . toInteger . RulesText.capitalLetters . rulesText
  Measure.NamedAbilityCount -> Just . toInteger . Set.size . namedAbilities
  Measure.NameWords -> Just . toInteger . Foldable.sum . fmap NameWords.wordCount . Set.toList . names
  -- None for a card of no known printing.
  Measure.ReleaseCount -> fmap (toInteger . PrintingFacts.releases) . (Printing.facts Monad.<=< printing)

-- CR 306.5a: the printed loyalty of an object in zone `at`, Nothing on the
-- battlefield (CR 306.5c). A printed X is 0 (CR 107.2) unless the stack
-- object's projection settled it (Projection.View.withAnnouncedX, CR 107.3i).
loyaltyOffBattlefield :: Maybe Zone.Zone -> Maybe Loyalty.Loyalty -> Maybe Integer
loyaltyOffBattlefield at printed
  | at == Just Zone.Battlefield = Nothing
  | otherwise =
      flip fmap printed $ \loyalty -> case loyalty of
        Loyalty.Literal n -> toInteger n
        Loyalty.Variable -> 0
        Loyalty.Star -> 0

-- CR 608.2h: the number an operand reads off this resolution's slots, a bound
-- object's measure or a slot's amount, for bakeBound to fix before the slot
-- dies. Nothing for every other operand, which the match reads itself.
boundOperand :: Context -> Operand.Operand -> Maybe Integer
boundOperand context operand = case operand of
  Operand.OfBound bound -> Map.lookup (BoundMeasure.slot bound, BoundMeasure.measure bound) (slotMeasures context)
  Operand.AmountInSlot slot -> Map.lookup slot (boundAmounts context)
  _ -> Nothing

-- What a Measures atom's operand reads, Nothing where the Context carries no
-- number for it.
operandValue :: Context -> View -> Operand.Operand -> Maybe Integer
operandValue context view operand = case operand of
  Operand.Literal n -> Just n
  Operand.Own measure -> measureOf measure view
  Operand.OfSource measure -> Map.lookup measure (sourceMeasures context)
  Operand.OfSourceCounters name -> toInteger . Map.findWithDefault 0 (CounterKind.Named name) <$> sourceCounters context
  Operand.OfBound _ -> boundOperand context operand
  Operand.AmountInSlot _ -> boundOperand context operand
  Operand.EnclosingAmount -> slotAmount context (controller view)
  -- Not one number but one per other candidate, which the Measures arm of
  -- `matches` reads itself.
  Operand.OfEachOtherCandidate _ -> Nothing
  -- A perspective player absent from the map is an unfilled Context, not 0.
  Operand.Yours measure -> do
    you <- perspective context >>= (\x -> Map.lookup x (playerRecords context))
    case measure of
      PlayerMeasure.CountersOf kind -> Just (toInteger (Map.findWithDefault 0 kind (Player.counters you)))
      PlayerMeasure.LifeTotal -> Just (Player.life you)
      -- Unprinted: a comparison against the permanents you control would need
      -- each permanent's projected controller, which no Context carries;
      -- Parun.FilterPositionLintSpec's "CR 109.5 no card compares against a
      -- player's number outside a contextIn position" keeps it out of card data.
      PlayerMeasure.PermanentsControlled -> Nothing
      -- The cards in your hand reach a filter as a Quantity
      -- (Operand.EnclosingAmount); the same lint keeps this spelling out of
      -- card data.
      PlayerMeasure.CardsInHand -> Nothing
      -- Unprinted: a comparison against the number you chose for the source,
      -- which no Context carries; the same lint keeps it out of card data.
      PlayerMeasure.ChosenNumber -> Nothing
      -- Unprinted: a comparison against the top card of your library, which
      -- no Context carries; the same lint keeps it out of card data.
      PlayerMeasure.TopCardOfLibrary _ -> Nothing
  Operand.ChosenNumber -> toInteger <$> sourceChosenNumber context
  Operand.ChosenYear -> toInteger <$> sourceChosenYear context

-- CR 208.1 / 202.3 / 122.1: the Measures and HasCounters atoms' one comparison
-- (see the Measures arm of `matches`). OfEachOtherCandidate compares against
-- every other candidate's measure in scope; an unannounced EnclosingAmount
-- (boundUnannounced) or X (xUnannounced) narrows nothing; otherwise False
-- unless both numbers are readable.
relatesTo :: Context -> View -> Comparison.Comparison -> Operand.Operand -> Maybe Integer -> Bool
relatesTo context view comparison operand measured = case (operand, measured) of
  (Operand.OfEachOtherCandidate (OtherCandidates.MkOtherCandidates other scope), Just n) -> case candidateMeasures context of
    Just pool ->
      let inScope peer = case scope of
            CandidateScope.EveryCandidate -> True
            CandidateScope.SameController -> Maybe.isJust (controller view) && controller peer == controller view
       in Foldable.all
            (compares comparison n)
            ( do
                (oid, peer) <- Map.toList pool
                Monad.guard (Just oid /= identity view)
                Monad.guard (inScope peer)
                Just t <- [measureOf other peer]
                pure t
            )
    Nothing -> False
  (_, Just n) -> case operandValue context view operand of
    Just t -> compares comparison n t
    Nothing -> case operand of
      Operand.EnclosingAmount -> boundUnannounced context
      Operand.AmountInSlot slot -> slot == Binding.variableX && xUnannounced context
      _ -> False
  (_, Nothing) -> False

-- CR 122.1: zero, never Nothing, where the view has none of the kind.
countersOf :: CounterKind.CounterKind Keyword.Type.Keyword -> View -> Maybe Integer
countersOf kind = Just . toInteger . Map.findWithDefault 0 kind . counters

-- Does the measured number relate thus to the threshold?
compares :: Comparison.Comparison -> Integer -> Integer -> Bool
compares comparison n t = case comparison of
  Comparison.Exactly -> n == t
  Comparison.AtLeast -> n >= t
  Comparison.AtMost -> n <= t
  Comparison.LessThan -> n < t
  Comparison.GreaterThan -> n > t

-- CR 118.3 for a cost exiling objects by their total: does some subset of at
-- least `fewest` of these shares total a number comparing thus to `t`? A share
-- never lowers a total (CR 202.3, 205.2a), so every one together answers an
-- upward comparison, and a bounded one is a search over the totals reachable
-- without passing `t`.
someSubsetMeets :: Comparison.Comparison -> Integer -> Natural.Natural -> [TallyShare.TallyShare] -> Bool
someSubsetMeets comparison t fewest brought =
  let step seen share =
        Set.union
          seen
          ( Set.fromList
              (filter (\(gathered, _) -> gatheredTotal gathered <= t) (fmap (\(gathered, count) -> (gather gathered share, min fewest (count + 1))) (Set.toList seen)))
          )
   in if Foldable.elem comparison [Comparison.AtLeast, Comparison.GreaterThan]
        then compares comparison (shareTotal brought) t && List.genericLength brought >= fewest
        else Foldable.any (\(gathered, count) -> count >= fewest && compares comparison (gatheredTotal gathered) t) (Set.toList (Foldable.foldl' step (Set.singleton (nothingGathered, 0)) brought))

-- What a group's shares come to together: the amounts added up, and the card
-- types held, each once (CR 205.2a).
shareTotal :: [TallyShare.TallyShare] -> Integer
shareTotal = gatheredTotal . Foldable.foldl' gather nothingGathered

-- `shareTotal`'s running state: the sum and the card types so far.
nothingGathered :: (Integer, Set.Set CardType.CardType)
nothingGathered = (0, Set.empty)

gather :: (Integer, Set.Set CardType.CardType) -> TallyShare.TallyShare -> (Integer, Set.Set CardType.CardType)
gather (amount, types) share = case share of
  TallyShare.Amount n -> (amount + n, types)
  TallyShare.Holds held -> (amount, Set.union types held)

gatheredTotal :: (Integer, Set.Set CardType.CardType) -> Integer
gatheredTotal (amount, types) = amount + toInteger (Set.size types)

-- The subsets `someSubsetMeets` asks after, each in the items' order, one
-- taking an item listed before one leaving it.
meetingSubsets :: Comparison.Comparison -> Integer -> Natural.Natural -> [(a, TallyShare.TallyShare)] -> [[a]]
meetingSubsets comparison t fewest =
  let bounded = Foldable.notElem comparison [Comparison.AtLeast, Comparison.GreaterThan]
      go gathered count items = case items of
        [] -> Monad.guard ((count >= fewest) && compares comparison (gatheredTotal gathered) t) *> [[]]
        (item, share) : later ->
          let grown = gather gathered share
              taken = if bounded && gatheredTotal grown > t then [] else fmap (item :) (go grown (count + 1 :: Natural.Natural) later)
           in taken <> go gathered count later
   in go nothingGathered 0

-- A whole number's parity, zero being even (Void Winnower's reminder text).
parityOf :: Integer -> Parity.Parity
parityOf n = if even n then Parity.Even else Parity.Odd

-- The player a holder atom reads off the candidate. Its controller (CR 110.2)
-- is Nothing for a player view and for a card in a hidden zone (CR 108.4), its
-- owner (CR 108.3) Nothing off an object, its protector (CR 310.9e) Nothing off
-- anything that entered as no battle.
heldBy :: Holder.Holder -> View -> Maybe PlayerId.PlayerId
heldBy holder view = case holder of
  Holder.Controller -> controller view
  Holder.Owner -> owner view
  Holder.Caster -> castBy view
  Holder.CastFromPile -> castFromPileOf view
  -- CR 305.1 / 601.2a: a permanent is played one way or the other, never both.
  Holder.PlayedBy -> Foldable.asum [landPlayedBy view, castBy view]
  Holder.Protector -> protector view
  Holder.Exiler -> exiledBy view
  Holder.StartingDeck -> startingDeckOf view
  Holder.Putter -> putter view

-- CR 105.2 / 202.3 / 205.3i / 205.3m / 709.4a: Filter.Shares' test of a
-- candidate against the anchored object's values, or against each member's of a
-- group anchor: a non-empty INTERSECTION. A side with no value (a colourless
-- object, a nameless one (CR 708.2a), a player but for the name a target slot
-- gives them, or an anchor the context did
-- not fill) leaves its set empty and answers False, but for an unbound slot at
-- Bound, Name aside.
--
-- Unprinted: a pair the Context carries no anchored values for, answered
-- Nothing. Parun.FilterPositionLintSpec's "no card writes a Shares, ... anchor
-- the filter context carries no values for" keeps it out of card data.
sharesAnchored :: Trait.Trait -> Anchor.Anchor (Filter.Filter Keyword.Type.Keyword) -> Maybe (Context -> View -> Bool)
sharesAnchored trait anchor =
  let meets a b = not (Set.disjoint a b)
      held = foldMap Set.singleton . controller
      landTypes = Set.filter Subtype.Engine.isLandType . subtypes
      creatureTypes = Set.filter Subtype.Engine.isCreatureType . subtypes
   in case anchor of
        Anchor.Source -> case trait of
          Trait.Color -> Just (\context view -> meets (colors view) (sourceColors context))
          Trait.Name -> Just (\context view -> meets (names view) (sourceNames context))
          Trait.Owner -> Just (\context view -> meets (foldMap Set.singleton (owner view)) (foldMap Set.singleton (sourceOwner context)))
          Trait.Controller -> Nothing
          Trait.Sector -> Just (\context view -> meets (Sector.sectorsIn (designations view)) (sourceSectors context))
          Trait.CreatureType -> Just (\context view -> meets (creatureTypes view) (sourceCreatureTypes context))
          Trait.CardType _ -> Nothing
          Trait.CardTypeSet -> Nothing
          Trait.LandType -> Nothing
          Trait.NameWord -> Nothing
          Trait.NameInitial -> Nothing
          Trait.ManaValue -> Nothing
          -- CR 508.1b (the Kitesail Skirmisher scenarios).
          Trait.Attacked -> Just (\context view -> meets (attackTargets view) (sourceAttacked context))
          Trait.Artist -> Nothing
          Trait.Illustration -> Nothing
          Trait.Watermark -> Just (\context view -> meets (watermarks view) (sourceWatermarks context))
          Trait.NamedAbility -> Nothing
        -- The slot narrowed to the members the candidate's controller controls,
        -- so a group's other members lend the candidate nothing (the Winnowing
        -- scenarios). Bound's posture below for an unbound slot; a candidate
        -- with no controller shares with no member.
        Anchor.Bound (Just Holder.Controller) slot -> case trait of
          Trait.CreatureType -> Just (\context view -> maybe True (\members -> meets (subtypes view) (foldMap (\player -> Map.findWithDefault Set.empty (Just player) members) (controller view))) (Map.lookup slot (slotCreatureTypes context)))
          Trait.Name -> Nothing
          Trait.Color -> Nothing
          Trait.Owner -> Nothing
          Trait.Controller -> Nothing
          Trait.Sector -> Nothing
          Trait.CardType _ -> Nothing
          Trait.CardTypeSet -> Nothing
          Trait.LandType -> Nothing
          Trait.NameWord -> Nothing
          Trait.NameInitial -> Nothing
          Trait.ManaValue -> Nothing
          Trait.Attacked -> Nothing
          Trait.Artist -> Nothing
          Trait.Illustration -> Nothing
          Trait.Watermark -> Nothing
          Trait.NamedAbility -> Nothing
        Anchor.Bound (Just Holder.Owner) _ -> Nothing
        Anchor.Bound (Just Holder.Caster) _ -> Nothing
        Anchor.Bound (Just Holder.CastFromPile) _ -> Nothing
        Anchor.Bound (Just Holder.PlayedBy) _ -> Nothing
        Anchor.Bound (Just Holder.Protector) _ -> Nothing
        Anchor.Bound (Just Holder.Exiler) _ -> Nothing
        Anchor.Bound (Just Holder.StartingDeck) _ -> Nothing
        Anchor.Bound (Just Holder.Putter) _ -> Nothing
        Anchor.Bound Nothing slot -> case trait of
          -- A slot naming nothing leaves the bound side empty.
          Trait.Name -> Just (\context view -> meets (names view) (Map.findWithDefault Set.empty slot (slotNames context)))
          Trait.NameWord -> Just (\context view -> meets (foldMap NameWords.completeWords (names view)) (foldMap NameWords.completeWords (Map.findWithDefault Set.empty slot (slotNames context))))
          -- The context holds only the bound objects' creature types, so a
          -- shared land type (Dryad Arbor's Forest) is not a match. VACUOUSLY
          -- TRUE where the slot is unbound: CR 601.2c's offer is made before
          -- the sibling target is chosen, and
          -- Parun.Engine.Target.selectionLegal's joint check narrows it.
          Trait.CreatureType -> Just (\context view -> maybe True (meets (subtypes view) . Foldable.fold) (Map.lookup slot (slotCreatureTypes context)))
          -- CR 105.2, vacuously true as CreatureType is.
          Trait.Color -> Just (\context view -> maybe True (meets (colors view)) (Map.lookup slot (slotColors context)))
          Trait.Owner -> Nothing
          Trait.Controller -> Nothing
          Trait.Sector -> Nothing
          -- CR 205.2a, vacuously true as CreatureType is. Only the candidate's
          -- side is cut to the named types: a type outside them then has
          -- nothing to meet.
          Trait.CardType among -> Just (\context view -> maybe True (meets (cardTypesAmong among view)) (Map.lookup slot (slotCardTypes context)))
          Trait.CardTypeSet -> Nothing
          Trait.LandType -> Nothing
          Trait.NameInitial -> Just (\context view -> meets (nameInitials (names view)) (nameInitials (Map.findWithDefault Set.empty slot (slotNames context))))
          Trait.ManaValue -> Nothing
          Trait.Attacked -> Nothing
          Trait.Artist -> Nothing
          Trait.Illustration -> Nothing
          Trait.Watermark -> Nothing
          Trait.NamedAbility -> Nothing
        Anchor.Evaluated -> case trait of
          -- The object the surrounding quantity is aimed at (CR 613.4c), and
          -- vacuously FALSE where nothing aims one: no CR 601.2c offer stands
          -- behind a Count to narrow a widened answer afterwards.
          Trait.CreatureType -> Just (\context view -> maybe False (meets (creatureTypes view) . creatureTypes) (evaluatedView context))
          Trait.Name -> Just (\context view -> maybe False (meets (names view) . names) (evaluatedView context))
          -- CR 105.2: in a damage pattern's recipient filter, the damage's
          -- source.
          Trait.Color -> Just (\context view -> maybe False (meets (colors view) . colors) (evaluatedView context))
          Trait.Owner -> Nothing
          -- CR 108.4: Snowblind's "its controller", the enchanted creature's.
          Trait.Controller -> Just (\context view -> maybe False (meets (held view) . held) (evaluatedView context))
          Trait.Sector -> Nothing
          Trait.CardType _ -> Nothing
          Trait.CardTypeSet -> Nothing
          Trait.LandType -> Nothing
          Trait.NameWord -> Nothing
          Trait.NameInitial -> Nothing
          Trait.ManaValue -> Nothing
          Trait.Attacked -> Nothing
          Trait.Artist -> Nothing
          Trait.Illustration -> Nothing
          Trait.Watermark -> Nothing
          Trait.NamedAbility -> Nothing
        -- Some object of the pool the nest admits, matched in the OUTER
        -- context, so its "you", its "another" and an IsExiledWithSource's pile
        -- are the outer match's. Vacuously False where nothing fills the pool's
        -- views. ExcludesCandidate drops the candidate's own view (the Yenna,
        -- Redtooth Regent and Hint of Insanity scenarios).
        --
        -- EachMember asks every admitted member (Cryptic Gateway). MostCommon
        -- asks whether the candidate holds a value as many admitted members
        -- hold as hold any value (Heroic Defiance, Barrin's Unmaking), and a
        -- tie leaves none where ties are excluded (Call to Arms); Faceless Agent
        -- asks it of a library. CommonToEach
        -- asks whether it holds a value every admitted member holds (Common
        -- Cause), LatestMember the last admitted member in pool order (Mana
        -- Maze). Each is False over an empty group. The scenarios named for
        -- each card prove it.
        --
        -- Permanents is the battlefield now, so a group of a departed player's
        -- permanents is empty, not their last-known ones
        -- (docs/decisions/what-call-to-arms-counts-once-its-chosen-player-leaves.md).
        --
        -- Unprinted: EachMember at any pool but BoundAt, MostCommon at any but
        -- Permanents and LibraryCards, CommonToEach at any but Permanents, and
        -- LatestMember at any but SpellsCastThisTurn, answered Nothing.
        Anchor.AnyObject quantifier pool inclusion group ->
          let pooled context = case pool of
                AnchorPool.Permanents -> battlefieldViews context
                AnchorPool.ExiledCards -> exiledViews context
                AnchorPool.GraveyardCards -> graveyardViews context
                AnchorPool.LibraryTops -> libraryTopViews context
                AnchorPool.LibraryCards -> libraryViews context
                AnchorPool.SpellsCastThisTurn -> castViews context
                AnchorPool.BoundAt slot -> Map.findWithDefault Seq.empty slot (slotViews context)
              -- AnyMember stops at the first admitted member sharing, never filtering
              -- the whole pool first.
              sweep :: (Ord value) => (View -> Set.Set value) -> Maybe ((View -> Bool) -> View -> Seq.Seq View -> Bool)
              sweep traitOf = case (quantifier, pool) of
                (GroupQuantifier.AnyMember, _) -> Just (\admits view -> Foldable.any (\member -> admits member && meets (traitOf view) (traitOf member)))
                (GroupQuantifier.EachMember, AnchorPool.BoundAt _) -> Just (\admits view members -> let admitted = Seq.filter admits members in not (Foldable.null admitted) && Foldable.all (meets (traitOf view) . traitOf) admitted)
                (GroupQuantifier.EachMember, _) -> Nothing
                (GroupQuantifier.MostCommon ties, _) | Foldable.elem pool [AnchorPool.Permanents, AnchorPool.LibraryCards] -> Just (\admits view -> meets (traitOf view) . mostCommon ties . Map.unionsWith (+) . fmap (Map.fromSet (const (1 :: Int)) . traitOf) . Foldable.toList . Seq.filter admits)
                (GroupQuantifier.MostCommon _, _) -> Nothing
                (GroupQuantifier.CommonToEach, AnchorPool.Permanents) ->
                  Just
                    ( \admits view members -> case Foldable.toList (Seq.filter admits members) of
                        [] -> False
                        first : rest -> meets (traitOf view) (Foldable.foldl' (\common member -> Set.intersection common (traitOf member)) (traitOf first) rest)
                    )
                (GroupQuantifier.CommonToEach, _) -> Nothing
                (GroupQuantifier.LatestMember, AnchorPool.SpellsCastThisTurn) ->
                  Just
                    ( \admits view members -> case Seq.viewr (Seq.filter admits members) of
                        Seq.EmptyR -> False
                        _ Seq.:> latest -> meets (traitOf view) (traitOf latest)
                    )
                (GroupQuantifier.LatestMember, _) -> Nothing
              -- The most-held values, and none where ties are excluded and two
              -- tie. A value no member holds is no candidate: with none held,
              -- all five colours tie at zero, but only a candidate holding none
              -- of them can then be asked.
              mostCommon :: Ties.Ties -> Map.Map value Int -> Set.Set value
              mostCommon ties counts =
                let leaders = case Map.elems counts of
                      [] -> Set.empty
                      tallies -> Map.keysSet (Map.filter (== Foldable.maximum tallies) counts)
                 in case ties of
                      Ties.TiesIncluded -> leaders
                      Ties.TiesExcluded -> if Set.size leaders == 1 then leaders else Set.empty
              admittedBy context view permanent = eligible view permanent && matches context permanent group
              peerShares traitOf = fmap (\quantified context view -> quantified (admittedBy context view) view (pooled context)) (sweep traitOf)
              eligible view permanent = case inclusion of
                SelfInclusion.IncludesCandidate -> True
                SelfInclusion.ExcludesCandidate -> case identity view of
                  Nothing -> True
                  Just candidate -> identity permanent /= Just candidate
           in case trait of
                Trait.Name -> peerShares names
                Trait.Controller -> peerShares held
                -- CR 205.3i: every land type, not the basic ones alone
                -- (Hiveheart Shaman).
                Trait.LandType -> peerShares landTypes
                -- CR 105.2 (the Jaded Response scenario).
                Trait.Color -> peerShares colors
                -- CR 205.3m (the Radagast the Brown scenario).
                Trait.CreatureType -> peerShares creatureTypes
                -- CR 205.2a, among the named types as at Bound (the Cemetery
                -- Illuminator scenarios).
                Trait.CardType among -> peerShares (cardTypesAmong among)
                -- CR 202.3 (the Thought Prison scenarios).
                Trait.ManaValue -> peerShares (foldMap Set.singleton . manaValue)
                Trait.NameWord -> Nothing
                Trait.NameInitial -> Nothing
                Trait.CardTypeSet -> Nothing
                -- No characteristics (CR 109.3): the Bursting Beebles, Artful
                -- Looter and Park Map scenarios.
                Trait.Artist -> peerShares (traitValues trait)
                Trait.Illustration -> peerShares (traitValues trait)
                Trait.Attacked -> Nothing
                Trait.Watermark -> Nothing
                -- (the Second Stage of Magic Design scenarios)
                Trait.NamedAbility -> peerShares namedAbilities
                Trait.Owner -> Nothing
                Trait.Sector -> Nothing
        -- A commander with no creature type, or a player with no commander,
        -- leaves the set empty.
        Anchor.YourCommander -> case trait of
          Trait.CreatureType -> Just (\context view -> meets (subtypes view) (commanderCreatureTypes context))
          Trait.Color -> Nothing
          Trait.Name -> Nothing
          Trait.Owner -> Nothing
          Trait.Controller -> Nothing
          Trait.Sector -> Nothing
          Trait.CardType _ -> Nothing
          Trait.CardTypeSet -> Nothing
          Trait.LandType -> Nothing
          Trait.NameWord -> Nothing
          Trait.NameInitial -> Nothing
          Trait.ManaValue -> Nothing
          Trait.Attacked -> Nothing
          Trait.Artist -> Nothing
          Trait.Illustration -> Nothing
          Trait.Watermark -> Nothing
          Trait.NamedAbility -> Nothing
        -- CR 700.9: the candidate's own host, off attachedToView, so an
        -- attacher reached through Filter.HasAttached compares against the
        -- permanent it sits on.
        Anchor.Host -> case trait of
          Trait.Controller -> Just (\_ view -> meets (held view) (foldMap held (attachedToView view)))
          Trait.Color -> Nothing
          Trait.Name -> Nothing
          Trait.Owner -> Nothing
          Trait.Sector -> Nothing
          Trait.CreatureType -> Nothing
          Trait.CardType _ -> Nothing
          Trait.CardTypeSet -> Nothing
          Trait.LandType -> Nothing
          Trait.NameWord -> Nothing
          Trait.NameInitial -> Nothing
          Trait.ManaValue -> Nothing
          Trait.Attacked -> Nothing
          Trait.Artist -> Nothing
          Trait.Illustration -> Nothing
          Trait.Watermark -> Nothing
          Trait.NamedAbility -> Nothing
        -- A slot naming nothing, or a spell nothing was spliced onto, leaves
        -- the spliced side empty (the Minamo's Meddling scenario).
        Anchor.Spliced slot -> case trait of
          Trait.Name -> Just (\context view -> meets (names view) (Map.findWithDefault Set.empty slot (slotSplicedNames context)))
          Trait.Color -> Nothing
          Trait.Owner -> Nothing
          Trait.Controller -> Nothing
          Trait.Sector -> Nothing
          Trait.CreatureType -> Nothing
          Trait.CardType _ -> Nothing
          Trait.CardTypeSet -> Nothing
          Trait.LandType -> Nothing
          Trait.NameWord -> Nothing
          Trait.NameInitial -> Nothing
          Trait.ManaValue -> Nothing
          Trait.Attacked -> Nothing
          Trait.Artist -> Nothing
          Trait.Illustration -> Nothing
          Trait.Watermark -> Nothing
          Trait.NamedAbility -> Nothing
        -- CR 106.1a / 106.1b: colourless mana adds no colour, so a payment of
        -- it alone shares a colour with nothing (the Protective Sphere
        -- scenarios). Parun.FilterPositionLintSpec keeps the anchor to a chosen
        -- source.
        Anchor.SpentMana -> case trait of
          Trait.Color -> Just (\context view -> meets (colors view) (spentColors context))
          Trait.Name -> Nothing
          Trait.Owner -> Nothing
          Trait.Controller -> Nothing
          Trait.Sector -> Nothing
          Trait.CreatureType -> Nothing
          Trait.CardType _ -> Nothing
          Trait.CardTypeSet -> Nothing
          Trait.LandType -> Nothing
          Trait.NameWord -> Nothing
          Trait.NameInitial -> Nothing
          Trait.ManaValue -> Nothing
          Trait.Attacked -> Nothing
          Trait.Artist -> Nothing
          Trait.Illustration -> Nothing
          Trait.Watermark -> Nothing
          Trait.NamedAbility -> Nothing

-- CR 701.3a / 301.5a: does a candidate attached to this object or player relate
-- to the anchor? Neither Source nor Evaluated is a player, so a candidate
-- attached to one (CR 303.4b) matches neither.
--
-- At Bound, VACUOUSLY TRUE for a slot with no key in slotControllers: CR
-- 601.2c's offer is made before the sibling target is chosen, and
-- Parun.Engine.Target.selectionLegal's joint check narrows it (the Fiery
-- Annihilation scenarios). A candidate attached to a PLAYER asks the slot's
-- player half, with no vacuous answer
-- (curse-of-surveillance-draws-per-curse-attached-to-the-enchanted-player).
attachedAnchored :: Anchor.Anchor nested -> Maybe (Context -> Recipient.Recipient -> Bool)
attachedAnchored anchor =
  let objectHost answer = maybe False answer . Recipient.objectOf
   in case anchor of
        Anchor.Source -> Just (\context -> objectHost (\host -> Set.member host (anchoredHosts context anchor)))
        Anchor.Evaluated -> Just (\context -> objectHost (\host -> Set.member host (anchoredHosts context anchor)))
        Anchor.Bound Nothing slot ->
          Just
            ( \context attachment -> case (Recipient.objectOf attachment, Recipient.playerOf attachment) of
                (Just host, _) ->
                  Map.notMember slot (slotControllers context)
                    || Set.member host (anchoredHosts context anchor)
                (Nothing, Just pid) -> Set.member pid (Map.findWithDefault Set.empty slot (slotPlayers context))
                (Nothing, Nothing) -> False
            )
        -- Unprinted: a slot narrowed to the members the candidate's holder holds.
        -- sharesAnchored's lint keeps it out of card data too.
        Anchor.Bound (Just _) _ -> Nothing
        -- A group names no one host: Filter.AttachedTo is that reading.
        Anchor.AnyObject {} -> Nothing
        Anchor.YourCommander -> Nothing
        -- The candidate's own host is the candidate's attachment, not an anchor.
        Anchor.Host -> Nothing
        -- A spliced card is in a hand, never a host.
        Anchor.Spliced _ -> Nothing
        Anchor.SpentMana -> Nothing

-- CR 301.5a / 303.4b: the objects every match of this filter is attached to one
-- of. Only a conjunct requires that: under an Or or a Not a candidate can match
-- attached to nothing, so no other atom names a host.
requiredHosts :: Context -> Filter.Filter keyword -> Set.Set ObjectId.ObjectId
requiredHosts context filter_ = case filter_ of
  Filter.And filters -> foldMap (requiredHosts context) filters
  Filter.IsAttachedTo anchor -> anchoredHosts context anchor
  _ -> Set.empty

-- CR 800.4i: the specific players this filter names as a candidate's holder,
-- never a relation's group. An atom under a Not names nobody: what it admits is
-- somebody else's. NamedBySource is a regression fence: only continuous effects,
-- state triggers and an entry replacement count what a chosen player controls.
--
-- Unprinted: a departed bound object's controller (ControllerRelatesToBound),
-- whom a count names only through a target, illegal once it has left with them.
namedHolders :: Context -> Filter.Filter keyword -> Set.Set PlayerId.PlayerId
namedHolders context filter_ = case filter_ of
  Filter.And filters -> foldMap (namedHolders context) filters
  Filter.Or filters -> foldMap (namedHolders context) filters
  Filter.HeldByBound _ slot -> Map.findWithDefault Set.empty slot (slotPlayers context)
  Filter.HeldBy _ (ControllerRelation.NamedBySource which) -> Map.findWithDefault Set.empty which (sourcePlayers context)
  Filter.ControlledByRole PlayerRole.Defending -> Set.fromList (defendingPlayers context)
  _ -> Set.empty

-- The objects attachedAnchored compares a candidate's host with. Its Nothing
-- arms name none, and nor does a slot nobody filled.
anchoredHosts :: Context -> Anchor.Anchor nested -> Set.Set ObjectId.ObjectId
anchoredHosts context anchor = case anchor of
  Anchor.Source -> foldMap Set.singleton (source context)
  Anchor.Evaluated -> foldMap Set.singleton (evaluated context)
  Anchor.Bound Nothing slot -> Map.findWithDefault Set.empty slot (slotObjects context)
  Anchor.Bound (Just _) _ -> Set.empty
  Anchor.AnyObject {} -> Set.empty
  Anchor.YourCommander -> Set.empty
  Anchor.Host -> Set.empty
  Anchor.Spliced _ -> Set.empty
  Anchor.SpentMana -> Set.empty

-- CR 702.95b / 509.1g: is a candidate's partner, paired or in a block, the
-- anchored object: the match's source, or an object a slot of this resolution
-- holds (CR 608.2c)? No vacuous answer: a slot nobody filled holds no partner
-- (the Joint Assault and Trial scenarios).
objectAnchored :: Anchor.Anchor nested -> Maybe (Context -> ObjectId.ObjectId -> Bool)
objectAnchored anchor = case anchor of
  Anchor.Source -> Just (\context partner -> source context == Just partner)
  Anchor.Bound Nothing slot -> Just (\context partner -> Set.member partner (Map.findWithDefault Set.empty slot (slotObjects context)))
  -- Unprinted: a pairing or a block anchored anywhere else. Parun.FilterPositionLintSpec's
  -- unread-anchor lint keeps it out of card data.
  Anchor.Bound (Just _) _ -> Nothing
  Anchor.Evaluated -> Nothing
  Anchor.AnyObject {} -> Nothing
  Anchor.YourCommander -> Nothing
  Anchor.Host -> Nothing
  Anchor.Spliced _ -> Nothing
  Anchor.SpentMana -> Nothing

-- CR 205.2a: a view's card types, among the named ones where a Trait names some.
cardTypesAmong :: Maybe (Set.Set CardType.CardType) -> View -> Set.Set CardType.CardType
cardTypesAmong among = maybe id Set.intersection among . cardTypes

-- CR 702.16b: the quality one keyword is a protection ability from. CR
-- 702.16j's "protection from everything" is Filter.And [], a quality like any
-- other.
--
-- CR 702.16n's exception is ignored: it is about what an ATTACHED permanent
-- stops doing, so an Aura the effect spares still may not target its host
-- (Spectra Ward's ruling).
protectionQuality :: Keyword.Type.Keyword -> Maybe (Filter.Filter Keyword.Type.Keyword)
protectionQuality keyword = case keyword of
  Keyword.Type.Protection protection -> Just (Protection.quality protection)
  _ -> Nothing

-- CR 702.5a: is this enchant instance a bare "Enchant [card type]" for this
-- type, in either spelling a card writes? Only the pool and filter: an as-cast
-- restriction (Enthralling Hold) is a separate ability (CR 113.2c).
enchantsBare :: CardType.CardType -> TargetSlot.TargetSlot -> Bool
enchantsBare t slot = case (TargetSlot.pool slot, TargetSlot.filter slot) of
  (Pool.Permanents, Just (Filter.HasCardType t')) -> t == t'
  (Pool.Creatures, Nothing) -> t == CardType.Creature
  _ -> False

-- CR 702.16a: whether a protection quality is protection from colour `c`: the
-- literal colour, a chosen one Parun.Engine.Keyword.withChoices baked to it, or
-- one of CR 702.16h's "each color" (Unwritten). Multicolored is no colour (CR
-- 105.4). CR 702.16j's "everything" is no colour either, unobservably: such a
-- permanent is never a legal target at resolution (CR 608.2b).
--
-- An Or is CR 702.16i's "protection from each" of its members, separate
-- abilities, as Parun.Engine.Keyword.withBoundQualities bakes a spell's colours
-- (the Opal Titan scenarios).
protectsFromColor :: Color.Color -> Filter.Filter Keyword.Type.Keyword -> Bool
protectsFromColor c = Foldable.elem (Filter.HasColor c) . Keyword.separateQualities

-- CR 107.5: whether these costs reach this one. {Q} is CR 107.6's own symbol,
-- and tapping OTHER permanents names no symbol.
reachesCost :: ProhibitedCost.ProhibitedCost -> Cost.Cost Keyword.Type.Keyword -> Bool
reachesCost reach cost = reachesTapping reach (Foldable.elem CostComponent.TapThis (Cost.components cost))

-- reachesCost given whether the cost holds CR 107.5's {T}.
reachesTapping :: ProhibitedCost.ProhibitedCost -> Bool -> Bool
reachesTapping reach tapping = case reach of
  ProhibitedCost.EveryCost -> True
  ProhibitedCost.WithTapSymbol -> tapping
  ProhibitedCost.WithoutTapSymbol -> not tapping

-- Filter.Printed's question of the printing a card is: False of a card made by
-- name alone, which has neither an identity nor facts. A mark of the text box
-- or a watermark is asked of the one the candidate has now.
printedAs :: PrintedFact.PrintedFact -> View -> Bool
printedAs fact view =
  let identified = printing view >>= Printing.identity
      facts = printing view >>= Printing.facts
   in case fact of
        PrintedFact.InSet code -> fmap PrintingIdentity.set identified == Just code
        PrintedFact.OriginallyIn code -> Foldable.any (Set.member code . PrintingFacts.originally) facts
        PrintedFact.AtRarity rarity -> fmap PrintingFacts.rarity facts == Just rarity
        PrintedFact.Bordered border -> fmap PrintingFacts.border facts == Just border
        PrintedFact.Marked mark
          | Just box <- textBoxPrint view, inTextBox mark -> Set.member mark (TextBoxPrint.marks box)
          | otherwise -> Foldable.any (Set.member mark . PrintingFacts.marks) facts
        PrintedFact.Watermarked wanted -> maybe (not . Set.null) Set.member wanted (watermarks view)
        PrintedFact.ByArtist artist -> Set.member artist (artists view)
        -- docs/decisions/which-spells-have-landscape-orientation.md
        PrintedFact.Landscape -> Maybe.isJust identified && (Set.member CardType.Battle (cardTypes view) || Foldable.any (flip Foldable.elem [Layout.Split, Layout.Room Nothing] . Card.layout . Printing.card) (printing view))

-- CR 207.2: is this mark something the text box holds?
inTextBox :: PrintingMark.PrintingMark -> Bool
inTextBox mark = case mark of
  PrintingMark.FlavorText -> True
  PrintingMark.ReminderText -> True
  PrintingMark.RetroFrame -> False
  PrintingMark.BoosterFun -> False
  PrintingMark.Playtest -> False
  PrintingMark.ForeignLanguage -> False
  PrintingMark.Acorn -> False

-- A pure fold over the Filter tree that never inspects which effect produced
-- it. Exhaustive, not over Parun.Engine.Children: an interpreter, every atom
-- meaning something of its own.
matches :: Context -> View -> Filter.Filter Keyword.Type.Keyword -> Bool
matches context view predicate = case predicate of
  Filter.HasCardType t -> Set.member t (cardTypes view)
  Filter.HasSupertype s -> Set.member s (supertypes view)
  Filter.HasColor c -> Set.member c (colors view)
  Filter.Shares trait anchor -> maybe False (\shared -> shared context view) (sharesAnchored trait anchor)
  Filter.HasSubtype s -> Set.member s (subtypes view)
  -- CR 305.6 read off the land types, so a reference card with no object behind
  -- it answers it (Parun.Engine.Projection.View.referenceAdmits).
  Filter.ProducesColorOf slot ->
    let produced =
          Set.fromList
            ( do
                ManaType.Colored c <- Subtype.Engine.intrinsicMana (cardTypes view) (subtypes view)
                pure c
            )
     in maybe False (not . Set.null . Set.intersection produced) (Map.lookup slot (slotColors context))
  Filter.CouldProduceTypeOf wanted ->
    let types = case wanted of
          ProducedType.OfType manaType -> Set.singleton manaType
          ProducedType.OfSlot slot -> foldMap (couldProduce context) (Map.findWithDefault Set.empty slot (slotObjects context))
     in maybe False (not . Set.disjoint types . couldProduce context) (identity view)
  -- CR 709.4a: membership. Or, CR 113.6b, a graveyard card whose rules text
  -- counts it as named n for effects of spells named n, when the source is so
  -- named (Pardic Firecat). The source's names stand in for "spells named n":
  -- the pool's two such names belong to instants with no ability but their
  -- spell ability. The zone and source tests are the card's own words, though
  -- no printed board observes either.
  Filter.HasName n ->
    Set.member n (names view)
      || (zone view == Just Zone.Graveyard && Set.member n (countsAsNamedFor view) && Set.member n (sourceNames context))
  -- All its names together (It Came from Planet Glurg's ruling, 2022-10-07).
  Filter.NameContains place text ->
    let holds name = case place of
          NamePlace.Anywhere -> Text.isInfixOf (Text.toLower text) (Text.toLower (CardName.unwrap name))
          NamePlace.FirstWord -> NameWords.firstWordIs text name
     in Foldable.any holds (names view)
  Filter.TextHasWord word -> RulesText.hasWord word (rulesText view)
  Filter.NameAlliterates -> Foldable.any NameWords.alliterative (names view)
  -- Any of the letters chosen, for a card choosing two (Leading Performance).
  Filter.NameHasChosenLetter place ->
    let holds n name = case place of
          LetterPlace.AtStart -> NameWords.beginsWithLetterAt n (CardName.unwrap name)
          LetterPlace.InFirstWord -> NameWords.firstWordHasLetterAt n name
          LetterPlace.Anywhere -> Foldable.any ((== Just n) . NameWords.letterPosition) (Text.unpack (CardName.unwrap name))
     in Foldable.any (\n -> Foldable.any (holds n) (names view)) (foldMap NonEmpty.toList (sourceChosenNumbers context))
  Filter.NameBeginsWithAny letters -> Foldable.any (maybe False (\c -> Text.elem c (Text.toUpper letters)) . NameWords.initial . CardName.unwrap) (names view)
  -- CR 206.3's set of names, met by ANY of the candidate's (CR 709.4a;
  -- Parun.FilterSpec's "an object showing a listed name among others"). False
  -- for a code the rule does not name, which Parun.Codec.Expansion.make keeps
  -- out of card data.
  Filter.HasNameOriginallyPrintedIn e -> case Expansion.names e of
    Nothing -> False
    Just listed -> Foldable.any (\name -> Set.member name listed) (names view)
  -- CR 702.1 / 109.3: off the projection where there is one, so a grant and a
  -- Humility are tracked alike. A landwalk finds every kind of it
  -- (Keyword.landwalkIsKindOf).
  Filter.HasKeyword k -> Keyword.hasAmong k (keywords view)
  -- CR 702.164a / 702.14a: which keyword each ability IS rather than how it is
  -- written, so "with toxic" reaches toxic 1 and toxic 3 alike. SCANNED,
  -- because the projection is keyed by the whole keyword and a family is not a
  -- key.
  Filter.HasKeywordFamily f ->
    Foldable.any ((== Just f) . Keyword.familyOf) (Map.keys (keywords view))
  -- CR 702.5a: some enchant instance is a bare "Enchant [card type]"
  -- (enchantsBare).
  -- CR 702.5: namedAbilities leaves enchant out, but a player may name it
  -- (Inspirational Antelope's ruling of 2019-11-12, "any keyword ability").
  Filter.HasNamedAbility word -> Set.member word (namedAbilities view) || (word == RulesText.enchant && not (Foldable.null (enchant view)))
  Filter.HasEnchant t -> Foldable.any (enchantsBare t) (enchant view)
  -- CR 702.16a: some protection ability's quality is the colour
  -- (protectsFromColor).
  Filter.HasProtectionFrom c ->
    Foldable.any (protectsFromColor c) (Maybe.mapMaybe protectionQuality (Map.keys (keywords view)))
  -- CR 208.1 / 202.3: False unless BOTH numbers are readable: an object with no
  -- power (CR 208.3) is not "a creature with power 2 or less".
  --
  -- The exceptions are an EnclosingAmount and an X CR 601.2b has not announced
  -- yet, which narrow nothing (boundUnannounced, xUnannounced): the castability
  -- gate must not refuse a spell the announcement could still make legal. A
  -- candidate with no measure is still excluded.
  --
  -- OfEachOtherCandidate: a tie for the greatest admits each tied candidate and
  -- leaves the choice among them to the chooser (CR 608.2d); a candidate
  -- lacking the operand's measure is not compared against.
  -- CandidateScope.SameController never compares against a candidate with no
  -- controller.
  Filter.Measures m -> relatesTo context view (Measures.comparison m) (Measures.operand m) (measureOf (Measures.measure m) view)
  -- Zero is even (CR 202.3a gives an animated land 0), and `even` reads a
  -- negative power (CR 107.1b) of -1 as odd.
  --
  -- False where there is no such measure, or where the source has chosen no
  -- parity. A granted bare protection quality never reaches it:
  -- Parun.Engine.Keyword.withChoices bakes the choice out.
  Filter.MeasureParity measure operand ->
    let wanted = case operand of
          ParityOperand.Printed parity -> Just parity
          ParityOperand.ChosenParity -> fmap (parityOf . toInteger) (sourceChosenNumber context)
     in Maybe.fromMaybe False ((==) <$> fmap parityOf (measureOf measure view) <*> wanted)
  -- CR 107.4 / 202.1, exact symbols ({R/G}{R/G} repeats the hybrid). A split
  -- card's combined cost is its halves' symbols side by side (CR 709.4b).
  Filter.ManaCostRepeatsSymbol ->
    let symbols = foldMap ManaCost.unwrap (manaCost view)
     in Foldable.length (ListUtils.nubOrd symbols) < Foldable.length symbols
  -- CR 709.4b's combined cost included. An activated ability's activation cost
  -- stands in for the mana cost (CR 602.2b).
  Filter.ManaCostHasSymbol kind ->
    Foldable.any (ManaSymbolText.isOfKind kind) (foldMap ManaCost.unwrap (manaCost view) <> foldMap ManaCost.unwrap (activationCost view))
  Filter.HasNumeral digit -> Set.member digit (numerals view)
  -- CR 202.1: the same cost by manaCostKey. An object with no mana cost (CR
  -- 202.1b) has none to be the same, and {0} is a mana cost (CR 118.5a).
  Filter.HasManaCost wanted ->
    maybe False ((== manaCostKey wanted) . manaCostKey) (manaCost view)
  -- HeldBy, below, demands a perspective even for AnyPlayer, which does not
  -- read one: otherwise an unframed match would answer differently depending on
  -- which relation the atom carries.
  --
  -- CR 108.3 / 108.4: the owner holder reads in every zone, the controller only
  -- on the battlefield and the stack.
  Filter.ControllerIs holder -> Maybe.isJust (controller view) && controller view == heldBy holder view
  -- CR 303.4b's enchanted player is read off the context's source.
  --
  -- Unprinted: an InSlot or Among relation, a resolution's players, which
  -- HeldByBound and HeldByPlayer spell instead, so both admit nobody.
  -- Parun.FilterPositionLintSpec's "CR 303.4b no card asks IsAttackingPlayer or
  -- HeldBy of a player the filter cannot read" rejects either.
  --
  -- A NamedBySource player who has left the game holds nothing now, CR 800.4a
  -- having removed their permanents, but in a context that recalls them
  -- (recallsDeparted;
  -- docs/decisions/what-call-to-arms-counts-once-its-chosen-player-leaves.md).
  Filter.HeldBy holder rel -> case (heldBy holder view, rel) of
    (Nothing, _) -> False
    (Just h, ControllerRelation.Related relation) -> maybe False (\p -> relationHolds context relation p h) (perspective context)
    (Just h, ControllerRelation.NamedBySource which) -> Foldable.any (Set.member h) (Map.lookup which (sourcePlayers context))
    (Just _, ControllerRelation.InSlot _) -> False
    (Just _, ControllerRelation.Among _) -> False
    (Just h, ControllerRelation.Neighbor neighbor anchor) -> neighborOfAnchor context neighbor anchor == Just h
  -- CR 508.5 / 702.39a: the candidate's controller IS the defending player, or,
  -- for a source with no attack, IS ONE of the defending players (CR 802.2a).
  -- False with no controller or no defending player.
  --
  -- CR 102.1 / 805.4a: an active player the Context carries, any of them under
  -- shared team turns. CR 805.9's choice is the target's controller, unasked
  -- (docs/decisions/which-active-player-a-targeting-ability-names-under-shared-team-turns.md).
  Filter.ControlledByRole role -> case controller view of
    Just c -> Foldable.elem c (roleHolders context role)
    Nothing -> False
  -- CR 603.2's "that player controls". `bakeBound` replaces the atom before
  -- either of CR 115's moments judges the slot; matched unbaked, it reads the
  -- Context's slotPlayers, as a COUNT is
  -- (data/scenarios/mana/cr-122-1-at-bob-s-end-step-the-cache-gets-a-counter-per-untapped-land-bob.json),
  -- an AbilityActivated trigger's Filter and a counter trigger's holder Filter.
  -- False unless the slot names exactly one player.
  Filter.HeldByBound holder slot -> case fmap Set.toList (Map.lookup slot (slotPlayers context)) of
    Just [pid] -> heldBy holder view == Just pid
    _ -> False
  -- The baked half of HeldByBound, with no perspective to relate it to.
  Filter.HeldByPlayer holder pid -> heldBy holder view == Just pid
  -- The recipient the effect has currently reached, which only a per-recipient
  -- effect's quantity, a fold over players' member quantity and a damage
  -- pattern's source supply.
  Filter.HeldByRecipient holder -> case (heldBy holder view, recipient context) of
    (Just c, Just r) -> c == r
    _ -> False
  Filter.HeldByMatching holder f -> maybe False (\pid -> holderMatches context context pid f) (heldBy holder view)
  Filter.IsSource -> case (identity view, source context) of
    (Just oid, Just src) -> oid == src
    _ -> False
  -- IsSource one move back. A past cast's snapshot keeps its stack id (CR
  -- 400.7), so the spell that resolved into the source answers here and not
  -- there.
  Filter.BecameSource -> case (identity view, sourceBefore context) of
    (Just oid, Just before) -> oid == before
    _ -> False
  -- CR 106.3: a unit names its producer only where that producer asks
  -- (Parun.Types.ManaUnit.producer), so every other unit is Nothing here.
  Filter.PaidWithManaFromSource -> case source context of
    Just src -> Foldable.any ((== Just src) . ManaUnit.producer) (Mana.unwrap (manaSpent view))
    Nothing -> False
  -- The baked half of IsBound. False for a player view, which has no
  -- `identity`.
  Filter.IsObject named -> identity view == Just named
  -- CR 115.1: the SOURCE is among what the candidate targets. Every
  -- object-shaped Recipient counts (Recipient.objectOf), CR 115.4's "any
  -- target" naming a creature, planeswalker or battle by tag.
  Filter.TargetsSource -> case source context of
    Just src -> Foldable.any ((== Just src) . Recipient.objectOf) (targets view)
    Nothing -> False
  -- CR 115.1: the candidate targets exactly one thing, and the nest matches
  -- that thing's own view, not the tag CR 601.2c wrote on the spell's slot, in
  -- the SAME context.
  --
  -- ONE THING, not one recipient: CR 601.2c lets each "target" word choose the
  -- same object, and two words with different pools tag it differently
  -- (ToCreature, ToObject), so the recipients are grouped by object first
  -- (data/scenarios/copy's "Leyline of Resonance triggers on a spell").
  --
  -- False where the one recipient has no view: CR 608.2b's gone target.
  Filter.TargetsOnlyOne f -> case ListUtils.nubOrdOn (\r -> maybe (Right r) Left (Recipient.objectOf r)) (Set.toList (targets view)) of
    [r] -> maybe False (\target -> matches context target f) (Map.lookup r (targetViews view))
    _ -> False
  -- ANY target's view the nest matches, in the same context, so "a permanent
  -- YOU control" reads the evaluating source's controller and never the
  -- candidate's. CR 115.9b ignores a target that left its zone, which
  -- targetViews' dropped key is.
  Filter.TargetsMatching f -> Foldable.any (\target -> matches context target f) (targetViews view)
  -- TargetsMatching the other way round: some stack object, judged in the SAME
  -- context, has the candidate among its targets. An object alone; False where
  -- no source frames the match (stackViews).
  Filter.TargetedBy f -> case identity view of
    Just oid -> Foldable.any (\other -> Foldable.any ((== Just oid) . Recipient.objectOf) (targets other) && matches context other f) (stackViews context)
    Nothing -> False
  -- TargetsMatching over what the candidate would destroy, in the SAME context.
  Filter.WouldDestroy f -> Foldable.any (\destroyed -> matches context destroyed f) (foldMap (wouldDestroy context) (identity view))
  -- CR 115.1's player target. ONLY a ToPlayer counts, never the controller of a
  -- targeted object (CR 115.10a). A player with no entry in targetViews has
  -- left the game, which CR 115.9b ignores.
  Filter.TargetsPlayer relation -> case perspective context of
    Just p -> Foldable.any (\r -> case r of Recipient.ToPlayer q -> Map.member r (targetViews view) && relationHolds context relation p q; _ -> False) (targets view)
    Nothing -> False
  -- MEMBERSHIP, so a slot bound to a GROUP admits every one of its members. A
  -- PLAYER view asks the slot's player half, so CR 115.3's "another target"
  -- excludes a player an earlier slot named as it does an object.
  Filter.IsBound slot -> case (identity view, playerIdentity view) of
    (Just oid, _) -> Set.member oid (Map.findWithDefault Set.empty slot (slotObjects context))
    (Nothing, Just pid) -> Set.member pid (Map.findWithDefault Set.empty slot (slotPlayers context))
    (Nothing, Nothing) -> False
  Filter.AmountBound slot -> Foldable.any (> 0) (Map.lookup slot (boundAmounts context))
  -- IsBound over the announcement's every target at once (Binding.announcedTargets).
  Filter.IsTarget -> matches context view (Filter.IsBound Binding.announcedTargets)
  -- An object alone: no card asks it of a player view.
  Filter.CouldBeTargetedBy slot -> maybe False (slotCouldTarget context slot . Recipient.ToObject) (identity view)
  -- CR 110.2 across two of one announcement's targets. Under Hop.Itself
  -- vacuously TRUE for a slot the context has no key for, which nothing has
  -- named yet (CR 601.2c): Parun.Engine.Target.legalSetsGiven's first pass
  -- offers the union and selectionLegal's joint check narrows it. A key present
  -- and EMPTY is a bound object with no controller (CR 108.4), with which
  -- nothing shares one.
  Filter.ControllerRelatesToBound relation hop slot ->
    let relates pids = maybe False (\c -> Foldable.any (\p -> relationHolds context relation p c) pids) (controller view)
     in case hop of
          Hop.Itself -> maybe True relates (Map.lookup slot (slotControllers context))
          -- CR 110.2 asked of the bound object's HOST (CR 303.4b), with the
          -- opposite vacuous direction: an absent key answers False, since an
          -- attach destination has no joint check behind it. A key present and
          -- EMPTY is a bound object attached to nothing, to a player, or to a
          -- host that has left the battlefield.
          Hop.Host -> relates (Map.findWithDefault Set.empty slot (slotHostControllers context))
  -- CR 201.4, by INTERSECTION: choosing one of a set of interchangeable names
  -- chooses each of them (CR 201.4g). A source that has chosen nothing, and a
  -- nameless candidate (CR 708.2a), answer False.
  --
  -- CandidateOwner narrows the chosen side to what the candidate's owner chose.
  Filter.HasChosenName chooser ->
    let chosen = case chooser of
          NameChooser.AnyChooser -> Set.unions (Map.elems (sourceChosenNames context))
          NameChooser.CandidateOwner -> Maybe.fromMaybe Set.empty (owner view >>= \pid -> Map.lookup pid (sourceChosenNames context))
     in not (Set.disjoint chosen (names view))
  -- CR 105.2 / 607.2d, read off the PROJECTION, so a colour layer 5 gave the
  -- candidate counts as a printed one does.
  Filter.HasChosenColor Nothing -> not (Set.disjoint (sourceChosenColors context) (colors view))
  -- CR 105.2: Shares Color with the chosen colours standing in for the
  -- candidate's (the Call to Arms scenarios).
  Filter.HasChosenColor (Just anchor) -> maybe False (\shared -> shared context view {colors = sourceChosenColors context}) (sharesAnchored Trait.Color anchor)
  -- CR 905.2b: each note recast as the atom asking after its kind. No
  -- perspective, no notes.
  Filter.Noted list ->
    let noted = maybe Seq.empty (\x -> notesOn context x list) (perspective context)
        asked note = case note of
          DraftNote.Name name -> Just (Filter.HasName name)
          DraftNote.Color color -> Just (Filter.HasColor color)
          DraftNote.CreatureType subtype -> Just (Filter.HasSubtype subtype)
          DraftNote.Number _ -> Nothing
          DraftNote.Player _ -> Nothing
          DraftNote.Removed _ _ -> Nothing
     in Foldable.any (matches context view) (Maybe.mapMaybe asked (Foldable.toList noted))
  -- CR 205.3 / 607.2d, read off the PROJECTION. A source that has chosen none
  -- matches nothing, so "isn't of the chosen type" spares nothing
  -- (docs/decisions/a-lent-callous-oppressor-ability-spares-no-creature-type.md).
  -- CandidateOwner reads only what the candidate's owner chose.
  Filter.HasChosenSubtype reading -> Foldable.any (\x -> Set.member x (subtypes view)) (foldMap (ChoiceOrdinal.chosenBy reading (\pid -> owner view == Just pid)) (sourceChosenSubtype context))
  -- CR 205.2a.
  Filter.HasChosenCardType ordinal -> maybe False (\x -> Set.member x (cardTypes view)) (ChoiceOrdinal.chosenAt ordinal =<< sourceChosenCardType context)
  Filter.HasChosenPrinted quality -> maybe False (\x -> Set.member x (printedValues quality view)) (Map.lookup quality (sourceChosenPrinted context))
  -- CR 607.2d by identity: what the source chose names an object, not a quality.
  Filter.IsChosenObject -> maybe False (\x -> Set.member x (sourceChosenObjects context)) (identity view)
  -- CR 607.2n's pile is the candidate's own row and no link to the source:
  -- the perspective player's cards (CR 108.3) exiled with cards of the name.
  Filter.IsExiledWithSource (ExiledPile.WithCardsNamed name) -> Maybe.isJust (perspective context) && owner view == perspective context && (identity view >>= (\x -> Map.lookup x (exiledBeforeGame context))) == Just name
  -- CR 607.2a: the candidate's link to the source, judged as the reading
  -- ability reads it (Binding.isLinkedExile). The reader is a REGRESSION FENCE:
  -- the one ability in data/cards/ an object can acquire that states this atom
  -- (Mimeoplasm, Revered One's, through Patchwork Crawler) names the
  -- AsItEntered pile, which no reader changes.
  Filter.IsExiledWithSource pile -> maybe False (\link -> Binding.isLinkedExile (reader context) (Maybe.fromMaybe Acquisition.Own (sourceAcquisition context)) pile (ExileLink.source link) link) (identity view >>= (\x -> Map.lookup x (sourceExiled context)))
  -- CR 607.2a off the Context, which the mana-spending road alone fills.
  Filter.IsLastExiledWithSource -> maybe False (\card -> identity view == Just card) (sourceLastExiled context)
  -- Baked to the OfSpecificPlayer arm below before any match
  -- (Keyword.withChoices), so vacuously False if it survives to one.
  Filter.OfChosenPlayer -> False
  -- A nameless candidate starts with no letter (Stet, Draconic Proofreader's
  -- ruling), and a name or word starting with no letter matches none.
  Filter.NameStartsLikeCarrierSticker ->
    let stickered =
          Set.fromList
            ( do
                StickerContent.Name word <- Foldable.toList (carrierStickers context)
                Just letter <- [NameWords.initialLetter word]
                pure letter
            )
     in Foldable.any (maybe False (\x -> Set.member x stickered) . NameWords.initialLetter . CardName.unwrap) (Set.toList (names view))
  -- CR 702.16i: every player relating thus to the perspective, the protection
  -- carrier's controller.
  Filter.OfRelatedPlayer relation -> case perspective context of
    Nothing -> False
    Just you -> ofPlayer (maybe False (relationHolds context relation you)) (aimingController context) view
  -- CR 702.16k: what the player CONTROLS, and what they OWN that no other
  -- player controls.
  --
  -- Its TARGETING clause adds the controller of the spell or ability doing the
  -- aiming (aimingController). It widens the two halves rather than replacing
  -- them: CR 702.16b already bars an ability from a SOURCE the player controls
  -- (True-Name Nemesis's ruling).
  Filter.OfSpecificPlayer pid -> ofPlayer (== Just pid) (aimingController context) view
  -- Baked to the arm above before any match (bakeBound,
  -- Keyword.withBoundQualities), so vacuously False if it survives to one.
  Filter.OfBoundPlayer _ -> False
  -- CR 115.1's "target opponent", read as HeldBy reads it, CR 103.1's neighbor
  -- included. False for an object candidate, and for a Related match with no
  -- perspective.
  --
  -- InSlot is the mode chooser (CR 700.2e), read off the bindings as the target
  -- is judged again (CR 608.2b), and baked to Among by bakeBound before the
  -- spell has any
  -- (truth-or-dare-shows-the-hand-of-the-opponent-who-chose-truth).
  --
  -- Unprinted: any other slot, or an Among written as one.
  -- Parun.FilterPositionLintSpec's CR 303.4b lint rejects each.
  Filter.IsPlayer rel -> case (playerIdentity view, rel) of
    (Nothing, _) -> False
    (Just candidate, ControllerRelation.Related relation) -> maybe False (\you -> relationHolds context relation you candidate) (perspective context)
    (Just candidate, ControllerRelation.NamedBySource which) -> Foldable.any (Set.member candidate) (Map.lookup which (sourcePlayers context))
    (Just candidate, ControllerRelation.InSlot slot) -> soleInSlot slotPlayers slot context == Just candidate
    (Just candidate, ControllerRelation.Among players) -> Set.member candidate players
    (Just candidate, ControllerRelation.Neighbor neighbor anchor) -> neighborOfAnchor context neighbor anchor == Just candidate
  -- ControlledByRole asked of the candidate PLAYER, per defending player at a
  -- CR 508.1c gate
  -- (vantress-gargoyle-attacks-only-a-defending-player-with-seven-graveyard-cards).
  --
  -- Unprinted: "target defending player", which only some positions' Contexts
  -- would fill; Parun.FilterPositionLintSpec's "CR 508.5 no card writes
  -- IsPlayerInRole Defending outside a combat restriction" keeps it out of card
  -- data.
  Filter.IsPlayerInRole role -> case playerIdentity view of
    Just candidate -> Foldable.elem candidate (roleHolders context role)
    Nothing -> False
  -- False WHEREVER IT IS REACHED: Parun.Engine.Count.bakePerspective answers it
  -- against the board, and this module holds none. An atom that survives to
  -- here is in a position nothing bakes: any filter but a Scope.OverPlayers
  -- count's, a target slot's player candidate's, or another Count.playerMatches
  -- caller's.
  Filter.IsControllerOfBound _ -> False
  -- CR 110.2's board comparison, False WHEREVER IT IS REACHED, likewise.
  Filter.Controls _ _ -> False
  -- CR 400.1's per-player graveyard, False WHEREVER IT IS REACHED, likewise. CR
  -- 109.3 counts no zone among an OBJECT's characteristics, so a candidate that
  -- is not a player has nothing to answer with either.
  Filter.CardsInZone {} -> False
  -- CR 119.1: False wherever it is reached, likewise: no View carries a life
  -- total.
  Filter.HasLife _ -> False
  Filter.HasPlayerCounters {} -> False
  -- False wherever it is reached, likewise: bakePerspective reframes it.
  Filter.FromPerspective (FilterPerspective.OfBound _) _ -> False
  -- CR 109.5 reframed to the candidate's own holder.
  Filter.FromPerspective (FilterPerspective.OfHolder holder) f ->
    maybe False (\you -> matches context {perspective = Just you} view f) (heldBy holder view)
  -- The same, reframed to the players the source names.
  Filter.FromPerspective (FilterPerspective.NamedBySource which) f ->
    Foldable.any (\you -> matches context {perspective = Just you} view f) (Map.findWithDefault Set.empty which (sourcePlayers context))
  -- False wherever it is reached, likewise: this module holds no game state to
  -- ask CR 400.7j's question of the slot's objects with.
  Filter.HoldsBoundAtLeast {} -> False
  -- False wherever it is reached, likewise: the turn's log is game state.
  Filter.TappedForManaThisTurn _ -> False
  -- False wherever it is reached, likewise: this module holds no combat record.
  Filter.IsAttackedBy _ -> False
  -- CR 508.1k: a live read of the combat record, never a stamp on the object.
  -- CR 506.5's and CR 506.6's "attacking alone" read the same record.
  Filter.IsAttacking Nothing -> attacking view
  Filter.IsAttacking (Just among) -> Set.member among (attackingAlone view)
  -- CR 508.1b, with the relation answered against the perspective here rather
  -- than baked.
  --
  -- CR 303.4b's enchanted player is read off the context's source. An InSlot
  -- relation names the one player the slot binds.
  --
  -- Unprinted: an Among relation, a baked resolution's players, which admits
  -- nobody. Parun.FilterPositionLintSpec's CR 303.4b lint rejects it, and an
  -- InSlot one where no resolution or trigger fills the slots.
  Filter.IsAttackingPlayer rel -> case (attackingPlayer view, rel) of
    (Nothing, _) -> False
    (Just a, ControllerRelation.Related relation) -> maybe False (\p -> relationHolds context relation p a) (perspective context)
    (Just a, ControllerRelation.NamedBySource which) -> Foldable.any (Set.member a) (Map.lookup which (sourcePlayers context))
    (Just a, ControllerRelation.InSlot slot) -> soleInSlot slotPlayers slot context == Just a
    (Just _, ControllerRelation.Among _) -> False
    -- Unprinted: someone's neighbor attacked, which
    -- Parun.FilterPositionLintSpec's "CR 303.4b no card asks IsAttackingPlayer
    -- or HeldBy of a player the filter cannot read" rejects.
    (Just _, ControllerRelation.Neighbor _ _) -> False
  -- CR 508.1b: the seat compared is the planeswalker's CONTROLLER, not its
  -- owner
  -- (data/scenarios/planeswalker-combat/cr-508-1b-whole-card-soul-snare-*).
  Filter.IsAttackingPlaneswalker relation -> case (attackingPlaneswalker view, perspective context) of
    (Just (_, c), Just p) -> relationHolds context relation p c
    _ -> False
  -- CR 508.1b: the seat compared is the atom's own holder of the battle: a
  -- Siege's PROTECTOR and CONTROLLER are never one player (CR 310.12a;
  -- data/scenarios/battle/cr-310-9d-whole-card-synthetic-bulwark-snare-reaches-a-creature-attacking-a-battle.json,
  -- and Become the Pilot's Siege scenarios).
  Filter.IsAttackingBattle holder relation -> case (heldBy holder =<< attackingBattle view, perspective context) of
    (Just seat, Just p) -> relationHolds context relation p seat
    _ -> False
  -- CR 509.1g: a live read of the combat record. Never the question
  -- Parun.Engine.Combat.isBlocked asks: CR 509.1h keeps an attacker blocked
  -- after every creature blocking it has gone, so this can be False for
  -- everything while that is still True.
  --
  -- With a nest, an attacker this candidate blocks matches it under the SAME
  -- context.
  Filter.IsBlocking Nothing -> blocking view
  Filter.IsBlocking (Just f) -> Foldable.any (\attacker -> matches context attacker f) (blockedViews view)
  -- CR 509.1h: the status the declaration confers, or that an effect does
  -- (Effect.BecomesBlocked), read off the record's keys rather than its sets,
  -- so it can be True with nothing blocking the creature (CR 510.1c).
  Filter.HasBlockStatus status -> blockStatus view == Just status
  -- CR 608.2i: a look-back read of the turn's event log. Nothing removes a
  -- GameEvent, so a creature removed from combat (CR 506.4) still attacked.
  -- ThisCombat keeps only what the combat phase in progress logged (CR 511.3).
  Filter.DeclaredThisTurn window role ->
    let declared r = Foldable.any (\(w, r') -> r' == r && windowReaches window w) (declaredThisTurn view)
        partnered side roads partner = Foldable.any (\(w, x, r, v) -> r == side && windowReaches window w && roadsReach roads x && matches context v partner) (blocksThisTurn view)
     in case role of
          -- CR 508.6 / 805.10a: the defending and attacking players the
          -- declaration recorded, each judged against the perspective.
          DeclaredRole.Attacked kind defender attacker ->
            let related asked recorded = case (asked, recorded) of
                  (Nothing, Nothing) -> True
                  (Just relation, Just player) -> maybe False (\p -> relationHolds context relation p player) (perspective context)
                  _ -> False
             in Foldable.any
                  ( \(w, r') -> case r' of
                      DeclaredRole.Attacked kind' defender' attacker' -> kind' == kind && windowReaches window w && related defender defender' && related attacker attacker'
                      _ -> False
                  )
                  (declaredThisTurn view)
          DeclaredRole.Blocked Nothing -> declared (DeclaredRole.Blocked Nothing)
          -- The partner under the unchanged context.
          DeclaredRole.Blocked (Just partner) -> partnered BlockRole.Blocker BlockRoads.ExceptEntering partner
          -- CR 509.1h: an effect blocks with no creature, so no partner stands for it.
          DeclaredRole.BlockedBy Nothing -> declared (DeclaredRole.BlockedBy Nothing)
          DeclaredRole.BlockedBy (Just (roads, partner)) -> partnered BlockRole.Attacker roads partner
          DeclaredRole.Enlisted -> declared DeclaredRole.Enlisted
  -- CR 508.1a: the controller as the view stands. A card with none (CR 108.4)
  -- has left the battlefield since any attack, a new object (CR 400.7), so its
  -- owner (CR 108.4a) is never asked.
  Filter.AttackedInControllersLastTurn -> maybe False (\pid -> Set.member pid (attackedInOwnLastTurns view)) (controller view)
  -- CR 508.1a-d: the record each declare attackers step wrote as it began, so
  -- a creature that arrived later, or a turn with no combat, answers False.
  Filter.CouldAttackThisTurn -> couldAttackThisTurn view
  -- CR 508.1a: a look-back read of the COMBAT PHASE's record rather than the
  -- turn's log: CR 511.3 empties it, so CR 500.8's second combat phase starts
  -- over.
  Filter.DeclaredAttackerThisCombat -> declaredAttackerThisCombat view
  -- CR 508.3b: the past-tense "was attacked" and never "is being attacked": CR
  -- 508.4 keeps a creature put onto the battlefield attacking out of the
  -- record. A slot narrows it to the attacking players it binds (CR 805.10c).
  Filter.DeclaredAttackedThisCombat Nothing -> not (Set.null (declaredAttackedBy view))
  Filter.DeclaredAttackedThisCombat (Just slot) ->
    not (Set.disjoint (declaredAttackedBy view) (Map.findWithDefault Set.empty slot (slotPlayers context)))
  -- CR 509.1a: the blocking half of that record.
  Filter.DeclaredBlockerThisCombat -> declaredBlockerThisCombat view
  -- CR 506.7: the same record's requirement half, written as attackers were
  -- declared, so a goad applied since never makes it True.
  Filter.HadToAttackThisCombat -> hadToAttackThisCombat view
  -- CR 701.15b: either carrier of the designation, as the view builder folds them.
  Filter.IsGoaded -> goaded view
  -- CR 121.1 / 701.17a: a look-back over how cards left a library. CR 400.7
  -- mints a new object the moment the card moves again, and the new one did not
  -- leave a library.
  Filter.LeftLibraryThisTurn how -> Set.member how (leftLibraryThisTurn view)
  -- CR 702.122d / 702.196b with CR 101.2: membership of the set the CALLER
  -- gathered: a prohibition is another permanent's static ability, so no field
  -- of the candidate's own view could answer it.
  Filter.CantPayKeywordCost part -> case identity view of
    Just oid -> maybe False (Set.member oid) (Map.lookup part (cantPayKeywordCost context))
    Nothing -> False
  -- CR 120.1 / 608.2i: a look-back over the damage events, which marked damage
  -- cannot stand in for (CR 120.6, 120.3d).
  --
  -- A source filter admits only damage from a source it matches as it dealt the
  -- damage (dealtByView), under the same context.
  --
  -- CR 120.1 has a SOURCE deal damage, so a count of sources counts each once,
  -- however many of its events match. CR 400.7 makes a source that has since
  -- moved a new object, which leaves the id its damage was dealt under
  -- unchanged. A count of 0 reads as 1: the atom asks whether damage was dealt
  -- at all.
  --
  -- AsThisObject adds the earlier turns' damage (data/scenarios/damage's
  -- Gollum, Obsessed Stalker scenarios). The codec refuses ThisCombat, which
  -- matches nothing here.
  Filter.DealtDamageThisTurn kind by excess atLeast window ->
    let dealt = case window of
          Lookback.ThisTurn -> dealtDamageThisTurn view
          Lookback.ThisCombat -> []
          Lookback.AsThisObject -> dealtDamageBeforeThisTurn view <> dealtDamageThisTurn view
        sources = do
          ev <- dealt
          Monad.guard (Foldable.all (== DamageEvent.kind ev) kind)
          Monad.guard (Foldable.all (matches context (dealtByView ev)) by)
          Monad.guard (not excess || DamageEvent.excess ev > 0)
          pure (DamageEvent.source ev)
     in toInteger (Set.size (Set.fromList sources)) >= toInteger (max 1 atLeast)
  -- CR 119.3 / 608.2i: filled by Parun.Engine.Count.playerView and False for
  -- every object.
  Filter.LostLifeThisTurn -> lostLifeThisTurn view
  -- CR 700.10: a look-back over CR 602.2's activation log, so the answer holds
  -- once the ability is gone or its activator has left the game.
  Filter.ActivatedThisTurn -> activatedThisTurn view
  -- CR 603.2 / 608.2i: a look-back over GameEvent.PermanentActed by the
  -- candidate's own id, so CR 400.7's new object has done nothing yet (the
  -- Boxing Ring scenarios).
  Filter.ActedThisTurn action -> Set.member action (actedThisTurn view)
  -- CR 120.1 / 608.2i: the candidate's own field says whom it dealt damage to,
  -- and the party says which of them the card names. The source is the id it
  -- had, so a dies trigger's "it" still finds the damage (CR 603.10a;
  -- data/scenarios/damage/cr-603-10a-brine-hag-s-dies-trigger-reaches-the-creatures-that-dealt-damage-to-it.json).
  -- A slot party is MEMBERSHIP, by the id the damage named (CR 400.7). The kind
  -- narrows to CR 510.2's combat damage. False where the party names nothing:
  -- no source, no perspective or nothing in the slot.
  --
  -- Lookback.AsThisObject adds the earlier turns' damage; Lookback.ThisCombat
  -- keeps the combat phase's alone. An InSlot dealer is any object the slot
  -- binds, read by id (data/scenarios/planechase's Glen Elendra scenarios).
  --
  -- A holder party is the candidate's holder as it is now (Steel Hellkite's
  -- ruling).
  --
  -- An Another party is any object but the dealer, of the card type it had as
  -- it was dealt the damage, whatever it is now (CR 608.2i).
  --
  -- A Candidate party is the candidate itself, player or object by id
  -- (data/scenarios/damage).
  Filter.DealtDamageTo (DealtDamageTo.MkDealtDamageTo party wanted window dealer) ->
    let toParty dealerId damaged damagedTypes = case party of
          DamagedParty.Anyone -> True
          DamagedParty.Source -> Maybe.isJust (source context) && Recipient.objectOf damaged == source context
          DamagedParty.Related relation -> case (Recipient.playerOf damaged, perspective context) of
            (Just player, Just you) -> relationHolds context relation you player
            _ -> False
          DamagedParty.InSlot slot -> case Recipient.objectOf damaged of
            Just oid -> Set.member oid (Map.findWithDefault Set.empty slot (slotObjects context))
            Nothing -> False
          DamagedParty.HolderOfCandidate holder -> Maybe.isJust (Recipient.playerOf damaged) && Recipient.playerOf damaged == heldBy holder view
          DamagedParty.Another cardType -> Set.member cardType damagedTypes && Recipient.objectOf damaged /= dealerId
          DamagedParty.Candidate ->
            (Maybe.isJust (playerIdentity view) && Recipient.playerOf damaged == playerIdentity view)
              || (Maybe.isJust (identity view) && Recipient.objectOf damaged == identity view)
        hit dealerId (damaged, dealtKind, damagedTypes) = toParty dealerId damaged damagedTypes && Foldable.all (== dealtKind) wanted
        dealtBy (dealerId, thisTurn, allEarlier) = case window of
          Lookback.ThisTurn -> Foldable.any (\(damaged, dealtKind, damagedTypes, _) -> hit dealerId (damaged, dealtKind, damagedTypes)) thisTurn
          Lookback.ThisCombat -> Foldable.any (\(damaged, dealtKind, damagedTypes, thisCombat) -> thisCombat && hit dealerId (damaged, dealtKind, damagedTypes)) thisTurn
          Lookback.AsThisObject -> Foldable.any (\(damaged, dealtKind, damagedTypes, _) -> hit dealerId (damaged, dealtKind, damagedTypes)) thisTurn || Foldable.any (hit dealerId) allEarlier
     in case dealer of
          Actor.Candidate -> dealtBy (identity view, dealtDamageTo view, dealtDamageEarlier view)
          Actor.Source -> dealtBy (source context, sourceDealtDamage context, sourceDealtDamageEarlier context)
          -- Vacuously TRUE for a slot the context has no key for: CR 601.2c's
          -- offer before the sibling is chosen, which
          -- Parun.Engine.Target.selectionLegal's joint check narrows.
          Actor.InSlot slot -> maybe True (Foldable.any (\(oid, thisTurn, allEarlier) -> dealtBy (Just oid, thisTurn, allEarlier))) (Map.lookup slot (slotDealtDamage context))
  -- CR 400.7 / 608.2i: a permanent that left and came back is a new object
  -- whose entry this is; one that phased in or turned face up made no entry at
  -- all (CR 702.26d, CR 708.8). SinceOwnLastTurn's "your" is the perspective's,
  -- as is `under`'s relation (CR 110.2), so each is False with none. The codec
  -- admits `under` only beside an entry to the battlefield this turn, and
  -- `discarded` (CR 701.9a) only beside an arrival in the graveyard this turn.
  Filter.EnteredThisTurn (EnteredZone.MkEnteredZone to from window under discarded) ->
    let arrival = case window of
          EntryWindow.ThisTurn -> arrivalThisTurn view
          EntryWindow.SinceOwnLastTurn -> perspective context >>= \you -> Map.lookup you (arrivalSinceOwnLastTurn view)
          EntryWindow.ThisCombat -> arrivalThisCombat view
        enteredUnder relation = case (perspective context, enteredUnderThisTurn view) of
          (Just you, Just player) -> relationHolds context relation you player
          _ -> False
     in case arrival of
          Just moved -> MovedBetween.to moved == to && (Set.null from || Set.member (MovedBetween.from moved) from) && Foldable.all enteredUnder under && (not discarded || discardedThisTurn view)
          Nothing -> False
  -- CR 122.6 / 122.6a: see countersMoved.
  Filter.CountersMovedThisTurn motion kind -> countersMoved context motion kind view > 0
  -- CR 702.122c / 702.110b. A Candidate actor: the candidate's own field says
  -- what it acted on, and the SOURCE which one the card's "it" names. A Source
  -- actor: the context says what the source acted on, and the candidate's
  -- identity is the object asked about (data/scenarios/crew's Balthier and Fran
  -- scenarios; the exploit, the Silumgar Scavenger scenarios).
  Filter.ActedOnThisTurn (ActedOn.MkActedOn action actor) -> case actor of
    Actor.Candidate -> case source context of
      Just src -> Set.member (action, src) (actedOnThisTurn view)
      Nothing -> False
    Actor.Source -> Maybe.isJust (source context) && maybe False (\x -> Set.member (action, x) (sourceActedOn context)) (identity view)
    -- Unprinted: an actor naming a slot. Parun.FilterPositionLintSpec's "CR
    -- 702.122c no card names a slot as the actor" keeps it out of card data.
    Actor.InSlot _ -> False
  -- CR 702.51c: the candidate's own field says which spells it convoked and
  -- which permanents those became.
  Filter.ConvokedSourceThisTurn -> case source context of
    Just src -> Set.member src (convokedThisTurn view)
    Nothing -> False
  -- CR 602.2b / 702.171c: what the candidate was tapped to pay for, over any of
  -- the source's abilities, or with Just one keyword's. With a slot, asked of
  -- what it holds instead.
  Filter.TappedToPaySourceThisTurn paying named ->
    let holders = maybe (foldMap Set.singleton (source context)) (\slot -> Map.findWithDefault Set.empty slot (slotObjects context)) named
     in Foldable.any (\(paidFor, keyword) -> Set.member paidFor holders && maybe True ((== keyword) . Just) paying) (tappedToPayThisTurn view)
  -- CR 302.6: not a look-back over the log: the engine keeps the answer as
  -- Object.sickness, written as the turn begins and cleared whenever control
  -- moves.
  Filter.ControlledSinceTurnBegan -> controlledSinceTurnBegan view
  -- CR 701.3a: a live read of the host's own projection, never a stamp: an Aura
  -- whose host stops being a creature stops matching before CR 704.5m buries
  -- it.
  --
  -- The nest is matched in the SAME context, so CR 109.5's "you" is the
  -- ability's controller rather than the host's. `And []` nests to "attached to
  -- a permanent" (CR 110.1), because the field is Just only for a host on the
  -- battlefield.
  Filter.AttachedTo f -> maybe False (\host -> matches context host f) (attachedToView view)
  Filter.BeforeMove f -> maybe False (\before -> matches context before f) (beforeMoveView view)
  -- CR 303.4b / 301.5a: EXISTENTIAL: one Aura makes a creature enchanted,
  -- whatever else is attached. Matched in the SAME context, so "you" is the
  -- ability's controller (CR 109.5).
  Filter.HasAttached f -> Foldable.any (\attacher -> matches context attacher f) (attachedViews view)
  -- CR 701.3a / 301.5a: the candidate's HOST against the anchored object. A
  -- live read of Object.attachedTo, so an Equipment unequipped by CR 704.5n
  -- stops matching at once, but in a count, which seats the attachers of a
  -- departed host on it again (Count.lastAttached).
  Filter.IsAttachedTo anchor -> case (attachedTo view, attachedAnchored anchor) of
    (Just host, Just anchored) -> anchored context host
    _ -> False
  -- CR 613.4c: the object the surrounding quantity is aimed at. False where no
  -- quantity aims the match.
  Filter.IsEvaluated -> case (identity view, evaluated context) of
    (Just candidate, Just aimed) -> candidate == aimed
    _ -> False
  -- CR 303.4b: the source's host against the candidate. The caller re-reads
  -- Object.attachedTo on every match, so an Aura that has moved names its new
  -- host at once; one that has left names the host it had as it left (CR
  -- 608.2h). False where the source is attached to nothing or to a player, and
  -- where the position does not supply the field.
  Filter.IsHostOfSource -> case (identity view, sourceAttachedTo context) of
    (Just oid, Just host) -> oid == host
    _ -> False
  Filter.LinkedToSource link -> maybe False (\x -> Set.member x (sourceLinked context link)) (identity view)
  Filter.CounterLinkedToSource moved -> maybe False (Set.member moved . (\oid -> Map.findWithDefault Set.empty oid (sourceCountered context))) (identity view)
  -- CR 702.16p's moment is not in any view; Parun.Engine.Keyword.grantedBy
  -- bakes the atom out of the one position that asks it.
  Filter.AttachedNoLaterThanSource -> False
  -- CR 701.3a: computed by the caller that knows what is moving. False outside
  -- an attach.
  Filter.CanHostSubject -> canHostSubject view
  -- CR 701.3a from the candidate's side, computed by the caller that knows
  -- which host the instruction fixed. False outside a search.
  Filter.CanAttachToSubject -> canAttachToSubject view
  -- CR 608.2d, computed by Resolve.Common.asEntrant. Vacuously False elsewhere.
  Filter.CanEnterBattlefield -> canEnterBattlefield view
  -- CR 205.2a read of the attach SUBJECT's host rather than of the candidate,
  -- filled by the caller that knows what is moving. Empty outside an attach.
  Filter.HostOfSubjectHasCardType cardType -> Set.member cardType (subjectHostCardTypes context)
  -- CR 111.6, off Object.source, never a stamp on the candidate: CR 731.2d can
  -- change the answer as a permanent merges.
  Filter.IsToken -> token view
  -- CR 108.2, off Object.source: a CR 707.12 copy cast from exile is a spell
  -- and no card (CR 707.10).
  Filter.IsCard -> isCard view
  -- CR 903.3's designation, read off the owner's deck: made before the game
  -- begins (CR 702.124a), so immutable.
  Filter.IsCommander -> commander view
  Filter.IsUnCard -> unCard view
  -- CR 113.3b against rule 113.3c, read off Object.source, which no layer
  -- rewrites.
  Filter.IsActivatedAbility criteria -> Foldable.any (abilityMeets criteria) (activatedAbility view)
  -- CR 113.1c: either of CR 113.3's kinds, read off Object.source.
  Filter.IsAbility -> ability view
  -- CR 114.5, read off Object.source.
  Filter.IsEmblem -> emblem view
  -- CR 113.7: the nest is matched against the SOURCE's view in the same
  -- context. False where the candidate is no ability on the stack.
  Filter.FromSource f -> maybe False (\src -> matches context src f) (abilitySource view)
  Filter.IsTapped -> tapped view
  -- CR 110.5 / 708.4, a status a face-down spell carries too.
  Filter.IsFaceDown -> faceDown view
  -- CR 708.12: the nest is matched against the PRINTED CARD's view in the SAME
  -- context, so CR 109.5's "you" stays the ability's controller.
  Filter.RepresentedByCard side f -> maybe False (\card -> matches context card f) (Map.lookup side (representedCard view))
  -- CR 406.3, which is NOT IsFaceDown's status: CR 110.5d says the two have no
  -- correlation.
  Filter.IsExiledFaceDown -> exiledFaceDown view
  Filter.HasExileMark mark -> Set.member mark (exileMarks view)
  -- CR 701.27h, both exclusions inside the field.
  Filter.Transformed -> transformed view
  Filter.IsDoubleFaced -> doubleFaced view
  Filter.IsCombined -> combined view
  Filter.Printed fact -> printedAs fact view
  Filter.CreatesToken wanted -> Foldable.any (\created -> Foldable.all (\f -> Foldable.any (\card -> matches context card f) created) wanted) (createdTokens view)
  -- CR 602.1 with CR 605.1a's classification, applied by the builder that holds
  -- the abilities. A live read: a land Humility has stripped stops matching at
  -- once, and CR 702.29b's and CR 702.77b's abilities are in the list.
  Filter.HasActivatedAbility kind costs -> Foldable.any (\(k, cost) -> Foldable.all (== k) kind && reachesCost costs cost) (activatedAbilityCosts view)
  -- CR 113.1a, applied by the builder that holds the abilities.
  Filter.HasAbility trait -> hasAbility view trait
  -- CR 400.1 off Object.zone, a live read, so it answers CR 601.2's "from where
  -- it is" at a cast gate, which runs before CR 601.2a's move to the stack.
  Filter.IsInZone z -> zone view == Just z
  -- CR 601.2a off Object.castFrom, a STAMP rather than a live read: it answers
  -- the same way for as long as the spell is on the stack, which is what lets
  -- CR 601.2f price it.
  Filter.WasCastFrom from -> maybe (Maybe.isJust (castFrom view)) (\z -> castFrom view == Just (CastOrigin.FromZone z)) from
  -- CR 601.2h off Object.manaSpent, a STAMP written once the payment settled.
  -- False for a player and for everything nothing was ever paid for.
  Filter.TagWasSpent tag -> Map.member tag (manaSpentTagColors view)
  -- CR 601.2b either way: an optional additional cost declared, or the
  -- alternative cost the candidate was cast for.
  Filter.Paid designator -> Keyword.timesPaid Acquisition.Own designator (paidCosts view) > 0 || Foldable.any (Keyword.designatesCast designator) (castUsing view)
  -- CR 400.7: a stamp written as the object arrived, read off LastKnown once it
  -- has left.
  Filter.EnteredUsing designator -> Foldable.any (Keyword.designates designator) (enteredUsing view)
  Filter.IsPrototyped -> prototyped view
  Filter.IsPreparedSpell -> preparedSpell view
  Filter.IsModal -> Maybe.isJust (modesChosen view)
  Filter.WouldCounterSpell -> countersSpell view
  Filter.HasInsetFrame layout -> Set.member layout (insetFrames view)
  -- CR 701.54e's designation conjunct, asked of the perspective (CR 109.5). A
  -- live read of Object.ringBearerFor, never a stamp: CR 701.54a ends the
  -- designation when another creature takes it.
  Filter.IsRingBearer -> case (ringBearerFor view, perspective context) of
    (Just designated, Just you) -> designated == you
    _ -> False
  -- CR 702.95b, off Object.paired, a STORED record: what CR 702.95e ends the
  -- pairing for is swept by Parun.Engine.Soulbond.endWhenBroken after every
  -- action of a resolution and before any player could receive priority, so no
  -- instruction reads a row an earlier one ended. A trigger's sample carries
  -- the pairing the event left (Projection.standingAt).
  Filter.IsPaired -> Maybe.isJust (paired view)
  Filter.IsHaunted -> haunted view
  -- CR 702.95b: the candidate's own partner against the anchor. Both creatures
  -- carry the record, so this answers from either side.
  Filter.IsPairedWith anchor -> case (paired view, objectAnchored anchor) of
    (Just pairing, Just anchored) -> anchored context (Pairing.partner pairing)
    _ -> False
  -- CR 509.1g: the anchored object is among the candidate's blockers
  -- (Attacker), or among the attackers the candidate blocks (Blocker).
  --
  -- Source Attacker also asks the source's side (sourceBlocked): CR 506.4
  -- prunes a departed blocker from the candidate's set, and CR 608.2b / 608.2h
  -- read the source as it last existed. A departed attacker's key stays, so
  -- Blocker needs no such fallback
  -- (steadfast-armasaur-killed-in-response-still-hits-the-creature-it-blocked,
  -- greater-werewolf-killed-in-response-still-weakens-the-creature-it-blocked).
  Filter.IsBlockPartnerOf anchor role ->
    let anchoredAmong ids = maybe False (\anchored -> Foldable.any (anchored context) ids) (objectAnchored anchor)
     in case role of
          BlockRole.Attacker -> anchoredAmong (blockers view) || (anchor == Anchor.Source && maybe False (\x -> Set.member x (sourceBlocked context)) (identity view))
          BlockRole.Blocker -> anchoredAmong (blocked view)
  -- CR 702.22c: the source's bandmates, which already exclude the source itself
  -- and any creature removed from combat (CR 702.22f). Asked from the source's
  -- side alone, so a departed source answers through last known information (CR
  -- 608.2h).
  Filter.BandmateOfSource -> maybe False (\x -> Set.member x (sourceBandmates context)) (identity view)
  -- A live read, so a rule ending a designation early (CR 702.171b's saddled)
  -- is picked up. NOT the menace or the can't-block CR 701.60c hangs off
  -- `Suspected`: a permanent can have either from somewhere else.
  Filter.HasDesignation d -> Set.member d (designations view)
  -- The side is the source's own: another Problematic Volcano's don't matter
  -- (its ruling).
  Filter.OnSideOfSource side -> (source context >>= \x -> Map.lookup x (sides view)) == Just side
  -- CR 122.1: the candidate's count of the kind, by Measures' comparison
  -- (relatesTo).
  Filter.HasCounters comparison operand kind -> relatesTo context view comparison operand (countersOf kind view)
  -- CR 122.1. `any (> 0)` and NOT `not (Map.null ...)`: a key standing at zero
  -- is a permanent with no counters. Nothing in the engine writes such a key
  -- today, so that half is a regression fence (Parun.FilterSpec).
  Filter.HasCountersOfAnyKind -> Foldable.any (> 0) (Map.elems (counters view))
  -- CR 123.6-123.9: read off the object, never a projection (CR 123.1).
  Filter.HasSticker kind -> Foldable.any ((== kind) . stickerKindOf) (stickers view)
  -- CR 123.4.
  Filter.Stickered -> not (Foldable.null (stickers view))
  Filter.And fs -> Foldable.all (matches context view) fs
  Filter.Or fs -> Foldable.any (matches context view) fs
  Filter.Not f -> not (matches context view f)
  Filter.Unwritten f -> matches context view f

-- | CR 608.2i: the player a turn window relative to a player is relative to
-- (Parun.Engine.Game.turnLog): the perspective for SinceOwnLastTurn's "your",
-- the fold member a quantity is read for (`recipient`) for TheirLastTurn's
-- "their", and nobody for a window relative to no player.
windowPlayer :: WhichTurn.WhichTurn -> Context -> Maybe PlayerId.PlayerId
windowPlayer which context = case which of
  WhichTurn.ThisTurn -> Nothing
  WhichTurn.LastTurn -> Nothing
  WhichTurn.SinceOwnLastTurn -> perspective context
  WhichTurn.TheirLastTurn -> recipient context
  WhichTurn.ThisGame -> Nothing

-- | The players the Context hands a role: its active players (CR 102.1 /
-- 805.4a), its defending players (CR 506.2 / 508.5) or a designation's holder
-- (CR 726.3 / 727.3).
roleHolders :: Context -> PlayerRole.PlayerRole -> [PlayerId.PlayerId]
roleHolders context role = case role of
  PlayerRole.Active -> activePlayers context
  PlayerRole.Defending -> defendingPlayers context
  PlayerRole.Holding designation -> Maybe.maybeToList (designee context designation)

-- Parun.Types.ActivationCriteria asked of an ability's facts, on the stack,
-- past or in progress. A name is compared as written (Binding.asWritten), so a
-- lent ability counting its own activations finds them, unless the criterion
-- was itself renamed for a lender (Parun.Engine.Projection.lentCostRow), when
-- it means that ability alone. EveryCost reaches every ability whatever its
-- facts list, so a decoded event's facts without it still meet the default.
abilityMeets :: ActivationCriteria.ActivationCriteria Keyword.Type.Keyword -> AbilityFacts.AbilityFacts -> Bool
abilityMeets criteria facts =
  maybe True (\g -> Foldable.any (Keyword.designates g) (AbilityFacts.keyword facts)) (ActivationCriteria.grantedBy criteria)
    && maybe True (\wanted -> Just wanted == (if Binding.isAcquired wanted then id else Binding.asWritten) (AbilityFacts.name facts)) (ActivationCriteria.whichAbility criteria)
    && maybe True (== AbilityFacts.kind facts) (ActivationCriteria.whichKind criteria)
    && maybe True (== AbilityFacts.loyalty facts) (ActivationCriteria.whichLoyalty criteria)
    && (ActivationCriteria.whichCost criteria == ProhibitedCost.EveryCost || Set.member (ActivationCriteria.whichCost criteria) (AbilityFacts.costs facts))

-- | CR 602.1b: whether a cost modifier with these criteria is an instruction
-- of the one ability they name, part of that ability, rather than an ability of
-- its source.
ofThisAbility :: ActivationCriteria.ActivationCriteria keyword -> Bool
ofThisAbility criteria = ActivationCriteria.thisAbility criteria || Maybe.isJust (ActivationCriteria.whichAbility criteria)

-- | CR 123.6-123.9: a sticker's kind, from what it says.
stickerKindOf :: StickerContent.StickerContent -> StickerKind.StickerKind
stickerKindOf content = case content of
  StickerContent.Name _ -> StickerKind.Name
  StickerContent.Ability _ -> StickerKind.Ability
  StickerContent.PowerToughness _ -> StickerKind.PowerToughness
  StickerContent.Art -> StickerKind.Art

-- bakeBound over every Filter a cost names, for a slot the cost is read under
-- only once a grant fills it (Parun.Engine.Binding.grantingPermanent).
bakeCost :: SlotName.SlotName -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
bakeCost slot object =
  Identity.runIdentity
    . Children.costChildren
      Children.costLeaves
        { Children.costFilter = Identity.Identity . bakeBound Map.empty (Map.singleton slot (Set.singleton object)) Map.empty (const Nothing)
        }

-- CR 603.2: replace every HeldByBound atom whose slot this environment names
-- with its baked HeldByPlayer (an OfBoundPlayer with its OfSpecificPlayer),
-- every IsBound atom whose slot `objects` names with the objects it holds, and
-- every ControllerRelatesToBound atom whose slot `controllers` names with the
-- players its relation admits. The sites that judge a target slot (CR 603.3d,
-- CR 608.2b) hold the trigger's bindings and substitute before the match.
--
-- A HeldByBound is LEFT STANDING when the slot names no one player: `matches`
-- reads it as False, so a slot nothing bound admits no candidate.
--
-- Every nest is descended into: a slot named inside one must be baked before
-- the match or it can never be answered. A Measures or HasCounters atom's
-- operand that `measures` answers becomes that literal (CR 608.2h), so a stored
-- prohibition keeps CR 601.3a's lookahead bounded by literals
-- (manaValueThresholds) and a stored class keeps the number its slot died
-- holding (boundOperand). IsControllerOfBound's and HoldsBoundAtLeast's slots
-- hold objects, answered by Parun.Engine.Count.bakePerspective.
--
-- NO DESCENT INTO A KEYWORD, unlike WordSwap.rewrite: HasKeyword compares its
-- keyword against the PROJECTION's keyword map as written, so baking a player
-- into a Filter one carries would produce a key the projection can never hold.
bakeBound :: Map.Map SlotName.SlotName PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set ObjectId.ObjectId) -> Map.Map SlotName.SlotName (PlayerRelation.PlayerRelation -> Set.Set PlayerId.PlayerId) -> (Operand.Operand -> Maybe Integer) -> Filter.Filter Keyword.Type.Keyword -> Filter.Filter Keyword.Type.Keyword
bakeBound players objects controllers measures predicate = case predicate of
  Filter.HeldByBound holder slot -> maybe predicate (Filter.HeldByPlayer holder) (Map.lookup slot players)
  Filter.OfBoundPlayer slot -> maybe predicate Filter.OfSpecificPlayer (Map.lookup slot players)
  Filter.IsPlayer (ControllerRelation.InSlot slot) -> maybe predicate (Filter.IsPlayer . ControllerRelation.Among . Set.singleton) (Map.lookup slot players)
  -- The objects the slot holds, named outright, so a class stored past the
  -- resolution still knows them.
  Filter.IsBound slot -> maybe predicate (Filter.Or . fmap Filter.IsObject . Set.toList) (Map.lookup slot objects)
  -- CR 608.2h: the players standing in the relation to the controllers the
  -- slot's objects had as the resolution read them. Left standing where the map
  -- has no key, which is CR 601.2c's offer before the sibling target is chosen.
  -- A host hop is left standing too: the host is read live as the ability
  -- resolves.
  Filter.ControllerRelatesToBound relation Hop.Itself slot -> maybe predicate (\related -> Filter.Or (fmap (Filter.HeldByPlayer Holder.Controller) (Set.toList (related relation)))) (Map.lookup slot controllers)
  Filter.Measures m
    | Just n <- measures (Measures.operand m) ->
        Filter.Measures m {Measures.operand = Operand.Literal n}
  Filter.HasCounters comparison operand kind
    | Just n <- measures operand ->
        Filter.HasCounters comparison (Operand.Literal n) kind
  _ -> Identity.runIdentity (Children.filterChildren (Children.descending (Identity.Identity . bakeBound players objects controllers measures)) predicate)

-- CR 109.5: every HeldBy relation named outright, as the players `related`
-- answers for it, so a class stored past its resolution keeps the "you" it was
-- read for. bakeBound's descent, and its reason for not entering a keyword.
bakeRelations :: (PlayerRelation.PlayerRelation -> [PlayerId.PlayerId]) -> Filter.Filter Keyword.Type.Keyword -> Filter.Filter Keyword.Type.Keyword
bakeRelations related predicate = case predicate of
  Filter.HeldBy holder (ControllerRelation.Related relation) -> Filter.Or (fmap (Filter.HeldByPlayer holder) (related relation))
  -- CR 303.4b: the enchanted player is the source's, not the perspective's, so
  -- it is read where the stored class is matched.
  Filter.HeldBy _ _ -> predicate
  -- CR 109.5 reframed: the nest's "you" is the perspective's player, not the
  -- one `related` reads from.
  Filter.FromPerspective _ _ -> predicate
  _ -> Identity.runIdentity (Children.filterChildren (Children.descending (Identity.Identity . bakeRelations related)) predicate)

-- CR 608.2h: every HasChosenColor and HasChosenSubtype named outright as the
-- colours and subtypes the context's source chose, so a class stored past its
-- resolution keeps what was chosen as it resolved. The empty Or where nothing
-- was. Not descended into a keyword, for bakeBound's reason.
--
-- Unprinted: an anchored HasChosenColor in a stored class, which no Filter atom
-- could bake it to, a HasChosenCardType or a HasChosenPrinted there, or a
-- HasChosenSubtype CandidateOwner; each is left reading the source.
bakeChosen :: Context -> Filter.Filter Keyword.Type.Keyword -> Filter.Filter Keyword.Type.Keyword
bakeChosen context predicate = case predicate of
  Filter.HasChosenColor Nothing -> Filter.Or (fmap Filter.HasColor (Set.toList (sourceChosenColors context)))
  Filter.HasChosenSubtype ChoiceReading.CandidateOwner -> predicate
  Filter.HasChosenSubtype reading -> Filter.Or (fmap Filter.HasSubtype (foldMap (ChoiceOrdinal.chosenBy reading (const False)) (sourceChosenSubtype context)))
  _ -> Identity.runIdentity (Children.filterChildren (Children.descending (Identity.Identity . bakeChosen context)) predicate)

-- CR 601.2h / 609.7b: every Shares Color SpentMana named outright as the
-- colours `spent` holds, so a shield rechecking its source after the resolution
-- that paid for it has ended still compares against that payment. The empty Or
-- where the mana was colourless. bakeBound's descent, and its reason for not
-- entering a keyword.
bakeSpentColors :: Set.Set Color.Color -> Filter.Filter Keyword.Type.Keyword -> Filter.Filter Keyword.Type.Keyword
bakeSpentColors spent predicate = case predicate of
  Filter.Shares Trait.Color Anchor.SpentMana -> Filter.Or (fmap Filter.HasColor (Set.toList spent))
  _ -> Identity.runIdentity (Children.filterChildren (Children.descending (Identity.Identity . bakeSpentColors spent)) predicate)

-- CR 305.6: every ProducesColorOf whose slot `produced` binds named outright, as
-- the land types adding one of those colours, so a reference pick
-- (Prompt.ReferenceCards), matched with no slot bound, reads it: the atom's own
-- reading, conjunct for conjunct. Left standing where the map does not bind the
-- slot. bakeBound's descent, and its reason for not entering a keyword.
bakeProducedColors :: Map.Map SlotName.SlotName (Set.Set Color.Color) -> Filter.Filter Keyword.Type.Keyword -> Filter.Filter Keyword.Type.Keyword
bakeProducedColors produced predicate = case predicate of
  Filter.ProducesColorOf slot ->
    let landTypes cs = do
          t <- Subtype.everyListed
          Just (ManaType.Colored c) <- [Subtype.Engine.subtypeMana t]
          Monad.guard (Set.member c cs)
          pure (Filter.HasSubtype t)
     in maybe predicate (\cs -> Filter.And [Filter.HasCardType CardType.Land, Filter.Or (landTypes cs)]) (Map.lookup slot produced)
  _ -> Identity.runIdentity (Children.filterChildren (Children.descending (Identity.Identity . bakeProducedColors produced)) predicate)

-- The mana-value LITERALS a Filter compares against, at any depth.
--
-- This BOUNDS the sample of X values CR 601.3a's lookahead tries
-- (Parun.Engine.PlayerEffect.prohibitsCasting): above every literal returned
-- here a filter in that position can distinguish only parity (MeasureParity),
-- so a sample running two past the greatest literal has seen every verdict.
-- Comparisons against other operands do not widen it; see the Measures arm
-- below.
--
-- Exhaustive, not over Parun.Engine.Children: an atom reading the mana value
-- some other way -- a multiple-of-three test -- would break that argument, so
-- it must break this build.
manaValueThresholds :: Filter.Filter keyword -> [Integer]
manaValueThresholds predicate = case predicate of
  Filter.Measures m -> case Measures.operand m of
    Operand.Literal n -> case Measures.measure m of
      Measure.ManaValue -> [n]
      Measure.ColorCount -> []
      Measure.NameCount -> []
      Measure.CreatureTypeCount -> []
      Measure.CardTypeCount -> []
      Measure.Loyalty -> []
      Measure.MarkedDamage -> []
      Measure.UnlockedDoors -> []
      Measure.LockedDoors -> []
      Measure.AlphabeticalPlace -> []
      Measure.ModesChosen -> []
      Measure.TargetCount -> []
      Measure.ActivatedAbilityCount -> []
      Measure.TotalKeywordValue _ -> []
      Measure.CastOrdinal -> []
      Measure.NameWords -> []
      Measure.ReleaseCount -> []
      Measure.CollectorNumber -> []
      Measure.ReleaseYear -> []
      Measure.CapitalLetterCount -> []
      Measure.NamedAbilityCount -> []
      Measure.Power -> []
      Measure.Toughness -> []
      Measure.TotalPowerAndToughness -> []
      Measure.TotalToughnessAndManaValue -> []
      Measure.BasePower -> []
      Measure.BaseToughness -> []
      Measure.PrintedPower -> []
      Measure.PrintedToughness -> []
    -- Position is what keeps the caller's argument whole:
    -- Parun.FilterPositionLintSpec's CR 601.3a lint keeps every read of the
    -- candidate's mana value through any other operand, on either side, out of
    -- a player ability's prohibition filter, but for the shapes it exempts as
    -- needing no threshold.
    Operand.OfSource _ -> []
    Operand.OfSourceCounters _ -> []
    Operand.Own _ -> []
    Operand.OfBound _ -> []
    Operand.AmountInSlot _ -> []
    Operand.EnclosingAmount -> []
    Operand.OfEachOtherCandidate _ -> []
    Operand.Yours _ -> []
    Operand.ChosenNumber -> []
    Operand.ChosenYear -> []
  Filter.And fs -> Foldable.concatMap manaValueThresholds fs
  Filter.Or fs -> Foldable.concatMap manaValueThresholds fs
  Filter.Not f -> manaValueThresholds f
  Filter.Unwritten f -> manaValueThresholds f
  -- OVER-reports: the literals inside bound the mana value of the permanents
  -- being counted, never the candidate's own. That only widens CR 601.3a's
  -- sample, the safe direction.
  Filter.Controls _ f -> manaValueThresholds f
  -- NO literal: a mana value's parity is what the sample's
  -- two-past-the-greatest tail is for.
  Filter.MeasureParity {} -> []
  Filter.ManaCostRepeatsSymbol -> []
  Filter.ManaCostHasSymbol _ -> []
  Filter.HasNumeral _ -> []
  Filter.HasManaCost _ -> []
  Filter.HasCardType _ -> []
  Filter.HasSupertype _ -> []
  Filter.HasColor _ -> []
  Filter.Shares _ anchor -> foldMap manaValueThresholds (anchorFilter anchor)
  Filter.HasSubtype _ -> []
  Filter.ProducesColorOf _ -> []
  Filter.CouldProduceTypeOf _ -> []
  Filter.HasName _ -> []
  Filter.NameContains {} -> []
  Filter.TextHasWord _ -> []
  Filter.NameAlliterates -> []
  Filter.NameHasChosenLetter _ -> []
  Filter.NameBeginsWithAny _ -> []
  Filter.HasNameOriginallyPrintedIn _ -> []
  Filter.HasKeyword _ -> []
  Filter.HasKeywordFamily _ -> []
  Filter.HasNamedAbility _ -> []
  Filter.HasEnchant _ -> []
  Filter.HasProtectionFrom _ -> []
  Filter.ControllerIs _ -> []
  Filter.HeldBy _ _ -> []
  Filter.ControlledByRole _ -> []
  Filter.HeldByBound _ _ -> []
  Filter.HeldByPlayer _ _ -> []
  Filter.HeldByRecipient _ -> []
  Filter.HeldByMatching _ f -> manaValueThresholds f
  Filter.IsSource -> []
  Filter.BecameSource -> []
  Filter.PaidWithManaFromSource -> []
  Filter.IsObject _ -> []
  Filter.TargetsSource -> []
  -- OVER-reports, as Controls does: the nest describes another object.
  Filter.TargetsOnlyOne f -> manaValueThresholds f
  Filter.TargetsMatching f -> manaValueThresholds f
  Filter.TargetedBy f -> manaValueThresholds f
  Filter.WouldDestroy f -> manaValueThresholds f
  Filter.TargetsPlayer _ -> []
  Filter.IsBound _ -> []
  Filter.AmountBound _ -> []
  Filter.IsTarget -> []
  Filter.CouldBeTargetedBy _ -> []
  Filter.ControllerRelatesToBound {} -> []
  Filter.HasChosenName {} -> []
  Filter.HasChosenColor anchor -> foldMap manaValueThresholds (anchorFilter =<< anchor)
  Filter.Noted _ -> []
  Filter.HasChosenSubtype _ -> []
  Filter.HasChosenCardType _ -> []
  Filter.HasChosenPrinted _ -> []
  Filter.IsExiledWithSource _ -> []
  Filter.IsLastExiledWithSource -> []
  Filter.IsChosenObject -> []
  Filter.OfChosenPlayer -> []
  Filter.NameStartsLikeCarrierSticker -> []
  Filter.OfRelatedPlayer _ -> []
  Filter.OfSpecificPlayer _ -> []
  Filter.OfBoundPlayer _ -> []
  Filter.IsPlayer _ -> []
  Filter.IsPlayerInRole _ -> []
  Filter.IsControllerOfBound _ -> []
  -- The margin bounds a COUNT OF CARDS in a zone, not a mana value.
  Filter.CardsInZone _ _ f -> manaValueThresholds f
  Filter.HasLife _ -> []
  Filter.HasPlayerCounters {} -> []
  Filter.FromPerspective _ f -> manaValueThresholds f
  Filter.HoldsBoundAtLeast held -> manaValueThresholds (HoldsBound.filter held)
  Filter.TappedForManaThisTurn f -> manaValueThresholds f
  Filter.IsAttackedBy f -> manaValueThresholds f
  Filter.IsAttacking _ -> []
  Filter.IsAttackingPlayer _ -> []
  Filter.IsAttackingPlaneswalker _ -> []
  Filter.IsAttackingBattle _ _ -> []
  Filter.IsBlocking f -> foldMap manaValueThresholds f
  Filter.HasBlockStatus _ -> []
  Filter.DeclaredThisTurn _ role -> foldMap manaValueThresholds (blockPartner role)
  Filter.CouldAttackThisTurn -> []
  Filter.DeclaredAttackerThisCombat -> []
  Filter.DeclaredAttackedThisCombat _ -> []
  Filter.DeclaredBlockerThisCombat -> []
  Filter.HadToAttackThisCombat -> []
  Filter.IsGoaded -> []
  Filter.LeftLibraryThisTurn _ -> []
  Filter.CantPayKeywordCost _ -> []
  Filter.DealtDamageThisTurn _ by _ _ _ -> foldMap manaValueThresholds by
  Filter.LostLifeThisTurn -> []
  Filter.ActivatedThisTurn -> []
  Filter.ActedThisTurn _ -> []
  Filter.DealtDamageTo _ -> []
  Filter.EnteredThisTurn _ -> []
  Filter.CountersMovedThisTurn _ _ -> []
  Filter.ActedOnThisTurn _ -> []
  Filter.ConvokedSourceThisTurn -> []
  Filter.TappedToPaySourceThisTurn _ _ -> []
  Filter.ControlledSinceTurnBegan -> []
  Filter.AttackedInControllersLastTurn -> []
  -- OVER-reports, as Controls does: the HOST's mana value.
  Filter.AttachedTo f -> manaValueThresholds f
  Filter.BeforeMove f -> manaValueThresholds f
  -- OVER-reports, as Controls does: the represented CARD's mana value.
  Filter.RepresentedByCard _ f -> manaValueThresholds f
  -- OVER-reports, as Controls does: an ATTACHER's mana value.
  Filter.HasAttached f -> manaValueThresholds f
  Filter.IsAttachedTo anchor -> foldMap manaValueThresholds (anchorFilter anchor)
  Filter.IsEvaluated -> []
  Filter.IsHostOfSource -> []
  Filter.LinkedToSource _ -> []
  Filter.CounterLinkedToSource _ -> []
  Filter.AttachedNoLaterThanSource -> []
  Filter.CanHostSubject -> []
  Filter.CanAttachToSubject -> []
  Filter.CanEnterBattlefield -> []
  Filter.HostOfSubjectHasCardType _ -> []
  Filter.IsCommander -> []
  Filter.IsUnCard -> []
  Filter.IsToken -> []
  Filter.IsCard -> []
  Filter.IsActivatedAbility _ -> []
  Filter.IsAbility -> []
  Filter.IsEmblem -> []
  Filter.FromSource f -> manaValueThresholds f
  Filter.IsTapped -> []
  Filter.IsFaceDown -> []
  Filter.IsExiledFaceDown -> []
  Filter.HasExileMark _ -> []
  Filter.Transformed -> []
  Filter.IsDoubleFaced -> []
  Filter.IsCombined -> []
  Filter.Printed _ -> []
  -- The nest bounds the token's mana value, not the candidate's.
  Filter.CreatesToken _ -> []
  Filter.IsRingBearer -> []
  Filter.IsPaired -> []
  Filter.IsHaunted -> []
  Filter.IsPairedWith anchor -> foldMap manaValueThresholds (anchorFilter anchor)
  Filter.IsBlockPartnerOf anchor _ -> foldMap manaValueThresholds (anchorFilter anchor)
  Filter.BandmateOfSource -> []
  Filter.HasDesignation _ -> []
  Filter.OnSideOfSource _ -> []
  Filter.HasCounters {} -> []
  Filter.HasCountersOfAnyKind -> []
  Filter.HasSticker _ -> []
  Filter.Stickered -> []
  Filter.HasActivatedAbility _ _ -> []
  Filter.HasAbility _ -> []
  Filter.IsInZone _ -> []
  Filter.WasCastFrom _ -> []
  Filter.TagWasSpent _ -> []
  Filter.Paid _ -> []
  Filter.EnteredUsing _ -> []
  Filter.IsPrototyped -> []
  Filter.IsPreparedSpell -> []
  Filter.IsModal -> []
  Filter.WouldCounterSpell -> []
  Filter.HasInsetFrame _ -> []

-- The predicate with any of these card types admitted where it asks for one of
-- them, the rest of it standing. A denied type ("noncreature") asks for
-- nothing, and a type inside an atom describes some other object, so neither
-- is widened.
interchanging :: Set.Set CardType.CardType -> Filter.Filter keyword -> Filter.Filter keyword
interchanging types predicate = case predicate of
  Filter.HasCardType t | Set.member t types -> Filter.Or (fmap Filter.HasCardType (Set.toAscList types))
  Filter.And fs -> Filter.And (fmap (interchanging types) fs)
  Filter.Or fs -> Filter.Or (fmap (interchanging types) fs)
  Filter.Unwritten f -> Filter.Unwritten (interchanging types f)
  _ -> predicate

-- CR 701.23b vs CR 701.23d: does this predicate state a QUALITY? A search whose
-- filter states one may find fewer cards than it asks for. CR 118.8c's "cards
-- with a stated quality" is the same question.
--
-- Search.upTo ("up to seven cards") is a different question, read beside this
-- answer.
--
-- A quality is stated unless the predicate is TRIVIALLY TRUE, which only `And
-- []` writes. Hence And joins with `any` and Or with `all`. `Or []` and `Not
-- (And [])` match nothing at all, so a search through either finds nothing
-- whichever answer this gives, and True is the safe one.
--
-- Exhaustive, not over Parun.Engine.Children: a new atom's answer should be
-- decided by someone reading it.
statesAQuality :: Filter.Filter keyword -> Bool
statesAQuality predicate = case predicate of
  Filter.And fs -> Foldable.any statesAQuality fs
  Filter.Or fs -> Foldable.all statesAQuality fs
  Filter.Not _ -> True
  Filter.Unwritten f -> statesAQuality f
  -- True whatever the nest says: the atom is a stated quality (CR 701.23b) even
  -- around `And []`.
  Filter.Controls _ _ -> True
  -- A quality whatever the operand, printed, computed or another object's.
  Filter.Measures _ -> True
  Filter.MeasureParity {} -> True
  Filter.ManaCostRepeatsSymbol -> True
  Filter.ManaCostHasSymbol _ -> True
  Filter.HasNumeral _ -> True
  Filter.HasManaCost _ -> True
  Filter.HasCardType _ -> True
  Filter.HasSupertype _ -> True
  Filter.HasColor _ -> True
  Filter.Shares _ _ -> True
  Filter.HasSubtype _ -> True
  Filter.ProducesColorOf _ -> True
  Filter.CouldProduceTypeOf _ -> True
  Filter.HasName _ -> True
  Filter.NameContains {} -> True
  Filter.TextHasWord _ -> True
  Filter.NameAlliterates -> True
  Filter.NameHasChosenLetter _ -> True
  Filter.NameBeginsWithAny _ -> True
  Filter.HasNameOriginallyPrintedIn _ -> True
  Filter.HasKeyword _ -> True
  Filter.HasKeywordFamily _ -> True
  Filter.HasNamedAbility _ -> True
  Filter.HasEnchant _ -> True
  Filter.HasProtectionFrom _ -> True
  Filter.ControllerIs _ -> True
  Filter.HeldBy _ _ -> True
  Filter.ControlledByRole _ -> True
  Filter.HeldByBound _ _ -> True
  Filter.HeldByPlayer _ _ -> True
  Filter.HeldByRecipient _ -> True
  Filter.HeldByMatching _ _ -> True
  Filter.IsSource -> True
  Filter.BecameSource -> True
  Filter.PaidWithManaFromSource -> True
  Filter.IsObject _ -> True
  Filter.TargetsSource -> True
  Filter.TargetsOnlyOne _ -> True
  Filter.TargetsMatching _ -> True
  Filter.TargetedBy _ -> True
  Filter.WouldDestroy _ -> True
  Filter.TargetsPlayer _ -> True
  Filter.IsBound _ -> True
  Filter.AmountBound _ -> False
  Filter.IsTarget -> True
  Filter.CouldBeTargetedBy _ -> True
  Filter.ControllerRelatesToBound {} -> True
  Filter.HasChosenName {} -> True
  Filter.HasChosenColor _ -> True
  Filter.Noted _ -> True
  Filter.HasChosenSubtype _ -> True
  Filter.HasChosenCardType _ -> True
  Filter.HasChosenPrinted _ -> True
  Filter.IsExiledWithSource _ -> True
  Filter.IsLastExiledWithSource -> True
  Filter.IsChosenObject -> True
  -- CR 702.16k's "regardless of that object's characteristic values" excuses
  -- the PROTECTION from reading characteristics; "a card that player owns" is
  -- still a stated quality (CR 701.23b).
  Filter.OfChosenPlayer -> True
  Filter.NameStartsLikeCarrierSticker -> True
  Filter.OfRelatedPlayer _ -> True
  Filter.OfSpecificPlayer _ -> True
  Filter.OfBoundPlayer _ -> True
  Filter.IsPlayer _ -> True
  Filter.IsPlayerInRole _ -> True
  Filter.IsControllerOfBound _ -> True
  Filter.CardsInZone {} -> True
  Filter.HasLife _ -> True
  Filter.HasPlayerCounters {} -> True
  Filter.FromPerspective {} -> True
  Filter.HoldsBoundAtLeast {} -> True
  Filter.TappedForManaThisTurn _ -> True
  Filter.IsAttackedBy _ -> True
  Filter.IsAttacking _ -> True
  Filter.IsAttackingPlayer _ -> True
  Filter.IsAttackingPlaneswalker _ -> True
  Filter.IsAttackingBattle _ _ -> True
  Filter.IsBlocking _ -> True
  Filter.HasBlockStatus _ -> True
  Filter.DeclaredThisTurn _ _ -> True
  Filter.CouldAttackThisTurn -> True
  Filter.DeclaredAttackerThisCombat -> True
  Filter.DeclaredAttackedThisCombat _ -> True
  Filter.DeclaredBlockerThisCombat -> True
  Filter.HadToAttackThisCombat -> True
  Filter.IsGoaded -> True
  Filter.LeftLibraryThisTurn _ -> True
  Filter.CantPayKeywordCost _ -> True
  Filter.DealtDamageThisTurn {} -> True
  Filter.LostLifeThisTurn -> True
  Filter.ActivatedThisTurn -> True
  Filter.ActedThisTurn _ -> True
  Filter.DealtDamageTo _ -> True
  Filter.EnteredThisTurn _ -> True
  Filter.CountersMovedThisTurn _ _ -> True
  Filter.ActedOnThisTurn _ -> True
  Filter.ConvokedSourceThisTurn -> True
  Filter.TappedToPaySourceThisTurn _ _ -> True
  Filter.ControlledSinceTurnBegan -> True
  Filter.AttackedInControllersLastTurn -> True
  -- True whatever the nest says, as Controls is.
  Filter.AttachedTo _ -> True
  -- True whatever the nest says, as Controls is.
  Filter.BeforeMove _ -> True
  -- True whatever the nest says, as Controls is.
  Filter.HasAttached _ -> True
  Filter.IsAttachedTo _ -> True
  Filter.IsEvaluated -> True
  Filter.IsHostOfSource -> True
  Filter.LinkedToSource _ -> True
  Filter.CounterLinkedToSource _ -> True
  Filter.AttachedNoLaterThanSource -> True
  Filter.CanHostSubject -> True
  Filter.CanAttachToSubject -> True
  Filter.CanEnterBattlefield -> True
  -- True though it does not describe the candidate: CR 701.23b asks only
  -- whether the predicate is trivially true, which no atom is.
  Filter.HostOfSubjectHasCardType _ -> True
  Filter.IsCommander -> True
  Filter.IsUnCard -> True
  Filter.IsToken -> True
  Filter.IsCard -> True
  Filter.IsActivatedAbility _ -> True
  Filter.IsAbility -> True
  Filter.IsEmblem -> True
  -- True whatever the nest says, as Controls is.
  Filter.FromSource _ -> True
  Filter.IsTapped -> True
  Filter.IsFaceDown -> True
  -- True whatever the nest says, as Controls is.
  Filter.RepresentedByCard _ _ -> True
  Filter.IsExiledFaceDown -> True
  Filter.HasExileMark _ -> True
  Filter.Transformed -> True
  Filter.IsDoubleFaced -> True
  Filter.IsCombined -> True
  Filter.Printed _ -> True
  Filter.CreatesToken _ -> True
  Filter.IsRingBearer -> True
  Filter.IsPaired -> True
  Filter.IsHaunted -> True
  Filter.IsPairedWith _ -> True
  Filter.IsBlockPartnerOf _ _ -> True
  Filter.BandmateOfSource -> True
  Filter.HasDesignation _ -> True
  Filter.OnSideOfSource _ -> True
  Filter.HasCounters {} -> True
  Filter.HasCountersOfAnyKind -> True
  Filter.HasSticker _ -> True
  Filter.Stickered -> True
  Filter.HasActivatedAbility _ _ -> True
  Filter.HasAbility _ -> True
  Filter.IsInZone _ -> True
  Filter.WasCastFrom _ -> True
  Filter.TagWasSpent _ -> True
  Filter.Paid _ -> True
  Filter.EnteredUsing _ -> True
  Filter.IsPrototyped -> True
  Filter.IsPreparedSpell -> True
  Filter.IsModal -> True
  Filter.WouldCounterSpell -> True
  Filter.HasInsetFrame _ -> True

-- Does the Filter compare a candidate against anything Context holds about the
-- SOURCE that a printed face can be told apart by (its projected power,
-- toughness, mana value, colours or names, or a value it chose), so that
-- matching it under two different sources may admit different candidates? Asked
-- for a draw replacement (CR 616.1), a wish's filter being matched under
-- Parun.Engine.Projection.sourceContext. The other source atoms read the
-- candidate's identity, owner or host, which a card outside the game lacks.
--
-- Every nest is descended into, since `matches` judges a nest in the same
-- Context. Exhaustive, not over Parun.Engine.Children: a classification, every
-- atom judged by someone reading it.
readsSourceValues :: Filter.Filter keyword -> Bool
readsSourceValues predicate = case predicate of
  Filter.And fs -> Foldable.any readsSourceValues fs
  Filter.Or fs -> Foldable.any readsSourceValues fs
  Filter.Not f -> readsSourceValues f
  Filter.Unwritten f -> readsSourceValues f
  Filter.Controls _ f -> readsSourceValues f
  Filter.Measures m -> operandReadsSource (Measures.operand m)
  Filter.MeasureParity _ operand -> case operand of
    ParityOperand.Printed _ -> False
    ParityOperand.ChosenParity -> True
  Filter.ManaCostRepeatsSymbol -> False
  Filter.ManaCostHasSymbol _ -> False
  Filter.HasNumeral _ -> False
  Filter.HasManaCost _ -> False
  Filter.HasCardType _ -> False
  Filter.HasSupertype _ -> False
  Filter.HasColor _ -> False
  -- The SOURCE's colours, names and watermark, which a printed card carries; not
  -- an owner, which a card outside the game lacks, nor a sector, which CR 702.158b gives
  -- only a permanent, nor what it is attacking, nor anything another anchor
  -- names.
  Filter.Shares trait anchor -> case anchor of
    Anchor.Source -> case trait of
      Trait.Color -> True
      Trait.Name -> True
      Trait.Owner -> False
      Trait.Controller -> False
      Trait.Sector -> False
      Trait.CreatureType -> False
      Trait.CardType _ -> False
      Trait.CardTypeSet -> False
      Trait.LandType -> False
      Trait.NameWord -> False
      Trait.NameInitial -> False
      Trait.ManaValue -> False
      Trait.Attacked -> False
      Trait.Artist -> False
      Trait.Illustration -> False
      Trait.Watermark -> True
      Trait.NamedAbility -> False
    Anchor.Bound _ _ -> False
    Anchor.Evaluated -> False
    Anchor.AnyObject _ _ _ group -> readsSourceValues group
    Anchor.YourCommander -> False
    Anchor.Host -> False
    Anchor.Spliced _ -> False
    Anchor.SpentMana -> False
  Filter.HasSubtype _ -> False
  Filter.ProducesColorOf _ -> False
  Filter.CouldProduceTypeOf _ -> False
  -- The source's names matter only to a graveyard candidate (matches'
  -- countsAsNamedFor). A wish's candidates are outside the game, and no
  -- DrawRewrite.FromGraveyardOrLose in data/cards/ names one.
  Filter.HasName _ -> False
  Filter.NameContains {} -> False
  Filter.TextHasWord _ -> False
  Filter.NameAlliterates -> False
  Filter.NameHasChosenLetter _ -> True
  Filter.NameBeginsWithAny _ -> False
  Filter.HasNameOriginallyPrintedIn _ -> False
  -- A keyword's own Filter is compared, never matched, so nothing inside it
  -- reads the context.
  Filter.HasKeyword _ -> False
  Filter.HasKeywordFamily _ -> False
  Filter.HasNamedAbility _ -> False
  Filter.HasEnchant _ -> False
  Filter.HasProtectionFrom _ -> False
  Filter.ControllerIs _ -> False
  Filter.HeldBy _ _ -> False
  Filter.ControlledByRole _ -> False
  Filter.HeldByBound _ _ -> False
  Filter.HeldByPlayer _ _ -> False
  Filter.HeldByRecipient _ -> False
  Filter.HeldByMatching _ f -> readsSourceValues f
  Filter.IsSource -> False
  Filter.BecameSource -> False
  Filter.PaidWithManaFromSource -> False
  Filter.IsObject _ -> False
  Filter.TargetsSource -> False
  Filter.TargetsOnlyOne f -> readsSourceValues f
  Filter.TargetsMatching f -> readsSourceValues f
  Filter.TargetedBy f -> readsSourceValues f
  Filter.WouldDestroy f -> readsSourceValues f
  Filter.TargetsPlayer _ -> False
  Filter.IsBound _ -> False
  Filter.AmountBound _ -> False
  Filter.IsTarget -> False
  Filter.CouldBeTargetedBy _ -> False
  Filter.ControllerRelatesToBound {} -> False
  Filter.HasChosenName {} -> True
  Filter.HasChosenColor _ -> True
  Filter.HasChosenSubtype _ -> True
  Filter.HasChosenCardType _ -> True
  Filter.HasChosenPrinted _ -> True
  -- The PERSPECTIVE player's notes, not the source's: two sources one player
  -- controls read the same ones.
  Filter.Noted _ -> False
  Filter.IsExiledWithSource _ -> False
  Filter.IsLastExiledWithSource -> False
  Filter.IsChosenObject -> False
  Filter.OfChosenPlayer -> False
  Filter.NameStartsLikeCarrierSticker -> False
  Filter.OfRelatedPlayer _ -> False
  Filter.OfSpecificPlayer _ -> False
  Filter.OfBoundPlayer _ -> False
  Filter.IsPlayer _ -> False
  Filter.IsPlayerInRole _ -> False
  Filter.IsControllerOfBound _ -> False
  Filter.CardsInZone _ _ f -> readsSourceValues f
  Filter.HasLife _ -> False
  Filter.HasPlayerCounters {} -> False
  Filter.FromPerspective _ f -> readsSourceValues f
  Filter.HoldsBoundAtLeast held -> readsSourceValues (HoldsBound.filter held)
  Filter.TappedForManaThisTurn f -> readsSourceValues f
  Filter.IsAttackedBy f -> readsSourceValues f
  Filter.IsAttacking _ -> False
  Filter.IsAttackingPlayer _ -> False
  Filter.IsAttackingPlaneswalker _ -> False
  Filter.IsAttackingBattle _ _ -> False
  Filter.IsBlocking f -> Foldable.any readsSourceValues f
  Filter.HasBlockStatus _ -> False
  Filter.DeclaredThisTurn _ role -> Foldable.any readsSourceValues (blockPartner role)
  Filter.CouldAttackThisTurn -> False
  Filter.DeclaredAttackerThisCombat -> False
  Filter.DeclaredAttackedThisCombat _ -> False
  Filter.DeclaredBlockerThisCombat -> False
  Filter.HadToAttackThisCombat -> False
  Filter.IsGoaded -> False
  Filter.LeftLibraryThisTurn _ -> False
  Filter.CantPayKeywordCost _ -> False
  Filter.DealtDamageThisTurn _ by _ _ _ -> Foldable.any readsSourceValues by
  Filter.LostLifeThisTurn -> False
  Filter.ActivatedThisTurn -> False
  Filter.ActedThisTurn _ -> False
  Filter.DealtDamageTo _ -> False
  Filter.EnteredThisTurn _ -> False
  Filter.CountersMovedThisTurn _ _ -> False
  Filter.ActedOnThisTurn _ -> False
  Filter.ConvokedSourceThisTurn -> False
  Filter.TappedToPaySourceThisTurn _ _ -> False
  Filter.ControlledSinceTurnBegan -> False
  Filter.AttackedInControllersLastTurn -> False
  Filter.AttachedTo f -> readsSourceValues f
  Filter.BeforeMove f -> readsSourceValues f
  Filter.HasAttached f -> readsSourceValues f
  Filter.IsAttachedTo anchor -> Foldable.any readsSourceValues (anchorFilter anchor)
  Filter.IsEvaluated -> False
  Filter.IsHostOfSource -> False
  Filter.LinkedToSource _ -> False
  Filter.CounterLinkedToSource _ -> False
  Filter.AttachedNoLaterThanSource -> False
  Filter.CanHostSubject -> False
  Filter.CanAttachToSubject -> False
  Filter.CanEnterBattlefield -> False
  Filter.HostOfSubjectHasCardType _ -> False
  Filter.IsCommander -> False
  Filter.IsUnCard -> False
  Filter.IsToken -> False
  Filter.IsCard -> False
  Filter.IsActivatedAbility _ -> False
  Filter.IsAbility -> False
  Filter.IsEmblem -> False
  Filter.FromSource f -> readsSourceValues f
  Filter.IsTapped -> False
  Filter.IsFaceDown -> False
  Filter.RepresentedByCard _ f -> readsSourceValues f
  Filter.IsExiledFaceDown -> False
  Filter.HasExileMark _ -> False
  Filter.Transformed -> False
  Filter.IsDoubleFaced -> False
  Filter.IsCombined -> False
  Filter.Printed _ -> False
  Filter.CreatesToken wanted -> Foldable.any readsSourceValues wanted
  Filter.IsRingBearer -> False
  Filter.IsPaired -> False
  Filter.IsHaunted -> False
  Filter.IsPairedWith anchor -> Foldable.any readsSourceValues (anchorFilter anchor)
  Filter.IsBlockPartnerOf anchor _ -> Foldable.any readsSourceValues (anchorFilter anchor)
  Filter.BandmateOfSource -> False
  Filter.HasDesignation _ -> False
  Filter.OnSideOfSource _ -> False
  Filter.HasCounters _ operand _ -> operandReadsSource operand
  Filter.HasCountersOfAnyKind -> False
  Filter.HasSticker _ -> False
  Filter.Stickered -> False
  Filter.HasActivatedAbility _ _ -> False
  Filter.HasAbility _ -> False
  Filter.IsInZone _ -> False
  Filter.WasCastFrom _ -> False
  Filter.TagWasSpent _ -> False
  Filter.Paid _ -> False
  Filter.EnteredUsing _ -> False
  Filter.IsPrototyped -> False
  Filter.IsPreparedSpell -> False
  Filter.IsModal -> False
  Filter.WouldCounterSpell -> False
  Filter.HasInsetFrame _ -> False

-- CR 800.4i: does this player Filter ask what HAPPENED to a candidate earlier
-- this turn, so that a count of the players it admits still finds a player who
-- has since left the game
-- (departure/cr-800-4i-an-opponent-who-lost-life-and-then-left-still-gets-teysa-a-clue)?
--
-- A compound answers False, a REGRESSION FENCE: no card counts players through
-- one holding an atom that answers True, and whether a departed player answers
-- its other parts is per part. Exhaustive, not over Parun.Engine.Children: a
-- classification, every atom judged by someone reading it.
talliesWhatHappened :: Filter.Filter keyword -> Bool
talliesWhatHappened predicate = case predicate of
  Filter.And {} -> False
  Filter.Or {} -> False
  Filter.Not {} -> False
  Filter.Unwritten {} -> False
  Filter.Controls {} -> False
  Filter.Measures {} -> False
  Filter.MeasureParity {} -> False
  Filter.ManaCostRepeatsSymbol {} -> False
  Filter.ManaCostHasSymbol {} -> False
  Filter.HasNumeral {} -> False
  Filter.HasManaCost {} -> False
  Filter.HasCardType {} -> False
  Filter.HasSupertype {} -> False
  Filter.HasColor {} -> False
  Filter.Shares {} -> False
  Filter.HasSubtype {} -> False
  Filter.ProducesColorOf {} -> False
  Filter.CouldProduceTypeOf {} -> False
  Filter.HasName {} -> False
  Filter.NameContains {} -> False
  Filter.TextHasWord {} -> False
  Filter.NameAlliterates -> False
  Filter.NameHasChosenLetter {} -> False
  Filter.NameBeginsWithAny {} -> False
  Filter.HasNameOriginallyPrintedIn {} -> False
  Filter.HasKeyword {} -> False
  Filter.HasKeywordFamily {} -> False
  Filter.HasNamedAbility {} -> False
  Filter.HasEnchant {} -> False
  Filter.HasProtectionFrom {} -> False
  Filter.ControllerIs {} -> False
  Filter.HeldBy {} -> False
  Filter.ControlledByRole {} -> False
  Filter.HeldByBound {} -> False
  Filter.HeldByPlayer {} -> False
  Filter.HeldByRecipient {} -> False
  Filter.HeldByMatching {} -> False
  Filter.IsSource {} -> False
  Filter.BecameSource {} -> False
  Filter.PaidWithManaFromSource {} -> False
  Filter.IsObject {} -> False
  Filter.TargetsSource {} -> False
  Filter.TargetsOnlyOne {} -> False
  Filter.TargetsMatching {} -> False
  Filter.TargetedBy {} -> False
  Filter.WouldDestroy {} -> False
  Filter.TargetsPlayer {} -> False
  Filter.IsBound {} -> False
  Filter.AmountBound {} -> False
  Filter.IsTarget {} -> False
  Filter.CouldBeTargetedBy {} -> False
  Filter.ControllerRelatesToBound {} -> False
  Filter.HasChosenName {} -> False
  Filter.HasChosenColor {} -> False
  Filter.HasChosenSubtype {} -> False
  Filter.HasChosenCardType {} -> False
  Filter.HasChosenPrinted _ -> False
  Filter.Noted {} -> False
  Filter.IsExiledWithSource {} -> False
  Filter.IsLastExiledWithSource {} -> False
  Filter.IsChosenObject {} -> False
  Filter.OfChosenPlayer {} -> False
  Filter.NameStartsLikeCarrierSticker {} -> False
  Filter.OfRelatedPlayer {} -> False
  Filter.OfSpecificPlayer {} -> False
  Filter.OfBoundPlayer {} -> False
  Filter.IsPlayer {} -> False
  Filter.IsPlayerInRole {} -> False
  Filter.IsControllerOfBound {} -> False
  Filter.CardsInZone {} -> False
  Filter.HasLife {} -> False
  Filter.HasPlayerCounters {} -> False
  Filter.FromPerspective {} -> False
  Filter.HoldsBoundAtLeast {} -> False
  Filter.TappedForManaThisTurn {} -> False
  Filter.IsAttackedBy {} -> False
  Filter.IsAttacking {} -> False
  Filter.IsAttackingPlayer {} -> False
  Filter.IsAttackingPlaneswalker {} -> False
  Filter.IsAttackingBattle {} -> False
  Filter.IsBlocking {} -> False
  Filter.HasBlockStatus {} -> False
  Filter.DeclaredThisTurn {} -> False
  Filter.CouldAttackThisTurn {} -> False
  Filter.DeclaredAttackerThisCombat {} -> False
  Filter.DeclaredAttackedThisCombat {} -> False
  Filter.DeclaredBlockerThisCombat {} -> False
  Filter.HadToAttackThisCombat {} -> False
  Filter.IsGoaded {} -> False
  Filter.LeftLibraryThisTurn {} -> False
  Filter.CantPayKeywordCost {} -> False
  -- Tymna the Weaver's ruling counts a player dealt combat damage who then lost
  -- the game
  -- (departure/cr-800-4i-an-opponent-dealt-combat-damage-who-then-left-still-opens-blitzball).
  Filter.DealtDamageThisTurn {} -> True
  Filter.LostLifeThisTurn -> True
  Filter.ActivatedThisTurn {} -> False
  Filter.ActedThisTurn {} -> False
  Filter.DealtDamageTo {} -> False
  Filter.EnteredThisTurn {} -> False
  Filter.CountersMovedThisTurn {} -> False
  Filter.ActedOnThisTurn {} -> False
  Filter.ConvokedSourceThisTurn {} -> False
  Filter.TappedToPaySourceThisTurn {} -> False
  Filter.ControlledSinceTurnBegan {} -> False
  Filter.AttackedInControllersLastTurn -> False
  Filter.AttachedTo {} -> False
  Filter.BeforeMove {} -> False
  Filter.HasAttached {} -> False
  Filter.IsAttachedTo {} -> False
  Filter.IsEvaluated {} -> False
  Filter.IsHostOfSource {} -> False
  Filter.LinkedToSource {} -> False
  Filter.CounterLinkedToSource {} -> False
  Filter.AttachedNoLaterThanSource {} -> False
  Filter.CanHostSubject {} -> False
  Filter.CanAttachToSubject {} -> False
  Filter.CanEnterBattlefield {} -> False
  Filter.HostOfSubjectHasCardType {} -> False
  Filter.IsCommander {} -> False
  Filter.IsUnCard {} -> False
  Filter.IsToken {} -> False
  Filter.IsCard {} -> False
  Filter.IsActivatedAbility {} -> False
  Filter.IsAbility {} -> False
  Filter.IsEmblem {} -> False
  Filter.FromSource {} -> False
  Filter.IsTapped {} -> False
  Filter.IsFaceDown {} -> False
  Filter.RepresentedByCard {} -> False
  Filter.IsExiledFaceDown {} -> False
  Filter.HasExileMark {} -> False
  Filter.Transformed {} -> False
  Filter.IsDoubleFaced {} -> False
  Filter.IsCombined {} -> False
  Filter.Printed {} -> False
  Filter.CreatesToken {} -> False
  Filter.IsRingBearer {} -> False
  Filter.IsPaired {} -> False
  Filter.IsHaunted {} -> False
  Filter.IsPairedWith {} -> False
  Filter.IsBlockPartnerOf {} -> False
  Filter.BandmateOfSource -> False
  Filter.HasDesignation {} -> False
  Filter.OnSideOfSource {} -> False
  Filter.HasCounters {} -> False
  Filter.HasCountersOfAnyKind {} -> False
  Filter.HasSticker {} -> False
  Filter.Stickered {} -> False
  Filter.HasActivatedAbility {} -> False
  Filter.HasAbility {} -> False
  Filter.IsInZone {} -> False
  Filter.WasCastFrom {} -> False
  Filter.TagWasSpent {} -> False
  Filter.Paid {} -> False
  Filter.EnteredUsing {} -> False
  Filter.IsPrototyped {} -> False
  Filter.IsPreparedSpell {} -> False
  Filter.IsModal {} -> False
  Filter.WouldCounterSpell {} -> False
  Filter.HasInsetFrame {} -> False

-- Does the operand read a value of the source the Context carries?
operandReadsSource :: Operand.Operand -> Bool
operandReadsSource operand = case operand of
  Operand.OfSource _ -> True
  Operand.OfSourceCounters _ -> True
  Operand.Literal _ -> False
  Operand.Own _ -> False
  Operand.OfBound _ -> False
  Operand.AmountInSlot _ -> False
  Operand.EnclosingAmount -> False
  Operand.OfEachOtherCandidate _ -> False
  Operand.Yours _ -> False
  Operand.ChosenNumber -> True
  Operand.ChosenYear -> True

-- The numbers a target slot's Filter compares against `operand`, each as its
-- reader off a candidate's view: a Measures atom's measure and a HasCounters
-- atom's count of its kind.
comparedReads :: Operand.Operand -> Filter.Filter Keyword.Type.Keyword -> [View -> Maybe Integer]
comparedReads operand =
  let reads_ predicate = case predicate of
        Filter.Measures measures | Measures.operand measures == operand -> Const.Const [measureOf (Measures.measure measures)]
        Filter.HasCounters _ counted kind | counted == operand -> Const.Const [countersOf kind]
        _ -> Children.filterChildren (Children.descending reads_) predicate
   in Const.getConst . reads_

-- The filter an anchor nests, for a traversal that descends into one.
anchorFilter :: Anchor.Anchor nested -> Maybe nested
anchorFilter anchor = case anchor of
  Anchor.AnyObject _ _ _ group -> Just group
  Anchor.Bound _ _ -> Nothing
  Anchor.Evaluated -> Nothing
  Anchor.Source -> Nothing
  Anchor.YourCommander -> Nothing
  Anchor.Host -> Nothing
  Anchor.Spliced _ -> Nothing
  Anchor.SpentMana -> Nothing

-- CR 702.16k's three disjuncts for the players `named` picks: the candidate's
-- controller, its owner while no player controls it (CR 108.4), and the
-- controller of the spell or ability aiming it, where one is.
ofPlayer :: (Maybe PlayerId.PlayerId -> Bool) -> Maybe (Maybe PlayerId.PlayerId) -> View -> Bool
ofPlayer named aimer view =
  named (controller view)
    || (named (owner view) && Maybe.isNothing (controller view))
    || maybe False named aimer

-- CR 201.1: the letters these names begin with.
nameInitials :: Set.Set CardName.CardName -> Set.Set Char
nameInitials = Set.fromList . Maybe.mapMaybe (NameWords.initial . CardName.unwrap) . Set.toList

-- The values a view holds of a Trait: two views share it iff these meet. A
-- subtype outside the trait's family is none of its values (CR 205.3i / 205.3m).
traitValues :: Trait.Trait -> View -> Set.Set DifferingValue.DifferingValue
traitValues trait view = case trait of
  Trait.Color -> Set.map DifferingValue.MkColor (colors view)
  Trait.Name -> Set.map DifferingValue.MkName (names view)
  Trait.NameWord -> Set.map DifferingValue.MkWord (foldMap NameWords.completeWords (names view))
  Trait.NameInitial -> Set.map (DifferingValue.MkWord . Text.singleton) (nameInitials (names view))
  Trait.Owner -> foldMap (Set.singleton . DifferingValue.MkPlayer) (owner view)
  Trait.Controller -> foldMap (Set.singleton . DifferingValue.MkPlayer) (controller view)
  Trait.Sector -> Set.map DifferingValue.MkDesignation (Sector.sectorsIn (designations view))
  Trait.CreatureType -> Set.map DifferingValue.MkSubtype (Set.filter Subtype.Engine.isCreatureType (subtypes view))
  Trait.LandType -> Set.map DifferingValue.MkSubtype (Set.filter Subtype.Engine.isLandType (subtypes view))
  Trait.CardType among -> Set.map DifferingValue.MkCardType (cardTypesAmong among view)
  Trait.CardTypeSet -> if Set.null (cardTypes view) then Set.empty else Set.singleton (DifferingValue.MkCardTypeSet (cardTypes view))
  Trait.ManaValue -> foldMap (Set.singleton . DifferingValue.MkNumber) (manaValue view)
  Trait.Attacked -> Set.map DifferingValue.MkAttackTarget (attackTargets view)
  Trait.Artist -> Set.map DifferingValue.MkWord (artists view)
  -- CR 123.9: an art sticker changes the art (Park Map's ruling of 2022-10-07).
  Trait.Illustration
    | Foldable.any ((== StickerKind.Art) . stickerKindOf) (stickers view) -> Set.empty
    | otherwise -> foldMap (Set.fromList . fmap (DifferingValue.MkNumber . toInteger) . PrintingFacts.illustrations) (printing view >>= Printing.facts)
  Trait.Watermark -> Set.map DifferingValue.MkWord (watermarks view)
  Trait.NamedAbility -> Set.map DifferingValue.MkWord (namedAbilities view)

-- CR 207.2c / 701 / 702: the candidate's keywords and ability words, by name
-- alone: its keyword abilities and those its text names.
namedAbilities :: View -> Set.Set Text.Text
namedAbilities view = Set.union (RulesText.keywordNames (keywords view)) (textNames view)

-- The watermarks of the text box the candidate has, its printing's own unless an
-- effect moved one. None for a candidate with no printing
-- (docs/decisions/what-has-no-printing-for-a-card-that-asks.md).
watermarks :: View -> Set.Set Text.Text
watermarks view = maybe (foldMap Set.singleton (printing view >>= Printing.facts >>= PrintingFacts.watermark)) TextBoxPrint.watermarks (textBoxPrint view)

-- CR 206.1: the set whose expansion symbol the candidate bears, its printing's
-- own unless an effect changed it
-- (docs/decisions/what-changing-an-artist-or-an-expansion-symbol-changes.md),
-- none for a candidate with neither
-- (docs/decisions/what-an-expansion-symbol-is-and-which-set-may-be-chosen.md).
expansionSymbols :: View -> Set.Set Text.Text
expansionSymbols = changedOr PrintedQuality.Set (foldMap (Set.singleton . PrintingIdentity.set) . identityOf)

-- The artists of the faces the candidate shows
-- (docs/decisions/which-artists-credits-name-the-same-person.md), likewise.
artists :: View -> Set.Set Text.Text
artists = changedOr PrintedQuality.Artist (\view -> foldMap (Set.unions . PrintingFacts.artists) (printing view >>= Printing.facts))

-- What an effect made the quality, alone, else what `own` reads off the
-- printing.
changedOr :: PrintedQuality.PrintedQuality -> (View -> Set.Set Text.Text) -> View -> Set.Set Text.Text
changedOr quality own view = maybe (own view) Set.singleton (Map.lookup quality (printedChanges view))

-- Which printing the candidate is, if it is one.
identityOf :: View -> Maybe PrintingIdentity.PrintingIdentity
identityOf view = printing view >>= Printing.identity

-- What the table says of the candidate's printing, if it is one.
factsOf :: View -> Maybe PrintingFacts.PrintingFacts
factsOf view = printing view >>= Printing.facts

-- The year the candidate's printing was released, if it is one.
releaseYear :: View -> Maybe Natural.Natural
releaseYear view = printing view >>= Printing.facts >>= PrintingFacts.year

-- The values a choice of this quality would match the candidate by.
printedValues :: PrintedQuality.PrintedQuality -> View -> Set.Set Text.Text
printedValues quality = case quality of
  PrintedQuality.Watermark -> watermarks
  PrintedQuality.Set -> expansionSymbols
  PrintedQuality.Artist -> artists
  PrintedQuality.Border -> foldMap (Set.singleton . PrintingBorder.word . PrintingFacts.border) . factsOf
  PrintedQuality.Rarity -> foldMap (Set.singleton . Rarity.word . PrintingFacts.rarity) . factsOf

-- CR 508.1b: the player or planeswalker the candidate is attacking, at most one,
-- and never a battle.
attackTargets :: View -> Set.Set AttackTarget.AttackTarget
attackTargets view =
  foldMap (Set.singleton . AttackTarget.OfPlayer) (attackingPlayer view)
    <> foldMap (Set.singleton . AttackTarget.OfPlaneswalker . fst) (attackingPlaneswalker view)

-- One card's values on a group's DifferentIn axes, keyed by axis so a power never
-- meets a toughness, or Nothing for a card no group admits. CR 201.2b demands
-- each card HAVE a name; a card with no power, toughness or controller shares
-- none.
differingOf :: Set.Set DifferentIn.DifferentIn -> View -> Maybe (Set.Set (DifferentIn.DifferentIn, DifferingValue.DifferingValue))
differingOf axes view =
  let number axis = foldMap (Set.singleton . (,) axis . DifferingValue.MkNumber)
      valuesOf axis =
        let trait t = Set.map ((,) axis) (traitValues t view)
         in case axis of
              DifferentIn.Names -> trait Trait.Name
              DifferentIn.Powers -> number axis (power view)
              DifferentIn.ManaValues -> number axis (manaValue view)
              DifferentIn.Toughnesses -> number axis (toughness view)
              DifferentIn.CardTypes -> Set.map ((,) axis . DifferingValue.MkCardType) (cardTypes view)
              DifferentIn.CreatureTypes -> trait Trait.CreatureType
              DifferentIn.Controllers -> trait Trait.Controller
   in if Set.member DifferentIn.Names axes && Set.null (names view)
        then Nothing
        else Just (foldMap valuesOf axes)

-- What makes two mana costs the same cost: their generic symbols summed and
-- the rest as a multiset, so a split card's {1}{R} and {1}{U} combine (CR
-- 709.4b) to {2}{U}{R}, while {X} is not {0} and {B/R} is neither {B} nor {R}.
-- No symbols at all is {0}, as data/cards writes Ornithopter's cost; a land's
-- absent cost (CR 202.1b) is Nothing, as Parun.CardSpec's CR 202.1b lint keeps it.
manaCostKey :: ManaCost.ManaCost -> (Natural.Natural, [ManaSymbol.ManaSymbol])
manaCostKey cost =
  let symbols = ManaCost.unwrap cost
      generic symbol = case symbol of
        ManaSymbol.Generic n -> Just n
        _ -> Nothing
   in (Foldable.sum (Maybe.mapMaybe generic symbols), List.sort (filter (Maybe.isNothing . generic) symbols))

-- CR 506.1 / 511.3: whether a query over the first window reaches a
-- declaration whose narrowest window is the second.
windowReaches :: AttackWindow.AttackWindow -> AttackWindow.AttackWindow -> Bool
windowReaches query entry = query == AttackWindow.ThisTurn || entry == AttackWindow.ThisCombat

-- CR 509.3d / 509.4: whether a query over the first roads reaches a block whose
-- narrowest roads are the second.
roadsReach :: BlockRoads.BlockRoads -> BlockRoads.BlockRoads -> Bool
roadsReach query entry = query == BlockRoads.AnyRoad || entry == BlockRoads.ExceptEntering

-- CR 509.3f: the filter a DeclaredThisTurn role asks of a block partner, if any.
blockPartner :: DeclaredRole.DeclaredRole player partner -> Maybe partner
blockPartner role = case role of
  DeclaredRole.Attacked {} -> Nothing
  DeclaredRole.Blocked partner -> partner
  DeclaredRole.BlockedBy partner -> fmap snd partner
  DeclaredRole.Enlisted -> Nothing

-- CR 614.12 / 614.17d: does this pattern confine itself to its own source ("this
-- permanent"), rather than naming a general subset of permanents that happens
-- to include it? A conjunct of Filter.IsSource is the only atom that confines.
confinedToSource :: Filter.Filter keyword -> Bool
confinedToSource pat = case pat of
  Filter.IsSource -> True
  Filter.And fs -> Foldable.any confinedToSource fs
  _ -> False

-- Does this pattern name its own source, alone ("this creature") or beside
-- others ("this creature or another Warrior you control")? One the source
-- merely fits does not.
namesSource :: Filter.Filter keyword -> Bool
namesSource pat = case pat of
  Filter.Or fs -> Foldable.any namesSource fs
  _ -> confinedToSource pat

-- | CR 607.2d: the number the source last chose.
sourceChosenNumber :: Context -> Maybe Natural.Natural
sourceChosenNumber = fmap NonEmpty.last . sourceChosenNumbers
