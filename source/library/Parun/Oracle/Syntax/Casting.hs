{-# LANGUAGE Safe #-}

-- When, whence and for what a spell may be cast: "You may pay {0} rather than
-- pay ~'s mana cost" (CR 118.9), "Cast ~ only during combat" and "You may cast ~
-- from your graveyard" (CR 601.3), and what a rule lets players cast or play:
-- "You may cast creature spells from the top of your library".
module Parun.Oracle.Syntax.Casting where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Exiled as Exiled
import qualified Parun.Oracle.Syntax.Forbidding as Forbidding
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Pricing as Pricing
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AlternativeCost as AlternativeCost
import qualified Parun.Types.Audience as Audience
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FlashPermission as FlashPermission
import qualified Parun.Types.FreeCast as FreeCast
import qualified Parun.Types.GameOutcome as GameOutcome
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LandAllowance as LandAllowance
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.MoveCardsFromHand as MoveCardsFromHand
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PermissionPool as PermissionPool
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.ShownCards as ShownCards
import qualified Parun.Types.Shows as Shows
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZonePermission as ZonePermission

type Grammar = Reference.Grammar

type Component = Cost.Component

swapped :: Grammar (a, b) -> Grammar (b, a)
swapped = Grammar.partial (\(a, b) -> Just (b, a)) (\(b, a) -> Just (a, b))

just :: (Eq a) => Grammar a -> Grammar (Maybe a)
just = Grammar.embed Just id

-- | What is paid, its parts joined by "and": "pay 1 life and exile a blue card
-- from your hand".
paid :: Grammar (Cost.Type.Cost Keyword.Keyword)
paid =
  let free = ManaCost.MkManaCost []
      make m cs = Cost.Type.MkCost {Cost.Type.mana = Just m, Cost.Type.components = cs}
      manaOf = Maybe.fromMaybe free . Cost.Type.mana
      merge parts = case parts of
        [c] -> Just c
        c : more -> do
          -- Mana is paid first, and {0} is said alone.
          Monad.guard (Foldable.all ((== free) . manaOf) more && Foldable.all (not . Foldable.null . Cost.Type.components) more && c /= make free [])
          Just (make (manaOf c) (Foldable.concatMap Cost.Type.components parts))
        [] -> Nothing
      split c =
        let (m, cs) = (manaOf c, Cost.Type.components c)
         in Monad.guard (c == make m cs) *> Just (if Foldable.null cs then [c] else (Monad.guard (m /= free) *> [make m []]) <> fmap (make free . pure) cs)
   in Grammar.partial merge split (Grammar.listed "and" Cost.resolving)

-- | A card exiled whose mana value is the spell's X (CR 107.3).
matched :: Grammar (Cost.Type.Cost Keyword.Keyword)
matched =
  let measured = Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.Exactly (Operand.AmountInSlot Target.xSlot))
      make f = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = [CostComponent.MoveCardsFromHand MoveCardsFromHand.MkMoveCardsFromHand {MoveCardsFromHand.count = CostAmount.Fixed 1, MoveCardsFromHand.whichCards = Noun.conjunction (Noun.conjuncts f <> [measured]), MoveCardsFromHand.destination = CostDestination.Exile}]}
      match c = case Cost.Type.components c of
        [CostComponent.MoveCardsFromHand m] -> Just (Noun.conjunction (List.delete measured (Noun.conjuncts (MoveCardsFromHand.whichCards m))))
        _ -> Nothing
   in Grammar.embed make match (Grammar.before "exile " (Grammar.after (Cost.articled Noun.Card) " with mana value X from your hand"))

-- | When a spell may be cast so: a condition, or two at once.
gating :: Grammar Condition.Type.Condition
gating =
  Grammar.choice
    [ Condition.casting,
      Grammar.embed (\(a, b) -> Condition.Type.All [a, b]) (\c -> case c of Condition.Type.All [a, b] -> Just (a, b); _ -> Nothing) (Grammar.both (Grammar.after Condition.casting " and ") Condition.casting)
    ]

