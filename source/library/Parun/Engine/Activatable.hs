{-# LANGUAGE Safe #-}

module Parun.Engine.Activatable where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.AbilityZone as AbilityZone
import qualified Parun.Engine.ActivationProhibition as ActivationProhibition
import qualified Parun.Engine.ActivationRestriction as ActivationRestriction
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.CostAmount as CostAmount.Engine
import qualified Parun.Engine.Detain as Detain
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Loyalty as Loyalty
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.QuantitySlot as QuantitySlot
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.SplitSecond as SplitSecond
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.TokenMaking as TokenMaking
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Engine.Visibility as Visibility
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityFacts as AbilityFacts
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAdjustments as CostAdjustments
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LoyaltyClause as LoyaltyClause
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PastActivation as PastActivation
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.Visibility as Visibility.Type
import qualified Parun.Types.Zone as Zone

-- The abilities to consider activating, by the zone the object is in
-- (abilitiesForGiven's arms). Flashback and its like are casting permissions
-- (CR 702.34a), so they reach Parun.Engine.Cast.
--
-- This gates activation and not existence (CR 702.29b, 702.77b): an effect
-- depending on objects having activated abilities reads
-- Parun.Engine.Projection.abilitiesGiven instead.
--
-- This wrapper projects for itself; an enumeration goes through
-- abilitiesForGiven.
abilitiesFor :: ObjectId.ObjectId -> GameState.GameState -> [ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)]
abilitiesFor = abilitiesForGiven Map.empty Map.empty

-- `pcs` is the board projected once, and `offBoard` the Snapshot.offBoard map
-- of the same state for an object in a hand, a graveyard or the command zone,
-- so nothing here re-derives a projection per object. An object either map
-- lacks is projected afresh.
abilitiesForGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)]
abilitiesForGiven pcs offBoard oid gs =
  let -- One projection for both halves of an off-battlefield arm.
      offProjected = Projection.projectEachGiven offBoard oid gs
      -- None for an object with no card behind it -- a token, an ability.
      cardKeywords
        | Maybe.isJust (Game.faceOf oid gs) = Map.keysSet (PC.keywords offProjected)
        | otherwise = Set.empty
   in case fmap Object.zone (Game.lookupObject oid gs) of
        -- CR 113.6m. Only this filter stops Reassembling Skeleton's return from
        -- the graveyard, whose cost is payable on the battlefield, from being
        -- offered there.
        --
        -- The delayed map is the projection's too (CR 707.2), so a copy reads
        -- the text it copied. A granted ability's arm carries its delayed
        -- ability (Parun.AbilitySlotLintSpec's "every arm inside a quoted
        -- ability carries its delayed ability"), so the host's map never has to
        -- hold the grantor's text; a lending card's is filed in it under that
        -- card's name (Binding.delayedAsRead).
        Just Zone.Battlefield -> filter (AbilityZone.functionsIn Zone.Battlefield (PC.delayedAbilities (Projection.projectGiven pcs oid gs)) Zone.Battlefield) (Projection.abilitiesGiven pcs oid gs)
        -- CR 113.6j: the minted abilities, plus the authored ones that name the
        -- hand. handAbilitiesOf reads keywords and zoneAbilitiesOf reads
        -- PC.activatedAbilities, so nothing is offered twice.
        --
        -- The keywords are the projection's (CR 613.1f names no zone), so a
        -- copy offers the ones it copied (CR 707.2) and a granted one is
        -- offered (data/scenarios/activate's
        -- cr-613-1f-tectonic-reformations-granted-cycling-*).
        Just Zone.Hand -> Keyword.handAbilitiesOf cardKeywords <> zoneAbilitiesOf offProjected Zone.Hand oid gs
        -- Each minted ability states its zone (CR 113.6b), enforced one of two
        -- ways: unearth's cost is payable anywhere, so it leans on its return's
        -- MoveToZone.origin (CR 113.6m, AbilityZone.zonesFunctionedIn), while
        -- the costs of CR 702.128a and 702.129a exile the card from a graveyard
        -- and are payable only there. The keywords are the projection's:
        -- data/scenarios/copy's "CR 707.2 a graveyard card offers the embalm of
        -- what it is a copy of" proves it.
        Just Zone.Graveyard -> Keyword.graveyardAbilitiesOf cardKeywords <> Keyword.buriedAbilitiesOf (PC.keywords offProjected) <> zoneAbilitiesOf offProjected Zone.Graveyard oid gs
        -- CR 114.4 and 902.7. zoneAbilitiesOf narrows to the objects CR 113.6p
        -- names, so a commander or a dungeon card sharing this zone offers only
        -- a row that states it (CR 113.6b).
        --
        -- The minted half is CR 702.49d's commander ninjutsu
        -- (Parun.CommanderSpec's "plain ninjutsu is not offered from the
        -- command zone, where commander ninjutsu is") and CR 901.7's, a face-up
        -- plane card's keywords minting here what a permanent's do on the
        -- battlefield (data/scenarios/planechase's "Mysterious Planet is
        -- stationed from the command zone").
        Just Zone.Command ->
          (Monad.guard (Vanguard.functionsFromCommandZone oid gs) *> Keyword.battlefieldAbilitiesOf (PC.keywords offProjected))
            <> Keyword.commandZoneAbilitiesOf cardKeywords
            <> zoneAbilitiesOf offProjected Zone.Command oid gs
        -- CR 113.6b: only a row stating exile functions here, rule 702 minting
        -- no exile ability. The scenario
        -- q-stacking-the-deck-grants-its-exiled-card-* proves it.
        Just Zone.Exile -> zoneAbilitiesOf offProjected Zone.Exile oid gs
        -- CR 113.6b: only a row stating the stack functions here, so a spell's
        -- own (data/scenarios/lightning-storm's "an opponent discards a land to
        -- pump Lightning Storm"). An ability on the stack has no card, so
        -- zoneAbilitiesOf offers it none.
        Just Zone.Stack -> zoneAbilitiesOf offProjected Zone.Stack oid gs
        -- CR 113.6b: only a row stating the library functions here (1996 World
        -- Champion), and library ninjutsu, which activationSources leaves to
        -- whileSearching.
        Just Zone.Library -> Keyword.libraryAbilitiesOf cardKeywords <> zoneAbilitiesOf offProjected Zone.Library oid gs
        _ -> []

-- CR 113.6j, 113.6m, 702.178b: the AUTHORED abilities a card outside the
-- battlefield offers from `zone`. Where one functions is DERIVED from the
-- ability (AbilityZone.zonesFunctionedIn), never declared by the card.
--
-- CR 702.178b is the reason the CONDITION is re-asked here: Loxodon Surveyor's
-- ability is granted by a max speed ability (CR 702.178a, spelled as
-- ActivatedAbility.condition) and states the graveyard, so the GRANT functions
-- there too.
--
-- The abilities are the PROJECTION's (CR 613.1f and CR 707.2 name no zone),
-- and the delayed map is the same projection's. data/scenarios/copy's "CR 707.2
-- a graveyard card offers the authored abilities of what it is" proves it.
--
-- The condition's perspective is activatorOf's: the OWNER of a card off the
-- battlefield (the Max Speed glossary entry, CR 108.4 giving it no controller),
-- but for a face-up plane card's planar controller (CR 901.6) and a spell's
-- controller. Its VIEW is Projection.fullView: nothing here is inside the layer
-- fold, so there is no circularity to bound against.
zoneAbilitiesOf :: PC.ProjectedCharacteristics -> Zone.Zone -> ObjectId.ObjectId -> GameState.GameState -> [ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)]
zoneAbilitiesOf projected zone oid gs = case (Game.faceOf oid gs, Game.lookupObject oid gs) of
  (Just _, Just _) ->
    let delayed = PC.delayedAbilities projected
        -- CR 113.6p reads the object rather than the ability: a row stating no
        -- zone functions in the command zone on an emblem (CR 114.4), a face-up
        -- vanguard card (CR 902.7) or a conspiracy (CR 315.5), and on the
        -- battlefield (CR 113.6) for a commander's or a dungeon card's.
        functionsHere = AbilityZone.functionsIn (Vanguard.homeZoneOf oid gs) delayed zone
        granted ability = case ActivatedAbility.condition ability of
          Nothing -> True
          Just cond -> Condition.holds (Projection.fullView gs) (Projection.sourceContext gs (activatorOf oid gs) oid) gs oid cond
     in filter (\ability -> functionsHere ability && granted ability) (PC.activatedAbilities projected)
  _ -> []

-- CR 602.2's default activator: an object's controller, or its owner if it has
-- no controller (CR 108.4). The default only: an ability's own "unless the
-- object specifically says otherwise" is mayActivateGiven's.
--
-- Nothing for every other zone, matching abilitiesFor's silence there.
activatorOf :: ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
activatorOf oid gs = activatorOfGiven (Projection.controlGrants gs) oid gs

-- activatorOf with the control-grant list PRECOMPUTED, so an enumeration over
-- every permanent walks the battlefield for control-granting statics once.
activatorOfGiven :: [Projection.ControlGrant] -> ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
activatorOfGiven grants oid gs = case Game.lookupObject oid gs of
  Nothing -> Nothing
  Just obj -> case Object.zone obj of
    Zone.Battlefield -> Projection.controllerOfGiven grants oid gs
    Zone.Hand -> Just (Object.owner obj)
    Zone.Graveyard -> Just (Object.owner obj)
    -- The planar controller of a face-up plane card (CR 901.6), and otherwise
    -- the owner (CR 902.6, 114.2, 108.4a).
    Zone.Command -> Just (Plane.commandControllerOf oid obj gs)
    -- CR 108.4a: an exiled card has no controller, so its owner.
    Zone.Exile -> Just (Object.owner obj)
    Zone.Library -> Just (Object.owner obj)
    -- CR 112.2 through CR 108.4: a spell's controller.
    Zone.Stack -> Projection.controllerOfGiven grants oid gs
    _ -> Nothing

-- CR 602.2's whole permission conjunct: its default, and the exception CR
-- 602.1b lets an ability write (Players.activatorPermits). A printed "any
-- player" or "owner" widens who and never the zone, activatorOfGiven answering
-- Nothing where abilities are not read at all. CR 800.4 takes a departed player
-- out of "any player", hence `stillPlaying`.
--
-- `effects` is `pid`'s PlayerEffect.applying list: a permanent one of its rows
-- lets them activate as though they controlled it (The Fearsome Flock) is
-- usually theirs to activate, beside whoever controls it.
mayActivateGiven :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> [Projection.ControlGrant] -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> Bool
mayActivateGiven effects grants pid srcId ability gs = case activatorOfGiven grants srcId gs of
  Nothing -> False
  Just usual ->
    let permits as = Players.activatorPermits (\x -> Projection.controllerOf x gs) (ActivatedAbility.activator ability) as srcId pid gs
     in (permits usual || (ActivatedAbility.activator ability == Activator.Related PlayerRelation.You && PlayerEffect.activationGrants effects gs srcId)) && Foldable.elem pid (Game.stillPlaying gs)

-- The objects whose activated abilities `pid` may be offered: what this player
-- controls, plus their own hand, graveyard, command zone and exiled cards (CR
-- 400.3, 108.4a, 902.6, 114.2) and a card in their library printed with an
-- ability functioning there (CR 113.6b), plus a permanent someone else controls
-- whose ability says this player may activate it (CR 602.1b) or that an effect
-- lets them activate as though they controlled it, plus a spell on
-- the stack, whoever controls it, with an ability functioning there that this
-- player may activate (CR 113.6b; Lightning Storm).
--
-- Unprinted: "any player may activate" on a card in a hand, graveyard, command
-- zone or exile. mayActivateGiven would permit another player's,
-- activatorOfGiven answering the owner there, and only this enumeration's zone
-- scoping keeps it out. On the battlefield the two agree, so
-- Parun.ActivateSpec's Withered Wretch negative goes red only when both are
-- neutralized.
activationSources :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
activationSources pid gs = activationSourcesGiven (PlayerEffect.applying pid gs) (Projection.controlGrants gs) Map.empty pid gs

activationSourcesGiven :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> [Projection.ControlGrant] -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
activationSourcesGiven effects grants pcs pid gs =
  let own = Projection.controlsGiven grants pid gs
      mine = Set.fromList own
      granted = PlayerEffect.activationGrants effects gs
      openToThem oid ability = (ActivatedAbility.activator ability /= Activator.Related PlayerRelation.You || granted oid) && mayActivateGiven effects grants pid oid ability gs
      others = filter (\oid -> not (Set.member oid mine) && Foldable.any (openToThem oid) (abilitiesForGiven pcs Map.empty oid gs)) (Set.toList (GameState.battlefield gs))
      spells = filter (\oid -> Foldable.any (\ability -> mayActivateGiven effects grants pid oid ability gs) (abilitiesForGiven pcs Map.empty oid gs)) (TurnRegisters.stack (GameState.turn gs))
      -- Read off the printed face, so no library is projected card by card. An
      -- ability functioning elsewhere too is offered from the library only on a
      -- card the player sees, or the offer would tell them where it is
      -- (docs/decisions/when-a-card-in-a-library-may-be-activated-from-anywhere.md).
      statesLibrary oid = case Game.faceOf oid gs of
        Nothing -> False
        Just face -> Foldable.any (offersFromLibrary oid . AbilityZone.zonesFunctionedIn (Face.delayedAbilities face)) (Face.activatedAbilities face)
      offersFromLibrary oid zones = case fmap Set.toList zones of
        Just [Zone.Library] -> True
        Just several -> Foldable.elem Zone.Library several && Visibility.sees (Viewpoint.Seat pid) oid gs == Visibility.Type.Visible
        Nothing -> False
   in own <> others <> Game.activationZoneMembers pid gs <> filter statesLibrary (Game.zoneMembers Zone.Library pid gs) <> spells

-- Panglacial Shinobi: the library ninjutsu abilities `pid` may activate while
-- searching their own library, by the card having each. `portion` is
-- Cast.castableWhileSearching's. Timing is waived, by the card's ruling of
-- 2024-11-08.
--
-- Unprinted: two library ninjutsu abilities on one card, whose last alone is
-- offered.
whileSearching :: Maybe (Set.Set ObjectId.ObjectId) -> PlayerId.PlayerId -> GameState.GameState -> Map.Map ObjectId.ObjectId (ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))
whileSearching portion pid gs =
  Map.fromList $ do
    oid <- filter (\oid -> maybe True (Set.member oid) portion) (Game.cardsIn Zone.Library pid gs)
    ability <- Keyword.libraryAbilitiesOf (Map.keysSet (Projection.keywordsOf oid gs))
    Monad.guard (activatable pid oid ability gs)
    pure (oid, ability)

-- CR 606.3, 306.5d: a loyalty ability's window and once-per-turn limit.
-- Vacuously true for every other ability.
--
-- Derived from the cost (CR 606.2, Parun.Engine.Loyalty.isLoyaltyCost), never
-- read off Parun.Types.ActivationRestriction. Priority is not re-checked
-- because only the priority holder is asked. The once-per-turn clause is keyed
-- on the permanent and not on the player.
--
-- "Any time you could cast an instant" (The Wandering Emperor) replaces the
-- window alone; the once-per-turn clause stands, per her ruling
-- (Parun.PlaneswalkerSpec's WanderingEmperor group).
--
-- "As though none of its loyalty abilities have been activated this turn" (The
-- Chain Veil) is one more activation per grant, each resolution counting, per
-- the Veil's rulings; the window stands. "Twice this turn rather than only
-- once" (Kaito, Dancing Shadow) raises the turn's count to that many, the
-- largest such grant winning, per Kaito's ruling; a Veil grant adds one on top
-- of it
-- (docs/decisions/whether-a-chain-veil-grant-adds-to-a-twice-each-turn-loyalty-grant.md).
-- The grant is its holder's: it ignores every earlier activation, whoever made
-- it, and only its holder's own activations beyond the turn's first spend it
-- (unspentLoyalty). The scenarios
-- the-chain-veil-each-players-grant-is-spent-by-their-own-activations,
-- comet-s-six-allows-two-more-rolls-and-no-other-loyalty-ability and
-- kaito-dancing-shadow-returns-a-damager-and-activates-twice prove the
-- per-player spending, a grant of one ability and the raised count.
loyaltyOk :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> Bool
loyaltyOk pid srcId ability gs =
  not (Loyalty.isLoyaltyCost (ActivatedAbility.cost ability))
    || let grants = PlayerEffect.loyaltyGrants pid srcId gs
           anyTime = Foldable.any (\(_, _, clause) -> clause == LoyaltyClause.Window) grants
        in (Turn.sorcerySpeedWindow pid gs || anyTime)
             && (not (loyaltyActivatedThisTurn srcId gs) || Foldable.any (covers (Just ability) . fst) (unspentLoyalty pid srcId grants gs))

-- Does a loyalty grant naming this ability, or none, cover `ability`?
covers :: Maybe (ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> Maybe AbilityName.AbilityName -> Bool
covers ability = maybe True (\named -> (ActivatedAbility.name =<< ability) == Just named)

-- CR 602.5: ActivationRestriction.riderOk over the grants reaching this
-- ability. The scenarios
-- activate/cr-602-5e-with-leonin-shikari-alice-equips-during-bob-s-turn,
-- birgi-god-of-storytelling-lets-a-creature-boast-twice-during-your-turn,
-- wonder-man-hollywood-hero-powers-up-twice-and-not-a-third-time and
-- elvish-refueler-reactivates-a-spent-exhaust-ability-on-your-turn-* prove one
-- grant each.
riderOk :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> Bool
riderOk pid srcId ability gs =
  ActivationRestriction.riderOk pid srcId (Just ability) (Keyword.restrictionsOf ability) (PlayerEffect.keywordRiderGrants (ActivatedAbility.keyword ability) pid srcId gs) gs

loyaltyActivatedThisTurn :: ObjectId.ObjectId -> GameState.GameState -> Bool
loyaltyActivatedThisTurn srcId gs =
  let loyaltyOf event = case event of
        GameEvent.AbilityActivated a -> AbilityFacts.loyalty (AbilityWasActivated.facts a) == LoyaltyKind.LoyaltyAbility && AbilityWasActivated.source a == srcId
        _ -> False
   in Foldable.any (loyaltyOf . LoggedEvent.event) (Turn.eventsThisTurn gs)

-- CR 606.3: the further activations of `srcId`'s loyalty abilities its grants
-- still allow `pid` this turn, each with the one ability it covers, if it names
-- one, and when its grant began. Each of `pid`'s activations but the
-- permanent's first this turn has spent one: one covering it that had begun by
-- then, the narrower first, since a named one is of use to no other ability.
-- Off CR 602.2's log, the event log recording no activator.
--
-- A raised count is of the whole turn's activations, so it has no beginning.
--
-- Unprinted: a grant naming one ability beside a clause other than OncePerTurn,
-- whose name goes unread here. Parun.CardSpec's "no card grants one ability
-- another clause of CR 606.3" keeps it out of card data.
unspentLoyalty :: PlayerId.PlayerId -> ObjectId.ObjectId -> [(RowSource.RowSource, Maybe AbilityName.AbilityName, LoyaltyClause.LoyaltyClause)] -> GameState.GameState -> [(Maybe AbilityName.AbilityName, Maybe EventGroup.EventGroup)]
unspentLoyalty pid srcId grants gs =
  let additional = do
        (source, named, LoyaltyClause.OncePerTurn) <- grants
        pure (named, RowSource.began source)
      times =
        Foldable.maximum
          ( 1 : do
              (_, _, LoyaltyClause.TimesEachTurn n) <- grants
              pure n
          )
      raised = replicate (Natural.toIntSaturating times - 1) (Nothing, Nothing)
      (narrow, wide) = List.partition (Maybe.isJust . fst) (additional <> raised)
      ofIt past = ObjectSnapshot.object (PastActivation.source past) == srcId && Foldable.any (Loyalty.isLoyaltyCost . ActivatedAbility.cost) (PastActivation.ability past)
      further = filter ((== pid) . PastActivation.activator) (drop 1 (filter ofIt (Foldable.toList (Turn.activationsThisTurn gs))))
      spend left past =
        let pays (named, began) = covers (PastActivation.ability past) named && maybe True (<= PastActivation.loggedAt past) began
            (before, rest) = List.break pays left
         in before <> drop 1 rest
   in Foldable.foldl' spend (narrow <> wide) further

-- CR 602.2b: the mana an activation announced for these modes may be paid with,
-- and whether it could create a token (CR 111.1).
spendableFor :: ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> Seq.Seq ModeIndex.ModeIndex -> ManaNarrowing.ManaNarrowing
spendableFor srcId ability gs modes =
  (ActivationRestriction.spendable srcId (ActivatedAbility.restrictions ability) gs)
    { ManaNarrowing.makesTokens = TokenMaking.abilityMakesTokens (PC.delayedAbilities (Projection.project srcId gs)) (Just modes) ability
    }

-- CR 602.2b's routing of an activation cost through CR 601.2b, at one X. The
-- gate (announceableGiven) and `affordableX` both ask it, so the two cannot
-- drift apart.
--
-- The X must be substituted: a ManaSymbol.Variable that reaches payment demands
-- nothing at all (Mana.waysOf). It is also passed on afterwards, since a "spend
-- only" clause confines that much of the total (Cost.confineX).
--
-- CR 601.2f's totalling is against the activation adjustments, not the spell's
-- and not Cost.total, so Thalia's tax cannot arrive here
-- (Parun.Engine.PlayerEffect.activationCostAdjustments). The additional
-- non-mana components (Brutal Suppression's "Sacrifice a land") are appended to
-- the cost before it is measured (Cost.plusComponents).
--
-- Cost.canPaySomeCompletion and not Cost.canPay: CR 601.2b's completion comes
-- before CR 601.2f's totalling, so a {2/R} totalled while still spelled {2/R}
-- would hide the generic reduction the announcement exposes.
payableCostAt :: [(Map.Map SlotName.SlotName (Natural.Type.Natural, Natural.Type.Natural), Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))] -> Natural.Type.Natural -> AbilityFacts.AbilityFacts -> ManaNarrowing.ManaNarrowing -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableCostAt aimable x facts spendable pid srcId gs =
  let board = Snapshot.whole gs
   in payableCostAtGiven aimable (Cost.supplyManaSourcesGiven board pid) board x facts spendable pid srcId

-- The same predicate on a board the caller already walked.
payableCostAtGiven :: [(Map.Map SlotName.SlotName (Natural.Type.Natural, Natural.Type.Natural), Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))] -> Mana.Sources -> Snapshot.Snapshot -> Natural.Type.Natural -> AbilityFacts.AbilityFacts -> ManaNarrowing.ManaNarrowing -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> Bool
payableCostAtGiven aimable sources board@(Snapshot.MkSnapshot {Snapshot.state = gs}) x facts spendable pid srcId cost =
  let subject = PaymentSubject.Activating srcId AbilityKind.NonManaAbility (AbilityFacts.name facts) (AbilityFacts.keyword facts) (Cost.announcing cost spendable)
      costClauses = Mana.costClausesFor ManaSpending.AsProduced (Mana.sourceClauses sources) pid subject gs
   in aimingSomewhere (Snapshot.playerRowsOf board pid) (\adjustments -> Cost.plusComponents adjustments (Cost.substituteX x cost)) aimable facts pid srcId gs (\slots adjustments -> let totalled = Cost.plusComponents adjustments (Cost.substituteX x cost) in Cost.canPaySomeCompletionGiven slots subject ManaSpending.AsProduced costClauses sources board pid srcId (fmap (fmap snd) (Cost.resolvedTotals (ManaNarrowing.onX spendable) x adjustments)) (const (Cost.statedSubstitutions (Cost.Type.components totalled) slots pid srcId gs)) totalled)

-- CR 601.2f's totalling asked before CR 601.2c's targets exist: the predicate
-- holds if some aiming this activation could still take leaves the cost payable
-- (CR 602.2). Dwarven Mauler's "equip abilities you activate that target this
-- creature" makes the two answers differ.
--
-- `aimable` is what CR 601.2c could still bind, one slot map per fillable mode
-- beside the counts each slot admits. Two searches read it.
--
-- The cost search runs where the cost's own criteria name a slot
-- (`slotReading`, Cost.readsBoundSlot), over whole announcements
-- (Target.aimingsBy): a "creature other than the target" cost measured with
-- nothing bound admits the target itself and offers an activation CR 601.2h
-- then refuses. Each slot is answered at every count its range admits
-- (Target.aimingRanges), so the empty aiming is among them only where every
-- slot may take none.
--
-- The adjustment search, for a modifier that reduces by the targets, tries each
-- candidate on its own, since handing the whole set in would let two reducers
-- wanting two different targets both apply. That is exact where some candidate
-- alone brings all the whole set does; where none does (`reductionsCombine`;
-- Wayta, Trainer Prodigy's "if it targets two creatures you control") the gate
-- takes the whole-announcement search.
-- data/scenarios/wayta-trainer-prodigy-fights-for-g-only-between-two-creatures-you-control.json
-- proves it.
--
-- The empty aiming comes first there: a player may always choose a target that
-- reduces nothing, and it is the only aiming an ability with no target slot
-- has. That rests on the empty aiming being the dearest, which a modifier that
-- increases by the targets (Kopala, Warden of Waves) breaks, so a union gather
-- whose increases differ from the blind one's also takes the whole-announcement
-- search. data/scenarios/cost's "CR 601.2f / 602.2b a Brittle Effigy whose only
-- targets are alice's Merfolk is not offered on five Plains" proves it.
--
-- The gather is monotone in the target set, so a union that adjusts nothing
-- leaves every singleton adjusting nothing too, which keeps a board without a
-- target-naming reducer at one gather and one payability search.
--
-- `slotReading` is asked of the cost with the blind gather's components added,
-- so a criterion arriving on an added component takes the cost search too.
aimingSomewhere :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> (CostAdjustments.CostAdjustments -> Cost.Type.Cost Keyword.Type.Keyword) -> [(Map.Map SlotName.SlotName (Natural.Type.Natural, Natural.Type.Natural), Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))] -> AbilityFacts.AbilityFacts -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> CostAdjustments.CostAdjustments -> Bool) -> Bool
aimingSomewhere effects costWith aimable facts pid srcId gs payable =
  -- The kind is AbilityKind.NonManaAbility throughout this module:
  -- activatableGiven refuses a mana ability, and activateAbility puts the
  -- ability on the stack (CR 605.3b).
  --
  -- CR 606.2's kind and CR 107.5's tap symbol are the caller's facts,
  -- Game.abilityFacts off the ability's printed cost and not off the cost
  -- measured, which may be an alternative one: the facts Activate pays with, so
  -- the gate and the payment total the same adjustments.
  let gather aimedAt = PlayerEffect.activationCostAdjustmentsGiven effects pid aimedAt facts srcId gs
      candidates = Set.unions (Foldable.concatMap (Map.elems . snd) aimable)
      blind = gather Set.empty
      -- The added components are the blind gather's under every aiming:
      -- Parun.Codec.CostModifier refuses a target criterion on an addition to an
      -- activation.
      slotReading = Cost.readsBoundSlot (costWith blind)
      increasesReadTargets = CostAdjustments.increases (gather candidates) /= CostAdjustments.increases blind
      -- No one target brings every reduction the candidates together do.
      reductionsCombine = Foldable.notElem (gather candidates) (blind : fmap (gather . Set.singleton) (Set.toList candidates))
      -- Targets the cost cannot tell apart are tried once (Cost.aimingSignature),
      -- no spell sentence applying to an activation.
      key = Cost.aimingKey [] pid srcId gs (costWith blind)
   in if slotReading || increasesReadTargets || reductionsCombine
        then Foldable.any (\(ranges, sets) -> Foldable.any (\aiming -> payable (Binding.withAnnouncedTargets aiming) (gather (Set.unions (Map.elems aiming)))) (Target.aimingsBy id key ranges sets)) aimable
        else
          payable Map.empty blind
            || (gather candidates /= blind && Foldable.any (payable Map.empty . gather . Set.singleton) (Set.toList candidates))

-- What a target set names, each object once however it is tagged
-- (Cost.aimedReferent). Players stay: "targeted" is as true of an ability aimed
-- at one (CR 115.1).
aimedReferents :: Set.Set Recipient.Recipient -> Set.Set Recipient.Recipient
aimedReferents = Set.map Cost.aimedReferent

-- What CR 601.2c could still bind, for a gate that has to measure the cost
-- before it asks: one slot map per selection of fillable modes (CR 700.2,
-- 700.2a, Modal.selections), each slot holding every object that selection
-- could name for it. Whole selections, because an announcement choosing two
-- modes aims across both (Parun.CostSpec's "CR 700.2 a choose-two activation is
-- priced across both modes' targets"). Built by Modal.modesTargetSlots, which
-- renames a repeated mode's slots (CR 700.2d); a union of slot maps would drop
-- a slot name two modes share.
--
-- `seed` is empty, or CR 601.2b's X alone where activatableGiven asks at an X
-- (boundReadsX): a bound reading it then narrows as at CR 601.2c.
candidateSlotsGiven :: Maybe AbilityName.AbilityName -> Target.Pools -> PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Modal.Type.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Set.Set ModeIndex.ModeIndex -> [(Map.Map SlotName.SlotName (Natural.Type.Natural, Natural.Type.Natural), Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))]
candidateSlotsGiven reader pools pid srcId seed modal fillable =
  let gs = Snapshot.state (Target.board pools)
      -- CR 601.2c's per-player copies, as the announcement will offer them. A
      -- REGRESSION FENCE: no card pairs a per-player slot with a target-reading cost.
      slotsOf chosen = Target.announcedSlots pid srcId gs (Modal.modesTargetSlots chosen modal)
      -- CR 601.2b's announcement has not been made, which is what `unannounced`
      -- says: a slot's computed bound reading the X states no bound here rather
      -- than an unmeetable one. This call under the empty seed and
      -- activateAbility's pre-X one must agree: one is the offer gate and the
      -- other is what affordableX measures the cost against.
      setsOf = Target.legalSetsGiven StackObjectKind.ActivatedAbility reader (Target.requirementsOf Map.empty modal) pools (Just pid) True seed srcId
      -- Before CR 601.2b, so a count reading the X admits every count, unless
      -- the seed carries one.
      aimableOf slots = let sets = setsOf slots in (Target.aimingRanges reader (Just pid) srcId (Binding.amountOf Binding.variableX seed) slots sets gs, fmap aimedReferents sets)
   in fmap (aimableOf . slotsOf) (Modal.selections fillable (Modal.Type.selection modal))

-- | CR 101.1 / 107.3c: the least X this ability's activator may announce --
-- its cost's printed floor (Cost.variableFloor) -- or, for an X its own text
-- defines (Cost.definedX), that X, which is then the only one. Where a choice
-- defines it (Cost.definingCandidates), or a player chosen before X
-- (ActivatedAbility.chosenPlayer) or a target (Cost.definingSlots) is read by
-- it, the least any candidate gives: CR 601.2b makes the choice as X is
-- announced, so the gate asks whether SOME choice is payable.
leastX :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility card ability -> GameState.GameState -> Natural.Type.Natural
leastX pid srcId ability gs =
  let players = case ActivatedAbility.chosenPlayer ability of
        Nothing -> [Nothing]
        Just each -> fmap (Just . (,) (PlayerSlot.slot each)) (Players.offer pid gs (PlayerSlot.players each))
      cards = case Cost.definingCandidates pid srcId ability gs of
        Just candidates@(_ : _) -> fmap Just candidates
        _ -> [Nothing]
      -- One recipient per slot X reads, from every mode's slots before any
      -- announcement.
      slots = Target.announcedSlots pid srcId gs (Modal.allTargetSlots (ActivatedAbility.modal ability))
      reading = Cost.definingSlots ability slots
      aimed
        | Set.null reading = [Map.empty]
        | otherwise = traverse (fmap Set.singleton . Set.toList) (Target.legalSets StackObjectKind.ActivatedAbility (ActivatedAbility.name ability) (Target.requirementsOf Map.empty (ActivatedAbility.modal ability)) (Just pid) True Map.empty srcId (Map.restrictKeys slots reading) gs)
   in case Maybe.catMaybes (Cost.definedX <$> players <*> cards <*> aimed <*> pure pid <*> pure srcId <*> pure ability <*> pure gs) of
        [] -> Cost.variableFloor (ActivatedAbility.cost ability)
        xs -> Foldable.minimum xs

-- CR 601.2b via 602.2b: the greatest X this player could actually pay for, or
-- Nothing where they could for any. Advisory, never a clamp (Prompt.ChooseX).
--
-- `mCeiling` is CR 101.1's, off the ability being activated (Cost.ceilingOf
-- over ActivatedAbility.maximumX). It bounds the search as well as the
-- announcement: an announced blight's demand never grows
-- (Cost.demandGrowsWithX), so Blighted Nightmare's climb would not otherwise
-- terminate.
--
-- A criterion reading X makes payability non-monotone, so its greatest payable
-- X is found among `gateXs` instead of by the climb.
affordableX :: Maybe Natural.Type.Natural -> [(Map.Map SlotName.SlotName (Natural.Type.Natural, Natural.Type.Natural), Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))] -> AbilityFacts.AbilityFacts -> ManaNarrowing.ManaNarrowing -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> Maybe Natural.Type.Natural
affordableX mCeiling aimable facts spendable pid srcId gs cost =
  let payableAt asked x = payableCostAt aimable x facts spendable pid srcId gs asked
   in if criterionReadsX cost
        then Just (Maybe.fromMaybe 0 (Maybe.listToMaybe (reverse (filter (payableAt cost) (gateXs mCeiling 0 pid srcId gs cost)))))
        else Cost.greatestPayableX 0 mCeiling payableAt cost

