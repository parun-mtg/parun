{-# LANGUAGE Safe #-}

-- CR 106.3 / 106.7: the mana an object's abilities would produce, and so the
-- types it could produce. Below Parun.Engine.Target, whose slots ask it; what
-- the supply and the payment make of the options is Parun.Engine.Mana's.
module Parun.Engine.Production where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Lazy as Map.Lazy
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Monoid as Monoid
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.AbilityZone as AbilityZone
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.BoundSlots as BoundSlots
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Event.Binding as Event.Binding
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Foresight as Foresight
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.InstructionLimit as InstructionLimit
import qualified Parun.Engine.Keyword as Keyword.Engine
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.ManaCount as ManaCount
import qualified Parun.Engine.ManaFilter as ManaFilter
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.QuantitySlot as QuantitySlot
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.Subtype as Subtype.Engine
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorAmong as ColorAmong
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostSymbols as CostSymbols
import qualified Parun.Types.CouldProduce as CouldProduce
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.HybridPhyrexian as HybridPhyrexian
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaAmong as ManaAmong
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaCostOf as ManaCostOf
import qualified Parun.Types.ManaOption as ManaOption
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaRewrite as ManaRewrite
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Modal as Modal.Type
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Noted as Noted
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SpendTrigger as SpendTrigger
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TappedForMana as TappedForMana
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.WhenSpent as WhenSpent
import qualified Parun.Types.Zone as Zone

-- CR 105.4: a player asked to choose a color must choose one of the five;
-- multicolored and colorless are not colors. So an any-colour producer offers
-- exactly five options and never {C} -- which is also why AnyColor cannot be
-- spelled as "every ManaType".
--
-- Written out (`colors`) rather than derived from a Bounded Color: the five are
-- CR 105.1's closed enumeration.
--
-- CR 106.11 is a rewrite and this is where it happens: an effect that would add
-- mana represented by a snow mana symbol adds colorless mana instead, one per
-- symbol. ONE option and not a choice, so nothing here prompts -- and no snow
-- tag, because CR 107.4h reads the SOURCE (productionTagsGiven) and never the
-- symbol the effect was written with.
--
-- CR 607.2d's linked pair is resolved by reading ObjectChoices.colors off the
-- SOURCE, which is why this takes one: an ability referring to "the chosen
-- color" means the colour its own object was told to choose. One option, so it
-- offers no choice; none at all when nothing has been chosen, which for
-- Coldsteel Heart cannot happen on a permanent that entered (CR 614.1c) and is
-- not a colour for the engine to invent when it does. The choice is read under
-- `acquisition`, the one its writer used (CR 607.5), and off the source's last
-- known information once it has left (CR 608.2h): Radiant Lotus chooses as its
-- ability resolves (CR 608.2d), having sacrificed itself to pay for it.
--
-- CR 607.2e's noted mana is a SETTLED production of more than one unit: Ice
-- Cauldron adds the run its linked ability noted for it (GameState.notes),
-- types mixed, and none where nothing is noted.
--
-- CR 106.7's "could produce" asks manaTypesOf of every permanent the filter
-- matches, from `you`'s seat with `bound`'s slots framed, and offers the types
-- its mana filter admits: Squandered Resources' filter names the land its cost
-- sacrificed, read off its last known information (CR 608.2h). The permanent
-- asked keeps its own controller's "you", nobody activating its ability: the
-- scenario
-- cr-109-5-exotic-orchard-under-piracy-reads-each-land-s-own-controller. The
-- answers are askedOn's.
--
-- CR 701.10f's doubling settles a run of one type per unit the counted pool
-- holds.
--
-- Mana Flare's "any type that land produced" reads the types off the tap that
-- fired the ability, the slot in `bound` naming the permanent: nothing on the
-- board answers for them (Parun.Types.TappedForMana). CR 605.4a applies the
-- ability right after that tap, so its latest tap is the one. Without the slot
-- (an activated ability) no type is defined, and CR 106.5 adds none. Each unit
-- is its own choice: Sasaya's Essence's ruling (2005-06-01) lets a Mossfire
-- Valley's {R}{G} be answered by any combination of {R} and {G}.
--
-- Command Tower's colour identity is `you`'s commanders' (CR
-- 702.124c), and with no commander or an empty identity no colour is defined:
-- CR 903.4f, and CR 106.5 again adds none, not {C}.
--
-- Cryptic Spires' circled colours are the SOURCE's projected ones (CR 207.5,
-- 613.1): a copy has the original's (CR 707.2), and an object that only gained
-- the ability has none, so CR 106.5 adds nothing.
--
-- Bloom Tender's "for each color among" SETTLES one mana of every colour the
-- matched objects have between them (CR 105.2), read off the board as the
-- ability resolves (CR 608.2h): the colours are determined, so nothing is
-- asked, and a colourless board adds none (CR 105.2c). Pit of Offerings' "any
-- of the exiled cards' colors" asks CR 105.4's choice among the same colours
-- instead. Every zone is read, the filter confining it: Pit's pile is in
-- exile (CR 607.2a).
--
-- Elemental Resonance's "mana equal to enchanted permanent's mana cost" reads
-- the PROJECTED cost (CR 707.2), each symbol rewritten by symbolAdds: settled
-- where no symbol is hybrid, else CR 106.8's half asked per hybrid symbol.
-- Charmed Pendant's "for each colored mana symbol" reads the colored symbols
-- only (coloredAdds), a color asked per hybrid one.
--
-- `you` is the ability's controller (CR 109.5): the player who activated it (CR
-- 113.8), or Nothing for the source's controller (youOf).
produced :: Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Acquisition.Acquisition -> ObjectId.ObjectId -> GameState.GameState -> ManaProduction.ManaProduction -> Produced
produced you bound acquisition oid gs = producedAsking you bound (askedOn gs) acquisition oid gs

-- The same, `asked` being askedOn of `gs`, which a sweep solves once.
producedAsking :: Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Asked -> Acquisition.Acquisition -> ObjectId.ObjectId -> GameState.GameState -> ManaProduction.ManaProduction -> Produced
producedAsking you bound asked acquisition oid gs production =
  let controller = youOf you oid gs
      viewOf = Projection.viewWithLastKnownAnywhere gs
      framed = Projection.framedBySlots gs bound (Projection.sourceContext gs controller oid)
      named =
        Set.fromList
          ( do
              Recipient.ToObject other <- foldMap Set.toList bound
              pure other
          )
      among = amongSpread ColorSpread.OneColor
      amongSpread spread types = case types of
        first : second : more -> Offers spread (first :| (second : more))
        settled -> Settles settled
   in case production of
        ManaProduction.OfType manaType -> Settles [manaType]
        ManaProduction.OneOf amongTypes -> amongSpread (ManaAmong.spread amongTypes) (Set.toList (ManaAmong.types amongTypes))
        ManaProduction.AnyColor spread ->
          Offers spread colors
        ManaProduction.Chosen ->
          among (fmap ManaType.Colored (Set.toList (Maybe.fromMaybe Set.empty (Game.choiceWithLastKnown Chosen.Colors acquisition oid gs))))
        ManaProduction.SnowSymbol -> Settles [ManaType.Colorless]
        ManaProduction.Noted spread ->
          let run = case Game.noteUnder acquisition oid gs of Just (Noted.NotedMana noted) -> Foldable.toList noted; _ -> []
           in -- docs/decisions/which-type-jeweled-amulet-adds-after-a-payment-of-several-types.md
              -- A type noted twice is offered twice; manaOptionsReading and
              -- Cost.tapForManaWith each collapse alike options, so a run of
              -- one type asks nothing, proved by the scenario
              -- cr-607-2e-jeweled-amulet-taxed-by-suppression-field-paid-in-one-type-adds-it-unasked.
              maybe (Settles run) (\x -> amongSpread x run) spread
        ManaProduction.CouldProduce could ->
          let types = Set.filter (ManaFilter.matchesType (CouldProduce.types could)) (foldMap (askedAnswer asked) (askedBy you bound asked oid gs could))
           in among (Set.toList types)
        ManaProduction.Pooled counted ->
          let context = Projection.sourceContext gs controller oid
           in Settles (foldMap (fmap ManaUnit.manaType) (ManaCount.units viewOf context gs counted))
        ManaProduction.ProducedByTapped ->
          amongSpread
            ColorSpread.AnyCombination
            ( do
                Recipient.ToObject tapped <- foldMap Set.toList (Map.lookup Binding.manaSource bound)
                Set.toList (latestTapProduced tapped gs)
            )
        ManaProduction.InCommanderIdentity ->
          among (foldMap (fmap ManaType.Colored . Set.toList) (controller >>= (\x -> Commander.commanderColorIdentity x gs)))
        ManaProduction.Circled -> among (fmap ManaType.Colored (Set.toList (PC.circled (Projection.project oid gs))))
        ManaProduction.DraftNoted card ->
          let noted = maybe Seq.empty (Map.findWithDefault Seq.empty card . Player.draftNotes) (controller >>= (\x -> Map.lookup x (GameState.players gs)))
           in among
                ( fmap
                    ManaType.Colored
                    ( Set.toList
                        ( Set.fromList
                            ( do
                                DraftNote.Color color <- Foldable.toList noted
                                pure color
                            )
                        )
                    )
                )
        -- Framed by the slots, so Omnath, Locus of All's "its colors" reads the card
        -- its own look bound; its reveal scenario in data/scenarios proves it.
        ManaProduction.ColorAmong (ColorAmong.MkColorAmong matching spread) ->
          let colorsOf other = maybe Set.empty (\view -> if Filter.matches framed view matching then Filter.colors view else Set.empty) (viewOf other)
              found = fmap ManaType.Colored (Set.toList (foldMap colorsOf (Map.keysSet (GameState.objects gs))))
           in maybe (Settles found) (\x -> amongSpread x found) spread
        -- An object a slot names is read off CR 608.2h's last known information
        -- once gone, Charmed Pendant's milled card exiled in response.
        ManaProduction.ManaCostOf (ManaCostOf.MkManaCostOf matching reading) ->
          let costOf other = foldMap (\view -> if Filter.matches framed view matching then foldMap ManaCost.unwrap (Filter.manaCost view) else []) (viewOf other)
              adds symbol = case reading of
                CostSymbols.EverySymbol -> Just (symbolAdds symbol)
                CostSymbols.ColoredSymbols -> coloredAdds symbol
              symbols = Foldable.concatMap (Maybe.mapMaybe (\symbol -> fmap ((,) symbol) (adds symbol)) . costOf) (Set.toList (Set.union named (Map.keysSet (GameState.objects gs))))
           in if Foldable.all (Foldable.null . NonEmpty.tail . snd) symbols then Settles (Foldable.concatMap (snd . NonEmpty.head . snd) symbols) else PerSymbol symbols

-- What CR 106.7's question reads of one board, solved once for everyone asking
-- it there (askedOn).
data Asked = MkAsked
  { -- Any object as a filter sees it.
    askedView :: Count.ViewOf,
    -- The types of mana a permanent could produce.
    askedAnswer :: ObjectId.ObjectId -> Set.Set ManaType.ManaType
  }