-- | "You may pay {0} rather than pay ~'s mana cost", without its period, and
-- when (CR 118.9).
alternative :: Grammar AlternativeCost.AlternativeCost
alternative =
  let make (c, k) = AlternativeCost.MkAlternativeCost {AlternativeCost.condition = c, AlternativeCost.cost = k, AlternativeCost.spendOnly = Nothing}
      match a = Just (AlternativeCost.condition a, AlternativeCost.cost a)
      nothing = Cost.Type.MkCost {Cost.Type.mana = Just (ManaCost.MkManaCost []), Cost.Type.components = []}
      said =
        Grammar.choice
          [ Grammar.before "you may " (Grammar.after (Grammar.choice [paid, matched]) (" rather than pay " <> Reference.self <> "'s mana cost")),
            Grammar.exactly ("you may cast " <> Reference.self <> " without paying its mana cost") nothing
          ]
   in Grammar.embed make match $
        Grammar.choice
          [ Grammar.both (Grammar.exactly "" Nothing) said,
            Grammar.both (just (Grammar.before "if " (Grammar.after gating ", "))) said,
            swapped (Grammar.both said (just (Grammar.before " if " gating)))
          ]

-- | "Cast ~ only during the declare attackers step and only if you've been
-- attacked this step", without its period (CR 601.3).
restricted :: Grammar [CastingRestriction.CastingRestriction]
restricted =
  let during window relation = CastingRestriction.DuringPhase (DuringPhase.MkDuringPhase window (turn relation))
      turn = TurnScope.PlayersTurn . PlayerRef.Relative
      whole = CastingRestriction.DuringTurn . turn
      step = PhaseSelector.Step
      combat = Phase.Combat
      (anyones, yours, theirs) = (PlayerRelation.AnyPlayer, PlayerRelation.You, PlayerRelation.Opponent)
      unblocked = CastingRestriction.DuringCombatBefore CombatStep.DeclareBlockers
      windows =
        [ ("during the declare attackers step", [during (step (combat CombatStep.DeclareAttackers)) anyones]),
          ("during your declare attackers step", [during (step (combat CombatStep.DeclareAttackers)) yours]),
          ("if you've been attacked this step", [CastingRestriction.AttackedThisStep]),
          ("during the declare blockers step", [during (step (combat CombatStep.DeclareBlockers)) anyones]),
          ("during the declare blockers step on an opponent's turn", [during (step (combat CombatStep.DeclareBlockers)) theirs]),
          ("during combat", [during PhaseSelector.CombatPhase anyones]),
          ("during combat on your turn", [during PhaseSelector.CombatPhase yours]),
          ("during combat on an opponent's turn", [during PhaseSelector.CombatPhase theirs]),
          ("during combat before blockers are declared", [unblocked]),
          ("during combat on your turn before blockers are declared", [unblocked, whole yours]),
          -- CR 506.8b.
          ("during combat after blockers are declared", [CastingRestriction.AfterBlockersDeclared]),
          ("after combat", [CastingRestriction.AfterCombat]),
          ("before attackers are declared", [CastingRestriction.BeforeStep (combat CombatStep.DeclareAttackers)]),
          ("before blockers are declared", [CastingRestriction.BeforeStep (combat CombatStep.DeclareBlockers)]),
          ("before the combat damage step", [CastingRestriction.BeforeStep (combat CombatStep.CombatDamage)]),
          ("during your turn", [whole yours]),
          ("during an opponent's turn", [whole theirs]),
          ("during an opponent's turn, before attackers are declared", [whole theirs, CastingRestriction.BeforeStep (combat CombatStep.DeclareAttackers)]),
          ("during your end step", [during (step (Phase.Ending EndingStep.EndStep)) yours]),
          ("during an opponent's upkeep", [during (step (Phase.Beginning BeginningStep.Upkeep)) theirs])
        ]
      one =
        Grammar.choice
          [ Grammar.spelled (fmap (Bifunctor.first Text.pack) windows),
            Grammar.only (Grammar.embed CastingRestriction.OnlyIf (\r -> case r of CastingRestriction.OnlyIf c -> Just c; _ -> Nothing) (Grammar.before "if " Condition.casting))
          ]
   in Grammar.before ("cast " <> Reference.self <> " only ") (Grammar.chunked (Grammar.word " and only ") one)

