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
import qualified Data.Void as Void
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Engine.NameWords as NameWords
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
import qualified Parun.Types.CardName as CardName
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
import qualified Parun.Types.LibraryDeparture as LibraryDeparture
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
import qualified Parun.Types.Neighbor as Neighbor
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
import qualified Parun.Types.ProducedType as ProducedType
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SelfInclusion as SelfInclusion
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SoleDesignation as SoleDesignation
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
import qualified Parun.Types.Ties as Ties
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

-- The characteristics a Filter atom consults. Supplied by the projection on the
-- battlefield/stack and by the printed card off the battlefield (both builders
-- live in Parun.Engine.Projection), or by `playerView` below when the candidate is a
-- player rather than an object. `controller` is Nothing off the
-- battlefield -- a card in a library has none under the rules that matter here
-- -- so HeldBy Controller is vacuously False there, which no search
-- filter uses. `owner` and `manaValue` are the two axes that do NOT go vacuous
-- with the zone, since CR 108.3 and CR 202.3 both name facts a card carries
-- everywhere; each field says so.
data View = MkView
  { -- CR 201.1 / 709.4a: the candidate's names, plural because an object does
    -- not have one -- the axis Parun.Types.ProjectedCharacteristics.names already
    -- carries, brought across unchanged so that HasName asks the MEMBERSHIP rule
    -- 709.4a asks ("an object has the chosen name if one of its names is the
    -- chosen name") rather than comparing to a string.
    --
    -- Read off the CR 613 projection wherever there is an object, in any zone --
    -- rule 613.1 names none -- and off the printed face where the builder holds
    -- only a face. That is what lets a library search answer for a card that is
    -- not a permanent, which is where the pool's first reader looks
    -- (Asmoranomardicadaistinaculdacar).
    --
    -- EMPTY where there is nothing named to read: a player view, an ability on
    -- the stack (CR 405.1), and a face-down object, whose CR 708.2a "no name"
    -- an empty set is the honest spelling of.
    names :: Set.Set CardName.CardName,
    -- | CR 113.6b: the names N for which effects from spells named N
    -- count the candidate as a card named N while it is in a graveyard
    -- (Parun.Types.Face.countsAsNamedFor), read off the projection, so a
    -- layer-6 wipe (Yixlid Jailer) empties it. HasName reads it.
    countsAsNamedFor :: Set.Set CardName.CardName,
    cardTypes :: Set.Set CardType.CardType,
    supertypes :: Set.Set Supertype.Supertype,
    colors :: Set.Set Color.Color,
    -- | PC.damageColors: the colours the candidate's damage is read as coming
    -- from where they differ from `colors`, which only
    -- Parun.Engine.Replacement.damageSourceView reads. Nothing on a snapshot.
    damageColors :: Maybe (Set.Set Color.Color),
    subtypes :: Set.Set Subtype.Subtype,
    -- CR 702: the keyword abilities the candidate has, each with how many
    -- instances it has: HasKeyword asks membership, and Measure.TotalKeywordValue
    -- sums (CR 702.164b). Read from the PROJECTION on the battlefield and from the
    -- printed card off it, so a creature that gains flying at layer 6 matches and
    -- a Humility'd one (CR 613.1f) does not.
    keywords :: Map.Map Keyword.Type.Keyword Natural.Natural,
    -- CR 702.5a: the candidate's enchant abilities, read like `keywords` above:
    -- off the projection on the battlefield and the printed card off it.
    enchant :: [TargetSlot.TargetSlot],
    power :: Maybe Integer,
    -- CR 208.1: the candidate's toughness, read exactly as `power` above is and
    -- Nothing in exactly the same places -- a permanent with no toughness box, a
    -- player, a card outside the battlefield. No Filter atom consults it: it is
    -- here for Parun.Engine.Quantity's Toughness arm, which reads a View like
    -- every other characteristic-reading quantity, and CR 702.100a's evolve is
    -- the pool's one reader.
    toughness :: Maybe Integer,
    -- CR 208.4b: `power` and `toughness` as layer 7b left them, read off
    -- the projection's stamp (ProjectedCharacteristics.basePower), or a printed
    -- face's boxes, and Nothing wherever `power` is. Read by Measure.BasePower
    -- and Measure.BaseToughness.
    basePower :: Maybe Integer,
    baseToughness :: Maybe Integer,
    -- Alchemy's intensity (Parun.Types.ProjectedCharacteristics.intensity), read
    -- off the projection in every zone. No Filter atom consults it: it is here
    -- for Parun.Engine.Quantity's Intensity arm.
    intensity :: Maybe Integer,
    -- CR 202.3: the candidate's mana value (CR 202.3a gives a costless object
    -- 0). On the battlefield it comes off the CR 613 projection, so CR 707.2's
    -- copiable mana cost is honoured -- a Clone reports what it copied. Off the
    -- battlefield it is the printed cost's, and unlike `power` it is NOT Nothing
    -- there -- a mana cost is printed on the card and rule 202.3 names no zone
    -- -- which is what lets a mana value comparison filter a graveyard.
    --
    -- Just for every OBJECT, an ability on the stack included: CR 109.1 makes
    -- one an object and CR 202.3a gives an object with no mana cost a 0
    -- (Parun.CounterspellSpec's Synthetic Weigh the Trigger group). Nothing where
    -- there is no object at all -- a player view, or an event snapshot carrying
    -- none.
    manaValue :: Maybe Integer,
    -- CR 202.1: the candidate's mana cost itself, read off the same place
    -- `manaValue` above is and Nothing in the same places, plus one more -- CR
    -- 202.1b's land, which has no mana cost at all where it still has a mana
    -- value of 0.
    --
    -- Beside the value rather than instead of it, because CR 202.3 is not
    -- recoverable in reverse: {B}{B} and {1}{B} are both 2, and CR 700.5's
    -- devotion counts the SYMBOLS, and Embodiment of Agonies' distinct mana costs
    -- (Parun.Engine.Count's ManaCosts arm) count whole costs. No
    -- Parun.Types.Filter atom asks about it.
    manaCost :: Maybe ManaCost.ManaCost,
    controller :: Maybe PlayerId.PlayerId,
    -- CR 108.3 / 110.2: the candidate's OWNER -- the player who started the game
    -- with the card in their deck, or (CR 111.2) the player who created the
    -- token. Read straight off Object.owner, which only CR 407.3's ante cards
    -- rewrite (Game.setOwner): CR 613.1b's layer 2 changes CONTROL, and rule 108.3 has no
    -- counterpart, so no projection is consulted.
    --
    -- Just wherever `controller` above is, and in more besides, on an OBJECT
    -- view, and deliberately: an owner is a fact about a card IN THE GAME, so it
    -- is answerable in every zone, where CR 108.4 gives a card outside the
    -- battlefield and the stack no controller at all. That is manaValue's
    -- posture rather than power's, for manaValue's reason.
    --
    -- Not strictly more across every view: an event snapshot answers both off
    -- the arm rather than off an object (Count.viewOfSnapshot), and a snapshot
    -- whose object left no CR 608.2h record behind answers neither.
    --
    -- Nothing only where there is no OBJECT to read it off: a player view, an
    -- event snapshot, or a printed card being matched by a search, whose
    -- view holds no object to read. HeldBy Owner is vacuously False there, the
    -- posture power and controller take.
    owner :: Maybe PlayerId.PlayerId,
    -- CR 400.1: which ZONE the candidate object is in -- what IsInZone reads.
    -- Off Object.zone rather than through any projection: CR 109.3 counts no zone
    -- among an object's characteristics, so no CR 613 layer writes one, exactly
    -- as `token` and `tapped` below are read off the object.
    --
    -- Nothing where there is no OBJECT to read it off -- a player view, an event
    -- snapshot, or a printed card being matched by a search, whose view holds no
    -- object to read -- so IsInZone is vacuously False there, the posture
    -- `controller` and `identity` already take. Nothing too for an object
    -- outside the game (CR 400.11), which is in no zone.
    zone :: Maybe Zone.Zone,
    -- CR 601.2a: which zone the candidate was moved to the stack FROM when it was
    -- cast -- what WasCastFrom reads, off Parun.Types.Object.castFrom.
    --
    -- A SECOND field beside `zone` above rather than a reading of it, and CR
    -- 400.7 is the whole reason: the spell is a new object with no memory of the
    -- zone it left, so nothing derives this from the board. `zone` answers Stack
    -- for every spell CR 601.2f prices.
    --
    -- Nothing for everything that was never cast -- a card at rest, a token, an
    -- ability on the stack -- and for everything with no OBJECT behind it at all,
    -- so WasCastFrom is vacuously False there, `zone` above's posture.
    castFrom :: Maybe CastOrigin.CastOrigin,
    -- CR 400.1 / 601.2a: whose hand, library or graveyard `castFrom` was -- what
    -- Holder.CastFromPile reads, off Parun.Types.Object.castFromPileOf.
    castFromPileOf :: Maybe PlayerId.PlayerId,
    -- CR 400.7d / 601.2a: who cast the candidate spell, or the spell the
    -- candidate permanent was -- what Holder.Caster reads, off
    -- Parun.Engine.Game.casterOf. Nothing wherever `castFrom` above is.
    castBy :: Maybe PlayerId.PlayerId,
    -- CR 305.1: who played the candidate permanent as a land -- what
    -- Holder.PlayedBy reads beside `castBy` above, off Object.landPlayedBy.
    -- Nothing for everything else.
    landPlayedBy :: Maybe PlayerId.PlayerId,
    -- CR 310.9e: the candidate's protector, what Holder.Protector reads, off
    -- Object.protector (or LastKnown.protector). Nothing for anything not a
    -- battle as it entered (CR 310.9a), and for a player or a printed face.
    protector :: Maybe PlayerId.PlayerId,
    -- CR 406.3 / 607.2a: who the exiling instruction told to exile the
    -- candidate, what Holder.Exiler reads, off Object.exiledBy. Nothing for
    -- anything not in exile.
    exiledBy :: Maybe PlayerId.PlayerId,
    -- CR 110.2a: who is putting the candidate onto the battlefield, what
    -- Holder.Putter reads, off Scratch.enteringPutters, or who put it there,
    -- off its arrival's Moved.putBy (Parun.Engine.Count.snapshotView).
    -- Nothing outside the candidate's own entry loop and an arrival look-back.
    putter :: Maybe PlayerId.PlayerId,
    -- CR 115.1: what the candidate TARGETS, for a spell or ability on the stack
    -- -- the recipients CR 601.2c (602.2b, 603.3d) chose, read live off the
    -- object's target-slot bindings by Parun.Engine.Projection.View.targetsOfStackObject
    -- so that CR 115.7's change-of-target is seen at once. The union over the
    -- slots: TargetsSource and TargetsPlayer ask membership, never arity.
    --
    -- Empty for everything that targets nothing -- a permanent, a card at rest, a
    -- spell with no target slot -- and for everything with no object behind it,
    -- so both atoms are vacuously False there, `castFrom` above's posture. Empty
    -- too for a spell read at the CASTABILITY gate, which runs before CR 601.2c
    -- has chosen anything: Parun.Engine.Cast.castProposed says what that costs.
    targets :: Set.Set Recipient.Recipient,
    -- CR 115.1 asked of the TARGETS rather than of the candidate: the view of
    -- each recipient above, so that TargetsOnlyOne's and TargetsMatching's nests
    -- have something to match against. Filled beside `targets` by
    -- Parun.Engine.Projection.View.targetViewsOfStackObject, through the same
    -- bounded `peers` reader `attachedToView` below takes -- an object target
    -- answers that reader and a player target answers
    -- Parun.Engine.Count.playerView.
    --
    -- LAZY on purpose: every stack object's view would otherwise project its
    -- targets whether or not any filter asks. Nothing forces this map but the
    -- atom that reads it.
    --
    -- A key of `targets` missing here is a target whose object is gone (CR
    -- 608.2b), and the atom answers False for it rather than guessing.
    targetViews :: Map.Map Recipient.Recipient View,
    -- CR 601.2c: how many targets the candidate has, an object counted once per
    -- instance of the word "target" that chose it -- the ARITY `targets` above
    -- forgets by taking the union. Filled beside it by
    -- Parun.Engine.Projection.View.targetCountOfStackObject; zero wherever
    -- `targets` is empty.
    targetCount :: Natural.Natural,
    -- Which object this view is OF. Nothing for a printed card off the
    -- battlefield, which is not an object -- so IsSource is vacuously False
    -- there, the same posture power and controller already take.
    identity :: Maybe ObjectId.ObjectId,
    -- Which PLAYER this view is of, when the candidate is a player rather than
    -- an object (CR 115.1's "target opponent"). Nothing for every object view --
    -- so IsPlayer is vacuously False there, and every object-shaped field above
    -- is vacuously False on a player view. The two candidate kinds share one
    -- View type rather than splitting it, because Filter.matches folds And/Or/Not
    -- over whatever it is given and would otherwise need two trees.
    playerIdentity :: Maybe PlayerId.PlayerId,
    -- CR 508.1k: is this candidate an attacking creature right now? Not a
    -- characteristic (CR 109.3 says so in as many words), so it is read from
    -- TurnRegisters.combat rather than from a projection, or for an object that has
    -- left off CR 608.2h's record of it (Parun.Engine.Count.lastKnownView). False
    -- for every candidate with no combat status to read: a printed card off the
    -- battlefield, a player, a cast's snapshot -- the vacuous posture power and
    -- controller take.
    attacking :: Bool,
    -- CR 506.5 / 506.6: among which attackers is this candidate attacking alone
    -- right now? Read off the same map as `attacking`, and empty wherever that
    -- is False.
    attackingAlone :: Set.Set AloneAmong.AloneAmong,
    -- CR 508.1b: WHICH PLAYER is this candidate attacking? Read from
    -- TurnRegisters.combat like `attacking` above and off the same map, but off its
    -- VALUE rather than its keys: Combat.attackers records what each attacker was
    -- announced as attacking.
    --
    -- Nothing for every candidate `attacking` is False for, and ALSO for an
    -- attacking creature whose AttackTarget is a planeswalker or a battle. That
    -- narrowing is the point: CR 509.1a and CR 802.4a both keep "that player"
    -- apart from "a planeswalker they control", so this field is CR 508.1b's
    -- player and never CR 508.5's defending player (Parun.Engine.Defender).
    --
    -- An attack look-back's member answers whom it was declared attacking,
    -- `attacking` or not (Parun.Engine.Count.snapshotView, Ramses, Assassin
    -- Lord).
    attackingPlayer :: Maybe PlayerId.PlayerId,
    -- CR 508.1b: WHICH planeswalker is this candidate attacking, and WHO CONTROLS it? The
    -- same map's value as `attackingPlayer` above, read off its other arm and then
    -- followed to a controller -- so the two fields are disjoint by construction
    -- and each is CR 509.1a's own subject rather than CR 508.5's defending player.
    --
    -- The CONTROLLER, which is the seat CR 508.1b names and CR 613.1b's layer 2
    -- can move, and never CR 108.3's owner. Nothing for every candidate
    -- `attacking` is False for, and for an attacking creature whose AttackTarget
    -- is a player or a battle.
    attackingPlaneswalker :: Maybe (ObjectId.ObjectId, PlayerId.PlayerId),
    -- CR 508.1b: the view of the BATTLE this candidate is attacking. The same
    -- map's third arm, whole because its holders come apart: CR 310.12a puts a
    -- Siege's protector among its controller's opponents, so the two seats
    -- differ on every Siege. Nothing for every candidate `attacking` is False
    -- for, and for an attacking creature whose AttackTarget is a player or a
    -- planeswalker that is no battle.
    attackingBattle :: Maybe View,
    -- CR 508.3b / 805.10c: the attacking players who DECLARED an attack at this
    -- candidate this COMBAT PHASE, empty if none did. Read from
    -- TurnRegisters.combat like `attacking`, off Combat.declaredAttackedBy -- the
    -- half of the record `declaredAttackerThisCombat` below reads the other half
    -- of. A LOOK-BACK read within the phase, so CR 506.4's removal from combat
    -- leaves it standing.
    --
    -- The one combat field a PLAYER candidate can answer, which is CR 508.3b's
    -- own subject list ("a player, planeswalker, or battle"). Filled from the
    -- board by Parun.Engine.Count.playerView for that candidate, exactly as
    -- `dealtDamageThisTurn` below is and for its reason: this builder holds a
    -- PlayerId and no board.
    declaredAttackedBy :: Set.Set PlayerId.PlayerId,
    -- CR 509.1g: is this candidate a blocking creature right now? Read from
    -- TurnRegisters.combat alongside `attacking` -- but from the OTHER map:
    -- Combat.blockers is keyed by attacker, and a blocking creature is a MEMBER
    -- of some attacker's set.
    blocking :: Bool,
    -- CR 506.5: is it blocking, and no other creature?
    blockingAlone :: Bool,
    -- CR 509.1h: is this candidate a blocked or an unblocked creature right
    -- now, or neither -- not attacking, or blockers not yet declared? Read from
    -- TurnRegisters.combat like the two above, and off the same map `blocking`
    -- reads -- but from its KEYS, which is Parun.Engine.Combat.isBlocked's
    -- question and never `blocking`'s.
    blockStatus :: Maybe BlockStatus.BlockStatus,
    -- CR 509.1g: the creatures blocking this candidate right now, the member set
    -- Combat.blockers keeps under its key. Empty wherever `blockStatus` is not
    -- Just Blocked.
    blockers :: Set.Set ObjectId.ObjectId,
    -- CR 509.1g: the attacking creatures this candidate is blocking right now,
    -- `blockers` read from the other side: the keys of Combat.blockers whose
    -- member set holds it. Empty for a creature blocking nothing, and for one
    -- whose every attacker has left combat (Combat.blockingNothing), which
    -- `blocking` still counts. Count.lastKnownView answers it for a departed
    -- blocker from LastKnown.blocking (CR 603.10a).
    blocked :: Set.Set ObjectId.ObjectId,
    -- CR 702.22c / 702.22f: the other creatures still attacking in this
    -- candidate's band, through Game.bandmatesOf. Empty for a creature in no
    -- band. Count.lastKnownView answers it for a departed attacker from
    -- LastKnown.bandmates (CR 608.2h).
    bandmates :: Set.Set ObjectId.ObjectId,
    -- CR 509.1g: `blocked`'s attackers as views, through `peers`, for IsBlocking
    -- Just's nest. Lazy in its spine for `attachedViews`' reason.
    blockedViews :: [View],
    -- CR 608.2i: did this candidate attack, enlist or block earlier this turn?
    -- Unlike `attacking` not even a present state: it is a look-back read of the
    -- turn-scoped GameEvent log. Every role a declaration answers, so an attack
    -- puts @Attacked@ in with and without its announced kind, and with and
    -- without its defending player (CR 506.2).
    --
    -- LAZY, like `attachedToView` below but for a plainer reason: filling it
    -- folds the whole turn's event log, and nothing forces it unless a Filter
    -- actually contains DeclaredThisTurn. That is a cost argument rather than
    -- the recursion hazard that field records.
    --
    -- The roles that carry no partner; `blocksThisTurn` answers those that do.
    -- Each beside the narrowest window its declaration falls in (`windowReaches`).
    declaredThisTurn :: Set.Set (AttackWindow.AttackWindow, DeclaredRole.DeclaredRole PlayerId.PlayerId Void.Void),
    -- CR 509.3b / 509.3d / 608.2i: each block this candidate was part of this
    -- turn, by its role in it, with the partner as it stood at the block
    -- (Parun.Engine.Count.blocksThisTurn), beside the narrowest window the
    -- block falls in (`windowReaches`) and the narrowest roads (`roadsReach`). LAZY for `declaredThisTurn`'s reason, and in its spine
    -- for `attachedViews`'.
    blocksThisTurn :: [(AttackWindow.AttackWindow, BlockRoads.BlockRoads, BlockRole.BlockRole, View)],
    -- CR 508.1a: the players during whose own most recent turn this candidate
    -- was declared as an attacker (Game.attackedInOwnLastTurns). Keyed rather
    -- than one answer, `arrivalSinceOwnLastTurn`'s reason: the
    -- AttackedInControllersLastTurn atom asks the CONTROLLER's turn, and a
    -- caller may re-aim `controller` after the builder ran. LAZY for
    -- `declaredThisTurn`'s reason.
    attackedInOwnLastTurns :: Set.Set PlayerId.PlayerId,
    -- CR 508.1a-d: could this candidate have been declared as an attacker in
    -- one of this turn's declare attackers steps? Membership of
    -- TurnRegisters.couldAttackThisTurn.
    couldAttackThisTurn :: Bool,
    -- CR 508.1a: was this candidate DECLARED as an attacker this COMBAT PHASE?
    -- Read from TurnRegisters.combat like `attacking`, and off a different field of
    -- it: CR 506.4 removal ends the attacking and leaves the
    -- declaration standing, and CR 508.1k writes `attacking` only after CR
    -- 508.1j's payment while this is written before it.
    declaredAttackerThisCombat :: Bool,
    -- CR 509.1a: the same question on CR 509's side, and the same relationship
    -- to `blocking` that the field above has to `attacking` -- with CR 509.1g in
    -- place of CR 508.1k.
    declaredBlockerThisCombat :: Bool,
    -- CR 506.7: did an effect require this candidate to attack as this combat
    -- phase's attackers were declared? Membership of Combat.hadToAttack.
    hadToAttackThisCombat :: Bool,
    -- | CR 701.15b: is the candidate goaded? Object.goadedBy or PC.goadedBy
    -- non-empty.
    goaded :: Bool,
    -- CR 121.1, 701.17a, 701.25a: how this candidate left a library earlier this turn.
    -- LAZY for `declaredThisTurn`'s reason -- nothing forces it unless a Filter
    -- contains LeftLibraryThisTurn.
    leftLibraryThisTurn :: Set.Set LibraryDeparture.LibraryDeparture,
    -- CR 120.1 / 608.2i: was this candidate DEALT DAMAGE earlier this turn? The
    -- same log the two fields above read, and LAZY for their reason -- nothing
    -- forces it unless a Filter contains DealtDamageThisTurn.
    --
    -- Deliberately not Object.damage: CR 120.6 removes marked damage on a
    -- regeneration, CR 701.69a heals it away and CR 120.3d/120.3e mark none at
    -- all for a wither or infect source, so the marks are a strict subset of
    -- what was dealt. The events themselves, so a source filter can judge
    -- each source as it dealt the damage (dealtByView).
    dealtDamageThisTurn :: [DamageEvent.DamageEvent],
    -- CR 120.1 / 608.2i: the same for every EARLIER turn, off
    -- Game.damageBeforeThisTurn, which Lookback.AsThisObject joins to
    -- `dealtDamageThisTurn`. An object's are by its id (CR 400.7); a player is
    -- the same throughout. Lazy for its reason.
    dealtDamageBeforeThisTurn :: [DamageEvent.DamageEvent],
    -- CR 119.3 / 608.2i: did this PLAYER candidate lose life earlier this
    -- turn? Filled by Parun.Engine.Count.playerView, `dealtDamageThisTurn`'s
    -- posture; False for every object, which has no life total.
    lostLifeThisTurn :: Bool,
    -- CR 700.10: was this candidate the source of an ability activated this
    -- turn? Read off TurnRegisters.activationsThisTurn, and LAZY for
    -- `declaredThisTurn`'s reason -- nothing forces it unless a Filter contains
    -- ActivatedThisTurn.
    activatedThisTurn :: Bool,
    -- CR 603.2 / 608.2i: what this candidate did earlier this turn, as the object
    -- it is now, read off the turn's log (Game.permanentActOf); LAZY for
    -- `declaredThisTurn`'s reason.
    actedThisTurn :: Set.Set PermanentAction.PermanentAction,
    -- CR 400.7 / 608.2i: the zone change earlier this turn that made this
    -- candidate the object it is now, if there was one (Game.arrivalThisTurn).
    -- The same log again, and LAZY for its reason -- nothing forces it unless a
    -- Filter contains EnteredThisTurn.
    arrivalThisTurn :: Maybe MovedBetween.MovedBetween,
    -- CR 400.7 / 608.2i: the same arrival over every turn since each player's
    -- own most recent turn ended, keyed by that player
    -- (Game.arrivalSinceOwnLastTurn); a player it is not within has no key.
    -- Keyed rather than one answer because EnteredThisTurn's SinceOwnLastTurn
    -- window turns on the perspective, which the builders that fill this field
    -- do not hold. LAZY for `arrivalThisTurn`'s reason.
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
    -- earlier this turn? The same log the fields above read, and LAZY for their
    -- reason -- nothing forces it unless a Filter contains ActedOnThisTurn.
    --
    -- The OBJECTS rather than a Bool, because the relation has two ends: this
    -- half is the candidate's, and the other end -- which Vehicle the card means
    -- by "it" -- is the source on the Context, which the builders that fill this
    -- field do not hold. Context.sourceActedOn is the same half for the source.
    actedOnThisTurn :: Set.Set (PairedAction.PairedAction, ObjectId.ObjectId),
    -- CR 702.51c: which spells did this candidate convoke earlier this turn, and
    -- which permanents did those spells become? The same log the fields above
    -- read, and LAZY for their reason -- nothing forces it unless a Filter
    -- contains ConvokedSourceThisTurn.
    --
    -- The two ends of rule 702.51c's relation are split the way
    -- `actedOnThisTurn` above splits rule 702.122c's: this half is the
    -- candidate's, and the "it" the card names is the source on the Context. The
    -- PERMANENTS are in the set beside the spells because a spell is gone by the
    -- time its own entry trigger resolves (CR 400.7d).
    convokedThisTurn :: Set.Set ObjectId.ObjectId,
    -- CR 602.2b / 601.2h: which sources' activated abilities was this
    -- candidate tapped to pay for earlier this turn, each beside the keyword
    -- whose cost it paid (CR 702.171c's saddling)? `actedOnThisTurn` above's
    -- shape and laziness, and a field of its own so a saddler never satisfies
    -- ActedOnThisTurn.
    tappedToPayThisTurn :: Set.Set (ObjectId.ObjectId, Maybe KeywordFamily.KeywordFamily),
    -- CR 122: how many counters of each kind moved on this candidate earlier
    -- this turn, each kind beside its putter (CR 122.6a) on the Right or, for a
    -- removal, its CounterChange.remover on the Left? Every
    -- GameEvent.CountersPut and GameEvent.CountersRemoved naming it, summed,
    -- LAZY for `actedOnThisTurn`'s
    -- reason; countersMoved relates the mover to the perspective, which the
    -- builders that fill this field do not hold.
    countersMovedThisTurn :: Map.Map (Either (Maybe PlayerId.PlayerId) PlayerId.PlayerId, CounterKind.CounterKind Keyword.Type.Keyword) Natural.Natural,
    -- CR 120.1 / 608.2i: whom did this candidate deal damage to earlier this
    -- turn? Every recipient of a GameEvent.DamageDealt it was the source of,
    -- each beside that event's CR 510 / 608 kind and the recipient's card types
    -- as it was dealt the damage (CR 120.3) and whether it was dealt during the
    -- combat phase in progress (CR 506.1), LAZY for `actedOnThisTurn`'s
    -- reason; DealtDamageTo compares them against the party, the
    -- kind and the window the card names.
    dealtDamageTo :: Set.Set (Recipient.Recipient, DamageKind.DamageKind, Set.Set CardType.CardType, Bool),
    -- CR 120.1 / 400.7: the same answer for every EARLIER turn this candidate
    -- has been this object, off Game.damageBeforeThisTurn, which
    -- Lookback.AsThisObject joins to `dealtDamageTo`. Lazy for its reason.
    dealtDamageEarlier :: Set.Set (Recipient.Recipient, DamageKind.DamageKind, Set.Set CardType.CardType),
    -- CR 302.6: has this candidate's CONTROLLER controlled it continuously since
    -- their most recent turn began? Read from Object.sickness, the field CR
    -- 302.6's own gates on attacking and the tap symbol are read from, and
    -- compared against the PROJECTED controller so that layer 2 moving the seat
    -- and Parun.Engine.Summoning.checkControlContinuity clearing the settle agree.
    controlledSinceTurnBegan :: Bool,
    -- CR 303.4 / 110.1 / 701.3a: the HOST this candidate is attached to, viewed
    -- as a candidate in its own right, so that AttachedTo's nested Filter has
    -- something to be evaluated against. Not a characteristic either (CR 109.3):
    -- the attachment comes off Object.attachedTo, and only the host's half of
    -- the answer is projected.
    --
    -- Nothing where the candidate is attached to nothing, to a PLAYER (CR
    -- 303.4's other destination, which Recipient.objectOf rejects), or to an
    -- object that is no longer on the battlefield and so is no longer a
    -- permanent -- the stale window CR 704.5m closes on the next
    -- state-based-action pass.
    --
    -- Recursive, and therefore LAZY. Deciding Just from Nothing costs no
    -- projection at all; only reaching INSIDE the host's view does, and
    -- Projection.viewOfCharacteristics is itself called from inside
    -- Projection.affectsGiven while a projection is being computed. So
    -- `AttachedTo (And [])` forces nothing beyond the attachment, and a nest that
    -- names a characteristic forces exactly one further projection per link.
    --
    -- Laziness is the COST argument and not the termination one. What makes a
    -- forced nest terminate is that the builder is handed a reader bounded at
    -- its caller's own depth (Projection.viewOfCharacteristics' `hosts`), so a
    -- nest reached from inside the fold reads the host through that fold's
    -- layers rather than re-entering `gather`. A nest inside a nest descends the
    -- filter, which is finite, so an attachment CYCLE terminates too.
    --
    -- View has no derived Eq, Ord or Show, and this field is why: attachments
    -- can form a cycle (CR 303.4d bars only an Aura enchanting itself), and a
    -- structural walk would not terminate on one. Nothing needed
    -- them -- no type embeds a View, so no derived instance depended on them
    -- either.
    attachedToView :: Maybe View,
    -- CR 400.7 / 608.2h: the object this candidate was before the move that made
    -- it, as its last known information shows it (Count.departedAs). The same log
    -- `leftLibraryThisTurn` reads, and LAZY for that field's reason.
    beforeMoveView :: Maybe View,
    -- CR 303.4b / 301.5a read the other way: the permanents attached TO this
    -- candidate, each viewed as a candidate in its own right, so that
    -- HasAttached's nested Filter has something to be evaluated against. The
    -- reverse of the index `attachedToView` above reads, and gathered by sweeping
    -- the battlefield for the permanents whose Object.attachedTo names this one --
    -- parun stores the attachment on the ATTACHED permanent, so there is nothing to
    -- look up from this side.
    --
    -- A LIST rather than a Set or a Seq. View has no Eq or Ord (see
    -- `attachedToView`), so a Set is not available; and a list is lazy in its
    -- SPINE as well as its elements, which is what keeps the battlefield sweep off
    -- a filter that never names the atom. Order carries nothing -- HasAttached
    -- asks CR 303.4b's existential and nothing indexes the field.
    --
    -- Empty where nothing is attached, and where the candidate is a player (CR
    -- 303.4b's other enchantable): this builder holds a PlayerId and no board
    -- to sweep, so Parun.Engine.Count.bakePerspective answers HasAttached for a
    -- player candidate instead, ahead of this field ever being read. Narrowed
    -- to attachers on the BATTLEFIELD, as `attachedToView` narrows its host and
    -- for CR 110.1's reason:
    -- an object that has left is no longer a permanent and no longer attached to
    -- anything, the stale window CR 704.5m closes on the next state-based-action
    -- pass. A departed candidate's are instead what was attached as it left,
    -- each as it last existed (Count.lastKnownView, CR 603.10a).
    --
    -- Recursive, and therefore LAZY, for `attachedToView`'s reason and with its
    -- termination argument unchanged: the elements come from the same `peers`
    -- reader, bounded at the caller's own depth
    -- (Projection.viewOfCharacteristics' peers), so an attacher reached from
    -- inside the layer fold is read through that fold's layers rather than by
    -- re-entering `gather`. Descending into a nest descends the FILTER, which is
    -- finite, so an attachment cycle terminates too.
    attachedViews :: [View],
    -- CR 701.3a / 301.5a / 303.4b: WHICH object or player this candidate is
    -- attached to, for IsAttachedTo to compare against its anchor -- the
    -- recipient and not a Bool, because the atom's answer depends on the match's
    -- context and this record is built once per candidate.
    --
    -- Nothing where Object.attachedTo is. Reads no second projection, so unlike
    -- `attachedToView` it needs no laziness argument -- a recipient is not a
    -- characteristic. Deliberately NOT narrowed to a host on the battlefield the
    -- way `attachedToView` is; see
    -- Parun.Engine.Projection.View.viewOfCharacteristics. For an object that has
    -- left, the host it had as it left (Parun.Types.LastKnown.host).
    attachedTo :: Maybe Recipient.Recipient,
    -- CR 701.3a: could the SUBJECT of the attach now being performed -- the
    -- permanent an Effect.AttachTarget is moving -- legally be attached to this
    -- candidate?
    --
    -- The one field here whose answer depends on something other than the
    -- candidate ALONE, which is why it lives in the per-candidate View rather than
    -- in Context: it needs the subject's enchant ability (CR 702.5a) AND the
    -- candidate's projected characteristics, so it has a different answer per
    -- candidate. Context.sourceMeasures is the other half of that division -- one
    -- reading of the source, the same for every candidate in the match. Parun.Engine.Attach.hostsAmong is the only
    -- site that fills it, from Attach.attachmentFor -- the same function that
    -- performs the move, so the offer and the move cannot disagree.
    --
    -- False everywhere else, and that is not a lost distinction: outside an attach
    -- there is no subject for the question to be about. A Filter that named the
    -- atom from any other position would read that vacuous False, so no card is
    -- allowed to -- Parun.CardSpec rejects it in every Filter position a card has.
    -- No card position is exempt: Effect.AttachTarget's destination is the one
    -- that MAY hold it, and CR 303.4k's is not, because there the enchant-ability
    -- conjunct is the rule's rather than the card's (Attach.turnUpHosts).
    -- The question with the two roles SWAPPED -- a candidate that could be
    -- attached to a fixed host -- is `canAttachToSubject` below rather than a
    -- widening of this field.
    canHostSubject :: Bool,
    -- CR 701.3a read the other way: could THIS CANDIDATE legally be attached to
    -- the object the surrounding instruction fixes -- Auratouched Mage's "an Aura
    -- card that could enchant it", where the host is fixed and the Aura varies?
    --
    -- `canHostSubject` above with the roles swapped, and here for the same reason
    -- it is: the answer needs the candidate's enchant ability (CR 702.5a) AND the
    -- fixed host's projected characteristics, so it differs per candidate.
    -- Parun.Engine.Resolve's Effect.Search arm is the only site that fills it,
    -- from Parun.Engine.Attach.attachableWithLastKnown -- whose live half is the
    -- same function that performs the move, and whose other half is CR 608.2h's
    -- reading of a host that has left the battlefield; a player host asks
    -- Attach.entryAttachmentFor alone. Which object or player is fixed is
    -- Parun.Types.Search.subject, the source or a bound slot.
    --
    -- LAZY, for attachedToView's cost reason: filling it projects the candidate
    -- and sweeps the battlefield for the fixed host's admission, so a search
    -- filter that never names the atom pays nothing.
    --
    -- False everywhere else, and that is not a lost distinction: outside a search
    -- no instruction fixes a host for the question to be about. Parun.CardSpec
    -- rejects the atom in every Filter position but a search's, the treatment
    -- `canHostSubject` already gets.
    canAttachToSubject :: Bool,
    -- CR 608.2d: could this candidate be put onto the battlefield under some
    -- player still in the game? LAZY, for canAttachToSubject's cost reason.
    -- Parun.Engine.Resolve.Common.asEntrant alone fills it, for a RepeatIf's
    -- condition and a ChosenCardFromAmong's filter; False everywhere else, and
    -- Parun.FilterPositionLintSpec keeps a card from asking it anywhere else.
    canEnterBattlefield :: Bool,
    -- CR 111.1 / 111.6: is this candidate a token rather than a card? Read from
    -- Object.source (Parun.Engine.Game.isToken), never from a projection -- CR 111.3 makes
    -- a token's effect-defined characteristics equivalent to printed ones, so no
    -- characteristic axis distinguishes the two and no CR 613 layer can change the
    -- answer. False for every candidate with no object behind it.
    token :: Bool,
    -- CR 108.2: is this candidate a card? Read from Object.source
    -- (Parun.Engine.Game.isCardObject) for `token` above's reason. False for a
    -- token, a copy, an ability, an emblem and every candidate with no object
    -- behind it.
    isCard :: Bool,
    -- CR 903.3: is this candidate a card designated as a commander? Read from
    -- Parun.Engine.Commander.isCommander, never from a projection -- rule
    -- 903.3's designation is an attribute of the card fixed before the game
    -- begins, so no CR 613 layer can change the answer, `token` above's posture.
    -- False for every candidate with no object behind it.
    commander :: Bool,
    -- CR 113.3b: is this candidate an ACTIVATED ability on the stack, rather
    -- than CR 113.3c's triggered one? Read from Object.source
    -- (Parun.Engine.Game.activatedAbilityFacts) exactly as `token` above is, and
    -- never from a projection: which kind of ability an object is is no
    -- characteristic (CR 109.3), so no CR 613 layer can change the answer.
    --
    -- Nothing for every candidate that is not an ability on the stack: a
    -- permanent, a spell, a player, a printed face, an event snapshot. Each
    -- builder says so at its own site. Otherwise the facts IsActivatedAbility's
    -- criteria ask of it (abilityMeets).
    activatedAbility :: Maybe AbilityFacts.AbilityFacts,
    -- CR 602.2b: the mana in an activated ability's activation cost, its analog
    -- of a spell's mana cost, which ManaCostHasSymbol reads beside `manaCost`
    -- (Unbound Flourishing's "that ability's activation cost contains {X}").
    -- Read off Object.source as `activatedAbility` above is, and Nothing
    -- wherever it is, or where the cost has no mana.
    activationCost :: Maybe ManaCost.ManaCost,
    -- CR 113.1c: is this candidate an ability on the stack AT ALL, of either of
    -- CR 113.3's kinds? The field above widened, filled from the same record
    -- (Parun.Engine.Game.isAbility) and never from a projection, for the same
    -- reason: which kind of object an object is is no characteristic (CR 109.3).
    --
    -- False for every candidate that is not an ability on the stack, each
    -- builder saying so at its own site.
    ability :: Bool,
    -- CR 114.5: is this candidate an emblem? Read from Object.source
    -- (Parun.Engine.Game.isEmblem) as the two fields above are, and CR 114.3
    -- makes it more than immutable -- an emblem has no characteristics but its
    -- abilities, so no CR 613 layer has anything here to write.
    --
    -- False for every candidate that is not an emblem. Each builder says so at
    -- its own site.
    emblem :: Bool,
    -- CR 113.7: the view of the object this ability came from, for
    -- Filter.FromSource's nest to be matched against. Filled only by
    -- Parun.Engine.Projection.View.viewOfCharacteristics, through CR 113.7a's last
    -- known information once the source has left. Nothing for every candidate
    -- that is not an ability on the stack, where the atom is vacuously False.
    abilitySource :: Maybe View,
    -- | CR 110.5a's tap status. Not a characteristic, so no projection writes it;
    -- read straight off the object.
    tapped :: Bool,
    -- | CR 110.5's other status category, and read exactly as `tapped` above is:
    -- status is not a characteristic (CR 110.5a), so no projection writes it and
    -- Parun.Engine.Projection.View.viewOfCharacteristics reads Object.facing straight
    -- off the object.
    --
    -- Scoped to NO zone there: CR 708.4 has a face-down SPELL carrying the same
    -- value as it is cast and while it waits on the stack (Goblin Maskmaker's
    -- "face-down spells"); Parun.Types.Facing says what else writes it.
    -- Never Object.exiledFaceDown, which CR 110.5d says has no correlation to
    -- this.
    --
    -- False for every candidate with no object behind it: a printed face, a
    -- player, an event snapshot. Each says so at its own site, bar a past cast's,
    -- which its event answers (Parun.Types.SpellWasCast.faceDown).
    faceDown :: Bool,
    -- | CR 708.12's "the characteristics of that object ignoring any continuous
    -- effects": the view of the CARD REPRESENTING the candidate, built off its
    -- printed face by Parun.Engine.Projection.View.viewOfCard, for
    -- Filter.RepresentedByCard's nest to be matched against.
    --
    -- Read through Parun.Engine.Game.faceUpFaceOf rather than Game.faceOf, which
    -- is the whole of what the atom buys: CR 708.2a's substitution lives in
    -- faceOf, so a projected read of a manifested land answers "2/2 creature" and
    -- this one answers "land". The same read CR 701.40b's special action takes at
    -- Parun.Engine.FaceDown.creatureCardCostOf.
    --
    -- `Maybe View` and never the candidate's own view, AttachedTo's
    -- `attachedToView` shape: an object with no card behind it -- a token, an
    -- ability on the stack, a player -- is represented by no card at all, and the
    -- atom is vacuously False there rather than falling back on a projection the
    -- rule excludes. Nothing at Parun.Engine.Projection.View.viewOfCard's own site too,
    -- where the candidate IS a printed face and a nest would recur forever.
    representedCard :: Maybe View,
    -- | CR 406.3's "exiled face down", which the line above is emphatically not:
    -- CR 110.5d says the two have no correlation, so this reads
    -- Object.exiledFaceDown and that one reads Object.facing.
    --
    -- Scoped to no zone, unlike `faceDown` above: Object.exiledFaceDown is
    -- per-incarnation state written only by the move into exile, and CR 400.7
    -- mints a fresh incarnation on the way out, so the field is False everywhere
    -- else without a zone test.
    --
    -- False for every candidate with no object behind it: a printed face, a
    -- player, an event snapshot. Each says so at its own site.
    exiledFaceDown :: Bool,
    -- | CR 702.185b / 702.143c: the exile marks the candidate carries, read
    -- live off Object.warped and Object.foretold. CR 400.7's new incarnation
    -- clears the first; Parun.Engine.Cast carries the second onto the spell a
    -- foretold card is cast as. Empty for every candidate with no object
    -- behind it, `exiledFaceDown`'s posture. Filter.HasExileMark and
    -- Parun.Engine.Quantity's WasForetold arm are the readers.
    exileMarks :: Set.Set ExileMark.ExileMark,
    -- | CR 701.27h's "transformed permanent": a double-faced permanent on the
    -- battlefield with its back face up. Not a characteristic either (CR
    -- 712.6c/e make which face is up the thing characteristics are read off), so
    -- no projection writes it -- Parun.Engine.Projection.View.viewOfCharacteristics
    -- reads the CURRENT face off the object and the battlefield off the board.
    --
    -- False for every candidate with no object on the battlefield behind it: a
    -- printed face, a player, an event snapshot. Each says so at its own site,
    -- and none of the three is a lost distinction -- CR 701.27h asks about a
    -- permanent, and none of them is one.
    transformed :: Bool,
    -- CR 712.1: is this candidate represented by a double-faced card or token?
    -- Read off the card behind Object.source (Parun.Engine.Game.isDoubleFacedCard),
    -- never the projection, `token` above's reason and CR 701.27d's first
    -- Example: a Clone copying a double-faced permanent is one-faced. False for
    -- a candidate with no card behind it. Filter.IsDoubleFaced is the reader.
    doubleFaced :: Bool,
    -- | CR 122.1: the counters on the candidate, counted per kind. Not a
    -- characteristic -- CR 109.3's list has no counters in it -- so no projection
    -- writes it, and it deliberately survives ALONGSIDE the power and toughness
    -- CR 613.4c derives from it, because "does it have a +1/+1 counter" and "is
    -- its power 3" are different questions with different answers.
    --
    -- Read by Parun.Engine.Quantity's ObjectCounters arm. SUPPLIED by the
    -- caller rather than looked up here, the posture `controller` already takes,
    -- which is what lets Parun.Engine.Projection.viewWithLastKnown hand over CR
    -- 608.2h's record for an object whose id names nothing.
    --
    -- Empty for every candidate with no counters to read: a printed card outside
    -- the game, a player, a spell that was cast. An event snapshot of a MOVE
    -- is not one of them -- CR 608.2i looks back at what the object HAD, which
    -- Parun.Engine.Count.snapshotView answers off the same CR 608.2h record. Its
    -- CARD shape is the exception and reads the object that ARRIVED, which has
    -- only the counters an ability kept on it (CR 122.2).
    counters :: Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Natural,
    -- | CR 123.1 / 123.4: what each sticker on the candidate says, in placement
    -- order. Off the object: CR 123.1 keeps stickers out of the copiable values.
    stickers :: Seq.Seq StickerContent.StickerContent,
    -- CR 701.54a-b: which player this candidate is the Ring-bearer FOR, or Nothing
    -- for the overwhelming majority of permanents, which carry no such
    -- designation. Read straight off Object.ringBearerFor -- CR 701.54b makes it a
    -- designation rather than a characteristic, so no projection writes it, and
    -- the field remembers the player rather than being a bare flag because CR
    -- 701.54a ends the designation when another player gains control (see
    -- Parun.Engine.Ring.endOnControlChange).
    --
    -- Nothing for every candidate with no object to read it off: a printed card
    -- off the battlefield, a player, an event snapshot -- the vacuous posture
    -- power and controller already take.
    ringBearerFor :: Maybe PlayerId.PlayerId,
    -- CR 702.95b: which creature this candidate is paired with, and under whom.
    -- Read straight off Object.paired, for ringBearerFor's reason -- CR 702.95b
    -- makes pairing a record on the permanent rather than a characteristic, so no
    -- projection writes it.
    --
    -- Nothing for every candidate with no object to read it off: a printed card
    -- off the battlefield, a player, an event snapshot -- ringBearerFor's vacuous
    -- posture, and CR 702.95e leaves nothing paired off the battlefield anyway.
    paired :: Maybe Pairing.Pairing,
    -- Which of Parun.Types.Designation's marks does this candidate have? Read
    -- straight off Object.designations, for ringBearerFor's reason -- the rules
    -- behind that type make each a designation rather than a characteristic, so no
    -- projection writes it -- and a Set rather than a Maybe because none of them
    -- names a player.
    --
    -- Empty for every candidate with no object to read it off: a printed card off
    -- the battlefield, a player, an event snapshot -- the vacuous posture `tapped`
    -- and `token` already take. A departed permanent's are CR 608.2h's record's
    -- (Count.lastKnownView).
    --
    -- Read by this module's own Filter.HasDesignation arm (Aragorn, Hornburg
    -- Hero's trigger, Rune-Brand Juggler's sacrifice cost) and by
    -- Parun.Engine.Quantity's HasDesignation arm (renown's intervening "if",
    -- monstrosity's clause condition, Repeat Offender's, and both of Case of the
    -- Ransacked Lab's). What CR 701.60c hangs off `Suspected` does NOT come
    -- through here:
    -- Parun.Engine.Projection.designationGathered and
    -- Parun.Engine.CombatRestriction.inForce hold no view and read the object
    -- directly.
    designations :: Set.Set Designation.Designation,
    -- CR 701.37c: what value did each of this candidate's marks get set with?
    -- Read straight off Object.designationValues, and empty where there is no
    -- object to read it off, both for the reasons `designations` above gives. Its
    -- one reader is Parun.Engine.Quantity's DesignationValue arm, answering Hydra
    -- Broodmaster's token count and the tokens' own printed box.
    --
    -- A number beside the Set rather than inside it, `classLevel` below's reason:
    -- membership and the value are asked by different atoms, and only
    -- "monstrosity X" sets one at all.
    designationValues :: Map.Map Designation.Designation Natural.Natural,
    -- CR 706.8a: the die results stored on this candidate for the abilities it
    -- has now (CR 607.5, Parun.Engine.Game.acquisitionOf), read off
    -- Object.storedResults and empty where there is no object to read it off,
    -- `designationValues` above's route. Its one reader is Parun.Engine.Quantity's
    -- StoredResultsOfSameValue arm (Centaur of Attention).
    storedResults :: Map.Map StoredResult.StoredResult Natural.Natural,
    -- The result the die this candidate IS shows, read off Object.die and
    -- Nothing where there is no object or no die, `storedResults` above's route.
    -- Its one reader is Parun.Engine.Quantity's ItsDieResult arm.
    dieResult :: Maybe Natural.Natural,
    -- CR 717.2b: the level designation on this candidate, or Nothing for the
    -- overwhelming majority of permanents, which have never been given one. Read
    -- straight off Object.classLevel, for `designations` above's reason -- rule
    -- 717.2b makes it a designation rather than a characteristic, so no projection
    -- writes it -- and a Maybe rather than a member of that Set because it is a
    -- NUMBER, which is also why it needs its own field rather than a fifth
    -- Parun.Types.Designation constructor with a `designationValues` entry: CR
    -- 717.2d gives an unlevelled permanent a level, where an unset mark has no
    -- value (see Parun.Types.Designation).
    --
    -- CR 717.2d's "treated as though its level is 1" is deliberately NOT applied
    -- here: this field reports the mark, and Parun.Engine.Quantity's ClassLevel arm
    -- defaults at the read, so the one asker the rule speaks to is the one place
    -- that defaults.
    --
    -- Nothing for every candidate with no object to read it off: a printed card
    -- off the battlefield, a player, an event snapshot -- the vacuous posture
    -- `ringBearerFor` above takes.
    classLevel :: Maybe ClassLevel.ClassLevel,
    -- CR 709.5c: the halves holding an unlocked designation, read live off
    -- Object.unlockedHalves. Empty for every candidate with no permanent to read
    -- it off, classLevel's posture; LastKnown files none, and no printed card
    -- counts a departed Room's doors.
    unlockedHalves :: Set.Set RoomHalf.RoomHalf,
    -- CR 709.5c: the halves WITHOUT that designation, the complement of the
    -- above among the halves the object has (Game.halvesOf), on the battlefield
    -- only -- Parun.Engine.Room.lockedHalves' gate. Empty wherever
    -- unlockedHalves is, and for a permanent with no halves.
    lockedHalves :: Set.Set RoomHalf.RoomHalf,
    -- CR 601.2b: how many times was each optional additional cost a keyword of
    -- this candidate offers declared? Read off Object.paidCosts, or off
    -- LastKnown.paidCosts for an object that has left its zone (CR 608.2h), and
    -- empty for a printed card, a player or a cast's snapshot. Its readers are
    -- Parun.Engine.Quantity's TimesPaid arm, answering Burst Lightning's clause
    -- conditions, Gnarlid Pack's count, Sunscape Battlemage's "kicked with its
    -- {1}{G} kicker" and CR 702.157a's and CR 702.175a's enters triggers, and
    -- Filter.Paid, answering Hallar, the Firefletcher's "if that spell was kicked".
    --
    -- Not a designation of a PERMANENT as that field holds -- rule 702.33d
    -- designates the SPELL -- but it comes through the view for the same reason
    -- those do: the reader holds a view and not a board. It is nonetheless filled
    -- for a permanent a kicked spell became, which is CR 400.7d's exception to
    -- the forgetting (see Parun.Types.Object).
    paidCosts :: Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Natural),
    -- CR 702.104b: did the opponent rule 702.104a's tribute ability let this
    -- candidate's controller choose have it enter with the +1/+1 counters? Read
    -- off Object.tributePaid, and False where there is no live object -- rule
    -- 702.104a's ability functions only as the creature ENTERS, so the only
    -- reader (Parun.Engine.Quantity's TributeWasPaid arm, answering Snake of the
    -- Golden Grove's intervening "if") asks it of a permanent that is still there.
    tributePaid :: Bool,
    -- CR 601.2b / 400.7d: the keyword whose candidate cost this candidate was
    -- cast for, read off Object.castUsing, or LastKnown.castUsing for an object
    -- that has left its zone (CR 608.2h).
    -- Parun.Engine.Quantity's CastUsing arm and Filter.Paid are the readers.
    castUsing :: Maybe Keyword.Type.Keyword,
    -- CR 400.7 / 608.2h: the keyword whose ability put this candidate onto the
    -- battlefield, read off Object.enteredUsing, or LastKnown.enteredUsing for
    -- an object that has left it. Filter.EnteredUsing is the reader.
    enteredUsing :: Maybe Keyword.Type.Keyword,
    -- CR 719.3c / 719.3d: is this candidate a prototyped spell, or a permanent
    -- that was one, or a copy of either? PC.prototyped off the projection, which
    -- is how a Clone of one answers (its own Object.prototyped is False), or'd
    -- with Object.prototyped, which a spell copy carries (CR 707.10) and which
    -- answers for an original whose copiable values are something else's.
    -- Filter.IsPrototyped is the reader.
    prototyped :: Bool,
    -- CR 723.3c / 723.3d: was this candidate cast as a prepare spell, or is it a
    -- copy of one? Read off Object.castPrepared, and False where there is no live
    -- object, as `tributePaid` above. Filter.IsPreparedSpell is the reader.
    preparedSpell :: Bool,
    -- CR 700.2 / 700.2d / 700.2e: for a modal spell, how many times its
    -- controller chose a mode for it, repeats counted, 0 when another player
    -- chose; Nothing for every other candidate.
    -- Filter.IsModal and Measure.ModesChosen are the readers.
    modesChosen :: Maybe Natural.Natural,
    -- CR 601.2i: for a spell, its place among every spell any player cast this
    -- turn, itself included; Nothing for an object that was never cast (CR
    -- 707.10's copy) and for a permanent, whose id is not the spell's (CR
    -- 400.7). Measure.CastOrdinal is the reader.
    castOrdinal :: Maybe Natural.Natural,
    -- CR 716.2a / 721.2a / 723.2a: the layouts whose inset frame this candidate
    -- has, used or not -- a spell cast as its Adventure included, CR 716.3b
    -- leaving it those characteristics. A copiable value (CR 716.2b), so a Clone
    -- of an adventurer has one: Count.insetFramesOf over the copiable values, and
    -- empty where there are none. Filter.HasInsetFrame is the reader;
    -- data/scenarios/mysterious-pathlighter-* proves the Clone.
    insetFrames :: Set.Set Layout.Layout,
    -- CR 400.7d / CR 107.4h: the production tags of the mana that was spent to
    -- cast the spell this candidate is, or was, or to activate the CR 602.2a
    -- ability it is -- read off Object.manaSpent, or LastKnown.manaSpent for one
    -- that has left (CR 608.2h), and empty where there is neither. Its
    -- readers are Parun.Engine.Quantity's TagWasSpent arm, answering Berg
    -- Strider's and Forsworn Paladin's clause conditions, and its
    -- TagWasSpentOfOwnColor arm, answering Boreal Outrider's. `manaSpent` below
    -- is the same record unclassified.
    --
    -- KEYED by tag, and the value is the colours (CR 106.1a) of the units that
    -- carried it: Parun.Types.ProductionTag is the closed half of what a unit
    -- carries (see its header), so the keys are a classification the vocabulary
    -- can ask about rather than a pool to case over, and the colours are the one
    -- further axis a card conjoins with a tag over ONE unit -- "{S} of any of
    -- that spell's colors". A key is present for every tag spent, with an empty
    -- colour set where every unit carrying it was colourless (CR 106.1b), so
    -- membership is still TagWasSpent's whole question.
    --
    -- Non-empty for a permanent a spell paid with tagged mana became, which is CR
    -- 400.7d's exception to the forgetting (see Parun.Types.Object.manaSpent).
    manaSpentTagColors :: Map.Map ProductionTag.ProductionTag (Set.Set Color.Color),
    -- | CR 601.2h: the mana spent to pay for this candidate -- the units
    -- `manaSpentTagColors` above classifies, read off the same records. Its one
    -- reader is Parun.Engine.Quantity's ManaSpent arm, answering rule 702.191a's "the
    -- amount of mana spent to cast that spell", Converge's "the number of
    -- colors of mana spent to cast this spell" and Catharsis's "if {W}{W} was
    -- spent to cast it".
    manaSpent :: Mana.Mana,
    -- | CR 107.3 / 601.2h: the mana that paid the candidate's X
    -- (Parun.Types.Object.manaSpentOnX), none where nothing recorded any. Its
    -- one reader is Parun.Engine.Quantity's ManaSpent arm, answering Soul Burn's
    -- "the amount of {B} spent on X".
    manaSpentOnX :: Mana.Mana,
    -- CR 602.1 / 605.1a: the kind and CR 602.1a activation cost of each
    -- activated ability the candidate has, one entry per ability (CR 113.2c's
    -- instances each counting), sorted. Those and not the ability list, because
    -- they are the whole of what Filter.HasActivatedAbility and
    -- Measure.ActivatedAbilityCount ask and this module holds no board to
    -- measure an ability against.
    --
    -- Filled by the builders that hold an ability list -- Parun.Engine.Projection's
    -- two and Parun.Engine.Count.viewOfSnapshot -- which is what keeps CR 605.1a's
    -- test out of here: classifying an ability means importing
    -- Parun.Engine.ManaAbility, and this module holds no abilities to classify.
    --
    -- LAZY, for attachedToView's cost reason: filling it re-asks CR 702.178a's
    -- grant condition, which reaches a second projection, and `affects` builds a
    -- view from inside a projection already. Nothing forces it unless a Filter
    -- actually contains the atom: Tsabo's Web reads it outside the layer fold,
    -- while Synthetic Artificers' Ascent, Synthetic Ability Audit and Synthetic
    -- Tinker's Conversion read it from inside one, which the bounded reader
    -- below is what makes safe.
    --
    -- Bounded like attachedToView, and for the same reason: the condition is
    -- asked through the reader Parun.Engine.Projection.View.viewOfCharacteristics was
    -- handed, so a filter forcing this from inside the fold reads the board at
    -- that caller's own layer rather than restarting the projection (CR 613.1).
    --
    -- WIDER than the ability list, by exactly CR 305.6's intrinsic "{T}: Add
    -- [mana symbol]", which no ability list holds and which adds
    -- AbilityKind.ManaAbility at a cost of {T}: every builder answers it through
    -- Parun.Engine.Subtype's intrinsicMana -- intrinsicManaOf where
    -- there is a projection to read CR 613.1f's layer-6 removal off -- and
    -- Parun.ProjectionSpec's "CR 305.6 / 602.1 a Mountain has an activated ability
    -- in every view builder" is what holds the three to one answer. Named apart
    -- from `activatedAbility` above, which asks whether the candidate IS one.
    activatedAbilityCosts :: [(AbilityKind.AbilityKind, Cost.Cost Keyword.Type.Keyword)],
    -- CR 113.1a / 113.3: does the candidate have any ability at all, of any of
    -- CR 113.3's four kinds, keywords and intrinsic abilities included? What
    -- Filter.HasAbility asks. The abilities it reads are the ones the object
    -- HAS, so CR 702.29b's cycling counts in a graveyard. LAZY, for
    -- activatedAbilityCosts' reason, whose disjunct it is. For Just a trait, does
    -- one of them have it (Count.characteristicsHaveAbility)?
    hasAbility :: Maybe AbilityTrait.AbilityTrait -> Bool,
    -- CR 702.184c / 702.179d: what this candidate gives its controller. The
    -- projected mirror of ProjectedCharacteristics.controllerGrants -- read off
    -- the projection, and empty for a printed face, CR 113.6 leaving Tapestry
    -- Warden's and Gomif's abilities functioning on the battlefield. No Filter
    -- atom consults it: it is here for Parun.Engine.Quantity's
    -- grantedToController, which walks the battlefield through the same ViewOf
    -- every other Quantity arm reads.
    --
    -- Empty on a player view: CR 109.1 gives a player no controller and so no
    -- permanent whose Modification this could be.
    controllerGrants :: Set.Set ControllerGrant.ControllerGrant,
    -- CR 613.11: how this candidate counts toward each keyword that taps it,
    -- on a permanent matching the paired filter.
    -- The projected mirror of ProjectedCharacteristics.tapCounts, empty for a
    -- printed face and a player. No Filter atom consults it: it is here for
    -- Parun.Engine.Quantity's StationMeasure arm, which reads the tapped
    -- creature through a View.
    tapCounts :: Map.Map TapKeyword.TapKeyword [(Filter.Filter Keyword.Type.Keyword, TapCount.TapCount)],
    -- CR 700.5a: how much this candidate's player abilities raise its
    -- controller's devotion (Parun.Engine.Devotion.bonusOf). Read off the
    -- COPIABLE list, which copy and text-changing effects write and no later
    -- layer strips, so an Altar of the Pantheon that lost its abilities still
    -- counts. No Filter atom consults it: it is here for
    -- Parun.Engine.Quantity's devotionOf.
    devotionBonus :: Natural.Natural,
    -- The projected mirror of ProjectedCharacteristics.loyaltyIsToughness, read
    -- by Measure.Loyalty; False wherever no projection stands behind the view.
    loyaltyIsToughness :: Bool,
    -- CR 306.5a: a planeswalker's loyalty off the battlefield, the printed
    -- number (`loyaltyOffBattlefield`), read by Measure.Loyalty. Nothing on the
    -- battlefield, where CR 306.5c's counters answer, and wherever no loyalty
    -- is printed.
    printedLoyalty :: Maybe Integer
  }

-- `view` as if `spent` were the mana spent to pay for it, whole and none of it
-- on X: Quantity.AgainstSlot's reading of a payment's mana (Binding.paidMana).
spending :: Mana.Mana -> View -> View
spending spent view = view {manaSpent = spent, manaSpentTagColors = spentTagColors spent, manaSpentOnX = Mana.MkMana []}

-- CR 400.7d / 107.4h: `manaSpentTagColors` of a mana-spent record, for the
-- live builder and Parun.Engine.Count.lastKnownView alike. unionsWith and not
-- the Map monoid, which is left-biased: two units sharing a tag must contribute
-- BOTH their colours, or a spell paid with one snow Forest and one snow Mountain
-- answers for whichever came first.
spentTagColors :: Mana.Mana -> Map.Map ProductionTag.ProductionTag (Set.Set Color.Color)
spentTagColors spent =
  Map.unionsWith
    Set.union
    (fmap (\unit -> Map.fromSet (const (foldMap Set.singleton (ManaSymbolText.colorOfManaType (ManaUnit.manaType unit)))) (ManaUnit.tags unit)) (Mana.unwrap spent))

-- The view of a PLAYER candidate: no card types, no colours, no controller --
-- a player is not an object (CR 109.1) and has none of those. The player's own
-- identity is the only thing THIS VIEW can answer, which is exactly what
-- IsPlayer asks. The other player-shaped atoms are answered elsewhere on
-- purpose: Controls, IsControllerOfBound, CardsInZone, HasLife, a slot's FromPerspective,
-- HoldsBoundAtLeast, TappedForManaThisTurn and IsAttackedBy each ask about the
-- board, a zone, the turn's log or the combat record, which a function taking
-- nothing but a PlayerId cannot see, so Parun.Engine.Count.bakePerspective
-- bakes them against the game state before the match instead.
--
-- CR 120.1's "was dealt damage this turn" and CR 119.3's "lost life this turn"
-- are fields a caller FILLS rather than bakes, since each asks about the
-- candidate rather than compares; Parun.Engine.Count.playerView is that caller,
-- and the fields say so.
playerView :: PlayerId.PlayerId -> View
playerView pid = nobodyView {playerIdentity = Just pid}

-- CR 120.1 / 608.2h: a damage event's source as it was when it dealt the
-- damage, off the event's deal-time riders: its controller, names, card types,
-- supertypes, colors, creature types, commander status and zone (a spell is on
-- the stack, CR 112.1). Any other characteristic reads as nobodyView's empty
-- answer; a reader asking one adds its rider.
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

-- CR 115.1: `context` framed so IsTarget asks whether a candidate was one of
-- a damage event's deal-time targets, `bySlot` -- the source's own
-- (DamageEvent.dealtByTargets, Imodane, the Pyrohammer's "deals damage to that
-- creature") or the cause's (DamageEvent.causeTargets, Silhouette's "a spell
-- or ability that targets that creature"). Every object it aimed at, under
-- Binding.announcedTargets.
dealtTargetsContext :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Context -> Context
dealtTargetsContext bySlot context =
  let aimed = Set.fromList (Maybe.mapMaybe Recipient.objectOf (Set.toList (Set.unions (Map.elems bySlot))))
   in context {slotObjects = Map.insert Binding.announcedTargets aimed (slotObjects context)}

-- playerView short of the player's identity: every axis empty, false or the
-- default, each note giving the reason for a player. dealtByView builds on it
-- for a source that may no longer exist.
nobodyView :: View
nobodyView =
  MkView
    { -- CR 109.3 gives a name to an OBJECT, and CR 109.1's list of what an
      -- object is has no player in it.
      names = Set.empty,
      countsAsNamedFor = Set.empty,
      cardTypes = Set.empty,
      supertypes = Set.empty,
      colors = Set.empty,
      damageColors = Nothing,
      subtypes = Set.empty,
      -- CR 702.1: a keyword ability is an ability OF AN OBJECT, and CR 109.1's
      -- list of what an object is has no player in it.
      keywords = Map.empty,
      enchant = [],
      power = Nothing,
      toughness = Nothing,
      basePower = Nothing,
      baseToughness = Nothing,
      intensity = Nothing,
      -- CR 202.3 reads a mana cost, which is printed on an OBJECT (CR 202.1); a
      -- player has none.
      manaValue = Nothing,
      -- CR 202.1 prints a mana cost on a CARD; a player has none, as they have
      -- no mana value above.
      manaCost = Nothing,
      controller = Nothing,
      -- CR 108.3 gives an owner to a CARD; a player owns cards and is not one.
      owner = Nothing,
      -- CR 903.3 designates a CARD; a player designates one and is not one.
      commander = False,
      -- CR 400.1 puts OBJECTS in zones; a player is in none of them (CR 109.1).
      zone = Nothing,
      -- CR 601.2a casts an OBJECT; a player was never cast either.
      castFrom = Nothing,
      castFromPileOf = Nothing,
      castBy = Nothing,
      landPlayedBy = Nothing,
      protector = Nothing,
      exiledBy = Nothing,
      putter = Nothing,
      -- CR 115.1: a player is never on the stack, so targets nothing.
      targets = Set.empty,
      targetViews = Map.empty,
      targetCount = 0,
      identity = Nothing,
      playerIdentity = Nothing,
      -- CR 506.3: only a creature can attack, and a player is not one.
      attacking = False,
      attackingAlone = Set.empty,
      -- CR 506.3 again: a player attacks nothing, so there is no player it is
      -- attacking either.
      attackingPlayer = Nothing,
      -- CR 506.3 a third time: a player attacks no planeswalker either.
      attackingPlaneswalker = Nothing,
      -- CR 506.3 a fourth time: nor any battle.
      attackingBattle = Nothing,
      -- CR 508.3b lets a PLAYER be declared attacked, so unlike the field above
      -- this one asks a question a player candidate really can answer -- just not
      -- from here, this view being built from a PlayerId alone and holding no
      -- combat record to read. Empty is therefore the DEFAULT and not the answer,
      -- exactly as `dealtDamageThisTurn` below is: Parun.Engine.Count.playerView
      -- overwrites it from TurnRegisters.combat.
      declaredAttackedBy = Set.empty,
      -- CR 509.1a: only a creature can block, either.
      blocking = False,
      blockingAlone = False,
      -- CR 509.1h: block status is a status of an ATTACKING creature, and by CR
      -- 506.3 a player never is one.
      blockStatus = Nothing,
      blockers = Set.empty,
      blocked = Set.empty,
      -- CR 506.3: nor in a band.
      bandmates = Set.empty,
      blockedViews = [],
      -- The DEFAULT and not the answer, `dealtDamageThisTurn`'s posture: CR
      -- 506.2 makes a player the attacking player, and
      -- Parun.Engine.Count.playerView overwrites it from that player's
      -- declarations.
      declaredThisTurn = Set.empty,
      -- CR 506.3: a player was never a block's partner.
      blocksThisTurn = [],
      attackedInOwnLastTurns = Set.empty,
      couldAttackThisTurn = False,
      -- CR 506.3 once more, for the two combat-phase-scoped questions: only a
      -- creature is ever declared as an attacker or a blocker.
      declaredAttackerThisCombat = False,
      declaredBlockerThisCombat = False,
      hadToAttackThisCombat = False,
      goaded = False,
      -- CR 701.17a mills CARDS, and a player is not one.
      leftLibraryThisTurn = Set.empty,
      -- CR 120.1 lets a player BE dealt damage, so unlike the two fields above
      -- this one asks a question a player candidate really can answer -- just not
      -- from here, this view being built from a PlayerId alone and holding no
      -- board whose event log could be folded. Empty is therefore the DEFAULT and
      -- not the answer: Parun.Engine.Count.playerView overwrites it from
      -- Game.damagedPlayer, and both roads a player candidate travels --
      -- that module's Scope.OverPlayers fold and
      -- Parun.Engine.Target.admittedGiven's Recipient.ToPlayer arm -- build the
      -- view through it. Parun.DamageSpec's Needle Drop case is what proves it.
      dealtDamageThisTurn = [],
      dealtDamageBeforeThisTurn = [],
      -- The DEFAULT and not the answer, `dealtDamageThisTurn`'s posture:
      -- Parun.Engine.Count.playerView overwrites it from Game.lifeChangedIn.
      lostLifeThisTurn = False,
      -- CR 400.7 moves an OBJECT between zones, and a player is not one.
      -- CR 700.10 asks after a PERMANENT, and a player is not one.
      activatedThisTurn = False,
      -- CR 603.2: a PermanentAction is a permanent's, and a player is not one.
      actedThisTurn = Set.empty,
      arrivalThisTurn = Nothing,
      arrivalSinceOwnLastTurn = Map.empty,
      arrivalThisCombat = Nothing,
      enteredUnderThisTurn = Nothing,
      discardedThisTurn = False,
      -- CR 702.122b crews with a CREATURE, and a player is not one -- CR 506.3
      -- rules the combat fields above out for the same kind of reason.
      actedOnThisTurn = Set.empty,
      convokedThisTurn = Set.empty,
      tappedToPayThisTurn = Set.empty,
      countersMovedThisTurn = Map.empty,
      -- CR 120.2: any object can deal damage, but a player is not an object.
      dealtDamageTo = Set.empty,
      dealtDamageEarlier = Set.empty,
      -- CR 302.6's continuity is about a creature a player CONTROLS, and a player
      -- is not one -- False is the answer here rather than a default.
      controlledSinceTurnBegan = False,
      -- CR 303.4b: a player an Aura is attached to is ENCHANTED by it; the
      -- player is not itself attached to anything, because Object.attachedTo is
      -- a field of the ATTACHED permanent, and a player is not one. So there is
      -- no host to evaluate AttachedTo's nest against, and the atom is vacuously
      -- False for a player candidate however the nest is written.
      attachedToView = Nothing,
      beforeMoveView = Nothing,
      -- CR 303.4b lets an Aura enchant a PLAYER, so unlike the field above this
      -- one asks a question a player candidate really can answer -- but not here:
      -- this view is built from a PlayerId alone and holds no board to sweep for
      -- the attachers. False is therefore the DEFAULT and not the answer, but
      -- unlike `dealtDamageThisTurn` above it stays the default here: CR 109.3
      -- keeps attachment off the characteristics, so this is Controls'
      -- posture rather than that field's -- Parun.Engine.Count.bakePerspective
      -- rewrites the HasAttached atom against the board instead of filling this
      -- field, and only the Scope.OverPlayers road travels through it.
      attachedViews = [],
      -- CR 303.4 again: a player is attached to nothing, so there is no host id
      -- for IsAttachedTo Source to compare either.
      attachedTo = Nothing,
      -- CR 701.3a's question can be asked about a player (CR 702.5d), but not
      -- here: the only site that fills this field is Parun.Engine.Resolve's
      -- AttachTarget arm, whose candidates are battlefield permanents.
      canHostSubject = False,
      -- CR 303.4b again: an Aura attached to a player enchants them, so the
      -- question CAN be asked of a player candidate (CR 702.5d) -- but not here,
      -- since the only site that fills this field is Parun.Engine.Resolve's
      -- Effect.Search arm, whose candidates are cards in a library, a graveyard
      -- or a hand.
      canAttachToSubject = False,
      canEnterBattlefield = False,
      -- CR 111.1: a token represents a PERMANENT, and a player is not one.
      token = False,
      -- CR 108.2: nor is a player a card.
      isCard = False,
      activatedAbility = Nothing,
      activationCost = Nothing,
      -- CR 113.1c again, one kind wider: a player is not an object at all (CR
      -- 109.1), so it is no ability on the stack either.
      ability = False,
      -- CR 114.5 / 109.1: a player is not an object, and so not an emblem.
      emblem = False,
      -- CR 113.7 asks about an ability on the stack, and CR 109.1 makes a player
      -- none.
      abilitySource = Nothing,
      tapped = False,
      -- CR 110.5d gives status to PERMANENTS, and CR 109.1 makes a player none of
      -- those either -- the line below's reason, one status category over.
      faceDown = False,
      -- CR 708.12 asks about the card representing an OBJECT, and CR 109.1 makes a
      -- player none -- `faceDown` above's reason, one rule over.
      representedCard = Nothing,
      -- CR 406.2's exiled card is a CARD, and CR 109.1 makes a player none of
      -- those either.
      exiledFaceDown = False,
      exileMarks = Set.empty,
      -- CR 701.27h asks about a PERMANENT, and CR 109.1 makes a player none.
      transformed = False,
      doubleFaced = False,
      -- CR 122.1 puts counters on an object OR a player, and a player's are
      -- Player.counters, read by Quantity.PlayerCounters. This field is the
      -- OBJECT half, so a player view has none of it.
      counters = Map.empty,
      -- CR 123.1: a sticker is on an object, and CR 109.1 makes a player none.
      stickers = Seq.empty,
      -- CR 701.54b: Ring-bearer is a designation A PERMANENT can have, and a
      -- player is not one -- the same shape CR 726.1's monarch has with the two
      -- sides swapped.
      ringBearerFor = Nothing,
      paired = Nothing,
      -- CR 702.112b: "only permanents can be or become renowned", CR 701.37b,
      -- CR 701.60b and CR 720.3b saying the same of the other marks, and a
      -- player is not one.
      designations = Set.empty,
      -- CR 701.37c's X belongs to a mark a player cannot have -- `designations`
      -- above, same sentence.
      designationValues = Map.empty,
      storedResults = Map.empty,
      dieResult = Nothing,
      -- CR 717.2b: a level is a designation A PERMANENT can have, and a player is
      -- not one -- `designations` above, same sentence.
      classLevel = Nothing,
      -- CR 709.5c: the unlocked designations are a permanent's.
      unlockedHalves = Set.empty,
      lockedHalves = Set.empty,
      paidCosts = Map.empty,
      -- CR 702.104a's tribute is a creature's static ability, and a player is not
      -- one -- `designations` above, same sentence.
      tributePaid = False,
      castUsing = Nothing,
      enteredUsing = Nothing,
      prototyped = False,
      preparedSpell = False,
      modesChosen = Nothing,
      castOrdinal = Nothing,
      -- CR 109.1: a player is no object to have characteristics.
      insetFrames = Set.empty,
      -- CR 202.1a's mana cost is spent to cast a CARD, and CR 109.1's list of
      -- what an object is has no player in it -- `manaValue` above, same rule.
      manaSpentTagColors = Map.empty,
      -- A player is no object to have been paid for -- `manaSpentTagColors` above,
      -- same sentence.
      manaSpent = Mana.MkMana [],
      manaSpentOnX = Mana.MkMana [],
      -- CR 113.1a: an activated ability is an ability OF AN OBJECT, and CR
      -- 109.1's list of what an object is has no player in it -- `keywords`
      -- above, one rule over.
      activatedAbilityCosts = [],
      -- CR 113.1a: `activatedAbilityCosts` above, same sentence.
      hasAbility = const False,
      -- CR 702.184c reaches a permanent's controller, and a player view built
      -- from a bare PlayerId has no permanent behind it to grant this at all.
      controllerGrants = Set.empty,
      -- CR 109.1: a player is no creature to tap.
      tapCounts = Map.empty,
      -- CR 109.1: a player has no abilities to raise anyone's devotion.
      devotionBonus = 0,
      loyaltyIsToughness = False,
      printedLoyalty = Nothing
    }

-- The perspective the match is relative to: who counts as "you" (CR 109.5), and
-- which object the surrounding effect comes from. Both are Nothing when no
-- player and no source frame the match (an off-battlefield search).
data Context = MkContext
  { -- | CR 808.1: which team each player is on, so that the relation atoms below
    -- can take CR 102.3's teammates out of a candidate's opponents. Supplied by
    -- the caller for `defendingPlayer`'s reason: this module holds no game state,
    -- and every caller in the engine hands it the board's own
    -- (Parun.Engine.Game.teams). Teams.none is CR 102.4's game that is not played
    -- between teams, which is what a match with no board behind it gets.
    teams :: Teams.Teams,
    perspective :: Maybe PlayerId.PlayerId,
    -- | CR 901.12c: the perspective's "you" reads as its team, for an ability
    -- of a planar card in a Two-Headed Giant game (Plane.readsYouAsTeam).
    -- Filled by Parun.Engine.SourceContext.framedWith; off, "you" is the
    -- perspective alone.
    youIsTeam :: Bool,
    source :: Maybe ObjectId.ObjectId,
    -- CR 202.3 / 208.1: the SOURCE's measures, for the Measures atom's OfSource
    -- operand (CR 702.134a's mentor, CR 702.85a's cascade, Ironclaw Curse); a
    -- measure the source lacks has no key, `slotMeasures` below's posture, but a
    -- missing power or toughness is CR 107.2's 0 (CR 208.3; Loki Laufeyson made
    -- an enchantment by One with the Stars). Not derivable from `source` here --
    -- this module holds no game state and cannot project -- so
    -- Parun.Engine.Projection.withCharacteristicsOf fills it and the two fields
    -- below together, through last known information (CR 608.2b's
    -- re-check, CR 608.2h's effects): in every context
    -- Parun.Engine.Projection.sourceContext frames, and in CR 509.1b's pairwise
    -- restrictions, which frame by the creature being compared
    -- (Projection.pairwiseContext, Spitfire Handler).
    --
    -- LAZY, and load-bearingly so: filling it costs a projection of the source,
    -- and no filter that omits the operand ever forces it.
    --
    -- Empty in `contextFor` below and inside the CR 613 layer fold, whose
    -- contexts (Parun.Engine.SourceContext) cannot project their own source; the
    -- operand then matches nothing, and Parun.FilterPositionLintSpec keeps a card
    -- out of those positions.
    sourceMeasures :: Map.Map Measure.Measure Integer,
    -- CR 105.2: the SOURCE's colours, for Shares Color Source (CR
    -- 702.78a's conspire). Filled with sourceMeasures. A SET rather than a Maybe:
    -- empty is the right answer both where it is unfilled and for a colourless
    -- source.
    sourceColors :: Set.Set Color.Color,
    -- | CR 601.2h / 602.2b / 106.1a: the colours of the mana spent to cast or
    -- activate the resolving spell or ability, for Shares Color SpentMana.
    -- Filled by Parun.Engine.Resolve.Slots.effectContext; empty where unfilled,
    -- and for colourless mana (CR 106.1b).
    spentColors :: Set.Set Color.Color,
    -- | CR 702.158e: the SOURCE's sector designations, for Shares Sector
    -- Source. Filled with sourceMeasures; empty where unfilled and for a
    -- source in no sector alike.
    sourceSectors :: Set.Set Designation.Designation,
    -- CR 201.1 / 709.4a: the NAMES of the SOURCE, for Shares Name Source
    -- (CR 702.60a's ripple); `slotNames` below asks the same of a
    -- SLOT. Filled with sourceMeasures, and inside the layer fold by
    -- Parun.Engine.Projection's modificationContext and affectedContext; a SET
    -- for sourceColors' reason (CR 708.2a's nameless object).
    sourceNames :: Set.Set CardName.CardName,
    -- CR 205.3m: the SOURCE's creature types, for Shares CreatureType Source
    -- (CR 702.38a's amplify, whose source is the entering object). Filled
    -- with sourceMeasures; a SET for sourceColors' reason.
    sourceCreatureTypes :: Set.Set Subtype.Subtype,
    -- CR 508.1b: the player or planeswalker the SOURCE is attacking, for Shares
    -- Attacked Source. Filled with sourceMeasures.
    sourceAttacked :: Set.Set AttackTarget.AttackTarget,
    -- CR 120.1: whom the SOURCE dealt damage to this turn, each beside the kind
    -- and the recipient's card types,
    -- for DealtDamageTo's Source dealer. View.dealtDamageTo's answer for the
    -- source. Filled with sourceMeasures, and lazy for its reason.
    sourceDealtDamage :: Set.Set (Recipient.Recipient, DamageKind.DamageKind, Set.Set CardType.CardType, Bool),
    -- CR 120.1 / 400.7: the same for every earlier turn, View.dealtDamageEarlier's
    -- answer for the source. Filled with sourceMeasures.
    sourceDealtDamageEarlier :: Set.Set (Recipient.Recipient, DamageKind.DamageKind, Set.Set CardType.CardType),
    -- CR 702.122c / 702.110b: what the SOURCE crewed or exploited this turn, for
    -- ActedOnThisTurn's Source actor. View.actedOnThisTurn's answer for the
    -- source. Filled with sourceMeasures, and lazy for its reason.
    sourceActedOn :: Set.Set (PairedAction.PairedAction, ObjectId.ObjectId),
    -- CR 400.7: the object the SOURCE was before the move this turn that made
    -- it (Count.departedAs), for BecameSource. Filled with sourceMeasures, and
    -- lazy for its reason.
    sourceBefore :: Maybe ObjectId.ObjectId,
    -- CR 509.1g: the attackers the SOURCE is blocking (View.blocked's answer
    -- for the source), for IsBlockPartnerOf Source Attacker. Through last known
    -- information once it has left (CR 608.2b, 608.2h), when CR 506.4 has
    -- pruned it from Combat.blockers. Filled with sourceMeasures, and lazy for
    -- its reason.
    sourceBlocked :: Set.Set ObjectId.ObjectId,
    -- CR 702.22c: the SOURCE's bandmates (View.bandmates' answer for the
    -- source), for BandmateOfSource; through last known information once it
    -- has left (CR 608.2h). Filled with sourceMeasures, and lazy for its reason.
    sourceBandmates :: Set.Set ObjectId.ObjectId,
    -- CR 122.1: the SOURCE's counters, for the OfSourceCounters operand
    -- (Chalice of the Void). Filled with sourceMeasures, and lazy for its
    -- reason; Nothing where unfilled, so the operand then matches nothing
    -- rather than reading 0.
    sourceCounters :: Maybe (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Natural),
    -- CR 202.3, the computed half: the number the TARGET SLOT being matched
    -- names as its bound, for the Measures atom's EnclosingAmount operand --
    -- Celestine, the Living Saint's "where X is the amount of life you gained
    -- this turn". The slot carries the Quantity (Parun.Types.TargetSlot's
    -- `amount`); this is that Quantity already evaluated, because this module
    -- holds no game state and cannot evaluate one.
    --
    -- Parun.Engine.Target.slotContext fills it for a target slot,
    -- Parun.Engine.Projection.View.referenceAdmits for a conjure's reference pick
    -- (Parun.Types.FromReference's `amount`), and
    -- Parun.Engine.CombatRestriction.amountFrame for a combat restriction's
    -- affected set (Parun.Types.AffectedUnless's), and
    -- Parun.Engine.PlayerEffect.amountFramed for a free-cast grant's spells
    -- (Parun.Types.FreeCast's) and a cast permission's criterion
    -- (Parun.Types.CastFromZone's), and Parun.Engine.Event.Copy.becomeCopyAs for an
    -- enter-as-copy offer's eligible filter (Parun.Types.AsCopy's). It is
    -- `const Nothing` at every other
    -- position, and Parun.FilterPositionLintSpec's lint is what keeps a card out of
    -- them.
    --
    -- Read for the CANDIDATE'S CONTROLLER (CR 109.4), which a target slot's
    -- amount names as PlayerRef.Candidate: Drown in the Loch's "the number of
    -- cards in its controller's graveyard", per candidate at CR 601.2c and CR
    -- 608.2b alike. Every other filler answers the same for every player.
    --
    -- LAZY like sourceMeasures, and load-bearingly so: filling it costs a whole
    -- Quantity evaluation, and no filter that omits the atom ever forces it.
    slotAmount :: Maybe PlayerId.PlayerId -> Maybe Integer,
    -- CR 601.2b: the slot NAMES a computed bound and the announcement that fixes
    -- it has not been made yet, so `slotAmount` above is Nothing for a reason that
    -- is not "no bound was stated". None of the three atoms that read it
    -- narrows then --
    -- Stir the Grave's "mana value X or less" states no ceiling until its caster
    -- names X, and CR 601.2b puts no ceiling on the value they may name.
    --
    -- The bound's counterpart of the X=0 FLOOR every castability gate asks a
    -- slot's COUNT at (Parun.Engine.Target.fillableModesGiven): permissive is the
    -- opposite direction for a bound, so the two floors are spelled differently
    -- and mean the same thing -- CR 700.2a's mode is refused only for what the
    -- announcement cannot change.
    --
    -- False in contextFor below, and False at CR 601.2c
    -- and CR 608.2b alike: by then the announcement holds the number, and a bound
    -- that still cannot be read is vacuously False -- the refusing direction, as
    -- slotNames' atom takes and slotControllers' atom does not.
    -- Parun.Engine.Target.slotContext is the ONE
    -- site that can set it True.
    boundUnannounced :: Bool,
    -- CR 601.2b: this match runs ahead of the announcement of X, and nothing
    -- bound holds it yet, so an AmountInSlot operand reading X narrows nothing
    -- (relatesTo): Aryel, Knight of Windgrace's "power X or less", its X
    -- announced by its tap cost. False in contextFor below; set only by
    -- Parun.Engine.Target.slotContext, beside boundUnannounced.
    xUnannounced :: Bool,
    -- CR 508.5: the DEFENDING PLAYER for the source, for the one atom that asks
    -- (ControlledByRole Defending, CR 702.39a). One player for an attacking
    -- source; for a source with no attack to resolve it, CR 802.2a's every
    -- defending player the controller could choose (Yare). Supplied by the caller for
    -- sourceMeasures' reason -- this module holds no game state and cannot read the
    -- combat record -- by Parun.Engine.SourceContext.framedWith for any framed
    -- source, then by Parun.Engine.Target.admittedGiven for a target slot, by
    -- Parun.Engine.CombatRestriction.inForce for a CR 508.1c gate, by
    -- Parun.Engine.Projection.framedBySlots for a resolving ability, off the
    -- creature it bound or the player its controller chose (CR 802.2a), by
    -- Parun.Engine.Projection.applyModification for a static ability, off the
    -- attacking creature it applies to (CR 508.5a), and by
    -- Parun.Engine.ActivationRestriction.onlyIfHolds for an activation
    -- restriction, one defending player at a time (CR 506.2).
    --
    -- LAZY like sourceMeasures, and load-bearingly so: filling it costs a
    -- control-grant walk, and no filter that omits the atom ever forces it.
    defendingPlayers :: [PlayerId.PlayerId],
    -- CR 102.1 / 805.4a: the ACTIVE PLAYERS -- one, or every member of the
    -- active team under shared team turns -- for ControlledByRole Active.
    -- Filled by contextIn from the game it reads (Turn.activePlayers).
    activePlayers :: [PlayerId.PlayerId],
    -- CR 726.3 / 727.3: the player who has a designation, for ControlledByRole
    -- Holding. Filled by contextIn (Turn.holderOf); empty, nobody has any.
    designee :: SoleDesignation.SoleDesignation -> Maybe PlayerId.PlayerId,
    -- CR 800.5 / 103.1: the players still in the game in seating order, each
    -- seated to the left of the one before and the first to the left of the
    -- last, for ControllerRelation.Neighbor. Filled by contextIn, uncut
    -- by range: the filter's reader cuts the object matched, which an
    -- out-of-range neighbor controls in range only as a battle a player in
    -- range protects (CR 801.2d). Empty, every Neighbor names nobody.
    seated :: [PlayerId.PlayerId],
    -- The player the surrounding effect is CURRENTLY BEING APPLIED TO, for the
    -- atom that asks (HeldByRecipient) --
    -- Biorhythm's "the number of creatures they control", Stronghold Discipline's "1 life for each creature
    -- they control". Supplied by the caller for defendingPlayer's reason, and by
    -- three callers: Parun.Engine.Resolve's evaluateForRecipient, which every
    -- per-player opcode evaluates its amount through, once per recipient with this
    -- field pointed at each in turn; Parun.Engine.PlayerEffect.printedRows,
    -- which asks a player static ability's condition once per affected player
    -- (Ethersworn Canonist's "each player who has cast a nonartifact spell");
    -- and Parun.Engine.Replacement.matchesDamageSource, the player dealt the
    -- damage or controlling the permanent dealt it (Bitter Feud).
    -- Parun.Engine.Quantity's Count arm re-points it at the member of a fold
    -- over players whose quantity it is reading (Jace's Archivist).
    --
    -- NOT `perspective` re-pointed, which would be the cheap version of the same
    -- thing and a wrong one: CR 109.5's "you" is the resolving spell's controller
    -- for the whole quantity, so a card reading both "they control" and "you
    -- control" in one sentence needs the two to disagree.
    --
    -- Nothing wherever the atom cannot appear, which is everywhere else.
    recipient :: Maybe PlayerId.PlayerId,
    -- CR 601.2d / 608.2d: what each divided slot's division gave the
    -- recipient the surrounding effect is CURRENTLY BEING APPLIED TO, for
    -- Quantity.Share -- Forked Lightning's part of its 4 damage for each target.
    -- Filled by Parun.Engine.Resolve.Arms.Damage's DealDamage and PreventNextDamage
    -- arms, once per recipient;
    -- empty everywhere else, where Share answers Nothing.
    shares :: Map.Map SlotName.SlotName Natural.Natural,
    -- The objects the surrounding announcement's or resolution's slots name,
    -- for Quantity.AgainstSlot to aim an evaluation at one, for Count's
    -- OverBound fold and for the IsBound atom above. It rides here because
    -- this record is already the evaluation context every Quantity is handed,
    -- and a slot map is exactly the part of a resolution the evaluator cannot
    -- derive.
    --
    -- A SET per slot, because a slot may name several objects at once: CR
    -- 601.2c's target slot counted past one (Command the Dreadhorde's "those
    -- cards") and CR 115.10a's group binding (Act on Impulse's "those cards",
    -- Midnight Tilling's "from among them"). The readers that can take no more
    -- than one ask through `soleInSlot` below rather than off this map
    -- directly. An EMPTY set never appears -- a slot naming nothing is an absent
    -- key -- so `Map.member` and "names something" are the same question.
    --
    -- Parun.Engine.Binding.objectsBySlot decides what each slot names, and
    -- Parun.Engine.Projection.framedBySlots fills this field with every field
    -- derived from it. What differs between producers is only WHICH slot map,
    -- and each is the one its rule names: a target slot's filter
    -- (Parun.Engine.Target) reads the announcement (CR 601.2c); a resolution's
    -- positions (Parun.Engine.Resolve.Slots.effectContext) the targets CR 608.2b
    -- left legal; CR 603.4's two intervening-"if" checks the trigger's own
    -- bindings, before CR 608.2b; Parun.Engine.Replacement.candidateContext the
    -- snapshot ActiveReplacement.slots holds, the resolution that installed the
    -- row being over; Parun.Engine.Cost's candidate pools the announced stack
    -- object's bindings (Cost.announcedSlots), CR 601.2c choosing the targets
    -- before CR 601.2h pays; Parun.Engine.Event.Match.matchesTriggerGiven a
    -- delayed ability's captured environment (CR 603.7c); and
    -- Parun.Engine.Mana's priced count a payment's slots.
    --
    -- Outside those, contextFor leaves it empty, and every atom that reads it
    -- (IsBound, Shares Name Bound, IsControllerOfBound, Quantity.AgainstSlot) is then vacuously False or Nothing rather than
    -- raising. That is honest wherever no announcement is in flight -- the layer
    -- fold, matching a trigger that captured nothing, a cost paid with nothing announced, combat
    -- declarations, duration expiry -- and it was not honest of every
    -- in-resolution caller until each took its context from the caller instead:
    -- Parun.Engine.Projection.freezeQuantities first, then Resolve's
    -- Effect.Search arm, its Effect.Mill tally, and Parun.Engine.Attach.hostsFor
    -- last, which takes a Context in place of a controller and a source, so its
    -- two resolution callers hand over effectContext and its two standing
    -- callers a bare contextFor.
    --
    -- Parun.Engine.Event.Outside.eligible is a further in-resolution caller and is
    -- honest for a reason of its own rather than for the
    -- reason above: its candidates are cards outside the game, which CR 400.11c
    -- keeps every spell and ability from affecting, so no slot of the resolution
    -- can name one. Parun.Engine.Projection.View.viewOfCard fills no `identity` --
    -- nothing mints an object until Parun.Engine.Event.Outside.bringInto does --
    -- so IsBound is False for every candidate there whatever this map holds. The
    -- other readers cannot reach it either: Shares Name Bound reads slotNames
    -- rather than this map and carries its own lint, ControllerRelatesToBound reads
    -- slotControllers and carries one that matters MORE, its vacuous direction
    -- being True, or under Hop.Host reads slotHostControllers and refuses on an
    -- absent key, IsControllerOfBound is False wherever `matches`
    -- reaches it, HeldByBound Controller is False for a card with no controller
    -- (CR 108.4), and no Filter atom carries a Quantity.
    -- Parun.CardSpec's "CR 400.11c no card asks IsBound
    -- in a wish's filter" is what keeps a card out of that position, and
    -- Parun.OutsideTheGameSpec proves the atom answers nothing there.
    slotObjects :: Map.Map SlotName.SlotName (Set.Set ObjectId.ObjectId),
    -- CR 115.1 / 707.10e: whether the spell or ability a slot holds could have
    -- this object as its every target, for CouldBeTargetedBy. Supplied
    -- by the caller, this module holding no game state and no targeting, and
    -- by CR 603.4's two checks and a resolution's effectContext
    -- (Parun.Engine.Resolve.Slots.framedByRetargets); `const (const False)`
    -- elsewhere, and Parun.FilterPositionLintSpec's "CR 603.4 no card asks
    -- CouldBeTargetedBy outside an intervening if or an effect's ref" keeps a
    -- card out of those. LAZY for slotAmount's reason.
    slotCouldTarget :: SlotName.SlotName -> Recipient.Recipient -> Bool,
    -- CR 106.7: the types of mana an object could produce, for
    -- CouldProduceTypeOf, which runs each ability on the board
    -- (Parun.Engine.Production.couldProduce). Supplied by a target slot's
    -- context, a resolution's effectContext and a spell's reduction of its own
    -- cost; `const Set.empty` elsewhere, and Parun.FilterPositionLintSpec's
    -- "CR 106.7 no card asks CouldProduceTypeOf outside a target slot, an
    -- effect's ref or a spell's own cost reduction" keeps a card out of those.
    couldProduce :: ObjectId.ObjectId -> Set.Set ManaType.ManaType,
    -- CR 702.122d / 702.196b / 101.2: per keyword cost part, the objects an
    -- effect in force says can't pay it, for the one atom that asks
    -- (CantPayKeywordCost). Supplied by the caller for sourceMeasures' reason --
    -- this module holds no game state and cannot gather another permanent's
    -- static abilities -- and by ONE caller, Parun.Engine.Cost.tapCandidates,
    -- which is the single pool both CR 118.3's payability gate and the payment
    -- prompts of rules 702.122a and 702.196a read.
    --
    -- LAZY VALUES, and load-bearingly so: filling one walks the battlefield
    -- through Parun.Engine.KeywordCostRestriction.prohibited, and no filter that
    -- omits the atom ever forces it -- which is what lets that one caller supply
    -- it for every tapping and returning cost while only a keyword's criterion
    -- pays for it.
    --
    -- EMPTY in contextFor below and so in every other builder, leaving the atom
    -- vacuously False and `Not (CantPayKeywordCost _)` vacuously True: a position
    -- with no prohibition gathered admits every candidate, which is the direction
    -- a prohibition nobody printed must take.
    cantPayKeywordCost :: Map.Map KeywordCostPart.KeywordCostPart (Set.Set ObjectId.ObjectId),
    -- CR 201.1 / 709.4a: the NAMES of the objects the surrounding announcement's
    -- slots hold, for the one atom that compares a candidate's against them
    -- (Shares Name Bound, Harness the Storm). Supplied by the caller for
    -- sourceMeasures' reason -- this module holds no game state and cannot read an
    -- object's names -- through Parun.Engine.Projection.framedBySlots, where a
    -- target slot's Filter is matched and where every one of a resolution's
    -- positions is (Bifurcate's search filter, Hour of Glory's hand sweep, Grim
    -- Reminder's life loss amount, an attach destination).
    --
    -- Separate from `slotObjects` above rather than derived from it, and that is
    -- the same division sourceMeasures makes against `source`: an id is not a name
    -- until a board has been asked.
    --
    -- LAZY, and load-bearingly so: filling it costs one projection per bound
    -- object, and no filter that omits the atom ever forces it.
    --
    -- EMPTY in contextFor below, so the atom is vacuously False in a position
    -- framedBySlots does not frame. Which
    -- direction an unfilled read takes is the ATOM's choice rather than a rule
    -- this record imposes: the arm in `matches` below decides it, and
    -- slotControllers' ControllerRelatesToBound chooses True where this one chooses
    -- False.
    --
    -- What keeps a card out of those positions is Parun.FilterPositionLintSpec's
    -- "CR 709.4a no card asks a framed Shares Name outside a mode's target slot, a search filter, a hand sweep, a resolution's amount, an effect's object, a clause's if, a repeat's condition, a stored player effect, a discard cost, a cast trigger's spell, a cast offer's restriction, an affected set or a static protection grant",
    -- the sweep sourceMeasures' and defendingPlayer's siblings each have.
    slotNames :: Map.Map SlotName.SlotName (Set.Set CardName.CardName),
    -- CR 702.47a / 608.2h: the names of the cards spliced onto the spells the
    -- slots hold, for Shares Name at Anchor.Spliced, read as the spell last
    -- existed on the stack, since CR 702.47e strips the splice once it leaves.
    -- `slotNames` above in every respect, and under the same lint.
    slotSplicedNames :: Map.Map SlotName.SlotName (Set.Set CardName.CardName),
    -- CR 110.2: the CONTROLLERS of the objects the surrounding announcement's
    -- slots hold, for the one atom that compares a candidate's against them
    -- (ControllerRelatesToBound, Bioshift). `slotNames` above in every respect --
    -- filled by Parun.Engine.Projection.framedBySlots for a target slot's Filter
    -- and a resolution's positions (Glamer Spinners' attach destination),
    -- separate from `slotObjects` because an id
    -- is not a controller until a board has been asked, lazy so that a filter
    -- omitting the atom never forces the projection, and read through CR 608.2h's
    -- last-known reader so a bound object that has left is still answerable. A
    -- PLAYER a slot holds is here as themselves (Portal Manipulator).
    --
    -- What keeps a card out of the positions this is empty in is Parun.FilterPositionLintSpec's
    -- "CR 110.2 no card asks ControllerRelatesToBound outside a mode's target slot, an attach destination, a stored class, an effect's object, a clause's if or a resolution's amount",
    -- slotNames' sweep with more riding on it: that atom is a silent False
    -- elsewhere and this one a silent True.
    --
    -- ABSENT versus EMPTY is the one place it differs, and the atom's vacuous
    -- direction is why: a key is here for every slot the caller bound, so a
    -- missing key is a slot nothing has named yet -- CR 601.2c's offer, made
    -- before either target is chosen -- and an empty set is a bound object with no
    -- controller at all (CR 108.4's card in a library). The atom widens on the
    -- first and refuses on the second.
    slotControllers :: Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId),
    -- CR 110.2 with CR 303.4b: the controllers of the permanents the objects the
    -- resolution's slots hold are ATTACHED TO, for the one atom that compares a
    -- candidate's controller against them (ControllerRelatesToBound under
    -- Hop.Host, Simic Guildmage's "another permanent with the same controller"). One question
    -- further along than `slotControllers` above -- that field asks who controls
    -- the bound object, this one who controls what the bound object enchants --
    -- and a separate field rather than a read through `slotObjects` for that
    -- field's reason: an id is neither a host nor a controller until a board has
    -- been asked.
    --
    -- `slotCreatureTypes` below in every other respect: lazy, filled by
    -- Parun.Engine.Projection.framedBySlots, empty elsewhere where the atom is a
    -- silent False, and Parun.FilterPositionLintSpec's "CR 110.2 no card asks
    -- a hopped ControllerRelatesToBound outside a resolution's own positions" to keep
    -- a card to the position the pool exercises.
    --
    -- Read LIVE rather than through CR 608.2h's last-known reader, which is the
    -- one place it parts from its neighbours: the bound object's HOST is a
    -- battlefield permanent, and "the permanent the Aura is attached to" is a
    -- question about the board as the ability resolves. CR 608.2b has already
    -- dropped a target Aura that left.
    slotHostControllers :: Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId),
    -- CR 205.2a with CR 303.4b: the CARD TYPES of the permanent the SUBJECT of
    -- the attach now being performed is attached to, for the one atom that asks
    -- about them (HostOfSubjectHasCardType, Enchantment Alteration's "another
    -- permanent of that type").
    --
    -- Here rather than in the per-candidate View, where `canHostSubject` is, for
    -- the division that field's own note draws: this is one reading of the
    -- subject's host, the same for every candidate in the match, which is
    -- `sourceMeasures`'s side of it. Keyed by nothing, because the subject is not a
    -- slot the caller bound but the permanent Parun.Engine.Attach.hostsAmong was
    -- handed -- so hostsAmong fills it into the Context it took from its caller
    -- rather than the caller filling it, and hostsAmong is the one filler.
    --
    -- EMPTY everywhere else, where the atom is a silent False, and
    -- Parun.FilterPositionLintSpec's "CR 205.2a no card asks
    -- HostOfSubjectHasCardType outside a position an attach frames" keeps a card
    -- out of those. Empty is also an honest answer inside an attach: a subject
    -- attached to nothing, or to a player (CR 303.4b), has no host card type.
    --
    -- Read through the PROJECTION (CR 613), not the printed face: a creature
    -- animated into a land, and a land Song of the Dryads has turned into one,
    -- are the type the rule asks about.
    subjectHostCardTypes :: Set.Set CardType.CardType,
    -- CR 205.3m: the CREATURE TYPES of the objects the slots hold, for
    -- Shares CreatureType Bound -- Heirloom Blade's "shares a
    -- creature type with it", through Binding.triggerSource a kinship card's
    -- "with this creature", and a sibling target slot's (Unbury). Filled by
    -- Parun.Engine.Projection.framedBySlots; empty elsewhere, where the atom
    -- widens, and Parun.FilterPositionLintSpec's "CR 205.3m no card asks a
    -- slot-anchored Shares CreatureType outside a resolution's own positions,
    -- a target slot, a gate cost or an edict" keeps a card out of those. Each member's types under its
    -- controller (CR 110.2), Nothing for one with none, so a narrowed Bound reads
    -- one player's members and a plain one the union.
    slotCreatureTypes :: Map.Map SlotName.SlotName (Map.Map (Maybe PlayerId.PlayerId) (Set.Set Subtype.Subtype)),
    -- CR 205.2a: the CARD TYPES of the objects the slots hold, for Shares
    -- CardType Bound -- Confusion in the Ranks' "shares a card type with it", a
    -- sibling target slot's (Gauntlets of Chaos). `slotCreatureTypes` above in
    -- every respect, under that lint too.
    slotCardTypes :: Map.Map SlotName.SlotName (Set.Set CardType.CardType),
    -- CR 105.2: the COLOURS of the objects the slots hold, for Shares Color
    -- Bound -- radiance's "each other creature that shares a color with it"
    -- (Rally the Righteous). `slotCreatureTypes` above in every respect, under
    -- that lint too. A resolution's slot holding mana answers with the mana's
    -- colours (C.A.M.P., Parun.Engine.Resolve.Slots.framedByMana).
    slotColors :: Map.Map SlotName.SlotName (Set.Set Color.Color),
    -- CR 608.2c: the MEASURES of the object a resolution's slot holds, for the
    -- Measures atom's OfBound operand (Profaner of the Dead's "the exploited
    -- creature's toughness"). `slotCreatureTypes` above in every respect but one
    -- -- the same filler (Parun.Engine.Projection.framedBySlots), the same CR
    -- 608.2h last-known reader so the sacrificed creature is still answerable, the
    -- same laziness, the same vacuous False elsewhere, and
    -- Parun.FilterPositionLintSpec's "CR 208.1 no card compares against a bound
    -- object outside a resolution's own positions" to keep a card to the position
    -- the pool exercises.
    --
    -- ONE number per slot and measure rather than a set, and a slot naming
    -- several objects has no key at all: CR 115.10a's group binding is read by
    -- "those cards" payloads, and no printed comparison asks a group for a
    -- single number.
    slotMeasures :: Map.Map (SlotName.SlotName, Measure.Measure) Integer,
    -- CR 601.2c / 603.2: the PLAYERS the surrounding resolution's slots name --
    -- `slotObjects` above's player half (Parun.Engine.Binding.playersBySlot),
    -- filled beside it by Parun.Engine.Projection.framedBySlots.
    --
    -- A replacement's CONDITION reads the players Parun.Types.ActiveReplacement
    -- captured beside its objects. Its PATTERN names a slot's player through
    -- ControllerRelation.InSlot instead, baked as the row is installed.
    --
    -- `matches` below reads it for IsBound against a player view, for an
    -- unbaked HeldByBound and for IsAttackingPlayer's InSlot. It is otherwise a channel
    -- THROUGH this record to Parun.Engine.Count.playersFor, which is handed CR
    -- 113.7's SOURCE and needs the resolution's own slots instead: an ability's targets and its trigger's
    -- bindings are stamped on the ABILITY object on the stack, and a source is not
    -- its stack object, so a read off the source's bindings answers nothing for
    -- every ability (see #1783). A spell is the one object for which the two agree.
    --
    -- ABSENT versus EMPTY as slotControllers above, and the two mean what they do
    -- there: a key is here for every slot the caller bound, so a missing key is a
    -- position that bound no such slot -- where playersFor falls back to the
    -- source's own bindings, the read every caller building no resolution context
    -- still gets -- and an empty set is a slot bound to no player at all, which
    -- that function declines rather than widening.
    slotPlayers :: Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId),
    -- CR 120.1: each object a slot binds, beside View.dealtDamageTo's and
    -- View.dealtDamageEarlier's answers for it, for DealtDamageTo's InSlot
    -- dealer. Filled by Parun.Engine.Projection.framedBySlots by id, so a
    -- departed target still answers (CR 400.7), with a key for every slot it
    -- names, so one naming no object refuses; lazy for sourceDealtDamage's
    -- reason.
    slotDealtDamage :: Map.Map SlotName.SlotName [(ObjectId.ObjectId, Set.Set (Recipient.Recipient, DamageKind.DamageKind, Set.Set CardType.CardType, Bool), Set.Set (Recipient.Recipient, DamageKind.DamageKind, Set.Set CardType.CardType))],
    -- CR 601.2b / 603.2: the NUMBERS the surrounding announcement's bindings hold,
    -- keyed by slot -- "that much" as the trigger's own event stamped it
    -- (Parun.Engine.Binding.eventAmount), the X a caster just named
    -- (Parun.Engine.Binding.variableX), and the amount an effect of the resolution
    -- itself stamped on a slot (Parun.Engine.Resolve.Common.bindAmountSlot).
    --
    -- TWO readers. It is a channel THROUGH the context to Parun.Engine.Quantity's
    -- InSlot arm, which Parun.Engine.Target.slotContext evaluates a target slot's
    -- CR 202.3 computed bound in, and which has no other way to reach an
    -- announcement not yet stamped on an object: CR 603.3d chooses a trigger's
    -- targets before the ability object carries any binding at all, and CR 601.2c
    -- chooses a spell's before Cast.castProposed stamps the X onto it. It is
    -- also what the Measures atom's AmountInSlot operand reads, which is a read
    -- `matches` makes directly.
    --
    -- The other fillers: Parun.Engine.Resolve.Slots.effectContext supplies the
    -- resolving object's own stamped amounts, which is the position that operand
    -- is written in, and CR 603.4's two intervening-"if" checks
    -- (Parun.Engine.Event.Trigger.interveningHolds and CR 608.2a's re-check,
    -- Parun.Engine.Stack.interveningStillHolds) supply the amounts the trigger
    -- event bound and CR 107.3m's announced X through
    -- Parun.Engine.Condition.interveningAmounts -- the X an enters-the-battlefield
    -- trigger's alone, and off the entering PERMANENT, which CR 400.7 left with no
    -- bindings to stamp it on.
    -- Parun.Engine.Projection.printedRowLives supplies the same X to a printed
    -- entry replacement's "if" clause.
    --
    -- Empty in contextFor below, so a bound evaluated
    -- outside a target slot and outside a resolution reads no announcement. What that unfilled read
    -- then ANSWERS is Parun.Engine.Quantity's InSlot arm's call, not this record's:
    -- each reader of each field here picks its own vacuous direction, and
    -- slotControllers above is the one that picks the widening one.
    boundAmounts :: Map.Map SlotName.SlotName Integer,
    -- | CR 123.6e's "that sticker": the sticker an earlier instruction bound at
    -- each slot. Empty in contextFor; filled by Resolve.Slots.effectContext and
    -- Target.slotContext.
    slotStickers :: Map.Map SlotName.SlotName StickerRef.StickerRef,
    -- | CR 701.38a: the player-vote tallies an earlier instruction bound at each
    -- slot, for Parun.Engine.Quantity's VotesReceived. Empty in contextFor;
    -- filled by Resolve.Slots.effectContext and Target.slotContext.
    slotVotes :: Map.Map SlotName.SlotName (Map.Map PlayerId.PlayerId Natural.Natural),
    -- CR 303.4b's "enchanted": WHICH object the SOURCE is attached to, for the one
    -- atom that compares a candidate against it (IsHostOfSource). The id and not a
    -- view, because the answer is one reading of the source and the same for every
    -- candidate -- the division sourceMeasures makes against `source`. View.attachedTo
    -- is the same read in the other direction, per candidate.
    --
    -- Filled by Parun.Engine.SourceContext with every other source-derived
    -- field, so every position framed by its source answers it (Ray of Frost,
    -- Oppressive Rays, Pariah): live off the board, or for a source that has
    -- left, the host it had as it left (CR 608.2h, Game.hostWithLastKnown).
    --
    -- Nothing in contextFor below, and the atom answers False on that Nothing --
    -- its own arm's choice, not a rule about this record, slotControllers above
    -- being the field whose atom chooses True instead. What keeps a card out of
    -- the positions read through a bare contextFor is Parun.FilterPositionLintSpec's
    -- "CR 303.4b no card asks IsHostOfSource where the source's host is unknown".
    sourceAttachedTo :: Maybe ObjectId.ObjectId,
    -- CR 108.3 / 303.4b / 508.5 / 607.2d / 607.2f: the players the SOURCE names (its
    -- owner, its enchanted player, sourceAttachedTo's other destination, its defending
    -- player, its chosen player, and the players who last chose each of its
    -- words), for
    -- IsAttackingPlayer's, HeldBy's and IsPlayer's NamedBySource. Filled beside sourceAttachedTo
    -- by Parun.Engine.SourceContext through its sourcePlayersWithLastKnown.
    -- Empty in contextFor, where the atom answers False; Parun.FilterPositionLintSpec's
    -- "CR 303.4b no card asks IsAttackingPlayer or HeldBy of a player the
    -- filter cannot read" keeps a card out of those positions.
    sourcePlayers :: Map.Map SourcePlayer.SourcePlayer (Set.Set PlayerId.PlayerId),
    -- The object the surrounding Quantity is evaluated against, which
    -- IsAttachedTo Evaluated compares a candidate's host with and IsEvaluated the
    -- candidate itself. Filled by Parun.Engine.Quantity's Count and
    -- DamageDealtThisTurn arms, and with the damage's source (CR 120.1) by
    -- Parun.Engine.Replacement.matchesDamageRecipient; Nothing everywhere else,
    -- where the atoms answer False. Parun.FilterPositionLintSpec's "CR 613.4c no
    -- card asks an evaluated-object atom outside a Count, a damage tally, a
    -- damage pattern's recipient or a static protection grant" keeps a card to
    -- the filled positions and the grant Parun.Engine.Projection bakes first.
    evaluated :: Maybe ObjectId.ObjectId,
    -- That object's view, for Shares at Evaluated (Coat of Arms' "shares at
    -- least one creature type with it", Locket of Yesterdays' "with the same
    -- name as that spell"). `evaluated` above's filler, position and lint; the
    -- view the Count arm was handed, so the CR 613 projection's and not the
    -- printed characteristics. Nothing where unfilled, and the atom then answers
    -- False.
    evaluatedView :: Maybe View,
    -- CR 903.3e: the creature types of the perspective player's commanders, at
    -- their current characteristics in any zone, for Shares CreatureType
    -- YourCommander (Path of Ancestry). Filled by
    -- Parun.Engine.Projection.framedByCommanders, which a spend trigger's match
    -- calls (Parun.Engine.ManaRider.spentOnMatches); empty everywhere else, so
    -- the atom answers False, and Parun.FilterPositionLintSpec keeps a card to
    -- that position.
    commanderCreatureTypes :: Set.Set Subtype.Subtype,
    -- CR 400.7 / 607.5: the objects an effect of the SOURCE's reading abilities
    -- put onto the battlefield, as those objects, for EnteredWithSource (Animate
    -- Dead's enchant ability). Filled from GameState.enteredWith by
    -- Parun.Engine.SourceContext; empty in contextFor
    -- below, and the atom then matches nothing. LAZY: filling it scans the
    -- relation.
    sourceEntrants :: Set.Set ObjectId.ObjectId,
    -- CR 607.1 / 607.5: which way an effect of the SOURCE's reading abilities
    -- moved counters on each object, as that object, for CounterLinkedToSource
    -- (Cyclopean Tomb). sourceEntrants' twin, filled from
    -- GameState.counteredWith; empty in contextFor below. LAZY.
    sourceCountered :: Map.Map ObjectId.ObjectId (Set.Set (CounterLinked.CounterLinked Keyword.Type.Keyword)),
    -- CR 108.3: the OWNER of the SOURCE, for Shares Owner Source (CR
    -- 702.140a's "with the same owner as this spell"). Off Object.owner rather
    -- than off `perspective`:
    -- CR 109.5's "you" is the CONTROLLER, a different player for a spell cast off
    -- somebody else's card. Filled by Parun.Engine.SourceContext; the atom is
    -- MINTED by the rule (Parun.Engine.Keyword.mutateTarget) into a target slot,
    -- and Parun.FilterPositionLintSpec's "CR 702.140a no card writes a
    -- source-owner comparison" keeps card data from writing it.
    --
    -- Nothing in contextFor below and for a source the state no longer holds,
    -- and the atom answers False on that Nothing.
    sourceOwner :: Maybe PlayerId.PlayerId,
    -- CR 201.4: the names the SOURCE has chosen, keyed by the player who chose
    -- each, for the one atom that compares a candidate's against them
    -- (HasChosenName, Ancient Vendetta). Filled by
    -- Parun.Engine.SourceContext with the source's other choices, so every
    -- position framed by its source answers it: a resolution's (CR 608.2d's
    -- choice during a resolution -- Ancient Vendetta's search, Predict's tally,
    -- Petra Sphinx's revealed card) and a replacement row's, where rule
    -- 702.16e's MINTED shield writes it (CR 614.1c's as-enters choice, Runed
    -- Halo), a target slot's (Declaration of Naught's "target spell with
    -- the chosen name", chosen as it entered) and a static ability's affected
    -- set (Immediate Action's, chosen by CR 702.106a), among them.
    --
    -- The SOURCE's and not a slot's, which is what separates it from slotNames
    -- above: CR 201.4's name is not an object, so no slot ever holds it, and
    -- Parun.Types.ObjectChoices.names is where both this and CR 614.1c's as-enters
    -- twin put it.
    --
    -- Read LIVE off the board rather than captured when the resolution began: CR
    -- 608.2c has the controller follow the instructions in order, so Ancient
    -- Vendetta's search sees the name its own earlier clause chose. That is the
    -- stale-read shape this field exists on the far side of.
    --
    -- EMPTY in contextFor below, so the atom is vacuously False wherever no
    -- source frames the read -- an empty intersection, which is this atom's arm
    -- answering rather than a posture the record enforces; slotControllers'
    -- atom answers True on ITS unfilled read. What keeps a card out of those
    -- positions is Parun.FilterPositionLintSpec's "CR 201.4 no card asks
    -- HasChosenName outside an admitted position". That lint is an ALLOWLIST,
    -- narrower than where this field is filled: it refuses every standing
    -- position but a static ability's affected set (Immediate Action), which is
    -- what Parun.CardSpec's StandingHostFramed exists to keep apart from an
    -- effect's own ObjectRef, and a replacement row's own Filter, which
    -- Parun.Engine.Replacement.candidateContext fills (Gideon's Intervention).
    sourceChosenNames :: Map.Map PlayerId.PlayerId (Set.Set CardName.CardName),
    -- CR 123.6: what the stickers on the permanent whose PROTECTION ability
    -- wrote the filter say, for NameStartsLikeCarrierSticker (Knight in _____
    -- Armor). Supplied by the caller for slotNames' reason, and by the four
    -- positions rule 702.16 reads a quality in:
    -- Parun.Engine.Replacement.candidateContext (rule 702.16e's shield),
    -- Parun.Engine.Target.targetable (rule 702.16b),
    -- Parun.Engine.AttachRestriction.barredBy (rules 702.16c and 702.16d) and
    -- Parun.Engine.CombatRestriction.cantBeBlockedBy (rule 702.16f).
    --
    -- The CARRIER's and not `source`'s, which is what separates it from
    -- sourceChosenNames above: in three of those four positions the carrier IS
    -- the context's source, but rule 702.16b's quality is matched AGAINST the
    -- aiming object, so Parun.Engine.Target puts that object in `source` and the
    -- protected candidate here.
    --
    -- Read LIVE off the board, sourceChosenNames' posture: CR 609.7b rechecks a
    -- prevention shield's source half at the event, and a permanent's static
    -- ability is asked afresh every time.
    --
    -- Empty in contextFor below, so the atom is vacuously False in every position
    -- but those four. What keeps a card out of the other positions is
    -- Parun.FilterPositionLintSpec's "CR 123.6 no card asks
    -- NameStartsLikeCarrierSticker outside a keyword's own filter".
    carrierStickers :: Seq.Seq StickerContent.StickerContent,
    -- CR 702.16b / CR 702.16k: the controller of the spell or ability being
    -- AIMED, which rule 702.16k's targeting clause names beside the source
    -- object's -- "can't be targeted by spells or abilities the specified player
    -- controls". Read by the atoms that ask who an object belongs to
    -- (OfRelatedPlayer, OfSpecificPlayer), and filled by the one position that
    -- judges a protection quality against an aiming object,
    -- Parun.Engine.Target.targetable, for a permanent and (through
    -- Parun.Engine.PlayerEffect.protectedFromGiven) a player alike.
    --
    -- Nothing in the other three positions rule 702.16 reads a quality in, and
    -- rightly: its damage clause names "sources controlled by the specified
    -- player", and its Aura, Equipment and blocking clauses name objects that
    -- player controls, so each of those judges the OBJECT the atom is matched
    -- against -- which is what the atom's own arm reads when this is unfilled.
    --
    -- NESTED, because the two Maybes answer different questions: the outer says
    -- whether an aiming spell or ability frames the match at all, and the inner
    -- is CR 109.5's "you" for it, which the caller may not know (see
    -- Parun.Engine.Target's `perspective`). An unknown "you" names nobody and
    -- adds nothing to the source's two halves, the vacuous posture every
    -- player-referencing question here takes.
    --
    -- Not derivable from the aiming object's own view: CR 113.8 with CR 109.5
    -- fix an activated ability's controller as the player who activated it, so
    -- a source stolen in response keeps its activator here. The
    -- cast-prohibition scenario "an opponent's ability still can't target the
    -- protected player once she steals its source in response" proves it.
    aimingController :: Maybe (Maybe PlayerId.PlayerId),
    -- CR 105.2: the colours the SOURCE chose as it entered (CR 614.1c), for the
    -- atom that asks whether a candidate or an anchor wears one (HasChosenColor,
    -- Gauntlet of Power) and the quantity that counts them (Quantity.ChosenColorsItIs). CR 607.2d links the choosing ability to every ability printed
    -- beside it that names "the chosen color", so every position framed by its
    -- source fills it: Parun.Engine.SourceContext fills every choice at once
    -- (Caged Sun's affected set, Pentarch Paladin's target slot, Kindred
    -- Discovery's trigger condition, Tablet of the Guilds' intervening "if",
    -- Brass Herald's resolution, Doom Cannon's cost). CR 106.6's mana restriction reads it off the
    -- MANA UNIT instead (Parun.Engine.Mana.admitsUnder, Throne of Eldraine), for
    -- sourceChosenSubtype's reason below. A granted bare protection quality
    -- never reaches it: Parun.Engine.Keyword.withChoices bakes the choice
    -- out, a static grant's as it applies (Cho-Manno's Blessing) and a
    -- resolution's as it is stored (Stave Off).
    --
    -- The SOURCE's, sourceChosenNames' direction rather than carrierStickers':
    -- the permanent whose ability asks is the permanent that made the choice, and
    -- the candidate is what the filter is matched against. ObjectChoices.colors is
    -- per-incarnation (CR 707.6 does not copy it), so two Gauntlets naming two
    -- colours answer differently on the one board.
    --
    -- Empty in contextFor below, so the atom is vacuously False wherever no
    -- source frames the read. What keeps a card out of those positions is
    -- Parun.FilterPositionLintSpec's "CR 607.2d no card asks HasChosenColor or
    -- HasChosenSubtype outside an admitted position".
    sourceChosenColors :: Set.Set Color.Color,
    -- CR 905.2b: what each player noted during the draft (Player.draftNotes),
    -- for Noted, which asks the perspective player's. Filled by contextIn;
    -- empty in contextFor, so the atom is vacuously False off a game.
    draftNotes :: Map.Map PlayerId.PlayerId (Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote)),
    -- CR 607.2n: GameState.exiledBeforeGame, for IsExiledWithSource's
    -- WithCardsNamed pile. Filled by contextIn; empty in contextFor.
    exiledBeforeGame :: Map.Map ObjectId.ObjectId CardName.CardName,
    -- CR 109.5: each player (GameState.players), for the Measures atom's Yours
    -- operand, which asks the perspective player's counters or life total.
    -- Filled by contextIn; empty in contextFor, where the operand reads nothing.
    playerRecords :: Map.Map PlayerId.PlayerId Player.Player,
    -- CR 110.2: does this player match HeldByMatching's nested player Filter,
    -- in the given Context? Parun.Engine.Count.playerMatches, so the nest's
    -- board atoms (Controls) are baked for that player. Filled by
    -- Parun.Engine.SourceContext.framedWith; admits no one in contextFor and
    -- contextIn.
    holderMatches :: Context -> PlayerId.PlayerId -> Filter.Filter Keyword.Type.Keyword -> Bool,
    -- CR 205.3: the subtypes the SOURCE chose as it entered (CR 614.1c), for the
    -- one atom that asks whether a candidate wears it (HasChosenSubtype). Filled
    -- where sourceChosenColors above is, and read the same way (Obelisk of Urd,
    -- From the Rubble, Doom Cannon).
    --
    -- One more caller, which reads it from elsewhere: Parun.Engine.Mana.admitsUnder
    -- reads it off the MANA UNIT, because a CR 106.6 restriction is asked when the
    -- source may be gone: CR 106.6a makes the restriction the ability's, so the
    -- answer is the one baked in when the mana was produced
    -- (Parun.Types.ManaUnit.sourceChoices, Pillar of Origins). That caller
    -- overrides whatever this field holds.
    --
    -- Vacuously False everywhere else, sourceChosenColors's posture, and fenced by
    -- the same lint's subtype twin.
    sourceChosenSubtype :: Maybe (NonEmpty.NonEmpty ChosenSubtype.ChosenSubtype),
    -- CR 205.2a: the card type the SOURCE chose as it entered (CR 614.1c), for
    -- HasChosenCardType. Filled where sourceChosenColors above is, and Nothing
    -- everywhere else, so the atom is vacuously False there.
    sourceChosenCardType :: Maybe (NonEmpty.NonEmpty CardType.CardType),
    -- CR 607.2d: the number the SOURCE last chose, for Quantity.ChosenNumber
    -- and NameStickerTest.BeginningWithChosenLetter.
    -- Filled where sourceChosenColors above is.
    sourceChosenNumber :: Maybe Natural.Natural,
    -- CR 607.2d: the objects the SOURCE last chose (ObjectChoices.objects), for
    -- IsChosenObject. Filled where sourceExiled is, and empty everywhere else.
    sourceChosenObjects :: Set.Set ObjectId.ObjectId,
    -- CR 607.2a: the last card exiled with the source, for IsLastExiledWithSource.
    -- Filled by one caller only, Parun.Engine.Mana.admitsUnder, off the MANA UNIT
    -- (Parun.Types.ManaUnit.sourceLastExiled, Ice Cauldron) for sourceChosenSubtype's
    -- reason. Nothing everywhere else, so the atom is vacuously False there, and
    -- Parun.FilterPositionLintSpec keeps a card to a mana restriction.
    sourceLastExiled :: Maybe ObjectId.ObjectId,
    -- CR 607.2a: every card in exile linked to the source, with its link, for
    -- IsExiledWithSource. Filled for every source by
    -- Parun.Engine.SourceContext.framedWith, sourceEntrants's twin, and keyed by
    -- the object, so the link outlives the permanent becoming a copy that keeps
    -- the referring ability (CR 607.1a). Empty in contextFor below, so the atom
    -- is vacuously False wherever no source frames the read.
    sourceExiled :: Map.Map ObjectId.ObjectId ExileLink.ExileLink,
    -- CR 607.5: the acquisition of the source's abilities the reading ability
    -- came with, under which it reads sourceExiled and Quantity's exiled piles
    -- (Binding.isLinkedExile). Set by Parun.Engine.SourceContext.withChoices;
    -- Nothing in contextFor below, where a reader falls back to the source's
    -- acquisition now (Parun.Engine.Game.acquisitionOf).
    sourceAcquisition :: Maybe Acquisition.Acquisition,
    -- | CR 607.5: the name of the ability doing the reading, for what it means by
    -- "exiled with" its source (Binding.isLinkedExile): the resolving ability's
    -- (Parun.Engine.Resolve.Slots.effectContext) or the one being activated
    -- (Parun.Engine.Cost.ceilingOf), or the one announcing a target slot
    -- (Parun.Engine.Target.slotContext). Nothing for a reader the source has as
    -- its own, which is every static ability, and in contextFor below.
    reader :: Maybe AbilityName.AbilityName,
    -- | CR 801.11: the player whose range of influence bounds what the ability
    -- sees, where that is not `perspective` (Parun.Engine.Count.reachOf): a
    -- player-effect row's controller, whose filter may read the affected player
    -- as "you" (Parun.Engine.PlayerEffect.contextFor). Nothing in contextFor
    -- below.
    ranger :: Maybe PlayerId.PlayerId,
    -- CR 608.2d: every candidate the enclosing position offers, by its view,
    -- for the Measures atom's OfEachOtherCandidate operand. Filled by
    -- amongCandidates, whose callers are an edict's pool
    -- (Parun.Engine.Replacement.sacrificeCandidates), the battlefield's
    -- (Parun.Engine.Resolve.Slots.battlefieldMatching), a target slot's
    -- (Parun.Engine.Target.admittedListGiven), a hand's
    -- (Parun.Engine.Resolve.Slots.handCardsOf), the graveyards' its
    -- controller chooses from (Parun.Engine.Resolve.Common.graveyardCards), a
    -- bound group's (Parun.Engine.Resolve.Slots.matchingFromAmong) and a
    -- leaves-the-battlefield trigger's (Parun.Engine.Event.Match.leaves);
    -- and beside it by Parun.Engine.Projection.affectsFramed, for a static
    -- ability's Matching set; Nothing everywhere else,
    -- so the operand is vacuously False there, and Parun.FilterPositionLintSpec
    -- keeps a card to those positions. `Just Map.empty` is the pool-gathering
    -- read: with no other candidate to compare against, every comparison holds.
    candidateMeasures :: Maybe (Map.Map ObjectId.ObjectId View),
    -- CR 109.2 / 801.11: the projected view of every permanent the reader
    -- sees (Parun.Engine.SourceContext.seenPermanents), for Shares at
    -- Anchor.AnyObject's Permanents. Filled lazily by Parun.Engine.Projection.framedBySlots
    -- and Parun.Engine.SourceContext.framedWith; empty in contextFor below, so the atom is vacuously False there, and
    -- Parun.FilterPositionLintSpec keeps a card to the positions it is filled in.
    battlefieldViews :: Seq.Seq View,
    -- CR 404.1: the projected view of every card in every graveyard, for Shares
    -- at Anchor.AnyObject's GraveyardCards; filled and left empty exactly as
    -- battlefieldViews is.
    graveyardViews :: Seq.Seq View,
    -- CR 406.1: the view of every card in exile, for Shares at
    -- Anchor.AnyObject's ExiledCards. Filled lazily where sourceExiled is, so
    -- a nested IsExiledWithSource reads the source's pile; empty in contextFor
    -- below, so the atom is vacuously False wherever no source frames the read.
    exiledViews :: Seq.Seq View,
    -- CR 401.2: the view of the top card of every library, for Shares at
    -- Anchor.AnyObject's LibraryTops; filled and left empty exactly as
    -- exiledViews is.
    libraryTopViews :: Seq.Seq View,
    -- CR 601.2i / 801.11: the view of every spell cast this turn within the reader's range, as it became cast, for
    -- Shares at Anchor.AnyObject's SpellsCastThisTurn; filled and left empty
    -- exactly as battlefieldViews is.
    castViews :: Seq.Seq View,
    -- CR 608.2c: the views of the objects each slot holds, for Shares at
    -- Anchor.AnyObject's BoundAt -- Creeping Dread's "the card you discarded"
    -- out of everyone's. Filled lazily by Parun.Engine.Projection.framedBySlots
    -- through CR 608.2h's last-known reader, slotCardTypes' reading; empty in
    -- contextFor below, so the atom is vacuously False there, and
    -- Parun.FilterPositionLintSpec keeps a card to the positions it is filled in.
    slotViews :: Map.Map SlotName.SlotName (Seq.Seq View),
    -- | CR 107.2 / 208.3: an object's missing power or toughness reads 0 in
    -- Parun.Engine.Quantity's Measure arm rather than Nothing. Set by
    -- Parun.Engine.Condition.holds and Parun.Engine.Resolve.Slots.effectContext,
    -- and cleared for an AtMost limit, which skips a number its object lacks
    -- (Drain Life); False in contextFor below.
    zeroMissingPowerToughness :: Bool,
    -- | CR 800.4i: a count over what one specific player who has left the game
    -- controls or holds reads what they had just before leaving
    -- (Parun.Engine.Count.departedHoldings). Set where a one-shot effect or CR
    -- 603.4's "if" reads (Resolve.Slots.effectContext, Event.Trigger.triggerFrame,
    -- Stack.interveningStillHolds); unset, a continuous effect's or a state
    -- trigger's context, which reads the board as it is
    -- (docs/decisions/what-a-count-reads-of-a-player-who-has-left-the-game.md).
    recallsDeparted :: Bool,
    -- | CR 601.2i: what a quantity read on the board the source spell became
    -- cast on, for Parun.Engine.Quantity's AsCast arm. Filled lazily by
    -- Parun.Engine.Projection.framedWith; 0 in contextFor below, which frames no
    -- spell's casting.
    asCast :: Quantity.Quantity -> Maybe Integer,
    -- | CR 701.8a: views of the permanents the stack object this id names would
    -- destroy if it resolved now, for the WouldDestroy atom. Filled lazily by
    -- Parun.Engine.Resolve.gateHolds, a clause's if; empty in contextFor below.
    wouldDestroy :: ObjectId.ObjectId -> [View],
    -- | CR 405.1: the view of every object on the stack, for the TargetedBy
    -- atom, and of each a slot names that has left it, as it last existed (CR
    -- 608.2h). Filled lazily by Parun.Engine.SourceContext.framedWith, the
    -- departed by Parun.Engine.Projection.framedBySlots; empty in contextFor
    -- below, so the atom is vacuously False there, and
    -- Parun.FilterPositionLintSpec keeps a card to the positions it is filled in.
    stackViews :: Seq.Seq View
  }

-- A Context for every match whose Filter cannot name a context-relative atom --
-- that is, every match but a target slot's, CR 702.149a's trigger condition and
-- CR 509.1b's blocking gate. The OfSource operand reaches a card only through
-- Parun.Engine.Keyword's own minted abilities, Parun.Engine.Ring's emblem, a wish's
-- filter (Parun.Engine.Event.Outside.eligible fills the source there), a pairwise combat
-- restriction and a triggered ability's own condition, and CR 702.39a's
-- defending-player atom only through provoke; Parun.FilterPositionLintSpec's
-- lints keep both out of every other position in card data, so no other
-- position can read the Nothings this leaves.
--
-- CR 303.4b's host atom is the second one a CARD may write (Ray of Frost,
-- Oppressive Rays), and it reads a Nothing here in every position but the ones
-- that supply it -- see sourceAttachedTo above for the list and for the lint that
-- keeps a card to it.
--
-- CR 119.5's recipient atom is the one a CARD may write (Biorhythm), so the
-- Nothing it leaves here is reachable: a card naming "they control" outside a
-- per-recipient effect matches nothing, which is PlayerRef.Candidate's posture one
-- type over rather than a hole -- an evaluation that has reached no recipient has
-- no honest player to substitute.
--
-- CR 201.4's chosen-name atom is a further one a CARD may write (Ancient
-- Vendetta, Predict, Petra Sphinx), and it reads the empty set here in every
-- position but the ones that supply it -- Parun.Engine.SourceContext's, every
-- position of a resolution among them, and
-- Parun.Engine.Replacement.candidateContext, which fills it for a minted row. See
-- that field above for the lint that keeps a card to a subset of the first.
--
-- CR 123.6's carrier-sticker atom (Knight in _____ Armor) is a further one a CARD
-- may write, and it reads the empty sequence here in every position but the four
-- rule 702.16 reads a protection quality in -- see carrierStickers above for the
-- list and for the lint that keeps a card to them.
--
-- CR 105.2's chosen-colour atom (Gauntlet of Power) and CR 205.3's chosen-subtype
-- atom (Obelisk of Urd) are two more a CARD may write, and they read the Nothing
-- here in every position but the ones CR 607.2d links the choice to -- see
-- sourceChosenColors above for the list and for the lint that keeps a card to them.
--
-- CR 607.2a's last-exiled atom (Ice Cauldron) is one more, read as Nothing here
-- in every position but a CR 106.6 restriction -- see sourceLastExiled above.
--
-- CR 110.2's same-controller atom (Bioshift) is the one whose unfilled read does
-- NOT match nothing, so the paragraphs above are a finding per atom rather than
-- one argument about this record: `slotControllers` is empty here, and the
-- arm in `matches` reads a slot with no key as a relation with only one party and
-- ADMITS every candidate. Nothing narrows an offer written against that empty
-- map; what keeps a card out of the positions it is empty in is Parun.FilterPositionLintSpec's
-- "CR 110.2 no card asks ControllerRelatesToBound outside a mode's target slot, an attach destination, a stored class, an effect's object, a clause's if or a resolution's amount"
-- alone, Parun.Engine.Target.slotContext and Parun.Engine.Resolve.Slots.effectContext
-- being the only fillers.
--
-- CR 102.1's active-player role (ControlledByRole Active, Nettling Imp;
-- IsPlayerInRole Active, Cmdr. Troi) reads the empty `activePlayers` here and
-- matches nothing, as a designation's holder (Azure Fleet Admiral) does off
-- the empty `designee`. What keeps a card out of that position is construction
-- rather than a lint: every engine Context built over a game comes from
-- contextIn below, which fills both, leaving only
-- Parun.Engine.Projection.View's slot-amount view, which judges no controller
-- and no player.
-- An atom added
-- here owes both halves of the same pair: which way its unfilled read answers,
-- and what holds a card to the positions that fill it.
contextFor :: Teams.Teams -> Maybe PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> Context
contextFor t p s = MkContext {teams = t, perspective = p, youIsTeam = False, source = s, sourceMeasures = Map.empty, sourceCounters = Nothing, sourceColors = Set.empty, spentColors = Set.empty, sourceSectors = Set.empty, sourceNames = Set.empty, sourceCreatureTypes = Set.empty, sourceAttacked = Set.empty, sourceDealtDamage = Set.empty, sourceDealtDamageEarlier = Set.empty, sourceActedOn = Set.empty, sourceBefore = Nothing, sourceBlocked = Set.empty, sourceBandmates = Set.empty, slotAmount = const Nothing, defendingPlayers = [], activePlayers = [], designee = const Nothing, seated = [], recipient = Nothing, shares = Map.empty, slotObjects = Map.empty, slotCouldTarget = const (const False), couldProduce = const Set.empty, cantPayKeywordCost = Map.empty, slotNames = Map.empty, slotSplicedNames = Map.empty, slotControllers = Map.empty, slotHostControllers = Map.empty, subjectHostCardTypes = Set.empty, slotCreatureTypes = Map.empty, slotCardTypes = Map.empty, slotColors = Map.empty, slotMeasures = Map.empty, slotPlayers = Map.empty, slotDealtDamage = Map.empty, boundAmounts = Map.empty, slotStickers = Map.empty, slotVotes = Map.empty, boundUnannounced = False, xUnannounced = False, sourceAttachedTo = Nothing, sourcePlayers = Map.empty, evaluated = Nothing, evaluatedView = Nothing, commanderCreatureTypes = Set.empty, sourceEntrants = Set.empty, sourceCountered = Map.empty, sourceOwner = Nothing, sourceChosenNames = Map.empty, carrierStickers = Seq.empty, aimingController = Nothing, sourceChosenColors = Set.empty, draftNotes = Map.empty, exiledBeforeGame = Map.empty, playerRecords = Map.empty, holderMatches = \_ _ _ -> False, sourceChosenSubtype = Nothing, sourceChosenCardType = Nothing, sourceChosenNumber = Nothing, sourceChosenObjects = Set.empty, sourceLastExiled = Nothing, sourceExiled = Map.empty, sourceAcquisition = Nothing, reader = Nothing, ranger = Nothing, candidateMeasures = Nothing, battlefieldViews = Seq.empty, graveyardViews = Seq.empty, exiledViews = Seq.empty, libraryTopViews = Seq.empty, castViews = Seq.empty, slotViews = Map.empty, zeroMissingPowerToughness = False, recallsDeparted = False, asCast = const (Just 0), wouldDestroy = const [], stackViews = Seq.empty}

-- contextFor over a game: its teams (CR 102.4), its active players (CR 102.1,
-- 805.4a), who has each designation (CR 726.3, 727.3), its draft notes (CR
-- 905.2b), what was exiled before it (CR 607.2n), its players (CR 109.5) and
-- who is still seated (CR 800.5) filled from the state, the facts about the
-- table a match may ask.
contextIn :: GameState.GameState -> Maybe PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> Context
contextIn gs p s = (contextFor (GameSettings.teams (MatchScope.settings (GameState.match gs))) p s) {activePlayers = Turn.activePlayers gs, designee = \designation -> Turn.holderOf designation gs, seated = filter (\pid -> maybe False ((== Status.Playing) . Player.status) (Map.lookup pid (GameState.players gs))) (GameState.seating gs), draftNotes = fmap Player.draftNotes (GameState.players gs), exiledBeforeGame = GameState.exiledBeforeGame gs, playerRecords = GameState.players gs}

-- CR 122.6 / 122.6a: how many counters of this kind, or of any kind for
-- Nothing, moved this way on the candidate earlier this turn, a put's putter
-- or a removal's remover answered against the perspective as
-- IsAttackingPlayer's seat is. The field holds the candidate's own id's moves,
-- so CR 400.7's new object starts with none. A motion naming a player is
-- vacuously 0 for a match no perspective frames; a removal naming none needs no
-- frame. Filter.CountersMovedThisTurn asks whether it is positive,
-- Quantity.CountersMovedThisTurn reads it.
countersMoved :: Context -> CounterMotion.CounterMotion -> Maybe (CounterKind.CounterKind Keyword.Type.Keyword) -> View -> Natural.Natural
countersMoved context motion kind view =
  let moved admits = Foldable.sum (Map.filterWithKey (\(mover, placed) _ -> Foldable.all (== placed) kind && admits mover) (countersMovedThisTurn view))
      related relation mover = maybe False (\you -> relationHolds context relation you mover) (perspective context)
   in case motion of
        CounterMotion.Put relation -> moved (either (const False) (related relation))
        CounterMotion.Removed Nothing -> moved Either.isLeft
        CounterMotion.Removed (Just relation) -> moved (either (maybe False (related relation)) (const False))

-- | PlayerRelation.holds against the context's perspective, the relation as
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
neighborOfAnchor :: Context -> Neighbor.Neighbor -> Maybe SlotName.SlotName -> Maybe PlayerId.PlayerId
neighborOfAnchor context neighbor anchor =
  let named = case anchor of
        Nothing -> perspective context
        Just slot -> soleInSlot slotPlayers slot context
   in named >>= neighborOf (teams context) (seated context) neighbor

-- | CR 800.5 / 103.1: the nearest player to one side of @from@ standing in the
-- neighbor's relation to them, over the players still in the game in seating
-- order. A departed seat is passed over
-- (docs/decisions/whether-the-player-to-your-left-closes-up-over-a-seat-that-emptied.md),
-- and so is one outside the relation
-- (docs/decisions/whether-the-opponent-to-your-left-passes-over-a-teammate.md).
-- One out of range is not, and the caller drops it
-- (docs/decisions/whether-a-neighbor-out-of-range-is-passed-over.md).
-- Nothing where @from@ is not seated, or nobody else stands in the relation.
neighborOf :: Teams.Teams -> [PlayerId.PlayerId] -> Neighbor.Neighbor -> PlayerId.PlayerId -> Maybe PlayerId.PlayerId
neighborOf roster seats neighbor from = case break (== from) seats of
  (before, _ : after) ->
    let leftward = after <> before
        walked = case Neighbor.side neighbor of
          SeatSide.Leftward -> leftward
          SeatSide.Rightward -> reverse leftward
     in Foldable.find (PlayerRelation.holds roster (Neighbor.relation neighbor) from) walked
  _ -> Nothing

-- The ONE object or player a slot names, `side` picking slotObjects or
-- slotPlayers, for the readers that can take no more than one --
-- Quantity.AgainstSlot's evaluation, Count's IsControllerOfBound. Nothing where
-- the slot names nothing AND where it names several: a reader that cannot take a
-- group must not silently take one of its members, which is the doctrine
-- Parun.Engine.Binding.onlyOne states one type over. Filter.IsBound is the reader
-- that CAN take them, and it goes to `slotObjects` itself.
--
-- Over the WHOLE slot's objects, where Binding.oneBySlot reads its targets alone,
-- so a group of one answers its member here and a slot naming a player beside one
-- object answers the object. No card reaches either: Binding.oneBySlot's note
-- names the two lints that keep a singular read off such a slot.
soleInSlot :: (Context -> Map.Map SlotName.SlotName (Set.Set a)) -> SlotName.SlotName -> Context -> Maybe a
soleInSlot side slot context = case Set.toList (Map.findWithDefault Set.empty slot (side context)) of
  [x] -> Just x
  _ -> Nothing

-- Every measure the view has, keyed by which: what Context.sourceMeasures and
-- slotMeasures hold of one object.
measuresOf :: View -> Map.Map Measure.Measure Integer
measuresOf view =
  Map.fromList
    ( do
        measure <- Measure.every
        Just n <- [measureOf measure view]
        pure (measure, n)
    )

-- CR 608.2d: the candidates a choice or a trigger offers for a Filter that may compare each
-- against every other one (Operand.OfEachOtherCandidate) -- "the greatest power
-- among creatures that player controls". The pool is what the choice would
-- offer were the comparison absent, gathered with every such comparison holding
-- (`Just Map.empty`), then narrowed by them. A Filter without the operand is
-- matched once, lazily, as a plain `filter` would. In the order given; a
-- candidate whose view has no identity (a player) is never in the pool.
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

-- Does the Filter carry an Operand.OfEachOtherCandidate anywhere, so that
-- amongCandidates must gather a pool?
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

-- Does the Filter carry `atom` anywhere? What decides whether mana names its
-- producer (Parun.Engine.Production.producerOf) and the card last exiled with
-- its source (Parun.Engine.Production.lastExiledWith).
carries :: (Eq keyword) => Filter.Filter keyword -> Filter.Filter keyword -> Bool
carries atom predicate =
  predicate == atom || Monoid.getAny (Const.getConst (Children.filterChildren (Children.descending (Const.Const . Monoid.Any . carries atom)) predicate))

-- CR 607.2d: does the Filter carry an atom reading a choice of its source? In a
-- context whose source chose nothing, every such atom is undefined.
readsChoice :: Filter.Filter keyword -> Bool
readsChoice = readsUndefinedChoice (contextFor Teams.none Nothing Nothing)

-- CR 607.5a: does the Filter carry an atom reading a choice the context's
-- source never made ("undefined")? Each such atom is vacuously False in
-- matches, so a filter negating it or a count comparing it with zero holds,
-- which is what a caller asks this to refuse.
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
  Filter.MeasureParity _ ParityOperand.ChosenParity -> Maybe.isNothing (sourceChosenNumber context)
  Filter.Measures (Measures.MkMeasures _ _ Operand.ChosenNumber) -> Maybe.isNothing (sourceChosenNumber context)
  Filter.HeldBy _ (ControllerRelation.NamedBySource SourcePlayer.Chosen) -> Map.notMember SourcePlayer.Chosen (sourcePlayers context)
  _ -> Monoid.getAny (Const.getConst (Children.filterChildren (Children.descending (Const.Const . Monoid.Any . readsUndefinedChoice context)) predicate))

-- | Whether a printed face's name, types, subtypes and colours decide the
-- filter, so a card read that far (Parun.Codec.Card.decodeCharacteristics)
-- answers it as the whole card does: CR 612.7's "nonlegendary creature card".
-- Any other atom answers False, which reads the whole card.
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
  Measure.BasePower -> basePower
  Measure.BaseToughness -> baseToughness
  Measure.ManaValue -> manaValue
  Measure.ColorCount -> Just . toInteger . Set.size . colors
  Measure.CreatureTypeCount -> Just . toInteger . Set.size . Set.filter Subtype.Engine.isCreatureType . subtypes
  Measure.CardTypeCount -> Just . toInteger . Set.size . cardTypes
  -- CR 306.5: only a planeswalker has loyalty. Off the battlefield it is the
  -- printed number (CR 306.5a, Fluros of Myra's Marvels' cast trigger); on it,
  -- CR 306.5c's counters (Drain Life's target), its toughness under
  -- Modification.LoyaltyIsToughness, as Projection.loyaltyOf answers.
  Measure.Loyalty -> \view ->
    if Set.member CardType.Planeswalker (cardTypes view)
      then Just $ case printedLoyalty view of
        Just n -> n
        Nothing
          | loyaltyIsToughness view -> maybe 0 (max 0) (toughness view)
          | otherwise -> toInteger (Map.findWithDefault 0 CounterKind.Loyalty (counters view))
      else Nothing
  Measure.UnlockedDoors -> Just . toInteger . Set.size . unlockedHalves
  Measure.LockedDoors -> Just . toInteger . Set.size . lockedHalves
  Measure.ModesChosen -> fmap toInteger . modesChosen
  -- Counted per instance of the word "target" rather than per recipient: a
  -- spell aimed at one creature through two of them has two targets, which
  -- Deflection's ruling refuses ("targets the same player or object multiple
  -- times") and Filter.TargetsOnlyOne admits. Parun.TargetSpec's Deflection
  -- group proves it.
  Measure.TargetCount -> Just . toInteger . targetCount
  Measure.ActivatedAbilityCount -> Just . toInteger . Foldable.length . activatedAbilityCosts
  -- CR 702.164b: 0 for an object with no ability of the family.
  Measure.TotalKeywordValue f -> Just . toInteger . Keyword.totalValue f . keywords
  Measure.CastOrdinal -> fmap toInteger . castOrdinal

-- CR 306.5a: the printed loyalty a view carries for an object in zone `at`, Nothing
-- on the battlefield (CR 306.5c). A printed X is 0 (CR 107.2) unless the stack
-- object's projection settled it (Projection.View.withAnnouncedX, CR 107.3i).
loyaltyOffBattlefield :: Maybe Zone.Zone -> Maybe Loyalty.Loyalty -> Maybe Integer
loyaltyOffBattlefield at printed
  | at == Just Zone.Battlefield = Nothing
  | otherwise =
      flip fmap printed $ \loyalty -> case loyalty of
        Loyalty.Literal n -> toInteger n
        Loyalty.Variable -> 0

-- CR 608.2h: the number an operand reads off this resolution's slots, a bound
-- object's measure or a slot's amount, for bakeBound to fix before the slot
-- dies. Nothing for every other operand, which the match reads itself.
boundOperand :: Context -> Operand.Operand -> Maybe Integer
boundOperand context operand = case operand of
  Operand.OfBound bound -> Map.lookup (BoundMeasure.slot bound, BoundMeasure.measure bound) (slotMeasures context)
  Operand.AmountInSlot slot -> Map.lookup slot (boundAmounts context)
  _ -> Nothing

-- What a Measures atom's operand reads: a literal, the candidate's own view, or
-- a number the Context carries, Nothing where the Context carries none.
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
      -- A comparison against the cards in your hand reaches a filter as a
      -- Quantity (Ensnaring Bridge's EnclosingAmount); the same lint keeps this
      -- spelling out of card data.
      PlayerMeasure.CardsInHand -> Nothing
      -- Unprinted: a comparison against the number you chose for the source,
      -- which no Context carries; the same lint keeps it out of card data.
      PlayerMeasure.ChosenNumber -> Nothing
      -- Unprinted: a comparison against the top card of your library, which
      -- no Context carries; the same lint keeps it out of card data.
      PlayerMeasure.TopCardOfLibrary _ -> Nothing
  Operand.ChosenNumber -> toInteger <$> sourceChosenNumber context

-- CR 208.1 / 202.3 / 122.1: the candidate's number `measured` relates thus to
-- the operand -- the Measures and HasCounters atoms' one comparison (see their
-- arms of `matches`). OfEachOtherCandidate compares against every other
-- candidate's measure in scope; an unannounced EnclosingAmount narrows nothing
-- (boundUnannounced), nor does an unannounced X (xUnannounced); otherwise False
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

-- CR 122.1: how many counters of the kind the view has, zero for none.
countersOf :: CounterKind.CounterKind Keyword.Type.Keyword -> View -> Maybe Integer
countersOf kind = Just . toInteger . Map.findWithDefault 0 kind . counters

-- Does the measured number relate thus to the threshold? Parun.Types.Comparison's
-- one reader.
compares :: Comparison.Comparison -> Integer -> Integer -> Bool
compares comparison n t = case comparison of
  Comparison.Exactly -> n == t
  Comparison.AtLeast -> n >= t
  Comparison.AtMost -> n <= t
  Comparison.LessThan -> n < t
  Comparison.GreaterThan -> n > t

-- CR 118.3 for a cost exiling objects by their total (Fabrication Foundry's
-- "one or more ... with total mana value X"): does some subset of at least
-- `fewest` of these shares total a number comparing thus to `t`? A share never
-- lowers a total (CR 202.3, 205.2a), so every one together answers an upward
-- comparison, and a bounded one is a search over the totals reachable without
-- passing `t`.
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

-- What a group's Parun.Types.TallyShares come to together: the amounts added
-- up, and the card types held, each once (CR 205.2a).
shareTotal :: [TallyShare.TallyShare] -> Integer
shareTotal = gatheredTotal . Foldable.foldl' gather nothingGathered

-- `shareTotal`'s running state: the sum so far, and the card types so far.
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

-- A whole number's parity, zero being even (Void Winnower's and Gollum, Riddle
-- Master's reminder text).
parityOf :: Integer -> Parity.Parity
parityOf n = if even n then Parity.Even else Parity.Odd

-- The player a holder atom reads off the candidate: its controller (CR 110.2),
-- Nothing for a player view and for a card in a hidden zone (CR 108.4), its
-- owner (CR 108.3), Nothing off an object, its caster, whose pile it was cast
-- from, who played it, or its protector (CR
-- 310.9e), Nothing off anything that entered as no battle.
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
  Holder.Putter -> putter view

-- CR 105.2 / 202.3 / 205.3i / 205.3m / 709.4a: Filter.Shares' reading of each pair, as
-- the test of a candidate against the anchored object's values, or against each member's
-- of a group anchor. One comparison for every trait: a non-empty INTERSECTION.
-- CR 105.2 and CR 709.4a make colours and names sets, CR 702.158e asks for a
-- shared sector designation, and an owner or a mana value is a set of at most one. A side with no value -- a colourless object, a nameless one
-- (CR 708.2a), a player, which has no owner, one in no sector, or an anchor the
-- context did not fill -- leaves its set empty and answers False without a case
-- of its own, but for one posture below.
--
-- Unprinted: a pair the Context carries no anchored values for, answered
-- Nothing. Parun.FilterPositionLintSpec's "no card writes a Shares,
-- IsAttachedTo, IsPairedWith, IsBlockPartnerOf or HasChosenColor anchor the
-- filter context carries no values for" keeps it out of card data.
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
          Trait.ManaValue -> Nothing
          -- CR 508.1b: the scenarios named for Kitesail Skirmisher prove it.
          Trait.Attacked -> Just (\context view -> meets (attackTargets view) (sourceAttacked context))
        -- The slot narrowed to the members the candidate's controller controls
        -- (Winnowing's "the chosen creature they control"), so a group's other
        -- members lend the candidate nothing. Bound's posture below for an unbound
        -- slot; a candidate with no controller shares with no member. The scenarios
        -- named for Winnowing prove the pairing.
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
          Trait.ManaValue -> Nothing
          Trait.Attacked -> Nothing
        Anchor.Bound (Just Holder.Owner) _ -> Nothing
        Anchor.Bound (Just Holder.Caster) _ -> Nothing
        Anchor.Bound (Just Holder.CastFromPile) _ -> Nothing
        Anchor.Bound (Just Holder.PlayedBy) _ -> Nothing
        Anchor.Bound (Just Holder.Protector) _ -> Nothing
        Anchor.Bound (Just Holder.Exiler) _ -> Nothing
        Anchor.Bound (Just Holder.Putter) _ -> Nothing
        Anchor.Bound Nothing slot -> case trait of
          -- A slot naming nothing leaves the bound side empty.
          Trait.Name -> Just (\context view -> meets (names view) (Map.findWithDefault Set.empty slot (slotNames context)))
          -- The context holds only the bound objects' creature types, so a shared land
          -- type (Dryad Arbor's Forest) is not a match. VACUOUSLY TRUE where the slot is
          -- unbound, ControllerRelatesToBound's posture and for its reason: CR 601.2c's
          -- offer is made before the sibling target is chosen, and
          -- Parun.Engine.Target.selectionLegal's joint check narrows it (Unbury's "two
          -- target creature cards that share a creature type").
          Trait.CreatureType -> Just (\context view -> maybe True (meets (subtypes view) . Foldable.fold) (Map.lookup slot (slotCreatureTypes context)))
          -- CR 105.2, CreatureType's posture and for its reason. A colourless object
          -- shares a colour with nothing, either side.
          Trait.Color -> Just (\context view -> maybe True (meets (colors view)) (Map.lookup slot (slotColors context)))
          Trait.Owner -> Nothing
          Trait.Controller -> Nothing
          Trait.Sector -> Nothing
          -- CR 205.2a, CreatureType's posture and for its reason; among the named types
          -- on the candidate's side alone, which is enough, since a type outside them
          -- then has nothing to meet.
          Trait.CardType among -> Just (\context view -> maybe True (meets (cardTypesAmong among view)) (Map.lookup slot (slotCardTypes context)))
          Trait.CardTypeSet -> Nothing
          Trait.LandType -> Nothing
          Trait.ManaValue -> Nothing
          Trait.Attacked -> Nothing
        Anchor.Evaluated -> case trait of
          -- The object the surrounding quantity is aimed at (CR 613.4c), and vacuously
          -- FALSE where nothing aims one: no CR 601.2c offer stands behind a Count to
          -- narrow a widened answer afterwards.
          Trait.CreatureType -> Just (\context view -> maybe False (meets (creatureTypes view) . creatureTypes) (evaluatedView context))
          Trait.Name -> Just (\context view -> maybe False (meets (names view) . names) (evaluatedView context))
          -- CR 105.2: in a damage pattern's recipient filter, the damage's source
          -- (Well-Laid Plans' "if they share a color").
          Trait.Color -> Just (\context view -> maybe False (meets (colors view) . colors) (evaluatedView context))
          Trait.Owner -> Nothing
          -- CR 108.4: Snowblind's "snow lands its controller controls", the
          -- enchanted creature's controller.
          Trait.Controller -> Just (\context view -> maybe False (meets (held view) . held) (evaluatedView context))
          Trait.Sector -> Nothing
          Trait.CardType _ -> Nothing
          Trait.CardTypeSet -> Nothing
          Trait.LandType -> Nothing
          Trait.ManaValue -> Nothing
          Trait.Attacked -> Nothing
        -- Some object of the pool the nest admits, matched in the OUTER context, so
        -- its "you" and "another" are the outer match's (Pattern Matcher's "another
        -- creature you control"), and an IsExiledWithSource names the outer source's
        -- pile (Cemetery Illuminator's "a card exiled with this creature"). Vacuously
        -- False where nothing fills the pool's views. ExcludesCandidate drops the
        -- candidate's own view, "another permanent you control" of a battlefield
        -- candidate; the scenarios named for Yenna, Redtooth Regent prove it, and
        -- the one named for Hint of Insanity proves it of a bound hand.
        -- EachMember asks it of every admitted member instead, and is likewise
        -- False over an empty group (Cryptic Gateway's "each creature tapped this
        -- way", whose cost binds two); the scenarios named for it prove it.
        -- MostCommon asks whether the candidate holds a value as many admitted
        -- members hold as hold any value; the scenarios named for Heroic Defiance
        -- and Barrin's Unmaking prove it, and those named for Call to Arms that a
        -- tie leaves no such value where ties are excluded. CommonToEach asks whether the candidate
        -- holds a value every admitted member holds, False over an empty group;
        -- the scenario named for Common Cause proves it. LatestMember asks it of
        -- the last admitted member in pool order, False over an empty group (Mana
        -- Maze's "the spell most recently cast this turn"); the scenarios named
        -- for Mana Maze prove it. Permanents is the battlefield now, so a group
        -- of a departed player's permanents is empty, not their last-known
        -- ones (docs/decisions/what-call-to-arms-counts-once-its-chosen-player-leaves.md).
        --
        -- Unprinted: EachMember at any pool but BoundAt, MostCommon or
        -- CommonToEach at any but Permanents, and LatestMember at any but
        -- SpellsCastThisTurn, answered Nothing.
        Anchor.AnyObject quantifier pool inclusion group ->
          let pooled context = case pool of
                AnchorPool.Permanents -> battlefieldViews context
                AnchorPool.ExiledCards -> exiledViews context
                AnchorPool.GraveyardCards -> graveyardViews context
                AnchorPool.LibraryTops -> libraryTopViews context
                AnchorPool.SpellsCastThisTurn -> castViews context
                AnchorPool.BoundAt slot -> Map.findWithDefault Seq.empty slot (slotViews context)
              -- AnyMember stops at the first admitted member sharing, never filtering
              -- the whole pool first.
              sweep :: (Ord value) => (View -> Set.Set value) -> Maybe ((View -> Bool) -> View -> Seq.Seq View -> Bool)
              sweep traitOf = case (quantifier, pool) of
                (GroupQuantifier.AnyMember, _) -> Just (\admits view -> Foldable.any (\member -> admits member && meets (traitOf view) (traitOf member)))
                (GroupQuantifier.EachMember, AnchorPool.BoundAt _) -> Just (\admits view members -> let admitted = Seq.filter admits members in not (Foldable.null admitted) && Foldable.all (meets (traitOf view) . traitOf) admitted)
                (GroupQuantifier.EachMember, _) -> Nothing
                (GroupQuantifier.MostCommon ties, AnchorPool.Permanents) -> Just (\admits view -> meets (traitOf view) . mostCommon ties . Map.unionsWith (+) . fmap (Map.fromSet (const (1 :: Int)) . traitOf) . Foldable.toList . Seq.filter admits)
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
              -- Each value as many admitted members hold as hold any value, and none
              -- where ties are excluded and two such values tie. A value no member
              -- holds is no candidate: with none held, all five colours tie at zero,
              -- but only a candidate holding none of them can then be asked.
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
                -- CR 205.3i: every land type, not the basic ones alone, off each side's
                -- subtypes, a permanent's projected (Hiveheart Shaman).
                Trait.LandType -> peerShares landTypes
                -- CR 105.2. The scenario named for Jaded Response proves it.
                Trait.Color -> peerShares colors
                -- CR 205.3m, off each side's subtypes as LandType reads them. The scenario
                -- named for Radagast the Brown proves it.
                Trait.CreatureType -> peerShares creatureTypes
                -- CR 205.2a, among the named types as at Bound. The scenarios named
                -- for Cemetery Illuminator prove it.
                Trait.CardType among -> peerShares (cardTypesAmong among)
                -- CR 202.3, one number a side. The scenarios named for Thought Prison
                -- prove it.
                Trait.ManaValue -> peerShares (foldMap Set.singleton . manaValue)
                Trait.CardTypeSet -> Nothing
                Trait.Attacked -> Nothing
                Trait.Owner -> Nothing
                Trait.Sector -> Nothing
        -- A commander with no creature type shares none, and neither does a player
        -- with no commander: both leave the set empty.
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
          Trait.ManaValue -> Nothing
          Trait.Attacked -> Nothing
        -- The candidate's own host, off attachedToView, so an attacher reached through
        -- Filter.HasAttached compares against the permanent it sits on: CR 700.9's
        -- "an Aura that is controlled by that permanent's controller" (Lion Umbra).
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
          Trait.ManaValue -> Nothing
          Trait.Attacked -> Nothing
        -- A slot naming nothing, or a spell nothing was spliced onto, leaves the
        -- spliced side empty. The scenario named for Minamo's Meddling proves it.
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
          Trait.ManaValue -> Nothing
          Trait.Attacked -> Nothing
        -- CR 106.1a / 106.1b: colourless mana spent adds no colour, so a
        -- payment of colourless mana alone shares a colour with nothing. The
        -- scenarios named for Protective Sphere prove it, and
        -- Parun.FilterPositionLintSpec keeps the anchor to a chosen source.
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
          Trait.ManaValue -> Nothing
          Trait.Attacked -> Nothing

-- CR 701.3a / 301.5a: does a candidate attached to this object or player
-- relate to the anchor -- the match's source, or under CR 613.4c the object the
-- surrounding quantity is aimed at, which need not be the source. Neither is a
-- player, so a candidate attached to one (CR 303.4b) matches neither.
--
-- At Bound, the objects the slot holds, and VACUOUSLY TRUE for a slot with no
-- key in slotControllers, ControllerRelatesToBound's posture and for its reason:
-- CR 601.2c's offer is made before the sibling target is chosen, and
-- Parun.Engine.Target.selectionLegal's joint check narrows it. The scenarios
-- named for Fiery Annihilation prove it. A candidate attached to a PLAYER asks
-- the slot's player half, IsBound's reading, and with no vacuous answer:
-- Curse of Surveillance's "Curses attached to that player", which the scenario
-- curse-of-surveillance-draws-per-curse-attached-to-the-enchanted-player proves.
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
        -- Mana is no host.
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
-- anchored object -- the match's source, or an object a slot of this resolution
-- holds (CR 608.2c), read off Filter.slotObjects with no vacuous answer: a slot
-- nobody filled holds no partner. The scenarios named for Joint Assault and
-- Trial prove Bound.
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

-- CR 702.16b: the quality one keyword is a protection ability from, and Nothing
-- for a keyword that is not one at all. Parun.Engine.Target.hexproofQuality
-- without the inner Maybe: rule 702.16a states a quality on every protection
-- ability, where rule 702.11b's plain hexproof states none. Rule 702.16j's
-- "protection from everything" is not that variant either: Filter.And [] is a
-- quality like any other here, and matches every object.
--
-- The quality alone: rule 702.16n's exception is about what an ATTACHED
-- permanent stops doing (CR 702.16c's second sentence), and rule 702.16b names
-- no attachment, so an Aura the effect spares still may not target its host.
-- Spectra Ward's Gatherer ruling says as much -- the enchanted creature can't be
-- the target of further coloured Aura spells.
protectionQuality :: Keyword.Type.Keyword -> Maybe (Filter.Filter Keyword.Type.Keyword)
protectionQuality keyword = case keyword of
  Keyword.Type.Protection protection -> Just (Protection.quality protection)
  _ -> Nothing

-- CR 702.5a: is this enchant instance "Enchant [card type]" for this type and
-- nothing more? Either spelling a card writes: the Creatures pool unnarrowed for
-- a creature, or the Permanents pool narrowed by the type alone. Only the pool
-- and filter: an as-cast restriction (Enthralling Hold) is a separate ability
-- (CR 113.2c), not part of the enchant ability's wording.
enchantsBare :: CardType.CardType -> TargetSlot.TargetSlot -> Bool
enchantsBare t slot = case (TargetSlot.pool slot, TargetSlot.filter slot) of
  (Pool.Permanents, Just (Filter.HasCardType t')) -> t == t'
  (Pool.Creatures, Nothing) -> t == CardType.Creature
  _ -> False

-- CR 702.16a: whether a protection quality is protection from colour `c`: the
-- literal colour, a chosen one Parun.Engine.Keyword.withChoices baked to it
-- (Voice of All), or one of CR 702.16h's "each color" (Unwritten, Spectra
-- Ward). Multicolored (Argentum Masticore) is a quality of its own, no colour
-- (CR 105.4). CR 702.16j's "everything" is no colour either, unobservably:
-- such a permanent is never a legal target at resolution (CR 608.2b).
--
-- An Or is CR 702.16i's "protection from each" of its members, separate
-- abilities, as Parun.Engine.Keyword.withBoundQualities bakes Opal Titan's
-- spell colours. Proved by data/scenarios/'s Opal Titan scenarios for
-- Escaped Shapeshifter and Eight-and-a-Half-Tails Avatar.
protectsFromColor :: Color.Color -> Filter.Filter Keyword.Type.Keyword -> Bool
protectsFromColor c = Foldable.elem (Filter.HasColor c) . Keyword.separateQualities

-- CR 107.5: whether these costs, Filter.HasActivatedAbility's or
-- ActivationCriteria.whichCost's, reach this one. {Q} is CR 107.6's own
-- symbol, and tapping OTHER permanents names no symbol.
reachesCost :: ProhibitedCost.ProhibitedCost -> Cost.Cost Keyword.Type.Keyword -> Bool
reachesCost reach cost = reachesTapping reach (Foldable.elem CostComponent.TapThis (Cost.components cost))

-- reachesCost given whether the cost holds CR 107.5's {T}, which is all it asks.
reachesTapping :: ProhibitedCost.ProhibitedCost -> Bool -> Bool
reachesTapping reach tapping = case reach of
  ProhibitedCost.EveryCost -> True
  ProhibitedCost.WithTapSymbol -> tapping
  ProhibitedCost.WithoutTapSymbol -> not tapping

-- The one generic matcher. A pure fold over the Filter tree; it never inspects
-- which effect produced the Filter. Identity checks like IsSource consult the
-- supplied Context, not information baked into the predicate.
-- Exhaustive, not over Parun.Engine.Children: an interpreter, every atom meaning something of its own.
matches :: Context -> View -> Filter.Filter Keyword.Type.Keyword -> Bool
matches context view predicate = case predicate of
  Filter.HasCardType t -> Set.member t (cardTypes view)
  Filter.HasSupertype s -> Set.member s (supertypes view)
  Filter.HasColor c -> Set.member c (colors view)
  Filter.Shares trait anchor -> maybe False (\shared -> shared context view) (sharesAnchored trait anchor)
  Filter.HasSubtype s -> Set.member s (subtypes view)
  -- CR 305.6 read off the land types, so a reference card with no object
  -- behind it answers it (Parun.Engine.Projection.View.referenceAdmits). A slot
  -- holding nothing answers False.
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
  -- CR 709.4a's own test, said the way that rule says it: membership, so an
  -- object showing several names matches on any one of them. Or, CR 113.6b, a
  -- graveyard card whose rules text counts it as named n for effects of spells
  -- named n, when the source is so named (Pardic Firecat). The source's names
  -- stand in for "spells named n": the pool's two such names belong to instants
  -- with no ability but their spell ability (Flame Burst, Muscle Burst). The
  -- zone and source tests are the card's own words, kept though no printed
  -- board observes either: the Bursts count only graveyards, and nothing else
  -- asks HasName of their names.
  Filter.HasName n ->
    Set.member n (names view)
      || (zone view == Just Zone.Graveyard && Set.member n (countsAsNamedFor view) && Set.member n (sourceNames context))
  -- All its names together, by It Came from Planet Glurg's ruling of
  -- 2022-10-07 ("six words in its name").
  Filter.NameWordsAtLeast n -> Foldable.sum (fmap NameWords.wordCount (Set.toList (names view))) >= n
  -- The same membership test, against the set CR 206.3 defines rather than one
  -- name the card gives. ANY of the candidate's names, which is CR 709.4a's
  -- reading exactly as HasName's is -- Parun.FilterSpec's "CR 709.4a matches an
  -- object showing a listed name among others" is what proves it is not every
  -- one. False for a code the rule does not name, which
  -- Parun.Codec.Expansion.make keeps out of card data.
  Filter.HasNameOriginallyPrintedIn e -> case Expansion.names e of
    Nothing -> False
    Just listed -> Foldable.any (\name -> Set.member name listed) (names view)
  -- CR 702.1 / CR 109.3: abilities ARE a characteristic, so this is the same kind
  -- of read HasCardType is -- off the projection where there is one, which is what
  -- makes "target creature with flying" (Plummet, CR 702.9) track a grant and a
  -- Humility alike rather than the printed type line. A landwalk finds every
  -- kind of it (Keyword.landwalkIsKindOf).
  Filter.HasKeyword k -> Keyword.hasAmong k (keywords view)
  -- CR 702.164a and CR 702.14a: the same read one step coarser, asking which
  -- keyword each ability IS rather than how it is written -- so Flensing Raptor's
  -- "creature you control with toxic" reaches toxic 1 and toxic 3 alike.
  --
  -- SCANNED rather than looked up, because the projection is keyed by the whole
  -- keyword and a family is not a key. Nothing stores the families beside them:
  -- a derived set that some later code sampled and others recomputed is this
  -- repository's recurring bug, and the set being scanned is a single object's
  -- abilities, never the board.
  Filter.HasKeywordFamily f ->
    Foldable.any ((== Just f) . Keyword.familyOf) (Map.keys (keywords view))
  -- CR 702.5a: some enchant instance is a bare "Enchant [card type]", read off
  -- the projection for HasKeyword's reason. A bare "enchant creature" is the
  -- Creatures pool with no Filter; the Permanents pool narrowed by the card type
  -- alone says the same, and Celestial Mantle writes it so.
  Filter.HasEnchant t -> Foldable.any (enchantsBare t) (enchant view)
  -- CR 702.16a: some protection ability's quality is the colour
  -- (protectsFromColor), read off the projection for HasKeyword's reason.
  Filter.HasProtectionFrom c ->
    Foldable.any (protectsFromColor c) (Maybe.mapMaybe protectionQuality (Map.keys (keywords view)))
  -- CR 208.1 / 202.3: one comparison, whatever is measured and whatever it is
  -- measured against. False unless BOTH numbers are readable: an object with no
  -- power (CR 208.3) is not "a creature with power 2 or less", and an operand
  -- nothing supplied -- a source no context projected, a slot naming no amount
  -- or no single object -- names no bound to compare with.
  --
  -- The exceptions are an EnclosingAmount and an X CR 601.2b has not announced
  -- yet, which state nothing and so narrow nothing (boundUnannounced,
  -- xUnannounced): the permissive direction keeps the castability gate from
  -- refusing a spell the announcement could still make legal. A candidate with no measure is still
  -- excluded.
  --
  -- OfEachOtherCandidate holds against EVERY other candidate's number, so a tie
  -- for the greatest admits each tied candidate and leaves the choice among them
  -- to the chooser (CR 608.2d); a candidate lacking the operand's measure is not
  -- compared against. CandidateScope.SameController compares only against
  -- candidates its controller controls ("among creatures that player
  -- controls"), never one with no controller. relatesTo is the comparison,
  -- shared with HasCounters.
  Filter.Measures m -> relatesTo context view (Measures.comparison m) (Measures.operand m) (measureOf (Measures.measure m) view)
  -- The atom above's measure, read for parity. Void Winnower's and Zimone's
  -- Hypothesis's reminder text is the boundary case in the rulebook's own
  -- words -- "(Zero is even.)" -- and `even 0` agrees, which is also CR
  -- 202.3a's answer for an object with no mana cost: an animated land has a
  -- mana value of 0 and so an EVEN one. A negative power is used as it is (CR
  -- 107.1b), and `even` reads -1 as odd.
  --
  -- Vacuously False where there is no such measure at all, exactly as the
  -- atom above is: a player, a noncreature's power, or an event snapshot
  -- carrying none. An ability on the stack is NOT that case for mana value --
  -- CR 202.3a's 0 is even, and it matches. The chosen parity is that of
  -- sourceChosenNumber, vacuously False where the source has chosen none,
  -- HasChosenColor's posture. A granted bare protection quality never reaches
  -- it: Parun.Engine.Keyword.withChoices bakes the choice out (Lavabrink
  -- Venturer).
  Filter.MeasureParity measure operand ->
    let wanted = case operand of
          ParityOperand.Printed parity -> Just parity
          ParityOperand.ChosenParity -> fmap (parityOf . toInteger) (sourceChosenNumber context)
     in Maybe.fromMaybe False ((==) <$> fmap parityOf (measureOf measure view) <*> wanted)
  -- CR 107.4 / 202.1, exact symbols ({X}{X}{R} repeats {X}, {R/G}{R/G} the
  -- hybrid). A split card's combined cost is its halves' symbols side by side
  -- (CR 709.4b's last sentence), so Crime // Punishment repeats {B}. No mana
  -- cost at all repeats nothing.
  Filter.ManaCostRepeatsSymbol ->
    let symbols = foldMap ManaCost.unwrap (manaCost view)
     in Foldable.length (ListUtils.nubOrd symbols) < Foldable.length symbols
  -- Over the mana cost's symbols, CR 709.4b's combined cost included; an
  -- object with no mana cost has none. An activated ability's activation cost
  -- stands in for the mana cost (CR 602.2b), Glava, Five-Advents Mage's "an
  -- ability with {X} in its activation cost".
  Filter.ManaCostHasSymbol kind ->
    Foldable.any (ManaSymbolText.isOfKind kind) (foldMap ManaCost.unwrap (manaCost view) <> foldMap ManaCost.unwrap (activationCost view))
  -- CR 202.1: the same cost by manaCostKey, CR 709.4b's combined cost for a
  -- split card. An object with no mana cost (CR 202.1b) has none to be the
  -- same, and {0} is a mana cost (CR 118.5a).
  Filter.HasManaCost wanted ->
    maybe False ((== manaCostKey wanted) . manaCostKey) (manaCost view)
  -- PlayerRelation.holds is what each arm MEANS, and its haddock carries the
  -- argument: an Opponent is CR 102.3's player not on your team, which is every
  -- other player in a free-for-all (CR 806.1) and at two seats (CR 102.2), and
  -- AnyPlayer admits the perspective too. Unlike
  -- Parun.Engine.Count.playersFor, which folds a player SET, this arm tests one
  -- candidate `View` at a time, so there is no set here to get the size of wrong.
  --
  -- A perspective is demanded even for AnyPlayer, which does not read one. That
  -- is the whole atom's posture rather than this arm's: a match with no
  -- perspective is one nothing has framed, and answering it True off a relation
  -- that happens not to need one would make the atom mean something different
  -- depending on which relation it carries.
  --
  -- CR 108.3 / 108.4: the owner holder reads in every zone, the controller only
  -- on the battlefield and the stack, so Garland's "creatures you control but
  -- don't own" is the two holders conjoined. Vacuously False where `heldBy`
  -- reads Nothing.
  Filter.ControllerIs holder -> Maybe.isJust (controller view) && controller view == heldBy holder view
  --
  -- CR 303.4b's enchanted player is read off the context's source,
  -- IsAttackingPlayer's reading.
  --
  -- Unprinted: an InSlot or Among relation, a resolution's players, which
  -- HeldByBound and HeldByPlayer spell instead, so both admit nobody.
  -- Parun.FilterPositionLintSpec's "CR 303.4b no card asks IsAttackingPlayer
  -- or HeldBy of a player the filter cannot read" rejects either.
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
  -- CR 508.5 / 702.39a: the candidate's controller IS the defending player, which
  -- the Context supplies because it is a fact about the combat record rather than
  -- about the candidate -- or, for a source with no attack, IS ONE of the
  -- defending players (CR 802.2a, Yare). False with no controller or no defending
  -- player, the posture the Measures atom takes.
  --
  -- CR 102.1 / 805.4a: an active player the Context carries, any of them under
  -- shared team turns. CR 805.9's choice is the target's controller, unasked
  -- (docs/decisions/which-active-player-a-targeting-ability-names-under-shared-team-turns.md).
  Filter.ControlledByRole role -> case controller view of
    Just c -> Foldable.elem c (roleHolders context role)
    Nothing -> False
  -- CR 603.2's "that player controls" and "target player owns". `bakeBound`
  -- below replaces the atom before either of CR 115's moments judges the slot; a
  -- COUNT is matched unbaked, so the atom reads the Context's slotPlayers there --
  -- Mana Cache's "for each untapped land that player controls" (data/scenarios/mana/cr-122-1-at-bob-s-end-step-the-cache-gets-a-counter-per-untapped-land-bob.json) --
  -- and so is an AbilityActivated trigger's Filter, its activator bound (Avalanche of Sector 7), and a counter trigger's holder Filter, the putter bound (Bold Plagiarist). False unless the slot names exactly one player, bakeBound's
  -- own posture and the vacuous one every player-referencing atom takes.
  Filter.HeldByBound holder slot -> case fmap Set.toList (Map.lookup slot (slotPlayers context)) of
    Just [pid] -> heldBy holder view == Just pid
    _ -> False
  -- The baked half: the candidate's holder IS this player, with no perspective
  -- to relate it to. Vacuously False where `heldBy` reads Nothing.
  Filter.HeldByPlayer holder pid -> heldBy holder view == Just pid
  -- The candidate's holder IS the recipient the effect has currently reached,
  -- which the Context supplies because it is a fact about how far the surrounding
  -- effect has got rather than about the candidate. False unless both are
  -- readable, ControlledByRole's posture: a candidate with no such player has
  -- nothing to compare, and no recipient at all is every position but a
  -- per-recipient effect's quantity, a fold over players' member quantity and a
  -- damage pattern's source.
  Filter.HeldByRecipient holder -> case (heldBy holder view, recipient context) of
    (Just c, Just r) -> c == r
    _ -> False
  -- The holder, matched in the same Context by its holderMatches; False where
  -- the candidate has no holder.
  Filter.HeldByMatching holder f -> maybe False (\pid -> holderMatches context context pid f) (heldBy holder view)
  Filter.IsSource -> case (identity view, source context) of
    (Just oid, Just src) -> oid == src
    _ -> False
  -- IsSource one move back. A past cast's snapshot keeps its stack id (CR
  -- 400.7), so the spell that resolved into the source answers here and not
  -- there. False where the source made no move this turn.
  Filter.BecameSource -> case (identity view, sourceBefore context) of
    (Just oid, Just before) -> oid == before
    _ -> False
  -- CR 106.3: a unit names its producer only where that producer asks
  -- (Parun.Types.ManaUnit.producer), so every other unit is Nothing here.
  Filter.PaidWithManaFromSource -> case source context of
    Just src -> Foldable.any ((== Just src) . ManaUnit.producer) (Mana.unwrap (manaSpent view))
    Nothing -> False
  -- The baked half: the candidate IS this object, with no source to relate it to.
  -- Vacuously False off an object, `identity` being Nothing for a player view.
  Filter.IsObject named -> identity view == Just named
  -- CR 115.1 the other way round from IsSource: the SOURCE is among what the
  -- candidate targets. Every object-shaped Recipient counts (Recipient.objectOf),
  -- CR 115.4's "any target" naming a creature, planeswalker or battle by tag.
  -- Vacuously False where no source frames the match or the candidate targets
  -- nothing.
  Filter.TargetsSource -> case source context of
    Just src -> Foldable.any ((== Just src) . Recipient.objectOf) (targets view)
    Nothing -> False
  -- CR 115.1 with "only" on it, asked by DESCRIPTION: the candidate targets
  -- exactly one thing, and the nest matches that thing's own view rather than
  -- the tag CR 601.2c wrote on the spell's slot. Zada, Hedron Grinder's "targets
  -- only Zada" is the nest IsSource, judged in the SAME context the candidate
  -- is; Leyline of Resonance's "a single creature YOU control" reads the
  -- perspective the trigger's controller frames.
  --
  -- ONE THING, not one recipient: CR 601.2c lets each "target" word choose the
  -- same object, and two words with different pools tag it differently
  -- (ToCreature, ToObject), so the recipients are grouped by object first.
  -- A spell aimed only at Zada with all of its targets still triggers it, per
  -- the card's ruling. The scenario "CR 601.2c Leyline of Resonance triggers on
  -- a spell whose two target words chose one creature" proves it.
  --
  -- False where the candidate targets nothing, and where the one recipient has
  -- no view: CR 608.2b's gone target, which answers no description at all.
  Filter.TargetsOnlyOne f -> case ListUtils.nubOrdOn (\r -> maybe (Right r) Left (Recipient.objectOf r)) (Set.toList (targets view)) of
    [r] -> maybe False (\target -> matches context target f) (Map.lookup r (targetViews view))
    _ -> False
  -- The atom above without "only": ANY target's view the nest matches, in the
  -- same context, so "a permanent YOU control" (Rebuff the Wicked) reads the
  -- evaluating source's controller and never the candidate's. CR 115.9b ignores
  -- a target that left its zone, which targetViews' dropped key is.
  Filter.TargetsMatching f -> Foldable.any (\target -> matches context target f) (targetViews view)
  -- TargetsMatching the other way round: some stack object, judged in the SAME
  -- context, has the candidate among its targets, so Goblin Artisans' "another
  -- creature" is FromSource (Not IsSource) read against the activating source.
  -- An object alone, CouldBeTargetedBy's posture; vacuously False where no
  -- source frames the match (stackViews).
  Filter.TargetedBy f -> case identity view of
    Just oid -> Foldable.any (\other -> Foldable.any ((== Just oid) . Recipient.objectOf) (targets other) && matches context other f) (stackViews context)
    Nothing -> False
  -- TargetsMatching's posture over what the candidate would destroy rather
  -- than what it targets: the nest is judged in the SAME context, so "a land
  -- YOU control" reads the evaluating source's controller (Equinox).
  Filter.WouldDestroy f -> Foldable.any (\destroyed -> matches context destroyed f) (foldMap (wouldDestroy context) (identity view))
  -- CR 115.1's player target, judged against the perspective the way HeldBy Controller
  -- judges a controller. ONLY a ToPlayer counts: CR 115.10a says an object is a
  -- target only where the word names it, and a spell aimed at a creature names
  -- the creature and not its controller. A player with no entry in
  -- targetViews has left the game, which CR 115.9b ignores.
  Filter.TargetsPlayer relation -> case perspective context of
    Just p -> Foldable.any (\r -> case r of Recipient.ToPlayer q -> Map.member r (targetViews view) && relationHolds context relation p q; _ -> False) (targets view)
    Nothing -> False
  -- IsSource one field over: the id the RESOLUTION bound rather than the id the
  -- evaluation is sourced at. Vacuously False for a slot naming nothing, which
  -- is the posture the atom above takes.
  --
  -- MEMBERSHIP, so a slot bound to a GROUP admits every one of its members: a
  -- look-back is a question about the whole batch a mill, a look or a move
  -- named, and a slot naming one object is the singleton case
  -- of it rather than a different question.
  --
  -- A PLAYER view asks the slot's player half, so CR 115.3's "another target"
  -- excludes a player an earlier slot named as it does an object (Cone of
  -- Flame's three any-target slots).
  Filter.IsBound slot -> case (identity view, playerIdentity view) of
    (Just oid, _) -> Set.member oid (Map.findWithDefault Set.empty slot (slotObjects context))
    (Nothing, Just pid) -> Set.member pid (Map.findWithDefault Set.empty slot (slotPlayers context))
    (Nothing, Nothing) -> False
  -- IsBound over the announcement's every target at once (Binding.announcedTargets).
  Filter.IsTarget -> matches context view (Filter.IsBound Binding.announcedTargets)
  -- An object alone: no card asks it of a player view.
  Filter.CouldBeTargetedBy slot -> maybe False (slotCouldTarget context slot . Recipient.ToObject) (identity view)
  -- CR 110.2 compared across two of one announcement's targets, and under
  -- Hop.Itself the one atom here that is vacuously TRUE rather than False: a slot the context has no key
  -- for is one nothing has named yet, and a relation with only one party to it
  -- constrains nothing. See the atom's own note for why CR 601.2c makes that the
  -- honest answer -- Parun.Engine.Target.legalSetsGiven's first pass offers the
  -- union and selectionLegal's joint check is what narrows. A key that is present
  -- and EMPTY is the other case: a bound object with no controller (CR 108.4), and
  -- nothing shares a controller with it.
  Filter.ControllerRelatesToBound relation hop slot ->
    let relates pids = maybe False (\c -> Foldable.any (\p -> relationHolds context relation p c) pids) (controller view)
     in case hop of
          Hop.Itself -> maybe True relates (Map.lookup slot (slotControllers context))
          -- CR 110.2 asked of the bound object's HOST (CR 303.4b), one link along
          -- and with the opposite vacuous direction: an absent key answers
          -- False, since an attach destination has no joint check behind it to
          -- narrow a widened offer. A key that is present and EMPTY is a bound
          -- object attached to nothing, to a player, or to a host that has left
          -- the battlefield, and nothing shares a controller with any of those.
          Hop.Host -> relates (Map.findWithDefault Set.empty slot (slotHostControllers context))
  -- CR 201.4 at both ends, Filter.Shares' INTERSECTION for CR 201.4g's reason as
  -- much as CR 709.4a's: choosing one of a set of interchangeable names chooses
  -- each of them, so a candidate showing either matches. A source that has chosen
  -- nothing, and a candidate with no name at all (CR 708.2a), each leave one side
  -- empty and answer False without a case of their own.
  --
  -- CandidateOwner narrows the chosen side to the one name the candidate's owner
  -- chose, Conundrum Sphinx's "the name they chose" (CR 201.4); a candidate with
  -- no owner, or whose owner chose nothing, answers False the same way.
  Filter.HasChosenName chooser ->
    let chosen = case chooser of
          NameChooser.AnyChooser -> Set.unions (Map.elems (sourceChosenNames context))
          NameChooser.CandidateOwner -> Maybe.fromMaybe Set.empty (owner view >>= \pid -> Map.lookup pid (sourceChosenNames context))
     in not (Set.disjoint chosen (names view))
  -- CR 105.2 read off the PROJECTION, the HasColor arm above with the colour
  -- arriving on the Context: whatever layer 5 left the candidate wearing is what
  -- CR 607.2d's link is compared against, so Painter's Servant's blue reaches this
  -- as readily as a printed cost does. A source that has chosen none matches
  -- nothing.
  Filter.HasChosenColor Nothing -> not (Set.disjoint (sourceChosenColors context) (colors view))
  -- CR 105.2: Shares Color with the chosen colours standing in for the
  -- candidate's (Call to Arms). The scenarios named for Call to Arms prove it.
  Filter.HasChosenColor (Just anchor) -> maybe False (\shared -> shared context view {colors = sourceChosenColors context}) (sharesAnchored Trait.Color anchor)
  -- CR 905.2b: each note recast as the atom asking after its kind, so a noted
  -- name is HasName's membership and a noted creature type HasSubtype's; a
  -- number or a player names nothing a candidate has. No perspective, no notes.
  Filter.Noted card ->
    let noted = maybe Seq.empty (Map.findWithDefault Seq.empty card) (perspective context >>= (\x -> Map.lookup x (draftNotes context)))
        asked note = case note of
          DraftNote.Name name -> Just (Filter.HasName name)
          DraftNote.Color color -> Just (Filter.HasColor color)
          DraftNote.CreatureType subtype -> Just (Filter.HasSubtype subtype)
          DraftNote.Number _ -> Nothing
          DraftNote.Player _ -> Nothing
     in Foldable.any (matches context view) (Maybe.mapMaybe asked (Foldable.toList noted))
  -- CR 205.3 read off the PROJECTION, the HasSubtype arm above with the subtype
  -- arriving on the Context: whatever CR 613.1d's layer left the candidate
  -- wearing is what CR 607.2d's link is compared against. A source that has
  -- chosen none matches nothing, so "isn't of the chosen type" spares nothing
  -- (docs/decisions/a-lent-callous-oppressor-ability-spares-no-creature-type.md).
  -- CandidateOwner reads only what the candidate's owner chose, HasChosenName's
  -- reading above.
  Filter.HasChosenSubtype reading -> Foldable.any (\x -> Set.member x (subtypes view)) (foldMap (ChoiceOrdinal.chosenBy reading (\pid -> owner view == Just pid)) (sourceChosenSubtype context))
  -- CR 205.2a, HasChosenSubtype's arm one characteristic over.
  Filter.HasChosenCardType ordinal -> maybe False (\x -> Set.member x (cardTypes view)) (ChoiceOrdinal.chosenAt ordinal =<< sourceChosenCardType context)
  -- CR 607.2d by identity: what the source chose names an object, not a quality.
  Filter.IsChosenObject -> maybe False (\x -> Set.member x (sourceChosenObjects context)) (identity view)
  -- CR 607.2n's pile is the candidate's own row and no link to the source:
  -- the perspective player's cards (CR 108.3) exiled with cards of the name.
  Filter.IsExiledWithSource (ExiledPile.WithCardsNamed name) -> Maybe.isJust (perspective context) && owner view == perspective context && (identity view >>= (\x -> Map.lookup x (exiledBeforeGame context))) == Just name
  -- CR 607.2a off the Context: the candidate's link to the source, judged as
  -- the reading ability reads it (Binding.isLinkedExile). A candidate outside
  -- that pile matches nothing. The reader is a REGRESSION FENCE: the one
  -- ability in data/cards/ an object can acquire that states this atom
  -- (Mimeoplasm, Revered One's, through Patchwork Crawler) names the
  -- AsItEntered pile, which no reader changes.
  Filter.IsExiledWithSource pile -> maybe False (\link -> Binding.isLinkedExile (reader context) (Maybe.fromMaybe Acquisition.Own (sourceAcquisition context)) pile (ExileLink.source link) link) (identity view >>= (\x -> Map.lookup x (sourceExiled context)))
  -- CR 607.2a off the Context, which the mana-spending road alone fills: no
  -- card exiled with the source matches nothing.
  Filter.IsLastExiledWithSource -> maybe False (\card -> identity view == Just card) (sourceLastExiled context)
  -- Baked to the OfSpecificPlayer arm below before any match
  -- (Keyword.withChoices), so vacuously False if it survives to one.
  Filter.OfChosenPlayer -> False
  -- A nameless candidate starts with no letter (Stet, Draconic Proofreader's
  -- ruling), and a name or word starting with no letter matches none
  -- (NameWords.initialLetter).
  Filter.NameStartsLikeCarrierSticker ->
    let stickered =
          Set.fromList
            ( do
                StickerContent.Name word <- Foldable.toList (carrierStickers context)
                Just letter <- [NameWords.initialLetter word]
                pure letter
            )
     in Foldable.any (maybe False (\x -> Set.member x stickered) . NameWords.initialLetter . CardName.unwrap) (Set.toList (names view))
  -- CR 702.16i's "each of your opponents" (Absolute Virtue): the arm below for
  -- every player relating thus to the perspective, the protection carrier's
  -- controller.
  Filter.OfRelatedPlayer relation -> case perspective context of
    Nothing -> False
    Just you -> ofPlayer (maybe False (relationHolds context relation you)) (aimingController context) view
  -- CR 702.16k's two halves in one disjunction: what the player CONTROLS, and
  -- what they OWN that no other player controls -- which is the second half's
  -- whole content, CR 108.4 leaving a card outside the battlefield and the stack
  -- with no controller at all. No characteristic is read, the rule ending
  -- "regardless of that object's characteristic values".
  --
  -- Rule 702.16k's TARGETING clause adds a third disjunct: the controller of the
  -- spell or ability doing the aiming, which is not the object this is matched
  -- against at all. It widens the two halves rather than replacing them: rule
  -- 702.16b already bars an ability from a SOURCE the player controls, and the
  -- True-Name Nemesis ruling reads the protection as "from each object
  -- controlled by that player". See aimingController.
  Filter.OfSpecificPlayer pid -> ofPlayer (== Just pid) (aimingController context) view
  -- Baked to the arm above before any match (bakeBound,
  -- Keyword.withBoundQualities), so vacuously False if it survives to one.
  Filter.OfBoundPlayer _ -> False
  -- CR 115.1's "target opponent". The same CR 102.3 reading the HeldBy Controller arm
  -- above argues for, and HeldBy's CR 303.4b enchanted player (Infectious
  -- Curse's "target enchanted player"). Vacuously False for an object
  -- candidate, which has no playerIdentity, and for a Related match with no
  -- perspective.
  --
  -- Unprinted: an InSlot, Among or Neighbor relation, which admit nobody.
  -- Parun.FilterPositionLintSpec's "CR 303.4b no card asks IsAttackingPlayer
  -- or HeldBy of a player the filter cannot read" rejects each.
  Filter.IsPlayer rel -> case (playerIdentity view, rel) of
    (Nothing, _) -> False
    (Just candidate, ControllerRelation.Related relation) -> maybe False (\you -> relationHolds context relation you candidate) (perspective context)
    (Just candidate, ControllerRelation.NamedBySource which) -> Foldable.any (Set.member candidate) (Map.lookup which (sourcePlayers context))
    (Just _, ControllerRelation.InSlot _) -> False
    (Just _, ControllerRelation.Among _) -> False
    (Just _, ControllerRelation.Neighbor _ _) -> False
  -- ControlledByRole's two readings, asked of the candidate PLAYER rather than
  -- an object's controller. Vacuously False for an object candidate. Vantress
  -- Gargoyle's CR 508.1c gate reads it per defending player; its scenario
  -- vantress-gargoyle-attacks-only-a-defending-player-with-seven-graveyard-cards
  -- proves it.
  --
  -- Unprinted: "target defending player", which only some positions' Contexts
  -- would fill; Parun.FilterPositionLintSpec's "CR 508.5 no card writes
  -- IsPlayerInRole Defending outside a combat restriction" keeps it out of card
  -- data.
  Filter.IsPlayerInRole role -> case playerIdentity view of
    Just candidate -> Foldable.elem candidate (roleHolders context role)
    Nothing -> False
  -- The controller of the object a slot names, and False WHEREVER IT IS REACHED,
  -- for Controls' reason below: Parun.Engine.Count.bakePerspective
  -- answers it against the board, and this module holds none. An atom that
  -- survives to here is one in a position nothing bakes -- any filter but a
  -- Scope.OverPlayers count's, a target slot's player candidate's, or another
  -- Count.playerMatches caller's.
  Filter.IsControllerOfBound _ -> False
  -- CR 110.2's board comparison, and False WHEREVER IT IS REACHED:
  -- Parun.Engine.Count.bakePerspective replaces the
  -- atom with a trivially true or trivially false predicate before the candidate
  -- is matched, because answering it means counting permanents and this module
  -- holds no game state. An atom that survives to here is one in a position
  -- nothing bakes -- any filter but a Count.playerMatches caller's.
  Filter.Controls _ _ -> False
  -- CR 400.1's per-player graveyard, and False WHEREVER IT IS REACHED, for the
  -- two atoms above's reason plus one of its own: this module holds no game
  -- state to size a zone with, and CR 109.3 counts no zone among an OBJECT's
  -- characteristics, so a candidate that is not a player has nothing to answer
  -- with either. Parun.Engine.Count.bakePerspective answers it for a player.
  Filter.CardsInZone {} -> False
  -- CR 119.1: False wherever it is reached, likewise: no View carries a life
  -- total, and bakePerspective answers it for a player.
  Filter.HasLife _ -> False
  -- False wherever it is reached, likewise: bakePerspective reframes it.
  Filter.FromPerspective (FilterPerspective.OfBound _) _ -> False
  -- CR 109.5 reframed to the candidate's own holder: Become the Pilot's
  -- "attacking its owner". False where the candidate has no such player.
  Filter.FromPerspective (FilterPerspective.OfHolder holder) f ->
    maybe False (\you -> matches context {perspective = Just you} view f) (heldBy holder view)
  -- False wherever it is reached, for the atom above's reason: this module holds
  -- no game state to ask CR 400.7j's question of the slot's objects with.
  Filter.HoldsBoundAtLeast {} -> False
  -- False wherever it is reached, likewise: the turn's log is game state.
  Filter.TappedForManaThisTurn _ -> False
  -- False wherever it is reached, likewise: this module holds no combat record.
  Filter.IsAttackedBy _ -> False
  -- CR 508.1k: a creature stays attacking until it is removed from combat or the
  -- combat phase ends, so this is a live read of the combat record, never a stamp
  -- on the object. CR 506.5's and CR 506.6's "attacking alone" read the same
  -- record.
  Filter.IsAttacking Nothing -> attacking view
  Filter.IsAttacking (Just among) -> Set.member among (attackingAlone view)
  -- CR 508.1b: the same live read one field over, and the relation is answered
  -- against the perspective here rather than baked, exactly as HeldBy's is
  -- -- CR 109.5's "you" is what the match is framed by, not a fact about the
  -- candidate.
  --
  -- Vacuously False where either half is unreadable, HeldBy's posture: a
  -- candidate attacking nothing, or attacking a planeswalker or a battle, has no
  -- player to relate, and a match nothing framed has no "you" to relate it to.
  --
  -- CR 303.4b's enchanted player is read off the context's source, as
  -- IsHostOfSource's host is.
  --
  -- An InSlot relation names the one player the slot binds, HeldByBound's
  -- reading: Namor, Atlantean King's "attacking that player".
  --
  -- Unprinted: an Among relation, a baked resolution's players, which admits
  -- nobody. Parun.FilterPositionLintSpec's "CR 303.4b no card asks
  -- IsAttackingPlayer or HeldBy of a player the filter cannot read" rejects it,
  -- and an InSlot one where no resolution or trigger fills the slots.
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
  -- CR 508.1b: the atom above one arm of AttackTarget over, and the same posture
  -- in every respect -- the relation is answered against the perspective here, and
  -- either half being unreadable is vacuously False.
  --
  -- The seat compared is the planeswalker's CONTROLLER, which
  -- Parun.Engine.Projection fills through Projection.controllerOf: reading its
  -- OWNER instead would answer a different player for a planeswalker a Confiscate
  -- has moved, which data/scenarios/planeswalker-combat/cr-508-1b-whole-card-soul-snare-*
  -- is the board for.
  Filter.IsAttackingPlaneswalker relation -> case (attackingPlaneswalker view, perspective context) of
    (Just (_, c), Just p) -> relationHolds context relation p c
    _ -> False
  -- CR 508.1b: the last arm of AttackTarget, and the same posture again. The seat
  -- compared is the atom's own holder of the battle: a Siege's PROTECTOR and
  -- CONTROLLER are never one player (CR 310.12a), which Parun.BattleSpec's
  -- Synthetic Bulwark Snare trio is the board for on the one side and Become the
  -- Pilot's Siege scenarios on the other.
  Filter.IsAttackingBattle holder relation -> case (heldBy holder =<< attackingBattle view, perspective context) of
    (Just seat, Just p) -> relationHolds context relation p seat
    _ -> False
  -- CR 509.1g: the same live read IsAttacking is, off the other map. Never the
  -- question Parun.Engine.Combat.isBlocked asks: CR 509.1h keeps an attacker
  -- blocked after every creature blocking it has gone, so this can be False for
  -- everything while that is still True.
  -- CR 509.1g: with a nest, an attacker this candidate blocks matches it under
  -- the SAME context, HasAttached's reason: "a creature you control" stays the
  -- ability controller's.
  Filter.IsBlocking Nothing -> blocking view
  Filter.IsBlocking (Just f) -> Foldable.any (\attacker -> matches context attacker f) (blockedViews view)
  -- CR 509.1h: the status the declaration confers, or that an effect confers
  -- (Effect.BecomesBlocked). A live read of the same record, off the keys rather
  -- than the sets -- so this can be True with nothing at all blocking the
  -- creature, which is the case CR 510.1c gives no combat damage.
  Filter.HasBlockStatus status -> blockStatus view == Just status
  -- CR 608.2i: a look-back read of the turn's event log. Unlike IsAttacking it
  -- cannot stop being true within a turn -- nothing removes a GameEvent -- so a
  -- creature removed from combat (CR 506.4) still attacked, which is what
  -- Relentless Assault's "creatures that attacked this turn" means.
  -- ThisCombat keeps only what the combat phase in progress logged (CR 511.3).
  Filter.DeclaredThisTurn window role ->
    let declared r = Foldable.any (\(w, r') -> r' == r && windowReaches window w) (declaredThisTurn view)
        partnered side roads partner = Foldable.any (\(w, x, r, v) -> r == side && windowReaches window w && roadsReach roads x && matches context v partner) (blocksThisTurn view)
     in case role of
          -- CR 508.6 / 805.10a: the defending and attacking players the
          -- declaration recorded, each judged against the perspective as
          -- IsAttackingPlaneswalker's controller is.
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
          -- The partner under the unchanged context, DealtDamageThisTurn's posture.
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
  -- turn's log, which is what keeps it apart from the atom above -- CR 511.3
  -- empties it, so CR 500.8's second combat phase starts over.
  Filter.DeclaredAttackerThisCombat -> declaredAttackerThisCombat view
  -- CR 508.3b: the other half of the same record, and the same look-back read.
  -- CR 508.4 keeps a creature put onto the battlefield attacking out of it, so
  -- this is the past-tense "was attacked" and never "is being attacked". A slot
  -- narrows it to the attacking players it binds (CR 805.10c), read off the
  -- Context as HeldByBound's count reads it.
  Filter.DeclaredAttackedThisCombat Nothing -> not (Set.null (declaredAttackedBy view))
  Filter.DeclaredAttackedThisCombat (Just slot) ->
    not (Set.disjoint (declaredAttackedBy view) (Map.findWithDefault Set.empty slot (slotPlayers context)))
  -- CR 509.1a: the same read off the blocking half of that record.
  Filter.DeclaredBlockerThisCombat -> declaredBlockerThisCombat view
  -- CR 506.7: the same record's requirement half, written as attackers were
  -- declared, so a goad applied since never makes it True.
  Filter.HadToAttackThisCombat -> hadToAttackThisCombat view
  -- CR 701.15b: either carrier of the designation, as the view builder folds them.
  Filter.IsGoaded -> goaded view
  -- CR 121.1, 701.17a: the same look-back, over how cards left a library. Like the
  -- atom above it cannot stop being true within a turn, and unlike it the
  -- candidate can stop EXISTING -- CR 400.7 mints a new object the moment the card
  -- moves again, and the new one did not leave a library.
  Filter.LeftLibraryThisTurn how -> Set.member how (leftLibraryThisTurn view)
  -- CR 702.122d / 702.196b with CR 101.2: membership of the set the CALLER gathered, the
  -- reading IsBound takes and for its reason -- a prohibition is another
  -- permanent's static ability, so no field of the candidate's own view could
  -- answer it. Vacuously False for a view with no object behind it and for a
  -- context that gathered nothing.
  Filter.CantPayKeywordCost part -> case identity view of
    Just oid -> maybe False (Set.member oid) (Map.lookup part (cantPayKeywordCost context))
    Nothing -> False
  -- CR 120.1 / 608.2i: the same look-back again, over the damage events. Like
  -- DeclaredThisTurn and LeftLibraryThisTurn (LastDrawn aside, which a later draw
  -- unseats) it cannot stop being true within a turn, and unlike either it is not
  -- the reading CR 120.3e's marked damage would give
  -- -- CR 120.6's regeneration and CR 120.3d's wither both leave a creature that
  -- was dealt damage carrying nothing marked. Named rather than counted, since
  -- CantPayKeywordCost sits between them and is neither: a prohibition lifts the
  -- moment its source leaves.
  --
  -- A source filter admits only damage from a source it matches as it dealt the
  -- damage (dealtByView), under the same context, so "you controlled" is still
  -- the perspective's.
  --
  -- CR 120.1 has a SOURCE deal damage, so a count of sources counts each once,
  -- however many of its events match: a double striker is one Pirate to
  -- Admiral Beckett Brass. CR 400.7 makes a source that has since moved a new
  -- object, which leaves the id its damage was dealt under unchanged. A count
  -- of 0 reads as 1: the atom asks whether damage was dealt at all.
  --
  -- AsThisObject adds the earlier turns' damage: the whole game's for a player,
  -- the Gollum, Obsessed Stalker scenarios under data/scenarios/damage prove it.
  -- The codec refuses ThisCombat, which matches nothing here.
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
  -- CR 119.3 / 608.2i: the same look-back asked of a player's life total,
  -- filled by Parun.Engine.Count.playerView and False for every object.
  Filter.LostLifeThisTurn -> lostLifeThisTurn view
  -- CR 700.10: the same look-back over CR 602.2's activation log, so the
  -- answer holds once the ability is gone or its activator has left the game.
  Filter.ActivatedThisTurn -> activatedThisTurn view
  -- CR 603.2 / 608.2i: the same look-back over GameEvent.PermanentActed. The
  -- field holds the candidate's own id's acts, so CR 400.7's new object has
  -- done nothing yet. The Boxing Ring scenarios prove it.
  Filter.ActedThisTurn action -> Set.member action (actedThisTurn view)
  -- CR 120.1 / 608.2i: the same look-back asked of a RELATION, ActedOnThisTurn's
  -- split -- the candidate's own field says whom it dealt damage to, and the
  -- party says which of them the card names. The source is the id it had, so a
  -- dies trigger's "it" still finds the damage (CR 603.10a) -- Parun.DamageSpec's
  -- Brine Hag case is what proves it. A slot party is MEMBERSHIP, IsBound's
  -- reading, and a dies trigger's departed permanent is the id the damage
  -- named (CR 400.7, 603.10a). The kind narrows to CR 510.2's combat damage.
  -- The Hawkeye, Autumn Willow and Witch-king scenarios under
  -- data/scenarios/damage prove the slot and the kind. Vacuously False for a
  -- context with no source, no perspective or nothing in the slot, where the
  -- party names nothing. The Anyone party names every recipient, and
  -- Lookback.AsThisObject adds the earlier turns' damage, the Palladia-Mors
  -- scenarios' subject; Lookback.ThisCombat keeps the combat phase's alone.
  -- An InSlot dealer is any object the slot binds, read by id: the Glen
  -- Elendra scenarios under data/scenarios/planechase prove it and the window.
  --
  -- The Source dealer reads the same pair off the context, and a holder party
  -- is the candidate's holder as it is now: Steel Hellkite's ruling, proved by
  -- its scenarios under data/scenarios/damage.
  --
  -- An Another party is any object but the dealer, of the card type it had as
  -- it was dealt the damage, whatever it is now (CR 608.2i). The Wolverine,
  -- Best There Is scenarios under data/scenarios/damage prove it.
  --
  -- A Candidate party is the candidate itself, player or object by id, so a
  -- filter asks whom the source hit: the Diseased Vermin scenarios under
  -- data/scenarios/damage prove the player, The Fallen's the planeswalker.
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
          -- Vacuously TRUE for a slot the context has no key for,
          -- ControllerRelatesToBound's reason: CR 601.2c's offer before the
          -- sibling is chosen, which Parun.Engine.Target.selectionLegal's joint
          -- check narrows.
          Actor.InSlot slot -> maybe True (Foldable.any (\(oid, thisTurn, allEarlier) -> dealtBy (Just oid, thisTurn, allEarlier))) (Map.lookup slot (slotDealtDamage context))
  -- CR 400.7 / 608.2i: the same look-back over the zone changes. A permanent
  -- that left and came back is a new object whose entry this is; one that phased
  -- in or turned face up made no entry at all (CR 702.26d, CR 708.8). A card that
  -- died, came back and died again is the second death's arrival.
  -- SinceOwnLastTurn's "your" is the perspective's, so it is vacuously False for
  -- a match no perspective frames, as is `under`'s relation (CR 110.2), which
  -- the codec admits only beside an entry to the battlefield this turn.
  -- `discarded` asks CR 701.9a's discard of the same arrival, which the codec
  -- admits only beside an arrival in the graveyard this turn.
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
  -- CR 122.6 / 122.6a: the same look-back over the counters moved; see
  -- countersMoved.
  Filter.CountersMovedThisTurn motion kind -> countersMoved context motion kind view > 0
  -- CR 702.122c / 702.110b: the same look-back asked of a RELATION rather than
  -- of one subject. A Candidate actor: the candidate's own field says what it
  -- acted on, and the SOURCE on the context says which one the card's "it"
  -- names. A Source actor: the context says what the source acted on, and the
  -- candidate's identity is the object asked about. Vacuously False for a
  -- context with no source, or a candidate with no identity, where the relation
  -- names nothing at all. The Balthier and Fran scenarios under
  -- data/scenarios/crew prove the Source actor, the Silumgar Scavenger ones
  -- the exploit.
  Filter.ActedOnThisTurn (ActedOn.MkActedOn action actor) -> case actor of
    Actor.Candidate -> case source context of
      Just src -> Set.member (action, src) (actedOnThisTurn view)
      Nothing -> False
    Actor.Source -> Maybe.isJust (source context) && maybe False (\x -> Set.member (action, x) (sourceActedOn context)) (identity view)
    -- Unprinted: an actor naming a slot. Parun.FilterPositionLintSpec's "CR
    -- 702.122c no card names a slot as the actor" keeps it out of card data.
    Actor.InSlot _ -> False
  -- CR 702.51c: the sibling above's relation one keyword over -- the candidate's
  -- own field says which spells it convoked and which permanents those became,
  -- and the SOURCE on the context says which one the card's "it" names.
  -- Vacuously False for a context with no source, that one's reason.
  Filter.ConvokedSourceThisTurn -> case source context of
    Just src -> Set.member src (convokedThisTurn view)
    Nothing -> False
  -- CR 602.2b / 702.171c: ActedOnThisTurn's relation over any of the source's
  -- abilities, or with Just one keyword's, read off its own field. Vacuously
  -- False for a context with no source, ConvokedSourceThisTurn's reason.
  Filter.TappedToPaySourceThisTurn paying -> case source context of
    Just src -> Foldable.any (\(paidFor, keyword) -> paidFor == src && maybe True ((== keyword) . Just) paying) (tappedToPayThisTurn view)
    Nothing -> False
  -- CR 302.6: not a look-back over the log at all, unlike DeclaredThisTurn,
  -- LeftLibraryThisTurn and DealtDamageThisTurn -- the engine keeps the answer as
  -- Object.sickness, written as the turn begins and cleared whenever control
  -- moves.
  Filter.ControlledSinceTurnBegan -> controlledSinceTurnBegan view
  -- CR 701.3a: a live read of Object.attachedTo and of the host's own projection,
  -- never a stamp on the candidate -- an Aura whose host stops being a creature
  -- stops matching, and CR 704.5m buries it on the next state-based-action pass.
  --
  -- The nest is matched against the HOST's view and the SAME context, which is
  -- what makes CR 109.5's "you" the ability's controller rather than the host's
  -- (Miracle Worker). `And []` nests to "attached to a permanent" (CR 110.1),
  -- because the field is Just only for a host on the battlefield.
  Filter.AttachedTo f -> maybe False (\host -> matches context host f) (attachedToView view)
  Filter.BeforeMove f -> maybe False (\before -> matches context before f) (beforeMoveView view)
  -- CR 303.4b / 301.5a with the arrow turned round: a live read of which
  -- permanents name this candidate in their Object.attachedTo, and of each of
  -- their own projections. EXISTENTIAL, which is rule 303.4b's own shape -- one
  -- Aura attached to it makes a creature enchanted, whatever else is.
  --
  -- Each attacher's view is matched against the SAME context, for the reason
  -- AttachedTo's arm gives: CR 109.5's "you" stays the ability's controller, so
  -- `HasAttached (HeldBy Controller You)` asks after Auras YOU control.
  Filter.HasAttached f -> Foldable.any (\attacher -> matches context attacher f) (attachedViews view)
  -- CR 701.3a / 301.5a: IsSource's comparison in the other direction -- the
  -- candidate's HOST against the anchored object, rather than the candidate
  -- itself. A live read of Object.attachedTo, so an Equipment unequipped by CR
  -- 704.5n stops matching at once, but in a count, which seats the attachers of
  -- a departed host on it again (Count.lastAttached). Vacuously False where the
  -- candidate is attached to nothing, and where nothing fills the anchor.
  Filter.IsAttachedTo anchor -> case (attachedTo view, attachedAnchored anchor) of
    (Just host, Just anchored) -> anchored context host
    _ -> False
  -- CR 613.4c: IsSource's identity test against the object the surrounding
  -- quantity is aimed at. Vacuously False where no quantity aims the match.
  Filter.IsEvaluated -> case (identity view, evaluated context) of
    (Just candidate, Just aimed) -> candidate == aimed
    _ -> False
  -- CR 303.4b: the same comparison a THIRD way -- the source's host against the
  -- candidate, rather than the candidate's host against the source. A live read
  -- too, one record over: the caller re-reads Object.attachedTo on every match, so
  -- an Aura that has moved names its new host at once; one that has left names
  -- the host it had as it left (CR 608.2h). Vacuously False where the
  -- source is attached to nothing or to a player, where no source frames the match,
  -- and where the position does not supply the field at all.
  Filter.IsHostOfSource -> case (identity view, sourceAttachedTo context) of
    (Just oid, Just host) -> oid == host
    _ -> False
  Filter.EnteredWithSource -> maybe False (\x -> Set.member x (sourceEntrants context)) (identity view)
  Filter.CounterLinkedToSource moved -> maybe False (Set.member moved . (\oid -> Map.findWithDefault Set.empty oid (sourceCountered context))) (identity view)
  -- CR 702.16p's moment is not in any view; Parun.Engine.Keyword.grantedBy
  -- bakes the atom out of the one position that asks it.
  Filter.AttachedNoLaterThanSource -> False
  -- CR 701.3a: a live read of the legality of the attach this match is framing,
  -- computed by the caller that knows what is moving. Vacuously False outside one.
  Filter.CanHostSubject -> canHostSubject view
  -- CR 701.3a read from the candidate's side, computed by the caller that knows
  -- which host the instruction fixed. Vacuously False outside a search.
  Filter.CanAttachToSubject -> canAttachToSubject view
  -- CR 608.2d, computed by Resolve.Common.asEntrant. Vacuously False elsewhere.
  Filter.CanEnterBattlefield -> canEnterBattlefield view
  -- CR 205.2a read of the attach SUBJECT's host rather than of the candidate,
  -- filled by the caller that knows what is moving. Vacuously False outside an
  -- attach, where the set is empty.
  Filter.HostOfSubjectHasCardType cardType -> Set.member cardType (subjectHostCardTypes context)
  -- CR 111.6: a token isn't a card. A live read of what the object is
  -- represented by (Object.source), never a stamp on the candidate, because CR
  -- 731.2d can change the answer as a permanent merges.
  Filter.IsToken -> token view
  -- CR 108.2, read off Object.source for `token`'s reason: a CR 707.12 copy
  -- cast from exile is a spell and no card (CR 707.10).
  Filter.IsCard -> isCard view
  -- CR 903.3's designation, read off the owner's deck rather than off the
  -- candidate: `token` above's posture, and immutable for the same kind of
  -- reason -- the designation is made before the game begins (CR 702.124a).
  Filter.IsCommander -> commander view
  -- CR 113.3b against rule 113.3c, read the way IsToken above is: a live read of
  -- what the object IS (Object.source), which no layer rewrites.
  Filter.IsActivatedAbility criteria -> Foldable.any (abilityMeets criteria) (activatedAbility view)
  -- CR 113.1c, the atom above widened to both of CR 113.3's kinds, and read the
  -- same way: a live read of what the object IS (Object.source).
  Filter.IsAbility -> ability view
  -- CR 114.5, read off Object.source for the two atoms above's reason: what an
  -- object is represented by is no characteristic, so no layer rewrites it.
  Filter.IsEmblem -> emblem view
  -- CR 113.7: the nest is matched against the SOURCE's view and the same
  -- context, AttachedTo's arm's posture. False where the candidate is no
  -- ability on the stack, since rule 113.7 has nothing to read there.
  Filter.FromSource f -> maybe False (\src -> matches context src f) (abilitySource view)
  Filter.IsTapped -> tapped view
  -- CR 110.5 / 708.4, the same status one category over, which a face-down
  -- spell carries too: see the atom's own comment in Parun.Types.Filter.
  Filter.IsFaceDown -> faceDown view
  -- CR 708.12: the nest is matched against the PRINTED CARD's view and the SAME
  -- context, AttachedTo's arm's posture -- CR 109.5's "you" stays the ability's
  -- controller. False where no card represents the candidate, since rule 708.12
  -- has nothing to read there.
  Filter.RepresentedByCard f -> maybe False (\card -> matches context card f) (representedCard view)
  -- CR 406.3, which is NOT the status one line up: CR 110.5d says the two have
  -- no correlation, and the fields differ accordingly.
  Filter.IsExiledFaceDown -> exiledFaceDown view
  Filter.HasExileMark mark -> Set.member mark (exileMarks view)
  -- CR 701.27h, both exclusions inside the field: see the atom's own comment in
  -- Parun.Types.Filter, and the field below.
  Filter.Transformed -> transformed view
  Filter.IsDoubleFaced -> doubleFaced view
  -- CR 602.1 with CR 605.1a's classification, applied by the builder that holds
  -- the abilities. A live read: the projection is re-asked on every match, so a
  -- land Humility has stripped stops matching at once, and CR 702.29b's and CR
  -- 702.77b's abilities are in the list the builder measured.
  Filter.HasActivatedAbility kind costs -> Foldable.any (\(k, cost) -> Foldable.all (== k) kind && reachesCost costs cost) (activatedAbilityCosts view)
  -- CR 113.1a, applied by the builder that holds the abilities, the arm above's
  -- posture.
  Filter.HasAbility trait -> hasAbility view trait
  -- CR 400.1 off Object.zone, a live read like `token` and `tapped` above: the
  -- object moves and the atom answers about where it is NOW. That is what makes
  -- it answer CR 601.2's "from where it is" at a cast gate, which runs before CR
  -- 601.2a's move to the stack.
  Filter.IsInZone z -> zone view == Just z
  -- CR 601.2a off Object.castFrom, which is a STAMP rather than a live read: the
  -- spell it describes has already left the zone named here, so unlike IsInZone
  -- above this atom goes on answering the same way for as long as the spell is on
  -- the stack -- which is what lets CR 601.2f price it; see #2363.
  Filter.WasCastFrom from -> maybe (Maybe.isJust (castFrom view)) (\z -> castFrom view == Just (CastOrigin.FromZone z)) from
  -- CR 601.2h off Object.manaSpent, WasCastFrom's posture one record over: a
  -- STAMP written once the payment settled, so it goes on answering the same way
  -- for as long as the object lasts. Vacuously False for a player and for
  -- everything nothing was ever paid for -- `manaSpentTagColors` is empty there.
  Filter.TagWasSpent tag -> Map.member tag (manaSpentTagColors view)
  -- CR 601.2b either way: an optional additional cost declared, or the
  -- alternative cost the candidate was cast for (Unblinking Observer's "to pay a
  -- disturb cost").
  Filter.Paid designator -> Keyword.timesPaid Acquisition.Own designator (paidCosts view) > 0 || Foldable.any (Keyword.designatesCast designator) (castUsing view)
  -- CR 400.7: a stamp written as the object arrived, so it answers the same way
  -- for as long as the object lasts, and off LastKnown once it has left.
  Filter.EnteredUsing designator -> Foldable.any (Keyword.designates designator) (enteredUsing view)
  Filter.IsPrototyped -> prototyped view
  Filter.IsPreparedSpell -> preparedSpell view
  Filter.IsModal -> Maybe.isJust (modesChosen view)
  Filter.HasInsetFrame layout -> Set.member layout (insetFrames view)
  -- CR 701.54e's designation conjunct, asked of the perspective (CR 109.5's
  -- "you"). A live read of Object.ringBearerFor, never a stamp on the candidate:
  -- CR 701.54a ends the designation when another creature takes it, and the next
  -- projection stops matching with nothing to unwind.
  --
  -- Vacuously False with no perspective, the posture HeldBy and IsPlayer
  -- take: "your Ring-bearer" is unanswerable when there is no "you".
  Filter.IsRingBearer -> case (ringBearerFor view, perspective context) of
    (Just designated, Just you) -> designated == you
    _ -> False
  -- CR 702.95b's "whether a creature is paired", off Object.paired. A live read of
  -- a STORED record, IsRingBearer's posture and not IsAttachedTo Source's: what
  -- CR 702.95e ends the pairing for is swept by Parun.Engine.Soulbond.endWhenBroken
  -- after every action of a resolution and before any player could receive
  -- priority, so no instruction reads a row an earlier one ended. A
  -- trigger's sample carries the pairing the event left (Projection.standingAt).
  Filter.IsPaired -> Maybe.isJust (paired view)
  -- CR 702.95b's "the creature another creature is paired with", asked as the
  -- candidate's own partner against the anchor. Both creatures carry the
  -- record, so this answers from either side; vacuously False where the candidate
  -- is unpaired or nothing fills the anchor.
  Filter.IsPairedWith anchor -> case (paired view, objectAnchored anchor) of
    (Just pairing, Just anchored) -> anchored context (Pairing.partner pairing)
    _ -> False
  -- CR 509.1g: the anchored object is among the candidate's blockers
  -- (Attacker), or among the attackers the candidate blocks (Blocker).
  -- Vacuously False where nothing fills the anchor.
  --
  -- Source Attacker also asks the source's side (sourceBlocked): CR 506.4 prunes a
  -- departed blocker from the candidate's set, and CR 608.2b / 608.2h read the
  -- source as it last existed. A departed attacker's key stays, so Blocker
  -- needs no such fallback. The scenarios
  -- steadfast-armasaur-killed-in-response-still-hits-the-creature-it-blocked
  -- and greater-werewolf-killed-in-response-still-weakens-the-creature-it-blocked
  -- are the proof. No card tells the Source test apart: Trial, the one Bound
  -- writer, is a spell, which blocks nothing.
  Filter.IsBlockPartnerOf anchor role ->
    let anchoredAmong ids = maybe False (\anchored -> Foldable.any (anchored context) ids) (objectAnchored anchor)
     in case role of
          BlockRole.Attacker -> anchoredAmong (blockers view) || (anchor == Anchor.Source && maybe False (\x -> Set.member x (sourceBlocked context)) (identity view))
          BlockRole.Blocker -> anchoredAmong (blocked view)
  -- CR 702.22c: the candidate is among the source's bandmates, which already
  -- excludes the source itself and any creature removed from combat (CR
  -- 702.22f). Asked from the source's side alone, so a departed source answers
  -- through last known information (CR 608.2h).
  Filter.BandmateOfSource -> maybe False (\x -> Set.member x (sourceBandmates context)) (identity view)
  -- The designation, asked of the CANDIDATE. A live read of Object.designations,
  -- never a stamp on the candidate: every rule here ends its designation when the
  -- permanent leaves the battlefield, and CR 400.7's new incarnation simply arrives
  -- without it -- and where a rule states a second ending (CR 702.171b's clock on
  -- saddled) a live read picks that up too, where a stamp would not. Asks nothing of the perspective, unlike the arm above -- none of
  -- these designations belongs to a player. NOT the menace or the can't-block CR
  -- 701.60c hangs off `Suspected` -- a permanent can have either from somewhere
  -- else.
  Filter.HasDesignation d -> Set.member d (designations view)
  -- CR 122.1, asked of the CANDIDATE: does its count of the kind relate thus to
  -- the operand? Measures' comparison (relatesTo). HasDesignation's live read,
  -- of counters instead of a designation: CR 400.7's new incarnation arrives
  -- with none, so nothing is stamped on the candidate.
  Filter.HasCounters comparison operand kind -> relatesTo context view comparison operand (countersOf kind view)
  -- CR 122.1 again, of the same field and without a kind to look up. `any (> 0)`
  -- and NOT `not (Map.null ...)`: the map is keyed per kind, so a key standing at
  -- zero is a permanent with no counters on it and a null test would answer True
  -- for one. The atom above compares > 0 for the same reason. No door in the
  -- engine writes such a key today -- Parun.Engine.Event's settleCounters declines
  -- a zero placement outright, and its removeCounters DELETES the key rather than
  -- leaving it at zero -- so that half is a regression fence rather than a
  -- behaviour a board can show. Parun.FilterSpec's own case says so at the site.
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

-- | The players the Context hands a role: its active players (CR 102.1 / 805.4a),
-- its defending players (CR 506.2 / 508.5) or a designation's holder (CR 726.3
-- / 727.3). The one reading
-- ControlledByRole and IsPlayerInRole share.
roleHolders :: Context -> PlayerRole.PlayerRole -> [PlayerId.PlayerId]
roleHolders context role = case role of
  PlayerRole.Active -> activePlayers context
  PlayerRole.Defending -> defendingPlayers context
  PlayerRole.Holding designation -> Maybe.maybeToList (designee context designation)

-- Parun.Types.ActivationCriteria asked of an ability's facts. Each is compared
-- and never inspected further. The one reading of every criterion, shared by
-- the ability on the stack (IsActivatedAbility), a past activation
-- (Parun.Engine.Count.activationMeets) and one in progress
-- (Parun.Engine.PlayerEffect.activationCostAdjustmentsGiven). A name is
-- compared as written (Binding.asWritten), so a lent ability counting its own
-- activations finds them, unless the criterion was itself renamed for a lender
-- (Parun.Engine.Projection.lentCostRow), when it means that ability alone.
-- EveryCost reaches every ability whatever its facts list, as reachesCost
-- answers it, so a decoded event's facts without it still meet the default.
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
-- with its baked HeldByPlayer (an OfBoundPlayer with its OfSpecificPlayer), every IsBound atom whose slot
-- `objects` names with the objects it holds, and every ControllerRelatesToBound
-- atom whose slot `controllers` names with the players its relation admits. What makes "target
-- creature THAT PLAYER controls" answerable at all -- the player is a fact about the EVENT that
-- fired the trigger, and the two sites that judge a target slot
-- (Parun.Engine.Engine.placeBorne at CR 603.3d, Parun.Engine.Resolve.resolveModes
-- at CR 608.2b) are the ones holding it, so they substitute before the match
-- rather than a Context field carrying the bindings into every match that will
-- never ask.
--
-- The atom is LEFT STANDING when the slot names no one player, which is the
-- honest answer rather than a defensive one: `matches` reads it as False, so a
-- slot nothing bound admits no candidate, exactly as an absent perspective makes
-- HeldBy Controller vacuous.
--
-- Every nest is descended into, the descent Parun.Engine.BoundSlots.overBoundSlotsWith makes: a slot
-- named inside one must be baked before the match or it can never be answered.
-- A Measures or HasCounters atom's operand that `measures` answers becomes
-- that literal (CR 608.2h), so a stored prohibition keeps CR 601.3a's
-- lookahead bounded by literals (manaValueThresholds) and a stored class keeps
-- the number its slot died holding (boundOperand): Living Breakthrough's "the
-- same mana value as that spell", Rumbling Ruin's "that number".
-- IsControllerOfBound's and HoldsBoundAtLeast's slots hold objects, answered
-- by Parun.Engine.Count.bakePerspective.
--
-- NO DESCENT INTO A KEYWORD, unlike WordSwap.rewrite, and the difference is
-- load-bearing: HasKeyword compares its keyword against the PROJECTION's keyword
-- map as written, so baking a player into a Filter one carries would produce a
-- key the projection can never hold. There is no reading of a card under which a
-- keyword's own criterion names a trigger's player anyway -- CR 702.14c's
-- criterion is a land description.
bakeBound :: Map.Map SlotName.SlotName PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set ObjectId.ObjectId) -> Map.Map SlotName.SlotName (PlayerRelation.PlayerRelation -> Set.Set PlayerId.PlayerId) -> (Operand.Operand -> Maybe Integer) -> Filter.Filter Keyword.Type.Keyword -> Filter.Filter Keyword.Type.Keyword
bakeBound players objects controllers measures predicate = case predicate of
  Filter.HeldByBound holder slot -> maybe predicate (Filter.HeldByPlayer holder) (Map.lookup slot players)
  Filter.OfBoundPlayer slot -> maybe predicate Filter.OfSpecificPlayer (Map.lookup slot players)
  -- The objects the slot holds, named outright, so a class stored past the
  -- resolution still knows them: Oracle en-Vec's "other creatures can't
  -- attack". Left standing where the map does not bind the slot.
  Filter.IsBound slot -> maybe predicate (Filter.Or . fmap Filter.IsObject . Set.toList) (Map.lookup slot objects)
  -- CR 608.2h: the players standing in the relation to the controllers the
  -- slot's objects had as the resolution read them, named outright for
  -- IsBound's reason -- Mark for Death's "other creatures that player
  -- controls". Left standing where the map has no key, which is CR 601.2c's
  -- offer before the sibling target is chosen. A host hop is left standing
  -- too: the host is read live as the ability resolves.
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
-- resolution keeps what was chosen as it resolved (Skrelv, Defector Mite;
-- Walking Desecration). The empty Or where nothing was. bakeBound's descent,
-- and its reason for not entering a keyword.
--
-- Unprinted: an anchored HasChosenColor in a stored class, which no Filter atom
-- could bake it to, a HasChosenCardType there, or a HasChosenSubtype
-- CandidateOwner; each is left reading the source.
bakeChosen :: Context -> Filter.Filter Keyword.Type.Keyword -> Filter.Filter Keyword.Type.Keyword
bakeChosen context predicate = case predicate of
  Filter.HasChosenColor Nothing -> Filter.Or (fmap Filter.HasColor (Set.toList (sourceChosenColors context)))
  Filter.HasChosenSubtype ChoiceReading.CandidateOwner -> predicate
  Filter.HasChosenSubtype reading -> Filter.Or (fmap Filter.HasSubtype (foldMap (ChoiceOrdinal.chosenBy reading (const False)) (sourceChosenSubtype context)))
  _ -> Identity.runIdentity (Children.filterChildren (Children.descending (Identity.Identity . bakeChosen context)) predicate)

-- CR 601.2h / 609.7b: every Shares Color SpentMana named outright as the
-- colours `spent` holds, so a shield rechecking its source after the resolution
-- that paid for it has ended still compares against that payment (Protective
-- Sphere). The empty Or where the mana was colourless. bakeBound's descent, and
-- its reason for not entering a keyword.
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
          t <- [minBound .. maxBound]
          Just (ManaType.Colored c) <- [Subtype.Engine.subtypeMana t]
          Monad.guard (Set.member c cs)
          pure (Filter.HasSubtype t)
     in maybe predicate (\cs -> Filter.And [Filter.HasCardType CardType.Land, Filter.Or (landTypes cs)]) (Map.lookup slot produced)
  _ -> Identity.runIdentity (Children.filterChildren (Children.descending (Identity.Identity . bakeProducedColors produced)) predicate)

-- The mana-value LITERALS a Filter compares against: every `n` a Measures atom
-- compares the candidate's mana value with, at any depth.
--
-- CR 601.3a's lookahead is the one caller (Parun.Engine.PlayerEffect
-- prohibitsCasting). Asking whether some choice of X could take a spell out of a
-- prohibition means asking one Filter at more than one mana value, and this is
-- what BOUNDS that search: a literal comparison and MeasureParity are the
-- whole of the mana-value vocabulary a filter in this POSITION may use, so above
-- every literal returned here the only distinction a Filter can still draw is
-- parity, and a sample running two past the greatest literal has already seen
-- every verdict the Filter can give. A comparison against any other operand reads
-- a mana value too, and the position is why none widens the sample -- see the
-- Measures arm below.
--
-- Exhaustive rather than a catch-all, for a sharp reason: an atom reading the
-- mana value some other way -- a multiple-of-three test -- would break that
-- argument, so it must break this build instead of silently narrowing the
-- search.
--
-- Polymorphic in the keyword, since no arm reads one.
-- Exhaustive, not over Parun.Engine.Children: a classification, every atom judged by someone reading it.
manaValueThresholds :: Filter.Filter keyword -> [Integer]
manaValueThresholds predicate = case predicate of
  -- A literal against the candidate's mana value, whichever way it compares:
  -- above every such literal the comparison's answer is constant, so the sample
  -- has already seen it.
  Filter.Measures m -> case Measures.operand m of
    Operand.Literal n -> case Measures.measure m of
      Measure.ManaValue -> [n]
      Measure.ColorCount -> []
      Measure.CreatureTypeCount -> []
      Measure.CardTypeCount -> []
      Measure.Loyalty -> []
      Measure.UnlockedDoors -> []
      Measure.LockedDoors -> []
      Measure.ModesChosen -> []
      Measure.TargetCount -> []
      Measure.ActivatedAbilityCount -> []
      Measure.TotalKeywordValue _ -> []
      Measure.CastOrdinal -> []
      -- Reads power or toughness against the literal, so it bounds nothing.
      Measure.Power -> []
      Measure.Toughness -> []
      Measure.TotalPowerAndToughness -> []
      Measure.BasePower -> []
      Measure.BaseToughness -> []
    -- No literal to report, whatever the measure -- and an Own ManaValue
    -- operand reads the candidate's mana value from the other side. Position is
    -- what keeps the caller's argument whole: CR 601.3a's lookahead reads a
    -- player ability's prohibition filter
    -- (Parun.Engine.PlayerEffect.prohibitsCasting), and
    -- Parun.FilterPositionLintSpec's "CR 601.3a no player effect compares a mana
    -- value against anything but a literal" keeps every read of the candidate's
    -- mana value through any other operand, on either side, out of that position,
    -- but for the shapes it exempts as needing no threshold.
    Operand.OfSource _ -> []
    Operand.OfSourceCounters _ -> []
    Operand.Own _ -> []
    Operand.OfBound _ -> []
    Operand.AmountInSlot _ -> []
    Operand.EnclosingAmount -> []
    Operand.OfEachOtherCandidate _ -> []
    Operand.Yours _ -> []
    Operand.ChosenNumber -> []
  Filter.And fs -> Foldable.concatMap manaValueThresholds fs
  Filter.Or fs -> Foldable.concatMap manaValueThresholds fs
  Filter.Not f -> manaValueThresholds f
  Filter.Unwritten f -> manaValueThresholds f
  -- Descended into, which OVER-reports: the literals inside bound the mana value
  -- of the permanents being counted, never the candidate's own. Reporting them
  -- only widens CR 601.3a's sample, and the alternative -- an empty list -- would
  -- have to argue that no nested atom can ever matter, which is a claim about the
  -- inner filter rather than about this atom.
  Filter.Controls _ f -> manaValueThresholds f
  -- Compares its measure against NO literal, so it bounds nothing: a mana
  -- value's parity is what the sample's two-past-the-greatest tail is for.
  Filter.MeasureParity {} -> []
  Filter.ManaCostRepeatsSymbol -> []
  Filter.ManaCostHasSymbol _ -> []
  Filter.HasManaCost _ -> []
  Filter.HasCardType _ -> []
  Filter.HasSupertype _ -> []
  Filter.HasColor _ -> []
  Filter.Shares _ anchor -> foldMap manaValueThresholds (anchorFilter anchor)
  Filter.HasSubtype _ -> []
  Filter.ProducesColorOf _ -> []
  Filter.CouldProduceTypeOf _ -> []
  Filter.HasName _ -> []
  Filter.NameWordsAtLeast _ -> []
  Filter.HasNameOriginallyPrintedIn _ -> []
  Filter.HasKeyword _ -> []
  Filter.HasKeywordFamily _ -> []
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
  -- Descended into for AttachedTo's reason: the nest is a description of another
  -- object and may carry a mana-value bound of its own.
  Filter.TargetsOnlyOne f -> manaValueThresholds f
  Filter.TargetsMatching f -> manaValueThresholds f
  Filter.TargetedBy f -> manaValueThresholds f
  Filter.WouldDestroy f -> manaValueThresholds f
  Filter.TargetsPlayer _ -> []
  Filter.IsBound _ -> []
  Filter.IsTarget -> []
  Filter.CouldBeTargetedBy _ -> []
  Filter.ControllerRelatesToBound {} -> []
  Filter.HasChosenName {} -> []
  Filter.HasChosenColor anchor -> foldMap manaValueThresholds (anchorFilter =<< anchor)
  Filter.Noted _ -> []
  Filter.HasChosenSubtype _ -> []
  Filter.HasChosenCardType _ -> []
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
  -- The margin bounds a COUNT OF CARDS in a zone, not a mana value; only the
  -- nest can hold a threshold, Controls' descent.
  Filter.CardsInZone _ _ f -> manaValueThresholds f
  Filter.HasLife _ -> []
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
  Filter.TappedToPaySourceThisTurn _ -> []
  Filter.ControlledSinceTurnBegan -> []
  Filter.AttackedInControllersLastTurn -> []
  -- Descended into, which OVER-reports for Controls' reason: the
  -- literals inside bound the HOST's mana value and never the candidate's. Only
  -- widening CR 601.3a's sample is the safe direction.
  Filter.AttachedTo f -> manaValueThresholds f
  Filter.BeforeMove f -> manaValueThresholds f
  -- Descended into, and OVER-reporting for the atom above's reason: the literals
  -- inside bound the represented CARD's mana value and never the candidate's.
  -- Only widening CR 601.3a's sample is the safe direction.
  Filter.RepresentedByCard f -> manaValueThresholds f
  -- Descended into, and OVER-reporting for the atom above's reason: the literals
  -- inside bound an ATTACHER's mana value and never the candidate's. Only
  -- widening CR 601.3a's sample is the safe direction.
  Filter.HasAttached f -> manaValueThresholds f
  Filter.IsAttachedTo anchor -> foldMap manaValueThresholds (anchorFilter anchor)
  Filter.IsEvaluated -> []
  Filter.IsHostOfSource -> []
  Filter.EnteredWithSource -> []
  Filter.CounterLinkedToSource _ -> []
  Filter.AttachedNoLaterThanSource -> []
  Filter.CanHostSubject -> []
  Filter.CanAttachToSubject -> []
  Filter.CanEnterBattlefield -> []
  Filter.HostOfSubjectHasCardType _ -> []
  Filter.IsCommander -> []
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
  Filter.IsRingBearer -> []
  Filter.IsPaired -> []
  Filter.IsPairedWith anchor -> foldMap manaValueThresholds (anchorFilter anchor)
  Filter.IsBlockPartnerOf anchor _ -> foldMap manaValueThresholds (anchorFilter anchor)
  Filter.BandmateOfSource -> []
  Filter.HasDesignation _ -> []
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
  Filter.HasInsetFrame _ -> []

-- CR 701.23b vs CR 701.23d: does this predicate state a QUALITY? A search whose
-- filter states one may find fewer cards than it asks for, or none, even when the
-- zone holds them (701.23b); a search "simply for a quantity of cards" -- "a
-- card", which is the whole of Extract's filter -- must find that many if the
-- zone can supply them (701.23d). Parun.Engine.Resolve's Search arm is one
-- caller, and there the answer is the difference between an answer of "nothing"
-- being honoured and being overridden. Parun.Engine.Cost.statesHiddenQuality is
-- the other: CR 118.8c spells "cards with a stated quality" exactly as CR
-- 701.23b does, so one predicate answers both.
--
-- Derived rather than stored on the opcode: the two are not independent -- the
-- rule reads the search's own description of what it looks for -- so a stored
-- answer to THIS question could only ever disagree with the filter it reads.
-- Search.upTo is a different question, not this one stored: the card printing
-- "up to seven cards" (Denying Wind) grants the shortfall itself, so the search
-- is optional whatever this predicate says. That flag is read beside this
-- answer, never instead of it.
--
-- A quality is stated unless the predicate is TRIVIALLY TRUE, and by the type's
-- own note `And []` is the only way to write that. Hence And joins with `any` and
-- Or with `all`: one trivially-true branch of an Or makes the whole thing
-- trivially true, while an And needs only one branch to state something. `Not`
-- and `Or []` match nothing at all, so a search through either finds nothing
-- whichever answer this gives, and True is the safe one.
--
-- Exhaustive rather than a catch-all, manaValueThresholds' posture: a new atom is
-- a stated quality, but that is a claim about the atom and should be made by
-- someone reading it rather than by a wildcard.
--
-- Polymorphic in the keyword, since no arm reads one.
-- Exhaustive, not over Parun.Engine.Children: a classification, every atom judged by someone reading it.
statesAQuality :: Filter.Filter keyword -> Bool
statesAQuality predicate = case predicate of
  Filter.And fs -> Foldable.any statesAQuality fs
  Filter.Or fs -> Foldable.all statesAQuality fs
  Filter.Not _ -> True
  Filter.Unwritten f -> statesAQuality f
  -- A quality like any other atom's, whatever the nested filter says: a search
  -- whose predicate is this one is looking for cards with a stated quality, so CR
  -- 701.23b applies and no descent could change that.
  Filter.Controls _ _ -> True
  -- A quality whatever the operand: "with mana value X or less" describes the
  -- card as much when X is computed, or is another object's, as when it is
  -- printed.
  Filter.Measures _ -> True
  Filter.MeasureParity {} -> True
  Filter.ManaCostRepeatsSymbol -> True
  Filter.ManaCostHasSymbol _ -> True
  Filter.HasManaCost _ -> True
  Filter.HasCardType _ -> True
  Filter.HasSupertype _ -> True
  Filter.HasColor _ -> True
  Filter.Shares _ _ -> True
  Filter.HasSubtype _ -> True
  Filter.ProducesColorOf _ -> True
  Filter.CouldProduceTypeOf _ -> True
  -- CR 701.23b's "stated quality" at its sharpest -- a named card is the most
  -- specific description a search can give -- so the searcher may decline to
  -- find one that is there, and CR 701.23d's "must find" does not apply.
  Filter.HasName _ -> True
  Filter.NameWordsAtLeast _ -> True
  -- CR 701.23b for HasName's reason: "with a name originally printed in the
  -- Arabian Nights expansion" states a quality as squarely as one name does.
  Filter.HasNameOriginallyPrintedIn _ -> True
  Filter.HasKeyword _ -> True
  Filter.HasKeywordFamily _ -> True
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
  -- CR 701.23b for IsSource's reason, and unreachable from a search besides: a
  -- card in a library targets nothing.
  Filter.TargetsSource -> True
  Filter.TargetsOnlyOne _ -> True
  Filter.TargetsMatching _ -> True
  Filter.TargetedBy _ -> True
  Filter.WouldDestroy _ -> True
  Filter.TargetsPlayer _ -> True
  Filter.IsBound _ -> True
  Filter.IsTarget -> True
  Filter.CouldBeTargetedBy _ -> True
  Filter.ControllerRelatesToBound {} -> True
  -- CR 701.23b's "stated quality" for HasName's reason, one indirection along: the
  -- description is a card name whichever way the name was arrived at, so a search
  -- whose filter is this one may decline to find what it can see.
  Filter.HasChosenName {} -> True
  -- CR 701.23b's "stated quality" for HasColor's reason, one indirection along:
  -- the description is a colour whichever way the colour was arrived at.
  Filter.HasChosenColor _ -> True
  Filter.Noted _ -> True
  -- The arm above one characteristic over: a subtype is a stated quality whichever
  -- way the card arrived at it.
  Filter.HasChosenSubtype _ -> True
  -- And a card type, one characteristic further.
  Filter.HasChosenCardType _ -> True
  -- IsObject's posture: the candidate is named by identity.
  Filter.IsExiledWithSource _ -> True
  Filter.IsLastExiledWithSource -> True
  Filter.IsChosenObject -> True
  -- CR 701.23b's "stated quality" too, and rule 702.16k's own "regardless of
  -- that object's characteristic values" is not a counter-argument: the rule
  -- excuses the PROTECTION from reading characteristics, where this predicate
  -- asks whether a search's description is trivially true, and "a card that
  -- player owns" is not.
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
  Filter.TappedToPaySourceThisTurn _ -> True
  Filter.ControlledSinceTurnBegan -> True
  Filter.AttackedInControllersLastTurn -> True
  -- True whatever the nest says, for Controls' reason: "attached to
  -- something" is itself a stated quality under CR 701.23b, so even the trivial
  -- nest `And []` leaves this atom stating one and no descent could change it.
  Filter.AttachedTo _ -> True
  -- True whatever the nest says, for the atom above's reason: what a card was
  -- before it moved is a stated quality under CR 701.23b.
  Filter.BeforeMove _ -> True
  -- True whatever the nest says, for the atom above's reason: CR 303.4b's
  -- "enchanted" is a stated quality under CR 701.23b, and the trivial nest states
  -- one too ("has something attached to it").
  Filter.HasAttached _ -> True
  Filter.IsAttachedTo _ -> True
  Filter.IsEvaluated -> True
  Filter.IsHostOfSource -> True
  Filter.EnteredWithSource -> True
  Filter.CounterLinkedToSource _ -> True
  Filter.AttachedNoLaterThanSource -> True
  Filter.CanHostSubject -> True
  Filter.CanAttachToSubject -> True
  Filter.CanEnterBattlefield -> True
  -- True for the two atoms above's reason and not because it describes the
  -- candidate: it does not, and what CR 701.23b asks is only whether the
  -- predicate is trivially true, which no atom is. Unreachable from a search
  -- either way, the lint keeping this one at an attach's destination.
  Filter.HostOfSubjectHasCardType _ -> True
  Filter.IsCommander -> True
  Filter.IsToken -> True
  Filter.IsCard -> True
  Filter.IsActivatedAbility _ -> True
  Filter.IsAbility -> True
  Filter.IsEmblem -> True
  -- True whatever the nest says, RepresentedByCard's reason one arm down.
  Filter.FromSource _ -> True
  Filter.IsTapped -> True
  Filter.IsFaceDown -> True
  -- True whatever the nest says, AttachedTo's reason: "is represented by a card"
  -- is itself a stated quality under CR 701.23b, and the trivial nest states it.
  Filter.RepresentedByCard _ -> True
  Filter.IsExiledFaceDown -> True
  Filter.HasExileMark _ -> True
  Filter.Transformed -> True
  Filter.IsDoubleFaced -> True
  Filter.IsRingBearer -> True
  Filter.IsPaired -> True
  Filter.IsPairedWith _ -> True
  Filter.IsBlockPartnerOf _ _ -> True
  Filter.BandmateOfSource -> True
  Filter.HasDesignation _ -> True
  Filter.HasCounters {} -> True
  Filter.HasCountersOfAnyKind -> True
  Filter.HasSticker _ -> True
  Filter.Stickered -> True
  Filter.HasActivatedAbility _ _ -> True
  Filter.HasAbility _ -> True
  -- CR 400.1 states a quality like any other atom here: a search whose predicate
  -- names a zone is looking for cards with a stated quality, so CR 701.23b's
  -- shortfall applies rather than CR 701.23d's "must find".
  Filter.IsInZone _ -> True
  -- CR 601.2a states a quality exactly as the zone atom above does, so CR
  -- 701.23b's shortfall applies rather than CR 701.23d's "must find". Unreachable
  -- from a search in practice -- a card sitting in a library was never cast -- and
  -- stated rather than left to a wildcard because there is no wildcard here.
  Filter.WasCastFrom _ -> True
  -- CR 601.2h states a quality exactly as the two atoms above do, and is
  -- unreachable from a search for their reason: a card sitting in a library was
  -- never paid for.
  Filter.TagWasSpent _ -> True
  Filter.Paid _ -> True
  Filter.EnteredUsing _ -> True
  Filter.IsPrototyped -> True
  Filter.IsPreparedSpell -> True
  Filter.IsModal -> True
  Filter.HasInsetFrame _ -> True

-- Does the Filter compare a candidate against anything Context holds about
-- the SOURCE that a printed face can be told apart by -- its projected power,
-- toughness, mana value, colours or names, or a value it chose -- so that
-- matching it under two different sources may admit different candidates?
-- Parun.Engine.Replacement.readsSource's question for a draw-replacing wish (CR
-- 616.1), whose filter Parun.Engine.Event.Outside.eligible matches under
-- Parun.Engine.Projection.sourceContext. The other source atoms read the
-- candidate's identity, owner or host, which a card outside the game lacks.
--
-- Every nest is descended into, since `matches` judges a nest in the same
-- Context; statesAQuality's exhaustive posture, for its reason.
-- Exhaustive, not over Parun.Engine.Children: a classification, every atom judged by someone reading it.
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
  Filter.HasManaCost _ -> False
  Filter.HasCardType _ -> False
  Filter.HasSupertype _ -> False
  Filter.HasColor _ -> False
  -- The SOURCE's colours and names, which a printed face carries; not an owner,
  -- which a card outside the game lacks, nor a sector, which CR 702.158b gives
  -- only a permanent, nor what it is attacking, nor anything another anchor names.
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
      Trait.ManaValue -> False
      Trait.Attacked -> False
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
  -- countsAsNamedFor), and a wish's candidates are outside the game.
  Filter.HasName _ -> False
  Filter.NameWordsAtLeast _ -> False
  Filter.HasNameOriginallyPrintedIn _ -> False
  -- A keyword's own Filter is compared, never matched (statesAQuality's
  -- HasKeyword arm), so nothing inside it reads the context.
  Filter.HasKeyword _ -> False
  Filter.HasKeywordFamily _ -> False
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
  Filter.IsTarget -> False
  Filter.CouldBeTargetedBy _ -> False
  Filter.ControllerRelatesToBound {} -> False
  Filter.HasChosenName {} -> True
  Filter.HasChosenColor _ -> True
  Filter.HasChosenSubtype _ -> True
  Filter.HasChosenCardType _ -> True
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
  Filter.TappedToPaySourceThisTurn _ -> False
  Filter.ControlledSinceTurnBegan -> False
  Filter.AttackedInControllersLastTurn -> False
  Filter.AttachedTo f -> readsSourceValues f
  Filter.BeforeMove f -> readsSourceValues f
  Filter.HasAttached f -> readsSourceValues f
  Filter.IsAttachedTo anchor -> Foldable.any readsSourceValues (anchorFilter anchor)
  Filter.IsEvaluated -> False
  Filter.IsHostOfSource -> False
  Filter.EnteredWithSource -> False
  Filter.CounterLinkedToSource _ -> False
  Filter.AttachedNoLaterThanSource -> False
  Filter.CanHostSubject -> False
  Filter.CanAttachToSubject -> False
  Filter.CanEnterBattlefield -> False
  Filter.HostOfSubjectHasCardType _ -> False
  Filter.IsCommander -> False
  Filter.IsToken -> False
  Filter.IsCard -> False
  Filter.IsActivatedAbility _ -> False
  Filter.IsAbility -> False
  Filter.IsEmblem -> False
  Filter.FromSource f -> readsSourceValues f
  Filter.IsTapped -> False
  Filter.IsFaceDown -> False
  Filter.RepresentedByCard f -> readsSourceValues f
  Filter.IsExiledFaceDown -> False
  Filter.HasExileMark _ -> False
  Filter.Transformed -> False
  Filter.IsDoubleFaced -> False
  Filter.IsRingBearer -> False
  Filter.IsPaired -> False
  Filter.IsPairedWith anchor -> Foldable.any readsSourceValues (anchorFilter anchor)
  Filter.IsBlockPartnerOf anchor _ -> Foldable.any readsSourceValues (anchorFilter anchor)
  Filter.BandmateOfSource -> False
  Filter.HasDesignation _ -> False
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
  Filter.HasInsetFrame _ -> False

-- CR 800.4i: does this player Filter ask what HAPPENED to a candidate earlier
-- this turn, so that a count of the players it admits
-- (Parun.Engine.Count.evaluate's Scope.OverPlayers arm) still finds a player
-- who has since left the game? Teysa, Opulent Oligarch's ruling counts an
-- opponent who lost life and then lost the game; the departure/cr-800-4i
-- Teysa scenario proves it. Parun.Engine.Quantity.talliesWhatHappened is the
-- per-player quantity's twin.
--
-- A compound answers False, a REGRESSION FENCE: no card counts players through
-- one holding an atom that answers True, and whether a departed player answers
-- its other parts is per part.
-- Exhaustive, not over Parun.Engine.Children: a classification, every atom judged by someone reading it.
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
  Filter.HasManaCost {} -> False
  Filter.HasCardType {} -> False
  Filter.HasSupertype {} -> False
  Filter.HasColor {} -> False
  Filter.Shares {} -> False
  Filter.HasSubtype {} -> False
  Filter.ProducesColorOf {} -> False
  Filter.CouldProduceTypeOf {} -> False
  Filter.HasName {} -> False
  Filter.NameWordsAtLeast {} -> False
  Filter.HasNameOriginallyPrintedIn {} -> False
  Filter.HasKeyword {} -> False
  Filter.HasKeywordFamily {} -> False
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
  Filter.IsTarget {} -> False
  Filter.CouldBeTargetedBy {} -> False
  Filter.ControllerRelatesToBound {} -> False
  Filter.HasChosenName {} -> False
  Filter.HasChosenColor {} -> False
  Filter.HasChosenSubtype {} -> False
  Filter.HasChosenCardType {} -> False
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
  -- Tymna the Weaver's ruling counts a player dealt combat damage who then
  -- lost the game; the departure/cr-800-4i Blitzball scenario proves it.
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
  Filter.EnteredWithSource {} -> False
  Filter.CounterLinkedToSource {} -> False
  Filter.AttachedNoLaterThanSource {} -> False
  Filter.CanHostSubject {} -> False
  Filter.CanAttachToSubject {} -> False
  Filter.CanEnterBattlefield {} -> False
  Filter.HostOfSubjectHasCardType {} -> False
  Filter.IsCommander {} -> False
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
  Filter.IsRingBearer {} -> False
  Filter.IsPaired {} -> False
  Filter.IsPairedWith {} -> False
  Filter.IsBlockPartnerOf {} -> False
  Filter.BandmateOfSource -> False
  Filter.HasDesignation {} -> False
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
  Filter.HasInsetFrame {} -> False

-- Does the operand read a value of the source the Context carries?
-- readsSourceValues' answer for an atom comparing against one.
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

-- The numbers a target slot's Filter compares against `operand` (its computed
-- bound, Operand.EnclosingAmount, or CR 601.2b's X, Operand.AmountInSlot), each
-- as its reader off a candidate's view, for Parun.Engine.Activatable.boundXs: a
-- Measures atom's measure and a HasCounters atom's count of its kind.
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

-- The values a view holds of a Trait: two views share it iff these meet. A
-- subtype outside the trait's family is none of its values (CR 205.3i / 205.3m).
traitValues :: Trait.Trait -> View -> Set.Set DifferingValue.DifferingValue
traitValues trait view = case trait of
  Trait.Color -> Set.map DifferingValue.MkColor (colors view)
  Trait.Name -> Set.map DifferingValue.MkName (names view)
  Trait.Owner -> foldMap (Set.singleton . DifferingValue.MkPlayer) (owner view)
  Trait.Controller -> foldMap (Set.singleton . DifferingValue.MkPlayer) (controller view)
  Trait.Sector -> Set.map DifferingValue.MkDesignation (Sector.sectorsIn (designations view))
  Trait.CreatureType -> Set.map DifferingValue.MkSubtype (Set.filter Subtype.Engine.isCreatureType (subtypes view))
  Trait.LandType -> Set.map DifferingValue.MkSubtype (Set.filter Subtype.Engine.isLandType (subtypes view))
  Trait.CardType among -> Set.map DifferingValue.MkCardType (cardTypesAmong among view)
  Trait.CardTypeSet -> if Set.null (cardTypes view) then Set.empty else Set.singleton (DifferingValue.MkCardTypeSet (cardTypes view))
  Trait.ManaValue -> foldMap (Set.singleton . DifferingValue.MkNumber) (manaValue view)
  Trait.Attacked -> Set.map DifferingValue.MkAttackTarget (attackTargets view)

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