-- CR 106.7: the permanents a "could produce" of an ability of `oid` asks about:
-- those of the battlefield its filter matches, and the departed ones it names by
-- slot (CR 608.2h), Squandered Resources' sacrificed land.
--
-- `oid` itself is among them where the filter matches it
-- (docs/decisions/whether-a-permanent-is-asked-what-it-could-itself-produce.md).
-- Its own answer is read from its controller's seat, whoever activated the
-- ability (Piracy): the scenario
-- cr-109-5-exotic-orchard-under-piracy-reads-the-orchard-itself. For its
-- controller, the asking ability's part of it is the answer being worked out,
-- which adds nothing (askedOn), and its other mana abilities add theirs.
askedBy :: Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> Asked -> ObjectId.ObjectId -> GameState.GameState -> CouldProduce.CouldProduce -> Set.Set ObjectId.ObjectId
askedBy you bound asked oid gs could =
  let seat = youOf you oid gs
      framed = Projection.framedBySlots gs bound (Projection.sourceContext gs seat oid)
      departed =
        Set.fromList
          ( do
              slot <- Set.toList (BoundSlots.boundSlots (CouldProduce.among could))
              Recipient.ToObject other <- foldMap Set.toList (Map.lookup slot bound)
              Monad.guard (Maybe.isJust (Game.lastKnownOf other gs))
              pure other
          )
      matches other = maybe False (\seen -> Filter.matches framed seen (CouldProduce.among could)) (askedView asked other)
   in Set.filter matches (Set.union (GameState.battlefield gs) departed)

-- CR 106.7 over a whole board: what each permanent of `gs` could produce. The
-- ones that ask others (Exotic Orchard) are solved together, from none of them
-- producing anything up to the first answers that agree with each other, which
-- is Exotic Orchard's ruling (2009-02-01): two Orchards alone produce no mana,
-- and a Forest beside either makes both produce {G}. An answer a replacement
-- retypes counts too: the scenario
-- cr-106-7-exotic-orchard-pays-blue-a-deep-water-orchard-could-make-of-its-own-answer
-- proves it.
--
-- Everything here is lazy, so a board nobody asks about costs nothing and one
-- with no such permanent among those asked is never swept for them.
askedOn :: GameState.GameState -> Asked
askedOn gs =
  let cands = Projection.gather gs
      forObject = Projection.projectFrom cands
      pcs = Map.Lazy.fromSet (\oid -> forObject oid gs) (GameState.battlefield gs)
      seen = Count.orLastKnown (Projection.fullViewGiven pcs (Projection.controlGrants gs) gs) gs
      views = Map.Lazy.fromSet seen (GameState.battlefield gs)
      viewOf oid = Map.findWithDefault (seen oid) oid views
      rewritesOf = Replacement.manaRewrites gs Nothing
      measured lookedUp oid = Set.fromList (manaTypesReading (MkReadings rewritesOf (MkAsked viewOf lookedUp)) pcs oid gs)
      asksOf oid =
        Set.unions
          ( do
              ((_, _, _, clauses), _) <- producingRoutesOfGiven Nothing Hypothetically (sourceProjection pcs oid gs) oid gs
              (_, additions) <- clauses
              (foreseen, addition) <- additions
              ManaProduction.CouldProduce could <- [Foresight.beforeTapped (ManaAddition.production addition)]
              pure (askedBy Nothing (Foresight.named foreseen) (MkAsked viewOf answerOf) oid gs could)
          )
      asks = Map.Lazy.fromSet asksOf (GameState.battlefield gs)
      asking = Map.filter (not . Set.null) asks
      -- One nobody asks about is left to `answers`, a mana rock say.
      mutual = Map.restrictKeys asking (Set.unions (Map.elems asking))
      -- `stale` is the ones asking about a permanent whose answer has grown
      -- since they were last measured. Answers only grow, and there are six
      -- types, so this ends.
      solve found stale
        | Set.null stale = found
        | otherwise =
            let reading oid = Map.findWithDefault (answerOf oid) oid found
                grown = Map.filterWithKey (\oid types -> not (Set.isSubsetOf types (reading oid))) (Map.fromSet (measured reading) stale)
             in solve (Map.unionWith Set.union found grown) (Map.keysSet (Map.filter (not . Set.disjoint (Map.keysSet grown)) mutual))
      solved = solve (Set.empty <$ mutual) (Map.keysSet mutual)
      answers = Map.Lazy.fromSet (\oid -> if Foldable.all Set.null (Map.lookup oid asks) then measured answerOf oid else Map.findWithDefault (measured answerOf oid) oid solved) (GameState.battlefield gs)
      answerOf oid = Map.findWithDefault (measured answerOf oid) oid answers
   in MkAsked viewOf answerOf

-- What a permanent's mana is asked for.
data Asking
  = -- | What it could produce (CR 106.7).
    Hypothetically
  | -- | What an activation of it would add (CR 605.3b).
    Activating
  | -- | What an instruction of a resolving mana ability adds, its "if" already
    -- judged and those before it followed (CR 608.2c).
    Resolving
  deriving (Eq, Show)

-- What a sweep over the sources of one board gathers of it once: its
-- replacements of mana (Replacement.manaRewrites) for one activator, and what
-- its permanents could produce.
data Readings = MkReadings
  { readRewrites :: ObjectId.ObjectId -> Bool -> [ManaUnit.ManaUnit] -> [ManaRewrite.ManaRewrite],
    readAsked :: Asked
  }

readingsOf :: GameState.GameState -> Maybe PlayerId.PlayerId -> Readings
readingsOf gs activator = MkReadings (Replacement.manaRewrites gs activator) (askedOn gs)

-- CR 109.5: the "you" of a mana ability of `oid` -- the player `activator`
-- names, who activated it (CR 109.4a, 113.8), else the permanent's controller,
-- its last once it has left (CR 608.2h). Piracy is what sets the two apart.
youOf :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Maybe PlayerId.PlayerId
youOf activator oid gs = activator Applicative.<|> maybe (Projection.controllerOf oid gs) (Just . LastKnown.controller) (Game.lastKnownOf oid gs)

-- CR 106.12a: the types of mana a permanent's latest tap for mana produced.
latestTapProduced :: ObjectId.ObjectId -> GameState.GameState -> Set.Set ManaType.ManaType
latestTapProduced oid =
  let newest older logged = case LoggedEvent.event logged of
        GameEvent.TappedForMana tapped | TappedForMana.permanent tapped == oid -> TappedForMana.mana tapped
        _ -> older
   in Foldable.foldl' newest Set.empty . Turn.eventsThisTurn