-- | A cost's words as what is done by the way: "discarding a card".
gerund :: Grammar a -> Grammar a
gerund g =
  let verbs = fmap (Bifunctor.bimap Text.pack Text.pack) [("paying ", "pay "), ("discarding ", "discard "), ("sacrificing ", "sacrifice "), ("exiling ", "exile "), ("tapping ", "tap "), ("returning ", "return "), ("removing ", "remove "), ("revealing ", "reveal ")]
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting (fmap (Text.unpack . fst) verbs),
          Grammar.parse = \s t -> foldMap (\(done, base) -> Attempt.strip done t >>= Grammar.parse g s . (base <>)) verbs,
          Grammar.render = \s a -> do
            (t, after) <- Grammar.render g s a
            foldMap (\(done, base) -> foldMap (\rest -> [(done <> rest, after)]) (Text.stripPrefix base t)) verbs
        }

-- | What is done besides paying what the spell costs otherwise (CR 118.8), or
-- instead of it: " by discarding a card in addition to paying its other costs".
data Manner
  = Also [Component]
  | Instead ManaCost.ManaCost [Component]
  deriving (Eq, Show)

by :: Grammar Manner
by =
  let -- Each part has its verb: "by paying 3 life and discarding a card".
      components = Grammar.listed "and" (gerund (Cost.lowered Cost.component))
      also = Grammar.embed Also (\m -> case m of Also cs -> Just cs; _ -> Nothing)
      -- Mana, and what else.
      more = Grammar.choice [Grammar.exactly "" [], Grammar.before " and " components]
      instead = Grammar.embed (uncurry Instead) (\m -> case m of Instead k cs -> Just (k, cs); _ -> Nothing)
   in Grammar.choice
        [ also (Grammar.before " by " (Grammar.after components " in addition to paying its other costs")),
          instead (Grammar.before " by paying " (Grammar.after (Grammar.both Cost.mana more) " rather than paying its mana cost"))
        ]

-- | "You may cast ~ from your graveyard" and "You may cast ~ as though it had
-- flash", without the period (CR 601.3).
permitted :: Grammar CastingPermission.CastingPermission
permitted = Grammar.choice [zoned, flashing]

-- | A permission to cast the card from another zone (CR 113.6f).
zoned :: Grammar CastingPermission.CastingPermission
zoned =
  let make ((zone, how), (gate, counters)) =
        CastingPermission.CastFrom
          (ZonePermission.plain zone)
            { ZonePermission.using = case how of Just (Left family) -> Just family; _ -> Nothing,
              ZonePermission.additionalCosts = case how of Just (Right (Also cs)) -> cs; Just (Right (Instead _ cs)) -> cs; _ -> [],
              ZonePermission.alternativeCost = case how of Just (Right (Instead k _)) -> Just (PermissionCost.InsteadOfManaCost k); _ -> Nothing,
              ZonePermission.condition = gate,
              ZonePermission.entersWith = counters
            }
      match p = case p of
        CastingPermission.CastFrom z ->
          let how = case (ZonePermission.using z, ZonePermission.alternativeCost z, ZonePermission.additionalCosts z) of
                (Just family, _, _) -> Just (Left family)
                (_, Just (PermissionCost.InsteadOfManaCost k), cs) -> Just (Right (Instead k cs))
                (_, _, cs@(_ : _)) -> Just (Right (Also cs))
                _ -> Nothing
           in Just ((ZonePermission.from z, how), (ZonePermission.condition z, ZonePermission.entersWith z))
        _ -> Nothing
      zones = Grammar.choice [Grammar.exactly "your graveyard" Zone.Graveyard, Grammar.exactly "exile" Zone.Exile]
      families = [("bestow", KeywordFamily.Bestow), ("blitz", KeywordFamily.Blitz), ("mutate", KeywordFamily.Mutate), ("warp", KeywordFamily.Warp)]
      using :: Grammar (Either KeywordFamily.KeywordFamily Manner)
      using = Grammar.embed Left (either Just (const Nothing)) (Grammar.before " using its " (Grammar.after (Grammar.spelled (fmap (Bifunctor.first Text.pack) families)) " ability"))
      manner = Grammar.choice [Grammar.exactly "" Nothing, just using, just (Grammar.embed Right (either (const Nothing) Just) by)]
      gated = Grammar.choice [Grammar.exactly "" Nothing, just (Grammar.before " as long as " Condition.casting), just (Grammar.before " if " Condition.casting)]
      laden = Grammar.partial (\r -> case r of EntryRewrite.WithCounters c -> Just c; _ -> Nothing) (Just . EntryRewrite.WithCounters) Static.laden
      countered = Grammar.choice (Grammar.exactly "" Nothing : fmap (\whole -> just (Grammar.before (". if you do, " <> whole <> " enters with ") laden)) ["it", Reference.self])
   in Grammar.embed make match (Grammar.before ("you may cast " <> Reference.self <> " from ") (Grammar.both (Grammar.both zones manner) (Grammar.both gated countered)))

