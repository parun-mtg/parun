{-# LANGUAGE Safe #-}

module Parun.Engine.Mana where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import Data.List ((\\))
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Attach as Attach
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Claim as Claim
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.CostAmount as CostAmount.Engine
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.CounterRestriction as CounterRestriction
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Event.Entry as Entry
import qualified Parun.Engine.Event.Leave as Leave
import qualified Parun.Engine.Event.Life as Event
import qualified Parun.Engine.Event.Limit as Event
import qualified Parun.Engine.Event.Propose as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword.Engine
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.ManaFilter as ManaFilter
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Plane as Plane
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.QuantitySlot as QuantitySlot
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Activations as Activations
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.BattlefieldCandidate as BattlefieldCandidate
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.Claim as Claim.Type
import qualified Parun.Types.ClaimAxis as ClaimAxis
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CounterClaim as CounterClaim
import qualified Parun.Types.CounterSpread as CounterSpread
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.ExilePermanents as ExilePermanents
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.HybridPayment as HybridPayment
import qualified Parun.Types.HybridPhyrexian as HybridPhyrexian
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaAbilityResolved as ManaAbilityResolved
import qualified Parun.Types.ManaAdded as ManaAdded
import qualified Parun.Types.ManaAddedCause as ManaAddedCause
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaOption as ManaOption
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.NeededAt as NeededAt
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PhyrexianPayment as PhyrexianPayment
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Program as Program
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpendManaAsThough as SpendManaAsThough
import qualified Parun.Types.SpendScope as SpendScope
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapPermanents as TapPermanents
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TappedForMana as TappedForMana
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone

-- | Asked of a mana ability's OWN activation cost: HOW MANY TIMES may this
-- player activate it, for the ability on this object? CR 602.2b is why the
-- supply model has to ask -- activating a mana ability means paying its cost --
-- so a route answered 0 is neither an offer nor a supply.
--
-- A COUNT and not a yes-or-no, because a cost with nothing in it that CR 107.5
-- or CR 701.21a spends only once can be paid again: Ashnod's Altar beside two
-- creatures is two activations, and counting it once reads a cost only two could
-- pay as unpayable (#1128).
--
-- EVERY restriction on the activation rides here, not just CR 118.3's
-- payability: CR 605.3b keeps a mana ability off the stack, so there is no other
-- window to apply one in. That is why the ability's printed "activate only ..."
-- rider (CR 602.5) is an argument -- CR 605.1 keeps a timing rider from making an
-- ability any less a mana ability, so the rider has to be asked HERE or nowhere.
-- It takes the pre-projected board because CR 302.6's reads want it (#200).
--
-- And WHAT ONE ACTIVATION SPENDS besides, because the count is a fact about one
-- source asked alone and the supply model has to add several of them up: two
-- sources that each sacrifice a creature both answer 1 beside one creature, and
-- two that each pay 3 life both answer 2 at 6 life. The claims, the life and the
-- energy are what stop either pair being counted twice over (payableResolutionsGiven, #1126).
-- Unscaled -- one activation's, whatever the count.
--
-- A CALLBACK rather than a call, for Parun.Engine.Count.ViewOf's reason: those
-- are Parun.Engine.Cost's questions, and that module imports this one.
-- Parun.Engine.Cost.manaActivations is the only answer the engine passes.
--
-- The Measure is WHICH of the two questions below is being asked, and it is an
-- argument rather than two capacities because only Parun.Engine.Cost can tell
-- them apart: the difference is whether the route's own mana part is asked about
-- (`supplyCapacity`), and this module cannot reach the function that asks.
type Capacity = Measure -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Keyword -> [ActivationRestriction.ActivationRestriction] -> Maybe (ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> GameState.GameState -> Activations.Activations

-- CR 605.3c's set: which ABILITY of which object is mid-activation, so that a
-- payment window nested inside it cannot offer that ability again. Keyed by the
-- ability and not by the object alone, because the rule narrows the ability --
-- Skyshroud Elf's "{1}: Add {R} or {W}" may be paid by tapping the same Elf for
-- its own "{T}: Add {G}" (scenario mana/cr-605-3c-the-elf-s-other-mana-ability-pays-for-this-one-the-rule-excluding-only-the-ability). Nothing is CR
-- 305.6's intrinsic route, which is printed on no card and so is no ability's.
--
-- The ability by VALUE, Parun.Types.ManaOption's reason: there is no one list to
-- index into, and two abilities equal as values are interchangeable. Two EQUAL
-- abilities printed on one permanent are therefore one key, which is stricter
-- than CR 605.3c and in the safe direction; no printing has them.
type InFlight = Set.Set (ObjectId.ObjectId, Maybe (ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)))

-- Whether CR 605.3c bars this route: the one reader both the offer
-- (`manaSourcesGiven`) and the activation (Parun.Engine.Cost.tapForManaWith) ask
-- through, so they cannot disagree about which routes the window has left.
inFlightRoute :: InFlight -> ObjectId.ObjectId -> Maybe (ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> Bool
inFlightRoute inFlight oid ability = Set.member (oid, ability) inFlight

-- WHICH reader is asking a Capacity: CR 605.3a's windows, which offer a route
-- only when its whole cost is payable right now, or the supply walk, which
-- models the route's own mana as a DEMAND instead and so must not ask.
--
-- Every site that APPLIES a capacity passes ForOffer; `supplyCapacity` below is
-- the one thing that substitutes ForSupply, which is what keeps the supply
-- model a property of the walk rather than of who called it.
data Measure
  = ForOffer
  | ForSupply
  | -- | ForSupply for this player on a board other than the one the capacity's
    -- caller gathered its effects from: that board less a permanent holding one
    -- (`sweepWithout`). Applied to this alone it gathers once for every route.
    ForSupplyOn PlayerId.PlayerId GameState.GameState

-- The same question asked by the SUPPLY WALK rather than at the offer: what one
-- activation of this route puts on a board, with the mana CR 602.2b makes that
-- activation PAY left for manaSuppliesGiven to carry alongside it.
--
-- A route whose own cost holds mana is a supply that also CONSUMES a demand.
-- Transmogrant Altar's "{B}, {T}, Sacrifice a creature: Add {C}{C}{C}" puts
-- three colorless on the supply side and its own {B} on the demand side, and the
-- net is two mana. Counting the yield gross would be an OVERSTATEMENT -- a
-- supply too large offers a cast that then cannot be paid -- and counting such a
-- route as nothing at all was the understatement this replaced (#1120).
--
-- WHAT THIS DOES is ask `capacity` the ForSupply question, which is the whole of
-- the difference: Parun.Engine.Cost.manaActivationsGiven then skips its CR 118.3
-- read of the route's OWN mana part and answers about everything else -- the
-- components, CR 302.6's settle, CR 701.35a's detain, CR 602.5's rider. The
-- demand itself is Activations.charges, the route's CR 601.2f totals.
--
-- Skipping that read is also what makes the recursion terminate, and statically.
-- The CR 118.3 read asks canPayCommitting whether its own route's mana part is
-- payable, and the walk under THAT question runs on this capacity again -- so a
-- single Altar would ask about itself forever. ForSupply cuts the question, so
-- the nesting bottoms out at once whatever is on the board and whatever the pool
-- prints.
--
-- Nothing is CR 118.6's unpayable cost and gets 0, which is the answer the offer
-- capacity would have given anyway.
--
-- The cost it hands down is the PRINTED one, which the capacity totals into
-- Activations.charges; that limits no count here, payableResolutionsGiven
-- charging it once per activation taken.
--
-- APPLIED BY THE WALK, not by its callers: manaSuppliesGiven wraps whatever
-- capacity it is handed, and canPayCommitting and payableResolutions wrap theirs
-- before building a source list, so every entry point measures the same thing
-- whoever called it. `capacity` is Parun.Engine.Cost.manaActivations at every one.
-- The incoming Measure is DISCARDED for that reason: a caller cannot ask the
-- supply walk for the offer's answer.
supplyCapacity :: Capacity -> Capacity
supplyCapacity capacity _measure pcs pid oid cost restrictions ability gs = case Cost.mana cost of
  Nothing -> noActivations
  Just _ -> capacity ForSupply pcs pid oid cost restrictions ability gs

-- No activation at all: the answer a Capacity gives for a route this player
-- cannot take.
noActivations :: Activations.Activations
noActivations = Activations.MkActivations {Activations.times = 0, Activations.claims = [], Activations.life = 0, Activations.harms = 0, Activations.energy = 0, Activations.takes = [], Activations.charges = [], Activations.chargesNext = [], Activations.counters = 0, Activations.carried = 0, Activations.rooted = False, Activations.untaps = False, Activations.turned = 0, Activations.needs = Set.empty}

-- CR 105.1 / 106.1b: the colours among some mana's types, colourless having none.
colorsAmong :: [ManaType.ManaType] -> Set.Set Color.Color
colorsAmong manaTypes =
  Set.fromList
    ( do
        ManaType.Colored color <- manaTypes
        pure color
    )

-- What tapping this object for mana could actually put in a pool: every route
-- above with each ManaProduction resolved to a concrete type, so one entry per
-- (route, colour choice) pair. `traverse` over the list applicative is that
-- product -- Birds of Paradise's one route becomes CR 105.4's five one-mana
-- yields.
--
-- A Mana rather than a list of types because that is what a yield IS: some mana,
-- headed for a pool (CR 106.4). RECIPIENT-BLIND, deliberately: CR 106.7 asks
-- what a permanent could produce and not whose pool it would land in, so this
-- flattens every share (Production.yieldUnits). manaSuppliesGiven is the reader that
-- asks the other question.
--
-- Deduplicated by the WHOLE yield, and by it ALONE -- which is what separates
-- this from Production.manaOptionsOf, where the cost rides along. The supply model
-- (sourceOptions) is the reader that wants the yields on their own: what a source
-- could put in a pool is a question about mana, not about what it charges.
-- Deliberately order-sensitive: {R} then {B} and {B} then {R} stay two options,
-- which can only ever ASK where a set-valued dedup would not.
manaYieldsOf :: ObjectId.ObjectId -> GameState.GameState -> [Mana.Mana]
manaYieldsOf = manaYieldsOfGiven Map.empty

-- The same yields against a pre-projected board, which sourceProjection reads
-- for manaRoutesOfGiven and which carries its reason (#200).
manaYieldsOfGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [Mana.Mana]
manaYieldsOfGiven pcs oid gs = ListUtils.nubOrd (fmap (Mana.MkMana . Production.yieldUnits) (Production.manaOptionsOfGiven pcs oid gs))

-- What one activation adds to the payer's pool, as the supply model counts it:
-- the mana it adds whatever the pool holds, and, for CR 701.10f's doubling, what
-- each unit of a type already in the pool becomes. The doubling is empty for
-- every other yield. `yieldX` is the X its activation announces (CR 601.2b by
-- way of CR 602.2b), for a route whose yield reads it, and Nothing elsewhere.
-- `yieldLender` is the card that lent the activated ability (CR 613.1f,
-- Binding.acquiredSource), which a CR 609.4b clause about lent abilities reads
-- (payableResolutionsGiven's `activatingAt`), and Nothing for any other.
data Yield = MkYield
  { yieldMana :: Mana.Mana,
    yieldDoubling :: Map.Map ManaType.ManaType [ManaUnit.ManaUnit],
    yieldX :: Maybe Natural.Type.Natural,
    yieldLender :: Maybe ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)

-- A yield of this mana that doubles nothing and announces no X.
plainYield :: Mana.Mana -> Yield
plainYield mana = MkYield {yieldMana = mana, yieldDoubling = Map.empty, yieldX = Nothing, yieldLender = Nothing}

-- The same yields narrowed to the ones this player could actually get, each with
-- HOW MANY TIMES they could get it, WHAT ONE of those activations spends, and
-- the MANA that activation itself pays (CR 602.2b): an activation answered 0 --
-- CR 118.3's unpayable cost, CR 302.6's sick creature -- yields nothing, so it is
-- no supply (payableResolutionsGiven) and no offer
-- (Parun.Engine.Cost.tapForMana), and one answered 2 is two activations' worth of
-- mana (#1128).
--
-- What an activation pays in mana is its Activations.charges, carried out whole
-- rather than measured here, because the board is what has to serve it: the {B}
-- Transmogrant Altar eats is a demand alongside the cost being paid, and only
-- payableResolutionsGiven sees both at once. The mana part beside them is the
-- route's PRINTED one, which tells an announced {X} (`announcing`).
--
-- Two routes with one yield are both kept, being separate activations: Skull of
-- Ramos' {T} and its sacrifice are two {B}, and what they spend keeps two that
-- compete from both being taken (Claim.satisfiable). data/scenarios/mana's
-- cr-605-3a-skull-of-ramos-taps-and-is-sacrificed-to-cast-hymn-to-tourach is
-- the proof. One that another is always at least as good as is dropped
-- (`covers`), which only prunes.
--
-- Separate from manaYieldsOf above rather than replacing it, and CR 106.7 is why
-- rather than tidiness: "the type of mana a permanent could produce" is defined
-- to IGNORE whether the ability's costs could be paid, so manaTypesOf has to go
-- on answering the ungated question.
--
-- The FOURTH element is what this yield's own activation spends, and the
-- first what its ROUTE's does; they differ for a yield priced per sacrifice
-- candidate (`perCandidate` below), whose own claim names just the candidates
-- that give it, and for one priced at an X, which it is charged. sourceOptions groups by the route, so such yields
-- are one choice of at most one of them per activation.
--
-- `borrowed` is PlayerEffect.tapForManaGrants' answer for this permanent,
-- handed in so a caller sweeping every source walks the player's effects once.
--
-- `xCeiling` is the largest X a route announcing one is priced at
-- (`announcing` below); payableResolutionsGiven says why its bound is exact.
--
-- `watch` is `gs`'s watchOf and `readings` is Production.readingsOf of it,
-- handed in so a sweep samples the board and gathers what it reads of it once
-- rather than per source.
manaSuppliesGiven :: Natural.Type.Natural -> Capacity -> Watch -> Production.Readings -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> [Maybe ManaRestriction.ManaRestriction] -> ObjectId.ObjectId -> GameState.GameState -> [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)]
manaSuppliesGiven xCeiling capacity watch readings pcs pid borrowed oid gs =
  let -- Applied HERE and not left to the caller: this is the one reader of a
      -- route's yield on the supply side, so wrapping it once is what makes the
      -- model a property of the walk rather than of who called it. Idempotent,
      -- forcing ForSupply twice being forcing it once, so a caller that has
      -- already wrapped its own copy (to build the matching source list) loses
      -- nothing.
      supply = supplyCapacity capacity
      measured option =
        ( measuredCost (ManaOption.cost option) option,
          payerShare option,
          -- CR 118.6's Nothing never survives the filter below, supplyCapacity
          -- answering 0 for it, so the empty stand-in is unreachable rather than
          -- a claim that such a route costs nothing.
          Maybe.fromMaybe (ManaCost.MkManaCost []) (Cost.mana (ManaOption.cost option))
        )
      payerShare option =
        -- CR 106.4: the PAYER's share alone. A route whose AddMana names
        -- somebody else fills that player's pool and not this one's, so
        -- counting its units here would offer a cast the payment cannot make
        -- -- the direction that matters, since overstating supply offers an
        -- unpayable spell where understating it only refuses a payable one.
        -- Yurlok of Scorch Thrash's "Each player adds {B}{R}{G}" names the
        -- payer among the rest, so its share is the whole yield; a route
        -- naming an opponent alone supplies nothing.
        --
        -- `pid` stands in for the CONTROLLER recipientsOf resolves against,
        -- and is one: CR 109.4a and CR 113.8 make the player activating a
        -- mana ability its controller, whoever controls the permanent.
        --
        -- Still a supply of NO units rather than no supply at all: the
        -- triple carries what the activation spends, and an empty yield is
        -- just a source that adds this player nothing.
        --
        -- CR 109.5: a unit whose color somebody else picks (Pulse of Llanowar
        -- under Piracy) is counted as undecided (Production.undecided), since
        -- the payer cannot promise a type: the scenarios
        -- cr-105-4-a-color-pulse-of-llanowar-s-controller-would-choose-offers-no-colored-cast
        -- and cr-107-4c-a-color-pulse-of-llanowar-s-controller-would-choose-pays-no-colorless.
        --
        -- CR 608.2d: a recipient the route's own clauses CHOOSE names the
        -- payer wherever the payer is among the players offered, since the
        -- payer activates it and may choose themself -- Spectral
        -- Searchlight's ruling, "You may choose yourself". the scenario
        -- data/scenarios/mana/cr-605-3a-its-activator-may-choose-themself-so-it-pays-for-their-own-spell.json
        -- casts off that supply.
        --
        -- CR 701.10f: a yield doubling a pool is no fixed mana, since what it
        -- adds turns on the pool the walk's own order of activations and
        -- payments leaves. Its share is priced twice instead, on the payer's
        -- pool emptied and on one unit of each type: the first is what it adds
        -- whatever the pool, the difference what one unit of each type becomes,
        -- and payableResolutionsGiven doubles its board's pool with that. Each
        -- type is priced alone, so an entry is keyed by the type in the pool
        -- and not by what False Dawn retypes its double to.
        if Foldable.any readsPool (ManaOption.steps option)
          then
            let fixed = pricedOn (Mana.MkMana []) option
                probed manaType = Production.unitsOf (pricedOn (Mana.MkMana [ManaUnit.plain manaType]) option) \\ Production.unitsOf fixed
             in MkYield
                  { yieldMana = fixed,
                    yieldDoubling = Map.fromList (filter (not . Foldable.null . snd) (fmap (\manaType -> (manaType, probed manaType)) (Set.toList everyManaType))),
                    yieldX = Nothing,
                    yieldLender = Nothing
                  }
          else plainYield (shareOf option)
      shareOf option = Mana.MkMana (Foldable.concatMap (\(ref, mana) -> if Foldable.elem pid (recipientsOf pid (choosable option) gs ref) then Production.unitsOf mana else []) (Map.toList (ManaOption.yield (Production.undecided option))))
      pricedOn pool option =
        maybe
          (Mana.MkMana [])
          shareOf
          ( Maybe.listToMaybe
              (fmap snd (filter (\(offered, _) -> offered == option) (Production.manaRepricingsGiven Production.Activating (Just pid) Map.empty (Just (setPool pid pool gs)) pcs oid gs)))
          )
      -- CR 601.2h / 608.2h on the supply side: a yield reading the permanent
      -- its cost sacrifices, exiles or untaps -- Priest of Yawgmoth's "equal to the
      -- sacrificed artifact's mana value", Food Chain's "1 plus the exiled
      -- creature's mana value", Squandered Resources' "any type the sacrificed
      -- land could produce", Benthic Explorers' "any type that land could
      -- produce" off the land it untaps -- is one supply per yield some candidate gives,
      -- each claiming only the candidates that give it, so the walk can count
      -- the artifact a cast actually needs and cannot count it twice. Offered,
      -- it reads none, which would supply nothing at all. Parun.ManaSpec's
      -- Priest of Yawgmoth group casts off this supply.
      --
      -- A yield reading how many counters its cost removed is `removable`'s,
      -- below, and one reading its own X `announcing`'s or
      -- `announcedByComponent`'s.
      --
      -- CR 605.3b / 614.4: so is one the candidate changes by leaving, its own
      -- replacement (Nyxbloom Ancient) or triggered mana ability (Vorinclex,
      -- Voice of Hunger) gone as the ability resolves, though the yield reads no
      -- slot: each candidate is priced on the board without it. Asked only of a
      -- route tapping its source, the one either reaches. The scenarios are
      -- cr-605-3b-a-tower-whose-only-creature-is-nyxbloom-ancient-offers-no-six-mana-cast
      -- and cr-605-4a-a-tower-whose-only-creature-is-vorinclex-offers-no-three-mana-cast.
      --
      -- Unprinted: a yield reading any other slot its cost binds (pricedCostSlots
      -- names the priced ones), which is supplied as the offer prices it.
      -- Parun.AbilitySlotLintSpec's "no card writes a mana ability whose yield
      -- reads an unpriced payment of its cost" keeps it out of card data.
      --
      -- A yield reading a slot the ability's own earlier effect binds is
      -- `revealed`'s, below.
      perCandidate option =
        let (activations, share, manaCost) = measured option
            onAxis axis = filter ((==) axis . Claim.Type.axis) (Activations.claims activations)
         in case fmap (Bifunctor.second onAxis) (Maybe.mapMaybe pricedChoice (Cost.components (ManaOption.cost option))) of
              [(slot, [claim])]
                | readsSlot option slot || leavingMatters option claim,
                  Claim.Type.count claim == 1,
                  Maybe.isNothing (Claim.Type.selection claim) ->
                    let pricedFor candidate = do
                          (offered, priced) <- Production.manaRepricingsGiven Production.Activating (Just pid) (Binding.paidObjects slot (Set.singleton (Recipient.ToObject candidate))) (without claim candidate) pcs oid gs
                          Monad.guard (offered == option)
                          pure (shareOf priced)
                        byYield =
                          Map.fromListWith
                            Set.union
                            ( do
                                candidate <- Set.toList (Claim.Type.pool claim)
                                yield <- pricedFor candidate
                                pure ((yield, Set.intersection (watchHolders watch) (Set.singleton candidate)), Set.singleton candidate)
                            )
                        narrowed candidates = activations {Activations.claims = fmap (\other -> if other == claim then other {Claim.Type.pool = candidates} else other) (Activations.claims activations)}
                     in fmap (\((yield, gone), candidates) -> (gone, (activations, plainYield yield, manaCost, narrowed candidates))) (filter (\((yield, _), _) -> not (readsSlot option slot) || not (Foldable.null (Production.unitsOf yield))) (Map.toList byYield))
              _ -> fmap ((,) Set.empty) $ case removable option of
                Just amounts ->
                  fmap
                    (\(n, yield) -> (activations, plainYield yield, manaCost, activations {Activations.takes = Activations.takes (measuredRemoving option n)}))
                    ( ListUtils.nubOrdOn
                        snd
                        ( do
                            n <- amounts
                            yield <- pricedRemoving option n
                            Monad.guard (not (Foldable.null (Production.unitsOf yield)))
                            pure (n, yield)
                        )
                    )
                Nothing
                  | announcedByComponent option ->
                      ( do
                          let fixedAtOne = measuredAt 1 option
                              -- One activation per yield is as many as a payment
                              -- wants (sourceOptions' `drawing`).
                              repeated = fixedAtOne {Activations.times = min (Activations.times fixedAtOne) (Natural.length (yieldsAt 1 option))}
                              shared = if Foldable.null (Activations.claims fixedAtOne) && Activations.times repeated > 1 then sourceCarries option else 0
                          (x, fixed) <- takeWhile ((> 0) . Activations.times . snd) (fmap (\x -> (x, measuredAt x option)) [1 .. componentCeiling])
                          yield <- yieldsAt x option
                          Monad.guard (not (Foldable.null (Production.unitsOf yield)))
                          pure $
                            if shared > 0
                              then (repeated, plainYield yield, manaCost, repeated {Activations.takes = Activations.takes fixed, Activations.counters = x, Activations.carried = shared})
                              else (activations, plainYield yield, manaCost, fixed {Activations.times = min (Activations.times activations) (Activations.times fixed)})
                      )
                  | announcing option ->
                      ( do
                          x <- [0 .. xCeiling]
                          yield <-
                            ListUtils.nubOrd
                              (fmap (\(_, priced) -> plainYield (shareOf priced)) (filter (\(offered, _) -> offered == option) (Production.manaRepricingsGiven Production.Activating (Just pid) (Map.singleton Binding.variableX (Binding.toAmount x)) Nothing pcs oid gs)))
                          let atX = measuredCost (ManaOption.cost option) {Cost.mana = fmap (substituteX x) (Cost.mana (ManaOption.cost option))} option
                          pure (activations, yield {yieldX = Just x}, manaCost, activations {Activations.charges = Activations.charges atX, Activations.chargesNext = Activations.chargesNext atX})
                      )
                  | Just yields <- revealed option -> fmap (\yield -> (activations, plainYield yield, manaCost, activations)) yields
                  | otherwise -> [(activations, share, manaCost, activations)]
      -- Could a candidate of this choice change the yield by leaving? The probe is
      -- two of every type, the most a ManaR row asks for (Parun.CardSpec).
      leavingMatters option claim =
        leaves claim
          && Foldable.elem CostComponent.TapThis (Cost.components (ManaOption.cost option))
          && ( not (Set.disjoint (watchHolders watch) (Claim.Type.pool claim))
                 || not (Foldable.null (Production.readRewrites readings oid True (Foldable.concatMap (replicate 2 . ManaUnit.plain) everyManaType)))
             )
      leaves claim = case Claim.Type.axis claim of
        ClaimAxis.Removal _ -> True
        _ -> False
      -- The board the payment leaves, the candidate's last known information
      -- filed (CR 608.2h).
      without claim candidate = if leaves claim then Just (Entry.endLapsed (Leave.leaveTheGame gs gs candidate)) else Nothing
      -- Does a mana addition of the route read this slot?
      readsSlot option slot = Foldable.any (\(clause, _) -> Foldable.any (additionReads slot) (Maybe.mapMaybe ManaAbility.manaProduced (Foldable.toList (Clause.effects clause)))) (ManaOption.steps option)
      -- CR 605.3a / 608.2d on the supply side: a yield reading a slot an
      -- earlier effect of the same ability binds by revealing cards the payer
      -- chooses from their hand (pricedEffectSlot) is one supply per number of
      -- those cards, each priced with that many bound. Offered, the slot reads
      -- nothing, which would supply nothing at all. A reveal spends no card,
      -- so each claims what the offer does. The proof is data/scenarios/mana's
      -- cr-605-3a-sacellum-godspeaker-reveals-mid-payment-to-cast.
      --
      -- Priced on the first cards of each size alone, which is every yield a
      -- count of them gives; a yield reading what the cards are, rather than
      -- how many, would be understated, which only refuses a payment.
      --
      -- Minus the card being cast (Game.beingCast), which CR 601.2a has on the
      -- stack by the time the ability resolves: data/scenarios/mana's
      -- cr-601-2a-sacellum-godspeaker-does-not-reveal-the-spell-being-cast.
      revealed option = case pricedEffectSlot (Foldable.concatMap (Foldable.toList . Clause.effects . fst) (ManaOption.steps option)) of
        Just (slot, filter_) ->
          let candidates = filter (not . Game.beingCast gs) (Slots.handCardsOf (Projection.sourceContext gs (Just pid) oid) gs pid filter_)
              pricedWith picked = fmap (\(_, priced) -> shareOf priced) (filter (\(offered, _) -> offered == option) (Production.manaRepricingsGiven Production.Activating (Just pid) (bound picked) Nothing pcs oid (shown picked)))
              -- CR 701.20a: a card in a hand counts only once revealed
              -- (Count.arrivedFindable), so the board is priced as the reveal
              -- leaves it.
              shown picked = Foldable.foldl' (flip Event.recordEvent) gs (Maybe.mapMaybe (\card -> Event.revealedOn RevealCause.Ordinary pid card gs) picked)
              bound picked
                | Foldable.null picked = Map.empty
                | otherwise = Binding.paidObjects slot (Set.fromList (fmap Recipient.ToObject picked))
           in Just (filter (not . Foldable.null . Production.unitsOf) (ListUtils.nubOrd (Foldable.concatMap (\n -> pricedWith (take n candidates)) [0 .. Foldable.length candidates])))
        Nothing -> Nothing
      -- CR 601.2b / 602.2b on the supply side: a yield reading the X its own
      -- cost announces -- Wizard's Rockets' "{X}, {T}, Sacrifice this artifact:
      -- Add X mana in any combination of colors" -- is one supply per X up to
      -- `xCeiling`, each priced with that X bound. Offered, X reads 0. Each
      -- keeps the route's activation at X = 0, so sourceOptions groups them as
      -- one route's alternatives, and charges its own at its X.
      -- X = 0 is kept, so the route stays a supply where the ceiling is 0. The
      -- proof is data/scenarios/mana's
      -- cr-601-2b-wizard-s-rockets-colour-fixing-offers-the-cast, and its
      -- sibling cr-601-2b-wizard-s-rockets-x-is-charged-so-two-islands-offer-no-three-mana-cast.
      announcing option = readsX option && Foldable.elem ManaSymbol.Variable (foldMap ManaCost.unwrap (Cost.mana (ManaOption.cost option)))
      readsX option = Foldable.any (Foldable.any (Set.member Binding.variableX . QuantitySlot.slots . ManaAddition.count) . Maybe.mapMaybe ManaAbility.manaProduced . Foldable.toList . Clause.effects . fst) (ManaOption.steps option)
      -- CR 107.3a / 601.2b on the supply side: a yield reading an X only a
      -- cost COMPONENT announces -- Springjack Pasture's "Sacrifice X Goats:
      -- Add X mana of any one color" -- is one supply per X from 1 while the
      -- component at that X is payable, each priced with X bound and claiming
      -- what the activation at that X spends, so the walk takes X Goats for X
      -- mana. Its mana part announces none, so nothing is charged per X; X =
      -- 0 adds nothing and is no supply. Bounded by the battlefield's size,
      -- past which no count of permanents is payable, or by the counters on
      -- it where that is larger, past which no count of counters is --
      -- Petalmane Baku's "Remove X ki counters"; a bound short of another kind
      -- of count only understates supply. The proof is
      -- data/scenarios/mana's
      -- cr-107-3a-springjack-pasture-sacrifice-x-goats-offers-the-cast, with
      -- cr-107-3a-springjack-pasture-beside-one-goat-offers-no-two-mana-cast
      -- for the bound, cr-107-3a-two-springjack-pastures-share-their-goats
      -- for the claim, and
      -- cr-107-3a-petalmane-baku-remove-x-ki-counters-offers-the-cast for the
      -- counters.
      --
      -- CR 605.3a: one limited by nothing but its source's counters
      -- (`sourceCarries`) may be activated again at an X of its own, so each
      -- supply says how many it takes and how many there are to share
      -- (Activations.counters). The proof is
      -- cr-605-3a-petalmane-baku-twice-casts-scarwood-goblins.
      componentCeiling =
        max
          (Natural.length (GameState.battlefield gs))
          ( Foldable.sum
              ( do
                  candidate <- Foldable.toList (GameState.battlefield gs)
                  object <- Maybe.maybeToList (Game.lookupObject candidate gs)
                  pure (Foldable.sum (Object.counters object))
              )
          )
      announcedByComponent option = readsX option && not (announcing option) && Foldable.any CostAmount.Engine.componentHasVariable (Cost.components (ManaOption.cost option))
      yieldsAt x option =
        ListUtils.nubOrd
          (fmap (\(_, priced) -> shareOf priced) (filter (\(offered, _) -> offered == option) (Production.manaRepricingsGiven Production.Activating (Just pid) (Map.singleton Binding.variableX (Binding.toAmount x)) Nothing pcs oid gs)))
      -- The counters X could be taken from, where the source's own of one kind
      -- are all it takes; 0 for any other announced component.
      sourceCarries option = case filter CostAmount.Engine.componentHasVariable (Cost.components (ManaOption.cost option)) of
        [CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents (ObjectCount.Exactly (CostAmount.Announced _)) (WhichCounters.OfKind kind) Filter.Type.IsSource _ Nothing)] ->
          Map.findWithDefault 0 kind (foldMap Object.counters (Game.lookupObject oid gs))
        _ -> 0
      measuredAt x option = measuredCost (CostAmount.Engine.substituteAnnounced Binding.variableX x (ManaOption.cost option)) option
      measuredCost cost option = supply ForOffer pcs pid oid cost (ManaOption.restrictions option) (ManaOption.ability option) gs
      -- CR 601.2h / 118.1 on the supply side: a yield reading how many counters
      -- its cost removed -- Mana Battery's "an additional {R} for each charge
      -- counter removed this way" -- is one supply per number the cost could
      -- remove, each priced with that number bound, since the payer settles it
      -- as they pay. One activation takes one of them, the walk's choice among
      -- a group's alternatives, so none is counted twice.
      --
      -- How many: the floor alone where the cost removes exactly that many, and
      -- every number from the floor to the counters the permanents it names
      -- carry where the floor is all it fixes (CounterSpread.FromAmongAtLeast).
      --
      -- Unprinted: a floor not yet announced (CR 601.2b's X), which is supplied
      -- as the offer prices it. Parun.AbilitySlotLintSpec's "no card writes a
      -- mana ability whose yield reads an unpriced payment of its cost" keeps it
      -- out of card data.
      removable option = case ( do
                                  CostComponent.RemoveCounters removal <- Cost.components (ManaOption.cost option)
                                  pure removal
                              ) of
        [CountersFromPermanents.MkCountersFromPermanents (ObjectCount.Exactly (CostAmount.Fixed floor_)) which criterion spread partner]
          | Foldable.any (Foldable.any (Set.member Binding.removedCounters . QuantitySlot.slots . ManaAddition.count) . Maybe.mapMaybe ManaAbility.manaProduced . Foldable.toList . Clause.effects . fst) (ManaOption.steps option) ->
              let context = Projection.sourceContext gs (Just pid) oid
                  carried candidate = case which of
                    WhichCounters.OfKind kind -> Map.findWithDefault 0 kind (CounterRestriction.removable gs candidate)
                    WhichCounters.OfAnyKind -> Foldable.sum (CounterRestriction.removable gs candidate)
                  carriers = fmap carried (filter (maybe False (\view -> Filter.matches context view criterion) . Projection.fullView gs) (Game.permanentsAnd partner gs))
               in Just $ case spread of
                    CounterSpread.FromAmongAtLeast -> [floor_ .. Foldable.sum carriers]
                    CounterSpread.FromAmong -> [floor_]
                    CounterSpread.FromOne -> [floor_]
                    -- Refused by Parun.Codec.CountersFromPermanents.
                    CounterSpread.FromAmongAtMost -> []
        _ -> Nothing
      pricedRemoving option n = fmap (\(_, priced) -> shareOf priced) (filter (\(offered, _) -> offered == option) (Production.manaRepricingsGiven Production.Activating (Just pid) (Map.singleton Binding.removedCounters (Binding.toAmount n)) Nothing pcs oid gs))
      -- The route measured removing `n` counters where its cost fixes a floor.
      measuredRemoving option n =
        let atLeast component = case component of
              CostComponent.RemoveCounters removal -> CostComponent.RemoveCounters removal {CountersFromPermanents.count = ObjectCount.Exactly (CostAmount.Fixed n)}
              _ -> component
         in measuredCost (ManaOption.cost option) {Cost.components = fmap atLeast (Cost.components (ManaOption.cost option))} option
      choosable option =
        Map.fromList $
          do
            (clause, _) <- ManaOption.steps option
            choice <- Maybe.mapMaybe ManaAbility.playerChoice (Foldable.toList (Clause.effects clause))
            -- The payer is the chooser, and the scope's "you", only where "you" is both.
            Monad.guard (ChoosePlayer.chooser choice == PlayerRef.Relative PlayerRelation.You && ChoosePlayer.perspective choice == PlayerRef.Relative PlayerRelation.You)
            Monad.guard
              ( Foldable.elem pid (Maybe.fromMaybe [] (PlayerEffect.playersInScope (Just oid) (Just pid) (Just pid) gs (ChoosePlayer.scope choice)))
                  -- The resolving arm's CR 608.2d cuts (Resolve.Arms.Damage.choosePlayer).
                  && Foldable.all (\who -> Count.playerMatches (Projection.fullView gs) (Projection.sourceContext gs (Just pid) oid) gs who pid) (ChoosePlayer.who choice)
                  && Foldable.all (\slot -> slot == Binding.triggerSource && Attach.canHostPlayer oid pid gs) (ChoosePlayer.attaching choice)
              )
            pure (ChoosePlayer.slot choice, Set.singleton pid)
      options = Production.manaOptionsReading (Just pid) Production.Activating readings pcs oid gs
      -- Lazy, and forced only for a permanent mixing open and closed routes or
      -- reached by a grant: manaSourcesGiven hands this nothing else pid does
      -- not control.
      controls = (not (Foldable.any (namesAnother . ManaOption.ability) options) && Foldable.null borrowed) || Projection.controllerOf oid gs == Just pid
      -- CR 106.6: a grant's restriction rides on the yield the supply counts,
      -- as it will on the mana Parun.Engine.Cost.tapForManaWith adds.
      restricted extra (activations, yield, manaCost, own) = (activations, maybe yield (\restriction -> yield {yieldMana = restrictMana restriction (yieldMana yield), yieldDoubling = fmap (Production.unitsOf . restrictMana restriction . Mana.MkMana) (yieldDoubling yield)}) extra, manaCost, own)
      -- CR 605.4a: what the triggered mana abilities this activation fires add
      -- to the payer's pool rides with the route, after any borrowed
      -- restriction, which narrows only the route's own mana (CR 106.6).
      triggered option (gone, (activations, yield, manaCost, own)) =
        fmap (\bonus -> (activations, yield {yieldMana = Mana.MkMana (withBonus (Production.unitsOf (yieldMana yield)) (Production.unitsOf bonus))}, manaCost, own)) (bonuses gone (Production.undecided option) (yieldMana yield))
      -- Sorted, since a pool keeps no order, where a trigger adds to it: a
      -- land's {R} beside an Aura's {G} is its {G} beside the {R}.
      withBonus units bonus = if Foldable.null bonus then units else List.sort (units <> bonus)
      -- A trigger adding what the land produced (Mana Flare) adds what somebody
      -- else picks too, so its mana is asked at each color: what every one
      -- gives stands, else what every one gives but for its types, undecided.
      -- Nothing is promised past those. The scenario is
      -- cr-107-4c-mana-flare-adds-the-color-pulse-of-llanowar-s-controller-would-choose.
      bonuses gone option share =
        let addedAs settle = triggeredYields watch gone pid (choosable option) oid (option {ManaOption.yield = fmap settle (ManaOption.yield option)}) (settle share) gs
            each = fmap (addedAs . Production.decidedAs) Production.colors
            blank = Mana.MkMana . fmap Production.undecidedUnit . Production.unitsOf
            same = Foldable.foldl1 List.intersect each
            alike = Foldable.foldl1 List.intersect (fmap (fmap blank) each)
         in case ManaOption.chooser option of
              Nothing -> addedAs id
              Just _
                | not (Foldable.null same) -> same
                | not (Foldable.null alike) -> alike
                | otherwise -> [Mana.MkMana []]
      -- CR 613.1f: each yield says which card lent its ability, so `covers`
      -- never drops a lent ability's yield for another's.
      lent option (activations, yield, manaCost, own) = (activations, yield {yieldLender = Binding.acquiredSource =<< ActivatedAbility.name =<< ManaOption.ability option}, manaCost, own)
      counted = Foldable.concatMap (\option -> foldMap (\extra -> Foldable.concatMap (fmap (lent option) . triggered option . fmap (restricted extra)) (perCandidate option)) (routeAccess (mayTakeRoute controls pid oid gs) borrowed (ManaOption.cost option) (ManaOption.ability option))) options
      available = filter (\(activations, _, _, _) -> Activations.times activations > 0) counted
      -- A mana-free route claiming what another with its yield does, spending no
      -- more and there as often, leaves the other nothing to add.
      covers (activations, yield, _, own) (activations', yield', _, own') =
        yield == yield'
          && not (eatsMana activations)
          && not (Foldable.null (Activations.claims activations))
          && Activations.times activations >= Activations.times activations'
          && spends activations activations'
          && spends own own'
      spends each other =
        Activations.claims each == Activations.claims other
          && Activations.takes each == Activations.takes other
          && Activations.counters each == Activations.counters other
          && Activations.carried each == Activations.carried other
          && Activations.life each <= Activations.life other
          && Activations.harms each <= Activations.harms other
          && Activations.energy each <= Activations.energy other
      keep kept (i, route) = if Foldable.any (\(_, each) -> covers each route) kept then kept else (i, route) : filter (not . covers route . snd) kept
      -- Compared under their yields, which `covers` asks to be equal.
      perYield = Map.fromListWith (flip (<>)) (fmap (\each@(_, (_, yield, _, _)) -> (yield, [each])) (zip [0 :: Int ..] (ListUtils.nubOrd available)))
   in fmap snd (List.sortOn fst (Foldable.concatMap (Foldable.foldl' keep []) perYield))

-- What Parun.Engine.Mana.triggeredYields reads of one board, taken once for
-- every source a sweep measures: the CR 603.10 sample, the trigger scan's
-- standing sources, and the objects among either holding an ability CR 605.1b
-- could make a triggered mana ability. The scan offers the holders
-- alone, so a source's measure does not walk the board; the three events a
-- mana ability records name no object for the scan to recover, so the sample
-- and the standing sources are every candidate it has.
data Watch = MkWatch
  { watchSample :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics),
    watchStanding :: Trigger.Standing,
    watchHolders :: Set.Set ObjectId.ObjectId
  }

-- `gs`'s Watch, over a board and grant list the caller already took of that
-- same `gs` (Trigger.battlefieldCandidatesGiven).
watchOf :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [Projection.ControlGrant] -> GameState.GameState -> Watch
watchOf pcs grants gs =
  let sample = Trigger.battlefieldCandidatesGiven pcs grants gs
      standing = Trigger.standingOf gs
      holders sources = Map.keysSet (Map.filter (Foldable.any (ManaAbility.mayBeTriggeredManaAbility . snd) . snd) sources)
   in MkWatch
        { watchSample = sample,
          watchStanding = standing,
          watchHolders = Set.unions (fmap holders (watchedSources sample standing))
        }

-- Every object a Watch scans for CR 605.1b's abilities, by zone.
watchedSources :: Map.Map ObjectId.ObjectId (BattlefieldCandidate.BattlefieldCandidate PC.ProjectedCharacteristics) -> Trigger.Standing -> [Map.Map ObjectId.ObjectId (PlayerId.PlayerId, [(TriggerCondition.TriggerCondition, TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card))])]
watchedSources sample standing =
  [ Trigger.onBattlefieldOf sample,
    Trigger.standingGraveyards standing,
    Trigger.standingExile standing,
    Trigger.standingStated standing,
    Trigger.standingCommand standing
  ]

-- CR 601.2g: could a triggered mana ability (CR 605.1b) on this board move a
-- card to or from a library while a cost is paid? Asked of the abilities alone,
-- whoever holds them and whatever fires them, so it over-admits: a mill, or a
-- draw no route of the payer's fires, answers True, and CR 734.1 reverses the
-- payment that then falls short.
mayDrawMidPayment :: GameState.GameState -> Bool
mayDrawMidPayment gs =
  let draws ability = ManaAbility.mayBeTriggeredManaAbility ability && Foldable.any ManaAbility.movesLibraryCard (Modal.allEffects (TriggeredAbility.modal ability))
   in Foldable.any (Foldable.any (Foldable.any (draws . snd) . snd)) (watchedSources (Trigger.battlefieldCandidates gs) (Trigger.standingOf gs))
        || Foldable.any (draws . DelayedTrigger.ability) (StoredEffects.delayedTriggers (GameState.stored gs))

-- CR 605.4a: each way the triggered mana abilities one activation of this
-- route fires could add mana to the payer's pool, the empty run where none
-- fires. Floating first and paying after is the player's order (CR 601.2g), so
-- the offer counts it: one Forest under Mana Flare offers Grizzly Bears.
--
-- The events are Parun.Engine.Cost.tapForManaWith's, recorded on a copy of the
-- board, and the triggers are gathered and classified as its applyManaTriggers
-- does, so the measure and the payment agree on what fires. `share` is the
-- payer's share on this branch of the walk, which can be repriced past the
-- option's own yield. One round is the whole of it: a trigger's mana is
-- resolution mana, which fires no triggered mana ability (CR 605.5a).
--
-- `watch` is `gs`'s watchOf: its sample is the CR 603.10 board every event is
-- filed with, and its standing sources are the scan's, both `gs`'s own, the
-- copy differing from it only in its log. The scan offers only the watch's
-- holders: what it leaves out triggers no mana ability. The CR 603.7 store,
-- which no object holds, is read whole. `gone` is the holders the activation's
-- own cost removes, which are not there to trigger.
triggeredYields :: Watch -> Set.Set ObjectId.ObjectId -> PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId) -> ObjectId.ObjectId -> ManaOption.ManaOption -> Mana.Mana -> GameState.GameState -> [Mana.Mana]
triggeredYields watch gone pid chosen oid option share gs =
  let made = Production.yieldUnits option
      types = Set.fromList (fmap ManaUnit.manaType (made <> Production.unitsOf share))
      tapped =
        fmap (\snapshot -> GameEvent.TappedForMana (TappedForMana.MkTappedForMana {TappedForMana.permanent = oid, TappedForMana.mana = types, TappedForMana.player = pid, TappedForMana.snapshot = snapshot})) (filter (\_ -> Foldable.elem CostComponent.TapThis (Cost.components (ManaOption.cost option)) && not (Set.null types)) (Maybe.maybeToList (Projection.objectSnapshot oid gs)))
      added =
        do
          (ref, mana) <- Map.toList (ManaOption.yield option)
          Monad.guard (not (Foldable.null (Production.unitsOf mana)))
          recipient <- recipientsOf pid chosen gs ref
          pure (GameEvent.ManaAdded (ManaAdded.MkManaAdded {ManaAdded.player = recipient, ManaAdded.source = oid, ManaAdded.mana = Set.fromList (Production.typesOf mana), ManaAdded.cause = ManaAddedCause.ManaAbility}))
      resolved = GameEvent.ManaAbilityResolved (ManaAbilityResolved.MkManaAbilityResolved {ManaAbilityResolved.permanent = oid, ManaAbilityResolved.amount = Natural.length made})
      events = tapped <> added <> [resolved]
      board = Foldable.foldl' (flip (Event.recordEventOver (watchSample watch))) gs events
      recorded = Foldable.toList (Seq.drop (Seq.length (TurnRegisters.events (GameState.turn board)) - Foldable.length events) (TurnRegisters.events (GameState.turn board)))
      (occurrences, pend) = Trigger.delayedMatches recorded board
      -- CR 603.7's store, under applyManaTriggers' gate. A one-shot entry fires
      -- once, on the occurrence delayedPending takes when nothing is asked.
      delayed =
        do
          entry <- Foldable.toList (StoredEffects.delayedTriggers (GameState.stored board))
          Monad.guard (ManaAbility.mayBeTriggeredManaAbility (DelayedTrigger.ability entry))
          logged <- (if Expiry.firesOnce board (DelayedTrigger.source entry) (DelayedTrigger.expiry entry) then take 1 else id) (occurrences entry)
          pure (pend entry logged)
      fired = filter (\pending -> ManaAbility.isTriggeredManaAbility (fmap (LoggedEvent.event . NonEmpty.head) (PendingTrigger.firedBy pending)) (PendingTrigger.ability pending)) (Event.reactionTriggersGiven (Just (Set.difference (watchHolders watch) gone)) (watchStanding watch) recorded board <> Maybe.mapMaybe (Trigger.asTriggered board) delayed)
      -- Each trigger's choices beside the ones before, a multiset once: three
      -- Dawn's Reflections make 210 of them, not 3,375.
      beside sofar pending = ListUtils.nubOrd (List.sort <$> ((<>) <$> sofar <*> triggerAdds pid board pending))
   in fmap Mana.MkMana (Foldable.foldl' beside [[]] fired)

-- What one fired triggered mana ability adds to `pid`'s pool, a list entry per
-- choice of type: Parun.Engine.Resolve.Effect.performTriggeredManaAbility's
-- slots and modes, and Parun.Engine.Resolve.Arms.Damage.addMana's read of each
-- AddMana, False Dawn's retype included (Replacement.resolutionUnit). Its
-- other effects pay for nothing and are not run. A clause whose "if" fails
-- offers nothing (CR 608.2c), and one its "may" asks about offers its mana as
-- accepted, the payer's to take (Snowfall).
triggerAdds :: PlayerId.PlayerId -> GameState.GameState -> PendingTrigger.PendingTrigger -> [[ManaUnit.ManaUnit]]
triggerAdds pid gs pending = case PendingTrigger.source pending of
  TriggerSource.Sourceless -> [[]]
  TriggerSource.OfObject source ->
    let controller = PendingTrigger.controller pending
        modal = TriggeredAbility.modal (PendingTrigger.ability pending)
        every = Set.fromList (fmap fst (zip (fmap ModeIndex.MkModeIndex [0 ..]) (Modal.modeEffects modal)))
        bound =
          Map.union
            (Binding.targetsOf (PendingTrigger.bindings pending))
            (Map.fromList [(Binding.triggerSource, Set.singleton (Recipient.ToObject source)), (Binding.you, Set.singleton (Recipient.ToPlayer controller))])
        resolutionReads = Players.resolution (\x -> Projection.controllerWithLastKnown x gs) (\x -> Game.ownerWithLastKnown x gs) (\x -> Just (Projection.viewOfObject x gs)) (\x -> Game.acquisitionOf x gs) bound (Plane.rangePerspective source controller gs) controller gs
        context = Projection.framedBySlots gs bound (Projection.sourceContext gs (Just controller) source)
        sourceHere = Projection.project source gs
        reached (_, _, clause) = if Foldable.all (Condition.holds (Projection.fullView gs) context gs source) (Clause.condition clause) then Foldable.toList (Clause.effects clause) else []
        unitOf addition manaType =
          Replacement.resolutionUnit gs controller source $
            ManaUnit.MkManaUnit
              { ManaUnit.manaType = manaType,
                ManaUnit.tags = Production.productionTagsGiven sourceHere source gs,
                ManaUnit.retention = ManaAddition.retention addition,
                ManaUnit.restrictions = Set.fromList (Maybe.maybeToList (ManaAddition.restriction addition)),
                ManaUnit.rider = ManaAddition.rider addition,
                ManaUnit.spendTrigger = Production.spendTriggerOf Nothing bound (TriggeredAbility.name (PendingTrigger.ability pending)) controller source gs =<< ManaAddition.whenSpent addition,
                ManaUnit.sourceChoices = Production.sourceChoicesOf (ManaAddition.restriction addition) (Game.acquisitionOf source gs) source gs,
                ManaUnit.sourceLastExiled = Production.lastExiledWith (ManaAddition.restriction addition) Nothing (Game.acquisitionOf source gs) source gs,
                ManaUnit.producer = Production.producerOf sourceHere source gs,
                ManaUnit.undecided = False
              }
        adds addition
          | Foldable.notElem pid (Maybe.fromMaybe [] (Players.named resolutionReads gs (ManaAddition.player addition))) = [[]]
          | otherwise =
              let howMany = max 0 (Integer.toIntSaturating (Maybe.fromMaybe 0 (Quantity.evaluate (Projection.fullView gs) context gs source (ManaAddition.count addition))))
               in case Production.produced (Just controller) bound (Game.acquisitionOf source gs) source gs (ManaAddition.production addition) of
                    Production.Settles run -> [Foldable.concat (replicate howMany (fmap (unitOf addition) run))]
                    Production.Offers spread offered -> fmap (fmap (unitOf addition)) (Production.choicesOf howMany spread offered)
                    Production.PerSymbol symbols -> fmap (fmap (unitOf addition)) (Production.symbolRuns howMany symbols)
     in case Modal.forcedSelection every (Modal.Type.selection modal) of
          Nothing -> [[]]
          Just selection -> fmap Foldable.concat (traverse adds (Foldable.concatMap (Maybe.mapMaybe ManaAbility.manaProduced . reached) (Modal.modesClauses selection modal)))

-- The slot a one-object choice of a cost binds its object under
-- (Parun.Engine.Cost.payComponent's arms), and the axis its claim spends: a
-- removal, or Benthic Explorers' untap. manaSuppliesGiven's perCandidate prices
-- a yield reading it when it is the cost's only such choice.
pricedChoice :: CostComponent.CostComponent Keyword.Keyword -> Maybe (SlotName.SlotName, ClaimAxis.ClaimAxis)
pricedChoice component = case component of
  CostComponent.Sacrifice sacrifice | Sacrifice.count sacrifice == ObjectCount.Exactly (CostAmount.Fixed 1) -> Just (Binding.sacrificedPermanent, ClaimAxis.Removal Zone.Battlefield)
  CostComponent.ExilePermanents exiled | ExilePermanents.count exiled == 1 -> Just (Binding.exiledPermanent, ClaimAxis.Removal (ExilePermanents.zone exiled))
  CostComponent.TapPermanents turned | TapPermanents.count turned == CostAmount.Fixed 1, TapPermanents.becoming turned == TapState.Untapped -> Just (Binding.untappedPermanent, ClaimAxis.Untapping)
  _ -> Nothing

-- Does this mana addition read the slot, in its count or its production?
additionReads :: SlotName.SlotName -> ManaAddition.ManaAddition -> Bool
additionReads slot addition = Map.member slot (Slots.quantitySlots (ManaAddition.count addition)) || Map.member slot (Slots.productionSlots (ManaAddition.production addition))

-- The slot one mode's effects bind ahead of their first mana addition that a
-- later addition reads and manaSuppliesGiven prices (`revealed`), with the
-- filter its cards match: the payer reveals any number of cards from their own
-- hand (CR 701.20a). Parun.AbilitySlotLintSpec fences every other slot an
-- effect binds and a yield reads.
pricedEffectSlot :: [Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Maybe (SlotName.SlotName, Filter.Type.Filter Keyword.Keyword)
pricedEffectSlot effects =
  let earlier = Maybe.mapMaybe ManaAbility.slotSettled (takeWhile (Maybe.isNothing . ManaAbility.manaProduced) effects)
      yieldReads slot = Foldable.any (additionReads slot) (Maybe.mapMaybe ManaAbility.manaProduced effects)
   in case filter (yieldReads . fst) earlier of
        [(slot, Right (ObjectRef.ChosenCardInHand (ChosenCardInHand.MkChosenCardInHand (PlayerRef.Relative PlayerRelation.You) filter_ (HowMany.UpTo Nothing) Nothing), True))] -> Just (slot, filter_)
        _ -> Nothing

-- The payment slots of a cost a mana ability's yield may read and still be
-- supplied as manaSuppliesGiven prices it: perCandidate's one-object choice,
-- and removable's counters where the cost fixes how many. Parun.AbilitySlotLintSpec
-- fences every other.
pricedCostSlots :: Cost.Cost Keyword.Keyword -> Set.Set SlotName.SlotName
pricedCostSlots cost =
  let chosen = case Maybe.mapMaybe pricedChoice (Cost.components cost) of
        [(slot, _)] -> [slot]
        _ -> []
      counted = case ( do
                         CostComponent.RemoveCounters removal <- Cost.components cost
                         pure removal
                     ) of
        [CountersFromPermanents.MkCountersFromPermanents (ObjectCount.Exactly (CostAmount.Fixed _)) _ _ _ _] -> [Binding.removedCounters]
        _ -> []
   in Set.fromList (chosen <> counted)

-- Whether one clause of a mana option adds mana by CR 701.10f's doubling
-- (ManaProduction.Pooled), whose yield is the pool it is added to.
readsPool :: (Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card), a) -> Bool
readsPool (clause, _) =
  let poolProduction production = case production of
        ManaProduction.OfType _ -> False
        ManaProduction.OneOf _ -> False
        ManaProduction.AnyColor _ -> False
        ManaProduction.Chosen -> False
        ManaProduction.SnowSymbol -> False
        ManaProduction.Noted _ -> False
        ManaProduction.CouldProduce _ -> False
        ManaProduction.Pooled _ -> True
        ManaProduction.ProducedByTapped -> False
        ManaProduction.InCommanderIdentity -> False
        ManaProduction.Circled -> False
        ManaProduction.DraftNoted _ -> False
        ManaProduction.ColorAmong _ -> False
        ManaProduction.ManaCostOf _ -> False
   in Foldable.any (poolProduction . ManaAddition.production) (Maybe.mapMaybe ManaAbility.manaProduced (Foldable.toList (Clause.effects clause)))

-- CR 106.4: which players one AddMana's recipient reference names, for a mana
-- ability activated OFF THE STACK -- CR 605.3b's road, where the ability has no
-- object.
--
-- THE one resolver, read by both roads: Parun.Engine.Cost.tapForManaWith adds
-- each share to the players it names, and manaSuppliesGiven below keeps the
-- share that names the payer. They cannot disagree about whose pool a route
-- fills because there is one answer -- `spendableAmong` and
-- payableResolutionsGiven are the same arrangement.
--
-- Count.playersFor and not a fold of this module's own, so a reference means the
-- same thing here as it does under a Scope or a ManaCount. The perspective is
-- the ability's CONTROLLER (CR 109.5 / 110.2), which is what makes @Relative
-- You@ the controller rather than the permanent's owner.
--
-- `chosen` is the players the activation's own clauses have bound so far (CR
-- 608.2c / 608.2d): Spectral Searchlight's "Choose a player. That player adds"
-- is an @InSlot@ over the slot its ChoosePlayer filled. The payment passes what
-- the clauses before the addition bound; the supply model passes the payer for
-- each slot the payer could choose themself into.
--
-- Unanswerable reads as NOBODY rather than as everybody: a reference this path
-- cannot resolve puts its mana in no pool, which is the honest answer and loses
-- nothing the rules give.
--
-- The context carries NO SOURCE, so a reference reading a slot off the source
-- object -- EachPlayerExcept, EachOpponentExcept -- names nobody here, and so do
-- the ones naming an OBJECT slot (HolderOfBound, ChosenPlayerOfBound, Attacking),
-- the injected view being Nothing. CR 605.1a
-- leaves a mana ability no target to have bound one. MTGJSON's dump of
-- 2026-08-23, activated lines matching "(controller|owner|player|opponent|they)
-- adds": the mana abilities among them are Spectral Searchlight and Valleymaker
-- (a chosen player) and Yurlok of Scorch Thrash and Rafi, Retro Racer (each
-- player); every other hit targets. A mana ability adding to "that creature's
-- controller" would refute this.
-- EachPlayerExcept matters most: Count.playersFor's arm reads "a slot naming
-- nobody excludes nobody" off a LIVE source and answers EVERY player, which
-- would put the excluded seat's share in manaSuppliesGiven's count of the
-- payer's supply. Parun.ManaSpec's "CR 605.3b an off-stack mana ability's
-- EachPlayerExcept names nobody" is the proof.
recipientsOf :: PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set PlayerId.PlayerId) -> GameState.GameState -> PlayerRef.PlayerRef -> [PlayerId.PlayerId]
recipientsOf controller chosen gs ref =
  Maybe.fromMaybe
    []
    (Count.playersFor (const Nothing) ((Filter.contextIn gs (Just controller) Nothing) {Filter.slotPlayers = chosen}) gs ref)

-- CR 116.2c: one mana Channel's special action adds. CR 106.3 makes Channel its
-- source (ManaAdded.source); Channel is not snow and has chosen and exiled
-- nothing, so ManaUnit's facts about a source are all empty.
lifeForManaUnit :: ManaType.ManaType -> ManaUnit.ManaUnit
lifeForManaUnit = ManaUnit.plain

setPool :: PlayerId.PlayerId -> Mana.Mana -> GameState.GameState -> GameState.GameState
setPool pid pool gs = gs {GameState.manaPool = Map.insert pid pool (GameState.manaPool gs)}

addMana :: PlayerId.PlayerId -> [ManaUnit.ManaUnit] -> GameState.GameState -> GameState.GameState
addMana pid units gs =
  let Mana.MkMana existing = Game.poolOf pid gs
   in setPool pid (Mana.MkMana (existing <> units)) gs

-- CR 106.13: the losing players' pools empty and every unit they held is put into
-- each gaining player's pool -- Drain Power's "that player loses all unspent mana
-- and you add the mana lost this way", which rule 106.13 names as the only card
-- that does it.
--
-- WHOLE ManaUnits, which is the rule's second sentence: "which permanents,
-- spells, and\/or abilities produced that mana are unchanged, as are any
-- restrictions or additional effects associated with any of that mana." Nothing
-- is re-derived, so the CR 106.3 production tags, the CR 106.4 retention and both
-- of CR 106.6's clauses arrive as they left. Counting the types and adding that
-- much mana instead would launder all four; Parun.ManaSpec's snow assertion is
-- what proves it does not.
--
-- EMPTY FIRST, then add, which is how CR 106.13's parenthetical -- "note that
-- these may be the same player" -- comes out as a no-op rather than a doubling.
--
-- Every gainer receives the whole batch. No card writes more than one of either
-- side (rule 106.13 closes the category at one card), so nothing reaches the
-- reading where that would mint mana.
--
--
-- CR 614.1a: a unit whose loss is replaced (`replacedLoss`) is not lost, so it
-- stays where it is as what it became and is not among "the mana lost this
-- way".
--
-- CR 106.13: nothing is retyped as it arrives, False Dawn included
-- (docs/decisions/whether-false-dawn-retypes-the-mana-drain-power-moves.md).
--
-- Pure; moveMana below is the road that asks CR 616.1's choices and charges for
-- the loss.
movedMana :: LossChoices -> [PlayerId.PlayerId] -> [PlayerId.PlayerId] -> GameState.GameState -> GameState.GameState
movedMana answers losers gainers gs =
  let split pid = partitionLoss (replacedLoss answers pid gs) (Production.unitsOf (Game.poolOf pid gs))
      moved = Foldable.concatMap (snd . split) losers
      emptied = Foldable.foldl' (\g pid -> setPool pid (Mana.MkMana (fst (split pid))) g) gs losers
   in Foldable.foldl' (\g pid -> addMana pid moved g) emptied gainers

-- CR 106.13's move whole: the transfer above, and the life a player-axis static
-- charges for it. The rule and Drain Power's Oracle text both say the targeted
-- player LOSES that mana, which is the word Yurlok of Scorch Thrash reads, so
-- this is emptyManaPools' charge, of what the move took, read on the state the
-- move happens in. A self-targeted Drain Power still charges: the mana is lost
-- before it is added back.
--
-- Answers how much mana the losers lost between them, a unit a CR 614.1a
-- replacement keeps in the pool not counting (Pygmy Hippo's "the amount of
-- mana that player lost this way").
moveMana :: Settle.Settle -> [PlayerId.PlayerId] -> [PlayerId.PlayerId] -> Game.Type.Game Natural.Type.Natural
moveMana settle losers gainers = do
  gs <- State.get
  answers <- chooseLossReplacements (fmap (\pid -> (pid, Production.unitsOf (Game.poolOf pid gs))) losers)
  let lostBy pid = Natural.length (snd (partitionLoss (replacedLoss answers pid gs) (Production.unitsOf (Game.poolOf pid gs))))
  State.modify' (movedMana answers losers gainers)
  chargeForLostMana settle gs (Map.fromList (fmap (\pid -> (pid, lostBy pid)) losers))
  pure (Foldable.sum (fmap lostBy losers))

-- | CR 616.1: the type each open choice among loss replacements settled on,
-- keyed by the player and the types on offer. A key absent is no choice made,
-- read as the first type offered: right wherever one type is on offer.
type LossChoices = Map.Map (PlayerId.PlayerId, NonEmpty.NonEmpty ManaType.ManaType) ManaType.ManaType

-- CR 614.1a / Ozai, the Phoenix King: the unit as it stays in this player's
-- pool where a replacement effect applies to its loss, Nothing where the loss
-- stands. Only the TYPE changes: the tags, the restriction and the riders stay
-- (CR 106.6, and the card's ruling on restrictions and riders).
replacedLoss :: LossChoices -> PlayerId.PlayerId -> GameState.GameState -> ManaUnit.ManaUnit -> Maybe ManaUnit.ManaUnit
replacedLoss answers pid gs =
  let becomes = PlayerEffect.lostManaBecomes pid gs
      settled offered = Map.findWithDefault (NonEmpty.head offered) (pid, offered) answers
   in \unit -> fmap (\offered -> unit {ManaUnit.manaType = settled (fmap fst offered)}) (NonEmpty.nonEmpty (becomes unit))

-- The units a loss leaves in the pool, as what they became, and the units it
-- takes.
partitionLoss :: (ManaUnit.ManaUnit -> Maybe ManaUnit.ManaUnit) -> [ManaUnit.ManaUnit] -> ([ManaUnit.ManaUnit], [ManaUnit.ManaUnit])
partitionLoss replaced = Either.partitionEithers . fmap (\unit -> maybe (Right unit) Left (replaced unit))

-- CR 616.1: each player about to lose these units chooses which replacement
-- effect applies wherever two would make the mana different types (Ozai, the
-- Phoenix King beside Horizon Stone), in APNAP order. ONE choice per set of
-- types on offer and not one per unit, the loss being one event
-- (docs/decisions/two-that-mana-becomes-replacements-are-chosen-between-once-for-the-pool.md).
-- Elided at one type, the effects being indistinguishable.
-- Prompt.ChooseManaType carries it, the type being all that tells the effects
-- apart, with the object whose effect is offered first as its source. The APNAP
-- order is a FENCE: no assertion tells two players' choices apart.
chooseLossReplacements :: [(PlayerId.PlayerId, [ManaUnit.ManaUnit])] -> Game.Type.Game LossChoices
chooseLossReplacements atRisk = do
  gs <- State.get
  let order = Game.apnapOrder gs
      offers (pid, units) = fmap (\offered -> (pid, offered)) (ListUtils.nubOrd (filter ((> 1) . NonEmpty.length) (Maybe.mapMaybe (NonEmpty.nonEmpty . PlayerEffect.lostManaBecomes pid gs) units)))
  fmap Map.fromList . Traversable.for (Foldable.concatMap offers (List.sortOn (\row -> List.elemIndex (fst row) order) atRisk)) $ \(pid, offered) -> do
    let types = fmap fst offered
    picked <- case Maybe.mapMaybe snd (NonEmpty.toList offered) of
      [] -> pure Nothing
      source : _ -> Game.chooseAmong (\decider who -> Prompt.ChooseManaType decider who source) pid (NonEmpty.toList types)
    pure ((pid, types), Maybe.fromMaybe (NonEmpty.head types) picked)

-- CR 500.5: as a step or phase ends, any unspent mana left in a player's mana
-- pool empties -- a turn-based action that does not use the stack (CR 703.4q).
-- CR 106.4 supplies the wording every card that stops it is templated on: the
-- player is said to LOSE this mana.
--
-- Being a turn-based action does not put it in Engine.runTurnBasedActions, which
-- handles a step's OPENING: CR 703.4q's own moment is the step's end, so
-- Engine.runStep calls this there instead.
--
-- The RETENTION check lives here rather than at that call site, because it is
-- part of the turn-based action and not part of the moment: CR 500.5 names one
-- action, and which mana it takes belongs to the action.
--
-- TWO CARRIERS, and a unit either of them keeps is kept. The CR 613.11
-- player-axis one is asked per player and then per unit, through a typed
-- question (PlayerEffect.keepsUnspentMana) that never reveals which effect
-- answered it -- per unit because a card may name only some of the mana:
-- Upwelling keeps every type, Omnath, Locus of Mana only green. The per-player
-- question is asked ONCE and its predicate applied to that player's units,
-- which is the shape keepsUnspentMana's argument order is built for. The other
-- carrier is the UNIT itself (Parun.Types.ManaRetention), which is where a
-- clause naming the mana one ability just added has to live -- Shizuko, Caller
-- of Autumn's "they don't lose THIS mana" says different things about two manas
-- of one pool, so no widening of the player-axis filter can express it.
--
-- A DISJUNCTION over the two, for keepsUnspentMana's own reason: two retention
-- effects that name different mana are not in conflict, and CR 613.11's
-- timestamp order has nothing to order here.
--
-- A player left with nothing is DROPPED from the map rather than left holding an
-- empty pool: absent already means an empty pool (Game.poolOf), so keeping the
-- key would give the same state two spellings.
--
-- `gs` is the state as the step ends, so the effect is read at that moment -- an
-- Upwelling that left the battlefield during the step is simply not there.
--
-- CR 614.1a: a unit neither carrier keeps is about to be LOST, and a
-- replacement of that loss (`replacedLoss`, Ozai, the Phoenix King) leaves it
-- in the pool as another type. Asked only of such a unit: kept mana is not
-- lost, so Upwelling's stays the colour it was beside an Ozai.
emptiedManaPools :: LossChoices -> GameState.GameState -> GameState.GameState
emptiedManaPools answers gs =
  let retain pid pool = case Maybe.mapMaybe (\unit -> if keepsAtStepEnd gs pid unit then Just unit else replacedLoss answers pid gs unit) (Mana.unwrap pool) of
        [] -> Nothing
        kept -> Just (Mana.MkMana kept)
   in gs {GameState.manaPool = Map.mapMaybeWithKey retain (GameState.manaPool gs)}

-- CR 500.5: the units of this player's pool that would leave it were the current
-- step or phase to end now, as they stand once the durations ending with it have
-- (CR 500.5a), in Engine.endPhase's order. A unit a replacement keeps as another
-- type (CR 614.1a) does not leave.
emptying :: PlayerId.PlayerId -> GameState.GameState -> [ManaUnit.ManaUnit]
emptying pid gs =
  let phase = TurnRegisters.phase (GameState.turn gs)
      endPhase ending = endRetentionAtEndOf ending . Expiry.dropAtEndOf ending
      expired = maybe id endPhase (Turn.phaseEndingAt phase) (Expiry.dropAtEndOf (PhaseSelector.Step phase) gs)
      unkept = filter (not . keepsAtStepEnd expired pid) (Production.unitsOf (Game.poolOf pid expired))
   in -- Views are built often, so an empty pool sweeps nothing.
      if Foldable.null (Production.unitsOf (Game.poolOf pid gs)) then [] else snd (partitionLoss (replacedLoss Map.empty pid expired) unkept)

-- CR 500.5: does either retention carrier keep this unit as a step or phase
-- ends?
keepsAtStepEnd :: GameState.GameState -> PlayerId.PlayerId -> ManaUnit.ManaUnit -> Bool
keepsAtStepEnd gs pid unit = PlayerEffect.keepsUnspentMana pid gs unit || ManaUnit.retention unit /= ManaRetention.Ordinary

-- CR 703.4q's turn-based action whole: the sweep above, and CR 119.3's life loss
-- a player-axis static may charge for it (Yurlok of Scorch Thrash, "a player
-- losing unspent mana causes that player to lose that much life"). THE road the
-- engine takes -- `emptiedManaPools` is only its mana half, so no boundary can
-- take the mana without charging for it.
--
-- HOW MUCH is counted off the sweep rather than off the pool, which is what puts
-- retained mana outside the charge: a unit Upwelling or a CR 500.5a retention
-- keeps was never lost, and rule 106.4's "the player is said to lose this mana"
-- is what the sentence reads.
--
-- ONE loss per player, of the whole amount, which is Yurlok's own ruling ("the
-- loss of life happens at the same time the mana is lost") and why
-- PlayerEffect.losesLifeForUnspentMana is a Bool: a second Yurlok charges
-- nothing more. Every player's is one event (CR 500.5), settled together
-- (Event.loseTogether): the scenario
-- cr-614-5-enduring-angel-replaces-both-teammates-losses-for-the-unspent-mana-one-step-takes
-- proves it.
--
-- The state the effect is read on is the one the step ENDS in, as the sweep
-- reads it, so a Yurlok that left during the step charges nobody.
-- Carrying CR 119.3's ByEffect: this is an effect's loss and not a payment's, so
-- a row scoped to a payment does not reach it.
emptyManaPools :: Settle.Settle -> Game.Type.Game ()
emptyManaPools settle = do
  gs <- State.get
  answers <- chooseLossReplacements (Map.toList (Map.mapWithKey (\pid -> filter (not . keepsAtStepEnd gs pid) . Mana.unwrap) (GameState.manaPool gs)))
  State.modify' (emptiedManaPools answers)
  swept <- State.get
  let sizeOf pool = Natural.length (Mana.unwrap pool)
      lostBy pid before = Natural.minusSaturating (sizeOf before) (maybe 0 sizeOf (Map.lookup pid (GameState.manaPool swept)))
  chargeForLostMana settle gs (Map.mapWithKey lostBy (GameState.manaPool gs))

-- The charge both roads share: each player who lost a nonzero amount, and on
-- whom `gs` (the state the loss happened in) has the static, loses that much
-- life. `settle` is Event.drawSeries', for the draws Lich makes in place of
-- a gain made in the loss's place.
chargeForLostMana :: Settle.Settle -> GameState.GameState -> Map.Map PlayerId.PlayerId Natural.Type.Natural -> Game.Type.Game ()
chargeForLostMana settle gs losses =
  let charged pid lost = lost /= 0 && PlayerEffect.losesLifeForUnspentMana pid gs
   in Monad.void . Event.simultaneously $ Event.loseTogether settle LifeLossCause.ByEffect (Seq.singleton <$> Map.filterWithKey charged losses)

-- CR 514.2: "all 'until end of turn' and 'this turn' effects end", during the
-- cleanup step. A unit's retention is such an effect, so it ends here -- and the
-- mana itself does NOT: this only clears the duration, and the CR 500.5 sweep at
-- the next step or phase END is what then takes the mana.
--
-- ONE caller, Engine.cleanupSecondAction, which pairs this with
-- Expiry.dropAtCleanup and with Damage.removeAllDamage as CR 514.2's other half.
-- The cleanup step's turn-based actions and CR 500.11's skip of the whole ending
-- phase both go through it, so the three never come apart.
--
-- Here rather than in Parun.Engine.Expiry, which sweeps the carriers keyed by a
-- Parun.Types.Expiry: a mana unit carries none, and the pool is this module's.
-- The two are one simultaneous turn-based action either way, and nothing runs
-- between them.
--
-- Rewrites every unit rather than filtering: CR 514.2 ends the retention, it
-- does not remove the mana, so a retained unit becomes an ordinary one and stays
-- in the pool for the rest of the step.
--
-- BLANKET over the arms, not ManaRetention.UntilEndOfTurn-specific, and that is
-- a decision rather than an oversight: CR 514.2 is the backstop for any
-- retention still standing at cleanup, and it stays one even now that every road
-- out of a combat phase ends an UntilEndOfCombat retention as the phase goes
-- (Engine.endPhase) -- a turn can end while a combat phase is still under way
-- (CR 725.1d), and CR 500.8 lets a combat phase be added anywhere. -Werror
-- cannot see the arm list here, the record update naming no constructor.
endManaRetention :: GameState.GameState -> GameState.GameState
endManaRetention gs =
  let ordinary unit = unit {ManaUnit.retention = ManaRetention.Ordinary}
      ended pool = Mana.MkMana (fmap ordinary (Mana.unwrap pool))
   in gs {GameState.manaPool = fmap ended (GameState.manaPool gs)}

-- CR 500.5a, repeated by CR 511.2: an "until end of combat" retention ends as
-- the combat PHASE ends. endManaRetention's shape one rule over -- it ends the
-- retention and takes no mana, and the CR 500.5 sweep (emptyManaPools) that
-- every caller runs after this is what then empties the pool.
--
-- Takes the window that is ending rather than being a bare
-- endCombatManaRetention, so its three callers spell it exactly as they spell
-- Expiry.dropAtEndOf beside it: Engine.endStep for a combat phase whose
-- last step ended, and Parun.Engine.Resolve's CR 725.1d and CR 725.2d arms for
-- one ended part-way through with no last step to ask.
--
-- EQUALITY on the selector, not Turn.inWindow's containment, for exactly
-- dropAtEndOf's reason: containment would end the retention as the first combat
-- STEP ended, which is the reading CR 500.5a exists to deny.
--
-- Only ManaRetention.UntilEndOfCombat, so a CR 514.2 retention outlives a combat
-- phase in the same turn.
endRetentionAtEndOf :: PhaseSelector.PhaseSelector -> GameState.GameState -> GameState.GameState
endRetentionAtEndOf ending gs =
  let ends retention = case retention of
        ManaRetention.UntilEndOfCombat -> ending == PhaseSelector.CombatPhase
        ManaRetention.UntilEndOfTurn -> False
        ManaRetention.Ordinary -> False
      ordinary unit = if ends (ManaUnit.retention unit) then unit {ManaUnit.retention = ManaRetention.Ordinary} else unit
      ended pool = Mana.MkMana (fmap ordinary (Mana.unwrap pool))
   in gs {GameState.manaPool = fmap ended (GameState.manaPool gs)}

-- Objects with a mana ability this player could activate right now: their own
-- permanents and their own cards in a hand, a graveyard, the command zone or
-- exile (CR 602.2, 113.6j), and another player's permanent whose ability says
-- any player may activate it (CR 602.1b). CR 109.4a and CR 113.8 make the
-- player activating it the ability's controller either way.
--
-- ONE control-grant walk and ONE whole-board projection for the whole sweep,
-- threaded into every question asked of every permanent -- the hoist
-- Sba.performStateBasedActions takes for the CR 704.3 sweep and
-- Projection.controls takes for the grant list. Unhoisted,
-- each candidate cost several fresh Projection.gathers plus a fresh grant walk,
-- which made a function the priority loop reaches at every boundary quadratic in
-- the battlefield (#200).
--
-- Projection.projectGiven carries the snapshot argument. It holds here because
-- this is a pure function of one GameState: nothing can move between the
-- projection and its uses, and Parun.Engine.Cost.payMana's loop -- the one
-- caller that DOES change the state, by tapping -- takes a fresh State.get on
-- every pass.
manaSources :: Capacity -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
manaSources capacity pid gs =
  let (pcs, off) = Projection.projectBoard gs
   in manaSourcesGiven Set.empty capacity (Projection.controlGrants gs) pcs off (PlayerEffect.applying pid gs) pid gs

-- `inFlight` is CR 605.3c's narrowing, applied HERE beside CR 118.3's gate
-- rather than by the caller, because the two are one question: a permanent is a
-- source when some route of it is both payable and not already mid-activation.
-- Filtering the answer by object instead would take a permanent's OTHER mana
-- ability off a window its first one opened -- Skyshroud Elf is the printing,
-- and scenario mana/cr-605-3c-the-elf-s-other-mana-ability-pays-for-this-one-the-rule-excluding-only-the-ability is what proves it.
--
-- `effects` is `pid`'s PlayerEffect.applying list on `gs`, like `grants`,
-- `pcs` and `off` (candidatesGiven's) a read of that same state.
manaSourcesGiven :: InFlight -> Capacity -> [Projection.ControlGrant] -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
manaSourcesGiven inFlight capacity grants pcs off effects pid gs =
  let -- A route answered 0 is no route at all, so a permanent whose every
      -- route is refused is not a source -- Phyrexian Tower's "{T}, Sacrifice a
      -- creature" with no creature to give (CR 118.3), a tapped Forest's "{T}"
      -- (CR 107.5), a sick Llanowar Elves' (CR 302.6). Asked of the ROUTES
      -- rather than the options, since a colour choice cannot change what the
      -- activation charges.
      --
      -- PER ROUTE and not once for the permanent, which is CR 106.12's
      -- narrowing: "tap for mana" is an activation whose cost includes {T}, and
      -- the tap and sickness rules reach only such a cost. A Blood Pet is a
      -- black source while tapped and on the turn it arrives, because
      -- "Sacrifice this creature: Add {B}" is neither (#1116).
      isSource oid = Foldable.any (\(cost, restrictions, ability, _) -> Maybe.isJust (routeAccess (mayTakeRoute (Set.member oid mine || Set.member oid owned) pid oid gs) (borrowed oid) cost ability) && not (inFlightRoute inFlight oid ability) && Activations.times (capacity ForOffer pcs pid oid cost restrictions ability gs) > 0) (Production.manaRoutesOfGiven (Just pid) (Production.sourceProjection routesBoard oid gs) oid gs)
      -- CR 602.2's permission past control: the {T} routes an effect lets
      -- this player tap for mana (`borrowed`, Piracy).
      borrowed = PlayerEffect.tapForManaGrants effects gs
      MkCandidates own others offBoard routesBoard = candidatesGiven grants pcs off pid gs
      mine = Set.fromList own
      owned = Set.fromList offBoard
      -- CR 724.7, in the one form a card prints it: Word of Command's "the
      -- player can activate mana abilities only if they're from lands that
      -- player controls". Read off the control row rather than from the
      -- resolving effect, so this stays a question about the PLAYER; every
      -- uncontrolled player and every CR 724.1 control answers False and the
      -- filter is the identity.
      --
      -- Rule 724.7's other half -- "and only if mana they produce is spent to
      -- ... play that card" -- is the payment's (Cost.payManaWindowThen, and
      -- Cost.reverseAmong for a cast taken back).
      --
      -- The types are the PROJECTED ones (CR 613), so a Song of the Dryads'd
      -- Sol Ring is a land here and a Dryad Arbor is one too.
      -- Projected here where the caller handed in no board (Cost.tapForManaWith's
      -- gate), or a land's mana ability costing mana could not be paid for; the
      -- scenario
      -- cr-724-7-word-of-command-keeps-a-land-tapped-for-another-lands-mana-ability
      -- proves it.
      landsOnly = Decide.landManaOnly pid gs
      isLand oid = Set.member CardType.Land (PC.cardTypes (Maybe.fromMaybe (Projection.project oid gs) (Map.lookup oid pcs)))
   in filter (\oid -> isSource oid && (not landsOnly || (isLand oid && Set.member oid mine))) (own <> others <> offBoard)

-- | CR 602.2's candidates manaSourcesGiven asks of their routes, and the board
-- it reads those routes on.
data Candidates = MkCandidates
  { -- | What this player controls.
    candidatesOwn :: [ObjectId.ObjectId],
    -- | A permanent someone else controls, asked of its routes open to this
    -- player (CR 602.1b) and of the {T} routes an effect lets them tap.
    candidatesOthers :: [ObjectId.ObjectId],
    -- | This player's off-battlefield cards, activated as their owner (CR
    -- 108.4a), offering only the routes functioning where they are
    -- (manaRoutesOfGiven): Activatable.activationSourcesGiven's list for the
    -- stack.
    candidatesOffBoard :: [ObjectId.ObjectId],
    -- | `pcs` beside `off`, the off-battlefield cards' map.
    candidatesBoard :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics
  }

-- | `pid`'s Candidates on `gs`, whose control grants and projection `grants`
-- and `pcs` are, and `off` its Projection.projectOffBoard map: one gather for
-- every off-battlefield card, each projected only once read, which the legal
-- menu hands in from its Snapshot rather than gathering again (#10802).
candidatesGiven :: [Projection.ControlGrant] -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> GameState.GameState -> Candidates
candidatesGiven grants pcs off pid gs =
  let own = Projection.controlsGiven grants pid gs
      mine = Set.fromList own
      offBoard = Game.activationZoneMembers pid gs
   in MkCandidates
        { candidatesOwn = own,
          candidatesOthers = filter (\x -> Set.notMember x mine) (Set.toList (GameState.battlefield gs)),
          candidatesOffBoard = offBoard,
          candidatesBoard = Map.union pcs off
        }

-- CR 602.2's permission over one mana route: whoever its ability's activator
-- admits (`mayTake`, mayTakeRoute; CR 602.1b, Mana Cache) or, where an effect
-- lets them tap the permanent for mana (`borrowed`,
-- PlayerEffect.tapForManaGrants), anyone taking one whose cost includes {T} (CR
-- 106.12, Piracy). CR 305.6's intrinsic route has no ability and costs {T}.
-- Whoever takes it controls it (CR 109.4a, CR 113.8), so the mana is theirs.
--
-- Nothing where the route is refused; otherwise the CR 106.6 restriction the
-- permission adds to the mana, Nothing for none. Taken under a grant, the mana
-- carries the grant's restriction beside its producer's (`restrictUnit`).
--
-- Unprinted: a choice between two grants whose restrictions differ; the first
-- is taken. Parun.CardSpec's "CR 106.6 no card writes a second tap-for-mana
-- restriction" keeps it out of card data.
routeAccess :: (Activator.Activator -> Bool) -> [Maybe ManaRestriction.ManaRestriction] -> Cost.Cost Keyword.Keyword -> Maybe (ActivatedAbility.ActivatedAbility c g) -> Maybe (Maybe ManaRestriction.ManaRestriction)
routeAccess mayTake borrowed cost ability
  | mayTake (maybe (Activator.Related PlayerRelation.You) ActivatedAbility.activator ability) = Just Nothing
  | Foldable.elem CostComponent.TapThis (Cost.components cost) = case borrowed of
      grants | Foldable.any Maybe.isNothing grants -> Just Nothing
      grant : _ -> Just grant
      [] -> Nothing
  | otherwise = Nothing

-- CR 106.6 / 106.6a: every unit of the yield also carries this restriction.
restrictMana :: ManaRestriction.ManaRestriction -> Mana.Mana -> Mana.Mana
restrictMana extra = Mana.MkMana . fmap (restrictUnit extra) . Production.unitsOf

-- CR 106.6: the grant's restriction, kept beside the producer's rather than
-- met into one record, which loses Cultivator Drone's "or pay a cost that
-- contains {C}" under Piracy.
-- data/scenarios' "CR 106.6 Cultivator Drone mana tapped under Piracy casts a
-- colored spell costing {C}" proves the conjunction, "CR 106.6 Cultivator Drone
-- mana tapped under Piracy cannot pay a {C} activation" that neither clause
-- reaches past the other, and "CR 106.6 mana alice taps from bob's Mishra's
-- Workshop under Piracy" the producer's half.
restrictUnit :: ManaRestriction.ManaRestriction -> ManaUnit.ManaUnit -> ManaUnit.ManaUnit
restrictUnit extra unit = unit {ManaUnit.restrictions = Set.insert extra (ManaUnit.restrictions unit)}

-- Does this route's ability name someone besides its controller (CR 602.1b)?
namesAnother :: Maybe (ActivatedAbility.ActivatedAbility c g) -> Bool
namesAnother = maybe False ((/= Activator.Related PlayerRelation.You) . ActivatedAbility.activator)

-- routeAccess's `mayTake` for `pid`. `controls` is the default's answer, asked
-- only for it, so a caller may pass it lazily.
mayTakeRoute :: Bool -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Activator.Activator -> Bool
mayTakeRoute controls pid oid gs activator
  | activator == Activator.Related PlayerRelation.You = controls
  | otherwise = maybe False (\usual -> Players.activatorPermits (\x -> Projection.controllerOf x gs) activator usual oid pid gs) (Projection.controllerOf oid gs)

-- What ONE mana must be to satisfy one typed symbol of a cost: one of these mana
-- types, carrying at least these production-time tags.
--
-- A SET of types rather than a single one, because CR 107.4e's hybrid symbol can
-- be paid in one of two ways. A plain `{R}` is the singleton case, so every
-- payment path below reads one shape and none cases on hybrid-ness.
--
-- The TAGS are CR 107.4h's {S}, a second axis rather than more types: the symbol
-- constrains how the mana was PRODUCED and not what it is. Empty for every other
-- symbol, which is what keeps them all indifferent to how their mana was made.
--
-- GENERIC is a third axis, set by anyTypeDemand and a confined X: CR 107.4b's
-- generic mana, which mana CR 106.6 bars from it cannot serve (Jegantha, the
-- Wellspring).
--
-- ACTUAL is the fourth, set by a confined X alone (ManaSymbol.ConfinedX): the
-- types are what the mana must BE, not what it may be spent as, since CR
-- 609.4b's spend-as-though leaves what was actually spent unchanged.
-- docs/decisions/whether-spend-as-though-reaches-a-spend-only-on-x-restriction.md.
--
-- ENDLESS is the fifth, set by ManaSymbol.Endless alone: any number of this
-- demand at once, which only `sourceEndless`'s mana serves (`owedPast`).
data Demand = MkDemand
  { demandTypes :: Set.Set ManaType.ManaType,
    demandTags :: Set.Set ProductionTag.ProductionTag,
    demandGeneric :: Bool,
    demandActual :: Bool,
    demandEndless :: Bool
  }
  deriving (Eq, Ord, Show)

-- A type some typed demand names, and whether as the mana is actually made
-- (`demandActual`) rather than as it may be spent: what `sourceOptions`'
-- exclusive groups count their blocks against.
type Need = (ManaType.ManaType, Bool)

-- ONE mana the player could put toward a cost, as what it could be: the types it
-- might have, the tags it would carry, and WHICH of the board's payments CR
-- 106.6 lets it be spent on. A pool unit is the settled case (its type is
-- already fixed); an untapped source is the open one, where the choice has not
-- been made yet.
--
-- The RESTRICTION is carried as the SET of payments that admit it, rather than
-- as the restriction itself or as a Bool, because a board holds more than one
-- payment: the cost being paid, and every nested mana ability's own activation
-- cost (CR 602.2b, CR 605.3a). A Bool can only answer about one of them, and
-- answering "restricted, so no" for the others refused Omen Hawker's {C} into
-- Chromatic Star's {1}; see #2239. The set is finite and small --
-- payableResolutionsGiven builds it from the outer subject plus one
-- PaymentSubject.Activating per source -- so `admits` asks a membership rather
-- than re-reading a filter per demand, and `admitsUnder` stays the one reader of
-- a unit's restrictions (ManaUnit.restrictions).
data Supply = MkSupply
  { -- | The types the mana may be spent as, a set for each color somebody else
    -- could pick for it (`supplyUndecided`), every one of which has to serve;
    -- one set where nobody does.
    supplyTypes :: Set.Set (Set.Set ManaType.ManaType),
    -- | The types the mana is, or could be made as: `supplyTypes` before CR
    -- 609.4b rewrites it to what the mana may be spent as.
    supplyMade :: Set.Set ManaType.ManaType,
    -- | CR 105.4 / 109.5: which of `supplyMade` it is made as is another
    -- player's pick and not the payer's (Production.undecided).
    supplyUndecided :: Bool,
    supplyTags :: Set.Set ProductionTag.ProductionTag,
    supplyAdmits :: Set.Set PaymentSubject.PaymentSubject,
    -- | CR 107.4b: the mana may pay generic mana (paysGeneric).
    supplyGeneric :: Bool
  }
  deriving (Eq, Ord, Show)

-- Could this one mana serve that one demand? The ONE relation both payment and
-- payability read, so the two can never disagree about it.
--
-- Types INTERSECT -- the supply need only be able to be one of the demanded
-- types, whichever color another player picks for it -- while tags are a
-- SUPERSET: CR 107.4h demands mana from a snow source, and a mana that is not
-- from one cannot become so. A supply carrying a tag nothing asked for is no
-- worse for it.
--
-- GENERIC is the one part of CR 106.6 read here, since it is a question about
-- the symbol rather than the payment: Jegantha, the Wellspring's mana serves no
-- generic demand.
--
-- A mana whose color another player picks is held to one demand whatever the
-- pick; canPayCommittingGiven asks again with each pick seen (`sourceDecided`).
--
-- The RESTRICTION is otherwise not read here: a demand carries no record of which payment
-- it belongs to, and that is what CR 106.6 asks about.
-- payableResolutionsGiven's `admits` is where the two meet, pairing a demand
-- with the payment it belongs to before asking `supplyAdmits`.
serves :: Supply -> Demand -> Bool
serves supply demand =
  Foldable.all (not . Set.disjoint (demandTypes demand)) (if demandActual demand then madeWays supply else supplyTypes supply)
    && Set.isSubsetOf (demandTags demand) (supplyTags supply)
    && (supplyGeneric supply || not (demandGeneric demand))
    && not (demandEndless demand)

-- `supplyMade`, one set for each pick another player has (`supplyTypes`'s
-- shape).
madeWays :: Supply -> Set.Set (Set.Set ManaType.ManaType)
madeWays supply = if supplyUndecided supply then Set.map Set.singleton (supplyMade supply) else Set.singleton (supplyMade supply)

-- CR 106.6 / 107.4b: may this unit pay generic mana?
paysGeneric :: ManaUnit.ManaUnit -> Bool
paysGeneric = Foldable.all ManaRestriction.paysGeneric . ManaUnit.restrictions

-- CR 106.6, split over one player's pool: the units this payment may draw on,
-- and the ones it may not. Built on `admitsUnder` below, which is THE one reader
-- of a unit's restrictions (ManaUnit.restrictions), so payment and payability cannot disagree
-- about which mana is available -- the reason `serves` just above gives for
-- being one relation.
--
-- `subject` is WHAT the payment is for (Parun.Types.PaymentSubject), which is the
-- question CR 106.6's restrictions ask: Mishra's Workshop's mana admits CR
-- 601.2h's cast, Omen Hawker's admits CR 602.2b's activation and Overgrown
-- Zealot's admits CR 116.2b's turn-face-up, each under its own predicate. A
-- payment that is none of those -- a special action no rider names, a combat
-- toll, CR 118.12's resolution-time payment -- can spend no mana a permission
-- restricts, since no clause in the vocabulary names it, and any mana a
-- prohibition restricts (Parun.Types.ManaRestriction.prohibits).
--
-- A SPLIT rather than a filter, because the withheld units are still in the pool
-- (CR 106.4): Parun.Engine.Cost.payMana puts them back beside whatever the
-- payment left, so mana a cost could not use is mana the next cost still has.
--
-- The perspective is the PAYER (CR 109.5's "you"), which is who the spell's
-- controller is at CR 601.2h and the ability's at CR 602.2b. A restriction that
-- reads the SOURCE reads it through the values production baked onto the unit
-- (Parun.Types.ManaUnit.sourceChoices), never by looking the source up:
-- Pillar of Origins' "of the chosen type" is the printing that wants one, and
-- Ice Cauldron's "the last card exiled with this artifact" the second
-- (Parun.Types.ManaUnit.sourceLastExiled).
spendableFor :: PaymentSubject.PaymentSubject -> ManaCost.ManaCost -> PlayerId.PlayerId -> GameState.GameState -> ([ManaUnit.ManaUnit], [ManaUnit.ManaUnit])
spendableFor subject cost pid gs = spendableAmong subject cost pid gs (Production.unitsOf (Game.poolOf pid gs))

-- The same split asked of units that are NOT in the pool: what an untapped
-- source's yield would be worth to this payment. CR 605.3b's mana ability adds
-- its mana inline, restriction and all (manaOptionsOfGiven's stamp), so
-- Parun.Engine.Cost's payment road has to ask this of a yield before spending it.
spendableAmong :: PaymentSubject.PaymentSubject -> ManaCost.ManaCost -> PlayerId.PlayerId -> GameState.GameState -> [ManaUnit.ManaUnit] -> ([ManaUnit.ManaUnit], [ManaUnit.ManaUnit])
spendableAmong subject cost pid gs = List.partition (admitsUnder subject cost pid gs)

-- CR 106.6 asked of ONE payment: may this mana be spent on it? THE one reader of
-- a unit's restrictions (ManaUnit.restrictions), which is what keeps the payment road
-- (`spendableAmong` above) and the offer road (payableResolutionsGiven's
-- `supplyAdmits`) from ever disagreeing -- the reason `serves` gives for being
-- one relation.
--
-- The subject's view is built ONCE and shared across every unit asked, the
-- restriction being a question about the object being paid for rather than about
-- the mana. WHICH half of Parun.Types.ManaRestriction is read is settled by the
-- subject for the same reason. That is what the partial application buys, so
-- keep the unit as the last argument and apply it separately.
--
-- The things the shared context cannot carry are CR 607.2d's choices and CR
-- 607.2a's last exiled card, which are the UNIT's: two Pillars of Origins
-- naming two creature types put mana in one pool, so both are written per unit
-- below.
--
-- The SUBJECT can narrow the units too, ahead of any of that: its
-- Parun.Types.ManaNarrowing (ActivationRestriction.SpendOnly,
-- CandidateCost.spendOnly), `subjectAllows` below.
--
-- The COST is read for one clause alone, Cultivator Drone's "or pay a cost that
-- contains {C}" and Rosheen Meanderer's "costs that contain {X}"
-- (Parun.Types.ManaRestriction.paysCostsContaining), the one question asked of
-- the payment's symbols rather than of what it is for. Cost.substituteX has
-- already turned an {X} into generic mana, so the symbols are also read off
-- the cost as announced (Parun.Types.ManaNarrowing.announcedCost).
admitsUnder :: PaymentSubject.PaymentSubject -> ManaCost.ManaCost -> PlayerId.PlayerId -> GameState.GameState -> ManaUnit.ManaUnit -> Bool
admitsUnder subject cost pid gs =
  let paidFor = case subject of
        PaymentSubject.ForNeither _ _ -> Nothing
        PaymentSubject.Casting oid _ -> Just (ManaRestriction.casts, oid)
        PaymentSubject.Activating oid _ _ _ _ -> Just (ManaRestriction.activations, oid)
        PaymentSubject.Unlocking oid -> Just (ManaRestriction.unlocks, oid)
        PaymentSubject.TurningFaceUp oid _ _ -> Just (ManaRestriction.turnsFaceUp, oid)
        PaymentSubject.Foretelling oid -> Just (ManaRestriction.foretells, oid)
        PaymentSubject.SettingAside _ _ -> Nothing
      -- The halves asked of the ACTION rather than of an object, no view
      -- needed: CR 717.2c's and CR 702.24a's keyword stamp against the
      -- designator, and CR 708.7's turn-face-up procedure.
      byKeyword restriction stamp = Foldable.any (\designator -> Foldable.any (Keyword.Engine.designates designator) stamp) (ManaRestriction.keywordAbilities restriction)
      byAction restriction = case subject of
        PaymentSubject.Activating _ _ _ stamp _ -> byKeyword restriction stamp
        PaymentSubject.ForNeither stamp _ -> byKeyword restriction stamp
        PaymentSubject.TurningFaceUp _ procedure _ -> Set.member procedure (ManaRestriction.turnUpProcedures restriction)
        _ -> False
      -- CR 601.2a before CR 601.2h: a cast's gate asks of the card the payment
      -- will ask of the spell, so a grant confined to the hand (Dream
      -- Devourer's "in your hand") admits no mana there that the stack
      -- would refuse. data/scenarios' "Niko Defies Destiny's mana casts
      -- no spell foretell only in hand" proves it.
      board = case subject of
        PaymentSubject.Casting oid _ -> Game.asSpell pid oid gs
        _ -> gs
      -- CR 602.2a / 113.7a: the ability is on the stack before CR 601.2g's
      -- mana abilities run, so a source one of them took away is read as it
      -- last existed. data/scenarios'
      -- secluded-courtyard-still-pays-for-a-creature-sacrificed-for-mana
      -- proves it.
      viewOf oid = case subject of
        PaymentSubject.Activating {} -> Projection.viewOfAbilitySource oid board
        _ -> Projection.viewOfObject oid board
      asked = fmap (\(half, oid) -> (half, Filter.contextIn board (Just pid) Nothing, viewOf oid)) paidFor
      symbols = ManaCost.unwrap cost <> ManaCost.unwrap (ManaNarrowing.announcedCost (narrowingOf subject))
      contains kind = Foldable.any (ManaSymbolText.isOfKind kind) symbols
   in \unit ->
        let admits restriction =
              let named =
                    byAction restriction || Foldable.any contains (ManaRestriction.paysCostsContaining restriction) || case asked of
                      Nothing -> False
                      Just (half, context, view) -> case half restriction of
                        Nothing -> False
                        Just wanted -> Filter.matches ((maybe id SourceContext.withChoices (ManaUnit.sourceChoices unit) context) {Filter.sourceLastExiled = ManaUnit.sourceLastExiled unit}) view wanted
               in -- A prohibition (Hydraulic Helper) admits exactly the payments a
                  -- permission would refuse, ForNeither among them.
                  if ManaRestriction.prohibits restriction then not named else named
         in subjectAllows subject unit && Foldable.all admits (ManaUnit.restrictions unit)

-- CR 106.6: the criteria the mana in the pools sets a spell it may be spent on,
-- every player's, since an assisting one pays too (CR 702.132a).
pooledCastCriteria :: GameState.GameState -> [Filter.Type.Filter Keyword.Keyword]
pooledCastCriteria gs = do
  pid <- Game.stillPlaying gs
  unit <- Production.unitsOf (Game.poolOf pid gs)
  restriction <- Set.toList (ManaUnit.restrictions unit)
  Maybe.maybeToList (ManaRestriction.casts restriction)

-- The ability's own narrowing of what may pay for it (Throne of Eldraine's
-- "Spend only mana of the chosen color"), asked of every unit before CR 106.6's
-- question about its restriction, and the whole of admitsUnder's answer for a
-- unit carrying none.
--
-- Security Rhox's "Spend only mana produced by Treasures" is the same question
-- asked of the unit's production tags (Parun.Types.ManaNarrowing.tags).
subjectAllows :: PaymentSubject.PaymentSubject -> ManaUnit.ManaUnit -> Bool
subjectAllows subject unit =
  let narrowing = narrowingOf subject
   in maybe True (Set.isSubsetOf (madeTypes unit)) (ManaNarrowing.types narrowing)
        && Set.isSubsetOf (ManaNarrowing.tags narrowing) (ManaUnit.tags unit)

-- Does this narrowing admit every mana (subjectAllows)? Its announced cost
-- narrows nothing.
narrowsNothing :: ManaNarrowing.ManaNarrowing -> Bool
narrowsNothing narrowing = Maybe.isNothing (ManaNarrowing.types narrowing) && Set.null (ManaNarrowing.tags narrowing)

-- Does this narrowing admit no mana whatever (ManaSpecification.NoMana)?
admitsNothing :: ManaNarrowing.ManaNarrowing -> Bool
admitsNothing = maybe False Set.null . ManaNarrowing.types

-- The mana a subject's own spend rule narrows its payment to.
narrowingOf :: PaymentSubject.PaymentSubject -> ManaNarrowing.ManaNarrowing
narrowingOf subject = case subject of
  PaymentSubject.Activating _ _ _ _ narrowing -> narrowing
  PaymentSubject.Casting _ narrowing -> narrowing
  PaymentSubject.ForNeither _ narrowing -> narrowing
  PaymentSubject.Unlocking _ -> ManaNarrowing.none
  PaymentSubject.TurningFaceUp _ _ narrowing -> narrowing
  PaymentSubject.Foretelling _ -> ManaNarrowing.none
  PaymentSubject.SettingAside _ narrowing -> narrowing

-- CR 601.2a before CR 601.2g: a source activated DURING this payment makes its
-- mana once the card being cast has already left exile, so the card it last
-- exiled (Parun.Types.ManaUnit.sourceLastExiled) cannot be that one. Mana made
-- beforehand can be (Cast.followIntoPools), so this corrects an untapped
-- source's yield alone: manaOptionsOfGiven reads the board the gate asks about,
-- where the card has not moved yet, while the payment it predicts reads the
-- board after. Ice Cauldron tapped mid-cast pays for none of its card.
producedDuring :: PaymentSubject.PaymentSubject -> ManaUnit.ManaUnit -> ManaUnit.ManaUnit
producedDuring subject unit = case subject of
  PaymentSubject.Casting oid _ | ManaUnit.sourceLastExiled unit == Just oid -> unit {ManaUnit.sourceLastExiled = Nothing}
  _ -> unit

-- The type a unit is, or every color another player could pick for it.
madeTypes :: ManaUnit.ManaUnit -> Set.Set ManaType.ManaType
madeTypes unit = if ManaUnit.undecided unit then Set.fromList (NonEmpty.toList Production.colors) else Set.singleton (ManaUnit.manaType unit)

-- A pool unit as a supply. Its type is settled, so the option set is a
-- singleton, and its tags are the ones production stamped on it
-- (manaOptionsOfGiven). `admitting` is CR 106.6's answer for every payment the
-- board holds (payableResolutionsGiven builds it).
supplyOf :: (ManaUnit.ManaUnit -> Set.Set PaymentSubject.PaymentSubject) -> ManaUnit.ManaUnit -> Supply
supplyOf admitting unit = supplyAmong (admitting unit) (paysGeneric unit) [unit]

-- One mana the payer may make as any of these units, which are all undecided
-- (ManaUnit.undecided) or none.
supplyAmong :: Set.Set PaymentSubject.PaymentSubject -> Bool -> [ManaUnit.ManaUnit] -> Supply
supplyAmong admits generic units =
  let supply =
        MkSupply
          { supplyTypes = madeWays supply,
            supplyMade = foldMap madeTypes units,
            supplyUndecided = Foldable.any ManaUnit.undecided units,
            supplyTags = foldMap ManaUnit.tags units,
            supplyAdmits = admits,
            supplyGeneric = generic
          }
   in supply

-- CR 609.4b, applied to ONE mana type: what a mana of this type may be spent as
-- under a player's continuous effects (Celestial Dawn). The mana's own type when
-- nothing speaks about it.
--
-- THE SUPPLY SIDE, which is what makes this a different function from `relax`
-- rather than a constructor of ManaSpending. Rule 118.14's permission is about a
-- COST and so is applied to that cost's demands; this one is about a MANA, and
-- says different things about two manas of one pool -- "you may spend white mana
-- as though it were mana of any color. You may spend other mana only as though it
-- were colorless mana". No transform of a demand can depend on which unit is
-- being spent.
--
-- CR 609.4b's limit is respected the same way `relax` respects it: the pool is
-- not rewritten, so what was actually spent is still whatever the units are, and
-- the ManaCost is not rewritten either. Only the question "could this one mana
-- serve that one demand?" changes.
--
-- The clause's own set REPLACES the mana's type when the clause says "only", and
-- is added to it otherwise (Parun.Types.SpendManaAsThough.only). Celestial Dawn's
-- restriction is the first case -- a red mana under it can pay {1} and {C} and no
-- longer {R} -- and its permission is the second, though nothing observes the
-- difference there, since "mana of any color" already contains white. Sunglasses
-- of Urza's "white mana as though it were red" does: its white mana still pays
-- {W}.
--
-- A UNION over the applicable clauses, with no CR 613.11 timestamp ordering,
-- because a union has nothing to order: two clauses that permit different types
-- are not in conflict, so neither running first changes the answer. Two clauses
-- that both said "only" of the same mana would each be permitting what the
-- other forbids, and the union is the reading that keeps CR 101.2 out of it --
-- an "only" clause names types the mana may be spent as rather than saying
-- "can't".
-- docs/synthetic-readings/how-two-only-clauses-about-spending-one-mana-combine.md.
-- The scenario "CR 609.4b two only-clauses about one red mana each permit their
-- own type" proves it on Celestial Dawn and Synthetic Verdant Prism.
spendableAs :: [SpendManaAsThough.SpendManaAsThough] -> Set.Set ProductionTag.ProductionTag -> ManaType.ManaType -> Set.Set ManaType.ManaType
spendableAs clauses tags manaType =
  case filter (\clause -> ManaFilter.matchesMade (SpendManaAsThough.which clause) tags manaType) clauses of
    [] -> Set.singleton manaType
    applicable ->
      Set.unions
        ( (if not (Foldable.any SpendManaAsThough.only applicable) then [Set.singleton manaType] else [])
            <> fmap SpendManaAsThough.asThough applicable
        )

-- The same, applied to a whole supply: every type it could be becomes every type
-- that one could be spent as.
--
-- Per TYPE and then unioned, which is exact for the open case `sourceOptions`
-- builds: a source that could make any colour is a real choice, so under
-- Celestial Dawn it can make white and spend it as any colour, or make red and
-- spend it as colorless, and the union is the set of demands it could serve.
--
-- The TAGS ride through untouched, CR 107.4h's reason and the same one `relax`
-- gives: a clause about which types a mana may be spent as says nothing about
-- where it came from, so a snow demand still wants a snow supply. So does
-- `supplyMade`, which is what the rewrite reads: what the mana is stays what it
-- is (CR 609.4b), and a CR 701.10f copy is of that type.
rewriteSupply :: [SpendManaAsThough.SpendManaAsThough] -> Supply -> Supply
rewriteSupply clauses supply = case clauses of
  [] -> supply
  _ -> supply {supplyTypes = Set.map (foldMap (spendableAs clauses (supplyTags supply))) (madeWays supply)}

-- A demand for one mana of one of these types, however it was produced -- every
-- TYPED symbol but CR 107.4h's {S}. A symbol demanding no particular mana
-- (Generic, and either symbol's second way) builds no demand at all.
ofTypes :: Set.Set ManaType.ManaType -> Demand
ofTypes types = MkDemand {demandTypes = types, demandTags = Set.empty, demandGeneric = False, demandActual = False, demandEndless = False}

-- A GENERIC symbol of a SOURCE's own activation cost, said as a demand: CR
-- 106.1b's six types and no tag, so any supply's TYPE serves it, though not
-- mana barred from generic mana (`serves`).
--
-- A demand rather than a count, because CR 605.3c and CR 106.6 both narrow which
-- supplies may serve it -- only what an earlier position supplies, and only mana
-- that payment admits (payableResolutionsGiven's `admits`) -- and a plain count
-- cannot say which supplies it may draw on. The generic part of the cost being
-- paid is said the same way, and for the second of those reasons. Chromatic
-- Star's "{1}, {T}, Sacrifice this artifact" and Coal Golem's "{3}, Sacrifice
-- this creature" are the printings that reach it.
anyTypeDemand :: Demand
anyTypeDemand = (ofTypes everyManaType) {demandGeneric = True}

-- CR 118.14, applied to ONE demand: under a permission to spend mana of any
-- type, a demand for red mana is served by any of CR 106.1b's six types.
--
-- THE DEMAND SIDE and not the supply side, which is CR 609.4b's limit made
-- structural: the pool is untouched, so what was actually spent to pay the cost
-- is still whatever mana the units are, and `resolutions` still reads the
-- unmodified ManaCost, so the cost is unchanged too. A model that recoloured the
-- units instead would have answered CR 500.5's leftover pool and a "spend only
-- black mana" restriction wrongly.
--
-- The TAGS ride through untouched, which is what keeps CR 107.4h's {S} honest:
-- rule 118.14 permits mana of any TYPE to be spent and says nothing about where
-- that mana came from, so a snow demand still wants a snow supply. It is also
-- why this widens rather than deleting the demand outright -- a demand nothing
-- constrains would spend a non-snow mana on {S}.
--
-- A rider beside Celestial Dawn's only-clause:
-- docs/decisions/how-a-mana-of-any-type-rider-combines-with-an-only-clause.md.
--
-- CR 609.4b's "as though it were mana of any color" is not relaxed here: it
-- speaks about the mana its filter names (Draugr Necromancer's "mana from snow
-- sources"), so it is the supply side's (`withSpending`).
relax :: ManaSpending.ManaSpending -> Demand -> Demand
relax spending demand = case spending of
  ManaSpending.AsProduced -> demand
  -- A confined X's demand is what the mana actually is, which the rider leaves
  -- alone (CR 609.4b's last sentence).
  ManaSpending.AnyType | demandActual demand -> demand
  ManaSpending.AnyType -> demand {demandTypes = everyManaType}
  ManaSpending.AnyColor _ -> demand
  -- Per symbol, not per demand: `resolutions` relaxes the ones the mana cost
  -- accounts for (symbolRelaxers).
  ManaSpending.AnyTypeOn {} -> demand

-- CR 701.10f: the copies one doubling makes of this mana, each of the type it
-- is; of a mana whose color another player picks, one per copy every pick
-- makes, undecided as it is.
copiesOf :: Map.Map ManaType.ManaType [Supply] -> Supply -> [Supply]
copiesOf becoming supply =
  let copies = fmap (\manaType -> Map.findWithDefault [] manaType becoming) (Set.toList (supplyMade supply))
      merged x y = x {supplyTypes = Set.union (supplyTypes x) (supplyTypes y), supplyMade = Set.union (supplyMade x) (supplyMade y), supplyUndecided = True}
   in case copies of
        first : rest | supplyUndecided supply -> Foldable.foldl' (zipWith merged) first rest
        _ -> Foldable.concat copies

-- CR 609.4b, a cast's own "spend [this] mana as though it were mana of any
-- color" joined to the clauses speaking about its payment: the mana the filter
-- names may also be spent as any of CR 105.1's five colours, and never as
-- colorless, so {C} keeps wanting colorless mana (Mycosynth Lattice's ruling).
-- A clause and not a demand rewrite because the filter asks about each unit,
-- which no demand can; `spendableAs` reads it with every other clause.
withSpending :: ManaSpending.ManaSpending -> [SpendManaAsThough.SpendManaAsThough] -> [SpendManaAsThough.SpendManaAsThough]
withSpending spending clauses = case spending of
  ManaSpending.AnyColor which ->
    clauses
      <> [ SpendManaAsThough.MkSpendManaAsThough
             { SpendManaAsThough.which = which,
               SpendManaAsThough.asThough = Set.delete ManaType.Colorless everyManaType,
               SpendManaAsThough.only = False,
               SpendManaAsThough.scope = SpendScope.EveryPayment,
               SpendManaAsThough.manaCost = False
             }
         ]
  ManaSpending.AsProduced -> clauses
  ManaSpending.AnyType -> clauses
  ManaSpending.AnyTypeOn _ rest -> maybe clauses (\which -> withSpending (ManaSpending.AnyColor which) clauses) rest

-- The clauses speaking about the cost `subject` pays (Vizier of the Menagerie's
-- creature spells, Tome of the Infinite's own) and the cast's own rider, out of
-- the player's `clauses`.
costClausesFor :: ManaSpending.ManaSpending -> [SpendManaAsThough.SpendManaAsThough] -> PlayerId.PlayerId -> PaymentSubject.PaymentSubject -> GameState.GameState -> [SpendManaAsThough.SpendManaAsThough]
costClausesFor spending clauses pid subject gs = withSpending spending (PlayerEffect.spendManaAsThoughForGiven clauses pid subject gs)

-- CR 106.1b: the six types of mana. Written out rather than derived, for the
-- reason produced writes out CR 105.1's five: the enumeration IS the rule.
--
-- This is the whole type side of CR 107.4h's {S}, which narrows nothing about
-- what the mana is and everything about where it came from.
everyManaType :: Set.Set ManaType.ManaType
everyManaType =
  Set.fromList
    ( ManaType.Colorless
        : fmap ManaType.Colored [Color.White, Color.Blue, Color.Black, Color.Red, Color.Green]
    )

-- Every way ONE symbol can be paid: a typed demand, and Nothing for a symbol that
-- demands no particular mana at all -- paired with the generic mana that way adds
-- and the LIFE it costs.
--
-- A LIST of ways, because CR 107.4e's other half is not a wider set but a
-- different SHAPE: a monocolored hybrid {2/B} is one black mana or two mana of
-- any type, and one mana and two mana cannot be the same demand. CR 107.4f's
-- Phyrexian symbol is the other two-way symbol, for the different reason the
-- LIFE field below gives; every other symbol, {S} included, offers exactly one.
--
-- The LIFE field is CR 107.4f's Phyrexian symbol, and it is the one way that is
-- not a mana payment at all, so it could not be folded into either of the other
-- two: 2 life is not 2 generic mana (CR 118.7a's reductions never touch it, and
-- CR 202.3g values the symbol at 1 rather than 2), and it is no typed demand
-- because it consumes no supply. Zero for every other symbol.
--
-- CR 107.4f's ways, and BOTH of CR 107.4e's hybrids' ways, are collapsed to ONE
-- before payment by `announce`, which is what CR 601.2b calls for at CR 118.13a's
-- moment, Parun.Engine.Resolve.Effect.payGatePaidBy at CR 118.13b's, the special actions
-- at CR 118.13c's and Parun.Engine.Cost.announceToll at CR 508.1j's and CR
-- 509.1f's -- and a mana ability's own activation cost through the same
-- `announce`, so no gameplay road reaches payment with one unannounced. The
-- colour/colour hybrid still gets a single way here rather than two, because both
-- halves are one mana of a stated type: unannounced, they are one demand over two
-- types, which is exactly the permission the symbol grants.
waysOf :: ManaSymbol.ManaSymbol -> [(Maybe Demand, Natural.Type.Natural, Natural.Type.Natural)]
waysOf symbol = case symbol of
  ManaSymbol.OfType t -> [(Just (ofTypes (Set.singleton t)), 0, 0)]
  -- CR 107.4e: a colour/colour hybrid is paid with one mana of a stated type
  -- either way, so it contributes nothing to the generic count.
  ManaSymbol.Hybrid (Hybrid.MkHybrid a b) -> [(Just (ofTypes (Set.fromList [a, b])), 0, 0)]
  -- CR 107.4e's two ways, and the one-mana way is FIRST -- see resolutions.
  ManaSymbol.MonocoloredHybrid t -> [(Just (ofTypes (Set.singleton t)), 0, 0), (Nothing, Production.monocoloredHybridGeneric, 0)]
  -- CR 107.4f's two ways: one mana of its colour, or 2 life. The colour is a
  -- ManaType here because that is what a demand is made of; CR 107.4f admits no
  -- colourless Phyrexian symbol, so ManaType.Colored is total rather than a case.
  --
  -- The mana way is FIRST, which resolutions' sort then keeps -- see there.
  ManaSymbol.Phyrexian c -> [(Just (ofTypes (Set.singleton (ManaType.Colored c))), 0, 0), (Nothing, 0, 2)]
  -- CR 107.4f's hybrid Phyrexian symbol, and the union of the two arms around
  -- it: ONE mana of either component colour, which is the Hybrid arm's shape
  -- because a demand is a SET of admissible types, or the same 2 life the
  -- Phyrexian arm offers. Three printed ways, two rows, because the two mana
  -- ways differ only in which member of one demand set pays.
  --
  -- The mana way is FIRST here too, for the arm above's reason.
  ManaSymbol.HybridPhyrexian (HybridPhyrexian.MkHybridPhyrexian l r) ->
    [(Just (ofTypes (Set.fromList [ManaType.Colored l, ManaType.Colored r])), 0, 0), (Nothing, 0, 2)]
  ManaSymbol.Generic n -> [(Nothing, n, 0)]
  -- CR 107.4h: one mana of any type produced by a snow source. ONE way, and a
  -- typed demand rather than a generic count -- the same rule's next sentence
  -- made structural, since generic-mana reductions don't affect {S} costs. Every
  -- type (CR 106.1b) and one tag, so nothing about the mana's identity is asked
  -- and everything about its provenance is.
  ManaSymbol.Snow -> [(Just ((ofTypes everyManaType) {demandTags = Set.singleton (ProductionTag.Supertype Supertype.Snow)}), 0, 0)]
  -- Unreachable in payment: substituteX removes every Variable before canPay --
  -- at CR 601.2b for a cast or an activation, and at
  -- Parun.Engine.Resolve.Effect.payGatePaid for CR 118.12's cost paid on resolution.
  -- The match must be total, so a bare {X} demands nothing and counts as 0
  -- generic.
  ManaSymbol.Variable -> [(Nothing, 0, 0)]
  -- CR 601.2h / 609.4b: generic mana, which only mana actually of these types
  -- pays.
  ManaSymbol.ConfinedX types -> [(Just (ofTypes types) {demandGeneric = True, demandActual = True}, 0, 0)]
  -- Any number of the symbol: each way one mana of it goes, marked. Life pays
  -- for no endless number of anything (CR 119.4).
  ManaSymbol.Endless each -> do
    (demand, generic, life) <- waysOf (if each == ManaSymbol.Variable then ManaSymbol.Generic 1 else each)
    Monad.guard (life == 0)
    pure (fmap (\one -> one {demandEndless = True}) (if generic > 0 then Just anyTypeDemand else demand), 0, 0)

-- CR 601.2b's "nonhybrid equivalent cost", enumerated: every way the whole cost
-- resolves into typed demands, an amount of generic mana and an amount of life,
-- one entry per combination of per-symbol ways. `traverse` over the list
-- applicative is that product.
--
-- CR 118.14's permission is applied HERE, to the demands and to nothing else --
-- one place, so payment (`spend`) and payability (`payableResolutions`) cannot
-- come to disagree about what a widened cost asks for, exactly as `serves` is
-- one relation for both. See `relax` for why the cost itself is left alone.
--
-- This is what lets everything below it keep the ONE-SUPPLY-PER-DEMAND shape
-- spendDemands and canPay's Hall condition both rest on. CR 107.4e's {2/B} is the
-- only symbol two mana can pay, and rather than teach those two about a demand
-- that consumes two units -- which would break the counting each of them does --
-- the choice is made here, above them. CR 107.4f's {G/P} is absorbed the same
-- way: a symbol payable with no mana at all would be a demand nothing serves.
--
-- Finite and small, which is what keeps the search terminating: the product over
-- symbols of their ways, so 2^(number of monocolored hybrid and Phyrexian
-- symbols), and exactly one entry for every cost without one.
--
-- ORDERED, and the order is a choice parun makes for the player, because unlike a
-- colour/colour hybrid these ways are DISTINGUISHABLE -- they spend different
-- amounts of mana, or mana against life. Two rules, in this priority:
--
--   1. LEAST LIFE first, by the sort. CR 107.4f's life is the resource that does
--      not come back: an unspent pool empties every step (CR 500.5) and a land
--      untaps. Conservative, and still parun choosing -- which is why a cast, an
--      activation (`announce`, CR 118.13a), a cost paid on resolution
--      (Parun.Engine.Resolve.Effect.payGatePaidBy, CR 118.13b), a special action (CR
--      118.13c), a combat toll (Parun.Engine.Cost.announceToll) and a mana
--      ability's own activation cost all announce first and reach this sort with
--      no Phyrexian symbol left to order.
--   2. Among equal life, FEWEST UNITS, which waysOf's per-symbol order already
--      gives and a STABLE sort preserves. Parun choosing again, and reached on the
--      same terms: every announcing site above clears its monocolored hybrids
--      first, so no gameplay road arrives here with a {2/X} to order. Both rules
--      are regression fences today -- Parun.ManaSpec drives them by calling
--      `spend` and `payMana` directly.
--
-- The sort is what makes rule 1 hold across symbols rather than within one: for
-- {2/R}{G/P} the product alone would offer a 2-life way before a 0-life one.
resolutions :: ManaSpending.ManaSpending -> ManaCost.ManaCost -> [([Demand], Natural.Type.Natural, Natural.Type.Natural)]
resolutions spending (ManaCost.MkManaCost symbols) =
  let relaxedWays relaxing symbol = fmap (\(demand, generic, life) -> (fmap relaxing demand, generic, life)) (waysOf symbol)
      collect ways =
        ( Maybe.mapMaybe (\(demand, _, _) -> demand) ways,
          Foldable.sum (fmap (\(_, generic, _) -> generic) ways),
          Foldable.sum (fmap (\(_, _, life) -> life) ways)
        )
   in List.sortOn (\(_, _, life) -> life) (fmap collect (Monad.zipWithM relaxedWays (symbolRelaxers spending symbols) symbols))

-- CR 118.14 / 609.4b: how `spending` widens the demand of each symbol of a
-- total cost. ManaSpending.AnyTypeOn widens only the symbols its mana cost
-- accounts for, each claimed once by an identical symbol, so North Star's {G}
-- stays one symbol even where kicker adds a second {G}. The mana cost is
-- announced alongside the cost (`completionsUnder`, `announce`), so a symbol
-- CR 601.2b announced away, or paid with life, claims nothing a CR 601.2f
-- increase states.
--
-- Implementation-defined: where a CR 601.2f reduction took a symbol the mana
-- cost and an additional cost both state, the one left is the mana cost's.
symbolRelaxers :: ManaSpending.ManaSpending -> [ManaSymbol.ManaSymbol] -> [Demand -> Demand]
symbolRelaxers spending symbols = case spending of
  ManaSpending.AnyTypeOn (ManaCost.MkManaCost owed) _ ->
    let claim left symbol = case List.elemIndex symbol left of
          Just i -> (take i left <> drop (i + 1) left, relax ManaSpending.AnyType)
          Nothing -> (left, id)
     in snd (Traversable.mapAccumL claim owed symbols)
  _ -> fmap (const (relax spending)) symbols

-- CR 601.2b: how many leading symbols of `symbols` the mana cost of a
-- ManaSpending.AnyTypeOn accounts for -- Parun.Engine.Cast.manaCostPaid's
-- prefix, an {X} of it read at its announced value -- and Nothing where
-- `spending` states no mana cost or `symbols` does not start with it.
owedPrefix :: ManaSpending.ManaSpending -> [ManaSymbol.ManaSymbol] -> Maybe Int
owedPrefix spending symbols =
  let statedAs printed symbol = case (printed, symbol) of
        (ManaSymbol.Variable, ManaSymbol.Generic _) -> True
        _ -> printed == symbol
   in case spending of
        ManaSpending.AnyTypeOn (ManaCost.MkManaCost owed) _
          | Foldable.length owed <= Foldable.length symbols && Foldable.and (zipWith statedAs owed symbols) -> Just (Foldable.length owed)
        _ -> Nothing

-- `spending` with the mana cost of a ManaSpending.AnyTypeOn replaced by `owed`,
-- the symbols CR 601.2b's announcement made of it.
announcedOwing :: ManaSpending.ManaSpending -> [ManaSymbol.ManaSymbol] -> ManaSpending.ManaSpending
announcedOwing spending owed = case spending of
  ManaSpending.AnyTypeOn _ rest -> ManaSpending.AnyTypeOn (ManaCost.MkManaCost owed) rest
  other -> other

-- `completions` of `symbols`, each with the part its first `k` symbols became.
splitCompletions :: Int -> [ManaSymbol.ManaSymbol] -> [([ManaSymbol.ManaSymbol], [ManaSymbol.ManaSymbol], Natural.Type.Natural)]
splitCompletions k symbols = do
  (owned, ownLife) <- completions (take k symbols)
  (tail_, tailLife) <- completions (drop k symbols)
  pure (owned <> tail_, owned, ownLife + tailLife)

-- `completions`, each beside `spending` with its mana cost announced the way
-- that completion announced it (`symbolRelaxers`).
completionsUnder :: ManaSpending.ManaSpending -> [ManaSymbol.ManaSymbol] -> [([ManaSymbol.ManaSymbol], Natural.Type.Natural, ManaSpending.ManaSpending)]
completionsUnder spending symbols = case owedPrefix spending symbols of
  Nothing -> fmap (\(completed, life) -> (completed, life, spending)) (completions symbols)
  Just k -> fmap (\(completed, owed, life) -> (completed, life, announcedOwing spending owed)) (splitCompletions k symbols)

-- CR 601.2f: the total cost with X resolved -- each Variable symbol becomes
-- Generic n, every other symbol unchanged, order preserved (ManaCost is a list,
-- never fixed arity). Applied before any payment, so a Variable never reaches
-- spend/canPay.
substituteX :: Natural.Type.Natural -> ManaCost.ManaCost -> ManaCost.ManaCost
substituteX x (ManaCost.MkManaCost symbols) =
  let sub symbol = case symbol of
        ManaSymbol.Variable -> ManaSymbol.Generic x
        other -> other
   in ManaCost.MkManaCost (fmap sub symbols)

-- Every way to remove one unit that satisfies `wanted`, one result per candidate
-- unit. The branching point of the search below.
--
-- The CLAUSES are the payer's CR 609.4b permissions, threaded from the caller
-- rather than read off a board because this helper has neither a player nor a
-- state. Parun.Engine.Cost.payMana resolves them from the board once per pass and
-- hands them down through `spend`; empty is the ordinary board.
removals :: [SpendManaAsThough.SpendManaAsThough] -> Demand -> [ManaUnit.ManaUnit] -> [[ManaUnit.ManaUnit]]
removals clauses wanted units =
  let without (i, u) =
        if servesUnit clauses u wanted
          then Just (take i units <> drop (i + 1) units)
          else Nothing
   in Maybe.mapMaybe without (zip [0 :: Int ..] units)

-- Could this one unit, under the payer's CR 609.4b permissions, serve that one
-- demand? The PAYMENT road's shape of `serves`: CR 106.6 was settled before a
-- unit reached here (`spendableFor` withheld what this payment may not spend),
-- so the admitting set is never asked and is left empty rather than invented.
servesUnit :: [SpendManaAsThough.SpendManaAsThough] -> ManaUnit.ManaUnit -> Demand -> Bool
servesUnit clauses unit = serves (rewriteSupply clauses (supplyOf (const Set.empty) unit))

-- Spend one unit per demand, or Nothing if no assignment covers them all.
--
-- EXACT, by search. A greedy left-to-right match is correct only while every
-- demand has exactly one option; CR 107.4e's hybrid breaks that -- with pool
-- {R}{G} and cost {R/G}{R}, greedy hands the {R} unit to the hybrid and the {R}
-- demand then fails with a {G} still in the pool. So this backtracks: try each
-- unit that could serve the first demand, recurse, and keep the first assignment
-- that covers the rest. A mana cost is a handful of symbols, so the search is
-- trivially small, and being exact means canPay's Hall condition and this never
-- disagree about whether a cost is payable.
--
-- EVERY assignment, lazily, so `spend` can go on to the next where the units
-- one leaves cannot pay the generic part (`paysGeneric`).
spendDemands :: [SpendManaAsThough.SpendManaAsThough] -> [ManaUnit.ManaUnit] -> [Demand] -> [[ManaUnit.ManaUnit]]
spendDemands clauses units demands = case demands of
  [] -> [units]
  wanted : rest ->
    Foldable.concatMap (\left -> spendDemands clauses left rest) (removals clauses wanted units)

-- Pay `generic` mana out of these units, leaving the rest: any unit CR 107.4b
-- lets pay it, which is every unit but one barred from it (`paysGeneric`).
-- Which ones go is immaterial here, since `spend` answers only whether.
takeGeneric :: Natural.Type.Natural -> [ManaUnit.ManaUnit] -> Maybe [ManaUnit.ManaUnit]
takeGeneric generic units =
  let (able, barred) = List.partition paysGeneric units
      n = Natural.toIntSaturating generic
   in if Foldable.length able >= n then Just (drop n able <> barred) else Nothing

-- A payment as the sequence of ONE-MANA choices it is: a typed symbol's demand,
-- then one entry per generic mana, which CR 107.4b lets any type pay.
--
-- Typed first for the reason `spend` gives: generic takes any unit, so paying it
-- first could strand a demand nothing else serves.
paymentSteps :: [Demand] -> Natural.Type.Natural -> [Maybe Demand]
paymentSteps demands generic = fmap Just demands <> replicate (Natural.toIntSaturating generic) Nothing

-- Could this one unit pay that one step? A generic one, unless the unit is
-- barred from generic mana (CR 107.4b, `paysGeneric`).
paysStep :: [SpendManaAsThough.SpendManaAsThough] -> Maybe Demand -> ManaUnit.ManaUnit -> Bool
paysStep clauses step unit = case step of
  Nothing -> paysGeneric unit
  Just wanted -> servesUnit clauses unit wanted

-- Every pool these steps could leave behind, as a SET of sorted pools -- which is
-- what makes it a count of outcomes a player could tell apart rather than of
-- assignments. Equal units collapse, and so do two orders of the same spend.
--
-- Set-at-a-time rather than a search per assignment, so the work is bounded by
-- the distinct sub-pools rather than by the permutations of them; see #595.
leftovers :: [SpendManaAsThough.SpendManaAsThough] -> [Maybe Demand] -> [ManaUnit.ManaUnit] -> Set.Set [ManaUnit.ManaUnit]
leftovers clauses steps units =
  let advance pools step =
        Set.fromList
          ( do
              pool <- Set.toList pools
              unit <- Set.toAscList (Set.fromList pool)
              Monad.guard (paysStep clauses step unit)
              pure (List.delete unit pool)
          )
   in Foldable.foldl' advance (Set.singleton (List.sort units)) steps

-- The distinct units that could pay the next step and still leave the rest of the
-- payment possible. The offer `spendChosen` asks over; a unit that pays this step
-- and strands a later one is no option at all (CR 601.2h forbids a partial
-- payment).
spendable :: [SpendManaAsThough.SpendManaAsThough] -> [Maybe Demand] -> [ManaUnit.ManaUnit] -> [ManaUnit.ManaUnit]
spendable clauses steps units = case steps of
  [] -> []
  step : rest ->
    filter
      (\unit -> paysStep clauses step unit && not (Set.null (leftovers clauses rest (List.delete unit units))))
      (Set.toAscList (Set.fromList units))

-- The resolution a payment out of this pool will take -- the one `spend` settles
-- on -- as the steps it decomposes into and the life it commits.
plan :: [SpendManaAsThough.SpendManaAsThough] -> ManaSpending.ManaSpending -> Natural.Type.Natural -> ManaCost.ManaCost -> Mana.Mana -> Maybe ([Maybe Demand], Natural.Type.Natural)
plan clauses spending budget cost (Mana.MkMana units) =
  Maybe.listToMaybe
    ( do
        (demands, generic, life) <- resolutions spending cost
        Monad.guard (life <= budget)
        let steps = paymentSteps demands generic
        Monad.guard (not (Set.null (leftovers (withSpending spending clauses) steps units)))
        pure (steps, life)
    )

-- CR 601.2h: the PLAYER pays the cost, so which mana leaves their pool is theirs
-- to choose, CR 107.4b's generic symbol included. Answers the pool that is left.
--
-- Asked only where the choice is observable: the payment must be able to leave
-- more than one pool, and the candidates are deduplicated, so two units that are
-- equal are one option and a payment that empties the pool however it is made
-- asks nothing.
--
-- FILTERED, NOT TRUSTED, the Parun.Engine.Cost.chooseSource posture.
--
-- BOTH HALVES come back: the pool that is left, and the units that went. CR
-- 107.4h's third sentence asks about the second one after the fact, and the
-- caller cannot recover it by subtraction -- two equal units are the same value,
-- so a pool that shrank by one says nothing about which.
spendChosen :: PlayerId.PlayerId -> [SpendManaAsThough.SpendManaAsThough] -> [Maybe Demand] -> Mana.Mana -> Game.Type.Game (Mana.Mana, Mana.Mana)
spendChosen pid clauses steps0 (Mana.MkMana units0) =
  let go steps units = case steps of
        [] -> pure (units, [])
        _ : rest -> case spendable clauses steps units of
          -- Unreachable from `plan`, which offers these steps only where some
          -- payment completes them.
          [] -> pure (units, [])
          first : others -> do
            chosen <-
              if Foldable.null others || Set.size (leftovers clauses steps units) < 2
                then pure first
                else do
                  gs <- State.get
                  answer <- Game.choose (Prompt.ChooseManaToSpend (Decide.deciderFor pid gs) pid (first :| others))
                  pure (if Foldable.elem answer (first : others) then answer else first)
            fmap (fmap (chosen :)) (go rest (List.delete chosen units))
   in fmap (Bifunctor.bimap Mana.MkMana Mana.MkMana) (go steps0 units0)

-- Spend a pool against a cost, within a budget of `budget` life. Nothing when no
-- resolution fits; otherwise the pool that is left and the life to pay for it.
--
-- ONE assignment of the several that may fit, so this answers WHETHER the pool
-- pays rather than what the payment leaves. The payment itself is `plan` and
-- `spendChosen`, where CR 601.2h's choice is the player's.
--
-- Typed symbols are matched FIRST because they are the constrained ones: generic
-- takes any unit, so paying it first could consume the only red and strand a
-- {R} that nothing else can satisfy.
--
-- The FIRST resolution that fits wins. For every cost without a monocolored
-- hybrid or a Phyrexian symbol there is only one; where there are several,
-- `resolutions` has already put the least-life, fewest-units one first.
--
-- The SPENDING permission is the payer's (CR 118.14), threaded in from the
-- caller rather than read off a board: what a spell may be paid with is fixed by
-- the effect that permitted the cast, and by the time the payment happens CR
-- 601.2a has already moved the card to a new incarnation that holds no
-- permission (Parun.Engine.Cast.castSpellWith captures it before the move).
--
-- The BUDGET is a cap and not a target, and it is what keeps that ordering
-- meaningful during Parun.Engine.Cost.payMana's loop. Left uncapped, a {G/P}
-- would take the 2-life resolution on the first pass -- the pool is empty
-- before any source is tapped, so the mana resolution cannot fit yet -- and the
-- Forest would never be tapped at all. payMana passes `lifeNeeded`, the least
-- life any PAYABLE resolution costs, so a cost the board can pay with mana is
-- capped at zero life and the loop is forced to tap for it.
spend :: [SpendManaAsThough.SpendManaAsThough] -> ManaSpending.ManaSpending -> Natural.Type.Natural -> ManaCost.ManaCost -> Mana.Mana -> Maybe (Mana.Mana, Natural.Type.Natural)
spend clauses spending budget cost (Mana.MkMana units) =
  let attempt (demands, generic, life) = do
        Monad.guard (life <= budget)
        -- Where every unit pays generic mana, the units one assignment leaves
        -- pay it exactly when any other's do, so the first is asked alone.
        let assignments = spendDemands (withSpending spending clauses) units demands
            asked = if Foldable.all paysGeneric units then take 1 assignments else assignments
        left <- Maybe.listToMaybe (Maybe.mapMaybe (takeGeneric generic) asked)
        pure (Mana.MkMana left, life)
   in Maybe.listToMaybe (Maybe.mapMaybe attempt (resolutions spending cost))

-- Could some of, or all of, this mana pay this mana cost by itself? Illusionary
-- Mask's "whose mana cost could be paid by some amount of, or all of, the mana
-- you spent on {X}", whose rulings count the mana's types as well as its amount.
--
-- Mana and nothing else, so a Phyrexian symbol's 2 life is no way to pay (a
-- zero budget), an X is 0 (the least it could be, so any amount that pays a
-- larger one pays this), and a card with no mana cost answers False: CR 118.6
-- makes that cost unpayable.
couldPayFrom :: Mana.Mana -> Maybe ManaCost.ManaCost -> Bool
couldPayFrom mana cost = case cost of
  Nothing -> False
  Just printed -> Maybe.isJust (spend [] ManaSpending.AsProduced 0 (substituteX 0 printed) mana)

-- The pools that could have been the mana spent on {X}, out of `spent`, the
-- mana paid against a total split into `rest` and `onX` (CR 601.2f, X as
-- announced, and CR 601.2h's confinement of it, Cost.splitX): whatever is
-- left once `rest` is paid out of `spent`, provided it pays `onX` exactly. Both
-- payments under the payer's CR 609.4b clauses and the cast's own `spending`,
-- so a Swamp's black is Soul Burn's X where Chromatic Orrery or Kotose, the
-- Silent Spider let a Forest pay its {B}. Several when the payment does not
-- say which unit went where, as a cost increase's generic mana does not
-- (Illusionary Mask's ruling: "you must keep track of the amount and types of
-- mana you spent on {X}").
xShares :: [SpendManaAsThough.SpendManaAsThough] -> ManaSpending.ManaSpending -> ManaCost.ManaCost -> ManaCost.ManaCost -> Mana.Mana -> [Mana.Mana]
xShares payerClauses spending rest onX (Mana.MkMana units) =
  let clauses = withSpending spending payerClauses
      paysExactly cost pool = Foldable.or $ do
        (demands, owed, _) <- resolutions spending cost
        pure (Set.member [] (leftovers clauses (paymentSteps demands owed) pool))
      size = Foldable.sum (fmap symbolSize (ManaCost.unwrap onX))
      symbolSize symbol = case symbol of
        ManaSymbol.Generic n -> n
        _ -> 1
   in fmap Mana.MkMana . Set.toList . Set.filter (paysExactly onX) . Set.unions $ do
        (demands, owed, _) <- resolutions spending rest
        pure (Set.filter ((== Natural.toIntSaturating size) . Foldable.length) (leftovers clauses (paymentSteps demands owed) units))

-- CR 107.4f's 2 life. The one place that number is written.
phyrexianLife :: Natural.Type.Natural
phyrexianLife = 2

-- CR 601.2b: a cost paid as a spell is cast has its Phyrexian and its hybrid
-- symbols announced -- "the player announces whether they intend to pay 2 life or
-- a corresponding colored mana cost for each of those symbols" for CR 107.4f's,
-- and "the player announces the nonhybrid equivalent cost they intend to pay" for
-- CR 107.4e's. CR 118.13a places both announcements as the controller PROPOSES
-- the spell or ability, NOT when the cost is paid; CR 602.2b sends an activated
-- ability's cost through the same rule. CR 118.13b asks the same two questions of
-- a cost paid during a resolution, immediately before that payment, and reaches
-- this function through the same Parun.Engine.Cost.announce seam.
--
-- Returns CR 601.2b's own phrase -- the "nonhybrid equivalent cost", a mana cost
-- with no Phyrexian symbol and neither of CR 107.4e's hybrids left in it -- the
-- life the announcement committed, and HOW MANY of CR 107.4f's symbols committed
-- it. The last is not the first divided by two even though it always equals it:
-- rule 702.150a counts SYMBOLS, and deriving that from an amount of life would
-- make a rule about compleated planeswalkers depend on nothing recording the
-- number. Parun.Engine.Cost.announce turns that life
-- into CR 119.4's payment, so nothing below this function ever sees a mana symbol
-- that spends no mana.
--
-- ONE SYMBOL AT A TIME, in printed order, each question asked knowing the answers
-- before it. What makes that sound is the OFFER: a route is offered only if the
-- whole cost is still payable after taking it, so an earlier answer may narrow a
-- later one's options but can never strand the payment -- CR 601.2b's last
-- sentence, arriving as a board rather than as a rule.
--
-- Measured through `total`, the caller's CR 601.2f totalling, because the cost
-- that decides whether a route is payable is the one that will actually be paid,
-- not the printed one. CR 601.2b comes first and 601.2f second, so the
-- ANNOUNCEMENT stays here; only the payability probe reaches forward. Get that
-- wrong and a cost reduction hides a route the player was entitled to and this
-- function elides the prompt, which is the engine choosing. That matters most for
-- CR 107.4e's monocolored hybrid, whose generic half IS the component CR 118.7a's
-- reductions come off: Flame Javelin's own ruling is that a generic cost
-- reduction applies to it only where the announced payment includes generic mana.
-- Every remaining announcement is COMPLETED before totalling (`completions`),
-- because CR 601.2f is defined over a nonhybrid equivalent cost: leaving the
-- tail's symbols unannounced would silently withhold reductions a later answer is
-- entitled to.
--
-- `total` answers a LIST, and a route counts as payable when ANY of its totals
-- pays: CR 118.7e's choice of which half a hybrid REDUCTION takes is made at CR
-- 601.2f, one step after this, so withholding the resolution that pays would
-- hide a route here for a choice the player has not made yet. That keeps this
-- offer exactly as permissive as Parun.Engine.Cost.canPaySomeCompletion, which
-- quantifies over the same two enumerations. PROVEN by Parun.PlayerEffectSpec's
-- "CR 601.2b a hybrid reduction's {2} half keeps a {2/X}'s generic route on
-- offer", which reddens when only the first total is asked.
--
-- Measured against the BOARD and not the pool: canPayCommitting counts an
-- untapped source as the mana it could make (payableResolutions), so a Forest
-- still in play offers the mana route before anything is tapped. A player who
-- then taps it for something else fails the payment, which is CR 601.2h's
-- business and not this function's -- announcing is not producing.
--
-- `outside` is the life the REST of the cost owes -- CR 119.4 payments that are
-- no part of this mana cost, which Parun.Engine.Cost.lifeOwedBy sums off the
-- components. CR 118.3 makes them one demand on one life total, so a route this
-- function offers has to be payable alongside them: a {G/P} beside an additional
-- cost of 2 life is a 4-life route and must not be offered at 3. Zero for a cost
-- whose components spend no life, which is every cost that reached here before
-- one did.
--
-- `outsideEnergy` is the same thing for CR 107.14's energy (Cost.energyOwedBy).
-- A fence rather than a proof here: no cost in data/cards/ pairs an energy
-- payment with a symbol this function offers two routes for.
--
-- `outsideCounters` is the same thing for the counters they remove
-- (Cost.counterClaimsOf).
--
-- `claimed` is the same thing for objects: the components' own claims on a zone's
-- contents or on the untapped permanents (Parun.Types.ClaimAxis), which every route
-- offered here has to be payable alongside (#1134). Empty for a cost whose
-- components spend no object.
--
-- `spending` is CR 118.14's permission, riding through to the payability
-- question below for the reason `outside` and `claimed` do: a route this
-- function refuses is a choice taken away from the player, and under a
-- permission to spend mana of any type the off-colour route is a real one.
-- It comes back with its mana cost announced as the cost was, for CR 601.2h's
-- payment to read (symbolRelaxers).
--
-- `later` is whether a total is payable on a board some mana ability activated
-- first would leave (Parun.Engine.Cost.madeFirst), given its spending and the
-- life the announcements commit.
--
-- FILTERED, NOT TRUSTED, the chooseSource posture.
announce :: PaymentSubject.PaymentSubject -> Capacity -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> ObjectId.ObjectId -> (ManaCost.ManaCost -> [ManaCost.ManaCost]) -> Natural.Type.Natural -> Natural.Type.Natural -> [CounterClaim.CounterClaim Keyword.Keyword] -> [Claim.Type.Claim] -> (ManaSpending.ManaSpending -> Natural.Type.Natural -> ManaCost.ManaCost -> Bool) -> ManaCost.ManaCost -> Game.Type.Game (ManaCost.ManaCost, ManaSpending.ManaSpending, Natural.Type.Natural, Natural.Type.Natural)
announce subject capacity spending pid oid total outside outsideEnergy outsideCounters claimed later (ManaCost.MkManaCost symbols) =
  let -- "Payable" here means SOME completion of the remaining announcements pays
      -- it, since CR 601.2 reverses a casting at any step it cannot comply
      -- with. Enumerated here rather than left to canPay's own `resolutions` so
      -- that each completion is an announcement-free cost by the time `total`
      -- sees it.
      --
      -- `done` is the reversed prefix already announced, `ways` the symbols this
      -- route would leave in place of the one being asked about, and `extra` the
      -- life it would commit on top of what is committed already. `outside` rides
      -- on every one of them, for the reason the haddock gives.
      --
      -- `owing` is the mana cost a ManaSpending.AnyTypeOn accounts for
      -- (owedPrefix): the symbols announced of it so far, reversed, and how
      -- many of the symbols still to announce it accounts for. Each route is
      -- asked under that mana cost as the route announces it (symbolRelaxers).
      stillPayable done owing rest gs extra ways =
        let candidate (tail_, owedTail, life) =
              Foldable.any
                ( \totalled ->
                    let under = spendingOwing (advance owing ways) owedTail
                     in canPayCommitting subject capacity under pid (outside + extra + life) outsideEnergy outsideCounters claimed totalled gs || later under (extra + life) totalled
                )
                (total (ManaCost.MkManaCost (reverse done <> ways <> tail_)))
         in Foldable.any candidate (splitCompletions (maybe 0 snd (advance owing ways)) rest)
      advance owing ways = fmap (\(owedDone, left) -> if left > 0 then (reverse ways <> owedDone, left - 1) else (owedDone, 0)) owing
      spendingOwing owing owedTail = maybe spending (\(owedDone, _) -> announcedOwing spending (reverse owedDone <> owedTail)) owing
      -- One symbol's announcement, through Game.chooseAmong.
      --
      -- With NO payable route the cost is unpayable and there is nothing to
      -- announce: the payment fails (CR 118.3, CR 601.2h). `fallback` is returned
      -- only because this must return SOMETHING; it is not a choice, because there
      -- is no payable option for it to choose between.
      --
      -- UNREACHABLE from a caller that gated on payability first, and it is `total`
      -- above that makes that true rather than merely plausible: the gate and this
      -- offer measure payability through the same totalling, so no completion
      -- payable here can be one the gate refused. Unreachable BY CONSTRUCTION and
      -- not by conservatism, because the gate is now the same predicate over the
      -- same completions -- Parun.Engine.Cost.canPaySomeCompletion is this
      -- `stillPayable` with nothing yet announced, which is what closed the
      -- monocolored hybrid's disagreement about CR 118.7a's reductions. CR
      -- 702.51b's and CR 702.66b's substitutes ride inside `total` for that reason
      -- (Parun.Engine.Cost.substitutedManas): they make the gate more
      -- permissive, so an announcement measured without them could find no
      -- payable half where the gate found one. {X} used to
      -- be a wedge in that -- a gate at X=0 while this runs on the value the player
      -- named -- and BOTH callers now close it the same way, by
      -- re-asking their own payability predicate at the announced value before
      -- calling Cost.announce at all: Cast.castSpell (#417) and
      -- Activate.activateAbility (#544).
      choose :: (Eq a) => a -> [a] -> (Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty a -> Prompt.Prompt a) -> Game.Type.Game a
      choose fallback offers question = Maybe.fromMaybe fallback <$> Game.chooseAmong question pid offers
      -- `paidWithLife` counts the symbols the third accumulator's haddock
      -- describes; it moves in lockstep with `committed` and is carried separately
      -- for the reason given there.
      go done owing committed paidWithLife remaining = case remaining of
        [] -> pure (ManaCost.MkManaCost (reverse done), spendingOwing owing [], committed, paidWithLife)
        symbol@(ManaSymbol.Phyrexian color) : rest -> do
          gs <- State.get
          let asMana = ManaSymbol.OfType (ManaType.Colored color)
              offers =
                (if stillPayable done owing rest gs committed [asMana] then [PhyrexianPayment.PaysMana] else [])
                  <> (if stillPayable done owing rest gs (committed + phyrexianLife) [] then [PhyrexianPayment.PaysLife] else [])
          announced <-
            choose PhyrexianPayment.PaysMana offers $ \decider who ->
              Prompt.AnnouncePhyrexianPayment decider who oid symbol
          case announced of
            PhyrexianPayment.PaysMana -> go (asMana : done) (advance owing [asMana]) committed paidWithLife rest
            PhyrexianPayment.PaysLife -> go done (advance owing []) (committed + phyrexianLife) (paidWithLife + 1) rest
        -- CR 107.4f's hybrid Phyrexian symbol, whose three ways are the arm above's
        -- two with the mana one split in half. TWO PROMPTS, in that order: mana or
        -- life, then which colour -- and the second is asked only of the mana
        -- route, so the pair reaches exactly rule 107.4f's three announcements.
        --
        -- Both prompts are FILTERED BY PAYABILITY on the same `stillPayable` the
        -- arms around them use, which is what keeps the split from offering a
        -- colour the board cannot produce, and what elides the second prompt
        -- outright where one colour is payable. The mana route is offered at all
        -- only where some colour is: a PaysMana with no payable half would strand
        -- the payment: an unpayable cost (CR 601.2h), which CR 601.2 reverses.
        symbol@(ManaSymbol.HybridPhyrexian (HybridPhyrexian.MkHybridPhyrexian l r)) : rest -> do
          gs <- State.get
          let halves = hybridHalves (ManaType.Colored l) (ManaType.Colored r)
              payableHalves = filter (\half -> stillPayable done owing rest gs committed [ManaSymbol.OfType half]) halves
              offers =
                (if not (Foldable.null payableHalves) then [PhyrexianPayment.PaysMana] else [])
                  <> (if stillPayable done owing rest gs (committed + phyrexianLife) [] then [PhyrexianPayment.PaysLife] else [])
          announced <-
            choose PhyrexianPayment.PaysMana offers $ \decider who ->
              Prompt.AnnouncePhyrexianPayment decider who oid symbol
          case announced of
            PhyrexianPayment.PaysLife -> go done (advance owing []) (committed + phyrexianLife) (paidWithLife + 1) rest
            PhyrexianPayment.PaysMana -> do
              half <-
                choose (ManaType.Colored l) payableHalves $ \decider who ->
                  Prompt.AnnounceHybridHalf decider who oid symbol
              go (ManaSymbol.OfType half : done) (advance owing [ManaSymbol.OfType half]) committed paidWithLife rest
        -- CR 107.4e: "a monocolored hybrid symbol such as {2/B} can be paid with
        -- either one black mana or two mana of any type." Neither way commits life,
        -- so both are measured at the life already committed; what they differ in is
        -- the NUMBER of mana demanded, which is what makes this a real choice rather
        -- than a relabelling -- and what makes the {2} route reducible.
        ManaSymbol.MonocoloredHybrid manaType : rest -> do
          gs <- State.get
          let asTyped = ManaSymbol.OfType manaType
              asGeneric = ManaSymbol.Generic Production.monocoloredHybridGeneric
              offers =
                (if stillPayable done owing rest gs committed [asTyped] then [HybridPayment.PaysTyped] else [])
                  <> (if stillPayable done owing rest gs committed [asGeneric] then [HybridPayment.PaysGeneric] else [])
          announced <-
            choose HybridPayment.PaysTyped offers $ \decider who ->
              Prompt.AnnounceHybridPayment decider who oid manaType
          case announced of
            HybridPayment.PaysTyped -> go (asTyped : done) (advance owing [asTyped]) committed paidWithLife rest
            HybridPayment.PaysGeneric -> go (asGeneric : done) (advance owing [asGeneric]) committed paidWithLife rest
        -- CR 107.4e: "a hybrid symbol such as {W/U} can be paid with either white
        -- or blue mana." Both ways spend ONE mana and commit no life, so this
        -- announcement moves neither CR 601.2f's total nor any reduction -- which
        -- is what sets it apart from the monocolored hybrid just above. What it
        -- decides is WHICH mana of an oversupplied pool is spent, and so what is
        -- left floating afterwards.
        symbol@(ManaSymbol.Hybrid (Hybrid.MkHybrid a b)) : rest -> do
          gs <- State.get
          let offers = filter (\half -> stillPayable done owing rest gs committed [ManaSymbol.OfType half]) (hybridHalves a b)
          announced <-
            choose a offers $ \decider who ->
              Prompt.AnnounceHybridHalf decider who oid symbol
          go (ManaSymbol.OfType announced : done) (advance owing [ManaSymbol.OfType announced]) committed paidWithLife rest
        other : rest -> go (other : done) (advance owing [other]) committed paidWithLife rest
   in go [] (fmap (\k -> ([], k)) (owedPrefix spending symbols)) 0 0 symbols

-- Every way the announcements of a cost's UNANNOUNCED tail could go, as the
-- symbols that leaves and the life those choices commit -- CR 601.2b's own
-- "nonhybrid equivalent cost", one entry per combination. Exactly the product
-- `resolutions` takes over CR 107.4e's and CR 107.4f's ways, lifted to the SYMBOL
-- level so that a caller can hand each completion to CR 601.2f's totalling before
-- asking whether it is payable.
--
-- One entry for a tail with nothing to announce, so this is the identity case for
-- every cost `announce` leaves untouched, and 2^(number of Phyrexian and hybrid
-- symbols) otherwise. Every other symbol rides through in place, which is what
-- keeps a completion a cost and not merely a set of choices.
completions :: [ManaSymbol.ManaSymbol] -> [([ManaSymbol.ManaSymbol], Natural.Type.Natural)]
completions symbols = case symbols of
  [] -> [([], 0)]
  ManaSymbol.Phyrexian color : rest ->
    let asMana = ManaSymbol.OfType (ManaType.Colored color)
     in fmap (Bifunctor.first (asMana :)) (completions rest)
          <> fmap (\(tail_, life) -> (tail_, life + phyrexianLife)) (completions rest)
  -- CR 107.4f's hybrid Phyrexian symbol: three ways rather than two, the arm
  -- above's life route beside one nonhybrid equivalent per component colour.
  -- `hybridHalves` collapses the degenerate pair for the reason it does above.
  --
  -- A REGRESSION FENCE rather than proven behaviour, unlike every other arm
  -- here: deleting it leaves the whole suite green. Both of this function's
  -- callers reach `waysOf` for a symbol that rides through unexpanded, and
  -- waysOf's rows say the same three things, so the two agree on every board --
  -- and neither cost in `data/cards/` that prints this symbol prints two of
  -- them, so `announce`'s tail is announcement-free by the time it asks. What the
  -- arm buys is the CONTRACT in the haddock above: a completion that still holds
  -- one is not a nonhybrid equivalent cost, which is what CR 601.2f is defined
  -- over. The card that would make it observable is one printing two
  -- announceable symbols with a hybrid Phyrexian symbol among them; none does.
  ManaSymbol.HybridPhyrexian (HybridPhyrexian.MkHybridPhyrexian l r) : rest ->
    Foldable.concatMap
      (\half -> fmap (Bifunctor.first (ManaSymbol.OfType half :)) (completions rest))
      (hybridHalves (ManaType.Colored l) (ManaType.Colored r))
      <> fmap (\(tail_, life) -> (tail_, life + phyrexianLife)) (completions rest)
  -- CR 107.4e's two ways, neither of which commits life. The {2} is a Generic
  -- symbol and not a demand for two mana of the stated type: CR 107.4e says "two
  -- mana of any type", and CR 107.4b says a numerical symbol represents generic
  -- mana, which "can be paid with any type of mana" -- the same permission, which
  -- is why the substitution loses nothing.
  ManaSymbol.MonocoloredHybrid manaType : rest ->
    fmap (Bifunctor.first (ManaSymbol.OfType manaType :)) (completions rest)
      <> fmap (Bifunctor.first (ManaSymbol.Generic Production.monocoloredHybridGeneric :)) (completions rest)
  -- CR 107.4e's colour/colour half: one mana of either component type, and
  -- neither way commits life. Expanded here rather than ridden through so that
  -- every completion really is CR 601.2b's NONHYBRID equivalent cost -- the
  -- thing CR 601.2f is defined over.
  ManaSymbol.Hybrid (Hybrid.MkHybrid a b) : rest ->
    Foldable.concatMap
      (\half -> fmap (Bifunctor.first (ManaSymbol.OfType half :)) (completions rest))
      (hybridHalves a b)
  other : rest -> fmap (Bifunctor.first (other :)) (completions rest)

-- CR 107.4e's two ways for a colour/colour hybrid, as the mana types they name.
-- The ONE place `Hybrid t t` is collapsed: that symbol is degenerate rather than
-- illegal (Parun.Types.ManaSymbol) and means `OfType t`, so it is one way and not
-- two -- which keeps `announce` from asking a question with one answer written
-- twice, and keeps `completions` from returning the same cost twice.
hybridHalves :: ManaType.ManaType -> ManaType.ManaType -> [ManaType.ManaType]
hybridHalves a b = if a == b then [a] else [a, b]

-- CR 107.4f / 119.4: a cost whose symbols of these colors 2 life may pay instead
-- (K'rrik, Son of Yawgmoth), as the payability questions below read it: each is
-- payable the way a Phyrexian symbol is. A hybrid symbol is one through the half
-- of such a color, his 2019-08-23 rulings having the half settled first; it is
-- met here only in a mana ability's own cost, which nothing has announced yet.
-- Generic mana is never paid so, by the same rulings.
payableWithLife :: Set.Set Color.Color -> ManaCost.ManaCost -> ManaCost.ManaCost
payableWithLife colors (ManaCost.MkManaCost symbols) =
  let payable symbol = case symbol of
        ManaSymbol.OfType (ManaType.Colored color) | Set.member color colors -> ManaSymbol.Phyrexian color
        ManaSymbol.Hybrid (Hybrid.MkHybrid (ManaType.Colored l) (ManaType.Colored r))
          | Set.member l colors || Set.member r colors -> ManaSymbol.HybridPhyrexian (HybridPhyrexian.MkHybridPhyrexian l r)
        _ -> symbol
   in ManaCost.MkManaCost (if Set.null colors then symbols else fmap payable symbols)

-- `payableWithLife` over the mana cost of a ManaSpending.AnyTypeOn, so that
-- `symbolRelaxers` still finds its symbols in a cost read that way.
spendingWithLife :: Set.Set Color.Color -> ManaSpending.ManaSpending -> ManaSpending.ManaSpending
spendingWithLife colors spending = case spending of
  ManaSpending.AnyTypeOn owed rest -> ManaSpending.AnyTypeOn (payableWithLife colors owed) rest
  _ -> spending

-- CR 601.2h: which of a cost's symbols of these colors the payer pays 2 life
-- for rather than mana, out of a pool with nothing left to add to it. Answers
-- the cost left for mana, `spending` with those symbols off its mana cost, and
-- the life. One symbol at a time in printed order, `announce`'s posture, a
-- route offered only where the pool and `budget` life pay the rest.
--
-- On the total cost and at its payment, not among CR 601.2b's announcements:
-- the 2019-08-23 rulings on K'rrik, Son of Yawgmoth change "only how you may
-- pay those costs", so CR 601.2f's reductions have already come off.
chooseLifeForSymbols :: Set.Set Color.Color -> [SpendManaAsThough.SpendManaAsThough] -> ManaSpending.ManaSpending -> Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> Mana.Mana -> ManaCost.ManaCost -> Game.Type.Game (ManaCost.ManaCost, ManaSpending.ManaSpending, Natural.Type.Natural)
chooseLifeForSymbols colors clauses spending0 budget pid oid pool (ManaCost.MkManaCost symbols) =
  let -- `kept` is the symbols mana pays so far, in reverse. They claim their
      -- share of an AnyTypeOn's mana cost first, as `symbolRelaxers` has it.
      unclaimed spending kept = case spending of
        ManaSpending.AnyTypeOn (ManaCost.MkManaCost owed) _ -> owed List.\\ reverse kept
        _ -> []
      payable spending kept life rest =
        let left = unclaimed spending kept
            probed = case spending of
              ManaSpending.AnyTypeOn (ManaCost.MkManaCost owed) other ->
                ManaSpending.AnyTypeOn (ManaCost.MkManaCost ((owed List.\\ left) <> ManaCost.unwrap (payableWithLife colors (ManaCost.MkManaCost left)))) other
              _ -> spending
            cost = ManaCost.MkManaCost (reverse kept <> ManaCost.unwrap (payableWithLife colors (ManaCost.MkManaCost rest)))
         in life <= budget && Maybe.isJust (spend clauses probed (Natural.minusSaturating budget life) cost pool)
      without symbol spending kept = case spending of
        ManaSpending.AnyTypeOn (ManaCost.MkManaCost owed) other
          | Foldable.elem symbol (unclaimed spending kept) -> ManaSpending.AnyTypeOn (ManaCost.MkManaCost (List.delete symbol owed)) other
        _ -> spending
      go spending kept life remaining = case remaining of
        [] -> pure (ManaCost.MkManaCost (reverse kept), spending, life)
        symbol@(ManaSymbol.OfType (ManaType.Colored color)) : rest | Set.member color colors -> do
          let spared = without symbol spending kept
              offers =
                (if payable spending (symbol : kept) life rest then [PhyrexianPayment.PaysMana] else [])
                  <> (if payable spared kept (life + phyrexianLife) rest then [PhyrexianPayment.PaysLife] else [])
          -- No offer is a payment the payer's mana abilities left short, which
          -- fails on the cost as it stands (CR 601.2h).
          chosen <- Game.chooseAmong (\decider who -> Prompt.AnnouncePhyrexianPayment decider who oid symbol) pid offers
          case chosen of
            Just PhyrexianPayment.PaysLife -> go spared kept (life + phyrexianLife) rest
            _ -> go spending (symbol : kept) life rest
        symbol : rest -> go spending (symbol : kept) life rest
   in go spending0 [] 0 symbols

-- CR 118.3: can this MANA cost be paid at all, with nothing else claiming the
-- resources? Pure, because Action.legalActions reaches this family of predicates
-- (through Parun.Engine.Cost.canPaySomeCompletionGiven, which asks
-- canPayCommittingGiven below) while merely ENUMERATING actions, where prompting
-- would be absurd -- so it cannot simply walk tapForMana, which now asks a
-- question.
--
-- A cost is payable exactly when SOME resolution of it is: `resolutions` has
-- already turned CR 107.4e's {2/B} and CR 107.4f's {G/P} into their nonhybrid
-- equivalents, so this asks nothing about hybrid-ness. payableResolutions is
-- where the per-resolution test lives.
--
-- A mana cost that is part of a whole COST goes through canPayCommitting below
-- instead, because its components may want life too (CR 118.3 again). What is
-- left here is the mana cost asked about on its own -- with nothing committed,
-- nothing claimed and no CR 118.14 permission, which is the spending rule every
-- cost takes when no effect has spoken about it.
--
-- NO SUBJECT either (ForNeither), so mana a CR 106.6 permission restricts is no
-- supply for it (spendableFor). Every caller is a spec asking about a bare mana
-- cost, and a caller with a subject wants canPayCommitting below, which is what
-- Parun.Engine.Cost.canPay takes.
canPay :: Capacity -> PlayerId.PlayerId -> ManaCost.ManaCost -> GameState.GameState -> Bool
canPay capacity pid = canPayCommitting (PaymentSubject.ForNeither Nothing ManaNarrowing.none) capacity ManaSpending.AsProduced pid 0 0 [] []

-- The same question with the payer's CR 118.14 permission and with resources
-- already spoken for: `spending`, which `relax` applies to the demands;
-- `committed` life, which CR 119.4's floor must still admit alongside whatever
-- the rest of this cost costs; `committedEnergy`, the same for CR 107.14's
-- energy counters; `committedCounters`, the counters it removes from objects
-- (Parun.Types.CounterClaim); and `claimed`, the objects the rest of this cost
-- will spend, whether by taking them out of a zone or by tapping them
-- (Parun.Types.ClaimAxis).
--
-- `subject` is spendableFor's, and it is what makes this the function a CAST or
-- an ACTIVATION asks: the wrapper above hard-codes ForNeither.
--
-- Two callers commit life, and energy the same way: `announce`, for CR 118.13a's choices -- both those
-- already made and those a `completions` entry is standing in for -- and
-- Parun.Engine.Cost's canPay and canPaySomeCompletion(Given), for the CR 119.4
-- payments the cost's COMPONENTS owe.
--
-- The same callers claim objects, and only from the components (Cost.claimOf):
-- Village Rites' "sacrifice a creature" and Phyrexian Tower's are one demand on
-- one creature under CR 118.10, exactly as two sources' are (#1134). Zero and
-- empty everywhere else, which is what `canPay` is.
canPayCommitting :: PaymentSubject.PaymentSubject -> Capacity -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> [CounterClaim.CounterClaim Keyword.Keyword] -> [Claim.Type.Claim] -> ManaCost.ManaCost -> GameState.GameState -> Bool
canPayCommitting subject capacity spending pid committed committedEnergy committedCounters claimed cost gs =
  let (pcs, off) = Projection.projectBoard gs
      sources = supplySourcesGiven capacity (Projection.controlGrants gs) pcs off pid gs
   in canPayCommittingGiven subject spending (costClausesFor spending (sourceClauses sources) pid subject gs) sources pcs pid committed committedEnergy committedCounters claimed cost gs

-- The same question given a board already walked -- see payableResolutionsGiven
-- for what `sources` and `pcs` are and why handing them in changes no answer.
--
-- A cost with a resolution demanding no mana and no life ({T}, {0}) is answered
-- by the board activating nothing (CR 605.3a's "may"), without the walk: every
-- option only adds claims, life and energy to what that board spends, so no
-- board passes where it fails. Parun.ManaSpec's "a cost demanding no mana"
-- group pins it to the walk's answer.
--
-- A cost the pool and the plain sources pay is answered by plainPayable,
-- also without the walk, and one the board's mana ceiling cannot reach by
-- ceilingAdmits; the walk then answers only what those two leave.
--
-- CR 119.4b: where an effect says `pid` can't pay life toward this subject's
-- cost (PlayerEffect.prohibitsPayingLife), only a cost committing none is
-- payable. A Phyrexian symbol's life is committed too by the time a cast or an
-- activation asks (`completions`, `announce`), so CR 601.2b's offer refuses its
-- life route here; the mana abilities paying for the cost keep their own
-- subjects and their own life. data/scenarios/cant-pay-life proves it. The
-- board is read as the cast is proposed, not after the window
-- (docs/decisions/whether-a-mana-ability-that-would-remove-karns-sylex-reopens-the-life-route.md).
--
-- CR 119.3 / 601.2h: a cost paid with life is asked of the sources with the life
-- their own effects take counted (`sourceTold`), since it is paid after them;
-- any other of the sources without.
--
-- CR 601.2g: where another player picks the color of some mana, the payer may
-- make it first and see the pick, so a cost payable under every pick is payable
-- (`sourceDecided`). data/scenarios/mana's
-- cr-601-2g-sliver-queen-is-castable-whatever-color-the-forest-s-controller-picks
-- is the proof.
--
-- `costClauses` is costClausesFor's answer for the subject on `gs`.
canPayCommittingGiven :: PaymentSubject.PaymentSubject -> ManaSpending.ManaSpending -> [SpendManaAsThough.SpendManaAsThough] -> Sources -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> [CounterClaim.CounterClaim Keyword.Keyword] -> [Claim.Type.Claim] -> ManaCost.ManaCost -> GameState.GameState -> Bool
canPayCommittingGiven subject stated costClauses sources pcs pid committed committedEnergy committedCounters claimed printed gs =
  let colors = PlayerEffect.lifeForSymbolsOf (sourceLifeForSymbols sources) subject pid gs
      cost = payableWithLife colors printed
      spending = spendingWithLife colors stated
      ways = resolutions spending cost
      (owing, free) = List.partition (paysLife committed) ways
      plainly swept asked =
        let left = Maybe.mapMaybe (owedPast (admitsUnder subject cost pid gs) costClauses swept) asked
         in not (Foldable.null left) && plainPayable subject costClauses swept pid committed committedEnergy committedCounters claimed cost left gs
      payable
        | committed > 0 && PlayerEffect.prohibitsPayingLife subject pid gs = False
        | Foldable.any demandsNothing ways = activatingNothing pid committed committedEnergy committedCounters claimed gs
        | otherwise = payableFrom sources || not (Foldable.null (sourceDecided sources)) && Foldable.all payableFrom (sourceDecided sources)
      payableFrom swept
        | plainly swept free || plainly (sourceTold swept) owing = True
        | not (ceilingAdmits True spending costClauses swept pid cost gs) = False
        | otherwise = not (Foldable.null (payableResolutionsGiven subject spending costClauses swept pcs pid committed committedEnergy committedCounters claimed cost gs))
   in payable

-- Does the cost spend life, this resolution's or the `committed` part?
paysLife :: Natural.Type.Natural -> ([Demand], Natural.Type.Natural, Natural.Type.Natural) -> Bool
paysLife committed (_, _, life) = committed + life > 0

-- Does this resolution of a cost demand no mana, no generic and no life?
demandsNothing :: ([Demand], Natural.Type.Natural, Natural.Type.Natural) -> Bool
demandsNothing (demands, generic, life) = Foldable.null demands && generic == 0 && life == 0

-- A source the walk would only ever add supplies for, and what it adds: one
-- route group (sourceOptions' `groupsOf`) eating no mana, paying no life or
-- energy, doubling nothing, announcing no X, claiming nothing but the source
-- itself and its counters, no yield claiming apart from its route, its mana
-- unrestricted (CR 106.6), and either every yield one mana or one yield in all.
-- A land, a mana creature, Sol Ring. Its option at its ceiling is `times` of what
-- one activation adds: the union supply of its one-mana yields, or its one yield's
-- units each on its own -- sourceOptions' collapse, at no subject's narrowing.
--
-- The supplies' admitting sets are empty: plainPayable asks admission of the
-- cost's own payment alone, which every unrestricted unit has at an
-- unnarrowed subject.
plainSupplies :: [SpendManaAsThough.SpendManaAsThough] -> ObjectId.ObjectId -> [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)] -> Maybe [(Supply, Natural.Type.Natural)]
plainSupplies clauses oid routes =
  let yields = fmap (\(_, yield, _, _) -> Production.unitsOf (yieldMana yield)) routes
      units = Foldable.concat yields
      ownClaim claim = Claim.Type.pool claim == Set.singleton oid && Maybe.isNothing (Claim.Type.selection claim)
      ownCounters claim = Set.map fst (Map.keysSet (CounterClaim.carried claim)) == Set.singleton oid
      plainRoute (activations, yield, _, own) =
        own == activations
          && not (eatsMana activations)
          && Map.null (yieldDoubling yield)
          && Maybe.isNothing (yieldX yield)
   in case ListUtils.nubOrd (fmap (\(activations, _, _, _) -> activations) routes) of
        [activations]
          | Activations.life activations == 0,
            Activations.energy activations == 0,
            Foldable.all ownClaim (Activations.claims activations),
            Foldable.all ownCounters (Activations.takes activations),
            Foldable.all plainRoute routes,
            Foldable.all (Set.null . ManaUnit.restrictions) units,
            Foldable.length (ListUtils.nubOrd (fmap ManaUnit.undecided units)) <= 1 ->
              let times = Activations.times activations
                  supply = rewriteSupply clauses . supplyAmong Set.empty True
               in if Foldable.all ((<= 1) . Foldable.length) yields
                    then
                      Just
                        (Monad.guard (not (Foldable.null units)) *> [(supply units, times)])
                    else case yields of
                      [only] -> Just (fmap (\unit -> (supply [unit], times)) only)
                      _ -> Nothing
        _ -> Nothing

-- A SUFFICIENT condition for payableResolutionsGiven, asked first because it
-- costs no walk: the board the pool and the plain sources make (plainSupplies)
-- with every other group taken no times. Every such board is one the walk
-- reaches or one a board it reaches adds only supplies to -- a free
-- uncontended group is taken at its ceiling there, and the clauses only grow
-- with supplies -- so where this holds the walk does too (#6532). Where it
-- does not, the walk answers.
--
-- A plain source some claim of the cost's own could take, or take counters
-- from, is left off, so the claims stay disjoint and CR 118.3's joint
-- satisfiability is `claimed`'s and `committedCounters`' alone. A subject
-- narrowing its mana (ActivationRestriction.SpendOnly, CandidateCost.spendOnly)
-- is left to the walk. Parun.ManaSpec's "plain sources" group pins this to the
-- walk's answer.
--
-- `costClauses` is costClausesFor's answer for the subject on `gs`, and `ways`
-- what `owedPast` leaves of the resolutions of `cost` asked about.
plainPayable :: PaymentSubject.PaymentSubject -> [SpendManaAsThough.SpendManaAsThough] -> Sources -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> [CounterClaim.CounterClaim Keyword.Keyword] -> [Claim.Type.Claim] -> ManaCost.ManaCost -> [([Demand], Natural.Type.Natural, Natural.Type.Natural)] -> GameState.GameState -> Bool
plainPayable subject costClauses swept pid committed committedEnergy committedCounters claimed cost ways gs =
  let clauses = sourceClauses swept
      servesCost
        | costClauses == clauses = serves
        | otherwise = serves . rewriteSupply costClauses
      withheld = Map.restrictKeys (sourcePlain swept) (Set.unions (fmap Claim.Type.pool claimed <> fmap (Set.map fst . Map.keysSet . CounterClaim.carried) committedCounters))
      lessen total less = if total > less then Just (total - less) else Nothing
      sourced = Map.differenceWith lessen (sourcePlainTotal swept) (Map.fromListWith (+) (Foldable.concat (Map.elems withheld)))
      pooled = fmap (rewriteSupply clauses . supplyOf (const Set.empty)) (filter (admitsUnder subject cost pid gs) (Production.unitsOf (Game.poolOf pid gs)))
      supplies = Map.toList (Map.unionWith (+) sourced (Map.fromListWith (+) (fmap (\supply -> (supply, 1)) pooled)))
      payable (demands, generic, life) =
        let wanted_ = demands <> List.genericReplicate generic anyTypeDemand
            couldServe subset =
              Foldable.sum
                (fmap snd (filter (\(supply, _) -> Foldable.any (servesCost supply) subset) supplies))
            demandedIn subset = Natural.length (filter (\x -> Foldable.elem x subset) wanted_)
         in sourceLifePayable swept (committed + life)
              && Foldable.all (\subset -> demandedIn subset <= couldServe subset) (List.subsequences (Set.toList (Set.fromList wanted_)))
   in narrowsNothing (narrowingOf subject)
        && Claim.satisfiable claimed
        && Claim.countersSatisfiable committedCounters
        && committedEnergy <= Game.energyOf pid gs
        && Foldable.any payable ways

-- What a board's sources could add at most, ignoring what they spend: the
-- bound ceilingAdmits holds a cost to.
data Ceiling = MkCeiling
  { -- Every group's PROFILE (ceilingProfile), with the activations summed over
    -- groups sharing one.
    ceilingGroups :: Map.Map Profile Natural.Type.Natural,
    -- What each unit of a type in the pool becomes under some group's CR
    -- 701.10f doubling, unioned over the groups that can be activated at all:
    -- as many times over as the walk likes, since its yield grows with the pool.
    ceilingDoubling :: Map.Map ManaType.ManaType [Supply],
    -- CR 116.2c's life for mana, one supply per mana it may add, each as often
    -- as the walk likes.
    ceilingLifeForMana :: [Supply],
    -- What a group announcing an X (Wizard's Rockets) makes of each mana its
    -- {X} eats: one supply per unit its yield at X = 1 holds.
    ceilingConverters :: [Supply]
  }

-- What one activation of a group could add, one entry per yield, the least
-- mana it eats, and, where another group could take the same objects, the ones
-- it takes at least one of.
type Profile = ([[Supply]], Natural.Type.Natural, Maybe (Set.Set (ClaimAxis.ClaimAxis, ObjectId.ObjectId)))

-- What one group of a source's routes (groupsOf) could add to a board at most,
-- as its yields' units, each a supply admitting no payment: the PROFILE
-- ceilingGroups sums `times` over, beside what its CR 701.10f doubling makes of
-- each type. A group announcing an X is ceilingConverters', not this.
-- `contested` is what two or more groups could each take (Claim.contested).
ceilingProfile :: [SpendManaAsThough.SpendManaAsThough] -> Set.Set (ClaimAxis.ClaimAxis, ObjectId.ObjectId) -> (GroupKey, [([ManaUnit.ManaUnit], Activations.Activations, Maybe Natural.Type.Natural)]) -> (Profile, Natural.Type.Natural, Map.Map ManaType.ManaType [Supply])
ceilingProfile clauses contested ((activations, _, doubling, _, _), entries) =
  let charged = activations : fmap (\(_, own, _) -> own) entries
   in ( ( ListUtils.nubOrd
            (fmap (\(units, _, _) -> List.sort (fmap (ceilingSupply clauses) units)) (filter (\(units, _, _) -> not (Foldable.null units)) entries)),
          if Foldable.any costsNoMana charged then 0 else Foldable.foldl' min unlimitedRepeats (fmap demandSize (eatenWays (Foldable.concatMap everyCharge charged))),
          -- One claim only, the narrowest: the rest would only refuse more.
          Maybe.listToMaybe
            ( List.sortOn
                Set.size
                ( do
                    claim <- Activations.claims activations
                    let within other = Claim.Type.axis other == Claim.Type.axis claim && Claim.Type.count other > 0 && Set.isSubsetOf (Claim.Type.pool other) (Claim.Type.pool claim)
                    Monad.guard (Claim.contends contested [claim] && Foldable.all (Foldable.any within . Activations.claims) charged)
                    pure (Set.map ((,) (Claim.Type.axis claim)) (Claim.Type.pool claim))
                )
            )
        ),
        Activations.times activations,
        fmap (fmap (ceilingSupply clauses)) doubling
      )

-- One unit as the ceiling counts it: a supply admitting no payment.
ceilingSupply :: [SpendManaAsThough.SpendManaAsThough] -> ManaUnit.ManaUnit -> Supply
ceilingSupply clauses unit = rewriteSupply clauses (supplyOf (const Set.empty) unit)

-- The board's Ceiling, from every group of every source and CR 116.2c's life
-- for mana. `atTwo` is each source announcing an X measured up to X = 2
-- (manaSuppliesGiven 2). Nothing where a route there that can be activated
-- adds more mana than its {X} eats, against the yield of X mana ceilingAdmits
-- assumes: more than one at X = 1, or charged less than two at X = 2 (Wizard's
-- Rockets under Power Artifact).
--
-- Unprinted: a reduction whose own floor is past one mana, which X = 2 would
-- miss.
ceilingOf :: [SpendManaAsThough.SpendManaAsThough] -> [(ObjectId.ObjectId, Natural.Type.Natural, ManaType.ManaType)] -> [[(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)]] -> [[(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)]] -> Maybe Ceiling
ceilingOf clauses lifeForMana supplies atTwo = do
  let groups = filter (\((activations, _, _, announcing, _), _) -> not announcing && Activations.times activations > 0) (Foldable.concatMap groupsOf supplies)
      -- What needs only to stay is spent by none (Claim.satisfiable).
      contested = Set.filter ((/= ClaimAxis.Staying) . fst) (Claim.contested (fmap (\((activations, _, _, _, _), _) -> Activations.claims activations) groups))
      profiles = fmap (ceilingProfile clauses contested) groups
      converting = fmap (\(_, yield, _, _) -> Production.unitsOf (yieldMana yield)) (Foldable.concatMap (filter (\(activations, yield, _, _) -> (yieldX yield == Just 1) && (Activations.times activations > 0))) atTwo)
      discounted (activations, yield, _, own) = yieldX yield == Just 2 && Activations.times activations > 0 && Foldable.any ((< 2) . demandSize) (eatenWays (everyCharge own))
  Monad.guard (Foldable.all ((<= 1) . Foldable.length) converting)
  Monad.guard (not (Foldable.any (Foldable.any discounted) atTwo))
  pure
    MkCeiling
      { ceilingGroups = Map.fromListWith (+) (fmap (\(yields, times, _) -> (yields, times)) profiles),
        ceilingDoubling = Map.unionsWith (<>) (fmap (\(_, _, doubling) -> doubling) profiles),
        ceilingLifeForMana = ListUtils.nubOrd (fmap (\(_, _, manaType) -> ceilingSupply clauses (lifeForManaUnit manaType)) lifeForMana),
        ceilingConverters = ListUtils.nubOrd (fmap (ceilingSupply clauses) (Foldable.concat converting))
      }

-- A NECESSARY condition for payableResolutionsGiven, asked before it because
-- it costs no walk: Hall's condition over each resolution's own demands,
-- against the pool and every group taken at its ceiling, each activation
-- making whichever of its yields serves the demands at hand best. The life and
-- energy a group pays are dropped, and so is CR 106.6's restriction, all of
-- which only refuse more; so where this fails the walk does too. sourceCeiling
-- sums the groups by profile once per sweep, so this is a pass over distinct
-- profiles rather than sources.
--
-- An object two groups could take goes to one of them (CR 118.3): of the
-- activations that could each have one of their own, the ones adding the most
-- (Claim.heaviest). What each group eats is counted against the size of the
-- whole cost alone (`balanced`), the mana made having to pay for both.
--
-- Mana that grows with the cost is held to its TYPES alone, unbounded in
-- number: CR 116.2c's life for mana, and a CR 701.10f doubling of every type
-- the pool, a group or another doubling could hold. A demand set one of those
-- serves is met.
--
-- A group announcing an X (CR 601.2b by way of CR 602.2b) adds X mana for
-- the {X} it eats, so it converts mana and never adds any: a demand set its
-- yield serves is held to every unit the pool and the groups could make, and
-- met outright beside mana that grows. The yield of X mana is the one printed
-- shape, payableResolutionsGiven's `xCeiling` assumption too; ceilingOf
-- decides nothing past it. Parun.ManaSpec's "mana ceiling" group pins this to
-- the walk's answer.
--
-- Mana without an end (`sourceEndless`) is no part of the ceiling: what it pays
-- is off each resolution first, its own restriction dropped too.
--
-- Not `jointly`, neither is held against a cost: what each group could make by
-- itself, for a caller asking of more than the board as it stands
-- (Parun.Engine.Cost.couldReach).
--
-- `costClauses` is costClausesFor's answer for the subject on `gs`.
ceilingAdmits :: Bool -> ManaSpending.ManaSpending -> [SpendManaAsThough.SpendManaAsThough] -> Sources -> PlayerId.PlayerId -> ManaCost.ManaCost -> GameState.GameState -> Bool
ceilingAdmits jointly spending costClauses swept pid cost gs =
  let clauses = sourceClauses swept
      servesCost
        | costClauses == clauses = serves
        | otherwise = serves . rewriteSupply costClauses
      pooled = fmap (rewriteSupply clauses . supplyOf (const Set.empty)) (Production.unitsOf (Game.poolOf pid gs))
      -- What the doublings make of every type the pool, a group, life for mana
      -- or another doubling could hold.
      doubledFrom ceiling_ =
        let bounded =
              pooled <> ceilingLifeForMana ceiling_ <> ceilingConverters ceiling_ <> do
                (yields, _, _) <- Map.keys (ceilingGroups ceiling_)
                Foldable.concat yields
            close made =
              let grown =
                    Set.union
                      made
                      ( Set.unions
                          ( do
                              (manaType, supplies) <- Map.toList (ceilingDoubling ceiling_)
                              Monad.guard (Set.member manaType made)
                              supply <- supplies
                              pure (supplyMade supply)
                          )
                      )
               in if grown == made then made else close grown
            made_ = close (Set.unions (fmap supplyMade bounded))
         in Foldable.concat (Map.elems (Map.restrictKeys (ceilingDoubling ceiling_) made_))
      reachable ceiling_ (demands, generic, _) =
        let wanted_ = demands <> List.genericReplicate generic anyTypeDemand
            servesAny subset supply = Foldable.any (servesCost supply) subset
            unbounded = ceilingLifeForMana ceiling_ <> doubledFrom ceiling_
            -- The most the groups could come to, one activation of each being
            -- worth this.
            summed worth =
              let (free, rivals) = List.partition (\((_, _, pool), _) -> not jointly || Maybe.isNothing pool) (Map.toList (ceilingGroups ceiling_))
               in Foldable.sum (fmap (\(profile, times) -> times * worth profile) free)
                    + Claim.heaviest (Maybe.mapMaybe (\(profile@(_, _, pool), times) -> fmap (\objects -> (worth profile, objects, times)) pool) rivals)
            couldServe subset =
              Natural.length (filter (servesAny subset) pooled)
                + summed (\(yields, _, _) -> Foldable.foldl' max 0 (fmap (Natural.length . filter (servesAny subset)) yields))
            balanced =
              not jointly
                || not (Foldable.null unbounded)
                || not (Foldable.null (sourceEndless swept))
                || Natural.length wanted_ <= Natural.length pooled + summed (\(yields, eaten, _) -> Natural.minusSaturating (Foldable.foldl' max 0 (fmap Natural.length yields)) eaten)
            -- Every unit made, whatever it serves: what a conversion could turn
            -- into the demands at hand.
            made = couldServe (Set.singleton anyTypeDemand)
            converted subset = Foldable.any (servesAny subset) (ceilingConverters ceiling_)
            demandedIn subset = Natural.length (filter (\x -> Foldable.elem x subset) wanted_)
            met subset
              | Foldable.any (servesAny subset) unbounded = True
              | converted subset = not (Foldable.null unbounded) || demandedIn subset <= made
              | otherwise = demandedIn subset <= couldServe subset
         in balanced && Foldable.all met (List.subsequences (Set.toList (Set.fromList wanted_)))
      owed = Maybe.mapMaybe (owedPast (const True) costClauses swept) (resolutions spending cost)
   in Foldable.any (maybe (const True) reachable (sourceCeiling swept)) owed
        || Foldable.any (\(_, after) -> ceilingAdmits jointly spending costClauses after pid cost gs) (sourceBursts swept)

-- CR 118.3 asked of the board activating no mana ability: the claims, the
-- counters, CR 107.14's energy and CR 119.4's life the rest of the cost spends,
-- held by themselves -- payableResolutionsGiven's guards on its pool-only board.
activatingNothing :: PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> [CounterClaim.CounterClaim Keyword.Keyword] -> [Claim.Type.Claim] -> GameState.GameState -> Bool
activatingNothing pid committed committedEnergy committedCounters claimed gs =
  Claim.satisfiable claimed
    && Claim.countersSatisfiable committedCounters
    && committedEnergy <= Game.energyOf pid gs
    && Event.lifePayable pid gs committed

-- ONE option a group offers a board: the mana it would add, the mana its own
-- activations would eat (CR 602.2b), and what those activations spend besides.
--
-- The demands and the supplies are ONE record because they are one fact -- k
-- activations of one route -- and separating them would let a board take the
-- yield of an activation whose cost it never served.
data SourceOption = MkSourceOption
  { optionSupplies :: [Supply],
    optionDemands :: [Demand],
    optionClaims :: [Claim.Type.Claim],
    optionLife :: Natural.Type.Natural,
    -- | The life their effects then take, where the sources keep it (`Kept`).
    optionHarm :: Natural.Type.Natural,
    optionEnergy :: Natural.Type.Natural,
    -- | The counters these activations remove, where another group or the cost
    -- could take one of them; `optionTimes` already holds any others.
    optionCounters :: [CounterClaim.CounterClaim Keyword.Keyword],
    -- | How many activations this is.
    optionTimes :: Natural.Type.Natural,
    -- | CR 701.10f: one entry per activation that doubles the pool, each saying
    -- what one unit of a type in the pool becomes, in activation order.
    optionDoublings :: [Map.Map ManaType.ManaType [Supply]],
    -- | Two or more activations taking objects out of a zone, or sharing their
    -- source's counters, one by one: a board may put them at different
    -- positions. Empty for any other option.
    optionEach :: [SourceOption],
    -- | Whether one of these activations is the one a reduction of only the nth
    -- in a turn reaches (Activations.chargesNext).
    optionNext :: Bool,
    -- | Whether they need their source where it is (Activations.rooted).
    optionRooted :: Bool,
    -- | The permanents they count on (Activations.needs).
    optionNeeds :: Set.Set (ObjectId.ObjectId, NeededAt.NeededAt)
  }
  deriving (Eq, Ord, Show)

-- An option's activations, one by one where it says them (`optionEach`).
activationsOf :: SourceOption -> [SourceOption]
activationsOf option = if Foldable.null (optionEach option) then [option] else optionEach option

-- Activations of one group as the option taking them all.
together :: [SourceOption] -> SourceOption
together each =
  MkSourceOption
    { optionSupplies = Foldable.concatMap optionSupplies each,
      optionDemands = Foldable.concatMap optionDemands each,
      optionClaims = Foldable.concatMap optionClaims each,
      optionLife = Foldable.sum (fmap optionLife each),
      optionHarm = Foldable.sum (fmap optionHarm each),
      optionEnergy = Foldable.sum (fmap optionEnergy each),
      optionCounters = Foldable.concatMap optionCounters each,
      optionTimes = Foldable.sum (fmap optionTimes each),
      optionDoublings = Foldable.concatMap optionDoublings each,
      optionEach = if Foldable.null (drop 1 each) then [] else each,
      optionNext = Foldable.any optionNext each,
      optionRooted = Foldable.any optionRooted each,
      optionNeeds = foldMap optionNeeds each
    }

-- Whether a claim takes its objects out of their zone, their abilities with them.
removes :: Claim.Type.Claim -> Bool
removes claim = case Claim.Type.axis claim of
  ClaimAxis.Removal _ -> True
  ClaimAxis.Tapping -> False
  ClaimAxis.Untapping -> False
  ClaimAxis.Unattaching -> False
  ClaimAxis.Controlling -> False
  ClaimAxis.Staying -> False

-- One source's contribution to the supply side, as the OPTIONS each of its
-- GROUPS of mana abilities offers (see the collapse below): each option is that
-- group -- read as one supply per mana it adds -- repeated as many times as it is
-- taken, paired with what those activations SPEND: the claims they make on objects
-- (Parun.Types.ClaimAxis), and the life and energy they pay (manaSuppliesGiven).
-- payableResolutions picks exactly ONE option per group, so a board can take
-- several of one source's abilities (CR 605.3a).
--
-- How many times is enumerated, 0 up to the ceiling, for an option that SPENDS
-- something a board is measured against -- a CONTENDED claim on objects, or CR
-- 119.4's life -- and fixed at the ceiling for one that spends neither. That
-- asymmetry is the whole of #1126: the clauses payableResolutions asks of a board
-- only ever grow as supplies are added, so a free source is never worth taking
-- fewer times -- but a claiming or a life-paying one is, since the objects and the
-- life it leaves alone are what another source's cost, or the cost being paid, can
-- then have. Ashnod's Altar and Phyrexian Tower beside one creature buy one
-- sacrifice between them, and whose is the player's to choose; a Treasonous Ogre
-- activated fewer times than it could be is the life half of the same thing.
--
-- `contends` is the CALLER's answer to "do this group's claims meet any other
-- group's?", which is a fact about the whole board and not about this source
-- (payableResolutionsGiven builds it). Where they meet nothing, declining an
-- activation frees an object no other claim wants, so the maximum is never worth
-- undercutting -- and taking the maximum is always satisfiable, `times` being
-- Claim.repeats' own answer for these claims alone. LIFE is never isolated, one
-- life total serving every source, so a life-paying source widens whatever its
-- claims do.
--
-- That is what keeps CR 107.5's {T} affordable: every land and every mana
-- creature claims itself, so without the test a board of n sources would be 2^n
-- boards below; see #1725. It does not bound the case where they genuinely meet --
-- a Springleaf Drum beside n mana creatures widens all n -- whose unpayable costs
-- payableResolutionsGiven's relaxation refuses before that search, and whose
-- payable ones the most-activations-first order below reaches early.
--
-- The COLLAPSE is where several yields become one option, and it is exact rather
-- than a shortcut. Where a yield adds at most one mana, its option is at most one
-- supply, and one supply is already "one mana that could be any of these types":
-- the union over such yields is precisely what an Urborg'd Mountain or a Birds of
-- Paradise puts on the table. A yield adding NO mana is dropped by the same
-- union, which changes no answer, since both of payableResolutions' board clauses
-- only ever grow as supplies are added.
--
-- It is also what keeps the search below small: Birds of Paradise's five yields
-- collapse to one option, so five Birds are one board rather than 5^5. A yield
-- adding SEVERAL mana cannot join a union -- "one mana of any of these types"
-- cannot speak for Sol Ring's {C}{C} -- so it stays its own option.
--
-- Collapsed PER whole answer (Parun.Types.Activations: the count, the claims, the
-- life and the energy), which is what lets a repeatable source MIX its yields across
-- activations: each activation of Phyrexian Altar ("Sacrifice a creature: Add one
-- mana of any color") chooses a colour on its own, so two creatures buy one red
-- and one green, and the union repeated twice says exactly that where one option
-- per yield said "two of one colour" (#1131). Exact because the KEY is what an
-- activation costs: every yield in a group is reachable by the same number of
-- activations spending the same objects, life and energy, so k of them are k
-- supplies of the union, claim Claim.scale k, and pay k times the life and energy.
--
-- A multi-mana yield mixes the same way, one activation at a time: a GROUP's
-- alternatives are its one-mana union (per CR 106.6 key, below) and each
-- multi-mana yield on its own, and k activations take a MULTISET of k of them.
-- Cadaverous Bloom's two activations buy {B}{B}{G}{G} as well as four of one
-- colour (Parun.CostSpec's Cadaverous Bloom group). A group activated at most
-- once (every {T} ability) or with one alternative (every group of one-mana
-- yields) makes the options it always did; only a repeatable group of m >= 2
-- alternatives grows, from m options for k activations to C(k + m - 1, m - 1).
--
-- Two GROUPS are not mixed into one option but each offers its own, so a board
-- takes both: Skyshroud Elf's "{T}: Add {G}" sits at an earlier position than
-- its "{1}: Add {R} or {W}" and pays it (payableResolutionsGiven's
-- `formsOf`, or its `orderings` where the second is no conversion). Two groups of one source drawing on one object -- a filter
-- land's two {T} routes -- contend like any two sources' claims, so each is
-- taken 0 up to its ceiling and Claim.satisfiable refuses the board taking both.
-- CR 107.6's {Q}, which no claim carries, is capped per group alone.
-- data/cards/, scanned 2026-09-30 for a card with two mana abilities whose costs
-- both hold it, has none.
--
-- The TAGS mix by union, and there too the union is exact: manaOptionsOfGiven
-- stamps one tag set on every unit of every yield of a source, because CR 106.3
-- makes them all facts about that one source.
--
-- `board` is every group's claims on the board, each under its shape
-- (`boardClaims`), which the cover below reads.
--
-- `demanded` and `needs` bound the EXCLUSIVE groups below, and only them: how
-- many mana every payment on the board could ask for at most, and for each type
-- some typed demand names, as spent or as actually made (`Need`), how many typed
-- demands on the board could take it (payableResolutionsGiven's `demandBound`
-- and `typedNeeds`).
sourceOptions :: [SpendManaAsThough.SpendManaAsThough] -> (ManaUnit.ManaUnit -> Set.Set PaymentSubject.PaymentSubject) -> ([Claim.Type.Claim] -> Bool) -> [(Maybe GroupShape, [Claim.Type.Claim])] -> Natural.Type.Natural -> Map.Map Need Natural.Type.Natural -> [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)] -> [(Maybe ObjectId.ObjectId, [SourceOption])]
sourceOptions clauses admitting contends board demanded needs supplies =
  let relevant = Map.keysSet needs
      -- The needs one supply could take, by `serves` itself.
      servesOf supply = Set.filter (\(manaType, actual) -> serves supply (ofTypes (Set.singleton manaType)) {demandActual = actual}) relevant
      -- What a board could tell of a supply: two alike here serve alike.
      normalOf supply = (servesOf supply, Foldable.all (not . Set.null) (supplyTypes supply) && supplyGeneric supply, supplyTags supply, supplyAdmits supply)
      groups = groupsOf supplies
      -- What a payment of `demanded` mana could use of one yield: that many of
      -- each kind of unit, a triggered mana ability's kept beside the source's
      -- own (CR 605.4a).
      sufficing units =
        let kinds = Map.fromListWith (+) (fmap (\unit -> (normalOf unit, 1 :: Natural.Type.Natural)) units)
            keeping (seen, kept) unit =
              let kind = normalOf unit
                  n = Map.findWithDefault 0 kind seen
               in if n >= demanded then (seen, kept) else (Map.insert kind (n + 1) seen, unit : kept)
         in if Foldable.all (<= demanded) kinds then units else reverse (snd (Foldable.foldl' keeping (Map.empty, []) units))
      -- CR 106.6 joins the key the narrow yields are unioned by, so the collapse
      -- never unions a mana one payment admits with one it does not into a supply
      -- that is neither, nor one the payer picks the type of with one somebody
      -- else does (ManaUnit.undecided). Such a group offers the two as separate
      -- ALTERNATIVES, which is what they are: one activation makes one or the
      -- other. A narrow yield holds at most one unit, so the fold is that unit's
      -- own answer and the key is exact. A yield adding no mana is no alternative: an activation
      -- taking it is dominated by one taking any other, or by one fewer.
      --
      -- CR 106.1a's "in any combination of colors" collapses the same way at
      -- any size: wide yields alike but for their types, which between them
      -- are every multiset of n units over the types T they use, are n
      -- supplies each of any type in T. Exact, since a matching taking those
      -- n supplies takes some multiset of T. Wizard's Rockets' X = 6 is one
      -- alternative, not 210.
      --
      -- Yields alike in how many units of each kind they hold (`families`)
      -- collapse as far as they are every combination, kind by kind where the
      -- kinds are chosen apart: Grand Architect's {C}{C} and Pili-Pala's one
      -- mana of any color (`turnsOf`) are one alternative, not five, and
      -- Weirding Wood's two mana of any one color beside Dawn's Reflection's two
      -- in any combination are five, not 65 (`freed`).
      alternativesOf yields =
        let (narrow, wide) = List.partition (\units -> Foldable.length units <= 1) yields
            unions =
              fmap
                (\((admits, generic, _), units) -> collapsed admits generic units)
                (Map.toList (Map.fromListWith (<>) (fmap (\units -> ((foldMap admitting units, Foldable.all paysGeneric units, Foldable.any ManaUnit.undecided units), units)) narrow)))
            blank unit = (unit {ManaUnit.manaType = ManaType.Colorless}, admitting unit)
            -- A yield's types under the kind of unit each is.
            kindsIn units = fmap List.sort (Map.fromListWith (<>) (fmap (\unit -> (blank unit, [ManaUnit.manaType unit])) units))
            families = Map.elems (Map.fromListWith Set.union (fmap (\units -> let kinds = kindsIn units in (fmap Natural.length kinds, Set.singleton kinds)) wide))
            supplyFor (unit, admits) types = rewriteSupply clauses (supplyAmong admits (paysGeneric unit) (fmap (\manaType -> unit {ManaUnit.manaType = manaType}) (Set.toList types)))
            suppliesFor kind (types, free, n) = fmap (supplyFor kind . Set.singleton) types <> List.genericReplicate n (supplyFor kind free)
            spread members =
              let ways = Map.unionsWith Set.union (fmap (fmap Set.singleton) (Set.toList members))
                  apart = toInteger (Set.size members) == Foldable.product (fmap (toInteger . Set.size) ways)
               in if apart
                    then fmap (Foldable.concat . Map.elems) (Map.traverseWithKey (\kind each -> fmap (suppliesFor kind) (freed each)) ways)
                    else fmap (Foldable.concat . Map.elems . Map.mapWithKey (\kind -> fmap (supplyFor kind . Set.singleton))) (Set.toList members)
         in case ListUtils.nubOrd (filter (not . Foldable.null) (unions <> Foldable.concatMap spread families)) of
              [] -> [[]]
              some -> some
      optionsFor group@((activations, _, doubling, announcing, _), xEntries) =
        let twin = Just (shapeOf group)
            rivals =
              Foldable.concatMap snd (filter (\(shape, _) -> shape /= twin) board)
            entries = fmap (\(units, own, _) -> (units, own)) xEntries
            claims = Activations.claims activations
            life = Activations.life activations
            energy = Activations.energy activations
            times = Activations.times activations
            contended = contends claims
            -- A yield whose own claim is narrower than its route's (Priest of
            -- Yawgmoth's, per sacrifice candidate) is an alternative carrying
            -- that claim: never unioned with another, since each spends a
            -- different object, and taking k of them claims what each one does.
            -- One activation of the Priest is then none or exactly one of its
            -- yields, rather than one group per yield multiplying the boards.
            -- Parun.ManaSpec's Priest of Yawgmoth group is the proof.
            exclusive = not sharing && not announcing && Foldable.any ((/= untaken activations) . untaken . snd) entries
            untaken each = each {Activations.charges = [], Activations.chargesNext = [], Activations.takes = [], Activations.turned = 0, Activations.needs = Set.empty}
            -- Whether some activation removes counters another group or the
            -- cost could take, each kept back being worth something then.
            rivalled = Foldable.any (not . Foldable.null . Activations.takes) (activations : fmap snd entries)
            -- Activations each at an X of its own, out of the counters the
            -- source carries (Activations.counters).
            sharing = Foldable.any ((> 0) . Activations.counters . snd) entries
            -- Each alternative carries the totals ITS activation could be
            -- charged, and the counters it removes: the group's, or for an
            -- announced X the ones at that X, or beside a permanent changing
            -- them (`countingOn`) the ones there. And what it counts on, the
            -- one counting on the most first, making the most.
            charged = Activations.charges activations
            chargedNext = Activations.chargesNext activations
            varied = Foldable.any ((/= charged) . Activations.charges . snd) entries
            byX = List.sortOn (\((_, _, _, _, needed), _) -> Ord.Down (Set.size needed)) (Map.toList (Map.fromListWith (flip (<>)) (fmap (\(units, own, x) -> ((x, Activations.charges own, Activations.chargesNext own, Activations.takes own, Activations.needs own), [units])) xEntries)))
            alternatives =
              if exclusive
                then fmap (\((supplied, own, needed), n) -> ((supplied, own, charged, chargedNext, Activations.takes activations, needed), n)) (exclusiveAlternatives entries)
                else case ( do
                              ((_, eaten, eatenNext, removed, needed), yields) <- byX
                              alternative <- alternativesOf yields
                              Monad.guard (not (Foldable.null alternative))
                              pure ((alternative, claims, eaten, eatenNext, removed, needed), times)
                          ) of
                  [] -> [(([], claims, charged, chargedNext, Activations.takes activations, Set.empty), times)]
                  some -> some
            eats = Foldable.any (\(_, own) -> eatsMana own || not (Foldable.null (Activations.chargesNext own))) entries
            -- A mana-EATING option is always worth taking fewer times, for the same
            -- reason a claiming or a life-paying one is: what it does not activate
            -- is mana the rest of the board no longer owes. The free-and-uncontended
            -- shortcut below rests on a board's clauses only ever GROWING as
            -- supplies are added, which stops being true the moment an option adds
            -- a demand as well.
            --
            -- An exclusive group is taken at most `demanded` times: every one of
            -- its alternatives adds mana, so a board taking more activations
            -- than there are mana to demand leaves one unused, and dropping it
            -- frees its claim. Nor more than its alternatives' own claims allow.
            --
            -- The most activations FIRST: the walk below stops at the first board
            -- that pays, and the boards taking the most mana are the likeliest,
            -- so a Springleaf Drum beside twenty Llanowar Elves pays {20} on its
            -- second board rather than near its 2^21st; see #6413.
            ceiling_ = if exclusive then Foldable.minimum [times, demanded, Foldable.sum (fmap snd alternatives)] else times
            counts =
              if not eats && not rivalled && (Foldable.null claims || not contended) && life == 0 && energy == 0
                then [ceiling_]
                else reverse [0 .. ceiling_]
            -- CR 107.4e's hybrid and CR 107.4f's Phyrexian inside a mana ability's
            -- OWN cost, resolved the way the cost being paid is: one option per
            -- resolution, so the board picks. ManaSpending.AsProduced because this
            -- is a mana ability's activation, which no printed CR 118.14 clause reaches.
            -- Each activation takes a resolution of its own: one Blood Celebrant
            -- {B} is a Swamp's and the next is K'rrik's life.
            single (supplied, own, _, _, removed, needed) (demands, generic, owed) =
              MkSourceOption
                { optionSupplies = supplied,
                  optionDemands = demands <> List.genericReplicate generic anyTypeDemand,
                  optionClaims = own,
                  optionLife = life + owed,
                  optionHarm = Activations.harms activations,
                  optionEnergy = energy,
                  optionCounters = removed,
                  optionTimes = 1,
                  optionDoublings = if Map.null doubling then [] else [fmap (fmap (rewriteSupply clauses . supplyOf admitting)) doubling],
                  optionEach = [],
                  optionNext = False,
                  optionRooted = Activations.rooted activations,
                  optionNeeds = needed
                }
            -- These activations with one of them the one a reduction of only
            -- the nth reaches, begun ahead of the others (CR 601.2f, 602.2b).
            discounted taken = do
              (alternative@(_, _, _, eatenNext, _, _), rest) <- ListUtils.nubOrd (picking taken)
              way <- eatenWays eatenNext
              ways <- resolved (Natural.length rest) rest
              pure (together ((single alternative way) {optionNext = True} : zipWith single rest ways))
            picking taken = zipWith (\before (x, after) -> (x, before <> after)) (List.inits taken) (Maybe.mapMaybe List.uncons (List.tails taken))
            resolved k taken =
              if announcing || varied
                then traverse (\(_, _, eaten, _, _, _) -> eatenWays eaten) taken
                else boundedMultisets k (fmap (\way -> (way, k)) (eatenWays charged))
         in case (exclusive && not eats && not rivalled && life == 0 && energy == 0, coverOptions (not (Foldable.null claims) && contended) rivals ceiling_ entries) of
              _ | sharing -> do
                supplied <- drawing times entries
                let made = fmap (\(removed, units) -> (units, claims, charged, chargedNext, removed, foldMap (Activations.needs . snd) entries)) supplied
                discounted made <> fmap (together . zipWith single made) (traverse (const (eatenWays charged)) supplied)
              (True, Just covered) -> covered
              _ -> do
                k <- counts
                taken <- boundedMultisets k alternatives
                discounted taken <> do
                  ways <- resolved k taken
                  pure
                    MkSourceOption
                      { optionSupplies = Foldable.concatMap (\(supplied, _, _, _, _, _) -> supplied) taken,
                        optionDemands = Foldable.concatMap (\(demands, generic, _) -> demands <> List.genericReplicate generic anyTypeDemand) ways,
                        optionClaims = if exclusive then Foldable.concatMap (\(_, own, _, _, _, _) -> own) taken else Claim.scale k claims,
                        optionLife = k * life + Foldable.sum (fmap (\(_, _, owed) -> owed) ways),
                        optionHarm = k * Activations.harms activations,
                        optionEnergy = k * energy,
                        optionCounters = Foldable.concatMap (\(_, _, _, _, removed, _) -> removed) taken,
                        optionTimes = k,
                        optionDoublings = if Map.null doubling then [] else List.genericReplicate k (fmap (fmap (rewriteSupply clauses . supplyOf admitting)) doubling),
                        optionEach = if k > 1 && Foldable.any (\(_, own, _, _, _, _) -> Foldable.any removes own) taken then zipWith single taken ways else [],
                        optionNext = False,
                        optionRooted = Activations.rooted activations,
                        optionNeeds = foldMap (\(_, _, _, _, _, needed) -> needed) taken
                      }
      -- What a group sharing its source's counters (Petalmane Baku's "Remove X
      -- ki counters") could add, as the counters each activation removes and the
      -- units it makes, one list per way to share them out; at most `most`
      -- activations. Exact:
      --
      --   * two activations making mana that serves alike (`normalOf`) are one
      --     at both their counters, made where the first was, so each kind is
      --     made at most once, and Dreadship Reef's "any combination" is one
      --     activation;
      --   * a kind another beats, as exclusiveAlternatives', is never made;
      --   * no counter kept back buys anything, so the kinds made take every
      --     one the source carries, up to the `demanded` mana one could spend.
      --     Where another group or the cost could take one (`rivalled`), every
      --     number of them is tried.
      --
      -- data/scenarios/mana's cr-605-3a-petalmane-baku-twice-casts-scarwood-goblins
      -- is the proof, and
      -- cr-118-3-one-petalmane-baku-does-not-make-three-colors-out-of-four-ki-counters
      -- the bound.
      drawing most entries =
        let byRemoved = Map.fromListWith (flip (<>)) (fmap (\(units, own) -> (Activations.counters own, [units])) entries)
            carriedBy = Foldable.foldl' max 0 (fmap (Activations.carried . snd) entries)
            takenAt = Map.fromList (fmap (\(_, own) -> (Activations.counters own, Activations.takes own)) entries)
            rivalled = Foldable.any (not . Foldable.null) takenAt
            -- One mana of any color is one supply, but two activations making
            -- one each could make two colors: told apart where more mana is.
            apart = Foldable.any ((> 1) . Foldable.length . alternativesOf) (Map.delete 1 byRemoved)
            unitsAt yields = if apart then fmap (fmap (rewriteSupply clauses . supplyOf admitting)) yields else alternativesOf yields
            kinds =
              Map.fromListWith
                (Map.unionWith const)
                ( do
                    (removed, yields) <- Map.toList byRemoved
                    units <- unitsAt yields
                    Monad.guard (not (Foldable.null units))
                    pure (Set.fromList (fmap normalOf units), Map.singleton removed units)
                )
            beats better worse = case (Set.toList better, Set.toList worse) of
              ([(needsB, anyB, tagsB, admitsB)], [(needsW, anyW, tagsW, admitsW)]) -> anyB == anyW && tagsB == tagsW && admitsB == admitsW && Set.isProperSubsetOf needsW needsB
              _ -> False
            kept = Map.elems (Map.filterWithKey (\kind _ -> not (Foldable.any (\other -> beats other kind) (Map.keys kinds))) kinds)
            useful = max 1 demanded
            shares left pending = case pending of
              [] -> [[]]
              ways : more -> do
                let after = Natural.length more
                n <- [1 .. min useful left]
                Monad.guard (n + after <= left)
                -- What the rest could not take, this one does.
                Monad.guard (n == useful || left - n <= after * useful)
                units <- Maybe.maybeToList (Map.lookup n ways)
                fmap ((Map.findWithDefault [] n takenAt, units) :) (shares (left - n) more)
         in do
              made <- List.sortOn (\some -> (Foldable.null some, Foldable.length some)) (List.subsequences kept)
              drawn <- if rivalled then reverse [0 .. carriedBy] else [carriedBy]
              Monad.guard (Natural.length made <= min most drawn)
              shares drawn made
      -- An exclusive group spending no mana, life or energy whose every yield
      -- is units of one type and claims one object out of a pool: Food Chain's
      -- "X mana of any one color", which pairs every amount with every
      -- colour. Its options are found by which candidates it takes and what
      -- each colour has to COVER rather than by enumerating colours, and that
      -- is exact:
      --
      --   * which candidates: a set no candidate outside it DOMINATES one
      --     inside -- adds as many units or more, in every colour, and is
      --     wanted by no claim the inside one is not (`signature`). Swapping
      --     the inside one for it only adds units: an unused one is free, and
      --     a claim holding it can hold the inside one instead. Uncontested,
      --     that is the `count` largest. Contested, fewer activations leave
      --     candidates to the rival, so every count from `count` down.
      --   * which colours: for each `Need`, the blocks whose units serve it,
      --     each colour told by the needs it serves (`servesOf`) rather than by
      --     its `supplyTypes`, which Chromatic Orrery makes alike for black and
      --     green that are still two colours to a confined X (CR 609.4b). A
      --     block serving none of them serves only generic demands, as every
      --     colour does, so it takes any one. A block serving a need can be
      --     re-matched so the need's units come from as few blocks as possible,
      --     so the blocks a need takes leave it short once their smallest is
      --     dropped (at most its count). And one block meeting the whole need
      --     may as well be the smallest such of those making the same colours:
      --     swapping it with whoever holds that one hands them a larger block.
      --     The scenario
      --     emblazoned-golem-under-chromatic-orrery-spends-food-chain-s-black-and-green-on-x
      --     proves the key.
      --
      -- A TWIN's claims (`twin`), a second Food Chain's, discriminate nothing:
      -- its blocks are this group's, so a board taking both may hand them all
      -- to this group, its count bounded by `demanded` as before.
      --
      -- Parun.ManaSpec's Food Chain group casts Progenitus off forty-five
      -- creatures, beside a rival for them or not, which every colour in every
      -- amount made billions of boards. Nothing for any other group, which the
      -- enumeration above takes.
      coverOptions contended rivals count entries =
        let raw = do
              (units, own) <- entries
              Monad.guard (not (Foldable.null units))
              pure (sufficing (fmap (rewriteSupply clauses . supplyOf admitting) units), Activations.claims own)
            single units = case units of
              first : rest | Foldable.all ((== servesOf first) . servesOf) rest && Foldable.all (\u -> supplyTags u == supplyTags first && supplyAdmits u == supplyAdmits first) rest -> Just (Natural.length units, (supplyTags first, supplyAdmits first), servesOf first)
              _ -> Nothing
            -- The candidates an activation takes one of, each told by its
            -- signature.
            candidatesOf own = case own of
              [claim] | Claim.Type.count claim == 1, Maybe.isNothing (Claim.Type.selection claim) -> Just (Map.fromListWith Set.union (fmap (\oid -> (signature (Claim.Type.axis claim, oid), Set.singleton oid)) (Set.toList (Claim.Type.pool claim))))
              _ -> Nothing
            -- The other claims that could hold this object; one with a
            -- selection tells its objects apart, so it names this one.
            signature (axis, oid) =
              Set.fromList
                (fmap (\(i, rival) -> (i, if Maybe.isJust (Claim.Type.selection rival) then Just oid else Nothing)) (filter (\(_, rival) -> (Claim.Type.axis rival == axis) && Set.member oid (Claim.Type.pool rival)) (zip [0 :: Int ..] rivals)))
            widened = zipWith (\x y -> x {Claim.Type.pool = Set.union (Claim.Type.pool x) (Claim.Type.pool y)})
         in do
              yielded <- traverse (\(units, own) -> (,,) <$> single units <*> pure (units, own) <*> candidatesOf own) raw
              -- What each candidate makes of one amount, in every kind it could:
              -- an Island and a Swamp are no class to Squandered Resources, each
              -- making its own color (CR 106.7).
              let offers = Map.fromListWith Set.union $ do
                    ((amount, rest, types), _, candidates) <- yielded
                    oid <- Foldable.concatMap Set.toList candidates
                    pure ((amount, rest, oid), Set.singleton types)
                  offering amount rest oid = Map.findWithDefault Set.empty (amount, rest, oid) offers
                  described = do
                    ((amount, rest, types), (units, own), candidates) <- yielded
                    offered <- Set.toList (foldMap (Set.map (offering amount rest)) candidates)
                    let alike = Set.filter ((== offered) . offering amount rest)
                    pure
                      ( (amount, rest, offered),
                        (fmap (\claim -> claim {Claim.Type.pool = alike (Claim.Type.pool claim)}) own, Map.singleton types units, Map.filter (not . Set.null) (fmap alike candidates))
                      )
              let classes =
                    List.sortOn
                      (\(amount, _, _, _, _) -> Ord.Down amount)
                      ( do
                          ((amount, rest, _), (own, colours, sigs)) <- Map.toList (Map.fromListWith (\(a, x, c) (b, y, d) -> (widened a b, Map.union x y, Map.unionWith Set.union c d)) described)
                          pure (amount, rest, own, colours, sigs)
                      )
                  held = do
                    (_, _, _, _, sigs) <- classes
                    Map.elems sigs
              -- Each candidate in one class, so the classes' cells partition them.
              Monad.guard (Foldable.sum (fmap Set.size held) == Set.size (Set.unions held))
              let -- Each class's candidates split by signature, every dominator
                  -- of a cell ahead of it.
                  cells =
                    List.sortOn
                      (\(_, amount, _, colours, sig, _) -> (Ord.Down amount, Set.size sig, Ord.Down (Set.size colours)))
                      ( do
                          (i, (amount, rest, _, colours, sigs)) <- zip [0 :: Int ..] classes
                          (sig, objects) <- Map.toList sigs
                          pure (i, amount, rest, Map.keysSet colours, sig, Natural.length objects)
                      )
                  dominates (i, amount, rest, colours, sig, _) (j, amount', rest', colours', sig', _) = (i, sig) /= (j, sig') && rest == rest' && amount >= amount' && Set.isSubsetOf colours' colours && Set.isSubsetOf sig sig'
                  sizeOf (_, _, _, _, _, size) = size
                  -- Every set of k candidates no outside one dominates, as how
                  -- many of each cell.
                  closed left chosen pending = case pending of
                    [] -> Monad.guard (left == 0) *> [reverse chosen]
                    cell : more -> do
                      Monad.guard (left <= Foldable.sum (fmap sizeOf pending))
                      m <- reverse [0 .. min left (sizeOf cell)]
                      Monad.guard (m == 0 || Foldable.all (\(other, n) -> n == sizeOf other || not (dominates other cell)) chosen)
                      closed (left - m) ((cell, m) : chosen) more
                  blocksOf taken = do
                    (i, (amount, rest, own, colours, _)) <- zip [0 :: Int ..] classes
                    let n =
                          Foldable.sum
                            ( do
                                ((j, _, _, _, _, _), m) <- taken
                                Monad.guard (j == i)
                                pure m
                            )
                    Monad.guard (n > 0)
                    pure (amount, (rest, own), colours, n)
                  served need = Foldable.find (Set.member need . fst) . Map.toList
                  -- Every way one need may take blocks out of what is left, as how
                  -- many of each class: none, the smallest block meeting the whole
                  -- need alone, or blocks short of it that stay short once their
                  -- smallest is dropped.
                  covers wanted need available =
                    let offered = do
                          (i, (amount, (rest, _), colours, n)) <- zip [0 :: Int ..] available
                          Monad.guard (n > 0)
                          Monad.guard (Maybe.isJust (served wanted colours))
                          pure (i, amount, (rest, Map.keysSet colours))
                        whole =
                          fmap
                            (\(i, _, _) -> i)
                            ( ListUtils.nubOrdOn
                                (\(_, _, like) -> like)
                                (reverse (filter (\(_, amount, _) -> amount >= need) offered))
                            )
                        short = fmap (\(i, amount, _) -> (i, amount)) (filter (\(_, amount, _) -> amount < need) offered)
                        partial picked total = case picked of
                          [] -> [[]]
                          (i, amount) : rest -> do
                            m <- [0 .. maybe 0 (\(_, _, _, n) -> n) (Maybe.listToMaybe (drop i available))]
                            Monad.guard (m == 0 || total + m * amount - amount < need)
                            more <- partial rest (total + m * amount)
                            pure (List.genericReplicate m i <> more)
                        irredundant chosen = case List.sort
                          ( do
                              i <- chosen
                              (j, amount) <- short
                              Monad.guard (j == i)
                              pure amount
                          ) of
                          [] -> True
                          smallest : _ ->
                            Foldable.sum
                              ( do
                                  i <- chosen
                                  (j, amount) <- short
                                  Monad.guard (j == i)
                                  pure amount
                              )
                              - smallest
                              < need
                     in fmap (: []) whole <> filter irredundant (partial short (0 :: Natural.Type.Natural))
                  takeOut chosen available = do
                    (i, (amount, own, colours, n)) <- zip [0 :: Int ..] available
                    pure (amount, own, colours, n - Natural.length (filter (== i) chosen))
                  assign pending available = case pending of
                    [] ->
                      [ do
                          (i, (_, _, _, n)) <- zip [0 :: Int ..] available
                          _ <- [1 .. n]
                          pure (i, Nothing)
                      ]
                    (wanted, need) : rest -> do
                      chosen <- covers wanted need available
                      more <- assign rest (takeOut chosen available)
                      pure (fmap (\i -> (i, Just wanted)) chosen <> more)
                  blockOf blocks (i, colour) = case Maybe.listToMaybe (drop i blocks) of
                    Nothing -> ([], [])
                    Just (_, (_, own), colours, _) -> case (\z -> served z colours) =<< colour of
                      Just (_, units) -> (units, own)
                      Nothing -> (foldMap snd (Maybe.listToMaybe (Map.toList colours)), own)
                  option blocks =
                    together
                      . fmap
                        ( \each ->
                            let (units, own) = blockOf blocks each
                             in MkSourceOption {optionSupplies = units, optionDemands = [], optionClaims = own, optionLife = 0, optionHarm = 0, optionEnergy = 0, optionCounters = [], optionTimes = 1, optionDoublings = [], optionEach = [], optionNext = False, optionRooted = False, optionNeeds = Set.empty}
                        )
              pure
                ( ListUtils.nubOrd
                    ( do
                        let most = min count (Foldable.sum (fmap sizeOf cells))
                        k <- if contended then reverse [0 .. most] else [most]
                        blocks <- ListUtils.nubOrd (fmap blocksOf (closed k [] cells))
                        fmap (option blocks) (assign (Map.toList needs) blocks)
                    )
                )
      -- An exclusive group's alternatives, cut down to the ones a board could
      -- tell apart, which is exact rather than a prune:
      --
      --   * a yield's units of one kind past `demanded` serve nothing, so they are
      --     dropped (`sufficing`);
      --   * two alternatives alike in what each unit could serve -- the needs
      --     (`servesOf`), whether it could pay generic mana, the tags and the
      --     payments admitting it -- and in how many objects they claim are
      --     one, claiming either's candidates;
      --   * one claiming more objects than another alike in the rest is never
      --     the better choice: Springjack Pasture's X past `demanded`;
      --   * and one whose every unit serves strictly less than another's, on
      --     the same claims, is never the better choice: Food Chain's red where
      --     only green is demanded.
      --
      -- What survives is Food Chain's few amounts in the colours a cast names,
      -- rather than every amount in all five; Parun.ManaSpec's Food Chain group
      -- is the wide board that proves it stays small. Each carries how many
      -- times its own claims let it be taken (Claim.repeats).
      exclusiveAlternatives entries =
        let raw = do
              (units, own) <- entries
              Monad.guard (not (Foldable.null units))
              pure (sufficing (fmap (rewriteSupply clauses . supplyOf admitting) units), Activations.claims own, Activations.needs own)
            widened = zipWith (\x y -> x {Claim.Type.pool = Set.union (Claim.Type.pool x) (Claim.Type.pool y)})
            merged = Map.elems (Map.fromListWith (\(units, a, needed) (_, b, _) -> (units, widened a b, needed)) (fmap (\(units, own, needed) -> ((fmap normalOf units, fmap shape own, needed), (units, own, needed))) raw))
            shape claim = (Claim.Type.axis claim, Claim.Type.count claim)
            -- As many units alike, for fewer objects out of the same pools.
            cheaper (better, betterClaims, betterNeeds) (worse, worseClaims, worseNeeds) =
              betterClaims /= worseClaims
                && betterNeeds == worseNeeds
                && fmap normalOf better == fmap normalOf worse
                && fmap (\claim -> claim {Claim.Type.count = 0}) betterClaims == fmap (\claim -> claim {Claim.Type.count = 0}) worseClaims
                && Foldable.and (zipWith (\x y -> Claim.Type.count x <= Claim.Type.count y) betterClaims worseClaims)
            uniform units = case units of
              first : rest -> if Foldable.all ((== normalOf first) . normalOf) rest then Just (normalOf first) else Nothing
              [] -> Nothing
            dominates (better, betterClaims, betterNeeds) (worse, worseClaims, worseNeeds) =
              betterClaims == worseClaims
                && betterNeeds == worseNeeds
                && Foldable.length better == Foldable.length worse
                && case (uniform better, uniform worse) of
                  (Just (needsB, anyB, tagsB, admitsB), Just (needsW, anyW, tagsW, admitsW)) -> anyB == anyW && tagsB == tagsW && admitsB == admitsW && Set.isProperSubsetOf needsW needsB
                  _ -> False
         in fmap (\alternative@(_, own, _) -> (alternative, Claim.repeats own)) (filter (\alternative -> not (Foldable.any (\z -> dominates z alternative || cheaper z alternative) merged)) merged)
      collapsed admits generic units = if Foldable.null units then [] else [rewriteSupply clauses (supplyAmong admits generic units)]
      -- Taking a group no times is always a way to fill a pool, so a group the
      -- enumeration leaves empty offers that rather than ending every board. A
      -- FENCE: `resolutions` answers at least one way to pay every cost.
      none = MkSourceOption {optionSupplies = [], optionDemands = [], optionClaims = [], optionLife = 0, optionHarm = 0, optionEnergy = 0, optionCounters = [], optionTimes = 0, optionDoublings = [], optionEach = [], optionNext = False, optionRooted = False, optionNeeds = Set.empty}
   in fmap (\group@((_, _, _, _, lender), _) -> (lender, case ListUtils.nubOrd (optionsFor group) of [] -> [none]; some -> some)) groups

-- The count of an ability whose cost only its mana limits (Orochi Leafcaller's
-- {G}): one costing nothing (`endless`), a conversion's (`converts`), or cut by
-- repeatsWithin to what a payment could use.
--
-- No payment reaches it: the walk lists a cost's demands one by one.
unlimitedRepeats :: Natural.Type.Natural
unlimitedRepeats = 2 ^ (32 :: Natural.Type.Natural)

-- CR 605.3a: whether a route can be activated any number of times for nothing
-- at all (Skyshroud Elf's "{1}: Add {R} or {W}" a land's beside Blossoming
-- Tortoise), so that its mana has no end.
endless :: (Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations) -> Bool
endless (activations, yield, _, own) =
  let unspent each =
        Activations.times each == unlimitedRepeats
          && costsNoMana each
          && Foldable.null (Activations.claims each)
          && Activations.life each == 0
          && Activations.harms each == 0
          && Activations.energy each == 0
          && Foldable.null (Activations.takes each)
          && Activations.counters each == 0
   in unspent activations && unspent own && Map.null (yieldDoubling yield) && Maybe.isNothing (yieldX yield)

-- Could an activation be charged no mana, the payer picking among its totals?
costsNoMana :: Activations.Activations -> Bool
costsNoMana activations = Foldable.null (Activations.charges activations) || Foldable.any (Foldable.null . ManaCost.unwrap) (Activations.charges activations)

-- Mana without an end as supplies, each paying any number of the demands it
-- serves (`servesEndlessly`): these units, as `clauses` let them be spent.
endlessSupplies :: [SpendManaAsThough.SpendManaAsThough] -> [ManaUnit.ManaUnit] -> [Supply]
endlessSupplies clauses = fmap (rewriteSupply clauses . supplyOf (const Set.empty))

-- `serves` for such a supply, which a demand for any number of mana takes too.
servesEndlessly :: Supply -> Demand -> Bool
servesEndlessly supply demand = serves supply demand {demandEndless = False}

-- What one way to pay a cost still asks of the rest of the board once the mana
-- without an end, of what `admits` allows, has paid all it can: that mana can
-- all be made before any other ability is activated (CR 605.3a), so nothing is
-- lost by it. Nothing where it leaves a demand for any number of mana, which
-- nothing else pays. `costClauses` is costClausesFor's answer for the payment.
owedPast :: (ManaUnit.ManaUnit -> Bool) -> [SpendManaAsThough.SpendManaAsThough] -> Sources -> ([Demand], Natural.Type.Natural, Natural.Type.Natural) -> Maybe ([Demand], Natural.Type.Natural, Natural.Type.Natural)
owedPast admits costClauses swept (demands, generic, life) =
  let supplies = fmap (rewriteSupply costClauses) (endlessSupplies (sourceClauses swept) (filter admits (sourceEndless swept)))
      paid demand = Foldable.any (\supply -> servesEndlessly supply demand) supplies
      left = filter (not . paid) demands
   in if Foldable.any demandEndless left then Nothing else Just (left, if generic > 0 && paid anyTypeDemand then 0 else generic, life)

-- Whether a route is a CONVERSION: limited by nothing but the one mana it eats,
-- and adding one (Skyshroud Elf's "{1}: Add {R} or {W}"). Activated any number
-- of times at any point of the payment its source is there for (CR 605.3a), it
-- only widens what a mana could be, so payableResolutionsGiven gives it no
-- option on a board but for one activation open as its source leaves (`lateOf`).
-- One needing its source where it is (`turnsOf`'s) is none.
converts :: (Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations) -> Bool
converts (activations, yield, _, own) =
  Activations.times activations == unlimitedRepeats
    && Foldable.null (Activations.claims activations)
    && Activations.life activations == 0
    && Activations.energy activations == 0
    && own == activations
    && not (Activations.rooted activations)
    && Map.null (yieldDoubling yield)
    && Maybe.isNothing (yieldX yield)
    && Natural.length (Production.unitsOf (yieldMana yield)) == 1
    && Foldable.all (\way@(_, _, life) -> life == 0 && demandSize way == 1) (eatenWays (Activations.charges activations))

-- Could an activation be charged mana?
eatsMana :: Activations.Activations -> Bool
eatsMana = Foldable.any (not . Foldable.null . ManaCost.unwrap) . Activations.charges

-- Every total an activation could be charged, the reduction of only the nth
-- counted or not.
everyCharge :: Activations.Activations -> [ManaCost.ManaCost]
everyCharge activations = Activations.charges activations <> Activations.chargesNext activations

-- Every way to pay for one activation: each resolution of each total it could
-- be charged (Activations.charges), the payer picking.
eatenWays :: [ManaCost.ManaCost] -> [([Demand], Natural.Type.Natural, Natural.Type.Natural)]
eatenWays = ListUtils.nubOrd . Foldable.concatMap (resolutions ManaSpending.AsProduced)

-- The mana one resolution of a cost asks for.
demandSize :: ([Demand], Natural.Type.Natural, Natural.Type.Natural) -> Natural.Type.Natural
demandSize (demands, generic, _) = Natural.length demands + generic

-- Every source's supplies, with the count of each REPEATABLE route -- one
-- eating mana that can be activated more than once -- held to the most
-- activations a payment could use, which is what keeps the walk finite.
-- `pool` is the mana already in the pool, or Nothing where life makes mana
-- without a count; `wanted` is the most mana the cost being paid demands.
--
-- Exact where one activation adds one mana, as every printed repeatable route
-- does. Say each such mana hangs under the demand it pays, and cut the payment
-- at every other route. A piece with an ability above itself pays for less by
-- putting the lower activation where the upper was, so in the least payment
-- every line through a piece holds an ability once. Its activations are then at
-- most the demands no repeatable route makes, times what every other repeatable
-- route eats; and, each standing on mana of its own, at most the mana no
-- repeatable route makes over what one of them eats. The same exchange orders
-- the abilities between two activations each adding more than one mana, so a
-- group needs a second position only past one of those
-- (payableResolutionsGiven's `blocks`).
--
-- Petalmane Baku's X mana for {1} is within the bound too: an activation adding
-- two or more splits a payment, which has no more such splits than demands, and
-- one adding a single mana feeds a demand that {1} is not.
repeatsWithin :: Maybe Natural.Type.Natural -> Natural.Type.Natural -> [[(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)]] -> [[(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)]]
repeatsWithin pool wanted per =
  let repeatable activations = Activations.times activations > 1 && eatsMana activations
      groups = Foldable.concatMap groupsOf per
      sizesOf = fmap demandSize . eatenWays . Activations.charges
      most :: [Natural.Type.Natural] -> Natural.Type.Natural
      most = Foldable.foldl' max 0
      eats (_, entries) = most (Foldable.concatMap (\(_, own, _) -> sizesOf own) entries)
      (repeating, once) = List.partition (\((activations, _, _, _, _), _) -> repeatable activations) groups
      demanded = wanted + Foldable.sum (fmap eats once)
      -- Two groups of one shape are one ability to the exchange above. A FENCE:
      -- no printed repeatable route eating two mana is worth feeding from
      -- another, so a factor of 1 pays for the same casts.
      branching = Foldable.product (fmap (max 1 . eats) (ListUtils.nubOrd (fmap shapeOf repeating)))
      yields (_, entries) = most (fmap (\(units, _, _) -> Natural.length units) entries)
      adds group@((activations, _, _, _, _), _) = Activations.times activations * yields group
      -- Nothing where mana is made without a count: CR 701.10f's doubling, or
      -- life paid for a repeatable route's own symbols.
      made = do
        floating <- pool
        Monad.guard (Foldable.all (\((_, _, doubling, _, _), _) -> Map.null doubling) groups)
        Monad.guard (Foldable.all (\((activations, _, _, _, _), _) -> Foldable.all (> 0) (sizesOf activations)) repeating)
        pure (floating + Foldable.sum (fmap adds (once <> filter ((> 1) . yields) repeating)))
      hold route@(activations, yield, manaCost, own)
        | repeatable activations =
            let sizes = sizesOf activations
                useful = demanded * div branching (max 1 (most sizes))
                limit = maybe useful (\total -> min useful (div total (max 1 (Foldable.minimum sizes)))) made
                holding each = each {Activations.times = min limit (Activations.times each)}
             in (holding activations, yield, manaCost, holding own)
        | otherwise = route
   in if Foldable.null repeating then per else fmap (fmap hold) per

-- A source's routes in sourceOptions' GROUPS: grouped by what ONE activation
-- costs, which is what lets k activations of the group take k alternatives
-- independently, and by what it doubles, which no alternative within a group
-- can differ in. A route announcing an X (manaSuppliesGiven's `announcing`) is
-- grouped apart, each alternative charged at its own X.
groupsOf :: [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)] -> [(GroupKey, [([ManaUnit.ManaUnit], Activations.Activations, Maybe Natural.Type.Natural)])]
groupsOf supplies =
  Map.toList
    ( Map.fromListWith
        (flip (<>))
        (fmap (\(activations, yield, manaCost, own) -> ((activations, manaCost, yieldDoubling yield, Maybe.isJust (yieldX yield), yieldLender yield), [(Production.unitsOf (yieldMana yield), own, yieldX yield)])) supplies)
    )

-- What one activation of a group costs and doubles, whether it announces an
-- X, and the card that lent its ability (groupsOf).
type GroupKey = (Activations.Activations, ManaCost.ManaCost, Map.Map ManaType.ManaType [ManaUnit.ManaUnit], Bool, Maybe ObjectId.ObjectId)

-- Everything a group offers a board, its yields sorted: two groups of one
-- shape, two Food Chains', are TWINS, either's activations the other's.
type GroupShape = (GroupKey, [([ManaUnit.ManaUnit], Activations.Activations, Maybe Natural.Type.Natural)])

shapeOf :: (GroupKey, [([ManaUnit.ManaUnit], Activations.Activations, Maybe Natural.Type.Natural)]) -> GroupShape
shapeOf (key, entries) = (key, List.sort entries)

-- Every claim a board could make, each under the shape of the group making it,
-- and the cost's own `claimed` under none: the route's claims and each yield's.
boardClaims :: [Claim.Type.Claim] -> [[(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)]] -> [(Maybe GroupShape, [Claim.Type.Claim])]
boardClaims claimed suppliesPer =
  (Nothing, claimed) : do
    supplies <- suppliesPer
    group@((activations, _, _, _, _), entries) <- groupsOf supplies
    pure (Just (shapeOf group), Activations.claims activations <> Foldable.concatMap (\(_, own, _) -> Activations.claims own) entries)

-- Runs of one length, each sorted, as what each must hold and how many more
-- elements are free to be any of a set. Exact: a fixed part beside any choice of
-- the free ones is one of the runs, and every run is some such. The free set is
-- what the runs hold past what they all do.
--
-- Two mana of any one color beside one of any is five answers, a pair each.
-- Runs with no element free are themselves.
freed :: (Ord a) => Set.Set [a] -> [([a], Set.Set a, Natural.Type.Natural)]
freed runs =
  let shared = case Set.toList runs of
        [] -> []
        first : rest -> Foldable.foldl' (\kept run -> kept \\ (kept \\ run)) first rest
      free = foldMap (Set.fromList . (\\ shared)) runs
      -- The runs one shorter that every free element extends to one of these.
      shorter longer = case Set.toList free of
        [] -> Set.empty
        first : rest -> Set.filter (\run -> Foldable.all (\element -> Set.member (List.insert element run) longer) rest) (Set.map (List.delete first) (Set.filter (Foldable.elem first) longer))
      longerBy n parts = if n == (0 :: Natural.Type.Natural) then parts else longerBy (n - 1) (foldMap (\element -> Set.map (List.insert element) parts) free)
      go n parts =
        let next = shorter parts
         in if Set.null next || longerBy (n + 1) next /= runs then (n, parts) else go (n + 1) next
      (many, fixed) = go 0 runs
   in fmap (\run -> (run, free, many)) (Set.toList fixed)

-- Every multiset of `k` elements drawn from `xs`, each taken at most its own
-- number of times, as a list in `xs`' order, the most of each first: C(k + m -
-- 1, m - 1) of them for m elements no limit binds. An exclusive group's
-- alternative can be taken only as often as its own claims allow.
boundedMultisets :: Natural.Type.Natural -> [(a, Natural.Type.Natural)] -> [[a]]
boundedMultisets k xs = case (k, xs) of
  (0, _) -> [[]]
  (_, []) -> []
  (_, (x, limit) : rest) -> do
    n <- reverse [0 .. min k limit]
    more <- boundedMultisets (k - n) rest
    pure (List.genericReplicate n x <> more)

-- Every ordering of these entries that differs in its KEYS, each entry once, as
-- what `extends` makes of it: entries of one key are taken in the order given.
-- No more entries of a class than its limit (`classOf`) stand with no
-- `branches` entry between. `extends` goes on from the entries taken to the
-- next, told the ones left, or ends every ordering that would.
spacedOrderings :: (Ord k, Ord c) => (a -> Maybe (c, Natural.Type.Natural)) -> (a -> Bool) -> (s -> a -> [a] -> Maybe s) -> s -> [(k, a)] -> [s]
spacedOrderings classOf branches extends start entries =
  let go spaced
        | Map.null (spacedLeft spaced) = [spacedTaken spaced]
        | otherwise = Foldable.concatMap go (spacedSteps classOf branches extends spaced)
   in go (spacedFrom start entries)

-- Whether some such ordering ends as `done` asks. A state failing once is not
-- gone on from again: `tell` is everything that `extends` and `done` read of
-- the entries taken, told the ones left.
spacedReaches :: (Ord k, Ord c, Ord t) => (a -> Maybe (c, Natural.Type.Natural)) -> (a -> Bool) -> (s -> a -> [a] -> Maybe s) -> (s -> [a] -> t) -> (s -> Bool) -> s -> [(k, a)] -> Bool
spacedReaches classOf branches extends tell done start entries =
  let stateOf spaced = (fmap Natural.length (spacedLeft spaced), spacedSince spaced, tell (spacedTaken spaced) (Foldable.concat (Map.elems (spacedLeft spaced))))
      try failed spaced
        | Map.null (spacedLeft spaced) = if done (spacedTaken spaced) then Nothing else Just failed
        | Set.member (stateOf spaced) failed = Just failed
        | otherwise = Set.insert (stateOf spaced) <$> Foldable.foldlM try failed (spacedSteps classOf branches extends spaced)
   in Maybe.isNothing (try Set.empty (spacedFrom start entries))

-- An ordering part of the way: what it has come to, the entries of each class
-- since the last `branches` one, and the entries left under their keys.
data Spaced k c a s = MkSpaced
  { spacedTaken :: s,
    spacedSince :: Map.Map c Natural.Type.Natural,
    spacedLeft :: Map.Map k [a]
  }

spacedFrom :: (Ord k) => s -> [(k, a)] -> Spaced k c a s
spacedFrom start entries = MkSpaced {spacedTaken = start, spacedSince = Map.empty, spacedLeft = Map.fromListWith (flip (<>)) (fmap (\(key, entry) -> (key, [entry])) entries)}

-- Every way to take one entry more.
spacedSteps :: (Ord k, Ord c) => (a -> Maybe (c, Natural.Type.Natural)) -> (a -> Bool) -> (s -> a -> [a] -> Maybe s) -> Spaced k c a s -> [Spaced k c a s]
spacedSteps classOf branches extends spaced = do
  (key, entry : more) <- Map.toList (spacedLeft spaced)
  let class_ = classOf entry
      since = spacedSince spaced
  Monad.guard (maybe True (\(name, limit) -> Map.findWithDefault 0 name since < limit) class_)
  let left = if Foldable.null more then Map.delete key (spacedLeft spaced) else Map.insert key more (spacedLeft spaced)
  next <- Maybe.maybeToList (extends (spacedTaken spaced) entry (Foldable.concat (Map.elems left)))
  pure MkSpaced {spacedTaken = next, spacedSince = if branches entry then Map.empty else maybe since (\(name, _) -> Map.insertWith (+) name 1 since) class_, spacedLeft = left}

-- One option of a board that takes a position (payableResolutionsGiven's
-- `departures`).
data Entry = MkEntry
  { -- | The class it is spread under, and its members' count (`chooseTagged`).
    entryClass :: Maybe (Int, Natural.Type.Natural),
    -- | The option, under its source and the card that lent the ability.
    entryOption :: ((ObjectId.ObjectId, Maybe ObjectId.ObjectId), SourceOption),
    -- | The objects at risk it takes away.
    entryGone :: Set.Set ObjectId.ObjectId,
    -- | Which objects no board tells apart each of those, or the one a late
    -- activation is of, is among.
    entryAlike :: [Int],
    -- | The object whose leaving an activation of its own was open for.
    entryLate :: Maybe ObjectId.ObjectId,
    -- | The sources any of which could make this, where a board takes them all.
    entryMakers :: Set.Set ObjectId.ObjectId
  }

-- One mana in the pool, under which conversions' products it could be turned into
-- as it arrived (payableSparing's `arrive`).
type Arrived = (Set.Set Int, Supply)

-- Whose payment makes a demand: the cost's own, or a mana ability's, told by what
-- a position reads of it (payableSparing's `standing`).
type Whose = Maybe (Maybe [SpendManaAsThough.SpendManaAsThough], [Bool])

-- What a relaxation reads of one option (payableSparing's `bounded`), a demand
-- told by whose payment makes it.
data Weighed = MkWeighed
  { weighedLife :: Natural.Type.Natural,
    weighedTakes :: Map.Map (Maybe ClaimAxis.ClaimAxis) Natural.Type.Natural,
    weighedNext :: Bool,
    weighedDoublings :: Natural.Type.Natural,
    weighedSupplies :: Map.Map Supply Integer,
    weighedDemands :: Map.Map (Whose, Demand) Integer,
    -- | Several activations eating mana, which a board may put at different
    -- positions: what each could be. Empty for any other option.
    weighedApart :: Apart
  }
  deriving (Eq, Ord)

-- What an option's activations are, one by one.
data Apart
  = -- | These, all of them taken.
    Each [Weighed]
  | -- | Each one of these, which of them unsaid.
    Among [Weighed]
  deriving (Eq, Ord)

-- What a relaxation leaves the boards it admits to (payableSparing's `picked`).
data Bound = MkBound
  { -- | The life the cost's own resolution pays.
    boundLife :: Natural.Type.Natural,
    -- | How often a board could double the pool, or Nothing for any number.
    boundDoublings :: Maybe (Set.Set Natural.Type.Natural),
    -- | For each set of demands asked of a board: what an option is worth, what
    -- the pool is, and whether so much is enough at a count of doublings.
    boundChecks :: [(Weighed -> Integer, Integer, Natural.Type.Natural -> Integer -> Bool)]
  }

-- The sets of demands a relaxation counts, each beside the supplies serving it:
-- a payment asks for no more of a set than that (Hall's condition), the mana
-- abilities' own demands included.
--
-- `servers` is the supplies serving each demand, `costs` the demands of the cost
-- being paid. A demand no supply outside a set's own serves joins it for free, so
-- only the sets so closed are counted; past eight demands, the mana abilities'
-- own join no other way.
demandSets :: (Ord demand, Ord supply) => Set.Set demand -> Map.Map demand (Set.Set supply) -> [(Set.Set demand, Set.Set supply)]
demandSets costs servers =
  let (ofCost, ofOthers) = Map.partitionWithKey (\demand _ -> Set.member demand costs) servers
      distinct demands = Set.toList (Set.fromList (Map.elems demands))
      told = distinct ofCost
      spanning = told <> take (8 - Foldable.length told) (filter (\each -> Foldable.notElem each told) (distinct ofOthers))
      closed = Foldable.foldl' (\sofar each -> Set.union sofar (Set.map (Set.union each) sofar)) (Set.singleton Set.empty) spanning
      withServers set = (set, Set.unions (Map.elems (Map.restrictKeys servers set)))
      every = Map.keysSet servers
      sets = Set.map (\reached -> Map.keysSet (Map.filter (\serving -> Set.isSubsetOf serving reached) servers)) closed
   in fmap withServers (every : filter (\set -> set /= every && not (Set.disjoint costs set)) (Set.toList sets))

-- The resolutions of `cost` this player could actually pay right now, in
-- `resolutions`' order -- so the head costs the least life of any of them, which
-- is what lifeNeeded reads. NOT the resolution `spend` will take: `spend` walks
-- the same list against the POOL alone, where a resolution this one admits on the
-- strength of an untapped source may not yet fit. What the two agree on is the
-- life, because the budget is what carries between them.
--
-- The mana part must not be simulated greedily: once a source can produce more
-- than one type, WHICH type each makes decides affordability -- a Forest and a
-- Birds of Paradise pay {G}{B}, but only if the Birds makes black.
--
-- So it is an assignment question, and it is answered exactly. Model each
-- available mana as a SUPPLY carrying the set of types it could be and the
-- production-time tags it would carry (CR 106.3). Each group of a source's mana
-- abilities is a CHOICE among such supplies, one option per way its activations
-- could fill a pool: k activations at one cost taking k of the yields it buys,
-- each on its own (sourceOptions).
-- Each typed symbol of the cost is a DEMAND, which `serves` matches against a
-- supply; generic symbols demand a count and nothing more.
--
-- A BOARD is the pool plus one option taken from every group -- the mana the
-- player would actually have in front of them after tapping everything -- and it
-- is a board only if the activations it took are JOINTLY payable alongside
-- `claimed`, since two of them, or one of them and the cost being paid, may claim
-- one object (payableResolutionsGiven below). A RESOLVED cost is payable when SOME
-- board satisfies all three clauses:
--
--   1. every typed demand can be met at once -- a matching of demands into
--      supplies that saturates the demand side;
--   2. enough supplies are left over for the generic part. Every full typed
--      matching consumes exactly one supply per typed symbol, so the leftover
--      count does not depend on WHICH matching, and this is a plain comparison;
--      and
--   3. CR 119.4's floor admits the life: this resolution's own, PLUS the life the
--      BOARD's own activations pay -- Treasonous Ogre's "Pay 3 life: Add {R}" taken
--      three times is 9 -- PLUS whatever is already spoken for (`committed`: an
--      announcement in progress, or the life the whole cost's components owe; see
--      canPayCommitting). One total on one life total, which is CR 118.3's "fully"
--      read over the whole payment, exactly as clause 1's claims are: paying k
--      amounts in turn is affordable iff their sum is, since the total only falls.
--      Where neither the cost nor any source on the board spends life, the total is
--      0 and CR 119.4b lets anyone pay that, so the clause changes no answer such a
--      board used to give -- see Event.canPayLife.
--
-- All three clauses are asked of ONE board at a time, and that is the whole of
-- #450's fix. Asking them of a per-source union instead lets one source's first
-- mana come from one yield and its second from another, which is not a board any
-- sequence of activations reaches: Ashaya, Soul of the Wild makes a Palladium Myr
-- ({T}: Add {C}{C}) a Forest as well, so the union read it as able to make two
-- mana one of which is green.
--
-- The SEARCH over boards is the product of the groups' options, exponential in
-- the number of groups offering more than one -- the reason sourceOptions'
-- collapse matters. After it, a group offers more than one option only if it has
-- yields the collapse keeps apart -- one adding more than one mana: a multi-mana
-- ability on a permanent some effect has ALSO given a basic land type (Palladium
-- Myr under Ashaya), or Cadaverous Bloom's {B}{B} and {G}{G}, whose repeats take
-- a multiset of the two (sourceOptions above) -- or if its activation claims
-- something ANOTHER group also wants, or pays life, either of which costs one
-- option per number of times it could be taken. So the ordinary board -- lands,
-- and a mana creature, each claiming only itself -- is still one board, and a
-- repeatable source's colour choices cost options in its repeat count and not in
-- the number of colours.
-- `any` short-circuits, so a payable cost stops at the first board that pays it,
-- and a relaxation refuses most unpayable ones before the walk starts
-- (payableResolutionsGiven's `bounded`). One the relaxation admits walks the
-- boards that meet it (`picked`), each ordered only as far as some order could
-- pay (`possible`).
--
-- Clause 1 is Hall's condition: a saturating matching exists iff no set of
-- demands outruns the supplies that could serve it. Checked directly rather than
-- by running a matching algorithm, so there is no gap between what this says and
-- what it does. Enumerated over subsets of the DISTINCT demands, which is enough
-- for every subset: equal demands have the same supplies, so for any violating
-- set take every demand equal to one of its members -- no smaller, same
-- supplies, still violating. At most 2^(distinct typed symbols) subsets. Over
-- DEMANDS rather than over TYPES because CR 107.4h's {S} demands every type (CR
-- 106.1b) narrowed by a production tag, so two demands can name the same types
-- and still be served by different supplies.
--
-- Clauses 1 and 2 count one supply per typed demand, which is exactly why CR
-- 107.4e's {2/B} is resolved AWAY before either is asked: neither can be fooled
-- into charging {2/B} a single mana. CR 107.4f's {G/P} rides on the same
-- enumeration: its life way is a resolution with one fewer demand, so neither
-- has to learn about a symbol that consumes no supply at all.
payableResolutions :: PaymentSubject.PaymentSubject -> Capacity -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> [CounterClaim.CounterClaim Keyword.Keyword] -> [Claim.Type.Claim] -> ManaCost.ManaCost -> GameState.GameState -> [([Demand], Natural.Type.Natural, Natural.Type.Natural)]
payableResolutions subject capacity spending pid committed committedEnergy committedCounters claimed cost gs =
  let (pcs, off) = Projection.projectBoard gs
      sources = supplySourcesGiven capacity (Projection.controlGrants gs) pcs off pid gs
   in payableResolutionsGiven subject spending (costClausesFor spending (sourceClauses sources) pid subject gs) sources pcs pid committed committedEnergy committedCounters claimed cost gs

-- A supply sweep's sources, with what every payment walk over them measures
-- the same: the per-source supplies (manaSuppliesGiven at no announced X) and
-- the player effects CR 609.4b, CR 602.2's grants, CR 116.2c and CR 119.4
-- read. None depends on the cost or the subject, so a caller asking of many
-- costs on one board builds this once (#6432). Every field is lazy, so a
-- question that never walks the sources measures none of them.
data Sources = MkSources
  { -- manaSourcesGiven's answer under `supplyCapacity sourceCapacity`.
    sourceIds :: [ObjectId.ObjectId],
    -- The capacity the list was swept under.
    sourceCapacity :: Capacity,
    -- What every supply's triggeredYields reads of the board, taken once.
    sourceWatch :: Watch,
    -- Each of `sourceIds`' supplies at X = 0, in the same order.
    sourceSupplies :: [[(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)]],
    -- Each of `sourceIds`' routes, those in none of the lists here
    -- (`sourceEndless`, `sourceBursts`) among them: all a source could make.
    sourceRoutes :: [[(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)]],
    -- One of `sourceSupplies` measured again, at every announced X up to this.
    sourceSuppliesAt :: Natural.Type.Natural -> ObjectId.ObjectId -> [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)],
    sourceClauses :: [SpendManaAsThough.SpendManaAsThough],
    -- PlayerEffect.spendManaAsThoughActivating of the board: the clauses about
    -- activating an ability of that source lent by that card, or by none, past
    -- `sourceClauses`.
    sourceActivating :: ObjectId.ObjectId -> Maybe ObjectId.ObjectId -> [SpendManaAsThough.SpendManaAsThough],
    sourceLifeForMana :: [(ObjectId.ObjectId, Natural.Type.Natural, ManaType.ManaType)],
    -- PlayerEffect.lifeForSymbols of the board, before CR 119.4b's prohibition,
    -- which reads the payment.
    sourceLifeForSymbols :: Set.Set Color.Color,
    sourceLifePayable :: Natural.Type.Natural -> Bool,
    -- PlayerEffect.countsTowardNth of the board.
    sourceCountsTowardNth :: ObjectId.ObjectId -> Bool,
    -- The PLAIN sources among `sourceIds` (plainSupplies), each with the
    -- supplies it offers, and the same supplies summed over every plain
    -- source: what plainPayable reads in place of the walk.
    sourcePlain :: Map.Map ObjectId.ObjectId [(Supply, Natural.Type.Natural)],
    sourcePlainTotal :: Map.Map Supply Natural.Type.Natural,
    -- The board's ceilingOf: what ceilingAdmits reads in place of the walk.
    sourceCeiling :: Maybe Ceiling,
    -- CR 605.3a: the mana made any number of times for nothing (`endless`),
    -- one unit for each it could be made as. The routes making it are in none
    -- of the lists above but `sourceRoutes`, and what it pays of another route's cost is off that
    -- route's charges there.
    sourceEndless :: [ManaUnit.ManaUnit],
    -- One activation of each route announcing an X that mana could pay
    -- (Wizard's Rockets), what it spends beside the sources once its mana has
    -- no end either. Its routes are in none of the lists above but
    -- `sourceRoutes`.
    sourceBursts :: [(Activations.Activations, Sources)],
    -- How `sourceSupplies` counts the life an ability's effects take.
    sourceReckons :: Reckoning,
    -- The same sources with that life counted as paid, what a cost paid with
    -- life is asked of (CR 119.3, 601.2h).
    sourceTold :: Sources,
    -- What a cost paid with no life is asked of: these sources, but with that
    -- life kept beside its ability where some other ability is paid for with
    -- both mana and life, since the first's mana may be what the second eats.
    sourceDrained :: Sources,
    -- The same sources once each mana whose color another player picks is of a
    -- picked color, one entry per way to pick them; none where nobody does.
    sourceDecided :: [Sources],
    -- The permanents holding a mana ability of this player's to activate whose
    -- mana or availability turns on the board (`readsBoard`), the ones holding
    -- one that gains life, and whether one there pays life: what decides whether
    -- activating one mana ability first could help (Parun.Engine.Cost.madeFirst).
    sourceReading :: Set.Set ObjectId.ObjectId,
    sourceGaining :: Set.Set ObjectId.ObjectId,
    sourcePayingLife :: Bool,
    -- For each source whose mana-eating ability counts something of the board,
    -- the objects whose leaving makes it count less (CR 608.2h).
    sourceSpoiled :: Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId),
    -- The permanents some supply here taps and untaps again (`turnsOf`), each
    -- of which one last tap ends.
    sourceTurning :: Set.Set ObjectId.ObjectId
  }

-- CR 107.6 / 605.3a: what a permanent makes by being tapped for mana and then
-- untapping itself for more, as one supply leaving it as it was: Pili-Pala's
-- "{2}, {Q}: Add one mana of any color" after Cryptolith Rite's {T} is "{1}: Add
-- one mana of any color", as often as the payer likes. An untapped permanent's
-- activations are some number of those and at most one last tap, which its own
-- supply is, and which comes after them (payableSparing's `spoils`).
--
-- `tapping` is every source's routes on the board as it stands, any of which
-- could tap `oid` (Grand Architect's), and `untapping` its own once tapped. What
-- a tap adds pays what it can of the generic mana the untap costs, `affords`
-- saying which mana may; less of it only where something else could be better
-- spent there: `restricted` mana, or a tap making a type the untap doesn't.
--
-- Each stands under the card its tap or untap is read from where one of
-- `takeable_` could leave (`yieldLender`). Parun.Engine.Cost.madeFirst takes a
-- tap and an untap with such a leaving between them, or with two such cards.
turnsOf :: (ManaUnit.ManaUnit -> Bool) -> Bool -> Set.Set ObjectId.ObjectId -> ObjectId.ObjectId -> [(ObjectId.ObjectId, (Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations))] -> [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)] -> [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)]
turnsOf affords restricted takeable_ oid tapping untapping =
  let simple (activations, yield, _, own) =
        own == activations
          && Map.null (yieldDoubling yield)
          && Maybe.isNothing (yieldX yield)
          && Foldable.null (Activations.takes activations)
          && Activations.counters activations == 0
      tapsIt claim = Claim.Type.axis claim == ClaimAxis.Tapping && Maybe.isNothing (Claim.Type.selection claim) && Set.member oid (Claim.Type.pool claim)
      -- The tap's claims once one of them has taken `oid`.
      remaining claims = case List.sortOn (Set.size . Claim.Type.pool) (filter tapsIt claims) of
        [] -> Nothing
        first : _ ->
          let rest = first {Claim.Type.count = Natural.minusSaturating (Claim.Type.count first) 1} : List.delete first claims
              left = filter ((> 0) . Claim.Type.count) (fmap (Claim.without oid) rest)
           in if Claim.satisfiable left then Just left else Nothing
      genericOf symbol = case symbol of
        ManaSymbol.Generic n -> Just n
        _ -> Nothing
      genericIn (ManaCost.MkManaCost symbols) = Foldable.sum (Maybe.mapMaybe genericOf symbols)
      -- A cost with this much of its generic mana paid.
      lessened paid cost =
        filter (Maybe.isNothing . genericOf) (ManaCost.unwrap cost) <> (if genericIn cost > paid then [ManaSymbol.Generic (genericIn cost - paid)] else [])
      unitsIn (_, yield, _, _) = Production.unitsOf (yieldMana yield)
      typesOf_ units = Set.unions (fmap madeTypes units)
      untapTypes = typesOf_ (Foldable.concatMap unitsIn untapping)
      lenderOf source yield = if source == oid then yieldLender yield else Just source
      standingUnder tapLender untapLender tapEats = case filter (\card -> Set.member card takeable_) (ListUtils.nubOrd (Maybe.catMaybes [tapLender, untapLender])) of
        [] -> Just (if tapEats then tapLender else untapLender)
        [one] -> Just (Just one)
        _ -> Nothing
      choosing n xs = filter ((== n) . Natural.length) (List.subsequences xs)
      turned = do
        (source, tap@(tapped, tapYield, _, _)) <- tapping
        Monad.guard (simple tap)
        claims <- Maybe.maybeToList (remaining (Activations.claims tapped))
        untap@(untapped, untapYield, _, _) <- untapping
        Monad.guard (simple untap && Foldable.null (Activations.claims untapped))
        lender <- Maybe.maybeToList (standingUnder (lenderOf source tapYield) (yieldLender untapYield) (eatsMana tapped))
        tapCost <- Activations.charges tapped
        untapCost <- Activations.charges untapped
        let (paying, held) = List.partition (\unit -> affords unit && paysGeneric unit) (unitsIn tap)
            most = min (genericIn untapCost) (Natural.length paying)
        paid <- if restricted || not (Set.isSubsetOf (typesOf_ (unitsIn tap)) untapTypes) then reverse [0 .. most] else [most]
        left <- ListUtils.nubOrd (fmap List.sort (choosing (Natural.length paying - paid) paying))
        let charge = ManaCost.MkManaCost (ManaCost.unwrap tapCost <> lessened paid untapCost)
            limits =
              [Activations.turned tapped, Activations.turned untapped]
                <> (if Foldable.null claims then [] else [Claim.repeats claims])
            activations =
              tapped
                { Activations.times = Foldable.foldl' min unlimitedRepeats limits,
                  Activations.claims = claims,
                  Activations.life = Activations.life tapped + Activations.life untapped,
                  Activations.harms = Activations.harms tapped + Activations.harms untapped,
                  Activations.energy = Activations.energy tapped + Activations.energy untapped,
                  Activations.charges = [charge],
                  Activations.chargesNext = [],
                  Activations.rooted = True,
                  Activations.untaps = False,
                  Activations.turned = 0
                }
        Monad.guard (Activations.times activations > 0)
        pure (activations, (plainYield (Mana.MkMana (left <> held <> unitsIn untap))) {yieldLender = lender}, charge, activations)
      -- Those costing nothing at all are no choice between them, each being had
      -- as often as the payment wants, so one supply makes what they all do.
      costsNothing (activations, _, _, _) = not (eatsMana activations) && Foldable.null (Activations.claims activations) && Activations.life activations == 0 && Activations.harms activations == 0 && Activations.energy activations == 0
      (costless, costly) = List.partition costsNothing (ListUtils.nubOrd turned)
      joined = case costless of
        (activations, yield, manaCost, _) : _ : _
          | Foldable.any ((> 1) . Foldable.length . unitsIn) costless ->
              let every = activations {Activations.times = Foldable.foldl' max 0 (fmap (\(each, _, _, _) -> Activations.times each) costless)}
               in [(every, yield {yieldMana = Mana.MkMana (ListUtils.nubOrd (Foldable.concatMap unitsIn costless))}, manaCost, every)]
        _ -> costless
   in joined <> costly

-- What an act does to this board, run and discarded, or Nothing where it asks a
-- player something: the real run asks it.
foreseen :: Game.Type.Game a -> GameState.GameState -> Maybe (a, GameState.GameState)
foreseen act gs = case State.runStateT act gs of
  Program.Return outcome -> Just outcome
  Program.Then _ _ -> Nothing

-- The boards paying one of these totals of a mana ability of `oid`'s, lent by
-- `lender`, out of the mana in the pool and what `sourceEndless` makes alone,
-- and with no life (CR 602.2b).
paidFromPool :: ObjectId.ObjectId -> Maybe ObjectId.ObjectId -> Sources -> [ManaCost.ManaCost] -> PlayerId.PlayerId -> GameState.GameState -> [GameState.GameState]
paidFromPool oid lender swept charges pid gs =
  let clauses = sourceClauses swept <> sourceActivating swept oid lender
      admits = admitsUnder (PaymentSubject.Activating oid AbilityKind.ManaAbility Nothing Nothing ManaNarrowing.none) (ManaCost.MkManaCost []) pid gs
      pay pools demand = ListUtils.nubOrd $ do
        pool <- pools
        unit <- ListUtils.nubOrd pool
        Monad.guard (admits unit && serves (rewriteSupply clauses (supplyOf (const Set.empty) unit)) demand)
        pure (List.delete unit pool)
   in do
        (demands, generic, life) <- Maybe.mapMaybe (owedPast admits clauses swept) (eatenWays charges)
        Monad.guard (life == 0)
        fmap (\pool -> setPool pid (Mana.MkMana pool) gs) (Foldable.foldl' pay [List.sort (Production.unitsOf (Game.poolOf pid gs))] (demands <> List.genericReplicate generic anyTypeDemand))

-- What the supplies say of the life an ability's own effects take from its
-- player (Activations.harms).
data Reckoning
  = -- | Nothing, where no payment could turn on it.
    Forgotten
  | -- | It is life the activation pays, where the cost pays life last (CR 601.2h).
    Paid
  | -- | It is taken as the activation resolves (`SourceOption.optionHarm`), so
    -- an ability paid for with life can come before it.
    Kept
  deriving (Bounded, Enum, Eq, Ord, Show)

-- Supplies counting that life so.
reckoned :: Reckoning -> [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)] -> [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)]
reckoned reckoning =
  let settle each = case reckoning of
        Forgotten -> each {Activations.harms = 0}
        Paid -> each {Activations.life = Activations.life each + Activations.harms each, Activations.harms = 0}
        Kept -> each
   in fmap (\(activations, yield, manaCost, own) -> (settle activations, yield, manaCost, settle own))

-- Is one activation paid for with both mana and life?
eatsBoth :: Activations.Activations -> Bool
eatsBoth activations = eatsMana activations && (Activations.life activations > 0 || Foldable.any (\(_, _, life) -> life > 0) (eatenWays (everyCharge activations)))

-- Does this mana ability's yield turn on what the board holds as it resolves
-- (CR 608.2h), or whether it may be activated at all (CR 602.5)?
readsBoard :: ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Bool
readsBoard ability =
  let counting quantity = case quantity of
        Quantity.Type.Literal _ -> False
        _ -> Set.null (QuantitySlot.slots quantity)
      conditional restriction = case restriction of
        ActivationRestriction.OnlyIf _ -> True
        _ -> False
      reads_ clause =
        let added = Maybe.mapMaybe ManaAbility.manaProduced (Foldable.toList (Clause.effects clause))
         in Foldable.any (counting . ManaAddition.count) added || not (Foldable.null added) && Maybe.isJust (Clause.condition clause)
   in ManaAbility.isManaAbility ability
        && ( Foldable.any (Foldable.any reads_ . Mode.clauses) (Modal.Type.modes (ActivatedAbility.modal ability))
               || Foldable.any conditional (ActivatedAbility.restrictions ability)
           )

-- The most mana of each set of types these supplies add at once.
outputOf :: [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)] -> Map.Map (Set.Set ManaType.ManaType) Natural.Type.Natural
outputOf supplies =
  Map.fromListWith
    max
    (fmap (\(_, yield, _, _) -> let units = Production.unitsOf (yieldMana yield) in (Set.fromList (fmap ManaUnit.manaType units), Natural.length units)) supplies)

-- The least mana one activation of these eats for each yield of `outputOf`'s
-- kind, as one makes it.
priceOf :: [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)] -> Map.Map (Set.Set ManaType.ManaType, Natural.Type.Natural) Natural.Type.Natural
priceOf supplies =
  Map.fromListWith min $ do
    (_, yield, _, own) <- supplies
    let units = Production.unitsOf (yieldMana yield)
    way <- eatenWays (everyCharge own)
    pure ((Set.fromList (fmap ManaUnit.manaType units), Natural.length units), demandSize way)

-- Is there a yield both have that the first asks less mana for?
undercuts :: Map.Map (Set.Set ManaType.ManaType, Natural.Type.Natural) Natural.Type.Natural -> Map.Map (Set.Set ManaType.ManaType, Natural.Type.Natural) Natural.Type.Natural -> Bool
undercuts less more = Foldable.or (Map.intersectionWith (<) less more)

-- Is there a set of types the first adds more mana of than the second?
exceeds :: Map.Map (Set.Set ManaType.ManaType) Natural.Type.Natural -> Map.Map (Set.Set ManaType.ManaType) Natural.Type.Natural -> Bool
exceeds more less = Foldable.or (Map.mapWithKey (\types n -> n > Map.findWithDefault 0 types less) more)

-- A source's supplies with the mana its abilities eat read by
-- `payableWithLife`: an activation cost is a cost too (CR 602.2b).
suppliesWithLife :: Set.Set Color.Color -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)] -> [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)]
suppliesWithLife colors pid oid gs supplies =
  let allowed = PlayerEffect.lifeForSymbolsOf colors (PaymentSubject.Activating oid AbilityKind.ManaAbility Nothing Nothing ManaNarrowing.none) pid gs
      withLife activations = activations {Activations.charges = fmap (payableWithLife allowed) (Activations.charges activations), Activations.chargesNext = fmap (payableWithLife allowed) (Activations.chargesNext activations)}
   in if Set.null colors then supplies else fmap (\(activations, yield, cost, own) -> (withLife activations, yield, cost, withLife own)) supplies

-- One board's supplies as they stand, each source asked alone.
data Sweep = MkSweep
  { sweepIds :: [ObjectId.ObjectId],
    -- Each of `sweepIds`' supplies at X = 0, in the same order.
    sweepMeasured :: [[(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)]],
    -- One source's, at every announced X up to a limit.
    sweepRoutes :: Natural.Type.Natural -> ObjectId.ObjectId -> [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)],
    sweepWatch :: Watch,
    -- Does something make one of this source's mana abilities cost less?
    sweepCheapened :: ObjectId.ObjectId -> Bool,
    -- What the board shows of each permanent.
    sweepShown :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics,
    -- The permanents turnsOf taps and untaps.
    sweepTurning :: Set.Set ObjectId.ObjectId,
    -- The same sweep of the board some permanents have left.
    sweepWithout :: Set.Set ObjectId.ObjectId -> Sweep
  }

-- The sweep behind supplySourcesGiven, `effects` being one gather of `pid`'s
-- player rows.
sweepGiven :: Capacity -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> [Projection.ControlGrant] -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> GameState.GameState -> Sweep
sweepGiven capacity effects grants pcs off pid gs =
  let swept = manaSourcesGiven Set.empty (supplyCapacity capacity) grants pcs off effects pid gs
      borrowed = PlayerEffect.tapForManaGrants effects gs
      watch = watchOf pcs grants gs
      readings = Production.readingsOf gs (Just pid)
      colors = PlayerEffect.lifeForSymbols effects
      suppliesOn sampled board limit oid = suppliesWithLife colors pid oid gs (manaSuppliesGiven limit capacity watch sampled pcs pid (borrowed oid) oid board)
      unturned = fmap (suppliesOn readings gs 0) swept
      -- What each untapped permanent of the payer's that untaps itself makes by
      -- turning.
      turning =
        Map.filter
          (not . Foldable.null)
          ( Map.fromList
              ( do
                  oid <- Projection.controlsGiven grants pid gs
                  Monad.guard (Foldable.any untapsItself (foldMap PC.activatedAbilities (Map.lookup oid pcs)))
                  Monad.guard (fmap Object.tapped (Game.lookupObject oid gs) == Just TapState.Untapped)
                  let tapped = gs {GameState.objects = Map.adjust (\object -> object {Object.tapped = TapState.Tapped}) oid (GameState.objects gs)}
                      -- CR 614.6: not where something else would happen, as with
                      -- a stun counter on it (CR 122.1d).
                      untapped = fmap (\((), after) -> fmap Object.tapped (Game.lookupObject oid after)) (foreseen (Event.untap oid) tapped) == Just (Just TapState.Untapped)
                      untapping = filter (\(activations, _, _, _) -> Activations.untaps activations && Activations.times activations > 0) (suppliesOn readings {Production.readAsked = Production.askedOn tapped} tapped 0 oid)
                      restricted = Foldable.any (not . Set.null . ManaUnit.restrictions) (Production.unitsOf (Game.poolOf pid gs) <> Foldable.concatMap (Foldable.concatMap (\(_, yield, _, _) -> Production.unitsOf (yieldMana yield))) unturned)
                      affords = admitsUnder (PaymentSubject.Activating oid AbilityKind.ManaAbility Nothing Nothing ManaNarrowing.none) (ManaCost.MkManaCost []) pid gs
                  pure (oid, if Foldable.null untapping || not untapped then [] else turnsOf affords restricted (removableBy unturned) oid (Foldable.concat (zipWith (fmap . (,)) swept unturned)) untapping)
              )
          )
      untapsItself ability = ManaAbility.isManaAbility ability && Foldable.elem CostComponent.UntapThis (Cost.components (ActivatedAbility.cost ability))
      cheapens change = case change of
        CostChange.Reduce _ -> True
        CostChange.Increase _ -> False
        CostChange.Add _ -> False
        CostChange.AtLeast _ -> False
      -- One tapped only for another source's ability is no source by itself.
      others = Map.withoutKeys turning (Set.fromList swept)
      without gone =
        let left = Foldable.foldl' (\board oid -> Entry.endLapsed (Leave.leaveTheGame board board oid)) gs gone
            (pcs', off') = Projection.projectBoard left
            regathered = capacity (ForSupplyOn pid left)
            afresh measure = case measure of
              ForOffer -> capacity ForOffer
              ForSupply -> regathered
              ForSupplyOn _ _ -> capacity measure
         in sweepGiven afresh (PlayerEffect.applying pid left) (Projection.controlGrants left) pcs' off' pid left
   in MkSweep
        { sweepIds = swept <> Map.keys others,
          sweepMeasured = zipWith (\oid routes -> routes <> Map.findWithDefault [] oid turning) swept unturned <> Map.elems others,
          sweepRoutes = \limit oid -> suppliesOn readings gs limit oid <> Map.findWithDefault [] oid turning,
          sweepWatch = watch,
          sweepCheapened = \oid -> not (Foldable.null (PlayerEffect.manaActivationChangers cheapens effects pid oid gs)),
          sweepShown = pcs,
          sweepTurning = Map.keysSet turning,
          sweepWithout = without
        }

-- CR 106.12a / 106.12b: a source's supplies with what each mana-eating one
-- counts on said (Activations.needs), beside what it makes once that has left:
-- Kinnan, Bonder Prodigy sacrificed to pay for Izzet Signet is gone as the
-- Signet makes its mana. data/scenarios/mana's
-- cr-106-12a-kinnan-sacrificed-to-pay-for-izzet-signet-adds-no-mana and its
-- siblings are the proof. And CR 601.2f / 602.2b: beside what it costs once
-- something making it cost less has left, which cheapens what was begun before
-- then alone. There the proof is
-- cr-601-2f-agatha-sacrificed-to-pay-for-signpost-scarecrow-cheapens-it-once
-- and its sibling.
--
-- Asked only of the permanents some mana ability could take and whose trigger
-- or replacement makes some such ability's mana more, or whose going makes one
-- cost more. A mana-free ability needs no asking: it can go ahead of whatever
-- takes them.
countingOn :: Sweep -> GameState.GameState -> Natural.Type.Natural -> ObjectId.ObjectId -> [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)] -> [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)]
countingOn sweep gs =
  let measured = sweepMeasured sweep
      -- One announcing its X eats that, though none at X = 0.
      eats (activations, yield, _, _) = eatsMana activations || Maybe.isJust (yieldX yield)
      eaters = Map.fromList (filter (\(_, routes) -> Foldable.any eats routes) (zip (sweepIds sweep) measured))
      takenOut = removableBy measured
      asked = not (Map.null eaters || Set.null takenOut)
      adding = if asked then Set.intersection takenOut (Set.union (watchHolders (sweepWatch sweep)) (Replacement.manaReplacers gs)) else Set.empty
      -- Any of them, not only the reduction's own source: Agatha of the Vile
      -- Cauldron's counts her power, which another permanent may raise.
      pricing = if asked && Foldable.any (sweepCheapened sweep) (Map.keys eaters) then takenOut else Set.empty
      -- Two no mana ability tells apart are one kind, whose members leave in
      -- one order.
      alike oid =
        ( Projection.controllerOf oid gs,
          Map.lookup oid (sweepShown sweep),
          if Foldable.elem oid (sweepIds sweep) then Just oid else Nothing,
          fmap (\claim -> (Set.member oid (Claim.Type.pool claim), fmap (Claim.featureOf oid) (Claim.Type.selection claim))) (filter removes (Foldable.concatMap (Foldable.concatMap (\(_, _, _, own) -> Activations.claims own)) measured))
        )
      kinds = Map.elems (Map.fromListWith (flip (<>)) (fmap (\oid -> (alike oid, [oid])) (Set.toList (Set.union adding pricing))))
      lessens kind =
        let without = leaving (Set.fromList (take 1 kind))
            -- One announcing its X makes nothing to add to at X = 0.
            made from oid routes = outputOf (filter eats (sweepRoutes from (if Foldable.any (\(_, yield, _, _) -> Maybe.isJust (yieldX yield)) routes then 1 else 0) oid))
         in Foldable.any (\oid -> Set.member oid adding) kind && Foldable.or (Map.mapWithKey (\oid routes -> Set.notMember oid (Set.fromList kind) && exceeds (made sweep oid routes) (made without oid routes)) eaters)
      dearer kind =
        let without = leaving (Set.fromList (take 1 kind))
         in Foldable.any (\oid -> Set.member oid pricing) kind && Foldable.or (Map.mapWithKey (\oid routes -> Set.notMember oid (Set.fromList kind) && undercuts (priceOf routes) (priceOf (sweepRoutes without 0 oid))) eaters)
      -- Each kind's first to leave, that board swept once.
      firstGone = Map.fromList (fmap (\kind -> let gone = Set.fromList (take 1 kind) in (gone, sweepWithout sweep gone)) kinds)
      leaving gone = Map.findWithDefault (sweepWithout sweep gone) gone firstGone
      (yielding, others_) = List.partition lessens kinds
      cheapening = filter dearer others_
      counted = yielding <> cheapening
      every = Set.fromList (Foldable.concat counted)
      begun = Set.fromList (Foldable.concat cheapening)
      neededWhen = Set.map (\oid -> (oid, if Set.member oid begun then NeededAt.Beginning else NeededAt.Resolving))
      -- Fewest staying first, each beside what is left.
      boards = do
        gone <- List.sortOn (Ord.Down . Set.size) (fmap (Set.fromList . Foldable.concat) (traverse List.inits counted))
        pure (Set.difference every gone, if Set.null gone then sweep else leaving gone)
      unmoved (activations, yield, manaCost, own) =
        let sparing each = each {Activations.claims = fmap (\claim -> claim {Claim.Type.pool = Set.difference (Claim.Type.pool claim) every}) (Activations.claims each)}
         in (sparing activations, yield, manaCost, sparing own)
      -- One making no more where more stays counts on only the fewer, and can
      -- take what it could with all of them there.
      told kept (needed, route) = case List.break (\(fewer, other) -> Set.isSubsetOf fewer needed && unmoved other == unmoved route) kept of
        (_, []) -> (needed, route) : kept
        (before, (fewer, _) : after) -> before <> ((fewer, route) : after)
   in \limit oid routes ->
        if Set.null every || Map.notMember oid eaters
          then routes
          else
            let (eating, others) = List.partition eats routes
                standing = Foldable.foldl' told [] $ do
                  (needed, from) <- boards
                  route <- if needed == every then eating else filter eats (sweepRoutes from limit oid)
                  pure (needed, route)
                -- One ability is one group whatever it is charged (sourceOptions),
                -- its count being shared: Shire Scarecrow's once each turn.
                grouped route@(activations, yield, manaCost, own) =
                  let uncharged each = each {Activations.charges = [], Activations.chargesNext = []}
                      alike_ (other, otherYield, otherCost, _) = uncharged other == uncharged activations && yieldLender otherYield == yieldLender yield && otherCost == manaCost
                   in case filter alike_ eating of
                        (shared, _, _, _) : _ | uncharged own == uncharged activations -> (shared, yield, manaCost, own)
                        _ -> route
                counting (needed, route) = let (activations, yield, manaCost, own) = if Set.null begun then route else grouped route in (activations, yield, manaCost, own {Activations.needs = neededWhen needed})
             in others <> fmap counting standing

-- The supply sweep of `pid`'s board under `capacity`, and what Sources measures
-- of it. `grants`, `pcs` and `off` MUST be `gs`'s own, as for manaSourcesGiven.
supplySourcesGiven :: Capacity -> [Projection.ControlGrant] -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> GameState.GameState -> Sources
supplySourcesGiven capacity grants pcs off pid gs =
  let effects = PlayerEffect.applying pid gs
      sweep = sweepGiven capacity effects grants pcs off pid gs
      ids = sweepIds sweep
      counting = countingOn sweep gs
      suppliesAt limit oid = counting limit oid (sweepRoutes sweep limit oid)
      measured = zipWith (counting 0) ids (sweepMeasured sweep)
      borrowed = PlayerEffect.tapForManaGrants effects gs
      colors = PlayerEffect.lifeForSymbols effects
      rows = PlayerEffect.spendManaAsThoughRows pid gs
      clauses = PlayerEffect.spendManaAsThoughEvery rows
      lifeForMana = PlayerEffect.lifeForMana effects
      eachRow supplies = Foldable.concatMap (\(activations, _, _, own) -> [activations, own]) (Foldable.concat supplies)
      -- Another player's picks matter only for mana that costs none and no
      -- life, which the payer may make ahead of the rest.
      pickable (activations, yield, _, own) = Foldable.any ManaUnit.undecided (Production.unitsOf (yieldMana yield)) && Foldable.all (\each -> not (eatsMana each) && Activations.life each == 0 && Activations.harms each == 0) [activations, own]
      pickedAs manaType route@(activations, yield, manaCost, own)
        | pickable route = (activations, yield {yieldMana = Production.decidedAs manaType (yieldMana yield)}, manaCost, own)
        | otherwise = route
      picks supplies =
        if Foldable.any (Foldable.any pickable) supplies
          then traverse (\routes -> if Foldable.any pickable routes then fmap (\manaType -> fmap (pickedAs manaType) routes) (Foldable.toList Production.colors) else [routes]) supplies
          else []
      -- Only what `pid` could activate.
      controlled = Set.fromList (Projection.controlsGiven grants pid gs)
      holding admits = Map.keysSet (Map.filterWithKey (\oid -> Foldable.any (\ability -> admits ability && (Set.member oid controlled || namesAnother (Just ability) || not (Foldable.null (borrowed oid)))) . PC.activatedAbilities) pcs)
      reading = holding readsBoard
      gaining = holding (\ability -> ManaAbility.isManaAbility ability && Foldable.any (Foldable.any ManaAbility.gainsLife . Mode.allEffects) (Modal.Type.modes (ActivatedAbility.modal ability)))
      payingLife = not (Set.null (holding (\ability -> ManaAbility.isManaAbility ability && Foldable.any isLife (Cost.components (ActivatedAbility.cost ability)))))
      isLife component = case component of
        CostComponent.PayLife _ -> True
        CostComponent.PayComputedLife _ -> True
        _ -> False
      spoiled =
        let eating = Foldable.any (not . Foldable.null . ManaCost.unwrap) . Cost.mana . ManaOption.cost
            offeredOn board oid = fmap (\option -> (noActivations, plainYield (Mana.MkMana (Production.yieldUnits option)), ManaCost.MkManaCost [], noActivations)) (filter eating (Production.manaOptionsOf (Just pid) oid board))
            taken = removableBy measured
         in Map.fromList
              ( do
                  (oid, routes) <- zip ids measured
                  Monad.guard (Set.member oid reading && Foldable.any (\(activations, _, _, _) -> eatsMana activations) routes)
                  let standing = outputOf (offeredOn gs oid)
                      lessens candidate = exceeds standing (outputOf (offeredOn (Entry.endLapsed (Leave.leaveTheGame gs gs candidate)) oid))
                  pure (oid, Set.filter lessens (Set.delete oid taken))
              )
      -- What the life `pid` has bounds the count of a route costing them only
      -- some of it as it resolves.
      held (activations, yield, manaCost, own) =
        let most = 1 + maybe 0 (Integer.toNaturalSaturating . Player.life) (Map.lookup pid (GameState.players gs))
            limited each = if eatsMana each || Activations.times each /= unlimitedRepeats then each else each {Activations.times = most}
         in (limited activations, yield, manaCost, limited own)
      -- A route with what these units, had without end, pay taken off its
      -- charges (CR 602.2b). One then charged nothing can go ahead of whatever
      -- takes what its mana counts on (Activations.needs).
      lessened units oid route@(activations, yield, manaCost, own)
        | Set.null units || Foldable.null (Foldable.concatMap ManaCost.unwrap (everyCharge activations <> everyCharge own)) = route
        | otherwise =
            let narrowing = if announces route then ManaNarrowing.none {ManaNarrowing.announcedCost = manaCost} else ManaNarrowing.none
                admitted = filter (admitsUnder (PaymentSubject.Activating oid AbilityKind.ManaAbility Nothing Nothing narrowing) (ManaCost.MkManaCost []) pid gs) (Set.toList units)
                offered = endlessSupplies (clauses <> PlayerEffect.spendManaAsThoughActivating rows pid oid (yieldLender yield) gs) admitted
                paid demand = Foldable.any (\supply -> servesEndlessly supply demand) offered
                paidSymbol symbol = Foldable.any (\(demand, generic, life) -> life == 0 && Foldable.all paid demand && (generic == 0 || paid anyTypeDemand)) (waysOf symbol)
                less = ListUtils.nubOrd . fmap (ManaCost.MkManaCost . filter (not . paidSymbol) . ManaCost.unwrap)
                lessen each =
                  let left = each {Activations.charges = less (Activations.charges each), Activations.chargesNext = less (Activations.chargesNext each)}
                   in if costsNoMana left then left {Activations.charges = [ManaCost.MkManaCost []], Activations.chargesNext = [], Activations.needs = Set.empty} else left
             in (lessen activations, yield, manaCost, lessen own)
      announces (_, yield, _, _) = Maybe.isJust (yieldX yield)
      burstOf oid (_, yield, manaCost, _) = (oid, yieldLender yield, manaCost)
      unitsMade (_, yield, _, _) = Set.fromList (Production.unitsOf (yieldMana yield))
      -- All the mana without an end, `units` among it: what some pays for can
      -- leave another ability costing nothing.
      endlessFrom units routes =
        let made = Set.union units (Set.unions (Foldable.concat (zipWith (\oid -> fmap unitsMade . filter endless . fmap (lessened units oid)) ids routes)))
         in if made == units then units else endlessFrom made routes
      build = buildWith Set.empty Set.empty
      -- `floating` is mana without an end that `spent`, each a route announcing
      -- an X activated once, has made.
      buildWith floating spent reckons raw =
        let unspent oid = filter (\route -> not (announces route && Set.member (burstOf oid route) spent)) . reckoned reckons
            units = endlessFrom floating (zipWith unspent ids raw)
            -- The routes one activation of which makes as much as its X, paid
            -- with mana that has no end.
            bursts =
              if Set.null units
                then Map.empty
                else Map.fromListWith Set.union $ do
                  (oid, routes) <- zip ids raw
                  Monad.guard (Foldable.any announces routes)
                  route@(activations, yield, _, own) <- fmap (lessened units oid) (unspent oid (suppliesAt 1 oid))
                  Monad.guard (yieldX yield == Just 1 && Foldable.all (\each -> costsNoMana each && Activations.times each > 0) [activations, own])
                  pure ((burstOf oid route, own), unitsMade route)
            burstable = Set.map fst (Map.keysSet bursts)
            settled oid = fmap held . filter (\route -> not (endless route || announces route && Set.member (burstOf oid route) burstable)) . fmap (lessened units oid) . unspent oid
            supplies = zipWith settled ids raw
            harmful = Foldable.any ((> 0) . Activations.harms) (eachRow raw)
            harmless (activations, _, _, own) = Activations.harms activations == 0 && Activations.harms own == 0
            plain =
              Map.fromList
                ( do
                    (oid, routes) <- zip ids (if reckons == Forgotten then supplies else zipWith (\oid -> settled oid . filter harmless) ids raw)
                    Just offered <- [plainSupplies clauses oid routes]
                    pure (oid, offered)
                )
         in MkSources
              { sourceIds = ids,
                sourceCapacity = capacity,
                sourceWatch = sweepWatch sweep,
                sourceSupplies = supplies,
                sourceRoutes = zipWith unspent ids raw,
                sourceSuppliesAt = \limit oid -> settled oid (suppliesAt limit oid),
                sourceClauses = clauses,
                sourceActivating = \oid lender -> PlayerEffect.spendManaAsThoughActivating rows pid oid lender gs,
                sourcePlain = plain,
                sourcePlainTotal = Map.fromListWith (+) (Foldable.concat (Map.elems plain)),
                sourceCeiling =
                  ceilingOf
                    clauses
                    lifeForMana
                    supplies
                    (fmap ((\oid -> settled oid (suppliesAt 2 oid)) . fst) (filter (\(_, routes) -> Foldable.any (\(_, yield, _, _) -> Maybe.isJust (yieldX yield)) routes) (zip ids supplies))),
                sourceEndless = Set.toList units,
                sourceBursts = do
                  ((key, own), made) <- Map.toList bursts
                  Monad.guard (not (Set.isSubsetOf made units))
                  pure (own, buildWith (Set.union units made) (Set.insert key spent) reckons raw),
                sourceReckons = reckons,
                sourceTold = buildWith floating spent Paid raw,
                sourceDrained = buildWith floating spent (if harmful && Foldable.any eatsBoth (eachRow raw) then Kept else reckons) raw,
                sourceDecided = fmap (buildWith floating spent reckons) (picks raw),
                sourceReading = reading,
                sourceGaining = gaining,
                sourcePayingLife = payingLife || not (Set.null colors) || not (Foldable.null lifeForMana),
                sourceSpoiled = spoiled,
                sourceTurning = sweepTurning sweep,
                sourceLifeForMana = lifeForMana,
                sourceLifeForSymbols = colors,
                sourceLifePayable = Event.lifePayable pid gs,
                sourceCountsTowardNth = PlayerEffect.countsTowardNth effects gs
              }
   in build Forgotten measured

-- The same list given a board the CALLER has already walked, which is the half
-- Action.legalActions' enumeration wants: the wrapper above takes one
-- control-grant walk and one whole-board projection per CALL, and the caller
-- there is a loop over the battlefield, so an activation cost measured through
-- the wrapper costs a whole-board sweep per permanent (#716).
--
-- `swept` is supplySourcesGiven's answer for this player, handed in rather than
-- taken, because that sweep is itself a walk of everything the player controls
-- asking manaRoutesOfGiven of each -- identical for every ability of every
-- permanent in one enumeration, and so one more per-permanent O(N) walk when it
-- is taken here (#1073) -- and so is measuring each source's supplies (#6432).
-- It carries the capacity its list was swept under, so the supplies and the
-- list cannot be measured under two.
--
-- The SAME board manaSources is judged against serves the per-source yields
-- too, rather than a fresh projection per source on top of the sweep (#200);
-- see manaSources above for the hoist and its snapshot argument. That argument
-- is what makes handing the board in from outside change no answer: it is a
-- snapshot of one GameState, and this is a pure function of the same one.
--
-- A board is JOINTLY PAYABLE or it is no board: the activations it is made of
-- are several claims on one pool, so CR 118.10 reaches across the sources as CR
-- 118.3's "fully" reaches across one cost's components -- one creature
-- cannot be sacrificed to both Ashnod's Altar and Phyrexian Tower, and counting
-- each source alone against the untouched board said it could (#1126). One
-- untapped creature cannot pay for two Springleaf Drums either, which is the same
-- reading on Parun.Types.ClaimAxis' tapping axis.
--
-- `claimed` joins them, which is the same rule one level up: the cost being paid
-- has components of its own that spend objects, and CR 601.2g's mana window comes
-- BEFORE CR 601.2h's payment, so both happen and both need their own object --
-- unless they spend on different axes, which is what lets a creature tapped for
-- the Drum's mana still be sacrificed. Village Rites beside Phyrexian Tower and
-- one creature is the printed case -- the creature buys the {B} or pays the
-- additional cost, not both
-- (#1134). It is the whole cost's claims and not the remainder's, which is
-- exact: `Cost.canPay` asks this before any part of the cost is paid.
payableResolutionsGiven :: PaymentSubject.PaymentSubject -> ManaSpending.ManaSpending -> [SpendManaAsThough.SpendManaAsThough] -> Sources -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> [CounterClaim.CounterClaim Keyword.Keyword] -> [Claim.Type.Claim] -> ManaCost.ManaCost -> GameState.GameState -> [([Demand], Natural.Type.Natural, Natural.Type.Natural)]
payableResolutionsGiven subject spending costClauses swept pcs pid committed committedEnergy committedCounters claimed cost gs =
  let ways = resolutions spending cost
      asking asked sources =
        let left = do
              way <- filter asked ways
              owed <- Maybe.maybeToList (owedPast (admitsUnder subject cost pid gs) costClauses sources way)
              pure (way, owed)
            found = if Foldable.null left then [] else payableKeeping (ListUtils.nubOrd (fmap snd left)) subject costClauses sources pcs pid committed committedEnergy committedCounters claimed cost gs
         in fmap fst (filter (\(_, owed) -> Foldable.elem owed found) left)
      owing = asking (paysLife committed) (sourceTold swept)
      free = asking (not . paysLife committed) (sourceDrained swept)
      -- CR 601.2b / 602.2b: with one activation of a route announcing any X
      -- (`sourceBursts`), what that spends held beside the cost's own parts.
      bursting = Foldable.concatMap (\(own, after) -> payableResolutionsGiven subject spending costClauses after pcs pid (committed + Activations.life own + Activations.harms own) (committedEnergy + Activations.energy own) (committedCounters <> Activations.takes own) (claimed <> Activations.claims own) cost gs) (sourceBursts swept)
   in filter (\way -> Foldable.elem way (if paysLife committed way then owing else free) || Foldable.elem way bursting) ways

-- The ones payable of these ways to pay the cost, each what `owedPast` left of
-- one, the sources read as they are: the caller says how the life their effects
-- take is counted.
payableKeeping :: [([Demand], Natural.Type.Natural, Natural.Type.Natural)] -> PaymentSubject.PaymentSubject -> [SpendManaAsThough.SpendManaAsThough] -> Sources -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> [CounterClaim.CounterClaim Keyword.Keyword] -> [Claim.Type.Claim] -> ManaCost.ManaCost -> GameState.GameState -> [([Demand], Natural.Type.Natural, Natural.Type.Natural)]
payableKeeping asked subject costClauses swept pcs pid committed committedEnergy committedCounters claimed cost gs =
  let walk = payableSparing asked False subject costClauses swept pcs pid committed committedEnergy
      keeping (kept, lost) = walk kept (losingCounters lost committedCounters) (losing lost claimed) cost gs
   in case keepings swept committedCounters claimed of
        [(kept, lost)] | Set.null kept, Set.null lost -> walk kept committedCounters claimed cost gs
        choices ->
          let found = fmap keeping choices
           in filter (\resolution -> Foldable.any (Foldable.elem resolution) found) asked

-- The cost's claims with `lost` gone before it is paid: nothing but a removal
-- is paid with what has left (CR 118.3), and those contend with the mana
-- abilities' own as claims do.
losing :: Set.Set ObjectId.ObjectId -> [Claim.Type.Claim] -> [Claim.Type.Claim]
losing lost = fmap (\claim -> if removes claim then claim else Foldable.foldr Claim.without claim (Set.intersection lost (Claim.Type.pool claim)))

losingCounters :: Set.Set ObjectId.ObjectId -> [CounterClaim.CounterClaim Keyword.Keyword] -> [CounterClaim.CounterClaim Keyword.Keyword]
losingCounters lost = fmap (\claim -> claim {CounterClaim.carried = Map.filterWithKey (\(oid, _) _ -> Set.notMember oid lost) (CounterClaim.carried claim)})

-- What a source could still add with these objects kept from every mana
-- ability's removal.
sparingKept :: Set.Set ObjectId.ObjectId -> [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)] -> [(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)]
sparingKept kept supplies =
  let reached claim = removes claim && not (Set.disjoint kept (Claim.Type.pool claim))
      spare activations
        | Foldable.any reached (Activations.claims activations) =
            let claims = fmap (\claim -> if reached claim then Foldable.foldr Claim.without claim kept else claim) (Activations.claims activations)
             in activations {Activations.claims = claims, Activations.times = min (Activations.times activations) (if Claim.satisfiable claims then Claim.repeats claims else 0)}
        | otherwise = activations
      sparing (activations, yield, manaCost, own) = (spare activations, yield, manaCost, spare own)
      open (activations, _, _, own) = Activations.times activations > 0 && Activations.times own > 0
   in if Set.null kept then supplies else filter open (fmap sparing supplies)

-- Every object some mana ability among these could take out of its zone.
takeable :: Sources -> Set.Set ObjectId.ObjectId
takeable = removableBy . sourceSupplies

removableBy :: [[(Activations.Activations, Yield, ManaCost.ManaCost, Activations.Activations)]] -> Set.Set ObjectId.ObjectId
removableBy = Set.unions . fmap Claim.Type.pool . filter removes . Foldable.concatMap (\(_, _, _, own) -> Activations.claims own) . Foldable.concat

-- What the mana abilities among these could leave tapped where it is, each
-- pool beside how many of it its source could tap: one the same activation
-- surely removes is not there to be untapped.
tappings :: Sources -> [(Set.Set ObjectId.ObjectId, Natural.Type.Natural)]
tappings =
  let pools claims = Set.unions (fmap Claim.Type.pool claims)
      surely claim = removes claim && Natural.length (Claim.Type.pool claim) <= Claim.Type.count claim
      left (_, _, _, own) = do
        claim <- Activations.claims own
        Monad.guard (Claim.Type.axis claim == ClaimAxis.Tapping)
        let pool = Set.difference (Claim.Type.pool claim) (pools (filter surely (Activations.claims own)))
            each = maybe (Claim.Type.count claim) (const (Natural.length pool)) (Claim.Type.selection claim)
        pure (pool, min (Natural.length pool) (Activations.times own * each))
   in Foldable.concatMap (ListUtils.nubOrd . Foldable.concatMap left) . sourceSupplies

-- The types of mana a payment of any of these costs, or of a mana ability's own
-- cost during it, could tell apart: all of them where an effect lets mana be
-- spent as though it were of another type.
typesNamed :: ManaSpending.ManaSpending -> [ManaCost.ManaCost] -> Sources -> Set.Set ManaType.ManaType
typesNamed spending costs swept =
  let eaten = Foldable.concatMap (Foldable.concatMap (\(_, _, _, own) -> eatenWays (everyCharge own))) (sourceSupplies swept)
      typed (demands, _, _) = Set.unions (fmap demandTypes (filter (/= anyTypeDemand) demands))
   in if spending == ManaSpending.AsProduced && Foldable.null (sourceClauses swept)
        then Set.unions (fmap typed (eaten <> Foldable.concatMap (resolutions spending) costs))
        else everyManaType

-- The cost is paid after every mana ability activated for it has resolved (CR
-- 601.2g, 601.2h), so an object one of them removed is not there for the cost
-- to tap, take counters from or read (CR 118.3): each way to say which of the
-- objects both could use are kept for the cost, beside the ones that are not.
-- The empty set alone where there is no such object.
--
-- Only the least sets the cost could be paid with are tried, a larger one
-- leaving the mana abilities less, unless they spend something else the cost
-- would then take in place of the object left out (`rivalled`). Objects alike
-- to every claim, and alike as sources, are counted rather than named.
keepings :: Sources -> [CounterClaim.CounterClaim Keyword.Keyword] -> [Claim.Type.Claim] -> [(Set.Set ObjectId.ObjectId, Set.Set ObjectId.ObjectId)]
keepings swept committedCounters claimed =
  let supplied = zip (sourceIds swept) (sourceSupplies swept)
      claimsIn (_, _, _, own) = Activations.claims own
      spendings = filter (not . removes) (Foldable.concatMap (Foldable.concatMap claimsIn . snd) supplied)
      staying = filter (not . removes) claimed
      holders = Set.map fst . Map.keysSet . CounterClaim.carried
      used = Set.unions (fmap Claim.Type.pool staying <> fmap holders committedCounters)
      shared = if Set.null used then Set.empty else Set.intersection used (takeable swept)
      holds kept =
        let lost = Set.difference shared kept
         in Claim.satisfiable (losing lost staying) && Claim.countersSatisfiable (losingCounters lost committedCounters)
      -- A source tapping or removing itself alone, its mana told apart from no
      -- other's; any other source is itself.
      lenders = Set.fromList (Maybe.mapMaybe (\(_, yield, _, _) -> yieldLender yield) (Foldable.concatMap snd supplied))
      plainly oid supplies = Set.notMember oid lenders && Foldable.all (\(activations, _, _, own) -> Foldable.all (\each -> not (eatsMana each) && Foldable.null (Activations.takes each) && Foldable.all (\claim -> Claim.Type.pool claim == Set.singleton oid && Maybe.isNothing (Claim.Type.selection claim)) (Activations.claims each)) [activations, own]) supplies
      (plain, named) = List.partition (uncurry plainly) supplied
      unnamed activations = activations {Activations.claims = fmap (\claim -> claim {Claim.Type.pool = Set.empty}) (Activations.claims activations)}
      plainAs = Map.fromList (fmap (fmap (fmap (\(activations, yield, manaCost, own) -> (unnamed activations, yield, manaCost, unnamed own)))) plain)
      namedIds = Set.union lenders (Set.fromList (fmap fst named))
      telling = ListUtils.nubOrd (claimed <> Foldable.concatMap (Foldable.concatMap claimsIn . snd) named)
      alikeKey oid =
        ( if Set.member oid namedIds then Just oid else Nothing,
          Map.lookup oid plainAs,
          fmap (\claim -> (Set.member oid (Claim.Type.pool claim), fmap (Claim.featureOf oid) (Claim.Type.selection claim))) telling,
          fmap (Map.filterWithKey (\(holder, _) _ -> holder == oid) . CounterClaim.carried) (if Foldable.any (Set.member oid . holders) committedCounters then committedCounters else [])
        )
      -- Any the cost cannot do without is in every set.
      (forced, chosen) = List.partition (\oid -> not (holds (Set.delete oid shared))) (Set.toList shared)
      alike = Map.elems (Map.fromListWith (flip (<>)) (fmap (\oid -> (alikeKey oid, [oid])) chosen))
      -- The most objects the cost could use.
      most = Foldable.sum (fmap (\claim -> maybe (Claim.Type.count claim) (const (Natural.length (Claim.Type.pool claim))) (Claim.Type.selection claim)) staying) + Foldable.sum (fmap CounterClaim.count committedCounters)
      draws room groups = case groups of
        [] -> [[]]
        members : rest -> do
          drawn <- List.inits (List.genericTake room members)
          fmap (drawn <>) (draws (Natural.minusSaturating room (Natural.length drawn)) rest)
      sets = filter holds (fmap (Set.fromList . (forced <>)) (List.sortOn Foldable.length (draws (Natural.minusSaturating most (Natural.length forced)) alike)))
      least found kept = if Foldable.any (\each -> Set.isSubsetOf each kept) found then found else kept : found
      picking = filter (\claim -> Maybe.isJust (Claim.Type.selection claim) || Claim.Type.count claim < Natural.length (Claim.Type.pool claim)) staying
      kinds = Set.size (Set.fromList (fmap Claim.Type.axis picking)) + (if Foldable.null committedCounters then 0 else 1)
      rivalled =
        Foldable.any (\claim -> not (Set.disjoint (holders claim) (Set.unions (fmap holders committedCounters)))) (Foldable.concatMap (Foldable.concatMap (\(_, _, _, own) -> Activations.takes own) . snd) supplied)
          || Foldable.any
            ( \claim ->
                let within_ = if kinds > 1 then Claim.Type.pool claim else Set.difference (Claim.Type.pool claim) shared
                 in Foldable.any (\spent -> Claim.Type.axis spent == Claim.Type.axis claim && not (Set.disjoint within_ (Claim.Type.pool spent))) spendings
            )
            picking
      tried = if rivalled then sets else reverse (Foldable.foldl' least [] sets)
   in if Set.null shared then [(Set.empty, Set.empty)] else fmap (\kept -> (kept, Set.difference shared kept)) tried

-- The walk with `reserved` out of every mana ability's reach (`keepings`).
-- `loosely`, a source taking objects for no mana may take them once it has left
-- itself: a relaxation, which refuses nothing the walk would not.
payableSparing :: [([Demand], Natural.Type.Natural, Natural.Type.Natural)] -> Bool -> PaymentSubject.PaymentSubject -> [SpendManaAsThough.SpendManaAsThough] -> Sources -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> Natural.Type.Natural -> Natural.Type.Natural -> Set.Set ObjectId.ObjectId -> [CounterClaim.CounterClaim Keyword.Keyword] -> [Claim.Type.Claim] -> ManaCost.ManaCost -> GameState.GameState -> [([Demand], Natural.Type.Natural, Natural.Type.Natural)]
payableSparing costResolutions loosely subject costClauses unspared pcs pid committed committedEnergy reserved committedCounters claimed cost gs =
  let swept = unspared {sourceSupplies = fmap (sparingKept reserved) (sourceSupplies unspared)}
      sources = sourceIds swept
      -- EVERY payment a board can hold, and not just the one this walk is for:
      -- the outer cost's, plus each source's own activation cost, which CR
      -- 605.3a lets the player pay inside the outer one's mana window and CR
      -- 602.2b makes an activation like any other. Asking CR 106.6 of the outer
      -- subject alone dropped Omen Hawker's {C} before it could buy Chromatic
      -- Star's {1}; see #2239.
      --
      -- Neither half of the board is FILTERED by the subject any more, then:
      -- every unit stays a supply and carries the set of payments that admit
      -- it, which `admits` reads per demand. Mishra's Workshop's three
      -- colourless are still no supply for the instant it may not buy, because
      -- the cost's own demands -- typed and generic alike -- ask that same set.
      --
      -- A nested source's subject carries no keyword stamp: Sorcerer Class's
      -- CR 717.2c clause names a class level bar, whose ability sets a level and
      -- so is no mana ability (CR 605.1a).
      subjects = Set.toList (Set.fromList (subject : fmap nestedSubject sources))
      -- A nested source's payment keeps the {X} its route prints, which its
      -- supply at X = 0 still carries (`announcing` in manaSuppliesGiven), for
      -- Rosheen Meanderer's mana: Wizard's Rockets' "{X}, {T}, Sacrifice this
      -- artifact".
      nestedSubject oid = PaymentSubject.Activating oid AbilityKind.ManaAbility Nothing Nothing (Map.findWithDefault ManaNarrowing.none oid announcedBy)
      announcedBy =
        Map.fromList
          ( do
              (oid, supplies) <- zip sources (sourceSupplies swept)
              (_, _, manaCost, _) <- take 1 (filter (\(_, yield, _, _) -> Maybe.isJust (yieldX yield)) supplies)
              pure (oid, ManaNarrowing.none {ManaNarrowing.announcedCost = manaCost})
          )
      --
      -- Only the outer subject's cost is the one being paid; a nested source's
      -- is its mana ability's, asked of as having no {C} beyond its narrowing.
      --
      -- Unprinted: a mana ability whose cost contains {C}. Parun.CardSpec's "CR
      -- 106.6 no card writes a mana ability whose cost contains {C}" keeps it
      -- out of card data.
      admittedBy = fmap (\each -> (each, admitsUnder each (if each == subject then cost else ManaCost.MkManaCost []) pid gs)) subjects
      -- A unit carrying no CR 106.6 restriction is admitted by every payment
      -- whose ability does not narrow its mana (subjectAllows), and those are
      -- one shared set rather than one walk of every payment per unit: the
      -- sources' own subjects narrow nothing, so the walk was one per unit per
      -- source (#6432).
      (narrowed, unnarrowedList) = List.partition (not . narrowsNothing . narrowingOf) subjects
      unnarrowed = Set.fromList unnarrowedList
      admitting unit =
        if Set.null (ManaUnit.restrictions unit)
          then Foldable.foldr Set.insert unnarrowed (filter (\y -> subjectAllows y unit) narrowed)
          else Set.fromList (fmap fst (filter (\(_, ok) -> ok unit) admittedBy))
      -- CR 609.4b, resolved ONCE for this whole question and applied to both
      -- halves of the board: a rewrite reaching the pool but not the untapped
      -- sources (or the other way round) would make this disagree with `spend`
      -- about what is payable, and the symptom is an action the engine offers and
      -- then cannot pay.
      clauses = sourceClauses swept
      -- The clauses speaking about the cost being paid and no other (Vizier of the
      -- Menagerie's creature spells, Tome of the Infinite's own): CR 602.2b's
      -- activation of a mana ability in this payment's window is a payment of its
      -- own (`Parun.Engine.Cost.pay`'s subject there), so they serve the cost's
      -- position alone. data/scenarios'
      -- vizier-of-the-menagerie-does-not-pay-a-mana-ability-s-own-cost is the proof.
      -- `costClauses` is costClausesFor's answer for them, which the caller
      -- takes once for every question about one payment (#10847).
      servesCost
        | costClauses == clauses = serves
        | otherwise = serves . rewriteSupply costClauses
      -- CR 609.4b's clauses about activating an ability of one source (Agatha's
      -- Soul Cauldron) serve that source's own activation cost, a payment of
      -- its own as above, and no other position. data/scenarios'
      -- agatha-s-soul-cauldron-pays-a-creature-s-mana-ability-s-own-cost-as-any-color
      -- is the proof, and its -ahead-of-a-doubling sibling CR 701.10f's walk's.
      -- Keyed by the source and the card that lent the ability (CR 613.1f), so
      -- a clause about lent abilities serves only theirs: data/scenarios'
      -- drana-and-linvala-pays-a-lent-mana-ability-s-own-cost-as-any-color is
      -- the proof.
      activatingAt =
        Map.filter
          (not . Foldable.null)
          ( Map.fromList
              ( do
                  key@(oid, lender) <- ListUtils.nubOrd (fmap fst (Foldable.concat options) <> fmap (\(key, _, _) -> key) conversions)
                  pure (key, sourceActivating swept oid lender)
              )
          )
      servesAt subjectAt position = case Map.lookup position subjectAt of
        Just (PaymentSubject.Activating oid _ _ _ _, lender) -> servesFor (oid, lender)
        _ -> serves
      servesFor key = maybe serves (\extra -> serves . rewriteSupply (clauses <> extra)) (Map.lookup key activatingAt)
      -- Each conversion once per way to pay it and mana it makes: the source
      -- activating, the one mana it eats, and the one it adds.
      conversions =
        ListUtils.nubOrd
          ( do
              (oid, supplies) <- zip sources convertingPer
              let once activations = activations {Activations.times = 1, Activations.chargesNext = []}
              (lender, each) <- optionsOf oid (fmap (\(activations, yield, manaCost, own) -> (once activations, yield, manaCost, once own)) supplies)
              option <- each
              demand <- optionDemands option
              supply <- optionSupplies option
              pure ((oid, lender), demand, supply)
          )
      numbered = Map.fromList (zip [0 :: Int ..] conversions)
      -- The conversions one mana could go into: CR 106.6 asks each of its own
      -- activation, as the walk does of a position's.
      into supply = Map.keysSet (Map.filter (\(key@(oid, _), demand, _) -> Set.member (nestedSubject oid) (supplyAdmits supply) && servesFor key supply demand) numbered)
      onward = fmap (\(_, _, supply) -> into supply) numbered
      -- One mana as itself and as everything a chain of conversions could make
      -- of it. Each activation resolves before the next (CR 605.3c), so a chain
      -- needs no position. Memoized, the boards asking of the same few supplies.
      -- `gone` is what had left when the mana arrived: a conversion of its own
      -- is no longer there to activate (`lateOf` has the one already open).
      formsOf gone supply
        | Foldable.null conversions = [supply]
        | Set.null gone = Map.findWithDefault (chained gone supply) supply formed
        | otherwise = chained gone supply
      chained gone supply =
        let standingYet = Map.keysSet (Map.filter (\(key, _, _) -> Set.disjoint gone (ownersOf key)) numbered)
            into_ = Set.intersection standingYet . into
            onward_ = if Set.null gone then onward else fmap (Set.intersection standingYet) onward
            close seen new =
              let next = Set.difference (Set.unions (fmap (\index -> Map.findWithDefault Set.empty index onward_) (Set.toList new))) seen
               in if Set.null next then seen else close (Set.union seen next) next
            start = into_ supply
         in ListUtils.nubOrd (supply : fmap (\(_, _, made) -> made) (Map.elems (Map.restrictKeys numbered (close start start))))
      formed = Map.fromSet (chained Set.empty) (Set.fromList everySupply)
      -- One mana arriving once `gone` has left, and what it could be: two that
      -- could be the same are one, whichever of several converting alike left.
      arrive :: Set.Set ObjectId.ObjectId -> Supply -> Arrived
      arrive gone supply = (Set.fromList (Maybe.mapMaybe (\form -> Map.lookup form productAt) (drop 1 (formsOf gone supply))), supply)
      formsIn (made, supply) = supply : Map.elems (Map.restrictKeys products made)
      products = Map.fromDistinctAscList (zip [0 :: Int ..] (ListUtils.nubOrd (fmap (\(_, _, supply) -> supply) conversions)))
      productAt = Map.fromList (fmap (\(index, supply) -> (supply, index)) (Map.toList products))
      -- Every supply a board could hold before any conversion.
      everySupply = pooled <> Foldable.concatMap (\(_, option) -> optionSupplies option <> Foldable.concatMap (Foldable.concat . Map.elems) (optionDoublings option)) (Foldable.concat options)
      pooled = fmap (rewriteSupply clauses . supplyOf admitting) (Production.unitsOf (Game.poolOf pid gs))
      suppliesAt limit oid = fmap withoutNext (sparingKept reserved (reckoned (sourceReckons swept) (sourceSuppliesAt swept limit oid)))
      -- CR 601.2b / 602.2b: a route announcing its own X (Wizard's Rockets)
      -- is priced at every X up to D * 2^(m - 1), where D is what the cost and
      -- every other mana-eating group demand at most and m how many such
      -- activations the board holds. Exact for a yield of X mana, the one
      -- printed shape: an activation whose unit (or a CR 701.10f copy of it)
      -- serves nothing is one paying X - 1 instead, so on a board taking the
      -- least X every unit serves a demand placed after it, and the last
      -- such activation has at most D to serve, the one before it D plus the
      -- last's X, and so on.
      fixedPer = bounding walkedPer
      -- The conversions are kept off the boards, which would otherwise try each
      -- at every position; `formsOf` reads them.
      (convertingPer, walkedPer) = unzip (fmap (List.partition converts . fmap withoutNext) (sourceSupplies swept))
      -- CR 601.2f: a reduction of only the nth activation of a turn (Tezzeret,
      -- Betrayer of Flesh) reaches one activation on a board (`picked`), the
      -- first the player begins: what stands ahead of it here is activated
      -- while it is being paid for (CR 605.3a). CR 605.3c keeps only its own
      -- ability from that, and another activation of it standing ahead trades
      -- places: the reduced cost is part of the full one, so each is still
      -- paid. None where the activation being paid for was that one.
      --
      -- An ability its claims and counters leave alone may be activated again
      -- beside that one, so there it is a group of its own (`nextPer`), taken
      -- once. Any other's is among its group's options (sourceOptions).
      --
      -- Unprinted: two reductions counting different activations, each to its
      -- own nth, of which a board counts one activation as both.
      nextOpen = case subject of
        PaymentSubject.Activating oid _ _ _ _ -> not (sourceCountsTowardNth swept oid)
        _ -> True
      repeats activations = Activations.times activations > 1 && Foldable.null (Activations.claims activations) && Foldable.null (Activations.takes activations) && Activations.counters activations == 0
      withoutNext supply@(activations, yield, manaCost, own)
        | nextOpen && not (repeats own) = supply
        | otherwise = (activations {Activations.chargesNext = []}, yield, manaCost, own {Activations.chargesNext = []})
      nextPer = do
        Monad.guard nextOpen
        (oid, supplies) <- zip sources (sourceSupplies swept)
        let alone = filter (\(_, _, _, own) -> repeats own && not (Foldable.null (Activations.chargesNext own))) supplies
            onlyNext activations = activations {Activations.times = 1, Activations.charges = []}
        Monad.guard (not (Foldable.null alone))
        pure (oid, fmap (\(activations, yield, manaCost, own) -> (onlyNext activations, yield, manaCost, onlyNext own)) alone)
      announced (_, yield, _, _) = Maybe.isJust (yieldX yield)
      xActivations =
        Foldable.sum
          ( do
              supplies <- fixedPer
              activations <-
                ListUtils.nubOrd
                  ( do
                      supply@(activations, _, _, _) <- supplies
                      Monad.guard (announced supply)
                      pure activations
                  )
              pure (Activations.times activations)
          )
      xCeiling = demandBoundOf (fixedPer <> fmap snd nextPer) * 2 ^ (max 1 xActivations - 1)
      suppliesPer = fmap (fmap unrivalled) pricedPer
      pricedPer = if xActivations == 0 then fixedPer else bounding (zipWith (\oid fixed -> if Foldable.any announced fixed then filter (not . converts) (suppliesAt xCeiling oid) else fixed) sources fixedPer)
      -- CR 118.3's counters, held jointly only where two groups, or one and the
      -- cost, could take the same one: `times` already holds a group's own. So
      -- only those stay on a route, and only they are chosen between.
      contestedCounters = Claim.countersContested (committedCounters : Foldable.concatMap (fmap (\((activations, _, _, _, _), entries) -> Foldable.concatMap Activations.takes (activations : fmap (\(_, own, _) -> own) entries)) . groupsOf) pricedPer)
      unrivalled (activations, yield, manaCost, own) =
        let rivals claim = not (Set.disjoint contestedCounters (Map.keysSet (CounterClaim.carried claim)))
            hold each = each {Activations.takes = filter rivals (Activations.takes each)}
         in (hold activations, yield, manaCost, hold own)
      -- CR 605.3a: a mana-eating ability may be activated again and again, so
      -- its count is held to what this payment could use.
      bounding =
        repeatsWithin
          (if Foldable.null (sourceLifeForMana swept) then Just (Natural.length pooled + mostNext (\(_, yield, _, _) -> [Natural.length (Production.unitsOf (yieldMana yield))])) else Nothing)
          (Foldable.foldl' max 0 (fmap demandSize costResolutions) + mostNext (\(_, _, _, own) -> fmap demandSize (eatenWays (everyCharge own))))
      mostNext measure = Foldable.foldl' max 0 (Foldable.concatMap (Foldable.concatMap measure . snd) nextPer)
      -- WHICH groups are worth taking fewer times: the ones whose claims meet
      -- another group's, this source's included, or the cost's own. Asked
      -- GROUPWISE, one entry per sourceOptions group plus `claimed`, so one
      -- group's own claims meeting each other is not contention --
      -- Cost.repeatsOf has already measured that, and it is what `times` is.
      -- Gift of Paradise's lent route and its land's intrinsic one are two
      -- groups (groupsOf's lender) claiming one {T}; its scenarios prove it.
      groupClaimsOf supplies = fmap (\((activations, _, _, _, _), _) -> Activations.claims activations) (groupsOf supplies)
      contested = Claim.contested (claimed : Foldable.concatMap groupClaimsOf suppliesPer)
      board = boardClaims claimed suppliesPer
      energyHeld = Game.energyOf pid gs
      -- Each option paired with the SOURCE it came from, which is what says
      -- whose activation cost its demands are: CR 602.2b's subject for the
      -- position that option occupies below.
      -- One ENTRY per group rather than per source: CR 605.3c bars the
      -- ABILITY, so one payment may activate several of a permanent's. Skyshroud
      -- Elf's {G} pays its own {1} (data/scenarios'
      -- skyshroud-elf-green-buys-red is the proof).
      -- What every payment on a board could demand at most: the cost's largest
      -- resolution, and each mana-eating group's largest taken as often as it
      -- can be. With the types its typed demands name, this is what bounds an
      -- exclusive group (sourceOptions).
      --
      -- A route announcing an X eats what it is charged at any X it is priced
      -- at.
      eatingOf per =
        do
          supplies <- per
          ((activations, _), eaten) <- Map.toList (Map.fromListWith Set.union (fmap (\(activations, _, manaCost, own) -> ((activations, manaCost), Set.fromList (everyCharge own))) supplies))
          Monad.guard (Foldable.any (not . Foldable.null . ManaCost.unwrap) eaten)
          pure (Activations.times activations, eatenWays (Set.toList eaten))
      eatingResolutions = eatingOf (suppliesPer <> fmap snd nextPer)
      -- Any mana demanded could be a conversion's, and so its cost demanded too.
      convertingResolutions = fmap (\(_, ways) -> (demandBound, ways)) (eatingOf convertingPer)
      demandBoundOf per = Foldable.foldl' max 0 (fmap demandSize costResolutions) + Foldable.sum (fmap (\(times, ways) -> times * Foldable.foldl' max 0 (fmap demandSize ways)) (eatingOf per))
      demandBound = demandBoundOf (suppliesPer <> fmap snd nextPer)
      -- For each type, how many typed demands could take it at most: the
      -- cost's largest count over its resolutions, and each mana-eating group's
      -- taken as often as it can be. A hybrid counts toward both its halves.
      needsOf (demands, _, _) =
        Map.fromListWith
          (+)
          ( do
              demand <- demands
              Monad.guard (demand /= anyTypeDemand)
              manaType <- Set.toList (demandTypes demand)
              pure ((manaType, demandActual demand), 1 :: Natural.Type.Natural)
          )
      mostOf ways = Foldable.foldl' (Map.unionWith max) Map.empty (fmap needsOf ways)
      typedNeeds = Map.unionsWith (+) (mostOf costResolutions : fmap (\(times, ways) -> fmap (* times) (mostOf ways)) (eatingResolutions <> convertingResolutions))
      -- CR 116.2c: Channel's life for mana is one more group, with no activation
      -- behind it: taken k times it adds k mana and pays k times its price, which
      -- CR 119.4's clause below holds against the rest of the board. Never more
      -- often than the board could spend. Its options are mana-FREE, so the object
      -- beside them names no payment. This takeWhile only prunes: `affordable`
      -- below holds every board to the same floor. Together they end
      -- Cost.greatestPayableX's climb, demandBound growing with X, so lifting
      -- both loops it; lifting one takeWhile changes nothing.
      lifeForManaOptions =
        fmap (\(oid, life, mana) -> fmap (\k -> ((oid, Nothing), MkSourceOption {optionSupplies = List.genericReplicate k (rewriteSupply clauses (supplyOf admitting (lifeForManaUnit mana))), optionDemands = [], optionClaims = [], optionLife = k * life, optionHarm = 0, optionEnergy = 0, optionCounters = [], optionTimes = k, optionDoublings = [], optionEach = [], optionNext = False, optionRooted = False, optionNeeds = Set.empty})) (takeWhile (affordable . (* life)) [0 .. demandBound])) (sourceLifeForMana swept)
      -- An activation taking an object at risk (`atRisk`) can be left out, where
      -- its own source could be taken too: neither can then go last.
      optionsOf oid supplies =
        let owners = Set.unions (fmap (\(_, yield, _, _) -> ownersOf (oid, yieldLender yield)) supplies)
            exposed = not (Set.disjoint atRisk owners)
            risky claim = removes claim && not (Set.disjoint atRisk (Claim.Type.pool claim))
         in sourceOptions clauses (admitting . producedDuring subject) (\claims -> Claim.contends contested claims || exposed && Foldable.any risky claims) board demandBound typedNeeds supplies
      options = lifeForManaOptions <> Foldable.concatMap (\(oid, supplies) -> fmap (\(lender, each) -> fmap ((,) (oid, lender)) each) (optionsOf oid supplies)) (zip sources suppliesPer <> nextPer)
      -- The objects an activation reads its ability from: its source, and the
      -- card that lent it (CR 613.1f).
      ownersOf (oid, lender) = Set.fromList (oid : Maybe.maybeToList lender)
      -- The owners of a mana-eating ability, repeatable or needing its source,
      -- that another activation could take out of its zone. A repeatable one is
      -- activated any number of times before that; afterwards it resolves at
      -- most once more, for the activation already open when its source left (CR
      -- 601.2g, 605.3a), since CR 605.3c bars opening it twice. Ashnod's Altar
      -- sacrificing a lone Skyshroud Elf pays for one {R} and not for {R}{W}.
      -- One whose cost needs the source there (Activations.rooted) resolves no
      -- more, that cost being paid after the window (CR 601.2h, 118.3). Nor does
      -- one make what it counted on a permanent for (Activations.needs) once
      -- that has left, but one is charged what it was begun at beside it: that
      -- permanent is as an owner here.
      --
      -- And the owners of one eating no mana that takes objects itself
      -- (`takers`), which opens no window and so resolves no more either.
      (atRisk, takersAtRisk) =
        let repeated =
              Set.unions
                ( do
                    (oid, supplies) <- zip sources (sourceSupplies swept)
                    (activations, yield, _, _) <- supplies
                    let repeatable = Activations.times activations > 1
                    Monad.guard ((repeatable || Activations.rooted activations) && eatsMana activations)
                    pure (if repeatable then ownersOf (oid, yieldLender yield) else Set.singleton oid)
                )
                <> foldMap (foldMap (\(_, _, _, own) -> Set.map fst (Activations.needs own))) suppliesPer
            takenBy (_, _, _, own) = Set.unions (fmap Claim.Type.pool (filter removes (Activations.claims own)))
            taken = Set.unions (fmap takenBy (Foldable.concat suppliesPer))
            -- Each source taking objects for no mana, what its ability is read
            -- from, and which objects but itself it could take.
            takers = do
              (oid, supplies) <- zip sources suppliesPer
              supply@(activations, yield, _, _) <- supplies
              let reached = Set.delete oid (Set.intersection taken (takenBy supply))
              Monad.guard (not (eatsMana activations) && not (Set.null reached))
              pure (Set.intersection taken (ownersOf (oid, yieldLender yield)), reached)
            -- One taking nothing at risk but itself goes ahead of whatever takes
            -- it, itself last, so its own leaving is no risk.
            settled risked =
              let kept_ = Set.union (Set.intersection repeated taken) (Set.unions (fmap fst (filter (not . Set.disjoint risked . snd) takers)))
               in if kept_ == risked then risked else settled kept_
            every = settled (Set.union (Set.intersection repeated taken) (Set.unions (fmap fst takers)))
         in if loosely then (Set.intersection repeated taken, Set.empty) else (every, Set.difference every repeated)
      -- An option that could take one of them, and so is worth a position.
      perilous option = not (Set.null atRisk) && Foldable.any (\claim -> removes claim && not (Set.disjoint atRisk (Claim.Type.pool claim))) (optionClaims option)
      -- One option taken from each group, appended to the pool: `sequenceA` over
      -- the list applicative is that product, and it is [[]] -- one board, the
      -- pool alone -- when the player controls no source at all. Each board
      -- carries the LIFE its activations pay, which its CR 119.4 clause below is
      -- then asked about, and the MANA they eat, which its Hall clause does.
      --
      -- ORDERED by CR 605.3c, and that ordering is the whole of the acyclicity:
      -- once a player begins to activate a mana ability it cannot be activated
      -- again until it has resolved, so the mana-eating options a board takes
      -- happen one after another and never at once. The yield of one reaches the
      -- pool on resolution (CR 106.4), which is before the next one's cost is
      -- paid (CR 601.2g then CR 601.2h) -- so option i's supplies may serve
      -- option j's demand for i < j, and no option's supplies may serve its own.
      --
      -- Said as a POSITION on every supply and every demand, so the one Hall
      -- check below reads it: the pool and the mana-FREE options sit at 0 (but
      -- for one that could take away an object at risk, `perilous`), the
      -- k-th eating option puts both its supplies and its demands at k, and the
      -- cost being paid demands at `costPosition`, past every one of them. A
      -- supply serves a demand only from strictly earlier, which gives all three
      -- readings at once.
      --
      -- The SEARCH grows by the orderings of the eating options a board takes,
      -- and `orderings` walks exactly one where there are fewer than two -- which
      -- is every board a single mana-eating source can build. Two options alike
      -- at a position (`placed`) swap to the same board, so only the distinct
      -- orderings are walked: n Signets are one ordering, not n! (#9226). Nor is
      -- one gone on with where another came to the same (`recalled`).
      orderings likeness entries = fmap fst (spacedOrderings entryClass (branching . snd . entryOption) (taking_ (\_ () _ -> Just ()) likeness) ([], ()) (fmap (\entry -> (keyOf entry, entry)) entries))
      -- Whether an order `extends` lets go on to its end leaves what `done` asks.
      ordersTo done extends likeness start entries =
        spacedReaches entryClass (branching . snd . entryOption) (taking_ extends likeness) (\(latest, held) left -> (recalled likeness latest left, held)) (done . snd) ([], start) (fmap (\entry -> (keyOf entry, entry)) entries)
      keyOf entry = (entryClass entry, placed (entryOption entry), entryAlike entry, (spoils (snd (entryOption entry)), spoilable (fst (entryOption entry)), optionLife (snd (entryOption entry)), optionHarm (snd (entryOption entry))))
      taking_ extends likeness (latest, held) entry left = do
        let latest' = entry : latest
        -- One left that could only have come before this ends the order,
        -- which is all that keeps an activation needing its source
        -- (`rootOf`) ahead of whatever takes it.
        Monad.guard (not (Foldable.any (behind (Just entry) . Just) left) && not (stranded entry left))
        Monad.guard (prompt latest' && opens likeness latest' && survives latest')
        fmap ((,) latest') (extends latest' held left)
      -- An option adding more than one mana an activation, doubling the pool, or
      -- taking an object whose ability is then gone.
      branching option = perilous option || ordered option && (Natural.length (optionSupplies option) > optionTimes option || not (Foldable.null (optionDoublings option)))
      -- What a position reads of the option holding it: its supplies, demands
      -- and doublings, and of its payment (`subjectAt`) only CR 609.4b's
      -- clauses about it (`servesAt`) and which supplies admit it (`admits`).
      subjectOf = nestedSubject
      admitSets = Set.toList (Set.fromList (fmap supplyAdmits (everySupply <> fmap (\(_, _, supply) -> supply) conversions)))
      standing (oid, lender) = (Map.lookup (oid, lender) activatingAt, fmap (Set.member (subjectOf oid)) admitSets)
      placed (key, option) = (standing key, optionSupplies option, optionDemands option, optionDoublings option)
      -- Groups INTERCHANGEABLE to every board, so a board need take only the
      -- multiset of options a class of them takes, not every assignment: n
      -- Signets are n + 1 boards, not 2^n (#9226). Alike at every position
      -- (`placed`), in life and energy, and in claims -- verbatim, or, where a
      -- group's claims draw on no object another group's or the cost's do,
      -- only in whether each option's own claims are satisfiable, since
      -- Claim.satisfiable then asks them apart from the rest of the board.
      marks = Claim.contested (claimed : fmap (Foldable.concatMap (optionClaims . snd)) options)
      classKey group =
        let isolated = not (Claim.contends marks (Foldable.concatMap (optionClaims . snd) group)) && not (Foldable.any (perilous . snd) group)
            shown option = if isolated then (option {optionClaims = []}, Claim.satisfiable (optionClaims option)) else (option, True)
            -- Which of two alike could leave the battlefield tells them apart,
            -- and which of them it is, unless one stands for all (`making`).
            endangered = do
              (key, _) <- take 1 (filter (ordered . snd) group)
              Monad.guard (Map.notMember key making || Foldable.any (optionNext . snd) group)
              let owners = Set.intersection atRisk (ownersOf key)
              Monad.guard (not (Set.null owners))
              pure owners
         in (fmap (\(key, _) -> (standing key, spoilable key)) (take 1 group), endangered, fmap (\(_, option) -> (shown option, spoils option)) group)
      -- How each of these claims could take an object, two alike in it being
      -- the same to all of them.
      reachedBy claims oid = fmap (\claim -> (Set.member oid (Claim.Type.pool claim), fmap (Claim.featureOf oid) (Claim.Type.selection claim))) claims
      classes = fmap snd (List.sortOn fst (Map.elems (Map.fromListWith (\(_, new) (first, old) -> (first, old <> new)) (fmap (\(index, group) -> (classKey group, (index, [group]))) (zip [0 :: Int ..] options)))))
      -- One member stands for a class whose every ability repeats as often as
      -- the payment could use or pay for (`ample`) and claims nothing: whatever two
      -- of them make, one makes. Of those `making` the same, the one standing
      -- for them is whichever leaves last.
      sparing members
        | Foldable.all (\group -> Foldable.all (Foldable.null . optionClaims . snd) group && Foldable.all (Set.null . optionNeeds . snd) group && Foldable.any (ordered . snd) group && Foldable.all (\((oid, _), _) -> Set.member oid ample) group) members = take 1 members
        | otherwise = members
      -- The groups of ample sources that repeat one ability claiming nothing,
      -- under what it makes: two alike in it make the same, for as long as
      -- either is there, the life and energy it costs being the player's. A lent
      -- ability is its holder's, but where the card lending it could leave.
      making =
        Map.fromList
          ( do
              group@((key@(oid, lender), _) : _) <- options
              Monad.guard (Set.member oid ample && Foldable.all (\card -> Set.notMember card atRisk) lender)
              Monad.guard (Foldable.any (not . Foldable.null . optionDemands . snd) group && not (Foldable.any (optionNext . snd) group))
              Monad.guard (Foldable.all (Foldable.null . optionClaims . snd) group && Foldable.all (Set.null . optionNeeds . snd) group)
              pure (key, (standing key, fmap snd group))
          )
      makingOf (key, option) = if optionNext option then Nothing else Map.lookup key making
      makers = Map.fromListWith Set.union (fmap (\((oid, _), made) -> (made, Set.singleton oid)) (Map.toList making))
      -- The most objects a claim could take: with a selection, its whole pool.
      roomIn claim = maybe (Claim.Type.count claim) (const (Natural.length (Claim.Type.pool claim))) (Claim.Type.selection claim)
      -- The sources whose every mana-eating route repeatsWithin cut, or the
      -- life its activations pay limits (CR 119.4), which is the player's and
      -- not the source's (`spendsAll`).
      ample =
        Set.fromList
          ( do
              (oid, printed, supplies) <- List.zip3 sources walkedPer suppliesPer
              let eating = filter (\(_, (activations, _, _, _)) -> eatsMana activations) (zip printed supplies)
              Monad.guard (not (Foldable.null eating))
              -- Counters limit a source whatever its count was cut to.
              Monad.guard (Foldable.all (\(_, (_, _, _, own)) -> Activations.counters own == 0 && Foldable.null (Activations.takes own) && not (Activations.rooted own)) eating)
              Monad.guard (Foldable.all (\((before, _, _, _), (after, _, _, _)) -> Activations.times after < Activations.times before || spendsAll after) eating)
              pure oid
          )
      spendsAll activations = not (affordable (committed + Activations.life activations * (Activations.times activations + 1)))
      -- A class's members' options are aligned, so a multiset of indices is
      -- one option for each member, the most of the first index first as
      -- sourceOptions orders them. A class taking several `blocks` a member
      -- holds them together to the activations its members have between them.
      choose blocksOf members = case members of
        [] -> [[]]
        first : _ -> case blocksOf first of
          1 | Foldable.null (drop 1 members) -> fmap pure first
          each -> do
            let slots = each * Natural.length members
                numbered_ = zip [0 :: Int ..] (fmap snd first)
            picks <-
              if each == 1
                then boundedMultisets slots (fmap (\(index, option) -> (index, if optionNext option then 1 else slots)) numbered_)
                else spreading slots (Natural.length members * timesOf first) numbered_
            pure (Foldable.concat (zipWith (\member index -> take 1 (drop index member)) (cycle members) picks))
      -- `boundedMultisets` of options with no more than `most` activations
      -- between them.
      spreading slots most pending = case pending of
        _ | slots == 0 -> [[]]
        [] -> []
        (index, option) : rest -> do
          n <- reverse [0 .. Foldable.minimum [slots, if optionNext option then 1 else slots, if optionTimes option == 0 then slots else div most (optionTimes option)]]
          more <- spreading (slots - n) (most - n * optionTimes option) rest
          pure (List.genericReplicate n index <> more)
      -- Each option taken of a class spread over positions under its class and
      -- its members' count, the most the orderings let stand together.
      chooseTagged blocksOf (index, class_) =
        let members = sparing class_
            tag = if Foldable.any ((> 1) . blocksOf) (take 1 members) then Just (index, Natural.length members) else Nothing
         in fmap (fmap ((,) tag)) (choose blocksOf members)
      timesOf group = Foldable.foldl' max 0 (fmap (optionTimes . snd) group)
      -- How many positions a group's activations are spread over: a mana-eating
      -- ability is worth going back to only once another activation has made
      -- more than one mana (repeatsWithin), so one more than there are of those.
      --
      -- Unprinted: a mana-eating ability that can be activated twice in one
      -- payment and claims objects would need its claims shared out over the
      -- positions; it is held to one.
      --
      -- One too where the option itself says each activation (`drawing`).
      blocks group
        | Foldable.any (not . Foldable.null . optionEach . snd) group = 1
        | Foldable.any (\(_, option) -> not (Foldable.null (optionDemands option)) && Foldable.null (optionClaims option)) group = max 1 (min (timesOf group) (1 + branchings))
        | otherwise = 1
      branchings = Foldable.sum (fmap (\group -> if Foldable.any (perilous . snd) group then min (timesOf group) (1 + Natural.length atRisk) else timesOf group) (filter (Foldable.any (branching . snd)) options))
      -- The conversions one object's leaving could catch already open, and
      -- what it is one of the sources `making`: each once, as an option of its
      -- own.
      lateOf made oid =
        ( do
            (key, demand, supply) <- conversions
            Monad.guard (Set.member oid (ownersOf key))
            pure (key, MkSourceOption {optionSupplies = [supply], optionDemands = [demand], optionClaims = [], optionLife = 0, optionHarm = 0, optionEnergy = 0, optionCounters = [], optionTimes = 1, optionDoublings = [], optionEach = [], optionNext = False, optionRooted = False, optionNeeds = Set.empty})
        )
          <> ( do
                 (key, makes@(_, ways)) <- Map.toList making
                 Monad.guard (fst key == oid && Map.member makes made)
                 fmap ((,) key) (filter ((== 1) . optionTimes) ways)
             )
      -- A board's positioned options, once per way to say which objects at risk
      -- its activations take. An activation taking any stands at a position of
      -- its own. Only the fewest are taken: one that stays keeps its abilities.
      departures catches free eating =
        let plainly = fmap (\(class_, each) -> MkEntry {entryClass = class_, entryOption = each, entryGone = Set.empty, entryAlike = [], entryLate = Nothing, entryMakers = Set.empty}) eating
            (perils, rest) = List.partition (perilous . snd . entryOption) plainly
            taking = filter removes (Foldable.concatMap (optionClaims . snd . entryOption) perils)
            users = Set.intersection atRisk (Set.unions (fmap (\entry -> if Foldable.null (optionDemands (snd (entryOption entry))) || Maybe.isJust (makingOf (entryOption entry)) then Set.empty else reliesOn entry) rest <> fmap (\entry -> Set.union (rootOf entry) (Set.map fst (optionNeeds (snd (entryOption entry))))) perils))
            -- What is made here, by sources that could all be taken.
            reach_ = Set.intersection atRisk (Set.unions (fmap Claim.Type.pool taking))
            made_ = Map.filter (\among -> Set.isSubsetOf among reach_) (Map.restrictKeys makers (Set.fromList (Maybe.mapMaybe (makingOf . entryOption) rest)))
            converters = Set.intersection atRisk converting
            relevant = Set.intersection (Set.unions (users : converters : Map.elems made_)) reach_
            -- Objects no board tells apart: alike in what they convert and in
            -- which claims, the cost's own included, could take them, and
            -- activating nothing else.
            alikeKey oid = (if Set.member oid users then Just oid else Nothing, fmap (\((_, lender), option) -> (lender, optionDemands option, optionSupplies option)) (lateOf made_ oid), reachedBy (filter removes claimed <> taking) oid)
            alike = Map.elems (Map.fromListWith (flip (<>)) (fmap (\oid -> (alikeKey oid, [oid])) (Set.toList relevant)))
            -- Those only `making` stay alike whatever could take them, once it is
            -- said what does: `standingBy` holds a late one until all have left.
            kinKey oid = if Set.member oid users || Set.member oid converters then Left (alikeKey oid) else Right (List.sort (filter (\made -> Map.member made made_) (Map.elems (Map.filterWithKey (\key _ -> fst key == oid) making))))
            kin = Map.elems (Map.fromListWith (flip (<>)) (fmap (\oid -> (kinKey oid, [oid])) (Set.toList relevant)))
            likeness = Map.fromList (Foldable.concat (zipWith (\index members -> fmap (\oid -> (oid, index)) members) [0 :: Int ..] kin))
            sparingAll kept = fmap (\claim -> if removes claim then Foldable.foldr Claim.without claim kept else claim)
            others = claimed <> Foldable.concatMap (optionClaims . snd . snd) free <> Foldable.concatMap (optionClaims . snd . entryOption) rest
            standsWith taken = Claim.satisfiable (others <> sparingAll (Set.difference relevant (Set.fromList taken)) (Foldable.concatMap (optionClaims . snd . entryOption) perils))
            fewest found taken = if Foldable.any (\less -> Set.isSubsetOf (Set.fromList less) (Set.fromList taken)) found || not (standsWith taken) then found else taken : found
            leaving = reverse (Foldable.foldl' fewest [] (List.sortOn (Foldable.length :: [ObjectId.ObjectId] -> Int) (fmap Foldable.concat (traverse List.inits alike))))
            -- Each leaving object taken by one activation, which may take others
            -- with it: Springjack Pasture's "Sacrifice X Goats".
            assign taken left pieces = case taken of
              [] -> [(left, fmap departing pieces)]
              oid : more ->
                ( do
                    (before, (entry, each), after) <- splits left
                    (skipped, activation, kept) <- ListUtils.nubOrdOn (\(_, y, _) -> y) (splits each)
                    Monad.guard (couldTake activation (Set.singleton oid))
                    assign more (before <> ((entry, skipped <> kept) : after)) ((entry, activation, Set.singleton oid) : pieces)
                )
                  <> ( do
                         (before, (entry, activation, gone), after) <- splits pieces
                         Monad.guard (couldTake activation (Set.insert oid gone))
                         assign more left (before <> ((entry, activation, Set.insert oid gone) : after))
                     )
            -- Whether one activation's claims have room for all these objects:
            -- the claims are asked in full below.
            couldTake activation gone =
              let removing = Map.fromDistinctAscList (zip [0 :: Int ..] (filter removes (optionClaims activation)))
                  capacityOf index = maybe 0 roomIn (Map.lookup index removing)
               in Claim.fillable capacityOf (fmap (\oid -> (Map.keysSet (Map.filter (Set.member oid . Claim.Type.pool) removing), 1)) (Set.toList gone))
            departing (entry, activation, gone) =
              entry
                { entryOption = (fst (entryOption entry), activation {optionClaims = sparingAll (Set.difference relevant gone) (optionClaims activation)}),
                  entryGone = gone,
                  entryAlike = likenessOf (Set.union gone (rootOf entry))
                }
            likenessOf = List.sort . Maybe.mapMaybe (\oid -> Map.lookup oid likeness) . Set.toList
            splits xs = zip3 (List.inits xs) xs (drop 1 (List.tails xs))
            remaining (entry, each) = do
              Monad.guard (not (Foldable.null each))
              let option = together each
              pure entry {entryOption = (fst (entryOption entry), option {optionClaims = sparingAll relevant (optionClaims option)}), entryAlike = likenessOf (rootOf entry)}
            -- One or more of an object's abilities, each open once (CR 605.3c).
            -- Of several alike but for the card lending them, how many and
            -- which way each is paid; of one the object is `making`, no more
            -- than are `unsaid`, the activations `sharing` could take them from.
            openAs unsaid late =
              let lent = Map.fromListWith (flip (<>)) (fmap (\(key, option) -> (key, [option])) late)
                  likeLent (key, ways) = (Map.lookup key making, standing key, Set.intersection atRisk (ownersOf key), ways)
                  opening ((made, _, _, ways), keys) = do
                    let most = maybe id (\each -> min (Map.findWithDefault 0 each unsaid)) made (Natural.length keys)
                    k <- [0 .. most]
                    zip keys <$> boundedMultisets k (fmap (\way -> (way, k)) ways)
               in filter (not . Foldable.null) (Foldable.concat <$> traverse opening (Map.toList (Map.fromListWith (flip (<>)) (fmap (\each -> (likeLent each, [fst each])) (Map.toList lent)))))
            -- Of objects alike, the first to leave are the ones worth catching open.
            catching taken =
              let open = Map.filter (\among -> Set.isSubsetOf among (Set.fromList taken)) made_
                  madeBy (key, _) = Map.lookup key making
                  unsaid = Map.fromListWith (+) (Maybe.mapMaybe (\entry -> fmap (\made -> (made, optionTimes (snd (entryOption entry)))) (makingOf (entryOption entry))) rest)
                  catch (left, late) oid = do
                    opened <- openAs left (lateOf open oid)
                    let entering each = MkEntry {entryClass = Nothing, entryOption = each, entryGone = Set.empty, entryAlike = likenessOf (Set.singleton oid), entryLate = Just oid, entryMakers = maybe Set.empty (\made -> Map.findWithDefault Set.empty made made_) (madeBy each)}
                        used = Map.fromListWith (+) (fmap (\made -> (made, 1 :: Natural.Type.Natural)) (Maybe.mapMaybe madeBy opened))
                    pure (Map.differenceWith (\before n -> Just (Natural.minusSaturating before n)) left used, late <> fmap entering opened)
                  catchAmong sofar members = do
                    caught <- List.inits (filter (\oid -> Foldable.elem oid taken) members)
                    Foldable.foldlM catch sofar caught
               in fmap snd (Foldable.foldlM catchAmong (unsaid, []) kin)
         in if Set.null relevant
              then if catches then [] else [(plainly, likeness)]
              else do
                taken <- leaving
                (left, pieces) <- assign taken (fmap (\entry -> (entry, activationsOf (snd (entryOption entry)))) perils) []
                let owned entry = if Maybe.isJust (makingOf (entryOption entry)) then entry else entry {entryAlike = likenessOf (reliesOn entry)}
                    entries = fmap owned rest <> Foldable.concatMap remaining left <> pieces
                Monad.guard (Claim.satisfiable (claimed <> Foldable.concatMap (optionClaims . snd . snd) free <> Foldable.concatMap (optionClaims . snd . entryOption) entries))
                late <- if catches then filter (not . Foldable.null) (catching taken) else [[]]
                fmap (\kept -> (kept <> late, likeness)) (Foldable.foldlM (sharing (Set.fromList taken) late) entries (Map.toList made_))
      -- A board's entries once the activations of one ability `making` that its
      -- sources' leaving catches open are taken from the rest, which some
      -- source has to be there for.
      sharing taken late entries (made, among)
        | Set.isSubsetOf among taken =
            let ofMade entry = makingOf (entryOption entry) == Just made
                (own, others) = List.partition ofMade entries
                -- An entry less those caught of it is the option making up the rest.
                level option = option {optionSupplies = List.sort (optionSupplies option), optionDemands = List.sort (optionDemands option), optionEach = []}
                without caught entries_ = case entries_ of
                  [] -> Monad.guard (Foldable.null caught) *> [[]]
                  entry : more -> do
                    (mine, theirs) <- fmap Foldable.fold (traverse (\alike -> fmap (\n -> List.splitAt n alike) [0 .. Foldable.length alike]) (List.group caught))
                    Monad.guard (Natural.length mine <= optionTimes (snd (entryOption entry)))
                    option <- take 1 (filter (\option -> level (together (option : mine)) == level (snd (entryOption entry))) (snd made))
                    rest <- without theirs more
                    pure (fmap (\left -> entry {entryOption = (fst (entryOption entry), left), entryMakers = among}) (filter ((> 0) . optionTimes) [option]) <> rest)
             in fmap (others <>) (without (List.sort (fmap (snd . entryOption) (filter ofMade late))) own)
        | otherwise = [entries]
      -- The objects whose leaving an entry's activations answer to one by one:
      -- none for those any of its `making` could make.
      heldBy entry
        | Maybe.isNothing (entryLate entry) && Maybe.isJust (makingOf (entryOption entry)) = Set.empty
        | otherwise = reliesOn entry
      -- What an entry's activations are read from, or count on.
      reliesOn entry = Set.union (ownersOf (fst (entryOption entry))) (Set.map fst (optionNeeds (snd (entryOption entry))))
      -- What its mana counts on, there only as it resolves.
      resolvingBeside option = Set.map fst (Set.filter ((== NeededAt.Resolving) . snd) (optionNeeds option))
      -- The object an entry's activations can't resolve without, once it has
      -- left: the source of a mana-eating one needing it (`optionRooted`), what
      -- its mana counts on (`resolvingBeside`), and
      -- whatever one eating none is read from, which has no window to be open
      -- in (CR 601.2g).
      rootOf entry =
        let (key@(oid, _), option) = entryOption entry
         in if Foldable.null (optionDemands option)
              then ownersOf key
              else Set.union (resolvingBeside option) (if optionRooted option then Set.singleton oid else Set.empty)
      -- Whether the first of two entries can only come after the second: an
      -- object's leaving after any activation needing it there (`rootOf`); and,
      -- by `opens`, after more than one activation of an ability of its own, and
      -- before one open for it; and where all makers of one thing leave
      -- (`entryMakers`), the last of them after what they make while there and
      -- before what they make late.
      behind later sooner = Maybe.fromMaybe False $ do
        after <- later
        before <- sooner
        let used oid = optionTimes (snd (entryOption before)) > 1 && Set.member oid (heldBy before) || Set.member oid (rootOf before)
        pure
          ( Foldable.any used (entryGone after)
              || not (Foldable.null (optionDemands (snd (entryOption before)))) && Set.member (fst (fst (entryOption before))) (spoils (snd (entryOption after)))
              || Foldable.any (\oid -> Set.member oid (entryGone before) || used oid) (entryLate after)
              || Maybe.isJust (entryLate after) && not (Set.disjoint (entryMakers after) (entryGone before))
              || Maybe.isNothing (entryLate before) && not (Set.null (entryMakers before)) && (Set.isSubsetOf (entryMakers before) (entryGone after) || Maybe.isJust (entryLate after) && entryMakers after == entryMakers before)
          )
      -- Whether an entry has a reason to wait for the one before it. Taking away
      -- an object no conversion is of costs only that object's own later
      -- activations, so where it eats no mana it goes ahead of any other's; two
      -- such swap to the same board and stand in one order, but where one takes
      -- the other's source. A late conversion, or an object one is of, keeps its
      -- place, being nested (`opens`).
      prompt latest = case latest of
        entry : previous : _
          | idle entry && idle previous -> follows entry previous
          | idle entry -> awaits entry previous
        _ -> True
      -- Whether an idle entry may stand right after an idle one: in their one
      -- order, or because it takes what the other needs there.
      follows entry previous = entryGone previous < entryGone entry || entryGone previous /= entryGone entry && not (Set.disjoint (entryGone entry) (rootOf previous))
      -- Whether an idle entry could only come here because of the one before.
      awaits entry previous = Maybe.isJust (entryLate previous) || not (Set.null (entryGone previous)) || not (Set.disjoint (entryGone entry) (heldBy previous))
      -- Whether `prompt` will refuse some entry left wherever it comes: the
      -- idle one taking the least has nothing left to wait for. A prune alone:
      -- data/scenarios/mana's
      -- cr-605-3a-seven-viridian-acolytes-beside-ashnod-s-altar-offer-grizzly-bears
      -- takes most of a minute without it.
      stranded latest left = case List.sortOn entryGone (filter idle left) of
        [] -> False
        first : _ -> not (Foldable.any (\each -> if idle each then follows first each else awaits first each) (latest : left))
      idle entry =
        not (Set.null (entryGone entry))
          && Foldable.null (optionDemands (snd (entryOption entry)))
          && Foldable.null (optionDoublings (snd (entryOption entry)))
          && Set.disjoint (entryGone entry) lateable
      converting = Set.unions (fmap (\(key, _, _) -> ownersOf key) conversions)
      countedOn =
        let every = Foldable.concat options
         in Set.difference (foldMap (resolvingBeside . snd) every) (Set.union converting (foldMap (ownersOf . fst) every))
      lateable = Set.unions (converting : Map.elems makers)
      -- Whether an order activates each ability only while CR 605.3c lets it:
      -- at most once after its owner left, a conversion there only for that, and
      -- two such activations NESTED, the later opened resolving first: an
      -- object used after another left is opened after it too. Objects alike
      -- trade places to nest.
      --
      -- Nesting is CR 605.3a's window read literally: no board of printed cards
      -- was found that tells it from its absence.
      --
      -- Asked of each order as it is built, latest first: one it refuses stays
      -- refused however it goes on.
      opens likeness latest =
        let ranked = zip [1 :: Natural.Type.Natural ..] (reverse latest)
            leftAt = Map.fromList (Foldable.concatMap (\(k, entry) -> fmap (\oid -> (oid, k)) (Set.toList (entryGone entry))) ranked)
            afterwards =
              Map.mapWithKey
                (\oid at -> filter (\(k, entry) -> k > at && Set.member oid (heldBy entry)) ranked)
                leftAt
            once entries = Foldable.all (<= 1) (Map.fromListWith (+) (fmap (Bifunctor.second optionTimes . entryOption . snd) entries))
            caught (k, entry) = maybe True (\oid -> maybe False (< k) (Map.lookup oid leftAt)) (entryLate entry)
            -- One of its makers is still to leave, or for a late one none is:
            -- until then another could make it.
            standingBy (k, entry) =
              let toLeave = Foldable.any (\oid -> maybe True (> k) (Map.lookup oid leftAt)) (entryMakers entry)
               in Set.null (entryMakers entry) || toLeave == Maybe.isNothing (entryLate entry)
            crossing (oid, at) (other, otherAt) =
              at < otherAt
                && Map.lookup oid likeness /= Map.lookup other likeness
                && (Set.member other lateable || Foldable.any (\(k, entry) -> at < k && k < otherAt && Set.member other (heldBy entry)) ranked)
                && Foldable.or
                  ( do
                      (k, _) <- Map.findWithDefault [] oid afterwards
                      (j, _) <- Map.findWithDefault [] other afterwards
                      pure (otherAt < k && k < j)
                  )
         in Set.null atRisk
              || Foldable.all once afterwards
                && Foldable.all caught ranked
                && Foldable.all standingBy ranked
                && not (Foldable.or (crossing <$> Map.toList leftAt <*> Map.toList leftAt))
      -- What the entries left could still ask of the ones taken, latest first:
      -- all that `prompt` and `opens` read of them, `survives` reading only
      -- which they are. Two orders alike in it go on alike.
      recalled likeness latest left =
        let ranked = zip [1 :: Natural.Type.Natural ..] (reverse latest)
            leftAt = Map.fromList (Foldable.concatMap (\(k, entry) -> fmap (\oid -> (oid, k)) (Set.toList (entryGone entry))) ranked)
            usable = Set.unions (fmap heldBy left)
            usedAfter at = filter ((> at) . fst) ranked
            -- What was activated after each object that something left is of had
            -- left, which `once` counts.
            again = Map.mapWithKey (\oid at -> Set.fromList (fmap (fst . entryOption . snd) (filter (Set.member oid . heldBy . snd) (usedAfter at)))) (Map.restrictKeys leftAt usable)
            -- What else was used since each object left, and which of two that
            -- left was first, with whether it was used after the other: what
            -- `crossing` reads once the other is used too.
            since = fmap (Set.intersection usable . Set.unions . fmap (heldBy . snd) . usedAfter) crossable
            crossable = Map.filterWithKey (\oid at -> Set.member oid usable || Foldable.any (Set.member oid . heldBy . snd) (usedAfter at)) leftAt
            between = do
              (oid, at) <- Map.toList crossable
              (other, otherAt) <- Map.toList (Map.restrictKeys leftAt usable)
              Monad.guard (at < otherAt && Map.lookup oid likeness /= Map.lookup other likeness)
              Monad.guard (Set.member other lateable || Foldable.any (\(k, entry) -> at < k && k < otherAt && Set.member other (heldBy entry)) ranked)
              let crossed = Foldable.any (Set.member oid . heldBy . snd) (usedAfter otherAt)
              Monad.guard (crossed || Set.member oid usable)
              pure (oid, other, crossed)
            before = do
              Monad.guard (Foldable.any idle left)
              fmap (\entry -> (idle entry, entryGone entry, entryLate entry, heldBy entry, rootOf entry)) (take 1 latest)
         in if Set.null atRisk then (Map.empty, Map.empty, [], []) else (again, since, between, before)
      -- WHOSE payment each position is, carried alongside: position k is the
      -- k-th eating option's source activating (CR 602.2b), and `costPosition`
      -- is the payment this walk was asked about. That map is CR 106.6's other
      -- half -- `admits` pairs a demand with the payment it belongs to before
      -- asking whether the mana admits it. Each payment carries the card that
      -- lent its ability (CR 613.1f), which `servesAt` reads.
      --
      -- Every group at one position first: the walk stops at the first board that
      -- pays, and those are the fewer.
      boardsWithin bound = boardsOver (picked atOnce taggedOnce bound) <> (if Foldable.any ((> 1) . blocks) options then boardsOver (picked blocks taggedSpread bound) else [])
      atOnce = const 1 :: [((ObjectId.ObjectId, Maybe ObjectId.ObjectId), SourceOption)] -> Natural.Type.Natural
      (taggedOnce, taggedSpread) = (tagged atOnce, tagged blocks)
      tagged blocksOf = fmap (fmap (\taken -> (taken, fmap (weigh . snd) taken)) . chooseTagged blocksOf) (zip [0 :: Int ..] classes)
      -- What each class is taken for, one activation on the whole board being
      -- the one a reduction of only the nth reaches.
      --
      -- Built a class at a time, and gone on with only while the most the classes
      -- left could add meets every set of `bound`, at a count of doublings it
      -- allows: `bounded`'s question of the boards starting so.
      picked blocksOf choices bound =
        let checks = boundChecks bound
            allowed holds = maybe True (Foldable.any holds) (boundDoublings bound)
            valued = fmap (fmap (\(taken, weights) -> (taken, Foldable.length (filter weighedNext weights), Foldable.sum (fmap weighedLife weights), Foldable.sum (fmap weighedDoublings weights), fmap (\(value, _, _) -> Foldable.sum (fmap value weights)) checks))) choices
            -- What one member adds at most, spread over positions or not.
            mostOfOne value member
              | blocksOf member == 1 = Foldable.foldl' max 0 (fmap (value . weigh) member)
              | otherwise = toInteger (timesOf member) * Foldable.foldl' max 0 (fmap (\each -> negate (div (negate (value (weigh each))) (max 1 (toInteger (optionTimes (snd each)))))) member)
            mosts = fmap (\(value, _, _) -> List.scanr (\class_ rest -> rest + Foldable.sum (fmap (mostOfOne value) (sparing class_))) 0 classes) checks
            -- The same sums, by class: after it, one for each check.
            after = drop 1 (List.transpose mosts) <> repeat []
            go spent paid doubledBy sums pending = case pending of
              [] -> Monad.guard (allowed (== doubledBy)) *> [[]]
              (each, most) : more -> do
                (taken, nexts, owed, doublings, worths) <- each
                Monad.guard (nexts <= (if spent then 0 else 1))
                Monad.guard (affordable (committed + boundLife bound + paid + owed))
                let sums' = zipWith (+) sums worths
                    reached = doubledBy + doublings
                Monad.guard (allowed (>= reached))
                Monad.guard (Foldable.and (List.zipWith3 (\(_, _, enough) sofar rest -> allowed (\count -> count >= reached && enough count (sofar + rest))) checks sums' most))
                fmap (taken <>) (go (spent || nexts > 0) (paid + owed) reached sums' more)
         in go False 0 0 (fmap (\(_, floating, _) -> floating) checks) (zip valued after)
      boardsOver choosing = do
        chosen <- choosing
        let taken = fmap snd chosen
        Monad.guard (Claim.satisfiable (claimed <> Foldable.concatMap (optionClaims . snd) taken))
        Monad.guard (Claim.countersSatisfiable (committedCounters <> Foldable.concatMap (optionCounters . snd) taken))
        -- CR 107.14's one count of energy counters, held across the board's
        -- activations and the cost's own components exactly as the claims are:
        -- two Synthetic Dynamo Conduits at three energy are three activations
        -- between them, not six.
        Monad.guard (committedEnergy + Foldable.sum (fmap (optionEnergy . snd) taken) <= energyHeld)
        let (positioned, free) = List.partition (ordered . snd . snd) chosen
            -- Activations said one by one each take a position, but those
            -- `departures` places.
            eating = Foldable.concatMap (\entry@(tag, (key, option)) -> if perilous option then [entry] else fmap ((,) tag . (,) key) (activationsOf option)) positioned
        -- A class spread over positions the orderings below could not space.
        let spread = Map.fromListWith (+) (Maybe.mapMaybe (\(class_, _) -> fmap (\each -> (each, 1 :: Natural.Type.Natural)) class_) eating)
        Monad.guard (Foldable.all (\((_, limit), count) -> count <= limit * (1 + Foldable.sum (fmap optionTimes (filter branching (fmap (snd . snd) eating))))) (Map.toList spread))
        pure (free, Foldable.sum (fmap (optionLife . snd) taken), eating)
      -- One order of a board's positioned options as what the check reads.
      arranged free paid order goneBy =
        let ranked = zip [1 :: Natural.Type.Natural ..] order
            costPosition = 1 + Natural.length order
         in ( fmap ((,) (0 :: Natural.Type.Natural)) (pooled <> Foldable.concatMap (optionSupplies . snd . snd) free)
                <> Foldable.concatMap (\(k, (_, option)) -> fmap ((,) k) (optionSupplies option)) ranked,
              Foldable.concatMap (\(k, (_, option)) -> fmap ((,) k) (optionDemands option)) ranked,
              costPosition,
              Map.fromList ((costPosition, (subject, Nothing)) : fmap (\(k, ((oid, lender), _)) -> (k, (nestedSubject oid, lender))) ranked),
              paid,
              -- What has left once a position resolves.
              goneBy
            )
      -- Whether there is a walk for the relaxation below to save: one option per
      -- group, and at most one of them eating mana, is one board.
      searching = not (Foldable.all (Foldable.null . drop 1) options) || Foldable.length (filter (Foldable.any (ordered . snd)) options) > 1
      -- CR 701.10f: an option doubling the pool takes a position as a
      -- mana-eating one does, since what it adds is the pool the options
      -- before it, less what their costs and its own spent, leave.
      ordered option = not (Foldable.null (optionDemands option)) || not (Foldable.null (optionDoublings option)) || perilous option || not (Set.null (spoils option)) || sourceReckons swept == Kept && optionLife option + optionHarm option > 0
      -- CR 119.3 / 119.4: whether this order, latest first, pays each ability's
      -- life out of what the ones before it left. Asked of sources keeping their
      -- harm (`Kept`), where each one paying or taking life has a position. The
      -- proof is data/scenarios/mana's
      -- cr-605-3a-elves-of-deep-shadow-s-damage-leaves-no-life-for-blood-celebrant
      -- and its siblings.
      survives latest =
        let options_ = fmap (snd . entryOption) (reverse latest)
            before = List.scanl' (\spent option -> spent + optionLife option + optionHarm option) committed options_
         in sourceReckons swept /= Kept || Foldable.and (zipWith (\spent option -> optionLife option == 0 || affordable (spent + optionLife option)) before options_)
      -- CR 608.2h: the sources whose mana-eating ability would count less once
      -- this option has taken an object it could take. Such an ability is measured
      -- as the board stands, so it goes ahead of the option (`behind`); one
      -- resolving after is Parun.Engine.Cost.madeFirst's. One tapping and
      -- untapping its source (`turnsOf`) likewise goes ahead of what could tap
      -- that for good.
      -- data/scenarios/mana's
      -- cr-608-2h-selvala-is-not-fed-by-sacrificing-the-dreadmaw-she-counts is
      -- the proof.
      spoils option
        | Map.null (sourceSpoiled swept) && Set.null (sourceTurning swept) = Set.empty
        | otherwise =
            let taken = Set.unions (fmap Claim.Type.pool (filter removes (optionClaims option)))
                tapped = Set.unions (fmap Claim.Type.pool (filter ((== ClaimAxis.Tapping) . Claim.Type.axis) (optionClaims option)))
             in Set.union (Set.intersection tapped (sourceTurning swept)) (Map.keysSet (Map.filter (not . Set.disjoint taken) (sourceSpoiled swept)))
      spoilable (oid, _) = (Map.lookup oid (sourceSpoiled swept), if Set.member oid (sourceTurning swept) then Just oid else Nothing)
      doubles = Foldable.any (Foldable.any (doubling . snd)) options
      doubling = not . Foldable.null . optionDoublings
      -- What the relaxation below holds the CLAIMS to: the objects contention
      -- reaches (Claim.contendedReach), and how many of them each option, and
      -- the cost's own claims, take per axis. A board CR 118.3 admits takes no
      -- more of them than there are, since the claims drawing on them are one
      -- subset for Claim.satisfiable's Hall condition. The counters taken are
      -- held to their number likewise, under Nothing.
      reach = Claim.contendedReach contested (claimed <> Foldable.concatMap (Foldable.concatMap (optionClaims . snd)) options)
      counterRoom = Foldable.sum (Map.unionsWith max (fmap CounterClaim.carried (committedCounters <> Foldable.concatMap (Foldable.concatMap (optionCounters . snd)) options)))
      room = Map.insert Nothing counterRoom (Map.fromListWith (+) (fmap (\(axis, _) -> (Just axis, 1 :: Natural.Type.Natural)) (Set.toList reach)))
      takesOf claims removed =
        Map.fromListWith
          (+)
          (fmap (\claim -> (Nothing, CounterClaim.count claim)) removed <> fmap (\claim -> (Just (Claim.Type.axis claim), Claim.objectsOf claim)) (filter (\claim -> Claim.contends reach [claim]) claims))
      within taken = Foldable.and (Map.intersectionWith (<=) taken room)
      -- What the relaxation reads of each option of the groups a board takes
      -- (`sparing`), those of a group it reads alike being one.
      weighed = fmap (ListUtils.nubOrd . fmap weigh) (Foldable.concatMap sparing classes)
      weigh (key, option)
        | Foldable.null (optionDemands option) || optionTimes option <= 1 = weighing (Each []) key option
        | Foldable.null (optionEach option) = weighing (Among (Map.findWithDefault [] key singly)) key option
        | otherwise = weighing (Each (fmap (weighing (Each []) key) (optionEach option))) key option
      -- Every way to activate an ability once, by whose it is.
      singly = Map.fromListWith (<>) (fmap (\(key, option) -> (key, [weighing (Each []) key option])) (filter ((== 1) . optionTimes . snd) (Foldable.concat options)))
      weighing apart key option =
        MkWeighed
          { weighedLife = optionLife option,
            weighedTakes = takesOf (optionClaims option) (optionCounters option),
            weighedNext = optionNext option,
            weighedDoublings = Natural.length (optionDoublings option),
            weighedSupplies = tally (optionSupplies option),
            weighedDemands = tally (fmap ((,) (Just (standing key))) (optionDemands option)),
            weighedApart = apart
          }
      tally :: (Ord a) => [a] -> Map.Map a Integer
      tally = Map.fromListWith (+) . fmap (\each -> (each, 1))
      -- Every demand a mana ability on the board makes, told by whose it is as far
      -- as a position reads (`standing`), and whether a mana serves it.
      eatenKinds :: Map.Map (Whose, Demand) (Supply -> Bool)
      eatenKinds =
        Map.fromList
          ( do
              (key@(oid, _), option) <- Foldable.concat options
              demand <- ListUtils.nubOrd (optionDemands option)
              pure ((Just (standing key), demand), \supply -> Set.member (nestedSubject oid) (supplyAdmits supply) && servesFor key supply demand)
          )
      -- The supplies serving each demand a mana ability makes.
      (servingPlainly, servingDoubled) = (servingOf spentPlainly, servingOf spentDoubled)
      servingOf spent = fmap (\takes -> Map.keysSet (Map.filter (Foldable.any takes) spent)) eatenKinds
      -- Each supply a pool could hold, and everything it could be spent as: what
      -- the conversions make of it and, where the pool is `doubled`, every copy.
      -- `poolsAfter` settles any of them, a conversion's own included.
      weighable =
        let unsettled = everySupply <> fmap (\(_, _, supply) -> supply) conversions
         in Set.fromList (unsettled <> Foldable.concatMap (\supply -> fmap (madeAs supply) (Set.toList (supplyMade supply))) unsettled)
      madeAs supply manaType = supply {supplyTypes = Set.singleton (spendableAs clauses (supplyTags supply) manaType), supplyMade = Set.singleton manaType, supplyUndecided = False}
      everyBecoming = Foldable.concatMap (optionDoublings . snd) (Foldable.concat options)
      spentAs doubled =
        let grow seen new = case new of
              [] -> seen
              supply : more
                | Set.member supply seen -> grow seen more
                | otherwise ->
                    let copies = if doubled then Foldable.concatMap (\becoming -> copiesOf becoming supply) everyBecoming else []
                     in grow (Set.insert supply seen) (formsOf Set.empty supply <> copies <> more)
         in Map.fromSet (\supply -> Set.toList (grow Set.empty [supply])) weighable
      (spentPlainly, spentDoubled) = (spentAs False, spentAs True)
      -- CR 701.10f: the most units one mana comes to in one doubling.
      multiplying = 1 + Foldable.foldl' max 0 (fmap (toInteger . Foldable.length) (Foldable.concatMap Map.elems everyBecoming))
      -- CR 119.4's floor, asked of every board: the player effects walked once.
      affordable = sourceLifePayable swept
      payable (demands, generic, life) =
        let -- Every board without a late activation first, those being the
            -- fewer and the likeliest.
            fitsSome catches (free, paid, eating) =
              let -- The entries taken stand in their order and the ones left in
                  -- none, each one's mana serving every payment past the taken
                  -- but its own. No order going on from there beats that, so
                  -- what this refuses is not gone on with; and with none left it
                  -- is the board's own answer.
                  feasible latest left =
                    let taken = Natural.length latest
                        order = reverse latest <> left
                        placedAt = Map.fromDistinctAscList (zip [1 :: Natural.Type.Natural ..] order)
                        entryAt k = Map.lookup k placedAt
                        gone = goneAmong latest
                        own = Map.fromDistinctAscList (zip [1 :: Natural.Type.Natural ..] (fmap entryGone order))
                        goneBy k = Set.union (gone k) (if k <= taken then Set.empty else Map.findWithDefault Set.empty k own)
                     in matched
                          (\from at -> from < at || taken < at && from /= at && not (behind (entryAt from) (entryAt at)))
                          (arranged free paid (fmap entryOption order) goneBy)
                  -- Counted first: what an entry left eats must be there from
                  -- the mana floating and the entries left that could go ahead
                  -- of it, each of these fed the same way before it and counted
                  -- less what it eats itself, and the whole must come to the
                  -- cost. A doubling's worth has no count.
                  fed floating left =
                    let net :: Entry -> Integer
                        net entry = toInteger (Foldable.length (optionSupplies (snd (entryOption entry)))) - eats entry
                        eats entry = toInteger (Foldable.length (optionDemands (snd (entryOption entry))))
                        doubled :: [Entry] -> Bool
                        doubled = Foldable.any (doubling . snd . entryOption)
                        grow reached waiting =
                          let ready entry = doubled reached || eats entry <= floating + Foldable.sum (fmap (max 0 . net) (filter (\each -> not (behind (Just each) (Just entry))) reached))
                              (next, later) = List.partition ready waiting
                           in Foldable.null waiting || not (Foldable.null next) && grow (next <> reached) later
                     in (doubled left || floating + Foldable.sum (fmap net left) >= toInteger (Foldable.length wanted_)) && grow [] left
                  -- The same before any is taken, and of each kind of demand by
                  -- itself, counting all the mana ahead that serves it: ten of
                  -- Blood Celebrant's {B} are not each other's, and it needs
                  -- {B} from what Prismite can only make later.
                  --
                  -- And what one taking an object can only come after, by the
                  -- same count without it, or what it feeds would seem to feed
                  -- that.
                  ripens entries =
                    Foldable.null (unripe entries)
                      && Foldable.and
                        ( do
                            (before, entry, after) <- zip3 (List.inits entries) entries (drop 1 (List.tails entries))
                            Monad.guard (not (Set.null (entryGone entry)))
                            pure (not (Foldable.any (behind (Just entry) . Just) (unripe (before <> after))))
                        )
                  unripe entries =
                    let entered = fmap (\entry -> (entry, weigh (entryOption entry))) entries
                        grow reached waiting =
                          let (next, later) = List.partition ready waiting
                              ready (entry, weighing_) =
                                let ahead = fmap snd (filter (\(each, _) -> not (behind (Just each) (Just entry))) reached)
                                    held = Map.unionsWith (+) (standingFree : fmap weighedSupplies ahead)
                                    doublings = Foldable.sum (fmap weighedDoublings ahead)
                                    net each = max 0 (Foldable.sum (weighedSupplies each) - Foldable.sum (weighedDemands each))
                                    counted = doublings > 0 || Foldable.sum (weighedDemands weighing_) <= Foldable.sum standingFree + Foldable.sum (fmap net ahead)
                                    serving kind = Map.lookup kind (if doublings > 0 then servingDoubled else servingPlainly)
                                 in counted && Foldable.and (Map.mapWithKey (\kind n -> maybe True (\supplies -> n <= multiplying ^ doublings * Foldable.sum (Map.restrictKeys held supplies)) (serving kind)) (weighedDemands weighing_))
                           in if Foldable.null next then fmap fst waiting else grow (next <> reached) later
                     in grow [] entered
                  standingFree = tally (pooled <> Foldable.concatMap (optionSupplies . snd . snd) free)
                  floated entries = toInteger (Foldable.length pooled + Foldable.sum (fmap (Foldable.length . optionSupplies . snd . snd) free)) + Foldable.sum (fmap (\entry -> toInteger (Foldable.length (optionSupplies (snd (entryOption entry)))) - toInteger (Foldable.length (optionDemands (snd (entryOption entry))))) entries)
                  possible latest left = fed (floated latest) left && feasible latest left
                  goneAmong latest =
                    let cumulative = Map.fromDistinctAscList (zip [0 :: Natural.Type.Natural ..] (List.scanl' (\gone entry -> Set.union gone (entryGone entry)) Set.empty (reverse latest)))
                     in \k -> maybe Set.empty snd (Map.lookupLE k cumulative)
                  -- Activations `departures` may put apart could feed each other.
                  unordered = do
                    (class_, (key, option)) <- eating
                    each <- if Foldable.null (optionDemands option) then [option] else activationsOf option
                    pure MkEntry {entryClass = class_, entryOption = (key, each), entryGone = surely each, entryAlike = [], entryLate = Nothing, entryMakers = Set.empty}
                  -- Of what another's mana counts on and no ability is read
                  -- from, what an activation leaves no choice but to take.
                  surely option = if optionTimes option /= 1 then Set.empty else Set.intersection countedOn (Set.unions (fmap Claim.Type.pool (filter (\claim -> removes claim && Natural.length (Claim.Type.pool claim) <= Claim.Type.count claim) (optionClaims option))))
                  -- One whole order first, which most boards that pay are paid
                  -- by, and the pruned walk only where there is another.
                  ordered_ (entries, likeness) =
                    ripens entries
                      && (Foldable.null (drop 1 entries) || possible [] entries)
                      && case orderings likeness entries of
                        [] -> False
                        first : others -> feasible first [] || not (Foldable.null others) && walks (entries, likeness)
                  -- The pools the entries taken could leave, which a doubling
                  -- needs and two orders of the same entries often share.
                  named = Set.unions (fmap demandTypes (filter (/= anyTypeDemand) (wanted_ <> Foldable.concatMap (optionDemands . snd . snd) eating <> fmap (\(_, demand, _) -> demand) conversions)))
                  walked latest pools left = do
                    entry <- Maybe.listToMaybe latest
                    Monad.guard (doubled_ || possible latest left)
                    let after = Set.filter (reaches left . fmap snd) (poolsAfter named (Set.intersection converting (Set.unions (fmap entryGone latest))) (entryOption entry) pools)
                    pool <- Set.lookupMin after
                    Monad.guard (fed (toInteger (Foldable.length pool)) left)
                    pure after
                  poolAtStart :: Set.Set [Arrived]
                  poolAtStart = Set.singleton (List.sort (fmap (arrive Set.empty) (pooled <> Foldable.concatMap (optionSupplies . snd . snd) free)))
                  -- Whether what is left could make of this pool what the cost
                  -- asks, of every set: `bounded`'s question of one pool.
                  reaches left pool =
                    let (doublings, others) = List.partition (doubling . snd . entryOption) left
                        weights = fmap (weigh . entryOption) others
                        doubledBy = Foldable.sum (fmap (Natural.length . optionDoublings . snd . entryOption) doublings)
                     in Foldable.null left
                          || Foldable.all
                            ( \counted ->
                                let nets = fmap (worth counted) weights
                                    before = servingIn counted pool + Foldable.sum (fmap (max 0) nets) + servingIn counted (Foldable.concatMap (optionSupplies . snd . entryOption) doublings)
                                 in maybe False (\most -> asked counted <= most + Foldable.sum (fmap (min 0) nets)) (doublingFrom counted doubledBy before)
                            )
                            setsDoubled
                  doubled_ = Foldable.any (doubling . snd . snd) eating
                  walks (entries, likeness) = ripens entries && ordersTo (Foldable.any leaves) walked likeness poolAtStart entries
               in ripens unordered
                    && affordable (committed + life + paid)
                    && if doubled_
                      then Foldable.any walks (departures catches free eating)
                      else (Set.null atRisk || possible [] unordered) && Foldable.any ordered_ (departures catches free eating)
            matched precedes (supplies, eaten, costPosition, subjectAt, spent, goneBy) =
              let -- Both sides tagged with their position, so Hall's condition
                  -- reads ONE bipartite graph over the whole board: the cost's
                  -- own demands sit past every option's, and an option's supplies
                  -- and demands share a position.
                  --
                  -- The cost's GENERIC part joins the demands rather than staying
                  -- a count, which is what makes CR 106.6 reach it: a generic
                  -- symbol takes any mana (`anyTypeDemand`), but only mana this
                  -- payment may spend, and a count cannot say which supplies it
                  -- may draw on. Its copies are one entry of their count, however
                  -- large the symbol.
                  wantedAt_ = fmap ((,) costPosition) wanted_ <> eaten
                  -- CR 106.6 asked of the demand rather than of the mana: WHICH
                  -- payment a demand belongs to is what the restriction asks
                  -- about, and `subjectAt` is the board's answer. So a mana
                  -- restricted to casts pays the spell being cast and not the
                  -- Star's {1} it would have to buy first, and Omen Hawker's mana
                  -- pays that {1} -- CR 602.2b's activation -- whether the outer
                  -- payment is an activation or a cast whose CR 601.2g window
                  -- this is (CR 605.3a). Parun.ManaSpec's "CR 106.6 the restricted
                  -- seven cannot pay a mana ability's own {1}" and its two Omen
                  -- Hawker siblings are the pair that proves both directions.
                  admits (from, forms) (wantedAt, demand) =
                    precedes from wantedAt
                      && Foldable.any (\supply -> (if wantedAt == costPosition then servesCost else servesAt subjectAt wantedAt) supply demand && maybe False ((\y -> Set.member y (supplyAdmits supply)) . fst) (Map.lookup wantedAt subjectAt)) forms
                  held = zip [0 :: Int ..] (fmap (\(from, supply) -> (from, formsOf (goneBy from) supply)) supplies)
                  -- Hall's condition, asked as the matching it is equivalent to
                  -- (Claim.fillable): every eating option's demands sit at a
                  -- position of their own, so asking every subset of them is
                  -- 2^n (#9226).
                  servers wanted =
                    Set.fromList
                      (fmap fst (filter (\(_, supply) -> admits supply wanted) held))
                  hallHolds = Claim.fillable (const 1) (fmap (Bifunctor.first servers) (Map.toList (Map.fromListWith (+) (fmap (\each -> (each, 1 :: Natural.Type.Natural)) wantedAt_))))
               in affordable (committed + life + spent)
                    -- A cheap necessary condition, and nothing more: Hall's own
                    -- clause over the whole demand set implies it, since a supply
                    -- serving nothing is still counted here.
                    && Natural.length supplies >= Natural.length wantedAt_
                    && hallHolds
            -- CR 118.3 asked of a RELAXATION first, which no board beats: each
            -- group takes whichever option serves the clause at hand best, with
            -- only CR 119.4's one life total and the contended objects' count
            -- (`within`) holding them together. `best` is that choice for one
            -- clause -- a knapsack over the life the options pay and the objects
            -- they claim -- and nothing when no choice at all clears both. A
            -- Springleaf Drum beside n Llanowar Elves is n mana under it, the
            -- Drum's tap taking one of the Elves.
            --
            -- A clause is a set of demands (`demandSets`): the cost and the mana
            -- abilities taken ask for no more of it than there is mana serving it.
            -- Two Blood Celebrants under K'rrik make a colored mana for 3 life, or
            -- for 1 and a black one, which the set of every color counts too.
            --
            -- CR 701.10f: a doubling makes no more of what the pool holds than
            -- `multiplying` times what its own cost leaves (`doublingFrom`), and
            -- each activation adds the most by coming before every one, or, where
            -- it costs more than it makes, after (`doubledly`).
            --
            -- The answer is what `picked` holds each board to: how many doublings
            -- it could take and still pay, none of them apart from some, and the
            -- sets no choice for the ones before them met.
            bounded =
              let better one other = if fst one >= fst other then one else other
                  start :: Map.Map (Natural.Type.Natural, Map.Map (Maybe ClaimAxis.ClaimAxis) Natural.Type.Natural, Bool, Natural.Type.Natural) (Integer, [Weighed])
                  start =
                    let held = takesOf claimed committedCounters
                     in if affordable (committed + life) && within held then Map.singleton (0, held, False, 0) (0, []) else Map.empty
                  best valuing counted =
                    let step sofar choices =
                          Map.fromListWith
                            better
                            ( do
                                ((spent, taken, nexts, doubledBy), (total, chosen)) <- Map.toList sofar
                                ((paid, takes, next, doublings), (value, option)) <- choices
                                let key@(_, more, _, _) = (spent + paid, Map.unionWith (+) taken takes, nexts || next, doubledBy + doublings)
                                Monad.guard (within more && not (nexts && next))
                                Monad.guard (affordable (committed + life + spent + paid))
                                pure (key, (total + value, option : chosen))
                            )
                        -- Of a group's options paying alike, the one worth most.
                        choicesOf group = Map.toList (Map.fromListWith better (fmap (\option -> ((weighedLife option, weighedTakes option, weighedNext option, weighedDoublings option), (valuing counted option, option))) group))
                     in Map.fromListWith better (fmap (\((_, _, _, doubledBy), reached) -> (doubledBy, reached)) (Map.toList (Foldable.foldl' step start (fmap choicesOf weighed))))
                  plainly = worth
                  -- What an option adds ahead of a doubling, the activations
                  -- costing more than they make left until after it: where which
                  -- those are is unsaid, no cost is counted.
                  doubledly counted option
                    | weighedDoublings option > 0 = supplied counted option
                    | otherwise = case weighedApart option of
                        Each [] -> max 0 (worth counted option)
                        Each each -> Foldable.sum (fmap (max 0 . worth counted) each)
                        Among ways
                          | Foldable.null ways -> supplied counted option
                          | Foldable.all ((>= 0) . worth counted) ways -> worth counted option
                          | Foldable.all ((<= 0) . worth counted) ways -> 0
                          | otherwise -> supplied counted option
                  -- Narrowed one set at a time, stopping at the first to
                  -- leave no count of doublings. Each count left carries the
                  -- choices that met the sets before, since one that meets the
                  -- next as well spares its knapsack.
                  narrowing allowed valuing standing_ counted narrow found =
                    let (_, floating, holds) = checked valuing standing_ counted
                        enough doubledBy total = holds doubledBy (floating + total)
                        meets doubledBy = Foldable.any (enough doubledBy . Foldable.sum . fmap (valuing counted))
                        reached = Map.filterWithKey (\doubledBy (total, _) -> allowed doubledBy && enough doubledBy total) (best valuing counted)
                        (next, telling) = case found of
                          Nothing -> (fmap (\(_, chosen) -> [chosen]) reached, [counted])
                          Just (seen, before)
                            | Foldable.and (Map.mapWithKey meets seen) -> (seen, before)
                            | otherwise -> (Map.intersectionWith (\others (_, chosen) -> chosen : others) seen reached, counted : before)
                     in if Map.null next then Nothing else narrow (Just (next, telling))
                  -- `boundChecks`' entry for one set.
                  checked valuing standing_ counted = let (floating, holds) = standing_ counted in (valuing counted, floating, holds)
                  multiplied counted = (servingIn counted pooled, \doubledBy total -> maybe False (asked counted <=) (doublingFrom counted doubledBy total))
                  -- The same at `n` doublings, each activation costing more
                  -- than it makes charged that much too, as it is even after
                  -- them all, so what the rest add is counted as multiplied.
                  lastly n counted option = multiplying ^ n * doubledly counted option + owing counted option
                  owing counted option
                    | weighedDoublings option > 0 = 0
                    | otherwise = case weighedApart option of
                        Each [] -> min 0 (worth counted option)
                        Each each -> Foldable.sum (fmap (min 0 . worth counted) each)
                        Among ways
                          | not (Foldable.null ways) && Foldable.all ((<= 0) . worth counted) ways -> worth counted option
                          | otherwise -> 0
                  unwound n counted = (multiplying ^ n * servingIn counted pooled - Foldable.sum (fmap (\k -> multiplying ^ k * cheapestOf counted) [1 .. n]), \_ total -> asked counted <= total)
                  over allowed valuing standing_ sets = do
                    (counts, telling) <- Foldable.foldr (narrowing allowed valuing standing_) id sets Nothing
                    pure MkBound {boundLife = life, boundDoublings = Just (Map.keysSet counts), boundChecks = fmap (checked valuing standing_) telling}
                  overDoubled = do
                    first <- Maybe.maybeToList (over (> 0) doubledly multiplied setsDoubled)
                    n <- foldMap Set.toList (boundDoublings first)
                    next <- Maybe.maybeToList (over (== n) (lastly n) (unwound n) setsDoubled)
                    pure next {boundChecks = boundChecks next <> boundChecks first}
               in Maybe.maybeToList (over (== 0) plainly multiplied setsPlainly) <> (if doubles then overDoubled else [])
            setsPlainly = setsOf spentPlainly
            setsDoubled = setsOf spentDoubled
            costKinds :: Map.Map (Whose, Demand) (Supply -> Bool)
            costKinds = Map.fromList (fmap (\demand -> ((Nothing, demand), \supply -> Set.member subject (supplyAdmits supply) && servesCost supply demand)) (ListUtils.nubOrd wanted_))
            setsOf spent = demandSets (Map.keysSet costKinds) (fmap (\takes -> Map.keysSet (Map.filter (Foldable.any takes) spent)) (Map.union costKinds eatenKinds))
            wantedTally :: Map.Map (Whose, Demand) Integer
            wantedTally = tally (fmap ((,) Nothing) wanted_)
            servingIn (_, serving) = toInteger . Foldable.length . filter (\supply -> Set.member supply serving)
            charge (set, _) tallied = Foldable.sum (Map.restrictKeys tallied set)
            asked counted = charge counted wantedTally
            supplied (_, serving) option = Foldable.sum (Map.restrictKeys (weighedSupplies option) serving)
            worth counted option = supplied counted option - charge counted (weighedDemands option)
            -- The least a doubling costs of a set.
            cheapestOf counted = case fmap (\option -> if weighedDoublings option > 1 then 0 else charge counted (weighedDemands option)) (filter ((> 0) . weighedDoublings) (Foldable.concat weighed)) of
              [] -> 0
              some -> Foldable.minimum some
            doublingFrom counted doubledBy total =
              let cheapest = cheapestOf counted
                  double left = if left < cheapest then Nothing else Just (multiplying * (left - cheapest))
               in Foldable.foldlM (\left () -> double left) total (List.genericReplicate doubledBy ())
            -- A board walked in its order rather than matched, because the yield
            -- of CR 701.10f's doubling is the pool the positions before it
            -- leave: each position's demands are served out of what the
            -- earlier ones put in the pool, every way that leaves a pool no
            -- other beats (`leastOf`), and then each doubling at that position adds what one unit
            -- of each type in the pool becomes. The cost's own demands are then
            -- a Hall check against what is left (`leaves`), every supply sitting
            -- before them.
            --
            -- A supply that could still be made as one of several types is
            -- settled first, since its doubled copy is of the type it became:
            -- to each type that is, or whose mana may be spent as, a type some
            -- demand on the board names, and to one other type of those a clause
            -- about one payment alone (`narrower`) lets pay alike. Settled by
            -- what it is made as rather than what it may be spent as (CR 609.4b),
            -- since only the first is what CR 701.10f copies: under Celestial Dawn a
            -- white mana's copy is white and spends as any colour, and never
            -- as the colorless a red copy would.
            --
            -- A conversion waits until after a doubling, where both the mana and
            -- its copy can still go into it, unless its source left before: then
            -- a mana is doubled as itself or as what that source made of it
            -- (`sooner`). Each mana in the pool carries what it could be turned
            -- into as it arrived (`arrive`), which no board of printed cards was
            -- found to tell from what it could be at the start.
            --
            -- This is one position of that walk: every pool the option leaves
            -- of the pools before it, `gone` having left once it resolves.
            poolsAfter :: Set.Set ManaType.ManaType -> Set.Set ObjectId.ObjectId -> ((ObjectId.ObjectId, Maybe ObjectId.ObjectId), SourceOption) -> Set.Set [Arrived] -> Set.Set [Arrived]
            poolsAfter named gone (key@(oid, _), option) pools =
              let serve before demand =
                    Set.fromList
                      ( do
                          pool <- Set.toList before
                          held <- leastOf (filter (Foldable.any (\form -> Set.member (nestedSubject oid) (supplyAdmits form) && servesFor key form demand) . formsIn) (ListUtils.nubOrd pool))
                          pure (List.delete held pool)
                      )
                  settle becoming supply =
                    let (naming, unnamed) = List.partition (\manaType -> not (Set.disjoint named (Set.insert manaType (spendableAs clauses (supplyTags supply) manaType)))) (Set.toList (supplyMade supply))
                        payingAs manaType = fmap (\each -> Set.intersection named (Set.insert manaType (spendableAs each (supplyTags supply) manaType))) narrower
                        other = ListUtils.nubOrdOn payingAs (List.sortOn (\y -> Map.notMember y becoming) unnamed)
                     in if Set.size (supplyMade supply) <= 1 || supplyUndecided supply then [supply] else fmap (madeAs supply) (naming <> other)
                  sooner held =
                    let later = formsOf gone (snd held)
                     in filter (\form -> Foldable.notElem form later) (formsIn held)
                  -- Mana alike is counted rather than named.
                  settling becoming (held@(_, supply), n) = boundedMultisets n (fmap (\way -> (way, n)) (ListUtils.nubOrd (Foldable.concatMap (settle becoming) (supply : sooner held))))
                  double pool becoming = do
                    settled <- Foldable.concat <$> traverse (settling becoming) (Map.toList (Map.fromListWith (+) (fmap (\held -> (held, 1)) pool)))
                    pure (fmap (arrive gone) (settled <> Foldable.concatMap (copiesOf becoming) settled))
               in Set.fromList
                    ( do
                        pool <- Set.toList (Foldable.foldl' serve pools (optionDemands option))
                        doubled <- Foldable.foldlM double pool (optionDoublings option)
                        pure (List.sort (doubled <> fmap (arrive gone) (optionSupplies option)))
                    )
            -- `narrower` is CR 609.4b's clauses about the cost, and about each
            -- mana ability's own: data/scenarios/mana's
            -- cr-609-4b-doubling-cube-doubles-tundra-s-blue-for-quicksilver-elemental.
            narrower = ListUtils.nubOrd (costClauses : fmap (clauses <>) (Map.elems activatingAt))
            -- Of the mana that could pay one demand, what no other of it is
            -- worth less than: the rest is better kept.
            leastOf helds = filter (\held -> not (Foldable.any (\other -> atMost other held && (other < held || not (atMost held other))) helds)) helds
            -- Whether one mana could do nothing the other couldn't, doubled or
            -- not. A conversion one could go into the other could too, and both
            -- come out the same.
            atMost (made_, supply) (made_', supply') =
              Set.isSubsetOf made_ (maybe id Set.insert (Map.lookup supply' productAt) made_')
                && ( supply == supply'
                       || worse supply supply'
                         && ( not doubles
                                || not (supplyUndecided supply || supplyUndecided supply')
                                  && Foldable.all (\made -> Foldable.any (\made' -> worse (madeAs supply made) (madeAs supply' made') && doublesWorse made made') (Set.toList (supplyMade supply'))) (Set.toList (supplyMade supply))
                            )
                   )
            worse supply supply' = supply == supply' || Foldable.and (zipWith Set.isSubsetOf (usesOf supply) (usesOf supply'))
            usesOf supply = Map.findWithDefault (usesFrom supply) supply uses
            uses = Map.fromSet usesFrom weighable
            usesFrom supply = [Map.keysSet (Map.filter ($ supply) numberedKinds), into supply]
            numberedKinds = Map.fromDistinctAscList (zip [0 :: Int ..] (Map.elems (Map.union costKinds eatenKinds)))
            doublesWorse made made' = made == made' || Foldable.all (\becoming -> copiesWorse made made' (Map.findWithDefault [] made becoming) (Map.findWithDefault [] made' becoming)) everyBecoming
            copiesWorse made made' copies copies' =
              Foldable.length copies <= Foldable.length copies'
                && Foldable.all (\copy -> supplyMade copy == Set.singleton made) copies
                && Foldable.all (\copy -> supplyMade copy == Set.singleton made') copies'
                && Foldable.and (zipWith worse copies copies')
            leaves pool =
              let hallHolds subset = Foldable.length (filter (\y -> Foldable.elem y subset) wanted_) <= Foldable.length (filter (Foldable.any (\form -> Set.member subject (supplyAdmits form) && Foldable.any (servesCost form) subset) . formsIn) pool)
               in Foldable.all hallHolds (List.subsequences (Set.toList (Set.fromList wanted_)))
            wanted_ = demands <> List.genericReplicate generic anyTypeDemand
            -- The boards the relaxation leaves, those doubling nothing first.
            boards = Foldable.concatMap boardsWithin (if searching then bounded else [MkBound {boundLife = life, boundDoublings = Nothing, boundChecks = []}])
         in Foldable.any (fitsSome False) boards || not (Set.null atRisk) && Foldable.any (fitsSome True) boards
      -- Two cheaper walks settle most costs, their orders being far the fewer:
      -- one with none of the sources at risk for what they take themselves ever
      -- taken, whose every payment is one here; and the relaxation (`loosely`).
      simply = if Set.null takersAtRisk then [] else payableSparing costResolutions False subject costClauses unspared pcs pid committed committedEnergy (Set.union reserved takersAtRisk) committedCounters claimed cost gs
      possibly = if Set.null takersAtRisk then costResolutions else payableSparing costResolutions True subject costClauses unspared pcs pid committed committedEnergy reserved committedCounters claimed cost gs
   in filter (\resolution -> Foldable.elem resolution simply || Foldable.elem resolution possibly && payable resolution) costResolutions

-- Whether some resolution of this cost pays life, which is the one thing
-- `spend`'s and `plan`'s budget gates: where none does, every budget answers
-- alike, so Parun.Engine.Cost.payManaWindowThen asks `lifeNeeded` (a sweep of
-- the board) only where this holds.
spendsLife :: ManaSpending.ManaSpending -> ManaCost.ManaCost -> Bool
spendsLife spending cost = Foldable.any (\(_, _, life) -> life > 0) (resolutions spending cost)

-- The least life any payable resolution of this cost costs, or Nothing when none
-- is payable. `resolutions` is sorted by life ascending and payableResolutions
-- keeps that order, so the head is the minimum.
--
-- This is the budget Parun.Engine.Cost.payMana pays under. A cast, an activation
-- (`announce`, CR 118.13a), a cost paid on resolution (CR 118.13b), a special
-- action (CR 118.13c), a combat toll (Parun.Engine.Cost.announceToll) and a mana
-- ability's own activation cost have all announced their Phyrexian symbols away
-- by now, so this answers 0 for every gameplay road; only a direct `payMana` from
-- Parun.ManaSpec makes it decide anything.
--
-- Nothing committed and nothing claimed, unlike the gates: this runs DURING the
-- payment, where the cost's components may already have been paid, so the whole
-- cost's claims would be partly spent ones. Refusing an unpayable cost is the
-- gates' job (Parun.Engine.Cost.canPay); all this picks is which resolution the
-- mana is spent under.
lifeNeeded :: PaymentSubject.PaymentSubject -> Capacity -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> ManaCost.ManaCost -> GameState.GameState -> Maybe Natural.Type.Natural
lifeNeeded subject capacity spending pid cost gs =
  let (pcs, off) = Projection.projectBoard gs
   in lifeNeededGiven subject capacity spending (Projection.controlGrants gs) pcs off pid cost gs

-- `lifeNeeded` over the grant list, board and off-battlefield map the caller
-- already took of this same `gs`.
lifeNeededGiven :: PaymentSubject.PaymentSubject -> Capacity -> ManaSpending.ManaSpending -> [Projection.ControlGrant] -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ManaCost.ManaCost -> GameState.GameState -> Maybe Natural.Type.Natural
lifeNeededGiven subject capacity spending grants pcs off pid cost gs =
  let sources = supplySourcesGiven capacity grants pcs off pid gs
   in case payableResolutionsGiven subject spending (costClausesFor spending (sourceClauses sources) pid subject gs) sources pcs pid 0 0 [] [] cost gs of
        (_, _, life) : _ -> Just life
        [] -> Nothing