-- CR 106.3: what one AddMana instruction's production comes to on a board --
-- a settled run of mana, possibly empty (CR 106.5's undefined type adds none),
-- or CR 105.4's choice among two or more types, made once for the instruction
-- or once per unit as the spread says (`choicesOf`).
data Produced
  = Settles [ManaType.ManaType]
  | Offers ColorSpread.ColorSpread (NonEmpty.NonEmpty ManaType.ManaType)
  | -- | CR 106.8: a run of symbols, each beside its halves (symbolAdds), one
    -- asked per hybrid symbol and per unit of the count.
    PerSymbol [(ManaSymbol.ManaSymbol, NonEmpty.NonEmpty (ManaSymbol.ManaSymbol, [ManaType.ManaType]))]
  deriving (Eq, Show)

-- Whether two answers ask the same choice, so their runs pair up one to one:
-- any two settled runs, or offers of one spread among the same types.
sameShape :: Produced -> Produced -> Bool
sameShape left right = case (left, right) of
  (Settles _, Settles _) -> True
  (Offers leftSpread leftTypes, Offers rightSpread rightTypes) -> leftSpread == rightSpread && leftTypes == rightTypes
  (PerSymbol leftSymbols, PerSymbol rightSymbols) -> leftSymbols == rightSymbols
  _ -> False

-- CR 106.8: every run a PerSymbol production adds `howMany` times over, a half
-- per hybrid symbol each time; deduplicated as choicesOf is, the order a pool
-- never keeps left out.
symbolRuns :: Int -> [(ManaSymbol.ManaSymbol, NonEmpty.NonEmpty (ManaSymbol.ManaSymbol, [ManaType.ManaType]))] -> [[ManaType.ManaType]]
symbolRuns howMany symbols =
  ListUtils.nubOrd (fmap (List.sort . Foldable.concat) (Monad.replicateM howMany (fmap Foldable.concat (traverse (fmap snd . NonEmpty.toList . snd) symbols))))

-- CR 105.4: every way `howMany` units of an offer can be chosen. One
-- colour repeats a single pick; any combination is each multiset of picks, the
-- order a pool never keeps (Parun.Types.Mana) left out, so Wizard's Rockets'
-- X of 3 is 35 choices and not 125. Different colours is each subset of a
-- type per run (colorRuns), so Firemind Vessel's two are ten choices
-- (Parun.ManaSpec's Firemind Vessel case); a shorter last run is each
-- assignment instead, the order a pool never keeps again left out.
choicesOf :: Int -> ColorSpread.ColorSpread -> NonEmpty.NonEmpty ManaType.ManaType -> [[ManaType.ManaType]]
choicesOf howMany spread offered =
  let assigned runs types = case runs of
        [] -> [[]]
        run : rest -> do
          (picked, left) <- picks types
          others <- assigned rest left
          pure (replicate run picked <> others)
      picks types = do
        (before, picked : after) <- zip (List.inits types) (List.tails types)
        pure (picked, before <> after)
      subsets n types
        | n <= 0 = [[]]
        | otherwise = case types of
            [] -> []
            first : rest -> fmap (first :) (subsets (n - 1) rest) <> subsets n rest
      multisets n types
        | n <= 0 = [[]]
        | otherwise = case types of
            [] -> []
            first : rest -> fmap (first :) (multisets (n - 1) types) <> multisets n rest
   in case spread of
        ColorSpread.OneColor -> fmap (replicate howMany) (NonEmpty.toList offered)
        ColorSpread.AnyCombination -> multisets howMany (NonEmpty.toList offered)
        ColorSpread.DifferentColors perColor -> case colorRuns perColor howMany of
          runs@(run : rest) | Foldable.all (== run) rest -> fmap (Foldable.concatMap (replicate run)) (subsets (Foldable.length runs) (NonEmpty.toList offered))
          runs -> ListUtils.nubOrd (fmap List.sort (assigned runs (NonEmpty.toList offered)))

-- CR 105.4: the runs of one colour each "of different colors" splits
-- `howMany` units into, `perColor` long but the last, which takes what is left.
--
-- Implementation-defined: a run length of zero reads as one.
colorRuns :: Natural.Type.Natural -> Int -> [Int]
colorRuns perColor howMany
  | howMany <= 0 = []
  | otherwise = let run = max 1 (Natural.toIntSaturating perColor) in min run howMany : colorRuns perColor (howMany - run)

-- Every ROUTE by which this object could be activated for mana, as the mana ONE
-- activation of it adds: its intrinsic subtype mana (CR 305.6), one route per
-- basic land type, PLUS one route per MODE (CR 700.2) of every projected
-- activated ability that is a mana ability (CR 605.1a), resolved inline at
-- payment and never on the stack (CR 605.3b).
--
-- CR 106.12 narrows "tap for mana" to a mana ability that includes {T} in its
-- activation cost, and this function does not filter on that, deliberately: a
-- route is every way the object could be activated for mana, {T} or not. The
-- narrowing is applied where the tap rules are, by the Capacity reading each
-- route's own cost (manaSourcesGiven).
--
-- The nesting is the whole point. The OUTER list is the options -- which ability
-- of this permanent, and which of its modes -- and each carries the COST CR
-- 602.2b makes that option's activation pay, together with the ability's printed
-- "activate only ..." rider (CR 602.5): CR 605.3b gives a mana ability no stack
-- window to be gated in, so the rider has to travel with the route to the
-- Capacity, which is where both of CR 605.3a's windows ask. CR 305.6's intrinsic
-- ability is printed on no card and so carries none. The INNER list is that one
-- activation's YIELD, its AddMana effects in printed order (CR 608.2c). Sol
-- Ring's "{T}: Add {C}{C}" is one option adding two mana; an Urborg'd Mountain
-- is two options of one mana each.
--
-- Both halves read through the projection, so Humility (layer 6) strips a
-- creature's printed mana ability AND CR 305.6's intrinsic one -- the second
-- through Parun.Engine.Subtype.intrinsicManaOf, the reader
-- Filter.HasActivatedAbility shares, so the atom and the route cannot disagree
-- about whether the ability is there. CR 305.7 at layer 4 is what swaps a Blood
-- Moon'd Reliquary Tower's printed "{T}: Add {C}" for the Mountain's {R} rather
-- than adding to it, and reaches the intrinsic route by rewriting the subtypes
-- it is minted from.
--
-- The route asks for the LAND card type as well as the basic land type, rule
-- 305.6 giving the ability to "an object with the land card type and a basic
-- land type". A REGRESSION FENCE rather than a proved behaviour: the pool's
-- Modification.CardType Replace writers are Song of the Dryads, which sets Land,
-- Gliding Licid, which sets Enchantment on a creature holding no basic land
-- type, and Kenrith's Transformation, which sets Creature and so strips any
-- basic land type with the Land card type (CR 205.1a), so no board can tell the
-- conjunct from its absence.
--
-- One route per SELECTION (Modal.selectionClauses), not per mode: CR 700.2's
-- selection is what a player actually makes, so a choose-two ability's route is
-- the CONCATENATION of a legal pair of modes' yields and its options are the
-- pairs. For "choose exactly one", which is every printed mana ability, that is
-- one route per mode. A mode adding no mana contributes an empty route, which
-- the supply model ignores.
--
-- Takes the source's projection (sourceProjection), because every caller asks
-- this of every source a player controls, and each of the two projection reads
-- here was a fresh gather per source (#200); pricedOptionsReading shares it
-- with the units' stamps.
--
-- The FOURTH element is the selection's clauses in printed order, each with the
-- mana it OFFERS: a clause whose printed "if" (Clause.condition) fails on this
-- board offers none (CR 608.2c), read from the activator's seat (youOf) as
-- a count is. Parun.ManaSpec's Synthetic Confluence
-- Obelisk group, one ability with two independent gates, is what proves it.
-- Every clause is carried, offering or not, because the cost can flip the
-- "if" and Parun.Engine.Cost.tapForManaWith decides it again once the cost is
-- paid; CR 405.6c's other effects are run from there. The mana is split off by
-- the classification the rest of the mana path runs on
-- (ManaAbility.manaProduced), so the rules core stays off effect identity.
--
-- A clause's CR 118.12 cost (Rhystic Cave's "unless any player pays {1}") is
-- OFFERED here as if nobody will pay and asked in Parun.Engine.Cost.tapForManaWith
-- after the cost, like the "if". The offer never overstates a payment: that
-- card's "Activate only as an instant" keeps it out of every payment window
-- (Cost.midPayment), so its mana is only ever floated at priority.
--
-- A clause's printed "may", "if you do" and "or" are not read by the payment:
-- MTGJSON's dump of 2026-08-23 has no mana ability printing one on a clause (mana-ability
-- lines matching "may", "If you do" or "unless"; Rhystic Cave's "unless" is the
-- one hit, above). Thomil, the Destroyer's "You may sacrifice a creature. If
-- you do, add {B}{B}{B}" is a loyalty ability and so no mana ability (CR 605.1a).
--
-- The THIRD element is the ability itself, which CR 602.5b's counted rider needs
-- and no other clause of a route can stand in for -- Parun.Types.ManaOption
-- carries it onward for the same reason. Nothing for CR 305.6's intrinsic route,
-- which is printed on no card and whose one clause is minted here.
manaRoutesOfGiven :: Maybe PlayerId.PlayerId -> PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [(Cost.Cost Keyword.Keyword, [ActivationRestriction.ActivationRestriction], Maybe (ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)), [(Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card), [ManaAddition.ManaAddition])])]
manaRoutesOfGiven activator pc oid gs =
  fmap
    (\((cost, restrictions, ability, clauses), _) -> (cost, restrictions, ability, fmap (fmap (fmap snd)) clauses))
    (producingRoutesOfGiven activator Activating pc oid gs)

-- The same routes, or, for CR 106.7's "an ability of that permanent"
-- (Hypothetically), those of every ability that would add mana as it resolves:
-- an activated ability that is no mana ability and a triggered one beside them
-- (Obsidian Charmaw's ruling, 2021-06-18: "if one of that land's abilities
-- resolved"). A triggered ability's route costs nothing and names no activated
-- ability, and one whose intervening "if" fails now would do nothing (CR 603.4),
-- as would one whose "only once each turn" is spent (CR 603.2h).
--
-- Each addition is beside how things stand as it is reached, an ability having a
-- route per way its own earlier instructions could go (Foresight.foresee):
-- Empowered Autogenerator's activation counts the counter it puts on first. One
-- `Resolving` has followed them.
--
-- Each beside its ability's target slots, none for a mana ability (CR 605.1a).
producingRoutesOfGiven :: Maybe PlayerId.PlayerId -> Asking -> PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [((Cost.Cost Keyword.Keyword, [ActivationRestriction.ActivationRestriction], Maybe (ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)), [(Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card), [(Foresight.Foreseen, ManaAddition.ManaAddition)])]), Map.Map SlotName.SlotName TargetSlot.TargetSlot)]
producingRoutesOfGiven activator asking pc oid gs =
  let everyAbility = asking == Hypothetically
      -- CR 113.6 / 113.6m: only the routes functioning in the object's zone,
      -- as Parun.Engine.Activatable.abilitiesForGiven reads it: Jack-o'-Lantern
      -- in a graveyard offers its "Exile this card from your graveyard" and an
      -- Ashnod's Altar there nothing, which data/scenarios'
      -- ashnod-s-altar-in-a-graveyard-offers-no-mana proves. CR 305.6's
      -- intrinsic route states no zone either; that gate is a fence, {T} being
      -- unpayable off the battlefield. An id that has ceased keeps every route.
      home = Vanguard.homeZoneOf oid gs
      functionsHere ability = maybe True (\zone -> AbilityZone.functionsIn home (PC.delayedAbilities pc) zone ability) zoneNow
      zoneNow = fmap Object.zone (Game.lookupObject oid gs)
      fromSubtypes =
        fmap
          (\manaType -> ((Mint.intrinsicManaCost, [], Nothing, [(Mint.intrinsicManaClause manaType, [(Foresight.begin gs, Mint.intrinsicManaAddition manaType)])]), Map.empty))
          (if maybe True (== home) zoneNow then Subtype.Engine.intrinsicManaOf pc else [])
      you = youOf activator oid gs
      context = Projection.sourceContext gs you oid
      holds = maybe True (Condition.holds (Projection.fullView gs) context gs oid)
      holdsOn board = maybe True (Condition.holds (Projection.fullView board) (Projection.sourceContext board you oid) board oid)
      -- CR 106.7's "if the ability were to resolve at that time": a clause's "if"
      -- is asked as the ability resolves, so a count of its resolutions this turn
      -- counts this one (Omnath, Locus of Creation, Soulbright Flamekin). A test
      -- of what triggered it is taken as met (Molten-Core Maestro's spell, Koth
      -- the Geomancer's land), as is one of a library's top card (Omnath, Locus
      -- of All).
      -- docs/decisions/what-a-land-could-produce-by-a-spell-nobody-cast.md
      -- docs/decisions/what-a-land-could-produce-by-a-librarys-top-card.md
      holdsResolving event source foreseen
        | everyAbility = case you of
            Just controller ->
              let (abilityId, board) = resolvingNow controller source (Foresight.board foreseen)
                  slots = Map.union (Map.fromList [(Binding.triggerSource, Set.singleton (Recipient.ToObject oid)), (Binding.thisAbility, Set.singleton (Recipient.ToObject abilityId))]) (Foresight.named foreseen)
               in maybe True (Condition.holds (Projection.fullView (Foresight.board foreseen)) (Projection.framedBySlots board slots (Projection.sourceContext board you oid)) board oid . Condition.assumingMet (Set.union (foldMap Event.Binding.eventBindingSlots event) (Foresight.unseen foreseen)))
            Nothing -> holds
        | otherwise = maybe holds (const (holdsOn (Foresight.board foreseen))) (Foresight.settling foreseen)
      activatedSource ability =
        Source.OfAbility
          ActivatedAbilitySource.MkActivatedAbilitySource
            { ActivatedAbilitySource.source = oid,
              ActivatedAbilitySource.ability = ability,
              ActivatedAbilitySource.delayed = Projection.delayedSnapshotOf oid gs,
              ActivatedAbilitySource.acquisition = Game.acquisitionFor (ActivatedAbility.name ability) oid gs
            }
      triggeredSource ability =
        TriggeredAbilitySource.MkTriggeredAbilitySource
          { TriggeredAbilitySource.source = oid,
            TriggeredAbilitySource.ability = ability,
            TriggeredAbilitySource.createdAt = Nothing,
            TriggeredAbilitySource.delayed = Projection.delayedSnapshotOf oid gs,
            TriggeredAbilitySource.acquisition = Game.acquisitionFor (TriggeredAbility.name ability) oid gs,
            TriggeredAbilitySource.printed = Projection.unrewrittenTriggeredAbility oid gs ability
          }
      spent ability = Foldable.any (InstructionLimit.instructionSpent gs . snd) (you >>= \x -> InstructionLimit.instructionRecord x (triggeredSource ability))
      -- CR 106.7 ignores what activating costs, not what CR 118.12 has the
      -- resolution pay: with no other creature Fire Lord Ozai adds nothing.
      -- docs/decisions/what-a-land-could-produce-by-its-own-resolutions-choices.md
      gateOpens clause = not everyAbility || Foldable.all (gatePayable context oid gs) (Clause.payGate clause)
      opens event source foreseen clause = holdsResolving event source foreseen (Clause.condition clause) && gateOpens clause
      -- An addition that names no ability reads its choices as additionRuns does.
      offered cost targets event source name clauses
        | everyAbility = Foresight.foresee (Foresight.beginnings cost targets event you oid gs clauses) (opens event source) you (Game.acquisitionFor name oid gs) oid clauses
        | asking == Activating && settledFirst clauses = Foresight.foresee [now] (opens event source) you (Game.acquisitionFor name oid gs) oid clauses
        | otherwise = [fmap (\clause -> (clause, if asking == Resolving || opens event source now clause then fmap ((,) now) (Maybe.mapMaybe ManaAbility.manaProduced (Foldable.toList (Clause.effects clause))) else [])) clauses]
      now = Foresight.begin gs
      slotsOf = foldMap Mode.targetSlots . Modal.Type.modes
      selectionRoutes ability =
        fmap
          (\clauses -> ((ActivatedAbility.cost ability, Keyword.Engine.restrictionsOf ability, Just ability, clauses), slotsOf (ActivatedAbility.modal ability)))
          (Foldable.concatMap (offered (ActivatedAbility.cost ability) (slotsOf (ActivatedAbility.modal ability)) Nothing (activatedSource ability) (ActivatedAbility.name ability)) (Modal.selectionClauses (ActivatedAbility.modal ability)))
      addsMana = Foldable.any (Maybe.isJust . ManaAbility.manaProduced) . Modal.allEffects
      asked ability = if everyAbility then addsMana (ActivatedAbility.modal ability) else ManaAbility.isManaAbility ability
      fromAbilities = Foldable.concatMap selectionRoutes (filter (\ability -> asked ability && functionsHere ability) (Projection.abilitiesFromCharacteristics (Projection.fullView gs) pc oid gs))
      free = Cost.MkCost Nothing []
      triggerRoutes ability =
        fmap
          (\clauses -> ((free, [], Nothing, clauses), slotsOf (TriggeredAbility.modal ability)))
          (Foldable.concatMap (offered free (slotsOf (TriggeredAbility.modal ability)) (Just (TriggeredAbility.condition ability)) (Source.OfTrigger (triggeredSource ability)) Nothing) (Modal.selectionClauses (TriggeredAbility.modal ability)))
      fromTriggers =
        if everyAbility
          then Foldable.concatMap triggerRoutes (filter (\ability -> addsMana (TriggeredAbility.modal ability) && holds (TriggeredAbility.intervening ability) && not (spent ability)) (PC.triggeredAbilities pc <> Projection.mintedTriggeredAbilitiesOf pc))
          else []
   in fromSubtypes <> fromAbilities <> fromTriggers

-- CR 608.2c: does an instruction settle anything (ManaAbility.settles) ahead of
-- the last one of these clauses adding mana?
settledFirst :: [Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Bool
settledFirst clauses =
  let backwards = List.reverse (Foldable.concatMap (Foldable.toList . Clause.effects) clauses)
   in Foldable.any (Maybe.isJust . ManaAbility.settles) (List.dropWhile (Maybe.isNothing . ManaAbility.manaProduced) backwards)

-- CR 118.12: could a payment on resolution open this gate? Only a sacrifice is
-- judged, by the permanents on the battlefield; any other cost is taken as
-- payable, as is one whose payer nothing yet names.
gatePayable :: Filter.Context -> ObjectId.ObjectId -> GameState.GameState -> PayGate.PayGate -> Bool
gatePayable context oid gs gate =
  let payers = Count.playersFor (Projection.fullView gs) context gs (PayGate.payer gate)
      met pid component = case component of
        CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed n)) which _) ->
          Foldable.length (Replacement.sacrificeCandidates (Just pid) Map.empty pid (Just oid) which gs) >= Natural.toIntSaturating n
        _ -> True
      payable pid = Foldable.any (Foldable.all (met pid) . Cost.components) (CostChoice.unwrap (PayGate.cost gate))
   in case PayGate.branch gate of
        PayBranch.IfPaid _ -> maybe True (Foldable.any payable) payers
        PayBranch.IfNotPaid -> True
        PayBranch.IfNonePaid -> True