-- | A permission to cast the spell as though it had flash (CR 601.3c).
flashing :: Grammar CastingPermission.CastingPermission
flashing =
  let plain = FlashPermission.plain
      of_ :: (a -> FlashPermission.FlashPermission) -> (FlashPermission.FlashPermission -> Maybe a) -> Grammar a -> Grammar CastingPermission.CastingPermission
      of_ make match = Grammar.embed (CastingPermission.CastAsThoughItHadFlash . make) (\p -> case p of CastingPermission.CastAsThoughItHadFlash f -> match f; _ -> Nothing)
      gated = of_ (\c -> plain {FlashPermission.condition = Just c}) FlashPermission.condition
      dearer = of_ (\k -> plain {FlashPermission.additionalMana = Just k}) FlashPermission.additionalMana
      acting = of_ (\cs -> plain {FlashPermission.additionalCosts = cs}) (Just . FlashPermission.additionalCosts)
      granted = "you may cast " <> Reference.self <> " as though it had flash"
      costs = Grammar.partial (\m -> case m of Also cs -> Just cs; _ -> Nothing) (\cs -> Monad.guard (not (Foldable.null cs)) *> Just (Also cs))
      punished = ". if you cast it any time a sorcery couldn't have been cast, the controller of the permanent it becomes sacrifices it at the beginning of the next cleanup step"
   in Grammar.choice
        [ gated (Grammar.before "if " (Grammar.after Condition.casting (", " <> granted))),
          Grammar.exactly (granted <> punished) (CastingPermission.CastAsThoughItHadFlash plain {FlashPermission.outsideSorceryTiming = Just penalty}),
          dearer (Grammar.before (granted <> " if you pay ") (Grammar.after Pricing.amount " more to cast it")),
          acting (Grammar.before (granted <> " if you ") (Grammar.after (Grammar.listed "and" (Cost.lowered Cost.component)) " as an additional cost to cast it")),
          acting (Grammar.before granted (costs by)),
          gated (Grammar.before (granted <> " if ") gating),
          Grammar.exactly granted (CastingPermission.CastAsThoughItHadFlash plain)
        ]

-- | What card data calls the ability a permission to cast a permanent spell
-- outside a sorcery's timing creates (CR 603.7).
penalty :: AbilityName.AbilityName
penalty = AbilityName.MkAbilityName (Text.pack "sacrifice it")