-- Does a component's criterion compare against X (CostAmount.Engine.criterionReadsOfX),
-- or its total other than as a floor (Cost.costTotalReadsX)?
criterionReadsX :: Cost.Type.Cost Keyword.Type.Keyword -> Bool
criterionReadsX cost = not (Foldable.all (Foldable.null . CostAmount.Engine.criterionReadsOfX) (Cost.Type.components cost)) || Cost.costTotalReadsX cost

-- CR 601.2b via 602.2b: the values of X a gate asks an activation cost at, in
-- ascending order. The least X alone, unless a component's criterion compares
-- against X (Sidisi, Regent of the Mire's "a creature you control with mana
-- value X"): payability is then not monotone in X, and changes only where X
-- meets a compared measure of some object, so each such value past the floor,
-- and the one after it, is asked too, up to CR 101.1's ceiling. Likewise where
-- a total compares against X other than as a floor (Fabrication Foundry's), at
-- each total its pool reaches (Cost.totallingXs).
gateXs :: Maybe Natural.Type.Natural -> Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Type.Cost Keyword.Type.Keyword -> [Natural.Type.Natural]
gateXs mCeiling floorX pid srcId gs cost =
  let compared = fmap (Filter.measureOf . Measures.measure) (Foldable.concatMap CostAmount.Engine.criterionReadsOfX (Cost.Type.components cost))
      totals = filter (\x -> (x > floorX) && Foldable.all (x <=) mCeiling) (Cost.totallingXs pid srcId gs cost)
   in floorX : Set.toAscList (Set.fromList (breakpointXs [0, 1] mCeiling floorX gs compared <> totals))

-- The values of X, past the floor and up to CR 101.1's ceiling, lying at one of
-- `offsets` from a compared number of some object, each read off its view:
-- where an X-reading comparison can change its answer.
breakpointXs :: [Integer] -> Maybe Natural.Type.Natural -> Natural.Type.Natural -> GameState.GameState -> [Filter.View -> Maybe Integer] -> [Natural.Type.Natural]
breakpointXs offsets mCeiling floorX gs compared =
  let viewOf = Projection.viewsOf gs
      values = do
        readOf <- compared
        oid <- Map.keys (GameState.objects gs)
        Just v <- [readOf (viewOf oid)]
        pure v
   in do
        v <- values
        offset <- offsets
        Just n <- [Integer.toNatural (v + offset)]
        Monad.guard (n > floorX)
        Monad.guard (Foldable.all (n <=) mCeiling)
        pure n

-- Does a target slot read CR 601.2b's X, through its computed bound
-- (TargetSlot.amount: Sidisi, Regent of the Mire's "mana value X plus 1",
-- Blighted Nightmare's "mana value X or less") or in its filter (xReads: Aryel,
-- Knight of Windgrace's "power X or less")?
boundReadsX :: Modal.Type.Modal card ability -> Bool
boundReadsX =
  let readsX slot = maybe False (Set.member Binding.variableX . QuantitySlot.allSlots) (TargetSlot.amount slot) || not (Foldable.null (xReads slot))
   in Foldable.any (Foldable.any readsX . Mode.targetSlots) . Modal.Type.modes

-- The numbers a target slot's filter compares against X itself
-- (Filter.comparedReads of Operand.AmountInSlot X).
xReads :: TargetSlot.TargetSlot -> [Filter.View -> Maybe Integer]
xReads = foldMap (Filter.comparedReads (Operand.AmountInSlot Binding.variableX)) . TargetSlot.filter

-- The values of X activatableGiven asks an activation at, and Cast.fillableXs
-- a spell: the cost's own (`costXs`, either module's gateXs), and where a
-- target reads the X (boundReadsX), also every X at which that bound or X
-- meets a compared number of some object (Filter.comparedReads): each such
-- value, the one before it and the one after it, which reach the pool's bounds
-- of X, X plus 1 and less than X. In ascending order; costXs holds the floor.
boundXs :: Maybe Natural.Type.Natural -> Natural.Type.Natural -> Modal.Type.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> [Natural.Type.Natural] -> [Natural.Type.Natural]
boundXs mCeiling floorX modal gs costXs
  | boundReadsX modal =
      let slots = Foldable.concatMap (Map.elems . Mode.targetSlots) (Modal.Type.modes modal)
          compared = Foldable.concatMap (\slot -> foldMap (Filter.comparedReads Operand.EnclosingAmount) (TargetSlot.filter slot) <> xReads slot) slots
       in Set.toAscList (Set.fromList (costXs <> breakpointXs [-1, 0, 1] mCeiling floorX gs compared))
  | otherwise = costXs

-- CR 601.2b / 118.9 through CR 602.2b: the costs a player may announce for this
-- activation, duplicates dropped: its printed activation cost, once per way of
-- paying the choices inside it (ActivatedAbility.costChoices), then each
-- alternative an effect offers (Heart of Kiran's loyalty counter for its crew
-- cost), with the components the rule adds (ruleComponents) after its own.
-- `effects` is the player's rows (PlayerEffect.applying), taken once per
-- enumeration. A printed cost naming another object's mana cost names it here,
-- off `srcId`, once per card it could name (Cost.withManaCostsOf).
costsFor :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> [Cost.Type.Cost Keyword.Type.Keyword]
costsFor effects pid srcId ability gs =
  let alternatives = fmap (\alternative -> alternative {Cost.Type.components = Cost.Type.components alternative <> ruleComponents ability}) (PlayerEffect.alternativeActivationCosts effects pid srcId (ActivatedAbility.keyword ability) gs)
   in ListUtils.nubOrd (fmap snd (printedCostsFor pid srcId ability gs) <> alternatives)

-- CR 601.2b through CR 602.2b: costsFor's printed costs, each beside the option
-- it takes of each choice inside the cost, by index.
printedCostsFor :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> [([Natural.Type.Natural], Cost.Type.Cost Keyword.Type.Keyword)]
printedCostsFor pid srcId ability gs = Foldable.concatMap (traverse (Cost.withManaCostsOf pid srcId gs)) (Cost.indexedChoices (ActivatedAbility.costChoices ability) (ActivatedAbility.cost ability))

-- CR 601.2b through CR 602.2b: the options the cost announced takes, bound as a
-- spell's are (Binding.additionalCostChosen); none for a cost an effect offers.
-- `chosen` is the permanent it unattaches, if any (costsUnattaching).
optionsPaid :: Maybe ObjectId.ObjectId -> Cost.Type.Cost Keyword.Type.Keyword -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> Map.Map SlotName.SlotName Binding.Type.Binding
optionsPaid chosen paid pid srcId ability gs =
  let taken = Foldable.find ((== paid) . maybe id Cost.unattaching chosen . snd) (printedCostsFor pid srcId ability gs)
   in Map.fromList (zipWith (\index option -> (Binding.additionalCostChosen index, Binding.toAmount option)) [0 ..] (foldMap fst taken))

-- CR 601.2h: costsFor, each unattaching the permanent chosen, where one is
-- (Cost.unattachChoices).
costsUnattaching :: Maybe ObjectId.ObjectId -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> [Cost.Type.Cost Keyword.Type.Keyword]
costsUnattaching chosen effects pid srcId ability gs = fmap (maybe id Cost.unattaching chosen) (costsFor effects pid srcId ability gs)

-- CR 601.2d: what the announcement holds once `chosen` is the permanent the
-- cost unattaches (Cost.unattachChoices).
unattachSeed :: ObjectId.ObjectId -> Map.Map SlotName.SlotName Binding.Type.Binding
unattachSeed = Binding.paidObjects Binding.unattachedPermanent . Set.singleton . Recipient.ToObject

-- CR 702.29a: the components of a keyword ability's activation cost that follow
-- the [cost] its keyword states -- cycling's discard, which New Perspectives'
-- "pay {0} rather than pay cycling costs" keeps (its 2017-04-18 ruling). Equip
-- adds none (CR 702.6a). Empty when the printed cost does not open with the
-- stated one.
ruleComponents :: ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> [CostComponent.CostComponent Keyword.Type.Keyword]
ruleComponents ability =
  let printed = Cost.Type.components (ActivatedAbility.cost ability)
      stated = foldMap (Const.getConst . Children.keywordChildren Children.keywordLeaves {Children.keywordCost = \c -> Const.Const [c]}) (ActivatedAbility.keyword ability)
   in case stated of
        cost : _ -> Maybe.fromMaybe [] (List.stripPrefix (Cost.Type.components cost) printed)
        [] -> []

-- CR 602.2 / 602.5's gate. The mana-ability conjunct is about the stack and not
-- about permission (CR 605.3b): CR 605.3a's windows are served by
-- Action.ActivateManaAbility and Cost.payMana.
--
-- activatableGiven is the half an enumeration wants: `pools` and `sources` are
-- each a function of `gs` alone, and each otherwise rebuilt once per permanent
-- per ability. Build `sources` with Cost.supplyManaSourcesGiven, not
-- Cost.activationManaSourcesGiven, which is CR 605.3a's offer. No test asserts
-- that sharing, by choice.
--
-- `activatable` takes Snapshot.each: its engine caller asks about a handful of
-- abilities, and so reads few of the permanents.
activatable :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> Bool
activatable pid srcId ability gs =
  let (pools, sources) = freshPools pid gs
   in activatableGiven pools sources pid srcId ability

-- `activatable` at a cost paid in place of the ability's own, as
-- Parun.Engine.Activate.Announce takes one.
activatableInstead :: Cost.Type.Cost Keyword.Type.Keyword -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> Bool
activatableInstead instead pid srcId ability gs =
  let (pools, sources) = freshPools pid gs
   in activatableAt (Just instead) pools sources pid srcId ability

activatableGiven :: Target.Pools -> Mana.Sources -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Bool
activatableGiven = activatableAt Nothing

activatableAt :: Maybe (Cost.Type.Cost Keyword.Type.Keyword) -> Target.Pools -> Mana.Sources -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> Bool
activatableAt instead pools sources pid srcId ability =
  let Snapshot.MkSnapshot {Snapshot.state = gs, Snapshot.projected = pcs, Snapshot.offBoard = offBoard, Snapshot.grants = grants} = Target.board pools
      rows = Snapshot.playerRowsOf (Target.board pools) pid
   in mayActivateGiven rows grants pid srcId ability gs
        -- CR 801.6. Not asked of a mana ability's windows (Cost.manaActivations):
        -- their sources are the permanents the player controls
        -- (Mana.manaSourcesGiven), always in range by CR 801.2b.
        && Projection.objectInRangeGiven grants pid srcId gs
        && Foldable.elem ability (abilitiesForGiven pcs offBoard srcId gs)
        && not (ManaAbility.isManaAbility ability)
        -- CR 702.61a. CR 702.61b's exemption for mana abilities is the conjunct
        -- above, and the windows that serve one (Action.ActivateManaAbility,
        -- Cost.payMana) never reach this function.
        && not (SplitSecond.inForce gs)
        -- CR 701.35a, which exempts no mana ability: Cost.manaActivations
        -- carries the same conjunct for CR 605.3a's windows, as it does
        -- sickness and the printed rider below.
        && not (Detain.detained srcId gs)
        -- CR 101.2 over CR 602.2's permission: an effect aimed at this
        -- permanent saying its activated abilities can't be activated, printed
        -- (Arrest) or stored by a resolution (Deadlock Trap).
        -- Cost.manaActivations carries the same gate for CR 605.3a's windows.
        --
        -- Asked as NonManaAbility, so a row exempting mana abilities
        -- (Realmbreaker's Grasp) still refuses here.
        && not (ActivationProhibition.prohibitedGiven pcs grants (Snapshot.activationProhibitions (Target.board pools)) (Game.abilityFacts AbilityKind.NonManaAbility (Just ability)) srcId gs)
        -- CR 602.5's player-axis prohibition (Sen Triplets), which exempts no
        -- mana ability, so Cost.manaActivations carries this conjunct too.
        && not (PlayerEffect.prohibitsActivatingGiven (Game.abilityFacts AbilityKind.NonManaAbility (Just ability)) srcId gs rows)
        -- CR 302.6, asked of the cost paid. The whole reading lives in
        -- Parun.Engine.Cost, because the mana window needs it too and cannot
        -- come through here (CR 605.3b).
        && Cost.sicknessOkGiven grants pcs pid srcId (Maybe.fromMaybe (ActivatedAbility.cost ability) instead) gs
        && riderOk pid srcId ability gs
        && loyaltyOk pid srcId ability gs
        -- CR 107.3c: an X its text defines off no card is undefined.
        && not (Cost.undefinedX pid srcId ability gs)
        && not (Foldable.null (announceableGiven instead pools sources pid srcId ability))

-- CR 601.2d / 602.2b: the choices of permanent to unattach (Cost.unattachChoices)
-- this activation could be announced with, Nothing alone where no division reads
-- one: some mode can be chosen and some cost unattaching that permanent paid
-- (CR 118.3). The gate asks whether there is one and Parun.Engine.Activate which.
-- data/scenarios' captain-america-first-avenger-is-not-offered-* prove the gate,
-- and captain-america-first-avenger-does-not-divide-for-an-equipment-its-mana-would-take
-- the offer.
announceableGiven :: Maybe (Cost.Type.Cost Keyword.Type.Keyword) -> Target.Pools -> Mana.Sources -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> [Maybe ObjectId.ObjectId]
announceableGiven instead pools sources pid srcId ability =
  let gs = Snapshot.state (Target.board pools)
      modal = PlayerEffect.withModeEffects pid gs (ActivatedAbility.modal ability)
      -- CR 700.2a's fillable modes and CR 601.2c's candidate targets under a
      -- seed: one choice's (unattachSeed), with one X or none (see `legalAt`).
      -- The candidates are what the cost conjunct is measured against
      -- (aimingSomewhere).
      announcement seed =
        let fillableUnder = Target.fillableModesGiven StackObjectKind.ActivatedAbility (ActivatedAbility.name ability) (Target.requirementsOf Map.empty (ActivatedAbility.modal ability)) pools (Just pid) seed srcId Map.empty modal
         in (fillableUnder, candidateSlotsGiven (ActivatedAbility.name ability) pools pid srcId seed modal fillableUnder)
      -- CR 700.2a: a mode the modal remembers choosing can't be chosen, so
      -- an ability with too few left is not offered.
      remembered = Target.rememberedModes (fmap StackedAbility.Activated (Projection.activatedAbilityKey srcId gs ability)) modal pid srcId gs
      selectable fillableUnder = Modal.selectionPossible (Set.difference fillableUnder remembered) (Modal.Type.selection modal)
      mCeiling = Cost.ceilingOf (ActivatedAbility.name ability) pid srcId (ActivatedAbility.maximumX ability) gs
      floorX = leastX pid srcId ability gs
      payableAt fillableUnder aimableUnder x = payableCostAtGiven aimableUnder sources (Target.board pools) x (Game.abilityFacts AbilityKind.NonManaAbility (Just ability)) (spendableFor srcId ability gs (Seq.fromList (Set.toAscList (Set.difference fillableUnder remembered)))) pid srcId
      -- CR 602.2b / 601.2c: where a target reads the X (Sidisi, Regent of the
      -- Mire's "mana value X plus 1"; boundReadsX), the unseeded targets above
      -- admit every recipient some X could reach, and the cost some other X may
      -- pay, so the activation is legal only at an X where both hold: each is
      -- asked at that X. The activate scenario "Sidisi is not offered where no
      -- X pays the sacrifice and names a target" proves it.
      legalAt seed fillable aimable cost x
        | boundReadsX modal =
            let (fillableUnder, aimableUnder) = announcement (Map.insert Binding.variableX (Binding.toAmount x) seed)
             in selectable fillableUnder && payableAt fillableUnder aimableUnder x cost
        | otherwise = payableAt fillable aimable x cost
      legalUnder chosen =
        let seed = foldMap unattachSeed chosen
            (fillable, aimable) = announcement seed
         in selectable fillable && Foldable.any (\cost -> Foldable.any (legalAt seed fillable aimable cost) (xsFor cost)) (maybe (costsUnattaching chosen rows pid srcId ability gs) pure instead)
      xsFor cost = boundXs mCeiling floorX modal gs (gateXs mCeiling floorX pid srcId gs cost)
      rows = Snapshot.playerRowsOf (Target.board pools) pid
   in filter legalUnder (if Maybe.isJust instead then [Nothing] else maybe [Nothing] (fmap Just) (Cost.unattachChoices (Target.board pools) pid srcId ability))

-- `announceableGiven` off the plain board, as `activatable` asks its gate.
announceable :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card) -> GameState.GameState -> [Maybe ObjectId.ObjectId]
announceable pid srcId ability gs =
  let (pools, sources) = freshPools pid gs
   in announceableGiven Nothing pools sources pid srcId ability

-- What activatableGiven and announceableGiven are handed for one ability, off
-- Snapshot.each.
freshPools :: PlayerId.PlayerId -> GameState.GameState -> (Target.Pools, Mana.Sources)
freshPools pid gs =
  let board = Snapshot.each gs
   in (Target.poolsOf board, Cost.supplyManaSourcesGiven board pid)