-- CR 106.7: the most each slot these clauses bind as they resolve could come
-- to, asked before they do: a hand's choice by how many cards the hand holds
-- and never which, less a card being cast (CR 601.2a), a removal by the number
-- it measures, and what a CR 118.12 sacrifice names by no limit but
-- `assumedAmounts`'.
-- docs/decisions/what-a-land-could-produce-by-its-own-resolutions-choices.md
settledCaps :: Filter.Context -> ObjectId.ObjectId -> GameState.GameState -> [Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Map.Map SlotName.SlotName Natural.Type.Natural
settledCaps context oid gs clauses =
  let viewOf = Projection.fullView gs
      held pid = List.genericLength (filter (not . Game.beingCast gs) (Game.cardsIn Zone.Hand pid gs))
      fromHand player = Foldable.sum (fmap held (Maybe.fromMaybe [] (Count.playersFor viewOf context gs player)))
      fromEffect effect = do
        (slot, settled) <- ManaAbility.slotSettled effect
        cap <- case settled of
          Left quantity -> fmap Integer.toNaturalSaturating (Quantity.evaluate viewOf context gs oid quantity)
          Right (ObjectRef.ChosenCardInHand choice, _) -> Just (fromHand (ChosenCardInHand.player choice))
          Right _ -> Nothing
        pure (slot, cap)
      fromGate gate = do
        CostComponent.Sacrifice _ <- Foldable.concatMap Cost.components (CostChoice.unwrap (PayGate.cost gate))
        pure (Binding.sacrificedPermanent, Foldable.maximum assumedAmounts)
   in Map.fromList (Foldable.concatMap (\clause -> Foldable.concatMap fromGate (Clause.payGate clause) <> Maybe.mapMaybe fromEffect (Foldable.toList (Clause.effects clause))) clauses)

-- CR 106.7: does what this permanent could produce turn on how many cards a
-- hand holds (settledCaps) or a library does (Foresight.unseen), or on which a
-- graveyard does (Foresight.beginnings)? Parun.Engine.Cost.castMoveQuiet asks it
-- of a board a card is about to leave any of them on.
producesByCards :: PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Bool
producesByCards pc oid gs =
  let fromHidden effect = case ManaAbility.slotSettled effect of
        Just (_, Right (ObjectRef.ChosenCardInHand _, _)) -> True
        Just (_, Right (ObjectRef.TopOfLibrary _, _)) -> True
        _ -> False
      fromGraveyard slot = case TargetSlot.pool slot of
        Pool.CardsInGraveyard _ -> True
        _ -> False
      reads_ cost modal =
        let effects = Modal.allEffects modal
            drawn = Foldable.any fromHidden effects || Foldable.any ManaAbility.costMovesLibraryCard (Cost.components cost) || Foldable.any (Foldable.any fromGraveyard . Mode.targetSlots) (Modal.Type.modes modal)
         in drawn && Foldable.any (Maybe.isJust . ManaAbility.manaProduced) effects
   in Foldable.any (reads_ (Cost.MkCost Nothing []) . TriggeredAbility.modal) (PC.triggeredAbilities pc) || Foldable.any (\ability -> reads_ (ActivatedAbility.cost ability) (ActivatedAbility.modal ability)) (Projection.abilitiesFromCharacteristics (Projection.fullView gs) pc oid gs)

-- CR 601.2a: can what this addition of `clause` adds turn on which cards lie in a
-- zone off the battlefield, which a cast is about to take one of?
-- Parun.Engine.Cost.castMoveQuiet asks it of every route a cast's supply sweep
-- could reach, so a filter naming no zone counts as reading one.
yieldsByCards :: Clause.Clause card ability -> [ManaAddition.ManaAddition] -> Bool
yieldsByCards clause additions =
  let elsewhere zone = zone /= Zone.Battlefield
      overCards scope = case scope of
        Scope.InZone inZone -> elsewhere (InZone.zone inZone)
        Scope.InPosition _ inZone -> elsewhere (InZone.zone inZone)
        Scope.Anywhere -> True
        Scope.InHistory _ -> False
        Scope.OverPlayers _ -> False
        Scope.OverBound _ _ -> False
        Scope.AsTurnBegan _ -> False
      counted = Foldable.any (overCards . Count.Type.scope) . QuantitySlot.nestedCounts
      asks =
        Const.getConst
          . Children.conditionChildren
            Children.conditionLeaves
              { Children.conditionQuantity = Const.Const . Monoid.Any . counted,
                Children.conditionNested = Const.Const . asks
              }
      onBattlefield criterion = case criterion of
        Filter.Type.IsInZone Zone.Battlefield -> True
        Filter.Type.And conjuncts -> Foldable.any onBattlefield conjuncts
        _ -> False
      among production = case production of
        ManaProduction.ColorAmong payload -> not (onBattlefield (ColorAmong.among payload))
        ManaProduction.ManaCostOf payload -> not (onBattlefield (ManaCostOf.among payload))
        _ -> False
   in Foldable.any (Monoid.getAny . asks) (Clause.condition clause)
        || Foldable.any (\addition -> counted (ManaAddition.count addition) || among (ManaAddition.production addition)) additions

-- The amounts CR 106.7's question reads a count at where nothing on the board
-- settles it: none leaves Red Mana Battery's own {R} alone, and a ManaR row can
-- ask for two (Damping Sphere).
assumedAmounts :: NonEmpty.NonEmpty Natural.Type.Natural
assumedAmounts = 0 :| [1, 2]

-- CR 106.7: `gs` as an ability from `source` that `controller` controls begins
-- to resolve, and the ability's id there: on the stack, its resolution filed as
-- Parun.Engine.Resolve.recordAbilityResolution files one. For a condition read
-- hypothetically; no trigger looks at the entry.
resolvingNow :: PlayerId.PlayerId -> Source.Source -> GameState.GameState -> (ObjectId.ObjectId, GameState.GameState)
resolvingNow controller source gs =
  let (abilityId, gs1) = Game.freshObjectId gs
      (timestamp, gs2) = Game.freshTimestamp gs1
      filed = case source of
        Source.OfAbility activated -> Seq.singleton (GameEvent.ActivatedAbilityResolved activated)
        Source.OfTrigger triggered -> Seq.singleton (GameEvent.TriggeredAbilityResolved triggered)
        _ -> Seq.empty
      logged = fmap (LoggedEvent.MkLoggedEvent (Bookkeeping.nextEventGroup (GameState.bookkeeping gs2))) filed
   in ( abilityId,
        gs2
          { GameState.objects = Map.insert abilityId (Object.newSettled controller source Zone.Stack timestamp) (GameState.objects gs2),
            GameState.turn = (GameState.turn gs2) {TurnRegisters.events = TurnRegisters.events (GameState.turn gs2) <> logged}
          }
      )

-- `oid`'s projection on `gs`, out of `pcs` where it holds the id: a board of
-- `gs` (Projection.projectBoard's two maps, either or both, or Map.empty).
sourceProjection :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
sourceProjection pcs oid gs
  | Set.member oid (GameState.battlefield gs) = Projection.projectGiven pcs oid gs
  | otherwise = Projection.projectEachGiven pcs oid gs

-- CR 603.7a / 106.6a: the delayed ability a Parun.Types.WhenSpent creates as
-- one mana is produced, its text read off the source's rules text now.
-- Nothing for a name the card does not declare, which Parun.AbilitySlotLintSpec
-- keeps unreachable.
--
-- CR 613.1f: the name as the ability named `reader` means it
-- (Binding.nameAsRead), so one acquired from a lending card reads that card's
-- declaration, proved by the scenario
-- myr-welder-s-acquired-mana-carries-the-delayed-trigger-of-its-card.
spendTriggerOf :: Maybe AbilityName.AbilityName -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> WhenSpent.WhenSpent -> Maybe SpendTrigger.SpendTrigger
spendTriggerOf reader controller source gs whenSpent = do
  ability <- Projection.declaredDelayedAbility source (Binding.nameAsRead reader (WhenSpent.ability whenSpent)) gs
  pure
    SpendTrigger.MkSpendTrigger
      { SpendTrigger.casts = WhenSpent.casts whenSpent,
        SpendTrigger.ability = ability,
        SpendTrigger.source = source,
        SpendTrigger.controller = controller
      }

-- Every way this object could be tapped for mana, as the COST CR 602.2b makes
-- that activation pay paired with the mana it adds -- one entry per (route,
-- colour choice) pair. `traverse` over the list applicative is that product:
-- Birds of Paradise's one route becomes CR 105.4's five one-mana options.
--
-- Deduplicated by the WHOLE option, the ABILITY it came from included. Two
-- routes producing identical mana for an identical cost off the same ability (an
-- Urborg'd Swamp is a Swamp twice over, and CR 305.6's intrinsic route is no
-- ability's) are indistinguishable options, so collapsing them elides a prompt
-- with no content; two that charge differently are not, and neither are two
-- abilities alike in cost and yield but not in themselves -- CR 602.5b's memory
-- is keyed to the ability, so spending one leaves the other, and a player choosing
-- between them is choosing. What survives here is what
-- Parun.Engine.Cost.chooseManaYield offers whole.
manaOptionsOf :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ManaOption.ManaOption]
manaOptionsOf activator oid gs = manaOptionsReading activator Activating (readingsOf gs activator) Map.empty oid gs

-- The same options against a pre-projected board (#200), as the source's
-- controller would activate them.
manaOptionsOfGiven :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [ManaOption.ManaOption]
manaOptionsOfGiven pcs oid gs = manaOptionsReading Nothing Activating (readingsOf gs Nothing) pcs oid gs

-- The same options. Asked Hypothetically, every ability counts
-- (producingRoutesOfGiven) and no cost limits an amount (additionRuns). `readings` is readingsOf of `gs` for this
-- `activator`, which a sweep gathers once.
manaOptionsReading :: Maybe PlayerId.PlayerId -> Asking -> Readings -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [ManaOption.ManaOption]
manaOptionsReading activator asking readings pcs oid gs = ListUtils.nubOrd (fmap fst (pricedOptionsReading activator asking readings readings Map.empty gs pcs oid gs))

-- CR 601.2h / 608.2h: each option as OFFERED beside the same option priced with
-- the slots its cost's payment bound -- Priest of Yawgmoth's "equal to the
-- sacrificed artifact's mana value", which no offer can know before the player
-- picks the artifact. One pair per colour choice, so an offer that collapsed
-- several (a count of none is the same option in every colour) still names each
-- choice it now stands for. Parun.Engine.Cost.tapForManaWith and
-- manaSuppliesGiven read it.
--
-- The offer is read on `gs`, the board the activation BEGAN on, and the PRICED
-- half on `resolving`, the one its payment left (Nothing: the same): CR 605.3b
-- resolves the ability once its cost is paid, so its counts (CR 608.2h), the
-- replacements modifying it (CR 106.12b, 614.4) and the pool a doubling adds to
-- (CR 701.10f) are that board's, and what the payment moved is read off its last
-- known information. data/scenarios/mana-activator's Nyxbloom Ancient and Cabal
-- Coffers scenarios prove the first two, and
-- data/scenarios/doubling-cube-doubles-what-its-own-cost-leaves.json the third.
--
-- `asking` is Activating, or Resolving for an instruction reached.
manaRepricingsGiven :: Asking -> Maybe PlayerId.PlayerId -> Map.Map SlotName.SlotName Binding.Type.Binding -> Maybe GameState.GameState -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [(ManaOption.ManaOption, ManaOption.ManaOption)]
manaRepricingsGiven asking activator paid resolving pcs oid gs =
  let readings = readingsOf gs activator
   in ListUtils.nubOrd (pricedOptionsReading activator asking readings (maybe readings (\board -> readingsOf board activator) resolving) paid (Maybe.fromMaybe gs resolving) pcs oid gs)

-- Both prices off ONE traversal of the colour choices, so a pair's halves are
-- the same choice. Unshared: manaOptionsOfGiven forces the offered half alone.
pricedOptionsReading :: Maybe PlayerId.PlayerId -> Asking -> Readings -> Readings -> Map.Map SlotName.SlotName Binding.Type.Binding -> GameState.GameState -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [(ManaOption.ManaOption, ManaOption.ManaOption)]
pricedOptionsReading activator asking readings pricedReadings paid resolving pcs oid gs =
  let hypothetical = asking == Hypothetically
      -- The source's projection, read by its routes and stamped on every unit.
      here = sourceProjection pcs oid gs
      tags = productionTagsGiven here oid gs
      -- CR 106.6, stamped from the instruction that adds the unit: the
      -- restriction is the addition's (CR 106.6a), so every unit one AddMana
      -- produces carries it and a route mixing a restricted addition with an
      -- unrestricted one yields units that differ. Parun.Engine.Cost.payMana is
      -- what then refuses to spend it on the wrong thing (spendableFor), and
      -- payableResolutionsGiven is what keeps the offer in step with that.
      --
      -- The RIDER is stamped by the same sentence and copied the same way
      -- (Boseiju, Who Shelters All). It is not consulted here or anywhere on the
      -- offer side: a rider narrows nothing about what the mana may pay for, so
      -- folding it into the restriction would make Boseiju's colourless refuse
      -- the payments it belongs to. Parun.Engine.ManaRider reads it off the
      -- payment CR 400.7d recorded, long after this.
      --
      -- CR 106.4's RETENTION is stamped the same way, off the same instruction:
      -- an ability saying its mana is kept keeps it whether it was paid inline
      -- here or resolved off the stack (Resolve's arm). Parun.ManaSpec's
      -- Synthetic Lasting Spring group is what proves this road, Shizuko,
      -- Caller of Autumn the other.
      --
      -- CR 106.6's third shape too, under the ability's controller (CR 113.8).
      unitFor reader addition manaType =
        ManaUnit.MkManaUnit
          { ManaUnit.manaType = manaType,
            ManaUnit.tags = tags,
            ManaUnit.retention = ManaAddition.retention addition,
            ManaUnit.restrictions = Set.fromList (Maybe.maybeToList (ManaAddition.restriction addition)),
            ManaUnit.rider = ManaAddition.rider addition,
            ManaUnit.spendTrigger = do
              controller <- you
              whenSpent <- ManaAddition.whenSpent addition
              spendTriggerOf reader controller oid gs whenSpent,
            ManaUnit.sourceChoices = sourceChoicesOf (ManaAddition.restriction addition) (Game.acquisitionFor reader oid gs) oid gs,
            ManaUnit.sourceLastExiled = lastExiledWith (ManaAddition.restriction addition) reader (Game.acquisitionFor reader oid gs) oid gs,
            ManaUnit.producer = producerOf here oid gs,
            ManaUnit.undecided = False
          }
      -- CR 106.3's count, read off the BOARD rather than off the card: Cabal
      -- Coffers' "Add {B} for each Swamp you control" is ONE instruction whose
      -- size the board settles as it is carried out, so the yield this option
      -- offers has to measure it here. Parun.Engine.Resolve.Arms.Damage's AddMana arm
      -- evaluates the same quantity for an addition that resolves off the stack,
      -- and manaSuppliesGiven measures CR 605.3a's offer off this very yield, so
      -- all three read one number and no board can tell them apart -- save a
      -- count reading a slot the cost binds, which the payment and the supply
      -- read off the PRICED half instead (manaRepricingsGiven).
      --
      -- The perspective is the ability's controller (youOf), which is what makes
      -- "you control" mean the player who would tap it; an object nobody
      -- controls leaves the context's perspective unset, and a "you" filter then
      -- matches nobody. A NEGATIVE count adds nothing (CR 107.1b's
      -- game value floors at a count of none), and an undeterminable one reads 0
      -- for Quantity.determineWith's reason.
      --
      -- The PRICED half reads the same quantity on `resolving` with the
      -- payment's slots bound, and an offer reading one of them reads 0.
      --
      -- Each half reads what the ability's own earlier instructions change
      -- (Foresight.settling), made on its own board.
      you = youOf activator oid gs
      countContext = Projection.sourceContext gs you oid
      pricedContext = pricedContextOn resolving
      pricedContextOn board = (Projection.framedBySlots board pricedSlots (Projection.sourceContext board you oid)) {Filter.boundAmounts = Map.mapMaybe Binding.Type.amount paid}
      pricedSlots = Binding.recipientsBySlot (Binding.targetsOf paid) paid
      howManyIn board context addition = max 0 (Integer.toIntSaturating (Maybe.fromMaybe 0 (Quantity.evaluate (Projection.viewWithLastKnownAnywhere board) context board oid (ManaAddition.count addition))))
      -- "Any one color" is one CR 105.4 choice per INSTRUCTION, so the count
      -- replicates the unit AFTER the type is picked: two of any one color offer five options
      -- here, not twenty-five. Loot, the Pathfinder's "{G}, {T}: Add three mana
      -- of any one color" is the printing that proves it -- data/scenarios/mana
      -- reads three units of one colour off one activation -- and Stadium
      -- Vendors says the same sentence as a triggered ability that resolves off
      -- the stack (Resolve's arm).
      -- "In any combination of colors" is a choice per unit instead
      -- (`choicesOf`): Thornvault Forager's two offer fifteen.
      --
      -- CR 106.4's RECIPIENT rides the same instruction, and this is where the
      -- option learns it: an addition names whose pool its units go to, so the
      -- units are grouped under that reference rather than poured into one flat
      -- yield. Two additions naming ONE reference append in printed order --
      -- Shizuko, Caller of Autumn's three {G} additions are one entry of three
      -- units -- which is why the combine is flipped: Map.insertWith hands the
      -- NEW value first.
      --
      -- Each part remembers its CLAUSE's position, so the option can hand every
      -- clause its own share (ManaOption.steps) beside the whole yield.
      pooled :: [(PlayerRef.PlayerRef, [ManaUnit.ManaUnit])] -> Map.Map PlayerRef.PlayerRef Mana.Mana
      pooled = Foldable.foldl' (\acc (ref, units) -> Map.insertWith (\new old -> Mana.MkMana (unitsOf old <> unitsOf new)) ref (Mana.MkMana units) acc) Map.empty
      expand ((cost, restrictions, ability, clauses), targets) =
        let indexed = zip [0 :: Int ..] clauses
            caps = if hypothetical then settledCaps (Foresight.frame Map.empty you oid (Foresight.begin gs)) oid gs (fmap fst clauses) else Map.empty
            indexedAdditions = do
              (i, (_, additions)) <- indexed
              addition <- additions
              pure (i, addition)
            build half picks =
              let parts = fmap (\(i, (addition, runs)) -> (i, (ManaAddition.player addition, half runs))) picks
               in ManaOption.MkManaOption
                    { ManaOption.cost = cost,
                      ManaOption.restrictions = restrictions,
                      ManaOption.ability = ability,
                      ManaOption.yield = pooled (fmap snd parts),
                      ManaOption.steps =
                        fmap
                          ( \(i, (clause, _)) ->
                              ( clause,
                                pooled
                                  (fmap snd (filter (\(j, _) -> j == i) parts))
                              )
                          )
                          indexed,
                      ManaOption.chooser = Nothing
                    }
         in Foldable.concatMap
              (\picks -> retyped (tapsForMana cost ability) (build fst picks, build snd picks))
              ( Foldable.concatMap
                  (\settled -> traverse (\(i, (foreseen, addition)) -> fmap ((,) i . (,) addition) (additionRuns caps settled ability foreseen addition)) indexedAdditions)
                  (settlements caps targets ability (fmap (snd . snd) indexedAdditions))
              )
      -- CR 106.12b / 614.1a: a route produces what each outcome of the ManaR
      -- rows applying to it makes of it: retyped, resized and then multiplied,
      -- each where the outcome says, one option per outcome
      -- (Replacement.manaRewrites). Read here, so CR 106.7's "could produce",
      -- the offer and the payment all see it. Each half is asked at its own
      -- amount, which a row's `atLeast` reads; halves whose outcomes differ
      -- stand beside each other as additionRuns' do.
      --
      -- The {T} gate is CR 106.12's definition of tapping for mana: Mana
      -- Reflection does not double a route without {T}, and False Dawn's row
      -- watches every route (ManaProducer.SpellOrAbility). Nor does it
      -- double a {T} ability that is no mana ability, which only CR 106.7's
      -- question reaches (Bigger on the Inside's, which targets). CR 305.6's
      -- intrinsic route names no ability and is one.
      --
      -- CR 305.6's intrinsic clause is minted again for the new type, so a
      -- Tundra's {W} route and {U} route retyped alike are one option and not
      -- two the player could not tell apart.
      rewritesAt rewriting tapped option = ListUtils.nubOrd (rewriting oid tapped (yieldUnits option))
      outcomesOf outcomes option = if Foldable.null outcomes then [option] else fmap (\rewrite -> multiplied (ManaRewrite.factor rewrite) (maybe id resized (ManaRewrite.amount rewrite) (retype (ManaRewrite.retypes rewrite) option)) {ManaOption.chooser = ManaRewrite.chooser rewrite}) outcomes
      tapsForMana cost ability = Foldable.elem CostComponent.TapThis (Cost.components cost) && Foldable.all ManaAbility.isManaAbility ability
      retyped tapped (offered, priced) =
        let offeredRewrites = rewritesAt (readRewrites readings) tapped offered
            pricedRewrites = rewritesAt (readRewrites pricedReadings) tapped priced
         in if offeredRewrites == pricedRewrites
              then zip (outcomesOf offeredRewrites offered) (outcomesOf pricedRewrites priced)
              else do
                o <- outcomesOf offeredRewrites offered
                p <- outcomesOf pricedRewrites priced
                pure (o, p)
      retype retypes option =
        let retypeMana = Mana.MkMana . fmap (ManaFilter.retype retypes) . unitsOf
            reclause clause = case (ManaOption.ability option, ListUtils.nubOrd (fmap ManaUnit.manaType (Foldable.concatMap (unitsOf . retypeMana) (Map.elems (ManaOption.yield option))))) of
              (Nothing, [manaType]) -> Mint.intrinsicManaClause manaType
              _ -> clause
         in if Foldable.null retypes then option else option {ManaOption.yield = fmap retypeMana (ManaOption.yield option), ManaOption.steps = fmap (Bifunctor.bimap reclause (fmap retypeMana)) (ManaOption.steps option)}
      -- CR 106.5: an addition of an undefined type -- CR 607.2d's chosen colour
      -- with none chosen -- adds no mana, and the activation is still one the
      -- player may make. Resolve.Effect's AddMana arm answers the same. A
      -- settled run is repeated whole by the count (CR 607.2e's noted mana).
      --
      -- Each alternative as offered beside the same one priced, the two halves
      -- differing in the board they read (manaRepricingsGiven) and the payment's
      -- slots; a production neither reaches gives one list twice, and the pairs
      -- line up.
      --
      -- A choice per unit (`choicesOf`) is the exception: priced at a count the
      -- offer could not know (Wizard's Rockets' X, CR 601.2b), no offered
      -- choice is the same as a priced one, so every priced choice stands
      -- beside every offered one and Parun.Engine.Cost.tapForManaWith asks
      -- among them once the cost is paid. So is a production whose choices the
      -- slots change: Squandered Resources offers no mana and is priced at
      -- every type the sacrificed land could produce (CR 106.7).
      --
      -- CR 106.7 ignores whether a cost could be paid, so its question reads a
      -- count the cost settles at amounts some payment settles it at: Fountain
      -- of Cho could produce {W} with no counter on it (Exotic Orchard's ruling
      -- on Vivid Crag, 2009-02-01). An object the cost would choose measures the
      -- same amounts (Priest of Yawgmoth), and so does what a triggered
      -- ability's event was (Raphael, Ninja Destroyer), which has happened if
      -- the ability resolves. One of `assumedAmounts` answers for every addition
      -- of a route, which one payment settles. Any other count of 0 stays 0
      -- (Gaea's Cradle).
      --
      -- What the ability's own instructions settle first reads the same amounts,
      -- up to what public information allows (settledCaps): Fire Lord Ozai's
      -- sacrificed creature, Metalworker's revealed cards.
      --
      -- A count naming a triggered ability's event player is asked of each
      -- player, for the same reason: Blinkmoth Urn's "that player".
      --
      -- What they settle outside such a slot, Radiant Lotus's chosen color or the
      -- counter Cheering Crowd puts on itself, is on the board each addition is
      -- read on (Foresight.foresee), and what its cost, its target or its event
      -- would name is in the slots it is read with (Foresight.beginnings).
      --
      -- A count naming a target player is asked of each player the slot admits,
      -- Carpet of Flowers' "target opponent", whether or not the ability could
      -- target them: Reflecting Pool's ruling (2025-07-25) checks no ability's
      -- legality.
      --
      -- Unprinted: a count naming a target object, on a permanent.
      --
      -- Unprinted: a ManaR row asking for more than two mana.
      -- Parun.CardSpec's "CR 106.12b no card's mana replacement asks for more
      -- than two mana" keeps one out of card data.
      unsettledIn ability = (if Maybe.isJust ability then id else Set.intersection (Set.singleton Binding.eventAmount)) . QuantitySlot.slots
      settlements caps targets ability additions
        | not hypothetical = [(0, Map.empty)]
        | otherwise = do
            let settledIn count = Set.null (unsettledIn ability count) && QuantitySlot.assuming caps count == count
                readBy = foldMap (QuantitySlot.allSlots . ManaAddition.count) additions
                candidates = Map.insert Binding.triggerPlayer (Turn.turnOrder gs) (Map.mapMaybe targetPlayers targets)
            n <- if Foldable.all (settledIn . ManaAddition.count) additions then [0] else Foldable.toList assumedAmounts
            players <- sequenceA (Map.restrictKeys candidates readBy)
            pure (n, players)
      targetPlayers slot = case TargetSlot.pool slot of
        Pool.Players -> Just (filter (\pid -> Foldable.all (\f -> Count.playerMatches (Projection.fullView gs) countContext gs f pid) (TargetSlot.filter slot)) (Game.stillPlaying gs))
        _ -> Nothing
      settledCount caps (n, players) ability foreseen addition =
        let count = QuantitySlot.assuming (fmap (min n) caps) (ManaAddition.count addition)
            unsettled = unsettledIn ability count
            board = Foresight.board foreseen
            slots = if Maybe.isJust ability then Map.empty else Foresight.named foreseen
            context = Foresight.frame (Map.union (fmap (Set.singleton . Recipient.ToPlayer) players) slots) you oid foreseen
            assumed = maybe n Integer.toNaturalSaturating (Quantity.evaluate (Projection.fullView board) (context {Filter.boundAmounts = Map.fromSet (const (toInteger n)) unsettled}) board oid count)
         in if Set.null unsettled then howManyIn board context addition {ManaAddition.count = count} else Natural.toIntSaturating assumed
      -- The colors of a card nobody may be told about are any
      -- (docs/decisions/what-a-land-could-produce-by-a-librarys-top-card.md).
      foreseenProduced reader foreseen addition = case Foresight.readsUnseen foreseen (ManaAddition.production addition) of
        Just spread -> Offers spread colors
        Nothing -> producedAsking activator (Foresight.named foreseen) (readAsked readings) (Game.acquisitionFor reader oid gs) oid (Foresight.board foreseen) (Foresight.beforeTapped (ManaAddition.production addition))
      additionRuns caps settled ability foreseen addition =
        let reader = ActivatedAbility.name =<< ability
            (offeredBoard, offeredContext, pricedBoard, pricedFrame) = case Foresight.settling foreseen of
              Nothing -> (gs, countContext, resolving, pricedContext)
              Just change ->
                let board = Foresight.board foreseen
                    changed = change resolving
                 in (board, Projection.sourceContext board you oid, changed, pricedContextOn changed)
            offeredCount = howManyIn offeredBoard offeredContext addition
            pricedCount = howManyIn pricedBoard pricedFrame addition
            producedWith slots reading board = producedAsking activator slots (readAsked reading) (Game.acquisitionFor reader oid gs) oid board (ManaAddition.production addition)
            offeredProduced = producedWith Map.empty readings offeredBoard
            pricedProduced = producedWith pricedSlots pricedReadings pricedBoard
            runsOf answer howMany = case answer of
              Settles run -> [Foldable.concat (replicate howMany (fmap (unitFor reader addition) run))]
              Offers spread types -> fmap (fmap (unitFor reader addition)) (choicesOf howMany spread types)
              PerSymbol symbols -> fmap (fmap (unitFor reader addition)) (symbolRuns howMany symbols)
            offered = runsOf offeredProduced offeredCount
            priced = runsOf pricedProduced pricedCount
         in case offeredProduced of
              _ | hypothetical -> fmap (\run -> (run, run)) (runsOf (foreseenProduced reader foreseen addition) (settledCount caps settled ability foreseen addition))
              Offers spread _ | spread /= ColorSpread.OneColor && offeredCount /= pricedCount -> do
                o <- offered
                p <- priced
                pure (o, p)
              _ | not (sameShape offeredProduced pricedProduced) -> do
                o <- offered
                p <- priced
                pure (o, p)
              _ -> zip offered priced
   in Foldable.concatMap expand (producingRoutesOfGiven activator asking here oid gs)

-- Every unit one option adds, whoever gets it, in printed order within each
-- recipient's share (Parun.Types.ManaOption.yield).
--
-- CR 106.7's question and CR 106.12a's are both recipient-BLIND -- "the type of
-- mana a permanent could produce", and whether an activation produced mana at
-- all -- so both read this rather than the map. Whose pool it lands in is
-- recipientsOf's question, and only the payment and the supply model ask it.
yieldUnits :: ManaOption.ManaOption -> [ManaUnit.ManaUnit]
yieldUnits option = Foldable.concatMap unitsOf (Map.elems (ManaOption.yield option))

-- The option as its activator sees it: the units somebody else is to choose the
-- color of (ManaOption.chooser) marked so, alike whatever they pick.
undecided :: ManaOption.ManaOption -> ManaOption.ManaOption
undecided option =
  let blank = Mana.MkMana . fmap undecidedUnit . unitsOf
   in case ManaOption.chooser option of
        Nothing -> option
        Just _ ->
          option
            { ManaOption.yield = fmap blank (ManaOption.yield option),
              ManaOption.steps = fmap (Bifunctor.bimap (if Maybe.isNothing (ManaOption.ability option) then const (Mint.intrinsicManaClause ManaType.Colorless) else id) (fmap blank)) (ManaOption.steps option)
            }

-- One unit as mana of a color somebody else is still to choose.
undecidedUnit :: ManaUnit.ManaUnit -> ManaUnit.ManaUnit
undecidedUnit unit = unit {ManaUnit.manaType = ManaType.Colorless, ManaUnit.undecided = True}

-- Mana as it is once every color somebody else is to choose is this one.
decidedAs :: ManaType.ManaType -> Mana.Mana -> Mana.Mana
decidedAs manaType =
  let settle unit = if ManaUnit.undecided unit then unit {ManaUnit.manaType = manaType, ManaUnit.undecided = False} else unit
   in Mana.MkMana . fmap settle . unitsOf

-- CR 105.1: the five colors, as mana.
colors :: NonEmpty.NonEmpty ManaType.ManaType
colors = fmap ManaType.Colored (Color.White :| [Color.Blue, Color.Black, Color.Red, Color.Green])

-- CR 106.12b's "instead of any other ... amount": the option's units, in
-- clause order, cut or extended to `n`, its yield rebuilt from its steps. An
-- extension repeats the last unit, stamps and all, which is CR 106.6a's
-- reading of an increase. A clause keeps a recipient whose share went, empty,
-- and an option producing nothing stays so: the rule modifies only an event
-- producing mana.
resized :: Natural.Type.Natural -> ManaOption.ManaOption -> ManaOption.ManaOption
resized n option =
  let tagged = do
        (i, (_, shares)) <- zip [0 :: Int ..] (ManaOption.steps option)
        (ref, mana) <- Map.toList shares
        unit <- unitsOf mana
        pure ((i, ref), unit)
      kept = case reverse tagged of
        [] -> []
        final : _ -> take (Natural.toIntSaturating n) (tagged <> repeat final)
      shareOf i ref =
        Mana.MkMana
          (fmap snd (filter (\(at, _) -> at == (i, ref)) kept))
      steps = do
        (i, (clause, shares)) <- zip [0 ..] (ManaOption.steps option)
        pure (clause, Map.mapWithKey (\ref _ -> shareOf i ref) shares)
   in option
        { ManaOption.steps = steps,
          ManaOption.yield = Map.unionsWith (\old new -> Mana.MkMana (unitsOf old <> unitsOf new)) (fmap snd steps)
        }

-- CR 106.12b's "twice as much of that mana": each unit of the option repeated
-- `k` times where it stands, stamps and all (CR 106.6a).
multiplied :: Natural.Type.Natural -> ManaOption.ManaOption -> ManaOption.ManaOption
multiplied k option =
  let times = Mana.MkMana . Foldable.concatMap (replicate (Natural.toIntSaturating k)) . unitsOf
   in option
        { ManaOption.yield = fmap times (ManaOption.yield option),
          ManaOption.steps = fmap (fmap (fmap times)) (ManaOption.steps option)
        }

-- CR 607.2d's production-time capture, and THE one place it is decided: what
-- the source had chosen as it entered (CR 614.1c), baked onto every unit it adds
-- so that a CR 106.6 restriction can still ask about it once the source is out
-- of reach (Parun.Types.ManaUnit.sourceChoices). Read by both producers exactly
-- as the tags below are.
--
-- Read off the OBJECT and not off the projection: CR 614.1c's choice is base
-- state no CR 613 layer writes, and the object's choices are per-incarnation,
-- so a Clone of Pillar of Origins answers with the choice IT made on entering
-- (CR 707.6) rather than with the copied permanent's.
--
-- The choices are those of the abilities acquired as `acquisition` (CR 607.5),
-- the adding one's.
--
-- Nothing where the source chose nothing or where `restriction`, the adding
-- instruction's, reads no choice, so mana no rule tells apart (CR 106.6) stays
-- equal and spending it asks nothing: the scenario
-- cr-106-6-two-thriving-groves-of-different-colors-make-green-mana-alike. Own in
-- place of the acquisition, which the restriction never reads, for that reason.
sourceChoicesOf :: Maybe ManaRestriction.ManaRestriction -> Acquisition.Acquisition -> ObjectId.ObjectId -> GameState.GameState -> Maybe SourceChoices.SourceChoices
sourceChoicesOf restriction acquisition oid gs = case Game.lookupObject oid gs of
  Just _
    | Foldable.any (restrictionReads Filter.readsChoice) restriction ->
        let choices = SourceContext.choicesOf acquisition oid gs
         in if Map.null (SourceChoices.names choices) && Set.null (SourceChoices.colors choices) && Maybe.isNothing (SourceChoices.subtype choices) then Nothing else Just choices {SourceChoices.acquisition = Acquisition.Own}
  _ -> Nothing

-- CR 106.6: does a filter of this restriction answer the question?
restrictionReads :: (Filter.Type.Filter Keyword.Keyword -> Bool) -> ManaRestriction.ManaRestriction -> Bool
restrictionReads asks = Monoid.getAny . Const.getConst . Children.manaRestrictionChildren Children.manaLeaves {Children.manaCriterion = Const.Const . Monoid.Any . asks}

-- CR 106.3: what this object's mana names as its producer
-- (Parun.Types.ManaUnit.producer) -- the object itself wherever any object
-- could ask after mana it produced (Filter.PaidWithManaFromSource), and Nothing
-- otherwise.
--
-- Asked of the producer's projection as the mana is made, and of EVERY object's
-- copiable values (CR 707.2), since the source is the mana's whatever abilities
-- it has when the question is asked (CR 106.3): a layer-4 or layer-6 removal
-- (Blood Moon's CR 305.7) can end before the mana is spent, and the producer can
-- become a copy of any object holding the ability before then.
-- data/scenarios/tecutlan-discovers-with-mana-it-made-while-blood-moon-had-taken-its-trigger.json
-- and data/scenarios/thespian-s-stage-copying-tecutlan-discovers-with-mana-it-made-before.json
-- are the proofs.
--
-- `here` is `oid`'s projection on `gs`.
producerOf :: PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
producerOf here oid gs =
  let readsOwnMana = Foldable.any (triggerReadsProducer . TriggeredAbility.condition) . PC.triggeredAbilities
   in case Game.lookupObject oid gs of
        Just _ | readsOwnMana here || Foldable.any (readsOwnMana . (\x -> Projection.copiableCharacteristics x gs)) (Map.keys (GameState.objects gs)) -> Just oid
        _ -> Nothing

-- Does a trigger condition, nested ones included, carry
-- Filter.PaidWithManaFromSource?
triggerReadsProducer :: TriggerCondition.TriggerCondition -> Bool
triggerReadsProducer =
  Monoid.getAny
    . Const.getConst
    . Children.triggerConditionChildren
      Children.triggerLeaves
        { Children.triggerFilter = Const.Const . Monoid.Any . Filter.carries Filter.Type.PaidWithManaFromSource,
          Children.triggerNested = Const.Const . Monoid.Any . triggerReadsProducer
        }

-- CR 607.2a's production-time capture, sourceChoicesOf's twin: the last
-- card exiled with this source, where `restriction` asks for it, baked onto
-- every unit it adds (Parun.Types.ManaUnit.sourceLastExiled). Only a card the
-- mana ability named `reader`, come with `acquisition`, is linked to counts
-- (Game.linkedPile), so one the source acquired with its exiling twin reads
-- that twin's pile alone (CR 607.5).
-- data/scenarios/mana-source/cr-607-5-myr-welder-s-acquired-ice-cauldron-mana-casts-what-its-pair-exiled.json
-- is the proof. "Last" is Game.lastExiled's, so a second card the source
-- exiles replaces the first.
--
-- Nothing once that card has left exile, rather than the one exiled before it:
-- Ice Cauldron's ruling (2004-10-04) has the mana reach only the card exiled
-- as the most recent charge counter was put there.
-- data/scenarios/mana-source/cr-607-2a-ice-cauldron-s-mana-casts-nothing-once-the-last-card-it-exiled-is-cast.json
-- is the proof. Its row is kept by LinkReaders.countsOwnExiles, and ids ascend
-- in arrival order, so a departed card with a later id was exiled later.
--
-- Asked at PRODUCTION and never at payment, which is the only reading under
-- which Ice Cauldron's mana can be spent at all: by CR 601.2a the card is on the
-- stack before CR 601.2h pays for it, so a spend-time read would never find it in
-- exile. Mana made while that card is already being cast (CR 601.2g) therefore
-- names nothing.
lastExiledWith :: Maybe ManaRestriction.ManaRestriction -> Maybe AbilityName.AbilityName -> Acquisition.Acquisition -> ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
lastExiledWith restriction reader acquisition oid gs = do
  Monad.guard (Foldable.any (restrictionReads (Filter.carries Filter.Type.IsLastExiledWithSource)) restriction)
  card <- Game.lastExiled (Game.linkedPile Nothing reader acquisition ExiledPile.OwnAbilities oid gs) gs
  let departed = Set.difference (Game.everExiled reader acquisition ExiledPile.OwnAbilities oid gs) (GameState.exile gs)
  Monad.guard (Foldable.all (< card) departed)
  pure card

-- The production-time tags (Parun.Types.ProductionTag) every mana this object
-- adds will carry. THE one place they are decided; manaOptionsOfGiven just above
-- is where the payment path stamps them onto a unit, and Parun.Engine.Resolve's
-- Effect.AddMana arm is where a resolving ability's own producer does (CR
-- 605.4a, 605.5a). They are captured rather than looked up later because the
-- mana outlives the source (Parun.Types.ManaUnit).
--
-- CR 106.3 is what makes reading the SOURCE the right question: mana produced by
-- an ability has that ability's source (CR 113.7) -- the permanent being tapped
-- on the payment path, and the object a resolving ability came from on the other.
-- CR 107.4h then asks whether that source is a snow one, and the rules define no
-- separate term for it: a snow source is a source that is snow, which for a
-- permanent is CR 205.4g's supertype and nothing else. Forsworn Paladin's "mana
-- from a Treasure" is the same question one type line over, CR 205.3g's artifact
-- subtype, and Shadow the Hedgehog's "mana from an artifact" one line further,
-- CR 205.2a's card type.
--
-- CR 205.4g is PERMANENT-scoped and CR 106.3's first clause is
-- wider, so the snow read would be too narrow for a source that is not a
-- permanent. The one such source in the pool, Jack-o'-Lantern exiling itself
-- from a graveyard (manaSourcesGiven's off-battlefield cards), is not snow; its
-- artifact type is CR 205.2a's, a card's in every zone. Parun.Engine.Resolve's
-- Effect.AddMana arm takes the resolving ability's source, which is a permanent
-- for every producer in the pool and need not be one in general.
--
-- A source gone by then is read on its last known information (CR 608.2h):
-- the mana Radiant Lotus adds after its own cost sacrificed it is still mana
-- from an artifact.
--
-- `here` is `oid`'s projection on `gs`, read where it has no last-known record.
productionTagsGiven :: PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> Set.Set ProductionTag.ProductionTag
productionTagsGiven here oid gs =
  let characteristics = maybe here LastKnown.characteristics (Game.lastKnownOf oid gs)
   in Set.unions
        [ Set.map ProductionTag.Supertype (Set.intersection taggedSupertypes (PC.supertypes characteristics)),
          -- Forsworn Paladin's "mana from a Treasure" and Bat Colony's "mana from a
          -- Cave", read off the same source and by the same rule: CR 106.3 names the
          -- source, and having a subtype is CR 205.3a where being snow is CR
          -- 205.4g's supertype. Independent axes, so the answer is a union rather
          -- than a choice.
          Set.map ProductionTag.Subtype (Set.intersection taggedSubtypes (PC.subtypes characteristics)),
          -- Shadow the Hedgehog's "mana from an artifact" and Inga and Esika's "mana
          -- from creatures", the same read a third axis over: CR 205.2a's card type,
          -- and independent of the other two -- a snow Treasure token is all three at
          -- once, which is why this stays a union.
          Set.map ProductionTag.CardType (Set.intersection taggedCardTypes (PC.cardTypes characteristics))
        ]

-- The supertypes a unit's ProductionTag.Supertype records of its source: snow,
-- which {S} asks about (CR 107.4h), and basic, Imperiosaur's. taggedSubtypes's
-- reason for not stamping them all, and its lint.
taggedSupertypes :: Set.Set Supertype.Supertype
taggedSupertypes = Set.fromList [Supertype.Basic, Supertype.Snow]

-- The subtypes a unit's ProductionTag.Subtype records of its source: the ones a
-- card asks about, Forsworn Paladin's Treasure and Bat Colony's Cave. Stamping
-- every subtype would change every unit a scenario names; a card asking about one
-- this leaves out fails Parun.FilterPositionLintSpec's "no card asks about mana
-- from a subtype the engine does not stamp".
taggedSubtypes :: Set.Set Subtype.Subtype
taggedSubtypes = Set.fromList [Subtype.Cave, Subtype.Treasure]

-- The card types a unit's ProductionTag.CardType records of its source: the ones
-- a card asks about, Shadow the Hedgehog's artifact, Inga and Esika's creature
-- and Imperiosaur's land (CR 205.4c: a basic land is a land, so a basic
-- permanent Darksteel Mutation unlanded pays nothing). taggedSubtypes's reason
-- for not stamping them all, and its lint.
taggedCardTypes :: Set.Set CardType.CardType
taggedCardTypes = Set.fromList [CardType.Artifact, CardType.Creature, CardType.Land]

-- The units of one yield, in printed order.
unitsOf :: Mana.Mana -> [ManaUnit.ManaUnit]
unitsOf (Mana.MkMana units) = units

-- The types in one yield, in printed order.
typesOf :: Mana.Mana -> [ManaType.ManaType]
typesOf = fmap ManaUnit.manaType . unitsOf

-- CR 106.7's shape: every mana type this object COULD produce, flattened across
-- its yields and deduplicated. A strictly weaker question than manaYieldsOf --
-- it says nothing about how MUCH a single activation adds, so a Sol Ring answers
-- [{C}] here and yields {C}{C} there. Kept apart deliberately: conflating them
-- makes Sol Ring read as a choice between two singles, which the scenario
-- mana/cr-118-3-a-lone-sol-ring-pays-2-but-not-3 is the standing proof against.
--
-- A permanent that has ceased answers what it could as it left
-- (CR 608.2h, LastKnown.couldProduce): Mana Web's land, sacrificed for its own
-- mana or bounced with the trigger on the stack, and Squandered Resources',
-- whose scenarios prove it.
-- docs/decisions/when-a-departed-lands-could-produce-is-measured.md.
manaTypesOf :: ObjectId.ObjectId -> GameState.GameState -> [ManaType.ManaType]
manaTypesOf oid gs = manaTypesReading (readingsOf gs Nothing) Map.empty oid gs

manaTypesReading :: Readings -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [ManaType.ManaType]
manaTypesReading readings pcs oid gs = case Game.lastKnownOf oid gs of
  Just known -> Set.toList (LastKnown.couldProduce known)
  Nothing -> ListUtils.nubOrd (Foldable.concatMap (typesOf . Mana.MkMana . yieldUnits) (manaOptionsReading Nothing Hypothetically readings pcs oid gs))

-- manaTypesOf as Filter.Context's couldProduce asks it.
couldProduce :: GameState.GameState -> ObjectId.ObjectId -> Set.Set ManaType.ManaType
couldProduce gs oid = Set.fromList (manaTypesOf oid gs)

-- CR 107.4e's {2/X} half: the generic mana its OTHER way costs. The one place
-- that number is written, and it is fixed rather than carried for the reason
-- Parun.Types.ManaSymbol.MonocoloredHybrid gives -- of CR 107.4's monocolored
-- hybrid symbols that constructor says only the five {2/W}..{2/G}, and every one
-- of those is a two.
monocoloredHybridGeneric :: Natural.Type.Natural
monocoloredHybridGeneric = 2

-- CR 118.7e's and 106.8's "one half of that symbol": a coloured or colourless
-- half is an OfType, a generic half a Generic. Nothing for every symbol with
-- one half, and DEDUPLICATED so the degenerate `Hybrid t t` offers one half,
-- not two.
--
-- CR 107.4f's Phyrexian symbol is NOT here: CR 118.7f gives such a reduction one
-- mana of the symbol's colour with no choice, which reducingManaTypeOf reads
-- directly, and CR 106.9 adds one mana of it. The HYBRID Phyrexian symbol is
-- here, as its two colours: CR 107.4g makes it a Phyrexian symbol, so CR 118.7f
-- gives one mana of its colour, CR 107.4f makes that colour either of two, and
-- CR 118.7e and 601.2f give the choice to the payer. Its 2 life is no half:
-- both rules reduce only by mana, and CR 106.8 adds only mana.
hybridHalvesOf :: ManaSymbol.ManaSymbol -> Maybe [ManaSymbol.ManaSymbol]
hybridHalvesOf symbol = case symbol of
  ManaSymbol.Generic _ -> Nothing
  ManaSymbol.OfType _ -> Nothing
  ManaSymbol.Hybrid (Hybrid.MkHybrid a b) -> Just (ListUtils.nubOrd [ManaSymbol.OfType a, ManaSymbol.OfType b])
  ManaSymbol.MonocoloredHybrid manaType ->
    Just [ManaSymbol.OfType manaType, ManaSymbol.Generic monocoloredHybridGeneric]
  ManaSymbol.Phyrexian _ -> Nothing
  ManaSymbol.HybridPhyrexian (HybridPhyrexian.MkHybridPhyrexian a b) ->
    Just (ListUtils.nubOrd [ManaSymbol.OfType (ManaType.Colored a), ManaSymbol.OfType (ManaType.Colored b)])
  ManaSymbol.Snow -> Nothing
  -- {X} offers no halves to choose between, CR 107.3 making it a value a player
  -- announces rather than a way of paying one symbol. Reached with the symbol
  -- still unsubstituted wherever a PRINTED cost is read ahead of any
  -- announcement, which grantedForetellCost does; a cost being TOTALLED never
  -- carries one, CR 601.2b preceding CR 601.2f.
  ManaSymbol.Variable -> Nothing
  -- One generic mana, however confined.
  ManaSymbol.ConfinedX _ -> Nothing
  -- Only ever asked of a payment, past every choice of half.
  ManaSymbol.Endless _ -> Nothing

-- CR 106.8-106.11: the ways an effect adding the mana one symbol represents
-- can go, each half (hybridHalvesOf) beside the mana it adds. A generic number
-- adds that much colorless (CR 106.10), a Phyrexian symbol its colour (CR
-- 106.9), {S} colorless (CR 106.11), and {X} nothing, read off a permanent's
-- mana cost as 0 (CR 107.3g; Elemental Resonance's ruling, 2006-05-01).
symbolAdds :: ManaSymbol.ManaSymbol -> NonEmpty.NonEmpty (ManaSymbol.ManaSymbol, [ManaType.ManaType])
symbolAdds symbol =
  let plain one = case one of
        ManaSymbol.Generic n -> List.genericReplicate n ManaType.Colorless
        ManaSymbol.OfType manaType -> [manaType]
        ManaSymbol.Phyrexian color -> [ManaType.Colored color]
        ManaSymbol.Snow -> [ManaType.Colorless]
        ManaSymbol.Variable -> []
        -- Generic mana, as CR 106.10 adds it; never printed on a cost read here.
        ManaSymbol.ConfinedX _ -> [ManaType.Colorless]
        -- Never on a cost read here either.
        ManaSymbol.Endless _ -> []
        -- Unreachable: hybridHalvesOf halves every hybrid symbol.
        ManaSymbol.Hybrid _ -> []
        ManaSymbol.MonocoloredHybrid _ -> []
        ManaSymbol.HybridPhyrexian _ -> []
   in case hybridHalvesOf symbol of
        Just (first : others) -> fmap (\half -> (half, plain half)) (first :| others)
        _ -> (symbol, plain symbol) :| []

-- CR 107.4a / 107.4e / 107.4f: one mana of a colored symbol's color, a color
-- chosen per hybrid symbol (Charmed Pendant's ruling, 2005-11-01); Nothing for a
-- symbol with no color.
coloredAdds :: ManaSymbol.ManaSymbol -> Maybe (NonEmpty.NonEmpty (ManaSymbol.ManaSymbol, [ManaType.ManaType]))
coloredAdds symbol =
  let one color = (ManaSymbol.OfType (ManaType.Colored color), [ManaType.Colored color])
   in fmap (fmap one) (NonEmpty.nonEmpty (ManaSymbolText.symbolColors symbol))