-- | The delayed abilities a permission names, each of which the face holds.
penalties :: CastingPermission.CastingPermission -> Map.Map AbilityName.AbilityName Reflexive.Triggered
penalties p =
  let became = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "became permanent"))
      sacrificed = Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect became Sacrificer.PermanentController Nothing Nothing)
      instructed = Clause.MkClause {Clause.ifTaken = Nothing, Clause.condition = Nothing, Clause.orElse = Nothing, Clause.optionality = Optionality.Mandatory, Clause.payGate = Nothing, Clause.simultaneous = False, Clause.effects = Seq.singleton sacrificed}
      whole = Modal.MkModal {Modal.modes = Seq.singleton Mode.MkMode {Mode.clauses = Seq.singleton instructed, Mode.targetSlots = Map.empty}, Modal.selection = ModeSelection.ChooseExactly 1, Modal.memory = ModeMemory.NoMemory, Modal.shared = Seq.empty}
      cleanup = TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Ending EndingStep.Cleanup) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))
   in case p of
        CastingPermission.CastAsThoughItHadFlash f
          | FlashPermission.outsideSorceryTiming f == Just penalty -> Map.singleton penalty (Reflexive.triggered whole) {TriggeredAbility.condition = cleanup}
        _ -> Map.empty

-- | Spells as a rule about them names them: "creature spells", "Spider spells
-- and noncreature spells", "spells".
spells :: Grammar Noun.Conjunct
spells = Grammar.choice [Noun.filtered (Noun.phrase Noun.Spell Oracle.Filter.Plural), Pricing.several Noun.Spell]

-- | Cards a player may cast from the zone, or play.
opened :: InZone.InZone -> Noun.Conjunct -> CastFromZone.CastFromZone
opened zone f =
  CastFromZone.MkCastFromZone
    { CastFromZone.from = Just zone,
      CastFromZone.matching = f,
      CastFromZone.limit = PermissionLimit.Unlimited,
      CastFromZone.verb = PermissionVerb.Cast,
      CastFromZone.pool = PermissionPool.EveryCard,
      CastFromZone.additionalCosts = [],
      CastFromZone.reduction = 0,
      CastFromZone.spending = ManaSpending.AsProduced,
      CastFromZone.alternativeCost = Nothing,
      CastFromZone.entersWith = Nothing,
      CastFromZone.spellEnters = TapState.Untapped,
      CastFromZone.exiledInstead = Nothing,
      CastFromZone.amount = Nothing,
      CastFromZone.creatureTypes = Set.empty,
      CastFromZone.outsideTheGame = False,
      CastFromZone.asThoughYours = False
    }

-- | Those of your zones from which a rule lets you play cards.
places :: Grammar InZone.InZone
places = Grammar.choice [Grammar.exactly " from the top of your library" (InZone.MkInZone Zone.Library Reference.you), Grammar.exactly " from your graveyard" (InZone.MkInZone Zone.Graveyard Reference.you)]

-- | What you may cast or play from another zone, after "you may ": "play lands
-- and cast spells from the top of your library" is two things (CR 305.1, CR
-- 601.3).
played :: Grammar [PlayerEffect.PlayerEffect]
played =
  let castings = Grammar.embed (\(f, zone) -> [PlayerEffect.CastFrom (opened zone f)]) (\es -> case es of [PlayerEffect.CastFrom c] -> fmap ((,) (CastFromZone.matching c)) (CastFromZone.from c); _ -> Nothing)
      lands = Grammar.embed (pure . PlayerEffect.PlayLandsFrom) (\es -> case es of [PlayerEffect.PlayLandsFrom zone] -> Just zone; _ -> Nothing)
      both = Grammar.embed (\(f, zone) -> [PlayerEffect.PlayLandsFrom zone, PlayerEffect.CastFrom (opened zone f)]) (\es -> case es of [PlayerEffect.PlayLandsFrom _, PlayerEffect.CastFrom c] -> fmap ((,) (CastFromZone.matching c)) (CastFromZone.from c); _ -> Nothing)
   in Grammar.choice
        [ castings (Grammar.before "cast " (Grammar.both spells places)),
          lands (Grammar.before "play lands" places),
          both (Grammar.before "play lands and cast " (Grammar.both spells places)),
          Grammar.embed (pure . PlayerEffect.CastFrom) (\es -> case es of [PlayerEffect.CastFrom c] -> Just c; _ -> Nothing) linked
        ]

-- | "Cast a creature spell from among cards exiled with ~ without paying its mana
-- cost", one alone.
lone :: Grammar [PlayerEffect.PlayerEffect]
lone =
  let make (f, price) = [PlayerEffect.CastFrom (opened (InZone.MkInZone Zone.Exile (PlayerRef.Relative PlayerRelation.AnyPlayer)) f) {CastFromZone.limit = PermissionLimit.OncePerEffect, CastFromZone.alternativeCost = price, CastFromZone.pool = PermissionPool.InExiledPile ExiledPile.OwnAbilities}]
      match es = case es of
        [PlayerEffect.CastFrom c] -> Monad.mfilter ((== es) . make) (Just (CastFromZone.matching c, CastFromZone.alternativeCost c))
        _ -> Nothing
      free = Grammar.choice [Grammar.exactly "" Nothing, Grammar.exactly " without paying its mana cost" (Just (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [])))]
   in Grammar.embed make match (Grammar.both (Grammar.before "cast " (Grammar.after (Cost.articled Noun.Spell) (" from among cards exiled with " <> Reference.self))) free)

-- | Casting such cards from among those the source's own abilities exiled.
banished :: Noun.Conjunct -> CastFromZone.CastFromZone
banished f = (opened (InZone.MkInZone Zone.Exile (PlayerRef.Relative PlayerRelation.AnyPlayer)) f) {CastFromZone.pool = PermissionPool.InExiledPile ExiledPile.OwnAbilities}

-- | "Play cards exiled with ~", "cast creature spells from among cards you own
-- exiled with ~" (CR 607.2a).
linked :: Grammar CastFromZone.CastFromZone
linked =
  let make (verb, fs) = (banished (Noun.conjunction fs)) {CastFromZone.verb = verb}
      match c = Monad.mfilter ((== c) . make) (Just (CastFromZone.verb c, filter (/= Filter.And []) (Noun.conjuncts (CastFromZone.matching c))))
      divided (_, fs) = Just (List.partition (/= Exiled.owned) fs)
      group verb said = Grammar.partial (\(f, whose) -> Just (verb, filter (/= Filter.And []) (Noun.conjuncts f) <> whose)) (\(v, fs) -> Monad.guard (v == verb) *> fmap (Bifunctor.first Noun.conjunction) (divided (v, fs))) (Grammar.both said (Grammar.after Exiled.whose (" exiled with " <> Reference.self)))
      everything :: Grammar Noun.Conjunct
      everything = Grammar.exactly "" (Filter.And [])
      among g = Grammar.after g " from among cards"
   in Grammar.embed make match $
        Grammar.choice
          [ group PermissionVerb.Play (Grammar.before "play cards" everything),
            group PermissionVerb.Play (Grammar.before "play lands and cast spells from among cards" everything),
            group PermissionVerb.Play (Grammar.exactly "play lands from among cards" (Filter.HasCardType CardType.Land)),
            group PermissionVerb.Cast (Grammar.before "cast " (among spells)),
            group PermissionVerb.Cast (Scope.rarely (Grammar.before "cast cards" everything))
          ]

-- | "Once during each of your turns, you may cast an artifact spell from your
-- graveyard".
once :: Grammar [PlayerEffect.PlayerEffect]
once =
  let make (limit, ((verb, f), zone)) = [PlayerEffect.CastFrom (opened zone f) {CastFromZone.limit = limit, CastFromZone.verb = verb}]
      match es = case es of
        [PlayerEffect.CastFrom c] -> fmap (\zone -> (CastFromZone.limit c, ((CastFromZone.verb c, CastFromZone.matching c), zone))) (CastFromZone.from c)
        _ -> Nothing
      limits = Grammar.choice [Grammar.exactly "once during each of your turns, you may " PermissionLimit.OnceEachOfYourTurns, Grammar.exactly "once each turn, you may " PermissionLimit.OnceEachTurn]
      verbed verb = Grammar.partial (\f -> Just (verb, f)) (\(v, f) -> Monad.guard (v == verb) *> Just f)
      isLand f = Foldable.elem (Filter.HasCardType CardType.Land) (Noun.conjuncts f)
      taken = Grammar.choice [verbed PermissionVerb.Cast (Grammar.before "cast " (Cost.articled Noun.Spell)), verbed PermissionVerb.Play (Grammar.before "play " (Grammar.admitting (const isLand) (Cost.articled Noun.Permanent)))]
   in Grammar.embed make match (Grammar.both limits (Grammar.both taken places))

-- | Spells cast as though they had flash (CR 601.3b), given the words after
-- them.
hastened :: String -> Grammar [PlayerEffect.PlayerEffect]
hastened late = Grammar.embed (\f -> [PlayerEffect.CastAsThoughItHadFlash f Nothing]) (\es -> case es of [PlayerEffect.CastAsThoughItHadFlash f _] -> Just f; _ -> Nothing) (Grammar.before "cast " (Grammar.after spells (late <> " as though they had flash")))

-- | What spells may be cast for rather than their mana cost (CR 118.9): "you may
-- pay {W}{U}{B}{R}{G} rather than pay the mana cost for spells you cast".
unpriced :: Grammar [PlayerEffect.PlayerEffect]
unpriced =
  let make (k, (f, from)) = [PlayerEffect.PayRatherThanManaCost FreeCast.MkFreeCast {FreeCast.spells = f, FreeCast.price = PermissionCost.InsteadOfManaCost k, FreeCast.instead = [], FreeCast.amount = Nothing, FreeCast.from = from, FreeCast.onlyNth = Nothing, FreeCast.limit = PermissionLimit.Unlimited, FreeCast.asThoughFlash = False}]
      match es = case es of
        [PlayerEffect.PayRatherThanManaCost c] | PermissionCost.InsteadOfManaCost k <- FreeCast.price c -> Just (k, (FreeCast.spells c, FreeCast.from c))
        _ -> Nothing
      nothing = Grammar.exactly "" (ManaCost.MkManaCost [])
      priced = Grammar.after (Grammar.before "you may pay " Pricing.amount) " rather than pay the mana cost for "
      cast :: Grammar (Noun.Conjunct, Maybe Zone.Zone)
      cast = Grammar.choice (fmap (\words_ -> Grammar.both (Grammar.after spells words_) (Grammar.exactly "" Nothing)) [" you cast", " that you cast"])
      held = Grammar.both (Grammar.before "you may cast " spells) (Grammar.exactly " from your hand without paying their mana costs" (Just Zone.Hand))
   in Grammar.embed make match (Grammar.choice [Grammar.both priced cast, Grammar.both nothing held])

-- | A rule for players, or two in one sentence, and when it applies (CR 604.1).
rules :: Grammar [PlayerStaticAbility.PlayerStaticAbility]
rules =
  let make (gate, (who, es)) = fmap (\e -> (Static.binding who e) {PlayerStaticAbility.condition = gate}) es
      match as = case as of
        a : _ -> Just (PlayerStaticAbility.condition a, (Maybe.fromMaybe PlayerRelation.You (Static.whomever a), fmap PlayerStaticAbility.effect as))
        [] -> Nothing
      of_ :: PlayerRelation.PlayerRelation -> Grammar [PlayerEffect.PlayerEffect] -> Grammar (PlayerRelation.PlayerRelation, [PlayerEffect.PlayerEffect])
      of_ relation = Grammar.partial (\es -> Just (relation, es)) (\(who, es) -> Monad.guard (who == relation) *> Just es)
      shown = PlayerEffect.Shows Shows.MkShows {Shows.cards = ShownCards.TopOfLibrary, Shows.to = Audience.ThatPlayer, Shows.matching = Nothing}
      extra = [PlayerEffect.PlayAdditionalLands (LandAllowance.Additional (Quantity.Literal 1))]
      looked = Grammar.partial (Just . (shown :)) (\es -> case es of e : rest@(_ : _) | e == shown -> Just rest; _ -> Nothing)
      said =
        Grammar.choice
          [ of_ PlayerRelation.You (Grammar.before "you may " (Grammar.choice [played, hastened ""])),
            of_ PlayerRelation.You once,
            of_ PlayerRelation.You unpriced,
            of_ PlayerRelation.AnyPlayer (Grammar.before "any player may " (hastened "")),
            of_ PlayerRelation.AnyPlayer (Scope.rarely (Grammar.before "players may " (hastened ""))),
            of_ PlayerRelation.You (Grammar.exactly "you may play an additional land on each of your turns" extra),
            of_ PlayerRelation.AnyPlayer (Grammar.exactly "each player may play an additional land on each of their turns" extra),
            of_ PlayerRelation.AnyPlayer (Scope.rarely (Grammar.exactly "each player may play an additional land during each of their turns" extra)),
            of_ PlayerRelation.You (looked (Grammar.choice [Grammar.before "you may look at the top card of your library any time, and you may " played, Scope.rarely (Grammar.before "you may look at the top card of your library any time and you may " played)]))
          ]
      opening = Grammar.choice [Pricing.turns, Grammar.before "as long as " Condition.condition]
      -- CR 406.3b: the cards the source exiled, to look at and to play.
      watched :: String -> Grammar [PlayerStaticAbility.PlayerStaticAbility]
      watched cards =
        Grammar.exactly
          ("you may look at " <> cards <> " exiled with " <> Reference.self <> ", and you may play lands and cast spells from among those cards")
          [Static.watching, Static.binding PlayerRelation.You (PlayerEffect.CastFrom ((banished (Filter.And [])) {CastFromZone.verb = PermissionVerb.Play}))]
      -- What they can't do is a rule by itself but for the condition.
      forbidden = Grammar.partial (\(who, e) -> Just (who, [e])) (\(who, es) -> case es of [e] -> Just (who, e); _ -> Nothing) (Grammar.both (Grammar.after Forbidding.whoever " ") Forbidding.act)
   in Grammar.choice
        [ Grammar.embed make match $
            Grammar.choice
              [ Grammar.both (Grammar.exactly "" Nothing) said,
                Grammar.both (just (Grammar.after opening ", ")) said,
                Grammar.both (just (Grammar.before "as long as " (Grammar.after Condition.condition ", "))) forbidden,
                swapped (Grammar.both (Grammar.choice [said, forbidden]) (just (Grammar.before " as long as " Condition.condition)))
              ],
          watched "cards",
          Scope.rarely (watched "the cards"),
          -- CR 104.2b, CR 104.3.
          Grammar.exactly "you can't lose the game and your opponents can't win the game" [Static.binding PlayerRelation.You (PlayerEffect.Precluded GameOutcome.Lose), Static.binding PlayerRelation.Opponent (PlayerEffect.Precluded GameOutcome.Win)]
        ]

-- | What an instruction lets you do for the rest of the turn (CR 611.2a): "you
-- may play an additional land this turn".
allowed :: Grammar [PlayerEffect.PlayerEffect]
allowed =
  let extra = Grammar.embed (\n -> [PlayerEffect.PlayAdditionalLands (LandAllowance.Additional n)]) (\es -> case es of [PlayerEffect.PlayAdditionalLands (LandAllowance.Additional n)] -> Just n; _ -> Nothing)
      lands = Grammar.choice [Grammar.exactly "an additional land" (Quantity.Literal 1), Grammar.after (Grammar.choice [Number.literal Number.several, Grammar.before "up to " (Number.literal Number.several)]) " additional lands"]
   in Grammar.choice
        [ Grammar.before "you may " (Grammar.choice [extra (Grammar.before "play " (Grammar.after lands " this turn")), hastened " this turn", Grammar.after played " this turn"]),
          Grammar.before "until end of turn, you may " (Grammar.choice [played, hastened "", lone])
        ]
